local addon=...
if not GuildLoom_BundledPlugin then return end
local ns,m=GuildLoom_BundledPlugin(addon)
if not m then return end
function m:Enable() ns:WatchProfessions(true) end
function m:Disable()
    if ns.CraftDirectory then ns.CraftDirectory.cache=nil end
    ns:WatchProfessions(false)
end
function m:Open() ns.NetworkUI:Toggle("craft") end
ns.Plugins:Install(m)
