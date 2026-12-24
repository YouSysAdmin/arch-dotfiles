---
title: "Hardware"
description: "Hardware profiles: what a supported model gets on top of the generic setup."
weight: 70
icon: server
---

Everything outside the hardware profiles is generic: monitors get their preferred mode (a laptop's
built-in panel drops to 60 Hz when it has that), the display panel lists whatever rates and scales
each monitor offers, and controls for hardware a machine doesn't have hide themselves (ASUS
options without `asusctl`, Graphics without `gpu-mode`, the battery widget on a desktop).

## Profiles

A profile is picked by the DMI product name, in both `bin/lib.sh` and
`config/hypr/hardware.lua`. It can have:

- `packages/<profile>.txt`: extra packages
- `system/<profile>/`: files copied into `/` (udev rules, modprobe options, services, ...)
- `kernel-params/<profile>`: kernel parameters for the default boot entry
- `config/hypr/hardware/<profile>.lua`: settings overrides and extra keybindings.

To add a machine, add a match line in both places and whichever of those files it needs.

Profiles so far:

- [ASUS ROG Strix G16 (G614JU)](/hardware/asus-g614ju/), `laptop-asus-hybrid`.

Besides hardware profiles there are feature profiles, picked from what the system has. They use the
same `packages/<profile>.txt` and `system/<profile>/`:

- `btrfs` when `/` is on Btrfs: snapper, snap-pac, `snapshot-rollback`.
- `gpu-intel`, `gpu-amd`, `gpu-nvidia` by the GPUs on the PCI bus: Vulkan and video decoding for
  Intel, Vulkan for AMD, `nvidia-open` for NVIDIA. A machine with several gets all of them.

`nvidia-open` needs a Turing card (GTX 16xx, RTX 20xx) or newer. An older one stays on nouveau, and
the install says so. A hardware profile lists its own drivers, so the `gpu-*` profiles don't apply
next to one.
