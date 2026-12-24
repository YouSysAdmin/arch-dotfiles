-- What the settings panel shows for this plugin (docs/content/en/development/plugins.md).
-- The notes are 1.md, 2.md, ... in `dir`. With `remote_images` the view (Ctrl+E) also
-- loads https:// images: each view of the note then fetches them, so a link in a
-- pasted note can tell its owner it was read.
return {
  title = "Notes",
  icon = "󰠮",
  description = "Quick notes, SUPER+Shift+S",
  defaults = { count = 7, dir = "", width = 440, height = 340, remote_images = false },
  groups = {
    { title = "Notes", fields = {
      { key = "count", type = "number", label = "How many", note = "one dot each", min = 1, max = 9, step = 1 },
      { key = "dir", type = "string", label = "Folder", note = "empty: Documents/Notes" },
      { key = "remote_images", type = "bool", label = "Remote images", note = "load https:// images in the view" },
    } },
    { title = "Panel", fields = {
      { key = "width", type = "number", label = "Width", min = 280, max = 900, step = 20 },
      { key = "height", type = "number", label = "Height", min = 200, max = 800, step = 20 },
    } },
  },
}
