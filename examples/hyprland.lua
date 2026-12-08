-- Material navbar - Hyprland Lua config (hyprland.lua)
-- Paste into your config. If it already has a startup list or a bind() helper
-- (e.g. KoolDots), add the commands there instead.

hl.on("hyprland.start", function()
  hl.exec_cmd("qs -c material")
end)

-- Panel (quick settings, media, notifications)
hl.bind("SUPER + SHIFT + N", hl.dsp.exec_cmd("qs -c material ipc call sidebar toggle"))
-- Wi-Fi page
hl.bind("SUPER + SHIFT + W", hl.dsp.exec_cmd("qs -c material ipc call wifi open"))
-- Active apps menu
hl.bind("SUPER + SHIFT + A", hl.dsp.exec_cmd("qs -c material ipc call apps toggle"))
