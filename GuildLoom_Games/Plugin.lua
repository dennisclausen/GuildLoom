local addon=...
if not GuildLoom_BundledPlugin then return end
local ns,m=GuildLoom_BundledPlugin(addon)
if not m then return end
function m:Enable() ns.ChessMatch:EnablePlugin() end
function m:CanDisable() return ns.ChessMatch:CanDisable() end
function m:Disable() ns.ChessMatch:DisablePlugin() end
function m:Open() ns.SuiteUI:Toggle("games") end
ns.Plugins:Install(m)
