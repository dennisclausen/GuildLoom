-- Two actual addon clients on the Forever ruleset. Move delivery, clocks,
-- ratings and invitations use the same path as an in-game button press.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local function client(name,guild,account,locale)
    local c=login(name,guild,account,nil,true,locale or "enUS","Horde",nil,{region=3,pvp=true})
    c.ns.AccessUI:Close()
    return c
end
local a=client("Mira North","stories",{GuildLoomDB={style="modern"}})
local b=client("Mira South","ZDF Fernsehgarten",{GuildLoomDB={style="classic"}},"deDE")
local outsider=client("Mira East","stories")
assert(a.ns.Access:Create(a.ns.db.label,a.ns.db.guilds,a.ns.Crypto.SHA256("offline chess test")))
assert(b.ns.Access:Join(assert(a.ns.Access:Invite("member"))))
world:Advance(15)
local x,y,z=a.ns.ChessMatch,b.ns.ChessMatch,outsider.ns.ChessMatch
local initial=x:Profile().elo
local partner=a.ns.Access:Peer(b.full)
check(partner.chess,"partner supports chess")
partner.chess=nil
check(#x:Opponents()==0 and not x:Challenge(b.full,3),"omit older clients without chess support")
partner.chess=true
local function click(c,button)
    assert(button and button:IsVisible(),"hidden chess control")
    c.click(button)
end
local function synced(ply)
    local white,black=x.game.board,y.game.board
    check(white.ply==ply and black.ply==ply and a.ns.Chess.Position(white)==b.ns.Chess.Position(black),
        "same position after "..ply.." plies")
end
local function challenge(minutes)
    assert(x:Challenge(b.full,minutes))
    world:Advance(2)
    check(x.game.phase=="outgoing" and y.game.phase=="incoming" and y.game.minutes==minutes,"challenge received")
end
local function start(minutes)
    challenge(minutes)
    assert(y:Accept())
    world:Advance(2)
    check(x.game.phase=="playing" and y.game.phase=="playing" and x:MyTurn() and not y:MyTurn(),"challenge accepted")
    synced(0)
end
local function finished(reason,result)
    for _,match in ipairs({x,y}) do
        check(match.game.phase=="finished" and match.game.reason==reason and match.game.result==result,
            "expected "..reason..", got "..tostring(match.game.reason or match.game.phase))
    end
end
local function reset()
    assert(x:Reset());assert(y:Reset())
    check(not x.game and not y.game,"both lobbies cleared")
end

check(#x:Opponents()==1 and x:Opponents()[1]==b.full and y:Opponents()[1]==a.full,"only authenticated peers in lobby")
check(not x:Challenge(outsider.full,5) and not z:Challenge(a.full,5),"cannot play outside network")
check(not x:Challenge(a.full,5) and not x:Challenge(b.full,4) and not x.game,"reject self and invalid clock")
check(not x:Accept() and not x:Resign() and not x:Move("e2e4"),"no actions outside games")
outsider.ns.ChessUI:Open()
check(not outsider.ns.ChessUI.window or not outsider.ns.ChessUI.window:IsVisible(),"no lobby without access")

-- Use the modern and classic controls for Fool's Mate.
a.e.SlashCmdList.GUILDLOOM("games")
local hub=a.ns.SuiteUI.window
check(hub.chess.title:GetText()==a.ns.L["Chess"] and hub.chess.play.label:GetText()==a.ns.L["Play chess"],
    "chess has its own heading and play button")
click(a,hub.chess.play)
b.e.SlashCmdList.GUILDLOOM("schach")
check(not hub:IsShown() and a.ns.ChessUI.window:IsShown() and b.ns.ChessUI.window:IsShown(),"Games button and shortcut")
local left,right=a.ns.ChessUI.window,b.ns.ChessUI.window
check(left.rows[1].player==b.full and not left.challenge:IsEnabled(),"select opponent first")
click(a,left.rows[1])
click(a,left.minutes[5])
click(a,left.challenge)
world:Advance(2)
check(x.game.phase=="outgoing" and y.game.phase=="incoming" and y.game.opponent==a.full,"incoming UI challenge")
check(not x:Accept() and not y:Challenge(a.full,5),"pending invitation cannot be overwritten")
click(b,right.accept)
world:Advance(2)
check(x.game.color=="w" and y.game.color=="b" and x:MyTurn() and not y:MyTurn(),"challenger moves first")
check(left.files[1]:GetText()=="a" and right.files[1]:GetText()=="h","board oriented for each player")
check(x.game.peerElo==initial and y.game.peerElo==initial,"initial ratings exchanged")
check(not y:Move("e7e5") and not x:Move("e2e5") and not x:Move("invalid"),"illegal and out-of-turn moves rejected")
check(not x:Reset() and not y:Accept() and not x:Challenge(b.full,10),"cannot replace a live game")
synced(0)
local function move(c,frame,from,to,ply)
    click(c,frame.squares[from])
    check(frame.squares[to].legal,"highlight legal destination "..to)
    click(c,frame.squares[to])
    world:Advance(2)
    synced(ply)
end
move(a,left,"f2","f3",1)
check(not x:MyTurn() and y:MyTurn() and not left.squares.f3:IsEnabled(),"turn handed over")
move(b,right,"e7","e5",2)
move(a,left,"g2","g4",3)
local sent=#world.sent
move(b,right,"d8","h4",4)
finished("checkmate","0-1")
check(x.game.delta<0 and y.game.delta==-x.game.delta and x:Profile().elo==initial+x.game.delta,"opposite Elo changes")
-- A duplicate final transmission should never apply the score twice.
for i=sent+1,#world.sent do
    local message=world.sent[i]
    if message.sender==b.full and message.target==a.full then
        a:event("CHAT_MSG_ADDON",message.prefix,message.data,"WHISPER",message.sender)
    end
end
check(x:Profile().losses==1 and y:Profile().wins==1 and not y:Move("h4h3"),"checkmate scored once")
check(left.status:GetText()==a.ns.L["Loss"] and right.status:GetText()==b.ns.L["Win"],"localized outcome")
click(a,left.reset);click(b,right.reset)
check(not x.game and not y.game,"reset returns both players to lobby")

-- A declined, cancelled or expired challenge must not affect Elo.
local afterMate=x:Profile().elo
challenge(10)
click(b,right.decline)
world:Advance(2)
finished("declined")
reset()
challenge(3)
click(a,left.decline)
world:Advance(2)
finished("cancelled")
reset()
challenge(0)
world:Advance(74)
finished("expired")
check(not y:Accept() and x:Profile().elo==afterMate and x:Profile().losses==1,"unplayed games are unrated")
reset()

start(0)
click(b,right.resign)
click(b,right.cancel)
check(y.game.phase=="playing" and not right.confirm:IsVisible(),"cancel resignation")
click(b,right.resign)
click(b,right.confirm)
world:Advance(2)
finished("resign","1-0")
check(x:Profile().wins==1 and y:Profile().losses==1,"resignation recorded")
reset()

start(0)
for ply,uci in ipairs({"g1f3","g8f6","f3g1","f6g8","g1f3","g8f6","f3g1","f6g8"}) do
    local player=ply%2==1 and x or y
    assert(player:Move(uci))
    world:Advance(2)
    synced(ply)
end
finished("repetition","1/2-1/2")
check(x:Profile().draws==1 and y:Profile().draws==1,"draw recorded")
reset()

start(3)
local seconds=x:Seconds("w")
world:Advance(4)
check(x:Seconds("w")<seconds and x:Seconds("b")==180,"only the active clock runs")
check(left.clocks.w:GetText()~="" and right.clocks.b:GetText()=="03:00","clocks on the board")
assert(x:Move("e2e4"))
world:Advance(2)
local frozen=x:Seconds("w")
click(a,left.close);click(b,right.close)
world:Advance(5)
check(x:Seconds("w")==frozen and y:Seconds("b")<180,"clock switches and continues with closed window")
world:Advance(180)
finished("timeout","1-0")
check(x:Profile().wins==2 and y:Profile().losses==2,"timeout recorded once")
local previousElo=x:Profile().elo
a.e.SlashCmdList.GUILDLOOM("profile")
check(a.ns.UI.profile.chess:GetText():find(tostring(previousElo),1,true),"profile shows the new Elo")
a.ns.UI.profile:Hide()
reset()

-- Exercise lost packets, stale turns, wrong targets and privacy changes.
start(5)
assert(x:Move("e2e4"))
local lost=table.remove(world.messages)
check(lost.prefix==x.PREFIX,"move travels separately from hub and roster")
world:Advance(1)
check(y.game.board.ply==0,"dropped move not yet delivered")
world:Advance(2)
synced(1)
local cmd=lost.data:match("^(.-)|M|")
for _,bad in ipairs({"M|3|b1c3|1700000444","R","D","K|1",string.rep("x",130)}) do
    b:event("CHAT_MSG_ADDON",lost.prefix,cmd.."|"..bad,"WHISPER",outsider.full)
end
b:event("CHAT_MSG_ADDON",lost.prefix,cmd.."|R","GUILD",a.full)
b:event("CHAT_MSG_ADDON",lost.prefix,cmd.."9|R","WHISPER",a.full)
b:event("CHAT_MSG_ADDON",lost.prefix,lost.data,"WHISPER",a.full)
check(y.game.phase=="playing" and y.game.board.ply==1,"only the correct peer and turn can advance the game")
a.ns.db.sharing[b.guild:lower()]={send={other=false},receive={}}
world:Advance(1)
check(x.game.reason=="disconnected" and not x.game.result and x:Profile().elo==previousElo,"privacy change stops play without rating")
check(#x:Opponents()==0,"blocked sharing removes opponents")
world:Advance(55)
check(y.game.reason=="disconnected" and not y.game.result,"missing heartbeats end the other side without rating")
a.ns.db.sharing[b.guild:lower()]=nil
reset()
start(0)
assert(x:Resign())
assert(y:Resign())
check(not x:Resign() and not y:Resign() and x:Profile().elo==previousElo,"terminal packet waits for confirmation")
world:Advance(3)
finished("resign","0-1")
check(x:Profile().losses==2 and y:Profile().wins==2,"simultaneous resignations agree on both boards")
previousElo=x:Profile().elo
reset()

-- A delayed acceptance and move made one second before their respective
-- deadlines must still arrive within the retry window.
challenge(3)
world:Advance(57)
assert(y:Accept())
local delayed=table.remove(world.messages)
check(delayed.prefix==y.PREFIX,"acceptance in flight")
world:Advance(3)
synced(0)
world:Advance(176)
check(x:Seconds("w")==1,"one second remains")
local messages=a.e.C_ChatInfo
local original,drops=messages.SendAddonMessage,0
messages.SendAddonMessage=function(prefix,data,...)
    if prefix==x.PREFIX and data:find("|M|",1,true) and drops<3 then drops=drops+1;return 0 end
    return original(prefix,data,...)
end
assert(x:Move("e2e4"))
world:Advance(7)
messages.SendAddonMessage=original
check(drops==3,"dropped the first three transmissions")
synced(1)
check(y:Seconds("w")==1 and x:Seconds("w")==1,"late move accepted before declaring timeout")
-- Disconnect both players before any further moves are sent.
a.locked,b.locked=true,true
world:Advance(1)
finished("disconnected")
a.locked,b.locked=false,false
world:Advance(2)
check(x:Profile().elo==previousElo,"chat lockdown is unrated")
reset()
start(0)
assert(x:Move("f2f3"));world:Advance(.5)
assert(y:Move("e7e5"));world:Advance(.5)
assert(x:Move("g2g4"));world:Advance(.5)
local chat=b.e.C_ChatInfo
local savedSend=chat.SendAddonMessage
chat.SendAddonMessage=function(prefix,data,...)
    if prefix==y.PREFIX and data:find("|M|",1,true) then return 0 end
    return savedSend(prefix,data,...)
end
local before=y:Profile().elo
assert(y:Move("d8h4"))
world:Advance(55)
chat.SendAddonMessage=savedSend
finished("disconnected")
check(y:Profile().elo==before and x:Profile().elo==previousElo,"undelivered checkmate cannot award a win")
local again=client(a.name,a.guild,a:logout())
local saved=again.ns.ChessMatch:Profile()
check(saved.elo==previousElo and saved.wins==2 and saved.losses==2 and saved.draws==1,"rating and record survive relog")
check(not again.ns.ChessMatch.game,"relog does not resume a stale match")
local alt=client("Mira Alt",nil,again:logout())
check(alt.ns.ChessMatch:Profile().elo==previousElo,"guildless alt sees the same rating")
print("Chess matches: "..checks.." checks passed (offline)")
