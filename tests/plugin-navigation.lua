-- Switching one plugin must leave the rest of the suite usable.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function crafting(c,world,login)
    local ns,e,click=c.ns,c.e,c.click
    local V,L=ns.NetworkUI,ns.L
    local peer=login("Aria East",ns.db.guilds[2])
    assert(peer.ns.Access:Join(assert(ns.Access:Invite("member"))))
    world:Advance(12)
    assert(peer.ns.Features:OfferCraft("Alchemy","Healing potion"))
    world:Advance(8)
    local whispered
    e.ChatFrameUtil.SendTell=function(name) whispered=name end
    e.SlashCmdList.GUILDLOOM("CrAfT   ARIA healing")
    local p,first=V.panels.craft,V.rows[1]
    check(V.active=="craft" and p.search:IsVisible() and p.search:GetText()=="ARIA healing"
        and not p.placeholder:IsVisible() and first.cells[1]:GetText()=="Healing potion",
        "the craft shortcut opens a case-preserving search across provider and offer")
    click(first)
    check(whispered==peer.full,"a matching offer opens a whisper to the real character")
    local access=assert(ns.Access:Peer(peer.full))
    local last,action=access.last,first.item.action
    first.scripts.OnEnter(first)
    access.last=world.time-135
    V:Refresh()
    whispered=nil
    action()
    check(not first:IsVisible() and not whispered,"stale crafters disappear on hover and old clicks cannot whisper")
    access.last=last
    V:Refresh()
    p.search:SetText("no match")
    check(p.empty:IsVisible() and not first:IsVisible(),"typing updates results and hides stale rows")
    click(p.reset)
    check(p.placeholder:IsVisible() and p.recipes:IsVisible() and p.crafters:IsVisible() and p.special:IsVisible()
        and p.scan:IsVisible() and p.send:IsVisible() and p.offers:IsVisible(),"reset exposes the directory and scan controls")

    local names={"Azure helm","Violet sword","Iron chain"}
    e.GetTradeSkillLine=function() return "Blacksmithing" end
    e.GetNumTradeSkills=function() return #names end
    e.GetTradeSkillInfo=function(i) return names[i],"optimal" end
    e.GetTradeSkillItemLink=function(i)
        local hex=({"0070dd","a335ee","1eff00"})[i]
        return "|cff"..hex.."|Hitem:"..i.."|h[Output]|h|r"
    end
    click(p.scan)
    check(p.owner:IsVisible() and first.cells[3]:GetText()==L["Private"] and V.rows[3]:IsVisible()
        and not V.rows[4]:IsVisible() and #ns.Features:List("CRAFT")==1,"local scan isolates this profession and does not publish")
    click(p.owner)
    click(p.guild)
    check(p.guild.label:GetText()==c.guild and not V.rows[4]:IsVisible(),"guild filter excludes the partner")
    click(p.profession)
    check(p.profession.label:GetText()=="Alchemy" and p.empty:IsVisible(),"guild and profession filters intersect")
    click(p.reset)
    click(p.crafters)
    check(V.columns[1]:GetText()==L["Crafter"] and V.rows[2]:IsVisible() and not V.rows[3]:IsVisible()
        and first.cells[3]:GetText()==peer.guild,"crafters start in name order with one row per provider")
    click(p.sort);click(p.sort)
    check(first.cells[3]:GetText()==c.guild and first.cells[4]:GetText():match("^3%s*/%s*0$"),
        "sorting by recipe count puts the larger recipe list first")
    click(first)
    check(p.owner:IsVisible() and V.columns[1]:GetText()==L["Recipe / offer"] and V.rows[3]:IsVisible()
        and not V.rows[4]:IsVisible(),"selecting a crafter drills into that player only")
    click(p.owner)
    check(V.columns[1]:GetText()==L["Crafter"] and not p.owner:IsVisible(),"remove the owner to return to crafters")
    click(p.special)
    check(p.quality:IsVisible() and p.quality.label:GetText()==L["Both qualities"] and first.cells[1]:GetText()=="Violet sword"
        and first.item.quality==4 and V.rows[2].item.quality==3 and not V.rows[3]:IsVisible(),
        "specials display epic before rare, excluding offers and green items")
    click(p.quality)
    check(p.quality.label:GetText()==L["Epic"] and first.item.quality==4 and not V.rows[2]:IsVisible(),"epic only")
    click(p.quality)
    check(p.quality.label:GetText()==L["Rare"] and first.cells[1]:GetText()=="Azure helm"
        and first.item.tip:find(L["Rare"],1,true) and not V.rows[2]:IsVisible(),"rare only with a localized row tooltip")
    e.SlashCmdList.GUILDLOOM("craft Violet")
    check(not p.quality:IsVisible() and first.cells[1]:GetText()=="Violet sword" and not V.rows[2]:IsVisible(),
        "a fresh query clears the previous tier without toggling the directory closed")
    click(p.send)
    check(p.send.label:GetText()==L["Confirm"] and V.rows[3]:IsVisible() and not V.rows[4]:IsVisible()
        and #ns.Features:List("CRAFT")==1,"confirmation previews the full scan even after a narrow search")
    click(p.send)
    check(not p.owner:IsVisible() and V.rows[4]:IsVisible() and #ns.Features:List("CRAFT")==2,
        "publication restores the directory without duplicating personal recipes")
    names={"Azure helm"}
    click(p.scan)
    check(first.cells[1]:GetText()==names[1] and not V.rows[2]:IsVisible(),"rescan excludes old shared recipes from preview")
    click(p.send)
    check(p.send.label:GetText()==L["Confirm"] and not V.rows[2]:IsVisible() and #ns.Network:RecipeRows("violet")==1,
        "the replacement preview includes only the current scan while the old list is still shared")
    click(p.send)
    check(#ns.Network:RecipeRows("violet")==0 and V.rows[2]:IsVisible() and not V.rows[3]:IsVisible(),
        "confirmed replacement removes stale recipes and retains the partner offer")
    click(p.offers)
    check(ns.SuiteUI.tab=="craft" and ns.SuiteUI.window:IsVisible() and #ns.SuiteUI.items==1
        and ns.SuiteUI.items[1].fields[2]=="Healing potion","offer management excludes scanned recipe batches")
    click(ns.SuiteUI.window.tabs.craft)
    check(p.search:IsVisible() and not ns.SuiteUI.window:IsVisible(),"the hub Crafting tab opens the directory")
    ns.Network:Reset()
    V:Refresh()
    check(p.prof.label:GetText()=="Blacksmithing","saved lists remain selectable without a recent scan")
    click(p.withdraw)
    check(p.withdraw.label:GetText()==L["Confirm"] and #ns.Features:List("CRAFT")==2,
        "withdrawing a profession needs confirmation")
    click(p.withdraw)
    check(#ns.Features:List("CRAFT")==1 and #ns.Network:RecipeRows("Azure")==0,"withdrawal clears only the saved list")
end
for _,style in ipairs({"modern","classic"}) do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",{GuildLoomDB={style=style}},nil,true,style=="modern" and "enUS" or "deDE")
    local ns=c.ns
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline plugin navigation")))
    local P,S,V,loot=ns.Plugins,ns.SuiteUI,ns.NetworkUI,ns.LootUI
    S:Toggle("games")
    local tabs=S.window.tabs
    check(S.tab=="games" and tabs.games:IsShown(),"games active")
    local hub,card=S.window,S.window.chess
    check(card.play:IsVisible() and card.standings:IsVisible() and card.rating:GetText()=="1200 Elo"
        and not ns.ChessUI.window,"show chess before the first match without building the board")
    check(card.point[3]==hub.right.point[3] and card.point[3]-card:GetHeight()>hub.left.point[3]
        and card:GetWidth()==hub.left:GetWidth(),"chess sits above history beside tic-tac-toe")
    c.click(card.play)
    check(ns.ChessUI.window.empty:IsVisible() and not hub:IsShown(),"lobby opens even with no opponents")
    c.click(ns.ChessUI.window.loomBack)
    check(card.play:IsVisible() and hub.gameCells[1]:IsVisible(),"return to both games")
    for _=1,12 do
        assert(ns.Features:Create("GAME",{"Tic-tac-toe · Computer","Draw","9 moves · local game"}))
    end
    S:Refresh()
    check(S.maxOffset==5 and hub.rows[7]:IsVisible() and not hub.rows[8]:IsVisible(),"history fits below chess")
    hub.scroll.scripts.OnValueChanged(hub.scroll,S.maxOffset)
    check(hub.rows[7].item==S.items[12] and card.play:IsVisible(),"last result reachable without scrolling chess")
    hub.search:SetText("no such result")
    check(hub.empty:IsVisible() and card.play:IsVisible() and card.standings:IsVisible(),"search only filters results")
    assert(P:SetEnabled("games",false))
    check(S.tab=="groups" and not tabs.games:IsShown() and not card:IsVisible()
        and hub.visibleRows==11 and hub.left:GetHeight()==hub.right:GetHeight(),"restore the full list when Games closes")
    assert(P:SetEnabled("management",false))
    assert(P:SetEnabled("polls",false))
    check(not tabs.polls:IsShown() and not tabs.applications:IsShown() and not tabs.ledger:IsShown()
        and tabs.office:IsShown() and tabs.events:IsShown(),"hide only the associated sections")
    S:ShowTab("events")
    check(S.tab=="events" and S:AllowedTab(),"events remain usable")
    V:Open("pvp")
    assert(P:SetEnabled("pvp",false))
    check(V.active=="privacy" and not V.tabs.pvp:IsShown(),"switch away from disabled PvP")
    crafting(c,world,login)
    check(c.registered.TRADE_SKILL_SHOW,"profession scan subscribed")
    assert(P:SetEnabled("craft",false))
    check(V.active=="privacy" and not V.tabs.craft:IsShown() and not c.registered.TRADE_SKILL_SHOW
        and c.registered.CHAT_MSG_CHANNEL,"unsubscribe only profession events")
    c.e.SlashCmdList.GUILDLOOM("craft helm")
    local craftCard
    for _,entry in ipairs(ns.PluginUI.window.cards) do
        if entry.plugin==P.byID.craft then craftCard=entry end
    end
    check(craftCard and craftCard:IsVisible() and not V.panels.craft:IsVisible(),
        "a disabled crafting shortcut opens the crafting plugin card")
    ns.PluginUI.window:Hide()
    -- Simulate a network restart while the same tab remains selected.
    P.store.pvp.enabled=true
    P:Start()
    V:Open("privacy")
    check(V.tabs.pvp:IsShown() and not V.tabs.craft:IsShown(),"redraw tabs after a plugin restart")
    ns.UI:OpenProfile()
    local profile=ns.UI.profile
    check(not profile.chess:IsShown() and profile.chess:GetText()=="","hide inactive game stats")
    assert(P:SetEnabled("games",true))
    check(profile.chess:IsShown() and profile.chess:GetText():find("Elo"),"restore stats on an open profile")
    assert(P:SetEnabled("loot",true))
    loot:Open("import")
    local draft=loot.window.transfer.edit
    draft:SetText("type,name,item_id")
    assert(P:SetEnabled("craft",true))
    assert(P:SetEnabled("loot",false))
    check(c.registered.TRADE_SKILL_SHOW and draft:GetText()=="type,name,item_id" and loot.tab=="import"
        and not loot.window.tabs.history:IsShown(),"preserve an independent import draft")
    local disabled={games=true,loot=true,bis=true,rolls=true,pvp=true,craft=true,polls=true,management=true,reports=true}
    local alt=login("Mira West",nil,c:logout(),nil,true,"enUS",nil,nil,nil,disabled)
    ns=alt.ns
    check(ns.Plugins:Active() and not ns.ChessMatch and not ns.Reports and not alt.registered.CRAFT_SHOW,
        "core alone starts on an alt")
    ns.SuiteUI:Toggle("events")
    check(ns.SuiteUI.tab=="events" and not ns.SuiteUI.window.tabs.games:IsShown(),"core alone opens calendar")
    alt.e.SlashCmdList.GUILDLOOM("chess")
    check(ns.PluginUI.window:IsVisible(),"disabled shortcut leads to plugin management")
    alt:loadChild("polls")
    alt:loadChild("games")
    check(not ns.Plugins:IsEnabled("polls") and ns.Plugins:IsEnabled("games"),"restore individual settings on an alt")
    ns.SuiteUI:Toggle("games")
    check(ns.SuiteUI.window.chess.play:IsVisible(),"games loaded after the hub still adds the chess panel")
    ns.ChessUI.CreateLauncher=nil
    ns.SuiteUI:Refresh()
    local oldHub=ns.SuiteUI.window
    check(not oldHub.chess:IsVisible() and oldHub.visibleRows==11 and oldHub.actions[1].label:GetText()==ns.L["Play chess"],
        "an older Games folder can still offer chess through the existing controls")
    alt.click(oldHub.actions[1])
    check(ns.ChessUI.window:IsVisible(),"older Games can still open chess")
end
print("Plugin navigation: "..checks.." checks passed (offline)")
