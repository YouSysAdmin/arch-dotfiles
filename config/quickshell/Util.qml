pragma Singleton

// Paths and small helpers shared by the shell and its plugins.
//   Util.state("x.json")     $XDG_STATE_HOME/x.json (~/.local/state)
//   Util.runtime("x.json")   $XDG_RUNTIME_DIR/x.json (/tmp without it)
//   Util.bin("user-dir")     ~/.local/bin/user-dir (misc/bin in the repo)
//   Util.fileUrl(path)       an absolute path as a file:// URL ("#", "?", "%" encoded)
//   Util.iconUrl(icon)       an icon name or path as an Image source
//   Util.copy(text)          to the clipboard (wl-copy)
//   Util.list(x)             x as a list of strings, [] when it's no list
//   Util.validUrl(url, ["https"])   whether an outside URL is safe to pass on

import Quickshell
import QtQuick

Singleton {
  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || home + "/.local/state"
  readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
  readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"

  function state(name) { return stateDir + "/" + name; }
  function runtime(name) { return runtimeDir + "/" + name; }
  function bin(name) { return home + "/.local/bin/" + name; }

  function fileUrl(path) { return "file://" + String(path).split("/").map(encodeURIComponent).join("/"); }

  // A theme icon name, an absolute path or a file:// URL. "" when there's none.
  function iconUrl(icon) {
    if (!icon) return "";
    if (icon.startsWith("file://")) return icon;
    if (icon.startsWith("/")) return fileUrl(icon);
    return Quickshell.iconPath(icon, true);
  }

  // A list of names from settings (hypr-settings.json): anything that's no
  // list (a typo in settings-local.lua, a string) counts as empty.
  function list(x) { return Array.isArray(x) ? x.map(String) : []; }

  // As a separate argv entry after "--", so the text is never parsed by a shell.
  function copy(text) {
    Quickshell.execDetached(["wl-copy", "--", String(text)]);
  }

  // A URL from outside (clipboard, calendar, MPRIS) before it goes to a program
  // or an Image: one of `schemes`, at most `maxLength` long, no whitespace or
  // control characters. http(s) needs a host, file an absolute path.
  function validUrl(url, schemes, maxLength) {
    if (typeof url !== "string" || url.length === 0 || url.length > (maxLength || 2048)) return false;
    if (/[\s\x00-\x1f\x7f]/.test(url)) return false;
    const m = url.match(/^([a-z]+):\/\/(.*)$/i);
    if (!m || !schemes.includes(m[1].toLowerCase())) return false;
    return m[1].toLowerCase() === "file" ? m[2].startsWith("/") : /^[^\/?#]+/.test(m[2]);
  }
}
