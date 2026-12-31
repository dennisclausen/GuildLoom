local addon=...
if not GuildLoom_BundledPlugin then return end
local ns,m=GuildLoom_BundledPlugin(addon)
if not m then return end
function m:Enable() ns:WatchProfessions(true) end
function m:Disable() ns:WatchProfessions(false) end
function m:Open() ns.SuiteUI:Toggle("craft") end
ns.Plugins:Install(m)
