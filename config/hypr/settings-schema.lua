-- What the settings panel (Quickshell, SUPER+CTRL+S) shows and how. Values and
-- defaults stay in hypr/settings.lua. This only describes fields that are safe
-- to change from a form. Every key here must exist in settings.lua's defaults
-- (checked on load, mismatches show at the top of the panel).
--
-- Field types:
--   bool                                   switch
--   number   min, max, step                 slider
--   choice   options = { "a", "b", ... }    buttons. An option can also be
--            { value = v, label = "..." } (v may be false or a number)
--   string                                 text field, applied on Enter
--   text                                   multi-line text, full width, one entry
--            per line. Applied when the field loses focus or on Ctrl+Enter
--   bar      options = widget names         the bar layout editor (left / center /
--            right / hidden / disabled lists, plugin:<id> allowed too)
-- `note` is a hint shown under the label.
--
-- Layout: `pages` (in order) are the panel's sidebar. Each group below lands on
-- the page named by `page`, under its `title`, in the order listed. `id` is the
-- settings.lua table its fields belong to, so a group can be moved to another
-- page without touching settings.lua or the values saved by the panel. The
-- System page also shows machine state (passwordless sudo, snapshots).
-- options_from = "laptop_rates": the options are "Default" plus the refresh
-- rates the built-in panel offers (filled in by settings.lua). The field is
-- hidden on machines without one. requires = "battery": hidden on machines
-- without a battery, "fprintd": without fprintd (a page left with no groups is
-- hidden too).

-- Plugins add pages of their own: <plugin>/settings.lua, same field types without
-- `bar` (docs/content/en/development/plugins.md).

return {
  pages = {
    { id = "appearance", title = "Appearance", icon = "󰏘" },
    { id = "fonts", title = "Fonts", icon = "󰛖" },
    { id = "bar", title = "Bar", icon = "󰍜" },
    { id = "clock", title = "Clock and calendar", icon = "󰃭" },
    { id = "notes", title = "Notes and timer", icon = "󰠮" },
    { id = "clipboard", title = "Clipboard", icon = "󰅍" },
    { id = "display", title = "Display", icon = "󰍹" },
    { id = "capture", title = "Screen capture", icon = "󰄀" },
    { id = "lock", title = "Lock screen", icon = "󰌾" },
    { id = "workspaces", title = "Workspaces", icon = "󰕰" },
    { id = "power", title = "Battery", icon = "󰁹" },
    { id = "firewall", title = "Firewall", icon = "󰒃" },
    { id = "keyboard", title = "Keyboard", icon = "󰌌" },
    { id = "touchpad", title = "Touchpad and pointer", icon = "󰟸" },
    { id = "apps", title = "Apps", icon = "󰀻" },
    { id = "system", title = "System", icon = "󰒃" },
  },

  {
    page = "appearance", id = "appearance", title = "Windows",
    fields = {
      { key = "gaps_in", type = "number", label = "Gaps between windows", min = 0, max = 30, step = 1 },
      { key = "gaps_out", type = "number", label = "Gaps at screen edges", min = 0, max = 40, step = 1 },
      { key = "border_size", type = "number", label = "Border width", min = 0, max = 6, step = 1 },
      { key = "rounding", type = "number", label = "Corner radius", min = 0, max = 20, step = 1 },
      { key = "animations", type = "bool", label = "Animations" },
      { key = "terminal_opacity", type = "string", label = "Terminal opacity", note = "active and inactive, e.g. 0.97 0.9" },
      { key = "files_opacity", type = "string", label = "File manager opacity", note = "active and inactive; empty: as the terminal" },
      { key = "folder_color", type = "string", label = "Folder icons", note = "auto (closest to the accent), blue, or a color from folder-icons --colors" },
    },
  },
  {
    page = "fonts", id = "fonts", title = "Families",
    fields = {
      { key = "sans", type = "string", label = "Sans-serif" },
      { key = "serif", type = "string", label = "Serif" },
      { key = "mono", type = "string", label = "Monospace" },
      { key = "emoji", type = "string", label = "Emoji" },
      { key = "ui_size", type = "number", label = "GTK interface size", min = 8, max = 20, step = 1 },
    },
  },
  {
    page = "fonts", id = "fonts", title = "Rendering",
    fields = {
      { key = "antialias", type = "choice", label = "Antialiasing", note = "rgb/bgr: subpixel", options = { "grayscale", "rgb", "bgr", "none" } },
      { key = "hinting", type = "choice", label = "Hinting", options = { "none", "slight", "medium", "full" } },
      { key = "embedded_bitmaps", type = "bool", label = "Embedded bitmaps", note = "pixel glyphs some fonts carry for small sizes" },
      { key = "stem_darkening", type = "bool", label = "Stem darkening", note = "thicker thin strokes, applies after the next login" },
    },
  },
  {
    page = "bar", id = "shell", title = "Widgets",
    fields = {
      { key = "bar", type = "bar", label = "Widgets", note = "pick one, then move it. Hidden: off the bar, its panel, keys and plugin keep working. Disabled: off entirely, a plugin isn't loaded",
        options = { "workspaces", "minimized", "clock", "media", "updates", "notifications", "capture", "notes", "timer", "tray", "keyboard",
                    "network", "bluetooth", "volume", "display", "battery", "plugins" } },
    },
  },
  {
    page = "bar", id = "shell", title = "Look",
    fields = {
      { key = "bar_height", type = "number", label = "Height", min = 20, max = 40, step = 1 },
      { key = "font", type = "string", label = "Font" },
      { key = "font_size", type = "number", label = "Font size", min = 8, max = 20, step = 1 },
    },
  },
  {
    page = "bar", id = "shell", title = "Updates",
    fields = {
      { key = "update_check_minutes", type = "number", label = "Update check every (min)", min = 5, max = 240, step = 5 },
    },
  },
  {
    page = "clock", id = "shell", title = "Clock",
    fields = {
      { key = "clock_format", type = "string", label = "Format", note = "Qt date format, e.g. dddd HH:mm" },
      { key = "clock_format_long", type = "string", label = "Format (right-clicked)" },
      { key = "clock_locale", type = "string", label = "Locale", note = "e.g. en_US, uk_UA" },
    },
  },
  {
    page = "clock", id = "shell", title = "Calendar",
    fields = {
      { key = "calendar_week_start", type = "choice", label = "Week starts on",
        options = { { value = 1, label = "Monday" }, { value = 0, label = "Sunday" }, { value = 6, label = "Saturday" } } },
      { key = "calendar_week_numbers", type = "bool", label = "Week numbers" },
      { key = "calendar_urls", type = "text", label = "Links", note = "One .ics link or file per line (Google: secret address in iCal format)" },
      { key = "calendar_agenda_days", type = "number", label = "Agenda days", note = "today and the days after it", min = 1, max = 31, step = 1 },
      { key = "calendar_remind_minutes", type = "number", label = "Reminder (min before)", note = "0 turns it off", min = 0, max = 60, step = 5 },
    },
  },
  {
    page = "notes", id = "shell", title = "Notes",
    fields = {
      { key = "notes_count", type = "number", label = "How many", note = "one dot each", min = 1, max = 9, step = 1 },
      { key = "notes_dir", type = "string", label = "Folder", note = "empty: Documents/Notes" },
      { key = "notes_width", type = "number", label = "Width", min = 280, max = 900, step = 20 },
      { key = "notes_height", type = "number", label = "Height", min = 200, max = 800, step = 20 },
      { key = "notes_remote_images", type = "bool", label = "Remote images", note = "load https:// images in the view" },
    },
  },
  {
    page = "clipboard", id = "shell", title = "Clipboard history",
    fields = {
      { key = "clipboard_max_items", type = "number", label = "Entries kept", min = 10, max = 1000, step = 10 },
      { key = "clipboard_clear", type = "choice", label = "Empty", note = "the history and the clipboard",
        options = { { value = "never", label = "Never" }, { value = "logout", label = "At logout" }, { value = "shutdown", label = "At shutdown" } } },
      { key = "clipboard_clear_minutes", type = "number", label = "Empty after (min)", note = "since the last copy, 0 turns it off", min = 0, max = 240, step = 5 },
    },
  },
  {
    page = "notes", id = "shell", title = "Timer",
    fields = {
      { key = "timer_sound", type = "string", label = "Sound", note = "a sound file played when a countdown ends. Empty: silent" },
    },
  },
  {
    page = "display", id = "monitors", title = "Laptop panel",
    fields = {
      { key = "laptop_refresh", type = "choice", label = "Laptop panel at login", note = "Default: the panel's own rate",
        options_from = "laptop_rates" },
      { key = "color_profiles", type = "bool", label = "Color profiles", note = "the panel's ICC profile, when the hardware profile or settings have one" },
    },
  },
  {
    page = "display", id = "monitors", title = "Monitors",
    fields = {
      { key = "vrr", type = "choice", label = "Variable refresh rate", note = "for monitors not set in the display panel",
        options = { { label = "Off", value = 0 }, { label = "Always", value = 1 }, { label = "Fullscreen", value = 2 } } },
      { key = "color", type = "choice", label = "Wide-gamut monitors", note = "for monitors not set in the display panel",
        options = { { label = "sRGB", value = "srgb" }, { label = "Wide (EDID)", value = "edid" } } },
      { key = "hdr_mode", type = "choice", label = "Brightness range", note = "HDR is switched per monitor in the display panel",
        options = { { label = "Monitor (EDID)", value = "hdredid" }, { label = "Hyprland", value = "hdr" } } },
      { key = "sdr_luminance", type = "number", label = "SDR white", note = "nits, for monitors not adjusted in the panel yet", min = 80, max = 400, step = 10 },
      { key = "sdr_saturation", type = "number", label = "SDR saturation", min = 0.5, max = 1.5, step = 0.05 },
    },
  },
  {
    page = "display", id = "nightlight", title = "Night light",
    fields = {
      { key = "schedule", type = "bool", label = "On a schedule", note = "SUPER+CTRL+M switches it by hand" },
      { key = "start", type = "string", label = "Turns on at", note = "HH:MM" },
      { key = "stop", type = "string", label = "Turns off at", note = "HH:MM" },
      { key = "temperature", type = "number", label = "Warmth", note = "K: lower is warmer", min = 2500, max = 6000, step = 100 },
    },
  },
  {
    -- The capture panel's switches (sound, microphone, frame rate) win over these.
    page = "capture", id = "screenrecord", title = "Recording",
    fields = {
      { key = "audio", type = "bool", label = "System sound" },
      { key = "microphone", type = "bool", label = "Microphone" },
      { key = "fps", type = "choice", label = "Frame rate", options = { { value = 30, label = "30" }, { value = 60, label = "60" } } },
      { key = "quality", type = "choice", label = "Quality",
        options = { "medium", "high", { value = "very_high", label = "very high" }, "ultra" } },
      { key = "codec", type = "choice", label = "Codec", note = "h264 plays everywhere",
        options = { "h264", "hevc", "av1", "auto" } },
    },
  },
  {
    page = "lock", id = "lock", title = "Lock screen",
    fields = {
      { key = "background", type = "choice", label = "Background", note = "applies at the next lock",
        options = { "screenshot", "wallpaper", "color", "image" } },
      { key = "image", type = "string", label = "Image", note = "for background = image, e.g. ~/Pictures/lock.png" },
      { key = "blur_passes", type = "number", label = "Blur", note = "0 turns it off", min = 0, max = 6, step = 1 },
      { key = "brightness", type = "number", label = "Brightness", min = 0.1, max = 1, step = 0.05 },
      { key = "clock_format", type = "string", label = "Clock format", note = "date(1) format, e.g. %H:%M. Empty: 24-hour time" },
      { key = "fingerprint", type = "bool", label = "Fingerprint unlock", note = "set up with `dotfiles fingerprint`", requires = "fprintd" },
    },
  },
  {
    page = "lock", id = "idle", title = "When idle",
    fields = {
      { key = "dim", type = "number", label = "Dim the screen after", note = "minutes, 0: never", min = 0, max = 30, step = 0.5 },
      { key = "dim_to", type = "number", label = "Dim to", note = "percent", min = 1, max = 50, step = 1 },
      { key = "lock", type = "number", label = "Lock after", note = "minutes, 0: never", min = 0, max = 60, step = 0.5 },
      { key = "screen_off", type = "number", label = "Screen off after", note = "minutes, 0: never", min = 0, max = 60, step = 0.5 },
      { key = "suspend", type = "number", label = "Suspend after", note = "minutes, 0: never", min = 0, max = 240, step = 5 },
    },
  },
  {
    page = "workspaces", id = "shell", title = "Bar",
    fields = {
      { key = "workspaces_shown", type = "number", label = "Workspaces always shown", min = 1, max = 10, step = 1 },
    },
  },
  {
    page = "workspaces", id = "desks", title = "Desks",
    fields = {
      { key = "enabled", type = "bool", label = "Desks", note = "named sets of workspaces and their windows. Off: no desk icon, nothing opens at login" },
      { key = "restore", type = "choice", label = "At login", note = "Last: opens the desk open when you logged out",
        options = { { value = "last", label = "Last" }, { value = "off", label = "Nothing" } } },
      { key = "close_on_switch", type = "bool", label = "Close the windows open now", note = "off: a desk opens next to them" },
      { key = "save_on_leave", type = "bool", label = "Save the desk you leave", note = "its windows as they are, before they close" },
      { key = "window_wait", type = "number", label = "Wait for a window", note = "seconds, then the rest of that workspace is skipped", min = 5, max = 60, step = 5 },
    },
  },
  {
    page = "firewall", id = "firewall", title = "Incoming connections",
    fields = {
      { key = "enabled", type = "bool", label = "Firewall", note = "drops connections nobody asked for" },
      { key = "ping", type = "bool", label = "Answer ping" },
      { key = "log", type = "bool", label = "Log blocked", note = "dotfiles firewall shows them" },
      { key = "open", type = "text", label = "Open everywhere", note = "ssh, localsend, kdeconnect, syncthing, mdns, web, 8080/tcp" },
      { key = "networks", type = "text", label = "Open on some networks", note = "e.g. Home Wi-Fi: localsend 22/tcp" },
      { key = "interfaces", type = "text", label = "Trusted interfaces", note = "everything allowed, br-* matches br-anything" },
    },
  },
  {
    page = "power", id = "shell", title = "In the bar",
    fields = {
      { key = "battery_label", type = "choice", label = "Next to the icon", note = "Low: the % at 20% and below, on battery. Time: left, or until full while charging", requires = "battery", options = {
        { value = "low", label = "Low" }, { value = "percent", label = "%" }, { value = "time", label = "Time" },
        { value = "both", label = "Both" }, { value = "none", label = "Off" } } },
    },
  },
  {
    page = "power", id = "power", title = "Alerts",
    fields = {
      { key = "battery_warning", type = "number", label = "Low battery warning at", note = "percent, 0: off", min = 0, max = 50, step = 5, requires = "battery" },
      { key = "battery_critical", type = "number", label = "Critical warning at", note = "percent, 0: off", min = 0, max = 30, step = 1, requires = "battery" },
      { key = "critical_action", type = "choice", label = "With the critical warning", note = "Suspend, Hibernate, Power off: a minute later, unless plugged in", requires = "battery", options = {
        { value = "none", label = "Nothing" }, { value = "sound", label = "Sound" },
        { value = "suspend", label = "Suspend" }, { value = "hibernate", label = "Hibernate" },
        { value = "poweroff", label = "Power off" } } },
    },
  },
  {
    page = "power", id = "power", title = "Power profile",
    fields = {
      { key = "saver_below", type = "number", label = "Power saver on battery below", note = "percent, 0: off", min = 0, max = 50, step = 5, requires = "battery" },
      { key = "on_battery", type = "choice", label = "When unplugged", note = "ASUS: asusd switches it (Leave: as set there)", requires = "battery", options = {
        { value = "", label = "Leave" }, { value = "power-saver", label = "Power saver" },
        { value = "balanced", label = "Balanced" }, { value = "performance", label = "Performance" } } },
      { key = "on_ac", type = "choice", label = "When plugged in", note = "Back: the profile before the switch. ASUS: asusd switches it", requires = "battery", options = {
        { value = "", label = "Back" }, { value = "power-saver", label = "Power saver" },
        { value = "balanced", label = "Balanced" }, { value = "performance", label = "Performance" } } },
    },
  },
  {
    page = "keyboard", id = "keyboard", title = "Layouts",
    fields = {
      { key = "layouts", type = "string", label = "Layouts", note = "xkb layouts, comma separated" },
      { key = "variants", type = "string", label = "Variants", note = "one per layout, comma separated" },
      { key = "options", type = "string", label = "xkb options", note = "e.g. grp:caps_toggle (layout switch key)" },
      { key = "layout_per_window", type = "bool", label = "Layout per window", note = "each window remembers its own layout" },
      { key = "main_mod", type = "choice", label = "Main modifier", note = "for all shortcuts. ALT: SUPER and ALT trade places (VMs, remote sessions)",
        options = { { label = "SUPER", value = "SUPER" }, { label = "ALT", value = "ALT" } } },
    },
  },
  {
    page = "keyboard", id = "keyboard", title = "Typing",
    fields = {
      { key = "repeat_rate", type = "number", label = "Repeat rate", note = "keys per second", min = 10, max = 80, step = 1 },
      { key = "repeat_delay", type = "number", label = "Repeat delay", note = "ms before repeating starts", min = 100, max = 1000, step = 25 },
      { key = "numlock", type = "bool", label = "Num Lock on at start" },
    },
  },
  {
    page = "touchpad", id = "touchpad", title = "Touchpad",
    fields = {
      { key = "natural_scroll", type = "bool", label = "Natural scrolling" },
      { key = "scroll_factor", type = "number", label = "Scroll speed", min = 0.1, max = 2, step = 0.05 },
      { key = "clickfinger", type = "bool", label = "Two-finger click is right click" },
      { key = "disable_while_typing", type = "bool", label = "Disable while typing" },
      { key = "disable_while_typing_in_games", type = "bool", label = "Disable while typing in games", note = "off lets WASD and touchpad aiming work together" },
    },
  },
  {
    page = "touchpad", id = "touchpad", title = "Pointer",
    fields = {
      { key = "sensitivity", type = "number", label = "Pointer speed", note = "all pointing devices", min = -1, max = 1, step = 0.05 },
    },
  },
  {
    page = "apps", id = "shell", title = "Camera bubble",
    fields = {
      { key = "camera_size", type = "number", label = "Size", note = "the launcher's Camera bubble, in px", min = 120, max = 600, step = 20 },
      { key = "camera_corner", type = "choice", label = "Corner", options = { "top-left", "top-right", "bottom-left", "bottom-right" } },
      { key = "camera_shape", type = "choice", label = "Shape", options = { "square", "circle" } },
      { key = "camera_resolution", type = "string", label = "Resolution", note = "auto, or one the camera has, e.g. 1280x720" },
      { key = "camera_mirror", type = "bool", label = "Mirror", note = "like a mirror, as you see yourself" },
      { key = "camera_device", type = "string", label = "Device", note = "e.g. /dev/video2. Empty: the first camera" },
    },
  },
  {
    page = "apps", id = "shell", title = "Music",
    fields = {
      { key = "music_playlist", type = "string", label = "Playlist for links", note = "the launcher's Add link to playlist: <Music>/Playlists/<name>.m3u" },
    },
  },
  {
    page = "apps", id = "apps", title = "Default apps",
    fields = {
      { key = "terminal", type = "string", label = "Terminal", note = "SUPER+RETURN (current directory), SUPER+SHIFT+RETURN (home)" },
      { key = "browser", type = "string", label = "Browser", note = "SUPER+SHIFT+B" },
      { key = "files", type = "string", label = "File manager", note = "SUPER+SHIFT+F" },
      { key = "editor", type = "string", label = "Editor", note = "terminal editor for notes. Empty: $EDITOR" },
    },
  },
  {
    page = "system", id = "shell", title = "Network",
    fields = {
      { key = "public_ip_url", type = "string", label = "Public IP service", note = "empty turns it off" },
    },
  },
}
