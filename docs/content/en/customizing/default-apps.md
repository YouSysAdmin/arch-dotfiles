---
title: "Default apps"
description: "Which app opens folders, links, PDFs and images, and how to change it."
weight: 30
---

Folders open in Luciole, links and PDFs in Firefox, images in imv, audio files in a
[background mpv](/desktop/media/#music-in-the-background).

Open and Save dialogs are Luciole's too, through the FileChooser portal
(`config/xdg-desktop-portal/hyprland-portals.conf`, GTK's dialog when Luciole is missing). Firefox
uses the portal by the policy in `/etc/firefox/policies/policies.json` (`system/base`), a default
you can change in `about:config` (`widget.use-xdg-desktop-portal.file-picker`).

Text files and folders can also open in `dk` (Duck Editor in the launcher and in Open With). It
runs in the terminal, and it's the default for text where no other editor is set.

To change one, use the app's "set as default" or:

```sh
xdg-mime default <app>.desktop <type>     # e.g. xdg-mime default org.gnome.Evince.desktop application/pdf
```

That goes in your `~/.config/mimeapps.list` and wins over the defaults.
