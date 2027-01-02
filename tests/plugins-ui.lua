-- Drive the manager through the public plugin registry on both client styles.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
for _,style in ipairs({"modern","classic"}) do
    for _,locale in ipairs({"enUS","deDE"}) do
        local _,_,login=assert(loadfile("tests/access.lua"))("benchmark")
        local c=login("Mira North","stories",{GuildLoomDB={style=style}},nil,true,locale)
        local ns,click=c.ns,c.click
        local P,V,L=ns.Plugins,ns.PluginUI,ns.L
        assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline plugin browser")))
        c.e.UIParent:SetSize(800,550)
        c.e.SlashCmdList.GUILDLOOM("loot")
        local f=V.window
        check(f:IsVisible() and #P.list==9 and f.next:IsVisible(),"nine supplied plugins with paging")
        check(f:GetWidth()*f.scale<=776 and f:GetHeight()*f.scale<=526,"manager fits small screens")
        for i,id in ipairs({"loot","bis","rolls","polls","management","craft","pvp","games"}) do
            local row=f.cards[i]
            check(row.plugin==P.byID[id] and row.info:GetText()~="" and row.toggle:IsEnabled(),"grouped row "..id)
        end
        check(f.cards[1].title:GetText()==L["Loot (experimental)"] and not f.cards[1].open:IsEnabled()
            and not P:IsEnabled("loot") and P:IsEnabled("bis") and not P.store.loot.data,
            "experimental Loot is opt-in and does not change BiS")
        click(f.cards[1].toggle)
        check(f.cards[1].state:GetText()==L["RCLootCouncil not loaded"] and f.cards[1].open:IsEnabled(),
            "a missing dependency leaves local loot available")
        click(f.filters[4])
        check(f.cards[1].plugin.id=="craft" and f.cards[2].plugin.id=="pvp" and not f.cards[3]:IsVisible(),"world filter")
        f.search:SetText("PvP")
        check(f.cards[1].plugin.id=="pvp" and not f.cards[2]:IsVisible(),"category and query combined")
        click(f.cards[1].toggle)
        check(not P.byID.pvp.enabled and not f.cards[1].open:IsEnabled(),"disabled plugin stays searchable")
        click(f.cards[1].toggle)
        check(P.byID.pvp.enabled and f.cards[1].open:IsEnabled(),"toggle reactivates the right row")
        f.search:SetText("[")
        check(f.empty:IsVisible() and not f.cards[1].plugin,"literal search and empty result")
        click(f.clearFilters)
        check(f.search:GetText()=="" and f.cards[1].plugin==ns.LootCouncil,"empty state resets search and category")
        f.search:SetText("RCLC")
        check(f.cards[1].plugin==ns.LootCouncil and not f.cards[2].plugin,"native addon abbreviation")
        f.search:SetText("TMB")
        check(f.cards[1].plugin==ns.BiS and not f.cards[2].plugin,"wishlist abbreviation")
        f.search:SetText("games")
        local disable=P.byID.games.CanDisable
        function P.byID.games:CanDisable() return false,"Finish first" end
        click(f.cards[1].toggle)
        check(f.hint:GetText()=="Finish first" and f.cards[1].plugin.enabled,"cannot silently disable a busy module")
        P.byID.games.CanDisable=disable
        click(f.clearSearch)
        check(not f.cards[1].native:IsShown() and f.hint:GetText()~="Finish first","recycled row clears stale messages")
        local first=P:Register("guest_module_one",{title="Extra A",description="special [case]"})
        local last=P:Register("guest_module_two",{title="Extra B"})
        V:Open(last.id)
        check(V.page==2 and f.cards[1].plugin==P.byID.reports and f.cards[2].plugin==first and f.cards[3].plugin==last and not f.next:IsEnabled(),
            "open an extension on the right page")
        click(f.prev)
        check(f.cards[8].plugin==P.byID.games and f.next:IsEnabled(),"stable paging with third-party plugins")
        click(f.filters[6])
        check(f.cards[1].plugin==P.byID.reports and f.cards[2].plugin==first and f.cards[3].plugin==last,
            "other plugins include reports and uncategorized extensions")
        f.search:SetText("[case]")
        check(f.cards[1].plugin==first and not f.cards[2].plugin,"search descriptions without patterns")
        click(f.filters[2])
        check(f.empty:IsVisible(),"empty category preserves the query")
        V:Open("bis")
        check(f.cards[2].plugin==ns.BiS and f.search:GetText()=="" and V.page==1,"explicit navigation resets stale filters")
        ns.db.style=style=="modern" and "classic" or "modern"
        V:Refresh()
        check(f.loomModern==(ns.db.style=="modern") and f.cards[2].plugin==ns.BiS,"style switch keeps working controls")
        f.search:SetFocus();click(f.close)
        check(not f:IsShown() and not f.search.focused,"closing releases keyboard focus")

        -- Native AddOns can be switched independently on the character selection screen.
        local alt=login("Mira West",nil,c:logout(),nil,true,locale,nil,nil,nil,{loot=true,craft=true})
        local manager=alt.ns.PluginUI
        alt.e.SlashCmdList.GUILDLOOM("plugins")
        local panel=manager.window
        check(panel.cards[1].native:IsVisible() and panel.cards[2].open:IsEnabled(),
            "BiS stays usable without the native loot module")
        alt:loadChild("loot")
        check(alt.ns.Plugins:IsEnabled("loot") and panel.cards[1].open:IsEnabled(),
            "remember an explicit opt-in on a guildless alt after late loading")
        check(not panel.cards[5].open:IsEnabled() and panel.cards[5].state:GetText()==L["Access restricted"],
            "guildless alts cannot open local guild management")
        panel.search:SetText("CrAfT")
        local blocked=panel.cards[1]
        check(blocked.plugin.id=="craft" and blocked.state:GetText()==L["Disabled in AddOns"]
            and blocked.native:IsVisible() and not blocked.toggle:IsEnabled() and not blocked.open:IsEnabled(),
            "missing WoW addon has reload instructions and no active controls")
        check(blocked.info:GetText()==alt.ns:SafeText(blocked.plugin.description),"native status preserves description")
        alt:loadChild("craft")
        check(not blocked.native:IsVisible() and blocked.toggle:IsEnabled() and blocked.open:IsEnabled(),
            "a late native load refreshes the same card")
    end
end
print("Plugin manager: "..checks.." checks passed (offline)")
