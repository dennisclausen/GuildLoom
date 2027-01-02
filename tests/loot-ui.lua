-- The view uses real GuildLoom frames and BiS parsing. Simulate an award
-- source and network policy independently of the companion protocol tests.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local function sample(ns)
    local history={
        {id="1",name="Luna Blackwood",itemID=19019,item="|cffff8000|Hitem:19019|h[Thunderfury]|h|r",time=1798632000,instance="Molten Core",boss="Garr",issuer="Caleb Ash",class="WARRIOR",response="Main spec",event="MC"},
        {id="2",name="Mira North",itemID=18832,item="Brutality Blade",time=1798631000,instance="Molten Core",boss="Garr",class="ROGUE",shared=true,issuer="Caleb Ash"},
    }
    for i=3,9 do
        history[i]={id=tostring(i),name="Caleb Ash",itemID=18800+i,item="Item "..i,time=1798631000-1000*i,
            instance="Molten Core",boss="Ragnaros",class="HUNTER"}
    end
    local mock={history=history,events={{id="MC",title="Molten Core",date="2026-12-30 20:00 UTC"}},published={},grants={},native=false}
    for i,r in ipairs(history) do r.id=r.time.."-"..i end
    function mock:LocalHistory()
        local result={}
        for _,r in ipairs(self.history) do if not r.shared then result[#result+1]=r end end
        return result
    end
    function mock:History() return self.history end
    function mock:Events() return self.events end
    function mock:SelectedEvent() return self.selected end
    function mock:LinkedEvent() return self.selected end
    function mock:Grouped() return false end
    function mock:Identity(name) return name end
    function mock:CurrentRaid() end
    function mock:SelectEvent(id) self.selected=id;return true end
    function mock:Published(key) return self.published[key] end
    function mock:Publish(key) self.published[key]=1798639000;return true end
    function mock:Withdraw(key) self.published[key]=nil;return true end
    function mock:Can(key) return self.grants[key]~=false end
    function mock:Stats(rows)
        local result,index={},{}
        for _,r in ipairs(rows) do
            local item=index[r.name]
            if not item then
                item={name=r.name,count=0,last=r.time,main=r.name}
                result[#result+1]=item;index[r.name]=item
            end
            item.count=item.count+1
        end
        return result
    end
    ns.Loot=mock
    ns.LootCouncil={enabled=true,db={}}
    function ns.LootCouncil:Available() return mock.native end
    function ns.LootCouncil:OpenNative(page) mock.nativePage=page;return true end
    function ns.LootCouncil:ImportHistory() mock.imported=true;return true end
    return mock
end
local csv="type,character_name,character_class,sort_order,item_id,item_name,is_offspec,note,received_at\nwishlist,Luna Blackwood,WARRIOR,1,19019,Thunderfury,0,Main weapon,\nprio,Felix Fuchs,ROGUE,2,19019,Thunderfury,1,Offspec,"

local function exercise(locale,style)
    local _,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",{GuildLoomDB={style=style}},nil,true,locale,"Horde",nil,{region=3,pvp=true})
    local ns=c.ns
    c.ns.AccessUI:Close()
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline loot view")))
    assert(ns.Plugins:SetEnabled("loot",true))
    local v=ns.LootUI
    local function click(button)
        assert(button and button:IsVisible(),"hidden loot control")
        c.click(button)
    end
    -- Verify the entry points and publication confirmation against the live
    -- plugin registry before isolating the view for permission tests.
    local stamp=c.e.GetServerTime()
    assert(ns.Loot:Record({id=stamp.."-7",time=stamp,name=c.full,itemID=19019,item="Thunderfury"},"import"))
    ns.UI:OpenProfile()
    click(ns.UI.profile.loot)
    local view=assert(v.window)
    check(view.search:GetText()==c.full and view.rows[1].item.name==c.full,"profile opens personal history")
    click(view.publish)
    check(not ns.Loot:Published("history"),"activation never publishes automatically")
    click(view.publish)
    check(ns.Loot:Published("history")==stamp,"confirmed snapshot is stored")
    click(view.withdraw);click(view.withdraw)
    check(not ns.Loot:Published("history"),"confirmed snapshot removal")
    click(view.plugins)
    local manager=ns.PluginUI.window
    check(manager:IsVisible() and not view:IsVisible(),"open manager")
    for _,card in ipairs(manager.cards) do
        if card.plugin==ns.BiS then click(card.open);break end
    end
    check(v.tab=="bis" and view:IsVisible(),"registered plugin opens the right panel")
    click(view.loomBack)
    check(manager:IsVisible(),"return to manager")
    click(manager.close)
    local m=sample(ns)
    c.e.UIParent:SetSize(800,550)
    ns.SuiteUI:Toggle("events")
    v:Open("history")
    local f=assert(v.window)
    check(f:IsVisible() and not ns.SuiteUI.window:IsVisible() and f.loomBack:IsVisible(),"single active view")
    check(f:GetWidth()*f.scale<=776 and f:GetHeight()*f.scale<=526,"small screen fit")
    check(f.rows[1].title:GetText()=="Thunderfury" and f.rows[1].value:GetText()=="Luna Blackwood","extract item text")
    click(f.list.next)
    check(f.rows[1].item==m.history[9] and not f.rows[2]:IsVisible(),"next page")
    click(f.list.prev)
    click(f.filters[3])
    check(f.rows[1].item==m.history[2] and not f.rows[2]:IsVisible(),"shared filter")
    click(f.filters[1])
    f.search:SetText("Garr")
    check(f.rows[2]:IsVisible() and not f.rows[3]:IsVisible(),"search bosses")
    click(f.rows[2]);click(f.details.player)
    check(ns.UI.playerMenu.target=="Mira North","player action target")
    ns.UI.playerMenu:Hide()
    click(f.tabs.stats)
    check(f.rows[1].title:GetText()=="Luna Blackwood" and f.stats:GetText():find("9",1,true),"stats count")
    click(f.rows[3]);click(f.details.action)
    check(v.tab=="history" and f.search:GetText()=="Caleb Ash","statistics to player history")
    v:Open("history","Mira North")
    check(f.rows[1].item==m.history[2] and not f.rows[2]:IsVisible(),"profile prefilter")

    click(f.tabs.rclc)
    check(not f.council.native.history:IsEnabled() and not f.raid.load:IsEnabled(),"missing optional integration")
    click(f.raid.next)
    check(m.selected=="MC" and f.raid.filter:IsEnabled(),"select raid")
    click(f.raid.filter)
    check(f.rows[1].item==m.history[1] and not f.rows[2]:IsVisible(),"raid filter")
    click(f.tabs.rclc);click(f.raid.clear)
    check(not m.selected and not f.raid.filter:IsEnabled(),"unlink raid")
    m.native=true;m.grants.voting=false
    click(f.council.refresh)
    check(f.council.native.settings:IsEnabled() and not f.council.native.voting:IsEnabled(),"capability gating")
    click(f.raid.load)
    check(m.imported and not m.published.history,"local import is separate from sharing")
    click(f.raid.history)
    click(f.publish)
    check(not m.published.history and v.confirm==f.publish,"first click only asks")
    m.grants.publish=false
    click(f.publish)
    check(not m.published.history and not f.publish:IsEnabled() and not v.confirm,"permission checked again")
    m.grants.publish=true;v:Refresh()
    click(f.publish);click(f.publish)
    check(m.published.history and not m.published.bis,"explicit publish")
    click(f.withdraw)
    check(m.published.history,"withdrawal requires confirmation")
    click(f.withdraw)
    check(not m.published.history,"confirmed withdrawal")

    click(f.tabs["import"])
    local t,d=f.transfer,f.review
    check(not d.apply:IsEnabled(),"preview required")
    t.edit:SetText("invalid data")
    click(t.preview)
    check(not d.apply:IsEnabled() and f.message:GetText()~="","invalid data blocked")
    t.edit:SetText(csv);click(t.preview)
    check(d.apply:IsEnabled() and #ns.BiS:LocalRows()==0,"preview does not save")
    t.edit:SetText(csv.."\n")
    check(not d.apply:IsEnabled() and not v.preview and not ns.BiS.pending,"edited text invalidates preview")
    click(t.preview);click(d.apply)
    check(v.tab=="bis" and #ns.BiS:LocalRows()==2 and not m.published.bis,"apply saves locally")
    click(f.filters[2])
    check(f.rows[1].item.kind=="wishlist" and not f.rows[2]:IsVisible(),"wishlist filter")
    click(f.filters[3])
    check(f.rows[1].item.kind=="prio" and not f.rows[2]:IsVisible(),"priority filter")
    click(f.details.link)
    check(v.tab=="history" and f.rows[1].item.itemID==19019 and not f.rows[2]:IsVisible(),"exact item history")
    click(f.details.link)
    check(v.tab=="bis" and f.rows[2]:IsVisible(),"reverse item lookup")
    click(f.tabs.export)
    check(t.edit:GetText():find("Luna Blackwood",1,true) and not t.edit:GetText():find("Mira North",1,true),
        "export excludes shared awards")
    click(t.copy)
    check(t.edit.highlighted and t.edit.focused,"ready for copy")
    for i=10,153 do
        m.history[i]={id="1798630000-"..i,name="Caleb Ash",itemID=19019,time=1798630000}
    end
    v:Refresh();click(t.next)
    check(t.pages:GetText()=="2 / 2" and not t.next:IsEnabled(),"CSV page boundaries")
    local scope=f.review.scope
    local function exported(name) return t.edit:GetText():find(name,1,true) end
    m.events[2]={id="BWL",title="Blackwing Lair",date="2026-12-31 20:00 UTC"}
    m.history[2].event="MC"
    m.history[3].event="BWL"
    click(scope.pages[1])
    check(exported("Luna Blackwood") and v.page==1,"jump to first page")
    click(scope.pages[2])
    check(not exported("Luna Blackwood") and v.page==2,"jump to last page")
    click(scope.next)
    check(v.exportID=="MC" and v.page==1 and not scope.pages[2]:IsVisible(),"select raid resets pagination")
    check(exported("Luna Blackwood") and not exported("Mira North") and not exported("Caleb Ash"),
        "CSV for one raid excludes shared and unrelated awards")
    click(scope.next)
    check(v.exportID=="BWL" and exported("Caleb Ash") and not exported("Luna Blackwood"),"switch export raid")
    click(scope.prev)
    check(v.exportID=="MC" and not m.selected,"export selection never changes new awards")
    local events=m.events
    m.events={}
    v:Refresh()
    check(not t.copy:IsEnabled() and t.edit:GetText()=="" and v.exportID=="MC","missing event never broadens export")
    click(scope.all)
    check(exported("Luna Blackwood") and exported("Caleb Ash") and not exported("Mira North"),"explicitly export all local awards")
    m.events,m.selected=events,"BWL"
    click(f.tabs.history);click(f.tabs.export)
    check(v.exportID=="BWL" and not exported("Luna Blackwood"),"default export limits to active raid")
    click(scope.all)
    check(m.selected=="BWL" and exported("Luna Blackwood"),"all local scope preserves linked raid")
    click(f.tabs["import"])
    check(t.edit:GetText()=="" and not t.edit.focused,"export cleared on tab change")
    local initial=ns.BiS:Tooltips()
    click(d.tooltips)
    check(initial~=ns.BiS:Tooltips(),"tooltips toggle")
    click(d.clear);click(d.clear)
    check(#ns.BiS:LocalRows()==0,"explicit clear")
    t.edit:SetText(csv);click(t.preview)
    click(f.loomBack)
    check(ns.SuiteUI.window:IsVisible() and t.edit:GetText()=="" and not v.preview and not ns.BiS.pending,
        "Back clears drafts and restores prior view")
    v:Open("rclc");click(f.council.native.history)
    check(m.nativePage=="history" and not f:IsVisible(),"native handoff")
    ns.LootCouncil.enabled=false
    v:Open("bis")
    check(f:IsVisible() and not f.tabs.history:IsEnabled() and not f.tabs.export:IsEnabled(),"independent BiS tab")
    ns.Access.account.disabled=true;v:Refresh()
    check(not f:IsVisible(),"access loss closes the loot view")
end
for _,locale in ipairs({"enUS","deDE"}) do
    for _,style in ipairs({"modern","classic"}) do exercise(locale,style) end
end
print("Loot UI: "..checks.." checks passed (offline)")
