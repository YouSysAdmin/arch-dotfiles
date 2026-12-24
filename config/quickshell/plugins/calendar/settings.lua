-- What the settings panel shows for this plugin (docs/content/en/development/plugins.md).
-- urls: links to .ics feeds or local .ics paths, one per line. Google's "Secret address
-- in iCal format" is a password to that calendar: keep it in the settings panel or
-- settings-local.lua, not in git. refresh_minutes has no field.
return {
  title = "Calendar",
  icon = "󰃭",
  description = "The month and your events under the clock, with reminders",
  defaults = {
    week_start = 1,
    week_numbers = true,
    urls = "",
    agenda_days = 7,
    remind_minutes = 10,
    refresh_minutes = 15,
  },
  groups = {
    { title = "Events", fields = {
      { key = "urls", type = "text", label = "Links", note = "One .ics link or file per line (Google: secret address in iCal format)" },
      { key = "agenda_days", type = "number", label = "Agenda days", note = "today and the days after it", min = 1, max = 31, step = 1 },
      { key = "remind_minutes", type = "number", label = "Reminder (min before)", note = "0 turns it off", min = 0, max = 60, step = 5 },
    } },
    { title = "Month", fields = {
      { key = "week_start", type = "choice", label = "Week starts on",
        options = { { value = 1, label = "Monday" }, { value = 0, label = "Sunday" }, { value = 6, label = "Saturday" } } },
      { key = "week_numbers", type = "bool", label = "Week numbers" },
    } },
  },
}
