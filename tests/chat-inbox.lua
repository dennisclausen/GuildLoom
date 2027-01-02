-- Read through the production event handler rather than Blizzard's chat
-- frame filters (which may run once for each visible tab).
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local function player(name,saved)
    return login(name,"Moonwatch",saved,nil,false,nil,"Horde",nil,{region=3,pvp=true})
end
local c=player("Mira North")
local ns,e=c.ns,c.e
local a,i=ns.Access,ns.ChatInbox
local other="Aria West"
local function line(event,text,author,id,number,base)
    c:event("CHAT_MSG_"..event,text,author or other,nil,nil,nil,nil,nil,number,base,nil,id)
end
local function loom(text,id,name) line("CHANNEL",text,name,id,7,c.channel) end
local function count(id) return #i:Rows(id) end
line("GUILD","Before sign-in")
check(not i:Keep() and not i:SetKeep(true) and not i.rooms.guild,"no collection while inactive")
assert(a:Create("Northern Lights",{c.guild},ns.Crypto.SHA256("offline reader")))
world:Advance(5)
local messages=#world.sent
local updates=0
ns.ChatUI={Changed=function() updates=updates+1 end,Reset=function() end,OnEvent=function() end}
check(not i:Keep() and not a.account.reader,"no automatic disk history")
line("GUILD","First",other.."-HiddenRealm",11)
line("GUILD","First",other.."-HiddenRealm",11)
line("GUILD","First",other,12)
line("GUILD","Second",c.full,13)
local guild=i:Rows("guild")
check(#guild==3 and guild[1].name==other and guild[1].text=="First" and guild[2].serial>guild[1].serial,
    "canonical Forever names, stable order and deduplication by line ID rather than text")
check(updates==3 and i:Unread("guild")==2 and guild[3].outgoing,"only incoming lines are unread")
guild[1].text="Mutated"
check(#i:Rows("guild"," fIRst ")==2 and #i:Rows("guild","aria")==2 and #i:Rows("guild","%")==0,
    "returned rows are independent and text and character searches are literal")
assert(a:SetProfile("Frost",c.full))
check(#i:Rows("guild","frost")==1,"search includes display names")
line("OFFICER","Internal",other,14)
line("PARTY","Party",other,15)
line("PARTY_LEADER","Follow me",other,16)
line("RAID","Raid",other,17)
line("RAID_LEADER","Stack",other,18)
line("RAID_WARNING","Spread",other,19)
line("WHISPER","Private question",other,20)
line("WHISPER_INFORM","Private answer",other,21)
line("SAY","Outside",other,22)
line("BN_WHISPER","Excluded",other,23)
check(count("officer")==1 and count("party")==2 and count("raid")==3
    and i:Rows("raid")[3].event=="CHAT_MSG_RAID_WARNING","leader and warning events retain their native context")
local whispers=i:Rows("whisper")
check(#whispers==2 and whispers[2].name==other and whispers[2].outgoing and i:Unread("whisper")==1,
    "outgoing whispers preserve the recipient")
check(i:TotalUnread()==9 and count("say")==0 and #world.sent==messages,"native rooms never relay")
i:MarkRead("guild")
check(i:TotalUnread()==7 and i:Unread("guild")==0,"marking a room read leaves other rooms alone")
c:event("GROUP_LEFT")
check(count("party")==0 and count("raid")==0 and count("whisper")==2 and count("guild")==3,"leaving a group only clears group data")
local inGroup,inRaid=true,true
e.IsInGroup=function() return inGroup end
e.IsInRaid=function() return inRaid end
c:event("GROUP_JOINED")
c:event("GROUP_ROSTER_UPDATE")
line("PARTY","New party")
line("RAID","New raid")
local partyRev,raidRev=i:Revision("party"),i:Revision("raid")
c:event("GROUP_ROSTER_UPDATE")
check(i:Revision("party")==partyRev and i:Revision("raid")==raidRev and count("party")==1 and count("raid")==1,
    "an ordinary roster update preserves both groups and draft audiences")
inRaid=false
c:event("GROUP_ROSTER_UPDATE")
check(i:Revision("raid")>raidRev and count("raid")==0 and i:Revision("party")==partyRev and count("party")==1,
    "a missing GROUP_LEFT cannot expose the old raid to the remaining party")
inGroup=false
c:event("GROUP_ROSTER_UPDATE")
check(i:Revision("party")>partyRev and count("party")==0 and count("guild")==3 and count("whisper")==2,
    "an explicit group departure clears party rows and invalidates drafts independently")
partyRev=i:Revision("party")
c:event("GROUP_ROSTER_UPDATE")
check(i:Revision("party")==partyRev,"repeated empty group updates are idempotent")
local guildRev,officerRev=i:Revision("guild"),i:Revision("officer")
local oldGuild=e.GetGuildInfo
e.GetGuildInfo=function() return c.guild,"New rank",5 end
c:event("GUILD_ROSTER_UPDATE")
check(count("guild")==3 and count("officer")==0 and #ns.Activities:History("officer")==0,
    "an actual guild rank change clears officer data")
check(i:Revision("guild")==guildRev and i:Revision("officer")>officerRev,"only the officer audience is invalidated on rank changes")
e.GetGuildInfo=oldGuild
line("OFFICER","Internal again")
c.guild=nil
i:OnEvent("PLAYER_GUILD_UPDATE")
line("GUILD","Guildless")
check(count("guild")==0 and count("officer")==0 and count("whisper")==2,"guildless players cannot use a logical home to read a native guild")
check(i:Revision("guild")>guildRev,"native guild departure invalidates the guild draft")
c.guild="Another Guild"
line("GUILD","New guild")
check(count("guild")==1 and i:Rows("guild")[1].text=="New guild","new native guild has independent history")
c.guild="Moonwatch"
i:OnEvent("PLAYER_GUILD_UPDATE")

local stamp=e.GetServerTime()
local function cached(text,delta) return {name=other,text=text,time=stamp+delta} end
local cache={cached("Yesterday",-86400),cached("Echo",-1),cached("Echo",0),cached("Pending",0)}
ns.ChatArchive.Load=function() return cache end
line("GUILD","Echo",other,24)
check(i:LoadGuild()==3 and i:LoadGuild()==0 and count("guild")==4,"cache matches live events once and retains genuinely repeated messages")
check(i:Rows("guild")[1].time==stamp-86400 and i:Unread("guild")==1,"earlier cached history does not create unread counts")
line("GUILD","Pending",other,25)
check(count("guild")==4,"a live echo arriving after cache loading cannot duplicate it")
i:Clear("guild")
check(count("guild")==0 and i:LoadGuild()==0,"explicit clearing suppresses cache import for this guild session")

line("CHANNEL","Other channel",other,26,2,"General")
line("CHANNEL","Wrong base",other,27,7,"General")
loom("First network line",28)
check(count("all")==1 and i:Unread("all")==1 and not a.account.reader,"only the actual joined channel is accepted")
local muted=ns.Ranks.Muted
ns.Ranks.Muted=function(_,speaker) return speaker==other end
loom("Muted",29)
line("GUILD","Still native",other,30)
check(count("all")==1 and count("guild")==1,"network mutes apply only to network traffic")
ns.Ranks.Muted=muted
local channelName=e.GetChannelName
local actions=ns.ChatActions
for _,standalone in ipairs({false,true}) do
    if standalone then ns.ChatActions=nil end
    e.GetChannelName=function() return 7,"Trade" end
    check(count("all")==0 and i:Unread("all")==0,"a reused channel number with a different name never exposes network history")
    e.GetChannelName=function() error("paused") end
    i:OnEvent("CHAT_MSG_CHANNEL","Unverified",other,nil,nil,nil,nil,nil,7,c.channel)
    check(count("all")==0 and i:Unread("all")==0,"an unavailable chat API neither throws nor exposes the log")
    e.GetChannelName=channelName
    check(count("all")==1,"restored access retains only verified rows")
end
ns.ChatActions=actions
local group,trade=ns.ChatGuard:Channel("group"),ns.ChatGuard:Channel("trade")
e.GetChannelName=function(name)
    if name==group then return 8 end
    if name==trade then return 9 end
    return channelName(name)
end
ns.ChatGuard.rooms.group={name=group,secured=true}
ns.ChatGuard.rooms.trade={name=trade,secured=true}
line("CHANNEL","Need a healer",other,31,8,group)
line("CHANNEL","Potion",other,32,9,trade)
check(count("group")==1 and count("trade")==1 and count("all")==1,"trade and group finder remain separate")
ns.ChatGuard.rooms.trade.failed=true
check(count("trade")==0 and i:Unread("trade")==0,"failed channels stop exposing saved rows")
ns.ChatGuard.rooms.group,ns.ChatGuard.rooms.trade=nil,nil
e.GetChannelName=channelName

local secret={}
e.issecretvalue=function(x) return x==secret end
line("WHISPER",secret,other)
line("WHISPER","Secret sender",secret)
line("WHISPER","Secret line",other,secret)
line("CHANNEL","Secret base",other,33,7,secret)
line("WHISPER",string.rep("x",1001),other)
check(count("whisper")==2 and count("all")==1,"secret and oversized values are discarded")
c.locked=true
line("GUILD","Restricted")
check(i:TotalUnread()==0 and count("guild")==0,"lockdown prevents reads and capture")
c.locked=false
check(count("guild")==1,"no restricted message retained")
line("GUILD","Grüße 👍",other)
check(#i:Rows("guild","👍")==1,"UTF-8 chat bodies and emoji remain searchable")
check(#i:Rows("guild","GRUESSE")==1 and #i:Rows("guild","GRÜSSE")==1,"German spellings match without altering chat text")
local can=ns.Ranks.Can
ns.Ranks.Can=function(self,key,name)
    if key=="chat" and (not name or name==c.full) then return false end
    return can(self,key,name)
end
loom("Read only member")
check(#i:Rows("all","read only")==1 and not ns.Ranks:Can("chat"),"a writing restriction never prevents reading")
ns.Ranks.Can=can
assert(i:SetKeep(true))
check(i:Keep() and #i.saved==0,"opt-in does not retroactively save past lines")
line("WHISPER","Never archive","Nova Star")
i:MarkRead("whisper",other)
check(i:Unread("whisper")==1 and i:Unread("whisper",other)==0 and i:Unread("whisper","Nova Star")==1,
    "reading a whisper thread preserves other unread conversations")
line("GUILD","Never archive",other)
loom("GL4.example")
loom(string.rep("a",64))
check(#i.saved==0,"native messages, invitations and obvious master keys stay out of SavedVariables")
for n=1,205 do loom("Line "..n,100+n) end
check(count("all")==200 and i:Unread("all")==200 and i:Rows("all")[1].text=="Line 6","bounded room and unread counters")
check(#i.saved==200 and i.saved[1].text=="Line 6" and i.saved[200].text=="Line 205","saved network history has the same limit")
i:Start()
check(i:Unread("all")==200 and count("whisper")==3,"same-membership refresh preserves the current session")
local log=c:logout()
check(not i:Keep() and not next(i.rooms),"logout drops all in-memory buffers")
local prior=log.GuildLoomAccess.accounts[a.scope].reader.logs[c.full:lower()]
prior[1].time="bad date"
prior[2].name={}
prior[3].text="GL4.hidden"
prior[4].text=string.rep("b",64)
local alt=player("Mira West",log)
check(not alt.ns.ChatInbox:Keep() and #alt.ns.ChatInbox:Rows("all")==0,"main's log is private to the original character")
local back=player(c.name,alt:logout())
world:Advance(5)
local inbox=back.ns.ChatInbox
check(inbox:Keep() and #inbox:Rows("all")==196 and inbox:TotalUnread()==0,"restored rows remain read")
check(#inbox.saved==196 and inbox.saved[1].text=="Line 10","malformed records and credentials are discarded on restore")
check(#inbox:Rows("guild")==0 and #inbox:Rows("whisper")==0,"native sessions do not survive a login")
assert(inbox:SetKeep(false))
check(#inbox:Rows("all")==0 and not back.ns.Access.account.reader,"turning off retention also drops previous session rows")
assert(inbox:SetKeep(true))
assert(inbox:Push("all",other,"Temporary"))
inbox:Clear("all")
check(inbox:Keep() and #inbox.saved==0 and #inbox:Rows("all")==0,"clearing wipes the saved log and current network room")
assert(inbox:Push("all",other,"New line"))
assert(inbox:SetKeep(false))
check(not inbox:Keep() and not back.ns.Access.account.reader and #inbox:Rows("all")==1,"turning recording off deletes saved copies")
local guest=player("Alba South")
assert(guest.ns.Access:Join(assert(back.ns.Access:Invite("guest",guest.full,1,true,true))))
world:Advance(10)
check(guest.ns.Access:Active() and not guest.ns.ChatInbox:SetKeep(true) and not guest.ns.ChatInbox:Keep(),"guest sessions cannot be retained")
assert(inbox:SetKeep(true))
assert(inbox:Push("all",other,"Previous network"))
assert(back.ns.Access:Rotate(ns.Crypto.SHA256("rotate reader")))
check(not inbox:Keep() and #inbox:Rows("all")==0 and not back.ns.Access.account.reader,"key rotation cannot expose old history")
print("Chat inbox: "..checks.." checks passed (offline)")
