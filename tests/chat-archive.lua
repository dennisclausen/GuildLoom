local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local denied,secret={},{}
local calls,writes=0,0
local guild,active,locked="Moonwatch",true,false
local info={clubType=2,name=guild}
local officer={streamType=2,streamId=3,leadersAndModeratorsOnly=true}
local normal={streamType=1,streamId=5,leadersAndModeratorsOnly=false}
local first={epoch=1700000000000000,position=10}
local last={epoch=1700000001999999,position=5}
local ranges={{oldestMessageId=first,newestMessageId=last}}
local function message(id,text)
    return {author={name="Aria West-TestRealm"},destroyed=false,messageId=id,content=text}
end
local messages={message(last,"After"),message(first,"First"),message({epoch=last.epoch,position=2},"Before")}
local api={
    GetGuildClubId=function() return 7 end,
    GetClubInfo=function(id) assert(id==7);return info end,
    GetStreams=function(id) assert(id==7);return {officer,normal} end,
    GetMessageRanges=function(id,stream)
        calls=calls+1
        assert(id==7 and stream==5)
        return ranges
    end,
    GetMessagesBefore=function(id,stream,newest,count)
        assert(id==7 and stream==5 and newest==last and count==100)
        return messages
    end,
}
local function forbidden() writes=writes+1;error("unexpected write") end
for _,name in ipairs({"SubscribeStream","RequestMoreMessagesBefore","SetAutoAdvanceStreamViewMarker",
    "SetStreamViewMarker","SendMessage","FocusStream"}) do api[name]=forbidden end
local env=setmetatable({
    C_Club=api,Enum={ClubType={Guild=2},ClubStreamType={Guild=1,Officer=2}},
    GetGuildInfo=function(unit) assert(unit=="player");return guild end,
    issecretvalue=function(x) return x==secret end,
    canaccesstable=function(t) return t~=denied end,
    RegionalUniqueNamesEnabled=function() return true end,
},{__index=_G})
local ns={L={},ChatGuard={IsLocked=function() return locked end},Access={Active=function() return active end}}
for _,name in ipairs({"Core","ChatArchive"}) do
    local path="GuildLoom/"..name..".lua"
    local load=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
    load("GuildLoom",ns)
end
local archive=ns.ChatArchive
check(calls==0,"loading the module does not access the archive")
local rows=archive:Load()
check(#rows==3 and rows[1].text=="First" and rows[2].text=="Before" and rows[3].text=="After",
    "guild cache orders timestamps and positions independently of stream order")
check(rows[1].name=="Aria West" and rows[3].time==1700000001 and not rows[3].messageId,"convert microseconds and regional name")
rows[1].text="local edit"
check(messages[2].content=="First" and archive:Load()[1].text=="First","cache entries stay untouched")
local count=calls
locked=true
check(#archive:Load()==0,"lockdown")
locked,active=false,false
check(#archive:Load()==0,"inactive network")
active,guild=true,nil
check(#archive:Load()==0,"guildless alt")
guild="Another Guild"
check(#archive:Load()==0,"stale club after guild change")
guild=info.name
normal.leadersAndModeratorsOnly=true
check(#archive:Load()==0,"restricted streams never qualify")
normal.streamType,normal.leadersAndModeratorsOnly=2,false
check(#archive:Load()==0 and calls==count,"officer streams never reach the range lookup")
normal.streamType=1
messages[1].destroyed=true
messages[3].content=secret
messages[4]=denied
messages[5]=message(secret,"Restricted identifier")
messages[6]=message(first,"Hidden author")
messages[6].author.name=secret
messages[7]=message(first,"Hidden position")
messages[7].messageId={epoch=first.epoch,position=secret}
messages[8]=message(first,"Invalid author")
messages[8].author.name="|Hfake"
rows=archive:Load()
check(#rows==1 and rows[1].text=="First","skip deleted, secret and malformed rows")
local oversized={}
for i=1,104 do oversized[i]=message({epoch=first.epoch,position=i},"Line "..i) end
messages=oversized
check(#archive:Load()==100,"bounded response")
ranges[1].newestMessageId=secret
check(#archive:Load()==0,"secret range")
ranges={}
check(#archive:Load()==0,"empty cache")
api.GetGuildClubId=function() error("Clubs loading") end
check(#archive:Load()==0,"client API errors are optional")
env.C_Club=nil
check(#archive:Load()==0 and writes==0,"older clients need no archive and the adapter has no side effects")
print("Guild chat archive: "..checks.." checks passed (offline)")
