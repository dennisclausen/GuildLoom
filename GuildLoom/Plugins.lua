-- Register once at file load. Only enabled modules on a live membership
-- receive storage or callbacks. A faulty integration cannot abort login.
local _,ns=...
local L=ns.L
local P={list={},byID={}}
ns.Plugins=P
local function call(module,method,...)
    local f=module[method]
    if not f then return true end
    return pcall(f,module,...)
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
    local settings=P.store[m.id]
    if type(settings)~="table" then settings={};P.store[m.id]=settings end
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
function P:SetEnabled(id,enabled)
    local m=self.byID[id]
    if not m or not self:Active() or type(enabled)~="boolean" then return false end
    if ns.LootUI and ns.LootUI.window and ns.LootUI.window:IsShown() then ns.LootUI:Close() end
    self.store[id].enabled=enabled
    if enabled and not m.enabled then start(m)
    elseif not enabled then stop(m);m.failed=nil end
    if ns.LootSync then ns.LootSync:Start() end
    self:Dispatch("OnPluginChanged",id)
    if ns.PluginUI then ns.PluginUI:Refresh() end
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
                        _,height=w:Toggle(parent,m.title,y,function() return m.enabled end,
                            function(v) P:SetEnabled(m.id,v==true) end)
                        y=y-height
                    end
                end
                return math.abs(y)
            end}}
    })
    self.registered=ok and result~=false
end
