-- Offline Lua 5.1. Count scans as a deterministic regression budget. Timings
-- describe this host only and are deliberately not CI pass/fail thresholds.
local ns = {}
local stamp = 1800000000
GetNormalizedRealmName = function() return "Realm" end
GetTime = function() return 100 end
GetServerTime = function() return stamp end
UnitFactionGroup = function() return "Horde" end
UnitFullName = function() return "Host", "Realm" end
GetGuildInfo = function() return "stories", "Leader", 0 end
local function load(name)
    assert(loadfile("GuildLoom/" .. name .. ".lua"))("GuildLoom", ns)
end
load("Locale"); load("Core"); load("Crypto"); load("Access"); load("Features"); load("Community")
assert(ns:Initialize())
local A, F = ns.Access, ns.Features
A.name, A.scope, A.key = "Host-Realm", "realm:Horde", "fixture"
A.account = {main=A.name, owner=A.name, home="stories", flags="11", expires=0, blocked={},
    id=ns.db.network, channel=ns.db.channel}
assert(F:Start())
local function add(kind, id, fields, author)
    assert(F:Receive({owner=author or A.name, guild="stories", kind=kind, id=id, fields=fields,
        created=stamp, updated=stamp, revision=1}, author and "reported" or "local", author))
end
add("GROUP","listing",{"need","Dungeon","Tank","40",tostring(stamp+3600),""})
local count = 100
for i=1,count do
    local name = "Player"..i.."-Realm"
    A.online[name:lower()] = {name=name, main=name, home="stories", role="member", flags="11",
        ready=true, last=100, expires=0}
    add("REQUEST","request"..i,{"listing","pending","Healer","",""},name)
    add("NOTICE","notice"..i,{"Other tab"},name)
    add("APPLICATION","application"..i,{name,"stories","",""})
    add("DECISION","decision"..i,{"application"..i,"accepted",""})
end
local scans, list = {}, F.List
function F:List(kind,...)
    scans[kind] = (scans[kind] or 0) + 1
    return list(self,kind,...)
end
local start = os.clock()
assert(F:GroupState("listing").pending==count)
local groups = os.clock() - start
start = os.clock()
assert(#F:Applications("","accepted")==count)
local applications = os.clock() - start
print(string.format("Hub: %d records. Requests %d scans (%.3f ms), decisions %d scans (%.3f ms)",
    count*4+1,scans.REQUEST,groups*1000,scans.DECISION,applications*1000))
assert(scans.REQUEST==1 and scans.DECISION==1,"Expected a single scan per related list")
A.account.blocked["player1-realm"]=true
assert(F:GroupState("listing").pending==count-1,"Revocation must affect the very next query")
