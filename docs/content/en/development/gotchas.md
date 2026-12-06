---
title: "Gotchas"
description: "Things that went wrong once and shouldn't again."
weight: 120
---

- **Never run `udevadm trigger` for drm on a live session.** It re-probes the GPUs and froze the
  laptop, and the hard reboot truncated files being written. After a hard reboot, look for empty
  files: `find . -size 0 -not -path './.git/*'`.
- `pacman -Rns` can take dependencies other tools need (it once removed python-gobject, which
  broke powerprofilesctl). Real runtime needs belong in `packages/*.txt`.
- The repo's quickshell build can lag behind a Qt update and warn about it in `qs log`.
