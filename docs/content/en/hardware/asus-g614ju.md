---
title: "ASUS ROG Strix G16 (G614JU)"
description: "The laptop-asus-hybrid profile: GPU MUX, idle power, the dGPU switch, the panel's color profile."
weight: 10
---

Intel Raptor Lake iGPU and NVIDIA RTX 4050 (`nvidia-open`).

- **Set the GPU MUX to hybrid (Optimus) mode.** A firmware setting the install doesn't change. In
  mode 0 the internal panel is wired to the NVIDIA GPU.
  ```sh
  cat /sys/class/firmware-attributes/asus-armoury/attributes/gpu_mux_mode/current_value  # 1 = hybrid, 0 = dGPU only
  echo 1 | sudo tee /sys/class/firmware-attributes/asus-armoury/attributes/gpu_mux_mode/current_value  # then reboot
  ```
- Hyprland uses only the iGPU (`AQ_DRM_DEVICES` in `config/uwsm/env-hyprland`). Run apps on the
  dGPU with `prime-run <app>` (Hybrid mode only). If an external monitor on an NVIDIA-wired port
  stays black, add `/dev/dri/dgpu` to `AQ_DRM_DEVICES`.
- `config/hypr/hardware/laptop-asus-hybrid.lua`: panel scale 1 (Hyprland's automatic choice is
  1.5) and the fan key (Fn+F5) cycling asusctl's performance profile.
- **Color profile:** `config/hypr/hardware/icc/BOE-NE160WUM-NX2.icm` is ASUS's factory profile for
  the 1200p panel (BOE NE160WUM-NX2, EDID `BOE0B33`): `G614JV_8086_E5090B33.icm` from ASUS's ICM
  package for the G614JV (same panel; `8086` = on the Intel GPU, `E5090B33` = the panel's EDID
  vendor and product), `https://dlcdn-rogboxbu1.asus.com/pub/ASUS/APService/Gaming/SYS/ROGS/19128-H97T5E-c8c4756456d76c84a7ed6c3d8d050c8b.zip`.
  It's matched by the panel's model, not the output, since other G614J* models ship a 2560x1600
  panel. The package's `_CMDEF` (Windows MHC2) and `ASUS_sRGB`/`DisplayP3`/`DCIP3` (GameVisual
  targets) profiles aren't used. Off: Settings → Display → Color profiles. Hyprland logs nothing
  when a profile loads fine (set `debug.disable_logs = false` to see "Begin ICC load"), and shows an
  error on screen when it can't.
- The **ASUS** panel (launcher) has the performance profile on AC and on battery, keyboard
  lighting and the firmware options (boot sound, panel overdrive, CPU and NVIDIA power limits).
  The battery panel has the charge limit and Graphics.

## Idle power

Out of the box this laptop idles at ~28 W: the firmware claims PCIe ASPM is unsupported, so the
SSD, GPU, Thunderbolt and Ethernet links stay active and the CPU package never gets below PC2.
Three fixes take it to ~12.5 W (60 Hz, 35% brightness):

1. `kernel-params/laptop-asus-hybrid`: `pcie_aspm=force pcie_aspm.policy=powersupersave` (SSD link
   in L1, about -1.5 W). If the laptop misbehaves with it, boot "Arch Linux (fallback)" (hold Space
   while booting). That entry has none of these parameters.
2. `system/laptop-asus-hybrid/.../81-runtime-pm.rules`: Ethernet and the Thunderbolt USB controller
   runtime-suspend when unused (about -6 W, reaches PC6).
3. **Integrated mode (dGPU off).** The GPU's root port can't do ASPM and the firmware has no RTD3,
   so a powered dGPU keeps the platform awake (about -7 W when off). Switch it in the battery panel
   under **Graphics** (Integrated / Hybrid): it asks, then reboots now or at the next reboot.
   `prime-run` and games need Hybrid.

Package C-states: `sudo cat /sys/kernel/debug/pmc_core/package_cstate_show`.

## How the GPU switch works

`/usr/local/bin/gpu-mode request integrated|hybrid|cancel` records the switch (the panel runs it
through pkexec, and `50-gpu-mode.rules` allows that without a password for wheel users), and
`gpu-mode.service` applies it while shutting down, after the session is gone: it unloads the
NVIDIA driver and writes the firmware's `dgpu_disable`. supergfxctl, which used to do this, is
deprecated upstream. By hand, from a tty with Hyprland logged out:

```sh
sudo modprobe -r nvidia_drm nvidia_modeset nvidia_uvm nvidia
asusctl armoury set dgpu_disable 1   # 0 to turn it back on, then reboot
```
