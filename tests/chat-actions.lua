-- Exercise actual membership and channel guards. Keep all native API calls
-- in the simulated client so neither direct submissions nor drafts can leak.
local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local c=login("Mira North","Moonwatch",nil,nil,true,nil,"Horde",nil,{region=3,pvp=true})
local ns,e=c.ns,c.e
local actions=ns.ChatActions
local sent,failed,drafts={},0,{}
local function send(text,kind,language,target)
    sent[#sent+1]={text=text,kind=kind,language=language,target=target}
end
e.C_ChatInfo.SendChatMessage=send
e.SendChatMessage=function() failed=failed+1 end
e.ChatFrameUtil.OpenChat=function(text,frame) drafts[#drafts+1]={text=text,frame=frame} end
check(not actions:Status("all") and not actions:Send("guild","No membership"),"inactive reader")
assert(ns.Access:Create("Northern Lights",{c.guild},ns.Crypto.SHA256("offline chat actions")))
local function submit(id,text,name,kind,to,encoded)
    local n=#sent
    local ok,err,mode=actions:Send(id,text,name)
    check(ok and not err and not mode and #sent==n+1,"one submission to "..id)
    local m=sent[n+1]
    check(m.kind==kind and m.target==to and m.language==nil and m.text==(encoded or text),"only the chosen destination for "..id)
end
local function refuse(id,text,name)
    local n,d=#sent,#drafts
    local ok,err=actions:Send(id,text,name)
    check(not ok and type(err)=="string" and #sent==n and #drafts==d,"no delivery or draft on refusal")
end

local joins=c.joins
local writable,reason,connected=actions:Status("all")
check(writable and not reason and connected,"active guarded channel")
for _,id in ipairs({"group","trade"}) do
    writable,reason,connected=actions:Status(id)
    check(not writable and reason and not connected,"topic initially disconnected")
    refuse(id,"No implicit join")
end
check(c.joins==joins and not actions:Join("guild"),"opening or typing does not join any topic")
submit("all","Ready 👍",nil,"CHANNEL","7","Ready :thumbs_up:")
local link="|cffa335ee|Hitem:192:0|h[First :heart:]|h|r"
submit("guild",link,nil,"GUILD",nil)
submit("officer","Officer meeting",nil,"OFFICER",nil)
check(not next(ns.Activities.history),"sending does not manufacture echoed messages")
local original=e.GetChannelName
e.GetChannelName=function() return 11,c.channel end
submit("all","Moved",nil,"CHANNEL","11")
e.GetChannelName=function() return 11,"Trade" end
refuse("all","Different channel")
e.GetChannelName=function() return 0 end
refuse("all","Closed")
e.GetChannelName=original
local r,can=ns.Ranks,ns.Ranks.Can
r.Can=function(self,k,...) if k=="chat" then return false end;return can(self,k,...) end
writable,reason,connected=actions:Status("all")
check(not writable and reason and connected,"read-only retains channel access")
refuse("all","Muted")
submit("guild","Native guild",nil,"GUILD")
r.Can=can
e.C_GuildInfo=e.C_GuildInfo or {}
e.C_GuildInfo.CanSpeakInGuildChat=function() return false end
e.C_GuildInfo.CanSpeakInOfficerChat=function() return false end
refuse("guild","Read only")
refuse("officer","No WoW permission")
e.C_GuildInfo.CanSpeakInGuildChat=nil
e.C_GuildInfo.CanSpeakInOfficerChat=nil
c.guild=nil
refuse("guild","Guildless")
refuse("officer","Guildless")
c.guild="Moonwatch"
e.IsInGroup=function() return true end
e.IsInRaid=function() return false end
submit("party","Hi party",nil,"PARTY")
refuse("raid","Not a raid")
e.IsInRaid=function() return true end
submit("raid","Hi raid",nil,"RAID")
e.IsInGroup=function() return false end
refuse("party","Party left")
writable,reason,connected=actions:Status("whisper","")
check(not writable and reason and connected,"no implicit reply recipient")
refuse("whisper","Missing recipient")
refuse("whisper","Incomplete name","Frost")
refuse("whisper","Malformed name","Aria West /g")
submit("whisper","Hello","Aria West-HiddenRealm","WHISPER","Aria West")
submit("whisper","Hello again","Äria Weßt","WHISPER","Äria Weßt")
refuse("other","Unsupported")
refuse("guild","  /run print(1)")
refuse("guild","hello\n/g test")
refuse("guild","  ")
refuse("guild",string.rep("x",256))
refuse("guild",string.rep("x",248).."👍")
submit("guild",string.rep("x",255),nil,"GUILD")
local secret={}
e.issecretvalue=function(x) return x==secret end
refuse("all",secret)
refuse("whisper","Secret",secret)
e.GetChannelName=function() return secret end
refuse("all","Hidden channel")
e.GetChannelName=function() error("Disconnected") end
refuse("all","Unavailable channel")
e.GetChannelName=original
local guildInfo=e.GetGuildInfo
e.GetGuildInfo=function() error("Unavailable") end
refuse("guild","Unavailable guild")
e.GetGuildInfo=guildInfo
c.locked=true
refuse("all","Locked")
refuse("guild","Locked")
check(not actions:Join("trade") and not actions:Draft("all","Locked"),"lockdown also blocks handoff and joins")
c.locked=false
local attempts=0
e.C_ChatInfo.SendChatMessage=function() attempts=attempts+1;error("Unavailable") end
refuse("guild","Restricted")
check(attempts==1 and failed==0,"a rejected API call cannot trigger another submission")
e.C_ChatInfo.SendChatMessage=function() return false end
refuse("guild","Rejected")
e.C_ChatInfo.SendChatMessage=nil
e.SendChatMessage=send
submit("guild","Older client",nil,"GUILD")
e.SendChatMessage=nil
local ok,msg,mode=actions:Send("all","Draft")
check(ok and msg and mode=="draft" and drafts[1].text=="/7 Draft","native handoff requires Enter")
e.ChatFrameUtil.GetActiveWindow=function() return {} end
refuse("guild","Existing conversation")
e.ChatFrameUtil.GetActiveWindow=nil
refuse("guild",string.rep("x",255))
refuse("whisper","Draft","Aria West")
e.ChatFrameUtil.SendTellWithMessage=function(target,text) drafts[#drafts+1]={target=target,text=text} end
ok,msg,mode=actions:Draft("whisper","Check","Aria West")
check(ok and msg and mode=="draft" and drafts[2].target=="Aria West" and drafts[2].text=="Check","multiword recipient preserved")
e.C_ChatInfo.SendChatMessage=send
e.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=function() return true end
ok,msg,mode=actions:Send("guild","Manual")
check(ok and mode=="draft" and drafts[3].text=="/g Manual","server restriction uses manual chat")
e.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=nil
for _,id in ipairs({"group","trade"}) do
    check(actions:Join(id) and actions:Status(id),"explicit protected join")
    submit(id,"Topic",nil,"CHANNEL","7")
end
check(c.joins==joins+2,"one request for each extra room")
local count=#sent
world:Advance(5)
check(#sent==count and #drafts==3 and failed==0,"no queued chat or competing editor")
ns.Access:Leave()
refuse("guild","No membership")
print("Chat actions: "..checks.." checks passed (offline)")
