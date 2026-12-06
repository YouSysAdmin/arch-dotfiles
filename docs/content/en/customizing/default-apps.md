---
title: "Default apps"
description: "Which app opens folders, links, PDFs and images, and how to change it."
weight: 30
---

Folders open in Thunar, links and PDFs in Firefox, images in imv, audio files in a
[background mpv](/desktop/media/#music-in-the-background).

To change one, use the app's "set as default" or:

```sh
xdg-mime default <app>.desktop <type>     # e.g. xdg-mime default org.gnome.Evince.desktop application/pdf
```

That goes in your `~/.config/mimeapps.list` and wins over the defaults.
