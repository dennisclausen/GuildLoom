-- Toggling Games must preserve membership, ratings and unrelated GL4 traffic.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local function client(name,guild,account,disabled)
    local c=login(name,guild,account,nil,true,"enUS","Horde",nil,{region=3,pvp=true},disabled)
    c.ns.AccessUI:Close()
    return c
end
local host=client("Mira North","stories")
local partner=client("Mira South","ZDF Fernsehgarten")
local a,b=host.ns,partner.ns
assert(a.Access:Create(a.db.label,a.db.guilds,a.Crypto.SHA256("offline games")))
assert(b.Access:Join(assert(a.Access:Invite("member"))))
world:Advance(14)
local p,x,y=a.Plugins,a.ChessMatch,b.ChessMatch
check(p:IsEnabled("games") and #x:Opponents()==1,"installed and available by default")
assert(a.Activities:Play(1))
assert(x:Challenge(partner.full,3))
world:Advance(2)
check(y.game.phase=="incoming","invitation reached the other client")
assert(p:SetEnabled("games",false))
world:Advance(3)
check(not x.game and not x.ready and y.game.reason=="cancelled" and #y:Opponents()==0,
    "withdraw capability and cancel unaccepted challenge")
check(not a.Activities.game and not a.Activities:Play(1) and not a.Activities:NewGame(),"stop the local game")
check(not x:Challenge(partner.full,3) and not y:Challenge(host.full,3) and #x:Opponents()==0,"no new invitations")
assert(y:Reset())
b.ChessUI:Open()
check(b.ChessUI.window.empty:IsVisible(),"disabled opponent is absent in the lobby")
assert(p:SetEnabled("games",true))
world:Advance(4)
check(#x:Opponents()==1 and #y:Opponents()==1,"reenable for existing peers without a reconnect")
check(b.ChessUI.window.rows[1].player==host.full,"open lobby refreshes on capability change")
assert(y:Challenge(host.full,3))
world:Advance(2)
assert(x:Accept())
world:Advance(2)
check(not p:SetEnabled("games",false) and x.game.phase=="playing" and p:IsEnabled("games"),
    "cannot disable mid-match")
assert(x:Resign())
check(not p:SetEnabled("games",false) and x.game.phase=="confirming" and p:IsEnabled("games"),
    "wait for the terminal acknowledgement")
world:Advance(5)
check(x:Profile().losses==1 and #a.ChessStandings:Rows()==2,"both scores recorded once")
local elo=x:Profile().elo
a.ChessStandingsUI:Open()
local connected=a.Access:Peer(partner.full)
a.ChessStandings:Queue(connected)
assert(a.Access:SetProfile("Mira",host.full))
local start=#world.sent
assert(p:SetEnabled("games",false))
check(not a.ChessStandingsUI.window:IsShown() and #a.ChessStandings:Rows()==0,"hide and suspend the leaderboard")
local invitation=a.Access.account.id.."|9911|I|3|1200|"..host.e.GetServerTime()
host:event("CHAT_MSG_ADDON",x.PREFIX,invitation,"WHISPER",partner.full)
host:event("CHAT_MSG_ADDON",a.Access.PREFIX,"E|"..a.Access.account.id.."|1250|3|0|0","WHISPER",partner.full)
check(not x.game and a.Access.account.chessStandings[partner.full:lower()].wins==1,"drop game packets while disabled")
world:Advance(8)
for i=start+1,#world.sent do
    local m=world.sent[i]
    if m.sender==host.full then
        assert(m.prefix~=x.PREFIX and (m.prefix~=a.Access.PREFIX or
            (m.data:sub(1,2)~="E|" and not m.data:match("|chess1$"))),"queued chess data leaked")
    end
end
check(b.Access:Peer(host.full).profile.nickname=="Mira","profile sync continues")
local alt=client("Mira West",nil,host:logout())
world:Advance(14)
check(not alt.ns.Plugins:IsEnabled("games") and not alt.ns.ChessMatch.ready and #y:Opponents()==0,
    "disabled state follows an alt")
assert(alt.ns.Plugins:SetEnabled("games",true))
world:Advance(5)
check(#y:Opponents()==1 and #alt.ns.ChessMatch:Opponents()==1 and alt.ns.ChessMatch:Profile().elo==elo
    and #alt.ns.ChessStandings:Rows()==2,"reactivation keeps the account rating and roster")
local core=client("Mira North","stories",alt:logout(),{games=true})
world:Advance(14)
check(not core.ns.ChessMatch and not core.ns.Plugins:IsEnabled("games") and core.ns.Access:Peer(partner.full)
    and not core.ns.Activities:Play(1) and #y:Opponents()==0,"native module disabled without interrupting core")
core:event("CHAT_MSG_ADDON",x.PREFIX,invitation,"WHISPER",partner.full)
core:event("CHAT_MSG_ADDON",a.Access.PREFIX,"E|"..a.Access.account.id.."|1250|3|0|0","WHISPER",partner.full)
check(core.ns.Access.account.chessStandings[partner.full:lower()].wins==1,"native module absent ignores late scores")
core:loadChild("games")
world:Advance(5)
check(core.ns.Plugins:IsEnabled("games") and core.ns.ChessMatch.ready and core.ns.ChessMatch:Profile().elo==elo
    and y:Opponents()[1]==core.full,"late native activation restores the prior state without a reconnect")
print("Games plugin: "..checks.." checks passed (offline)")
