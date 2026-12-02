# Hardware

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

## `laptop-asus-hybrid`: ASUS ROG Strix G16 (G614JU)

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
- The **ASUS** panel (launcher) has the performance profile on AC and on battery, keyboard
  lighting and the firmware options (boot sound, panel overdrive, CPU and NVIDIA power limits).
  The battery panel has the charge limit and Graphics.

### Idle power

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

### How the GPU switch works

`/usr/local/bin/gpu-mode request integrated|hybrid|cancel` records the switch (the panel runs it
through pkexec, and `50-gpu-mode.rules` allows that without a password for wheel users), and
`gpu-mode.service` applies it while shutting down, after the session is gone: it unloads the
NVIDIA driver and writes the firmware's `dgpu_disable`. supergfxctl, which used to do this, is
deprecated upstream. By hand, from a tty with Hyprland logged out:

```sh
sudo modprobe -r nvidia_drm nvidia_modeset nvidia_uvm nvidia
asusctl armoury set dgpu_disable 1   # 0 to turn it back on, then reboot
```
