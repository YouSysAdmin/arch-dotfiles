---
title: "Boot"
description: "Kernel parameters, the fallback entry and the Plymouth password screen."
weight: 80
---

- `kernel-params/base` (`quiet splash ...`) and the profile's parameters go into the default
  systemd-boot entry only. The fallback entry stays untouched: its initramfs is built without
  autodetect and without Plymouth (`system/base/etc/mkinitcpio.d/linux.preset`), the way back when
  something breaks.
- **Plymouth** (`bin/install-plymouth.sh`): a script theme in the current colors with the disk
  password prompt. The theme is baked into the initramfs, so run the script again after changing
  the desktop theme or the logo. The logo is `~/.config/plymouth/logo.png`, else
  `~/.config/plymouth/logo.txt`, else `misc/plymouth/logo.txt`. All text there must be ASCII: the
  label plugin decodes with `mbrtowc()` and the initramfs has no UTF-8 locale. systemd's question
  ("Please enter passphrase...") is shown only with more than one encrypted disk.
- Don't test Plymouth on a running session: it grabs the display.
