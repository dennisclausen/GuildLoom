local addon=...
if not GuildLoom_BundledPlugin then return end
local ns,m=GuildLoom_BundledPlugin(addon)
if not m then return end
function m:Open()
    if not ns.Access:Can("local") then ns:Print(ns.L["Access restricted"]);return end
    ns.SuiteUI:Toggle("applications")
end
ns.Plugins:Install(m)
