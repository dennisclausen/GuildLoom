-- Switching one plugin must leave the rest of the suite usable.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
for _,style in ipairs({"modern","classic"}) do
    local _,_,login=assert(loadfile("tests/access.lua"))("benchmark")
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
    V:Open("craft")
    check(c.registered.TRADE_SKILL_SHOW,"profession scan subscribed")
    assert(P:SetEnabled("craft",false))
    check(V.active=="privacy" and not V.tabs.craft:IsShown() and not c.registered.TRADE_SKILL_SHOW
        and c.registered.CHAT_MSG_CHANNEL,"unsubscribe only profession events")
    V.window:Hide()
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
    loot:Open("import")
    local draft=loot.window.transfer.edit
    draft:SetText("type,name,item_id")
    assert(P:SetEnabled("craft",true))
    assert(P:SetEnabled("loot",false))
    check(c.registered.TRADE_SKILL_SHOW and draft:GetText()=="type,name,item_id" and loot.tab=="import"
        and not loot.window.tabs.history:IsShown(),"preserve an independent import draft")
    local disabled={games=true,loot=true,bis=true,pvp=true,craft=true,polls=true,management=true,reports=true}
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
