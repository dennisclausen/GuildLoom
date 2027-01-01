local addon=...
local ns,m=GuildLoom_BundledPlugin(addon)
if not m then return end

function m:Enable() ns.NetworkReports:Start() end
function m:Disable()
    ns.NetworkReports:Stop()
    if ns.InboxUI then ns.InboxUI:Close() end
    if ns.ReportUI then ns.ReportUI:Close() end
end
function m:Open() ns.InboxUI:Open() end
-- SavedVariables are available only after this child has finished loading.
function ns:LoadReports()
    ns.Reports:Init()
    ns.Plugins:Install(m)
end
