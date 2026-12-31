local addon=...
if not GuildLoom_BundledPlugin then return end
local ns,m=GuildLoom_BundledPlugin(addon)
if not m then return end
function m:Open() ns.NetworkUI:Open("pvp") end
ns.Plugins:Install(m)
