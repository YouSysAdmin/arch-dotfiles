#!/usr/bin/env python3
"""Proton VPN backend for the Quickshell plugin.

Started by ProtonService.qml and kept running while the shell runs. It talks
NDJSON: one request per line on stdin ({"cmd": ..., ...}), one event per line
on stdout ({"event": ..., ...}). It exits when stdin closes.

It sits on Proton's own Python libraries (python-proton-vpn-api-core, from
proton-vpn-cli) instead of running the `protonvpn` CLI per click: one process
keeps the connector, the server list and the state feed. Sign-in is left to
`protonvpn signin` in a terminal (the panel opens it), so passwords and 2FA
codes never pass through here. The session is shared through the keyring.

"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import re
import sys
import time

log = logging.getLogger("proton-panel")

STATE_NAMES = {0: "disconnected", 1: "connecting", 2: "connected", 3: "disconnecting", 4: "error"}
ERRORS = {
    "AuthDenied": "Authentication was denied",
    "ExpiredCertificate": "The VPN certificate expired",
    "NotYetValidCertificate": "The VPN certificate isn't valid yet (check the clock)",
    "MaximumSessionsReached": "Too many devices are connected on this plan",
    "Timeout": "The server didn't answer",
    "TunnelSetupFailed": "The tunnel couldn't be set up",
    "DeviceDisconnected": "The network went away",
    "TwoFARequired": "Two-factor authentication is required: sign in again",
    "UnexpectedError": "Unexpected VPN error",
}
CONNECT_TIMEOUT = 45
DISCONNECT_TIMEOUT = 15
SERVER_NAME = re.compile(r"^[A-Z0-9][A-Z0-9#\-]{0,31}$")
COUNTRY = re.compile(r"^[A-Z]{2}$")


def clean(value, limit: int = 128) -> str:
    """Printable text only, bounded: everything shown in the panel goes through here."""
    text = "".join(ch for ch in str(value or "") if ch.isprintable())
    return text[:limit]


def runtime_path(name: str) -> str:
    return os.path.join(os.environ.get("XDG_RUNTIME_DIR") or "/tmp", name)


def state_dir() -> str:
    base = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
    return os.path.join(base, "quickshell-proton")


def read_json(path: str):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def write_json(path: str, data) -> None:
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        tmp = f"{path}.tmp"
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f)
        os.replace(tmp, path)
    except OSError as exc:
        log.warning("couldn't write %s: %s", path, exc)


def claim_session_once(name: str) -> bool:
    """True once per login session ($XDG_RUNTIME_DIR is emptied at logout)."""
    try:
        fd = os.open(runtime_path(name), os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    except OSError:
        return False
    os.close(fd)
    return True


class Backend:
    def __init__(self, out) -> None:
        self.out = out
        self.api = None
        self.connector = None
        self.mods: dict = {}
        self.init_error = ""
        self.server_list = None
        self.settings: dict = {}
        self.protocols: list = []
        self.lock = asyncio.Lock()
        # Connect requests running, waiting for the lock or retrying at login.
        self.connects: set = set()
        self.reconnect_needed = False
        self.since_ms = 0
        self.pending_target: dict | None = None
        self.last_target = read_json(os.path.join(state_dir(), "last.json"))
        self.vpn_ip = ""
        self.forwarded_port = 0
        self.state = "disconnected"
        self.state_error = ""

    # ---------------------------------------------------------------- output

    def emit(self, event: str, **data) -> None:
        try:
            self.out.write(json.dumps({"event": event, **data}, separators=(",", ":")) + "\n")
            self.out.flush()
        except (BrokenPipeError, ValueError):
            pass

    def error(self, message: str) -> None:
        self.emit("error", message=clean(message, 240))

    # --------------------------------------------------------------- startup

    async def start(self) -> None:
        try:
            from proton.vpn.connection import events, states  # noqa: PLC0415
            from proton.vpn.core.api import ProtonVPNAPI  # noqa: PLC0415
            from proton.vpn.core.session_holder import ClientTypeMetadata  # noqa: PLC0415
            from proton.vpn.session.servers.types import ServerFeatureEnum  # noqa: PLC0415
            from proton.vpn.session import ServerList  # noqa: PLC0415
        except Exception as exc:  # noqa: BLE001 - reported to the panel instead
            self.init_error = clean(f"Proton VPN libraries are missing ({exc}). Install proton-vpn-cli.", 240)
            self.snapshot()
            return
        self.mods = {"events": events, "states": states, "Feature": ServerFeatureEnum, "ServerList": ServerList}
        try:
            # "cli" shares the session that `protonvpn signin` stores in the keyring.
            self.api = ProtonVPNAPI(ClientTypeMetadata(type="cli"))
            self.connector = await self.api.get_vpn_connector()
            self.connector.register(self)
        except Exception as exc:  # noqa: BLE001 - keyring, D-Bus, NetworkManager
            self.init_error = clean(f"Proton VPN couldn't start: {exc}", 240)
            self.api = self.connector = None
            self.snapshot()
            return
        if self.logged_in():
            await self.after_login()
        self.record_state(self.connector.current_state)

    async def after_login(self) -> None:
        try:
            self.server_list = await asyncio.wait_for(self.api.refresher.get_up_to_date_server_list(), 20)
        except Exception as exc:  # noqa: BLE001 - offline: keep the cached list
            log.warning("server list refresh failed: %s", exc)
            self.server_list = self.api.server_list
        refresher = self.api.refresher
        refresher.set_server_list_updated_callback(self.on_servers_changed)
        refresher.set_server_loads_updated_callback(self.on_servers_changed)
        try:
            # Keeps loads, client config and the VPN certificate current.
            await refresher.enable()
        except Exception as exc:  # noqa: BLE001
            log.warning("refresher: %s", exc)
        await self.load_settings()
        self.emit_countries()

    def on_servers_changed(self) -> None:
        self.server_list = self.api.server_list
        self.emit_countries()

    async def shutdown(self) -> None:
        if self.connector:
            try:
                self.connector.unregister(self)
            except Exception:  # noqa: BLE001
                pass
        if self.api and self.logged_in():
            try:
                await asyncio.wait_for(self.api.refresher.disable(), 2)
            except Exception:  # noqa: BLE001
                pass

    # ----------------------------------------------------------------- state

    def logged_in(self) -> bool:
        try:
            return bool(self.api and self.api.is_user_logged_in())
        except Exception as exc:  # noqa: BLE001 - locked keyring
            log.warning("keyring: %s", exc)
            return False

    def tier(self) -> int:
        try:
            return int(self.api.user_tier or 0)
        except Exception:  # noqa: BLE001
            return 0

    def status_update(self, state) -> None:
        """VPNStateSubscriber: called by the connector on every state change."""
        try:
            self.record_state(state)
        except Exception:  # noqa: BLE001
            log.exception("state update failed")

    def record_state(self, state) -> None:
        if state is None:
            return
        kind = STATE_NAMES.get(int(state.type), "disconnected")
        event = getattr(state.context, "event", None)
        self.state_error = ""
        if kind == "connected":
            if not self.since_ms:
                self.since_ms = self.restore_since()
            if self.pending_target:
                self.last_target = self.pending_target
                self.pending_target = None
                write_json(os.path.join(state_dir(), "last.json"), self.last_target)
            details = getattr(getattr(event, "context", None), "connection_details", None)
            agent_ip = clean(getattr(details, "server_ipv4", "") or "", 64)
            self.vpn_ip = agent_ip or self.vpn_ip or self.exit_ip()
            try:
                self.forwarded_port = int(state.forwarded_port or 0)
            except Exception:  # noqa: BLE001 - not every event carries a context
                pass
        else:
            if kind in ("disconnected", "error"):
                self.since_ms = 0
                self.vpn_ip = ""
                self.forwarded_port = 0
                self.reconnect_needed = False
                self.save_since("", 0)
            if kind == "error":
                name = type(event).__name__ if event is not None else ""
                self.state_error = ERRORS.get(name, "The VPN connection failed")
        self.state = kind
        self.snapshot()

    # The connection start time survives a backend restart (shell reload).
    def restore_since(self) -> int:
        name = self.current_server_name()
        saved = read_json(runtime_path("proton-panel-since.json")) or {}
        if name and saved.get("server") == name and isinstance(saved.get("since"), int):
            return saved["since"]
        now = int(time.time() * 1000)
        self.save_since(name, now)
        return now

    def save_since(self, name: str, since: int) -> None:
        write_json(runtime_path("proton-panel-since.json"), {"server": name, "since": since})

    def current_server_name(self) -> str:
        conn = self.connector.current_connection if self.connector else None
        return clean(getattr(conn, "server_name", "") or "", 32)

    def logical(self, name: str):
        if not name or self.server_list is None:
            return None
        try:
            return self.server_list.get_by_name(name)
        except Exception:  # noqa: BLE001
            return None

    def exit_ip(self) -> str:
        conn = self.connector.current_connection if self.connector else None
        server = self.logical(self.current_server_name())
        entry = getattr(conn, "server_ip", "") or ""
        if server is None:
            return ""
        for physical in server.physical_servers:
            if physical.entry_ip == entry:
                return clean(physical.exit_ip, 64)
        return ""

    def features(self, server) -> list:
        F = self.mods["Feature"]
        names = {F.SECURE_CORE: "secure-core", F.TOR: "tor", F.P2P: "p2p", F.STREAMING: "streaming"}
        return [label for flag, label in names.items() if flag in server.features]

    def server_info(self) -> dict | None:
        name = self.current_server_name()
        if not name:
            return None
        info = {"name": name, "country": "", "countryName": "", "city": "", "entryCountry": "",
                "load": -1, "features": []}
        server = self.logical(name)
        if server is not None:
            info.update({
                "country": clean(server.exit_country, 2).upper(),
                "countryName": clean(server.exit_country_name, 64),
                "city": clean(server.city, 64),
                "entryCountry": clean(server.entry_country, 2).upper(),
                "load": int(server.load),
                "features": self.features(server),
            })
        return info

    def snapshot(self) -> None:
        conn = self.connector.current_connection if self.connector else None
        protocol = getattr(conn, "protocol", "") or ""
        account = ""
        if self.logged_in():
            try:
                account = clean(self.api.account_name, 128)
            except Exception:  # noqa: BLE001
                pass
        self.emit(
            "state",
            available=self.api is not None,
            initError=self.init_error,
            loggedIn=self.logged_in(),
            account=account,
            tier=self.tier(),
            state=self.state,
            stateError=self.state_error,
            server=self.server_info() if self.state in ("connecting", "connected", "disconnecting") else None,
            protocol=self.protocol_label(protocol),
            vpnIp=self.vpn_ip,
            forwardedPort=self.forwarded_port,
            since=self.since_ms,
            reconnectNeeded=self.reconnect_needed,
            settings=self.settings,
            protocols=self.protocols,
            lastTarget=self.last_target,
        )

    # --------------------------------------------------------------- servers

    def emit_countries(self) -> None:
        """Countries with their cities: name, server count, lowest load, features."""
        if self.server_list is None:
            return
        tier = self.tier()
        countries: dict = {}
        F = self.mods["Feature"]
        for s in self.server_list.logicals:
            code = clean(s.exit_country, 2).upper()
            if not COUNTRY.match(code):
                continue
            c = countries.setdefault(code, {"code": code, "name": clean(s.exit_country_name, 64),
                                            "servers": 0, "load": 101, "locked": True,
                                            "p2p": False, "secureCore": False, "tor": False, "cities": {}})
            if F.SECURE_CORE in s.features:
                c["secureCore"] = True
                continue
            if F.TOR in s.features:
                c["tor"] = True
                continue
            c["servers"] += 1
            usable = s.enabled and s.tier <= tier
            if usable:
                c["locked"] = False
                c["load"] = min(c["load"], int(s.load))
            if F.P2P in s.features:
                c["p2p"] = True
            city = clean(s.city, 64) or "Other"
            ci = c["cities"].setdefault(city, {"name": city, "servers": 0, "load": 101, "locked": True})
            ci["servers"] += 1
            if usable:
                ci["locked"] = False
                ci["load"] = min(ci["load"], int(s.load))
        out = []
        for c in sorted(countries.values(), key=lambda c: c["name"]):
            c["cities"] = sorted(c["cities"].values(), key=lambda ci: ci["name"])
            out.append(c)
        self.emit("countries", countries=out, tier=tier)

    def emit_servers(self, code: str) -> None:
        """Every server in one country (regular and Secure Core), for the drill-down."""
        if self.server_list is None:
            return
        tier = self.tier()
        F = self.mods["Feature"]
        servers = []
        for s in self.server_list.logicals:
            if clean(s.exit_country, 2).upper() != code or F.TOR in s.features:
                continue
            servers.append({
                "name": clean(s.name, 32),
                "city": clean(s.city, 64) or "Other",
                "entryCountry": clean(s.entry_country, 2).upper(),
                "load": int(s.load),
                "enabled": bool(s.enabled),
                "locked": s.tier > tier,
                "features": self.features(s),
            })
        servers.sort(key=lambda s: (s["city"], not s["enabled"], s["load"]))
        self.emit("servers", country=code, servers=servers)

    def pick(self, target: dict):
        """The logical server for a connect target, the way the CLI picks it."""
        SL, F = self.mods["ServerList"], self.mods["Feature"]
        kind = target.get("type")
        tier = self.tier()
        if (kind != "fastest" or target.get("feature")) and tier < 1:
            raise UserError("Choosing a server needs a paid Proton VPN plan")
        if kind == "server":
            server = self.logical(target["name"])
            if server is None:
                raise UserError("Server not found")
            if not server.enabled:
                raise UserError(f"{server.name} is under maintenance")
            if server.tier > tier:
                raise UserError(f"{server.name} needs a higher plan")
            return server
        servers = self.server_list.logicals
        if target.get("country"):
            servers = SL.get_servers_in_country_code(servers, target["country"])
        if target.get("city"):
            servers = SL.get_servers_in_city(servers, target["city"])
        wanted = {"p2p": F.P2P, "secure-core": F.SECURE_CORE, "tor": F.TOR}.get(target.get("feature", ""), 0)
        excluded = (F.SECURE_CORE | F.TOR) & ~wanted
        servers = SL.get_servers_with_features(servers, request_features=wanted, exclude_features=excluded)
        fastest = SL.get_fastest_server(SL.get_available_servers(servers, tier))
        if fastest is None:
            raise UserError("No server available for that choice")
        return fastest

    # ------------------------------------------------------------- connecting

    async def wait_for(self, kinds: set, timeout: float, old_conn=None):
        """Wait until the connector reaches one of `kinds` (or an error)."""
        loop = asyncio.get_running_loop()
        done = loop.create_future()
        backend = self

        class Waiter:
            def status_update(self, state):
                conn = getattr(state.context, "connection", None)
                kind = int(state.type)
                if old_conn is not None and conn is old_conn and kind != 4:
                    return
                if (kind in kinds or kind == 4) and not done.done():
                    done.set_result(kind)

        waiter = Waiter()
        backend.connector.register(waiter)
        try:
            return await asyncio.wait_for(done, timeout)
        finally:
            backend.connector.unregister(waiter)

    async def connect(self, target: dict) -> None:
        self.require_login()
        if self.server_list is None:
            raise UserError("The server list isn't loaded yet")
        server = self.pick(target)
        refresher = self.api.refresher
        await refresher.update_certificate_if_necessary()
        client_config = await refresher.get_up_to_date_client_config()
        vpn_server = self.connector.get_vpn_server(server, client_config)
        settings = await self.api.load_settings()
        old_conn = self.connector.current_connection
        self.pending_target = target
        self.reconnect_needed = False
        self.since_ms = 0
        waiting = asyncio.ensure_future(self.wait_for({2}, CONNECT_TIMEOUT, old_conn))
        await asyncio.sleep(0)
        starting = asyncio.ensure_future(self.connector.connect(vpn_server, protocol=settings.protocol))
        try:
            # Shielded: a cancel must not leave the connector halfway through a state change.
            await asyncio.shield(starting)
            kind = await waiting
        except asyncio.CancelledError:
            # The disconnect that cancelled this waits for the lock and then
            # takes the tunnel down, so the connector has to know about it first.
            self.pending_target = None
            waiting.cancel()
            await asyncio.gather(starting, return_exceptions=True)
            raise
        except asyncio.TimeoutError:
            self.pending_target = None
            await self.safe_disconnect()
            raise UserError("Connecting took too long") from None
        except Exception:
            self.pending_target = None
            if not waiting.done():
                waiting.cancel()
            await self.safe_disconnect()
            raise
        if kind == 4:
            self.pending_target = None
            reason = self.state_error  # disconnecting clears it
            await self.safe_disconnect()
            raise UserError(reason or "The VPN connection failed")

    def cancel_connects(self) -> None:
        for task in self.connects:
            task.cancel()

    async def safe_disconnect(self) -> None:
        try:
            await self.connector.disconnect()
        except Exception as exc:  # noqa: BLE001
            log.warning("disconnect: %s", exc)

    async def disconnect(self) -> None:
        if self.connector is None:
            return
        if isinstance(self.connector.current_state, self.mods["states"].Disconnected):
            return
        waiting = asyncio.ensure_future(self.wait_for({0}, DISCONNECT_TIMEOUT))
        await asyncio.sleep(0)
        try:
            await self.connector.disconnect()
            await waiting
        except asyncio.TimeoutError:
            raise UserError("Disconnecting took too long") from None

    async def connect_at_login(self, mode: str) -> None:
        """Connect once per login session; retry for a minute while the network comes up."""
        if mode not in ("fastest", "last") or not self.logged_in():
            return
        if not claim_session_once("proton-panel-autoconnect"):
            return
        if self.connector.is_connection_active:
            return
        target = self.last_target if mode == "last" and isinstance(self.last_target, dict) else {"type": "fastest"}
        deadline = time.monotonic() + 60
        while True:
            try:
                async with self.lock:
                    await self.connect(target)
                return
            except Exception as exc:  # noqa: BLE001
                if time.monotonic() > deadline:
                    self.error(f"Connecting at login failed: {exc}")
                    return
            await asyncio.sleep(5)

    # --------------------------------------------------------------- settings

    async def load_settings(self) -> None:
        s = await self.api.load_settings()
        self.settings = {
            "protocol": s.protocol,
            "killswitch": int(s.killswitch),
            "netshield": int(s.features.netshield),
            "portForwarding": bool(s.features.port_forwarding),
            "vpnAccelerator": bool(s.features.vpn_accelerator),
            "moderateNat": bool(s.features.moderate_nat),
            "ipv6": bool(s.ipv6),
        }
        self.protocols = []
        for group in ("generic", "protun"):
            try:
                for cls in self.connector.iter_available_protocols(group):
                    key = cls.get_key() if hasattr(cls, "get_key") else getattr(cls, "protocol", "")
                    if key and all(p["key"] != key for p in self.protocols):
                        self.protocols.append({"key": key, "label": self.protocol_label(key, cls)})
            except Exception:  # noqa: BLE001 - a backend that fails to load just isn't offered
                continue

    @staticmethod
    def protocol_label(key: str, cls=None) -> str:
        label = getattr(cls, "ui_protocol", "") if cls is not None else ""
        return clean(label or {"wireguard": "WireGuard", "openvpn-udp": "OpenVPN UDP",
                               "openvpn-tcp": "OpenVPN TCP", "protun-smart": "Smart",
                               "protun-tls": "Stealth"}.get(key, key), 32)

    async def set_setting(self, key: str, value) -> None:
        self.require_login()
        s = await self.api.load_settings()
        paid = key in ("netshield", "portForwarding", "vpnAccelerator", "moderateNat")
        if paid and self.tier() < 1:
            raise UserError("This setting needs a paid Proton VPN plan")
        if key == "netshield" and value in (0, 1, 2):
            s.features.netshield = value
        elif key == "killswitch" and value in (0, 1, 2):
            s.killswitch = value
        elif key == "protocol" and any(p["key"] == value for p in self.protocols):
            s.protocol = value
        elif key == "ipv6" and isinstance(value, bool):
            s.ipv6 = value
        elif key in ("portForwarding", "vpnAccelerator", "moderateNat") and isinstance(value, bool):
            attr = {"portForwarding": "port_forwarding", "vpnAccelerator": "vpn_accelerator",
                    "moderateNat": "moderate_nat"}[key]
            setattr(s.features, attr, value)
        else:
            raise UserError("Unknown setting")
        await self.api.save_settings(s)
        # Protocol and IPv6 only apply to the next connection.
        if key in ("protocol", "ipv6") and self.connector.is_connection_active:
            self.reconnect_needed = True
        await self.load_settings()
        self.snapshot()

    # --------------------------------------------------------------- account

    def require_login(self) -> None:
        if self.api is None:
            raise UserError(self.init_error or "Proton VPN is unavailable")
        if not self.logged_in():
            raise UserError("Sign in to Proton VPN first")

    async def logout(self) -> None:
        if self.api is None:
            return
        if self.connector.is_connection_active:
            await self.disconnect()
        try:
            await self.api.refresher.disable()
        except Exception:  # noqa: BLE001
            pass
        await self.api.logout()
        self.server_list = None
        self.settings, self.protocols = {}, []
        self.emit("countries", countries=[], tier=0)
        self.snapshot()

    # --------------------------------------------------------------- requests

    async def handle(self, line: bytes) -> None:
        try:
            msg = json.loads(line)
            if not isinstance(msg, dict):
                raise ValueError
            cmd = msg.get("cmd")
        except ValueError:
            self.error("Bad request")
            return
        task = asyncio.current_task()
        if cmd in ("connect", "reconnect", "autoconnect"):
            self.connects.add(task)
        try:
            if cmd == "snapshot":
                self.snapshot()
                self.emit_countries()
            elif cmd == "servers":
                self.emit_servers(country_code(msg.get("country")))
            elif cmd == "connect":
                target = parse_target(msg.get("target"))
                async with self.lock:
                    await self.connect(target)
            elif cmd == "reconnect":
                target = self.last_target if isinstance(self.last_target, dict) else {"type": "fastest"}
                async with self.lock:
                    await self.connect(parse_target(target))
            elif cmd == "disconnect":
                self.cancel_connects()  # or it would wait for them
                async with self.lock:
                    await self.disconnect()
            elif cmd == "set":
                async with self.lock:
                    await self.set_setting(str(msg.get("key", ""))[:32], msg.get("value"))
            elif cmd == "logout":
                self.cancel_connects()
                async with self.lock:
                    await self.logout()
            elif cmd == "autoconnect":
                await self.connect_at_login(str(msg.get("mode", "off")))
            else:
                raise UserError("Unknown command")
        except UserError as exc:
            self.error(str(exc))
        except Exception as exc:  # noqa: BLE001 - one bad request must not end the backend
            log.exception("%s failed", cmd)
            self.error(f"{cmd} failed: {exc}")
        finally:
            self.connects.discard(task)
            if cmd in ("connect", "reconnect", "disconnect"):
                self.snapshot()


class UserError(Exception):
    """A message meant for the panel."""


def country_code(value) -> str:
    code = str(value or "").upper()
    if not COUNTRY.match(code):
        raise UserError("Bad country code")
    return code


def parse_target(raw) -> dict:
    """Validate a connect target coming from the panel (or the last.json file)."""
    if not isinstance(raw, dict):
        raise UserError("Bad connect target")
    kind = raw.get("type")
    if kind == "fastest":
        target = {"type": "fastest"}
        if raw.get("country"):
            target = {"type": "country", "country": country_code(raw["country"])}
    elif kind == "country":
        target = {"type": "country", "country": country_code(raw.get("country"))}
    elif kind == "city":
        city = str(raw.get("city") or "")
        if not city or len(city) > 64 or not city.isprintable():
            raise UserError("Bad city")
        target = {"type": "city", "country": country_code(raw.get("country")), "city": city}
    elif kind == "server":
        name = str(raw.get("name") or "").upper()
        if not SERVER_NAME.match(name):
            raise UserError("Bad server name")
        target = {"type": "server", "name": name}
    else:
        raise UserError("Bad connect target")
    feature = raw.get("feature")
    if feature in ("p2p", "secure-core", "tor") and kind != "server":
        target["feature"] = feature
    return target


async def main() -> None:
    out = sys.stdout
    backend = Backend(out)
    loop = asyncio.get_running_loop()
    reader = asyncio.StreamReader(limit=64 * 1024)
    await loop.connect_read_pipe(lambda: asyncio.StreamReaderProtocol(reader), sys.stdin)
    await backend.start()
    tasks: set = set()
    while True:
        try:
            line = await reader.readline()
        except ValueError:  # a line over the limit
            backend.error("Request too large")
            continue
        if not line:
            break  # stdin closed: the shell went away
        if line.strip():
            task = loop.create_task(backend.handle(line))
            tasks.add(task)
            task.add_done_callback(tasks.discard)
    for task in tasks:
        task.cancel()
    await backend.shutdown()


if __name__ == "__main__":
    logging.basicConfig(level=logging.WARNING, stream=sys.stderr, format="proton-panel: %(message)s")
    # stdout is the protocol channel: libraries that print go to stderr instead.
    sys.stdout = os.fdopen(os.dup(1), "w", buffering=1, encoding="utf-8")
    os.dup2(2, 1)
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
    os._exit(0)
