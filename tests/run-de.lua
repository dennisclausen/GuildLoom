-- Run the same workflows in a fresh process with a German WoW client.
GetLocale = function() return "deDE" end
dofile("tests/run.lua")
