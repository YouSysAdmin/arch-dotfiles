---
title: "Battery and power"
description: "Low battery warnings, power profiles on battery and plugged in, the charge limit."
weight: 70
---

On laptops the battery widget opens the battery panel: charge, time left, the power profile, and
where the hardware has it, the charge limit.

![Battery panel](/screenshots/battery.webp)

Next to the bar icon there can be the charge only when it's low (20% and below, the default), the
charge, the time left (until full while charging), both or nothing: Settings → Battery → In the
bar, `shell.battery_label` in settings.lua. The icon turns yellow at 20% and red at 10% either way.

## Automatic

A notification comes at 20% and a critical one at 10% (it goes away when you plug in), and Power
saver turns on at 20% on battery. Plugging in switches back to the profile you had. A profile can
also be set for unplugging and for plugging in.

The critical notification can come with a sound, or with a suspend, hibernate or power off a
minute later (the notification says so). Plugging in within that minute cancels it. Hibernate
writes the session to a swapfile on the disk (inside LUKS when the disk is encrypted) and needs
no charge while off. `./install` creates that swapfile on laptops with Btrfs: the `@swap`
subvolume at `/swap`, the size of the RAM, left out of snapshots. zram stays the swap in use.
Without the swapfile, Hibernate suspends instead.

All of it is in Settings → Battery (the battery panel's "Automatic…" opens it), `power` in
settings.lua. A profile you pick yourself after an automatic switch is left alone.

![Settings → Battery](/screenshots/battery-settings.webp)

## Headphones, mice, keyboards

A notification comes when one of them is down to 20%, once until you charge it. It works for devices
that report their charge: most Bluetooth ones, and mice and keyboards with a receiver that Linux
knows. Settings → Battery → Devices, `power.device_warning` in settings.lua, 0 turns it off.

## ASUS laptops

asusd switches profiles by power source itself (Quiet on battery, Performance plugged in, by
default), so the two choices are handed to it (`asusctl profile get` shows them), and Leave / Back
keep asusd's. The ASUS panel (launcher) has keyboard lighting and the firmware options. See
[Hardware](/hardware/asus-g614ju/).
