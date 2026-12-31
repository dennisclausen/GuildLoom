-- Three guilds on Forever. The third player follows the standings without
-- receiving the moves or taking part in the games.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local function client(name,guild,account,locale)
    local c=login(name,guild,account,nil,true,locale or "enUS","Horde",nil,{region=3,pvp=true})
    c.ns.AccessUI:Close()
    return c
end
local host=client("Mira North","stories")
local member=client("Mira South","ZDF Fernsehgarten")
local observer=client("Mira East","Aurora",{GuildLoomDB={style="classic"}},"deDE")
local access=host.ns.Access
local guilds={host.guild,member.guild,observer.guild}
assert(access:Create(host.ns.db.label,guilds,host.ns.Crypto.SHA256("offline chess standings")))
local invitation=assert(access:Invite("member"))
assert(member.ns.Access:Join(invitation))
assert(observer.ns.Access:Join(invitation))
world:Advance(15)
check(access:Peer(member.full) and access:Peer(observer.full)
    and observer.ns.Access:Peer(member.full),"all three members are connected")
local function rows(c) return c.ns.ChessStandings:Rows() end
local function leaderboard(c)
    c.e.SlashCmdList.GUILDLOOM("games")
    local hub=c.ns.SuiteUI.window
    for _,button in ipairs(hub.actions) do
        if button:IsVisible() and button.label:GetText()==c.ns.L["Chess leaderboard"] then
            c.click(button);break
        end
    end
    local board=c.ns.ChessStandingsUI.window
    check(board and board:IsVisible() and not hub:IsShown(),"Games opens the leaderboard in its own view")
    return board
end
local function published(from,to)
    local count=0
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLA4" and m.data:sub(1,2)=="E|" and m.sender==from.full and m.target==to.full then
            count=count+1
        end
    end
    return count
end
local function pair(c,north,south,draws)
    local list=rows(c)
    check(#list==2 and list[1].name==host.full and list[2].name==member.full,
        "two distinct memberships under their original names")
    local first,second=list[1],list[2]
    check(first.rank==1 and first.elo==north and first.wins==1 and first.losses==0 and first.draws==draws,
        "first place totals")
    check(second.rank==2 and second.elo==south and second.wins==0 and second.losses==1 and second.draws==draws,
        "second place totals")
    for _,item in ipairs(list) do
        check((item.mine==true)==(item.name==c.ns.Access.account.main),"identify the local membership")
    end
end

local board=leaderboard(observer)
check(observer.ns.db.style=="classic" and board.empty:IsVisible() and not board.rows[1]:IsVisible(),"empty Classic table")
local a,b=host.ns.ChessMatch,member.ns.ChessMatch
assert(a:Challenge(member.full,0));world:Advance(1)
assert(b:Decline());world:Advance(3)
check(#rows(host)==0 and #rows(observer)==0 and published(host,observer)==0,"declined invitations are unrated")
assert(a:Reset());assert(b:Reset())

-- Both players use the same display name. Only one shares with the third guild.
assert(access:SetProfile("Mira",host.full))
assert(member.ns.Access:SetProfile("Mira",member.full))
member.ns.db.sharing[observer.guild:lower()]={send={other=false}}
local chat=host.e.C_ChatInfo
local original,failed=chat.SendAddonMessage,false
chat.SendAddonMessage=function(prefix,data,distribution,target)
    if not failed and target==observer.full and prefix=="GLA4" and data:sub(1,2)=="E|" then
        failed=true;return 1
    end
    return original(prefix,data,distribution,target)
end
assert(a:Challenge(member.full,3));world:Advance(1)
assert(b:Accept());world:Advance(1)
assert(b:Resign());world:Advance(6)
chat.SendAddonMessage=original
check(failed and published(host,observer)==1,"retry the failed score publication once")
check(published(member,observer)==0 and #rows(observer)==1 and rows(observer)[1].name==host.full,
    "per-guild send opt-out protects the result")
check(not board.empty:IsVisible() and board.rows[1].elo:GetText()=="1216" and not board.rows[1].mine,
    "visible observer leaderboard updates without reopening")
pair(host,1216,1184,0)
pair(member,1216,1184,0)
assert(a:Reset());assert(b:Reset())

-- The guildless alt changes the display main and then plays an untimed draw.
member.ns.db.sharing[observer.guild:lower()]=nil
local alt=client("Mira West",nil,member:logout())
assert(alt.ns.Access:SetProfile("Mira",alt.full))
world:Advance(15)
check(alt.ns.Access:Role()=="twink" and access:Peer(alt.full).main==member.full,"access main survives alt selection")
pair(observer,1216,1184,0)
pair(alt,1216,1184,0)
local own=leaderboard(alt)
check(own.rows[2].mine and own.rows[2].name:GetText()==member.full and own.summary:GetText():find("1184",1,true),
    "Modern table identifies the active membership despite a custom display main")
local x=alt.ns.ChessMatch
assert(a:Challenge(alt.full,0));world:Advance(1)
assert(x:Accept());world:Advance(1)
for ply,move in ipairs({"g1f3","g8f6","f3g1","f6g8","g1f3","g8f6","f3g1","f6g8"}) do
    assert((ply%2==1 and a or x):Move(move))
    world:Advance(.5)
end
world:Advance(6)
for _,c in ipairs({host,alt,observer}) do pair(c,1215,1185,1) end
local line=board.rows[2]
check(line.rank:GetText()=="2" and line.name:GetText()==member.full and line.elo:GetText()=="1185"
    and line.wins:GetText()=="0" and line.losses:GetText()=="1" and line.draws:GetText()=="1",
    "all six columns reflect the latest rated match")
check(own.summary:GetText():find("1185",1,true),"visible personal rank updates on a local result")

-- Supply ten more known players to exercise ties and page navigation without
-- introducing extra live sessions or changing anyone's chess profile.
local cache=alt.ns.Access.account.chessStandings
local pages=alt.ns.Copy(cache)
for i=1,10 do
    local name="Player "..string.char(64+i)
    pages[name:lower()]={name=name,sender=name,guild=host.guild,elo=1232,wins=2,losses=0,draws=0}
end
alt.ns.Access.account.chessStandings=pages
alt.ns.ChessStandingsUI:Refresh()
check(own.rows[1].name:GetText()=="Player A" and own.rows[10].name:GetText()=="Player J"
    and own.rows[10].rank:GetText()=="1","equal ratings share a rank in stable name order")
check(own.jump:IsVisible() and own.next:IsEnabled() and not own.prev:IsEnabled(),"personal rank on a later page")
alt.click(own.jump)
check(own.rows[1].rank:GetText()=="11" and own.rows[2].mine and not own.rows[3]:IsVisible()
    and not own.next:IsEnabled(),"jump to the personal row on the last page")
alt.click(own.prev)
check(own.rows[1].name:GetText()=="Player A" and not own.rows[2].mine,"previous page clears the personal highlight")
alt.click(own.next)
alt.ns.Access.account.chessStandings=cache
alt.ns.ChessStandingsUI:Refresh()
check(own.rows[1].rank:GetText()=="1" and not own.prev:IsEnabled(),"shrinking results return to a valid page")
alt.click(own.loomBack)
check(alt.ns.SuiteUI.window:IsVisible() and alt.ns.SuiteUI.tab=="games","Back returns to Games")
local leaked=false
for _,m in ipairs(world.sent) do
    if m.target==observer.full and m.prefix==a.PREFIX then leaked=true end
end
check(not leaked,"observer receives no private chess moves")

-- Cached entries are still subject to the receiver's current sharing rules.
observer.ns.db.sharing[member.guild:lower()]={receive={other=false}}
check(#rows(observer)==1 and rows(observer)[1].name==host.full,"receive opt-out hides cached entries")
local function deliver(from,data,distribution)
    observer:event("CHAT_MSG_ADDON","GLA4","E|"..access.account.id.."|"..data,distribution or "WHISPER",from)
end
deliver(alt.full,"1216|2|1|1")
observer.ns.db.sharing[member.guild:lower()]=nil
check(rows(observer)[2].elo==1185,"no unseen updates stored during receive opt-out")
local sent=published(alt,observer)
alt.ns.ChessStandings:Queue(alt.ns.Access:Peer(observer.full))
alt.ns.db.sharing[observer.guild:lower()]={send={other=false}}
world:Advance(3)
check(published(alt,observer)==sent,"queued publication respects a subsequent send opt-out")
alt.ns.db.sharing[observer.guild:lower()]=nil
local guest=client("Guest Player",nil)
assert(guest.ns.Access:Join(assert(access:Invite("guest",guest.full,1,true,true))))
world:Advance(15)
guest.ns.ChessStandingsUI:Open()
check(guest.ns.Access:Can("roster") and #rows(guest)==0 and published(host,guest)==0 and published(alt,guest)==0
    and not (guest.ns.ChessStandingsUI.window and guest.ns.ChessStandingsUI.window:IsVisible()),
    "a roster-enabled guest receives no scores and cannot open the table")
deliver(guest.full,"1216|1|0|0")
deliver("Unknown Player","1216|1|0|0")
deliver(alt.full,"1216|2|1|1","GUILD")
observer:event("CHAT_MSG_ADDON","GLA4","E|other-network|1216|2|1|1","WHISPER",alt.full)
for _,bad in ipairs({"1184|0|1|0","1185|0|1|1","1337|0|1|1","1200|1|1|1|Extra","1299|1|1|-1","0|0|0|0",
    "20000|3|1|1","1216|1|1.5|0","|3|1|0","malformed"}) do deliver(alt.full,bad) end
pair(observer,1215,1185,1)
guest:logout()

-- Keep one snapshot per known main while offline and through a local reload.
alt:logout();world:Advance(2)
check(not observer.ns.Access:Peer(alt.full),"alt logged out")
deliver(alt.full,"1232|4|1|1")
pair(observer,1215,1185,1)
observer=client(observer.name,observer.guild,observer:logout(),"deDE")
pair(observer,1215,1185,1)
world:Advance(12)
observer.e.SlashCmdList.GUILDLOOM("rangliste")
local current=observer.ns.ChessStandingsUI.window
check(current and current.rows[2]:IsVisible(),"German shortcut opens previously shared results")
assert(access:Block(member.full,true))
world:Advance(4)
check(#rows(observer)==1 and rows(observer)[1].name==host.full,"blocked main removes the alt's shared result")
check(current:IsVisible() and not current.rows[2]:IsVisible(),"blocking an offline main updates the open table")
observer.click(current.close)
observer.e.SlashCmdList.GUILDLOOM("leaderboard")
check(current:IsVisible(),"English shortcut reopens the table")
assert(observer.ns.Access:Leave())
check(#rows(observer)==0 and not observer.ns.ChessStandingsUI.window:IsVisible(),"leaving hides the leaderboard")
assert(observer.ns.Access:Create("New network",guilds,observer.ns.Crypto.SHA256("unrelated standings")))
check(#rows(observer)==0,"a different membership cannot inherit another network's scores")
print("Chess standings: "..checks.." checks passed (offline)")
