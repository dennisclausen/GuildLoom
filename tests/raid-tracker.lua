-- Real login, plugin lifecycle, calendar records and saved variables.
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local checks,updates,recaps,reads=0,0,{},0
local function check(value,label)
    checks=checks+1
    assert(value,label)
end
local function enter(saved)
    local c=login("Mira North","Oak",saved,nil,false,nil,"Horde",nil,{region=3,pvp=true})
    local ns=c.ns
    if not saved then
        assert(ns.Access:Create("Northern Lights",{"Oak","Pine"},ns.Crypto.SHA256("offline tracker")))
        assert(ns.Plugins:SetEnabled("loot",true))
    end
    ns.Loot.RaidUpdated=function() updates=updates+1 end
    ns.Loot.OnRaidFinished=function(_,raid) recaps[#recaps+1]=raid.id end
    return c,ns.Loot,ns.LootCouncil.db
end
local c,loot,db=enter()
local function schedule(title,place,time)
    return assert(c.ns.Features:AddRaidEvent(title,time or "2023-11-14 22:30",place,120)).id
end
local mc=schedule("Sunday MC / Team A","OG")
local other=schedule("Raid night","Blackwing Lair")
local future=schedule("MC future raid","UC","2023-11-16 22:30")
schedule("MCTEST","OG")

local grouped,instance,kind,capacity=false,"Molten Core","raid",40
local hidden={}
local roster={
    {"On Bench","Orgrimmar",true},{"Offline Player",instance,false},{hidden,instance,true},
    {"Hidden Zone",hidden,true},{"Hidden State",instance,hidden},[40]={"Jon South-Realm",instance,true},
}
local function setup()
    c.e.issecretvalue=function(x) return x==hidden end
    c.e.IsInRaid=function() return grouped end
    c.e.GetInstanceInfo=function() return instance,kind,1,"Normal",capacity end
    c.e.GetRaidRosterInfo=function(i)
        reads=reads+1
        if i==10 then error("temporarily unavailable") end
        local row=roster[i]
        if row then return row[1],0,1,60,"Mage","MAGE",row[2],row[3] end
    end
end
setup()
db.raidSessions={{instance="Interrupted save"},"bad row"}
check(#loot:RaidSessions()==0,"Incomplete saved rows cannot break the next login")
check(not loot:RefreshRaid(),"No raid before joining a group")
grouped,kind=true,"pvp"
check(not loot:RefreshRaid(),"Battlegrounds do not count as raids")
kind,capacity="party",5
check(not loot:RefreshRaid(),"Ordinary dungeons do not count as raids")
kind,capacity="raid",40
c:event("PLAYER_ENTERING_WORLD")
local raid=assert(loot:CurrentRaid())
check(raid.title=="Sunday MC / Team A" and raid.event==mc and raid.automatic,"Unambiguous alias and time window")
check(not db.event,"Automatic matching leaves the manual selection unchanged")
check(raid.members["mira north"]=="Mira North" and raid.members["jon south"]=="Jon South","Self and sparse regional raid roster")
local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
check(count(raid.members)==2,"Excludes offline, unavailable, secret and out-of-zone members")
local before=updates
for _=1,50 do c:event("GROUP_ROSTER_UPDATE") end
check(reads==40 and updates==before,"Coalesces roster bursts and UI updates")
roster[2]={"Late Arrival",instance,true}
world.time=world.time+1
c:event("GROUP_ROSTER_UPDATE")
check(raid.members["late arrival"] and updates==before+1,"Collects actual late arrivals")
db.autoRaid=false
check(not loot:RefreshRaid().event and raid.title==instance,"Automatic matching can be disabled")
assert(loot:SelectEvent(other))
check(loot:RefreshRaid().event==other and not raid.automatic,"Manual selection overrides automatic matching")
db.autoRaid=true
assert(loot:SelectEvent(future))
check(loot:LinkedEvent()==future and loot:LinkedEvent(true)==mc,"An out-of-window import selection does not block a live raid")
local stamp=c.e.GetServerTime()
local row={id=stamp.."-7",time=stamp,name="Jon South",itemID=1234}
local ok,why=loot:Record(row,"import")
check(not ok and why=="outside","Manual imports retain their selected event's time filter")
assert(loot:Record(row,"award"))
check(db.awards[row.id].event==mc and db.awards[row.id].raid==raid.id,"Live awards use the observed session and the matching event")
assert(loot:SelectEvent(nil))
check(loot:RefreshRaid().event==mc,"Re-evaluates after manual selection is cleared")

kind=hidden
check(not loot:RefreshRaid(),"Suppresses attribution while instance data is restricted")
world.time=world.time+181
loot:RefreshRaid()
kind="raid"
check(loot:RefreshRaid()==raid and #recaps==0,"Restricted instance data cannot trigger a recap")
kind="none"
c:event("ZONE_CHANGED_NEW_AREA")
check(not loot:CurrentRaid() and #recaps==0,"A brief exit pauses attribution without an early recap")
kind="raid"
world.time=world.time+60
check(loot:RefreshRaid()==raid,"A wipe does not split a session")
local id=raid.id
local saved=c:logout()
check(not raid.finish and #recaps==0,"Logout checkpoints a session without a recap")
c,loot,db=enter(saved)
setup()
c:event("PLAYER_ENTERING_WORLD")
raid=assert(loot:CurrentRaid())
check(raid.id==id and #loot:RaidSessions()==1 and raid.members["late arrival"],"Reload resumes the raid and retains attendance")
instance="Pechschwingenhort"
c:event("ZONE_CHANGED_NEW_AREA")
local nextRaid=assert(loot:CurrentRaid())
check(nextRaid.event==other and nextRaid.id~=id,"Localized zone matches the meeting point")
check(raid.finish and recaps[1]==id,"Instance change finishes the previous raid once")
grouped=false
c:event("GROUP_LEFT")
c:event("GROUP_LEFT")
check(nextRaid.finish and recaps[2]==nextRaid.id and #recaps==2,"A confirmed departure produces exactly one recap")
check(loot:RaidSessions()[1]==nextRaid and loot:RaidSessions()[2]==raid,"Newest session first")

schedule("Molten Core team B","UC")
grouped,instance=true,"Molten Core"
raid=assert(loot:RefreshRaid())
check(not raid.event and raid.title==instance,"Overlapping events with the same instance are ambiguous")
kind="none"
loot:RaidTick(world.time)
world.time=world.time+181
loot:RaidTick(world.time)
check(raid.finish and #recaps==3,"A sustained zone exit ends the session even when still grouped")
kind,instance="raid","Unknown Citadel"
raid=assert(loot:RefreshRaid())
check(not raid.event and raid.title==instance,"Unscheduled raid keeps a local summary")
db.trackRaids=false
check(not loot:RefreshRaid() and raid.finish and #recaps==3,"Tracking opt-out is silent and immediate")
db.trackRaids=true
raid=assert(loot:RefreshRaid())
assert(c.ns.Plugins:SetEnabled("loot",false))
local previousReads=reads
c:event("GROUP_ROSTER_UPDATE")
loot:RaidTick(world.time+15)
check(raid.finish and #recaps==3 and reads==previousReads and #loot:RaidSessions()==0,"Disabled plugin does not sample or expose history")
assert(c.ns.Plugins:SetEnabled("loot",true))
raid=assert(loot:RefreshRaid())
saved=c:logout()
world.time=world.time+1000
c,loot,db=enter(saved)
setup()
check(loot:RefreshRaid().id~=raid.id and #recaps==3,"An expired session is closed silently")
for i=1,33 do instance="Raid "..i;loot:RefreshRaid() end
check(#loot:RaidSessions()==32 and loot:RaidSessions()[32].instance=="Raid 2","Local history is bounded")
for i=1,3 do
    world.time=world.time+2
    for slot=1,40 do roster[slot]={"Member "..i.." "..slot,instance,true} end
    loot:RefreshRaid()
end
check(count(loot:CurrentRaid().members)==80,"Per-session attendance is bounded")
print("Raid tracker: "..checks.." checks passed")
