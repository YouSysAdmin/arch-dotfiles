---
title: "Media and camera"
description: "Links and music in mpv, playlists, and your webcam in a bubble on top."
weight: 60
---

The media widget and panel show what's playing in any player that speaks MPRIS, with the media
keys working on it.

![The media widget in the bar and its panel](/screenshots/media.webp)

## Play a link

**Play link** in the launcher plays the URL in the clipboard with mpv: YouTube and anything else
yt-dlp knows, at most 1080p. **Play link as audio** plays only the sound.

## Music in the background

Audio files you open (Files, `xdg-open`) play in one mpv without a window, controlled from the
media widget and panel or the media keys. Opening another replaces what's playing. **Play music**
in the launcher plays your Music folder shuffled, **Stop music** quits.

In a terminal:

```sh
play-audio <files or folders>
play-audio --add <files>       # queue them
play-audio --stop
```

## Playlists

Playlists are `.m3u` files in `Music/Playlists`: one file, folder or link per line, `#` for
comments (a YouTube playlist link counts as one line, and links play as sound only). Each shows in
the launcher as **Play: &lt;name&gt;**, and opening one in Files works too. **Add link to playlist**
in the launcher adds the link you copied to `Links.m3u` (Settings → Apps → Music changes which).

## Camera bubble

From the launcher: your webcam in a small square on top of every window and workspace, for streams
and screen recordings. It opens in a corner without taking the keyboard, in the camera's smallest
mode that's still sharp at that size. Move it with SUPER + drag, and pick it in the launcher again
(or press q in it) to close it.

Size, corner, shape (square or circle), resolution (auto, or one the camera has, like
`1280x720`), mirror and device are in Settings → Apps (`camera_*` in settings.lua). In a terminal:
`camera-bubble`.
