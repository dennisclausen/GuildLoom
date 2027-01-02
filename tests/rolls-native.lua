-- Contract tests for the 71619 game boundary. No connected clients or UI.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local e=setmetatable({},{__index=_G})
e._G=e
local clock,secret,apiCalls=100,{},0
local selfName,other,third="Mira North","Mira West","Anna Moon"
local ns={L=setmetatable({},{__index=function(_,k) return k end})}
function ns:PlayerName() return selfName end
function ns:CanonicalName(s) return (s:gsub("%-Hidden$","")) end
function ns:RegionalNames() return true end
local R={live={},recent={},sent={},manual={}}
function R:Active() return self.enabled end
function R:Drop(info)
    if self.live[info.key] then return self.live[info.key] end
    self.live[info.key]=info
    info.votes={}
    return info
end
function R:Vote(d,n,c,v) d.votes[n]={choice=c,roll=v} end
function R:Finish(d,n,result)
    d.winner,d.reason=n,result
    self.recent[d.key],self.live[d.key]=d,nil
end
function R:SendDrop(d) self.sent[#self.sent+1]=d end
function R:ManualRoll(...) self.manual[#self.manual+1]={...} end
local frame
function e.CreateFrame()
    assert(not frame)
    frame={events={}}
    function frame:SetScript(name,handler) assert(name=="OnEvent");self.handler=handler end
    function frame:RegisterEvent(event)
        if event=="LOOT_SLOT_CHANGED" then error("event unavailable") end
        self.events[event]=true
    end
    function frame:UnregisterAllEvents() self.events={} end
    return frame
end
local function event(key,...)
    assert(frame.events[key],key)
    frame.handler(frame,key,...)
end
local function unexpected() apiCalls=apiCalls+1 end
e.RCLootCouncil=setmetatable({},{__index=unexpected,__newindex=unexpected})
e.GroupLootContainer=e.RCLootCouncil
e.ConfirmLootRoll,e.GiveMasterLoot=unexpected,unexpected
e.issecretvalue=function(s) return s==secret end
e.GetTime=function() return clock end
e.GetServerTime=function() return 1800000000+math.floor(clock) end
local zone="Blackrock Spire"
e.GetInstanceInfo=function() return zone,"party",1,nil,nil,nil,nil,229 end
local raid,method,partyIndex,raidIndex=true,3
e.C_PartyInfo={GetLootMethod=function() return method,partyIndex,raidIndex end}
e.IsInGroup=function() return true end
e.IsInRaid=function() return raid end
e.GetRaidRosterInfo=function(i)
    if i==1 then return selfName end
    if i==2 then error("roster loading") end
    if i==4 then return secret end
    if i==40 then return other.."-Hidden" end
end
e.UnitFullName=function(token) if token=="party1" then return "Anna","Moon" end end
local link="|cffa335ee|Hitem:19019::::::::::|h[Blade]|h|r"
local rolls,actions={},{}
e.GetLootRollItemLink=function(i) return rolls[i] end
local need=true
e.GetLootRollItemInfo=function(i) return 404,"Blade",1,4,true,need,true,false,0,0,4,0,false end
e.GetLootRollTimeLeft=function(i) return rolls[i] and 59500 end
e.RollOnLoot=function(id,kind) actions[#actions+1]={id,kind} end
local header="|HlootHistory:%d|h[Loot]|h: "
e.LOOT_ROLL_NEED=header.."%s has selected Need for: %s"
e.LOOT_ROLL_GREED_SELF=header.."You have selected Greed for: %s"
e.LOOT_ROLL_ROLLED_NEED=header.."Need Roll - %d for %s by %s"
e.LOOT_ROLL_ALL_PASSED=header.."Everyone passed on: %s"
e.LOOT_ROLL_PASSED=header.."%s passed on: %s"
e.LOOT_ROLL_WON=header.."%s won: %s"
e.LOOT_ROLL_YOU_WON=header.."You won: %s"
e.LOOT_ROLL_ROLLED_GREED="|HlootHistory:%1$d|h[Beute]|h: %4$s würfelt für %3$s eine %2$d (Gier)."
e.LOOT_ITEM="%s receives loot: %s."
e.LOOT_ITEM_SELF_MULTIPLE="You receive loot: %sx%d."
e.RANDOM_ROLL_RESULT="%s würfelt. Ergebnis: %d (%d-%d)"
local function chat(format,...) event("CHAT_MSG_LOOT",string.format(format,...)) end
local path="GuildLoom_Rolls/Native.lua"
local chunk=setfenv and setfenv(assert(loadfile(path)),e) or assert(loadfile(path,"t",e))
chunk("GuildLoom_Rolls",{ns=ns,R=R})
R:StartNative()
check(not frame,"no native frame before activation")
R.enabled=true
R:StartNative();R:StartNative()
check(frame and frame.handler and not frame.events.LOOT_SLOT_CHANGED,"initialization tolerates unavailable events")
check(table.concat(R:Members(),",")==selfName..","..other,"sparse and restricted raid members")
method,raidIndex=2,40
check(R:IsMaster(other) and not R:IsMaster(selfName),"the raid master looter is identified by raid slot")
raid,partyIndex,raidIndex=false,1,nil
check(R:IsMaster(third) and table.concat(R:Members(),",")==selfName..","..third,"party names preserve surnames")
method=secret
check(not R:IsMaster(third),"restricted loot method is never master")
raid,method,partyIndex=true,3,nil
local function open(id,handle)
    rolls[id]=link
    event("START_LOOT_ROLL",id,60000,handle)
    for _,d in pairs(R.live) do if d.rollID==id then return d end end
end
local a,b=open(7,41),open(8,42)
check(a and b and a.key~=b.key and a.itemID==19019 and a.ends==159.5 and a.icon==404 and a.quality==4
    and a.canNeed and a.canGreed and not a.canDE and a.bop and #actions==0,"separate simultaneous drops with native timing and eligibility")
check(not R:NativeRoll(a,"de") and not R:NativeRoll({key=a.key},"need") and not R:NativeRoll(a,"bad"),"no unsupported or stale clicks")
need=secret
check(not R:NativeRoll(a,"need") and #actions==0,"check eligibility again at click time")
need=true
local left=e.GetLootRollTimeLeft
e.GetLootRollTimeLeft=function() return secret end
check(not R:NativeRoll(a,"pass") and #actions==0,"never act when native time remaining is restricted")
e.GetLootRollTimeLeft=left
local submit=e.RollOnLoot
e.RollOnLoot=function() error("native action unavailable") end
check(not R:NativeRoll(a,"need") and not a.picked,"a rejected native action leaves the actual roll available")
e.RollOnLoot=submit
check(R:NativeRoll(a,"need") and actions[1][1]==7 and actions[1][2]==1 and not next(a.votes),
    "native BoP confirmation remains in charge of the actual choice")
check(R:NativeRoll(b,"greed") and actions[2][2]==2,"greed uses roll input 2")
chat(e.LOOT_ROLL_NEED,41,other,link)
chat(e.LOOT_ROLL_GREED_SELF,42,link)
check(a.votes[other].choice=="need" and not a.votes[selfName] and b.votes[selfName].choice=="greed","chat handle identifies identical drops")
chat(e.LOOT_ROLL_ROLLED_NEED,41,83,link,"|Hplayer:"..other..":12|h[Other]|h")
event("CHAT_MSG_LOOT","|HlootHistory:42|h[Beute]|h: "..third.." würfelt für "..link.." eine 66 (Gier).")
check(a.votes[other].roll==83 and b.votes[third].roll==66,"localized positional placeholders and player hyperlinks")
event("LOOT_ROLLS_COMPLETE",41)
chat(e.LOOT_ROLL_WON,41,other,link)
check(a.winner==other and a.reason=="won" and not b.reason,"a delayed win resolves only the completed handle")
chat(e.LOOT_ROLL_ROLLED_NEED,41,80,link,third)
check(a.votes[third].roll==80,"a confirmed win does not discard late roll numbers")
chat(e.LOOT_ROLL_ALL_PASSED,42,link)
check(b.reason=="passed" and not b.votes.Everyone and not R:NativeRoll(b,"pass"),"all-pass finishes the roll")
local mine=open(9,43)
chat(e.LOOT_ROLL_YOU_WON,43,link)
check(mine.winner==selfName,"a localized self win is not a player named You")
local h=open(10,45)
e.C_LootHistory={GetSortedInfoForDrop=function(encounter,key)
    assert(encounter==0 and key==45)
    return {itemHyperlink=link,rollInfos={{playerName=other,state=1,roll=98},{isSelf=true,state=3},
        {playerName=third,state=5},{playerName=secret,state=0},secret},winner={playerName=other,state=1,roll=98}}
end}
event("LOOT_HISTORY_UPDATE_DROP",0,45)
check(h.winner==other and h.votes[other].roll==98 and h.votes[other].choice=="need"
    and h.votes[selfName].choice=="greed" and h.votes[third].choice=="pass","history enums map to choices including trash encounter zero")
event("START_LOOT_ROLL",11,60000,46)
check(not next(R.live),"uncached link waits")
rolls[11]=link
R:NativeTick(clock+0.2)
local _,delayed=next(R.live)
check(delayed and R:NativeRoll(delayed,"pass") and actions[3][2]==0,"a late item is resolved without auto-rolling")
event("CANCEL_LOOT_ROLL",11)
check(delayed.reason=="cancelled" and not next(R.live),"individual cancellation")
clock,R.recent=clock+8,{}
local c=open(12,47)
event("MAIN_SPEC_NEED_ROLL",12,99,true)
check(c.votes[selfName].roll==99 and not c.reason,"a provisional leader is not a confirmed winner")
event("LOOT_ITEM_ROLL_WON",link,1,1,99)
check(c.winner==selfName,"local win event settles a unique active item")
open(13,48);open(14,49)
event("LOOT_ITEM_ROLL_WON",link,1,1,100)
check(next(R.live),"no guessing between identical rolls without a handle")
event("CANCEL_ALL_LOOT_ROLLS")
event("START_LOOT_ROLL",secret,60000,50)
event("CHAT_MSG_LOOT",secret)
event("LOOT_HISTORY_UPDATE_DROP",secret,45)
check(not next(R.live) and #actions==3,"cancellation and restricted events are safe")

-- Master mode observes the actual loot receipt. Clearing a slot alone
-- cannot prove who received the item.
e.GetLootThreshold=function() return 3 end
e.GetNumLootItems=function() return 4 end
e.GetLootSlotType=function(slot) return slot==4 and 2 or 1 end
e.GetLootSlotLink=function() return link end
e.GetLootSourceInfo=function() return "Creature-0-1-2-3-823-ABC123" end
e.GetLootSlotInfo=function(slot) return 404,"Blade",1,0,slot==3 and 2 or 4,false,false end
method,raidIndex=2,40
event("LOOT_OPENED")
check(#R.sent==0 and next(R.live),"non-master sees local loot without publishing")
event("PARTY_LOOT_METHOD_CHANGED")
clock,R.recent=clock+8,{}
raidIndex=1
event("LOOT_OPENED")
event("LOOT_CLOSED")
clock=clock+2
event("LOOT_OPENED")
check(#R.sent==2 and #R.sent[1].key<=48 and R.sent[1].key~=R.sent[2].key and not R.sent[1].winner,
    "reopening the corpse keeps distinct copies without reposting money or low quality slots")
event("CHAT_MSG_SYSTEM",string.format(e.RANDOM_ROLL_RESULT,other,42,1,100))
event("CHAT_MSG_SYSTEM",string.format(e.RANDOM_ROLL_RESULT,"Unrelated Person",76,1,100))
event("CHAT_MSG_SYSTEM",string.format(e.RANDOM_ROLL_RESULT,other,200,1,100))
check(#R.manual==1 and R.manual[1][1]==other and R.manual[1][2]==42 and not next(R.sent[1].votes),
    "manual rolls stay separate and validate roster membership and range")
chat(e.LOOT_ITEM,other,link)
chat(e.LOOT_ITEM_SELF_MULTIPLE,link,2)
check(R.sent[1].winner==other and R.sent[2].winner==selfName and not next(R.live),"master winners come from actual loot receipts")
clock,R.recent=clock+8,{}
event("LOOT_OPENED")
check(#R.sent==2 and not next(R.live),"reopening an awarded corpse after the HUD grace period cannot post it again")
e.GetNumLootItems=function() return 1 end
e.GetLootSourceInfo=function() return "Creature-0-1-2-3-823-ABC456" end
event("LOOT_OPENED")
local late=R.sent[3]
R:Finish(late,nil,"expired")
clock,R.recent=clock+210,{}
zone="Another instance"
chat(e.LOOT_ITEM,other,link)
zone="Blackrock Spire"
raidIndex=40
chat(e.LOOT_ITEM,other,link)
raidIndex=1
chat(e.LOOT_ITEM,"Unrelated Person",link)
check(not late.winner,"late awards must match the instance, master looter and current roster")
chat(e.LOOT_ITEM,other,link)
check(late.winner==other and R.recent[late.key]==late,"a later matching master receipt resolves the timed-out drop")
e.GetLootSourceInfo=function() return "Creature-0-1-2-3-823-ABC789" end
event("LOOT_OPENED")
event("GROUP_LEFT")
chat(e.LOOT_ITEM,other,link)
check(not R.sent[4].winner,"leaving a group discards unassigned master loot watches")
e.GetLootSourceInfo=nil
event("LOOT_OPENED")
clock=clock+5
event("LOOT_OPENED")
check(#R.sent==5,"an outstanding item does not repeat without a source GUID")
event("GROUP_LEFT")
local stale=frame.handler
R.enabled=false
R:StopNative()
stale(frame,"START_LOOT_ROLL",13,60000,48)
check(not next(frame.events) and not frame.handler and not next(R.live) and not R:NativeRoll(a,"need"),
    "disabling releases all events and ignores previous callbacks")
R.enabled=true
R:StartNative()
check(open(13,48) and apiCalls==0,"re-enable uses the same event frame without touching native windows or awarding items")
R:StopNative()

-- Cross the production model boundary. Timing, confirmation, history and
-- delayed master receipts should work with the actual plugin lifecycle.
frame=nil
ns.Access={name=selfName}
ns.Plugins={IsEnabled=function(_,id) return id=="rolls" and R.enabled end,Install=function() end}
e.GuildLoom_BundledPlugin=function() return ns,R end
local private={}
for _,name in ipairs({"Rolls","Native","Plugin"}) do
    local file="GuildLoom_Rolls/"..name..".lua"
    local f=setfenv and setfenv(assert(loadfile(file)),e) or assert(loadfile(file,"t",e))
    f("GuildLoom_Rolls",private)
end
R.db={}
R:Enable()
method,raidIndex=3,nil
local production=open(15,99)
check(R:Choose(production,"greed") and not R:Choose(production,"need") and not production.picked,
    "the real model debounces clicks without recording an unconfirmed roll")
chat(e.LOOT_ROLL_GREED_SELF,99,link)
chat(e.LOOT_ROLL_WON,99,other,link)
chat(e.LOOT_ROLL_ROLLED_NEED,99,87,link,other)
check(#R.db.history==2 and R.db.history[1].name==other and R.db.history[1].won and R.db.history[1].roll==87
    and R.db.history[2].choice=="greed","late votes replace the settled journal entry in place")
event("CHAT_MSG_SYSTEM",string.format(e.RANDOM_ROLL_RESULT,other,32,1,50))
check(#R.db.manual==1 and R.db.manual[1].high==50 and #R.db.history==2,"manual rolls never affect loot history")
method,raidIndex=2,40
local remote=assert(R:RemoteDrop({key="m:corpse:19019:1",itemID=19019,item="Blade",master=true},other))
R:Tick(clock)
clock=clock+181
R:Tick(clock)
clock=clock+8
R:Tick(clock)
check(not R.live[remote.key] and not R.recent[remote.key],"the model retires a remote offer after its grace period")
chat(e.LOOT_ITEM,selfName,link)
check(#R.db.history==3 and R.db.history[1].master and R.db.history[1].won and R.db.history[1].name==selfName,
    "actual receipt restores a timed-out remote award with its original context")
frame.UnregisterAllEvents=nil
function frame:UnregisterEvent(k) self.events[k]=nil end
R.enabled=false
R:Disable()
check(not frame.handler and not next(frame.events) and not R.live and apiCalls==0,"safe cleanup with individual event unregistration")
print("Native rolls: "..checks.." checks passed (offline)")
