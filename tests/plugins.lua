local n=0
local function check(v,msg) n=n+1;assert(v,msg) end
for _,style in ipairs({"modern","classic"}) do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local a=login("Mira North","stories",{GuildLoomDB={style=style}},nil,true)
    local ns,p=a.ns,a.ns.Plugins
    check(not p:Active(),"inactive before joining")
    local opens,activations,stops=0,0,0
    local function register(c)
        return c.e.GuildLoom_RegisterPlugin("sample",{title="Sample",
            Enable=function(self) activations=activations+1;self.db.counter=(self.db.counter or 0)+1 end,
            Disable=function(self) stops=stops+1 end,
            Open=function() opens=opens+1 end})
    end
    local m=register(a)
    check(m and not m.enabled and not m.db,"wait for active credentials")
    check(not register(a) and not p:Register("Bad id",{}),"stable unique identifiers")
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline plugins")))
    check(activations==1 and m.db.counter==1 and m.enabled,"enabled at login")
    -- Older versions initialized Loot data without writing an enabled flag.
    -- Existing data must neither opt the account in nor be lost on upgrade.
    local previous=p.store.loot
    check(previous.enabled==nil and not p:IsEnabled("loot") and p:IsEnabled("bis"),"Loot alone defaults off")
    previous.data={groupPlayers=true,awards={}}
    p:Open("sample");check(opens==1,"open callback")
    ns.SuiteUI:Toggle("events")
    a.click(ns.SuiteUI.window.plugins)
    local f=ns.PluginUI.window
    check(f:IsShown() and f.loomBack:IsShown(),"manager from the hub")
    a.click(f.next)
    local row
    for _,card in ipairs(f.cards) do if card.plugin==m then row=card end end
    a.click(row.toggle)
    check(not row.open:IsEnabled() and stops==1 and not m.db,"disabled code cannot open or retain storage")
    a.click(f.loomBack)
    check(ns.SuiteUI.window:IsShown() and ns.SuiteUI.tab=="events","return to original hub view")
    local alt=login("Mira West",nil,a:logout(),nil,true)
    ns,p=alt.ns,alt.ns.Plugins
    m=register(alt)
    check(p:Active() and not m.enabled and activations==1,"disabled setting follows character")
    check(p:SetEnabled("sample",true) and m.db.counter==2,"reactivation keeps storage")
    check(not ns.LootCouncil.db and not p:IsEnabled("loot") and p.store.loot.data.groupPlayers,
        "untouched 1.21.0 settings remain dormant with saved data")
    local broken=p:Register("fault",{title="Fault",Enable=function() error("simulated failure") end})
    check(broken.failed and not broken.enabled and m.enabled,"isolate failing extension")
    local page,widgets,toggles=nil,{},{}
    alt.e.EllesmereUI={Widgets=widgets,RegisterPlugin=function(id,def) assert(id=="GuildLoom");page=def.modules[1] end}
    function widgets:SectionHeader() return nil,20 end
    function widgets:Toggle(parent,title,y,get,set) toggles[title]={get,set};return nil,30 end
    alt:event("ADDON_LOADED","EllesmereUI")
    check(page and page.buildPage("Plugins",{},0)==20+30*#p.list,"Ellesmere options builder")
    check(toggles.Sample[1](),"Ellesmere reads network settings")
    local loot=assert(toggles[ns.L["Loot (experimental)"]])
    check(not loot[1](),"Ellesmere mirrors the experimental default")
    loot[2](true)
    check(loot[1]() and p.store.loot.enabled and ns.LootCouncil.db.groupPlayers,"opt-in restores previous data")
    loot[2](false)
    check(not loot[1]() and p.store.loot.enabled==false and not ns.LootCouncil.db,"explicit opt-out releases storage")
    toggles.Sample[2](false);check(not m.enabled,"Ellesmere changes the same setting")
    alt.e.SlashCmdList.GUILDLOOM("plugins")
    check(ns.PluginUI.window:IsShown(),"manager command")
    assert(ns.Access:Leave())
    check(not p:Active() and not m.db and not ns.PluginUI.window:IsShown(),"access loss shuts down extensions")
end
print("Plugin lifecycle: "..n.." checks passed (offline)")
