local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local active,locked,regional=true,false,true
local secret,denied={},{}
local env=setmetatable({
    RegionalUniqueNamesEnabled=function() return regional end,
    GetNormalizedRealmName=function() return "LocalRealm" end,
    issecretvalue=function(x) return x==secret end,
    GetTime=function() return 20 end,
},{__index=_G})
local ns={L={},Changed=function() end,ChatGuard={IsLocked=function() return locked end},
    Access={Active=function() return active end,Can=function(_,key) return not denied[key] end,
        Profile=function(_,name) if name=="Mira North" then return "Miri","Mira West" end end}}
for _,name in ipairs({"Core","OfficerAlerts","Model","ChatPeople"}) do
    local path="GuildLoom/"..name..".lua"
    local load=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
    load("GuildLoom",ns)
end
local p=ns.ChatPeople
local filters={zone=false}
ns.db={guilds={"Moonwatch","Wild Hearth"},shareRoster=true,sharing={moonwatch={receive=filters}}}
local function snapshot(name,zone)
    return {name=name,zone=zone,level=34,class="MAGE",status="ONLINE"}
end
assert(ns.Model:Replace("Moonwatch",{snapshot("Mira North","Durotar")},"Mira North",10,"local"))
assert(ns.Model:Replace("Wild Hearth",{snapshot("Aria West","Ashenvale")},"Aria West",11,"remote"))
local rows,online,total=p:Rows("all")
check(online==2 and total==2 and rows[1].name=="Aria West" and rows[2].name=="Mira North","alphabetical across guilds")
check(rows[2].zone=="" and rows[1].zone=="Ashenvale" and rows[2].age==10,"per-guild zone privacy")
check(#p:Rows("all","durotar")==0,"hidden zone is not searchable")
rows,online,total=p:Rows("group","miri")
check(#rows==1 and total==2 and online==2 and rows[1].name=="Mira North" and rows[1].displayMain=="Mira West","search alias, keep canonical target and counts")
denied.zone=true
check(#p:Rows("trade","ashenv")==0,"rank-hidden zones are not searchable")
denied.zone,filters.roster=nil,false
check(#p:Rows("all")==1,"stale guild cache follows new receive settings")
denied.craft=true
check(#p:Rows("trade")==0,"trade room permission")
denied.roster=true
check(#p:Rows("all")==0,"hidden network roster")
local guild,reads,mutations="Moonwatch",0,0
env.GetGuildInfo=function() return guild end
env.SetGuildRosterShowOffline=function() mutations=mutations+1 end
env.GetNumGuildMembers=function() return 5 end
env.GetGuildRosterInfo=function(i)
    reads=reads+1
    local name=({"Ava Moon","Mira North","Zara East",secret,"Ava Moon"})[i]
    return name,"Recruit",i==2 and 0 or 7,14,"Mage",i==3 and secret or "Durotar",nil,nil,i~=1 and i~=5,0,"MAGE"
end
rows,online,total=p:Rows("guild")
check(online==2 and total==3 and #rows==2 and rows[1].officer and rows[2].zone=="","native roster survives hidden network roster and skips secret entries")
rows,online,total=p:Rows("officer",nil,true)
check(#rows==3 and rows[2].name=="Zara East" and not rows[2].officer and rows[3].offline and rows[3].zone=="","guild directory for officer room and offline members last")
check(mutations==0 and reads==10,"read the visible native cache once per request with no global settings changes")
env.GetNumGuildMembers=function() return 1001 end
check(#p:Rows("guild")==0 and reads==10,"oversized native responses never trigger a scan")
denied.roster,filters.roster=nil,nil
env.GetGuildRosterInfo=nil
check(#p:Rows("guild")==1,"local guild snapshot fallback")
guild="Wild Hearth"
check(#p:Rows("guild")==0,"a remote report cannot impersonate the native guild roster")
guild=nil
check(#p:Rows("guild")==0,"guildless alt")
local units={player={"Mira","North"},party1={"Aria","West"},party3={secret,"East"},raid1={"Mira","North"},raid36={"Zara","East"}}
env.IsInGroup=function() return true end
env.IsInRaid=function() return true end
env.UnitExists=function(unit) return units[unit]~=nil end
env.UnitFullName=function(unit) return units[unit][1],units[unit][2] end
env.UnitIsConnected=function(unit) return unit~="raid36" end
env.UnitClass=function() return "Druid","DRUID" end
env.UnitLevel=function(unit) if unit=="party1" then return secret end;return 45 end
env.GetRealZoneText=function() return "Mulgore" end
rows,online,total=p:Rows("party")
check(#rows==2 and rows[1].name=="Aria West" and not rows[1].level and rows[2].zone=="Mulgore" and rows[2].class=="DRUID","regional party surnames, unit levels and secret names")
rows,online,total=p:Rows("raid","east",true)
check(#rows==1 and rows[1].offline and online==1 and total==2,"sparse raid slots and counts before filtering")
regional=false
check(p:Rows("party")[1].name=="Aria-West","realm qualified targets outside Forever")
regional=true
env.IsInRaid=function() return false end
check(#p:Rows("raid")==0,"raid ended")
ns.ChatInbox={Rows=function(_,room)
    assert(room=="whisper")
    return {{name="Xena South"},{name="Mira North"},{name="Mira North-OtherRealm"}}
end}
rows,online,total=p:Rows("whisper")
check(#rows==2 and total==2 and online==1 and rows[1].level==34 and rows[2].unknown,"unique whisper contacts and honest unknown presence")
ns.db.shareRoster=false
rows,online,total=p:Rows("whisper")
check(online==0 and total==2 and rows[1].unknown and not rows[1].level and rows[1].guild=="","contacts cannot expose hidden snapshot data")
locked=true
check(#p:Rows("party")==0 and #p:Rows("whisper")==0,"closed during chat lockdown")
locked,active=false,false
check(#p:Rows("party")==0,"membership ended")
print("Chat people: "..checks.." checks passed (offline)")
