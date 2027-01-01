-- Register once at file load. Only enabled modules on a live membership
-- receive storage or callbacks. A faulty integration cannot abort login.
local _,ns=...
local L=ns.L
local P={list={},byID={}}
ns.Plugins=P
local function call(module,method,...)
    local f=module[method]
    if not f then return true end
    local ok,result,reason=pcall(f,module,...)
    if not ok and ns.Reports then pcall(ns.Reports.Capture,ns.Reports,result) end
    return ok,result,reason
end
local function stop(m)
    if m.enabled then
        m.enabled=false
        call(m,"Disable")
    end
    m.db=nil
end
local function fault(m)
    stop(m)
    m.failed=true
    -- Do not echo third-party exceptions containing player data or CSV.
    ns:Print(string.format(L["%s stopped. Enable the plugin again to retry."],m.title))
end
local function start(m)
    if m.installed==false then return end
    local settings=P.store[m.id]
    if type(settings)~="table" then settings={};P.store[m.id]=settings end
    -- Local error collection also runs during setup, before a network exists.
    if m.id=="reports" and ns.Reports then settings.enabled=ns.Reports:Enabled() end
    if settings.enabled==false or (settings.enabled==nil and m.defaultEnabled==false) then return end
    if type(settings.data)~="table" then settings.data={} end
    m.db,m.enabled,m.failed=settings.data,true,nil
    if not call(m,"Enable") then fault(m) end
end
function P:Register(id,definition)
    if type(id)~="string" or not id:match("^[a-z][a-z0-9_]*$") or #id>48 or self.byID[id]
        or type(definition)~="table" or type(definition.title)~="string"
        or definition.id or #self.list>=64 then return nil end
    definition.id,definition.enabled=id,false
    self.byID[id]=definition
    self.list[#self.list+1]=definition
    if self.store then start(definition) end
    return definition
end
function GuildLoom_RegisterPlugin(id,definition)
    return P:Register(id,definition)
end
function P:Active()
    return self.store and ns.Access:Can("other") and self.network==ns.db.network
        and self.member==ns.Access.account.main or false
end
function P:IsInstalled(id)
    local m=self.byID[id]
    return m~=nil and m.installed~=false
end
function P:IsEnabled(id)
    local m=self.byID[id]
    return m~=nil and m.enabled==true and not not self:Active()
end
function P:Install(m)
    if not m or self.byID[m.id]~=m or m.installed~=false then return end
    m.installed=true
    -- A load-on-demand manager can load a child after the main login event.
    if self:Active() then
        start(m)
        self:Changed(m)
    end
end
function P:Stop()
    if ns.LootUI and ns.LootUI.window then ns.LootUI:Close() end
    if ns.PluginUI and ns.PluginUI.window then ns.PluginUI.window:Hide() end
    if ns.LootSync then ns.LootSync:Reset() end
    self.store,self.network,self.member=nil,nil,nil
    for i=#self.list,1,-1 do stop(self.list[i]) end
end
function P:Start()
    self:Stop()
    if not ns.Access:Can("other") then return end
    local personal=ns.Model:Personal()
    if type(personal.plugins)~="table" then personal.plugins={} end
    self.store,self.network,self.member=personal.plugins,ns.db.network,ns.Access.account.main
    for _,m in ipairs(self.list) do start(m) end
    self:Dispatch("OnPluginsReady")
    if ns.LootSync then ns.LootSync:Start() end
end
function P:Changed(m)
    local id=m.id
    if id=="loot" or id=="bis" then
        local v=ns.LootUI
        if ns.LootSync and ns.LootSync.OnPluginChanged then ns.LootSync:OnPluginChanged(id) end
        if v and v.window and v.window:IsShown() then v:Refresh() end
    end
    if ns.Network and ns.Network.OnPluginChanged then ns.Network:OnPluginChanged(id,m.enabled) end
    if ns.Services and ns.Services.OnPluginChanged then ns.Services:OnPluginChanged(id,m.enabled) end
    self:Dispatch("OnPluginChanged",id)
    if ns.SuiteUI and ns.SuiteUI.OnPluginChanged then ns.SuiteUI:OnPluginChanged(id) end
    if ns.NetworkUI and ns.NetworkUI.OnPluginChanged then ns.NetworkUI:OnPluginChanged(id) end
    local profile=ns.UI and ns.UI.profile
    if profile and profile:IsShown() and (id=="games" or id=="loot") then profile:Restyle() end
    if ns.PluginUI then ns.PluginUI:Refresh() end
end
function P:SetEnabled(id,enabled)
    local m=self.byID[id]
    if not m or not self:Active() or type(enabled)~="boolean" then return false end
    if not self:IsInstalled(id) then return false,L["Enable this plugin in WoW AddOns and reload the UI."] end
    if m.enabled==enabled and not m.failed then return true end
    if not enabled and m.enabled and m.CanDisable then
        local ok,allowed,reason=call(m,"CanDisable")
        if not ok or not allowed then return false,ok and reason or L["Action unavailable."] end
    end
    if id=="reports" and ns.Reports then ns.Reports:SetEnabled(enabled) end
    self.store[id].enabled=enabled
    if enabled then start(m) else stop(m);m.failed=nil end
    self:Changed(m)
    return m.enabled==enabled
end
function P:Dispatch(method,...)
    if not self:Active() then return end
    for _,m in ipairs(self.list) do
        if m.enabled and m[method] and not call(m,method,...) then fault(m) end
    end
end
function P:Open(id)
    if not self:Active() then ns:Print(L["Access restricted"]);return end
    local m=self.byID[id]
    if m and m.enabled and m.Open then
        if call(m,"Open") then return end
        fault(m)
    end
    if ns.PluginUI then ns.PluginUI:Open(id) end
end

-- EllesmereUI owns its pages and loads the widget library on demand.
function P:RegisterOptions()
    local ui=EllesmereUI
    if self.registered or type(ui)~="table" or type(ui.RegisterPlugin)~="function" then return end
    local ok,result=pcall(ui.RegisterPlugin,"GuildLoom",{
        label="GuildLoom",modules={{key="Modules",title=L["Plugins"],
            description=L["Manage optional GuildLoom features for this network."],pages={L["Plugins"]},
            buildPage=function(_,parent,y)
                local w=ui.Widgets
                local _,height=w:SectionHeader(parent,P:Active() and ns:SafeText(ns.db.label) or L["Access restricted"],y)
                y=y-height
                if P:Active() then
                    for _,module in ipairs(P.list) do
                        local m=module
                        if P:IsInstalled(m.id) then
                            _,height=w:Toggle(parent,m.title,y,function() return m.enabled end,
                                function(v)
                                    local ok,err=P:SetEnabled(m.id,v==true)
                                    if not ok and err then ns:Print(err) end
                                end)
                            y=y-height
                        end
                    end
                end
                return math.abs(y)
            end}}
    })
    self.registered=ok and result~=false
end
