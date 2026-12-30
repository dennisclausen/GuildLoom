-- Pure logic tests run under Lua 5.1 in CI, and Fengari for the local Windows check.
local ns = {}
GetNormalizedRealmName = function() return "ForeverPvE" end
GetTime = function() return 100 end
local function load(name) assert(loadfile("GuildLoom/"..name..".lua"))("GuildLoom",ns) end
load("Core"); load("Protocol"); load("Model")
local checks = 0
local function check(value, label)
    checks = checks+1
    assert(value,label)
end
check(ns:Initialize(),"initialize defaults")
check(ns.db.guilds[1] == "stories" and ns.db.guilds[2] == "ZDF Fernsehgarten","start guilds")
check(ns:CanonicalName("First Surname") == "First Surname-ForeverPvE","Forever surname preserved")
check(ns:CanonicalName("First Surname-Other Realm") == "First Surname-OtherRealm","normalize realm only")
check(ns:CanonicalName("bad|name") == nil,"reject markup in identity")
local candidate = ns.Copy(ns.db)
candidate.network = "bad network"
check(not ns:ValidateConfig(candidate),"network validation")
check(ns.db.network == "stories-zdf","validation has no mutation")
candidate = ns.Copy(ns.db); candidate.guilds = {"stories","STORIES"}
check(not ns:ValidateConfig(candidate),"duplicate guild rejection")
candidate = ns.Copy(ns.db); candidate.channel = "General; /run evil"
check(not ns:ValidateConfig(candidate),"channel validation")
candidate = ns.Copy(ns.db); candidate.scale=0/0
check(not ns:ValidateConfig(candidate),"NaN scale rejection")
candidate = ns.Copy(ns.db); candidate.contacts={"First Surname","first surname-ForeverPvE"}
local normalized = ns:ValidateConfig(candidate)
check(normalized and #normalized.contacts == 1,"canonical contacts deduped")
check(ns:SafeText("|cff00ff00name\n") == "||cff00ff00name ","UI text escapes")
local P = ns.Protocol
local encoded = assert(P.Encode("stories-zdf","R",{"ZDF Fernsehgarten","First Surname-Realm", "zone|with%delimiter", ""}))
local decoded = assert(P.Decode(encoded))
check(decoded.network == "stories-zdf" and decoded.kind == "R" and #decoded.fields == 4,"packet structure")
check(decoded.fields[3] == "zone|with%delimiter" and decoded.fields[4] == "","escaped delimiter and empty field roundtrip")
check(not P.Decode("2|stories-zdf|H"),"reject protocol version")
check(not P.Decode("1|stories-zdf|X"),"reject packet kind")
check(not P.Decode("1|stories-zdf|H|bad%0"),"reject invalid escape")
check(not P.Decode("1|stories-zdf|H|bad%00"),"reject embedded NUL")
check(not P.Decode("1|stories-zdf|H|raw\ncontrol"),"reject raw control")
check(not P.Decode(string.rep("x",241)),"incoming size limit")
check(not P.Encode("stories-zdf","R",{string.rep("x",160),string.rep("y",160)}),"outgoing size limit")
check(not P.Encode("stories-zdf","R",{"\0"}),"outgoing NUL rejection")
local many = {}; for i=1,13 do many[i]="x" end
check(not P.Encode("stories-zdf","R",many),"field count limit")
local M = ns.Model
local function row(name,level) return {name=name,level=level or 35,class="MAGE",zone="Westfall",status="ONLINE"} end
check(M:Replace("stories",{row("Anna")},"Reporter",100,"local"),"local snapshot")
check(M:Replace("ZDF Fernsehgarten",{row("Bert",60)},"Other",110,"remote"),"remote snapshot")
check(#M:Rows(nil,nil,120)==2,"combined roster")
check(M:Rows("bert",nil,120)[1].guild == "ZDF Fernsehgarten","search")
check(#M:Rows(nil,"stories",120)==1,"guild filter")
check(M:Summary(120).fresh == 2 and M:Summary(120).total == 2,"coverage")
local before = #M:Rows(nil,nil,120)
check(not M:Replace("unauthorized",{row("Mallory")},"Mallory",120,"remote"),"whitelist")
check(#M:Rows(nil,nil,120)==before,"rejected snapshot leaves state")
check(not M:Replace("stories",{row("Invalid",0)},"Reporter",120,"local"),"level validation")
check(#M:Rows(nil,nil,120)==before,"malformed snapshot atomicity")
check(M:Replace("stories",{row("Anna"),row("Anna-ForeverPvE")},"Reporter",120,"local"),"dedupe valid snapshot")
check(#M:Rows(nil,"stories",120)==1,"duplicate identities once")
check(M:Replace("stories",{},"Reporter",130,"local"),"empty fresh roster")
local summary = M:Summary(131)
check(summary.guilds[1].fresh and summary.guilds[1].count == 0,"zero distinct from unknown")
check(#M:Rows(nil,nil,290)==0,"TTL expiry excludes stale players")
check(M:Summary(290).fresh==1,"fresh empty local snapshot retained")
M:Expire(311)
check(M:Summary(311).fresh==0,"all stale after TTL")
M:Reset()
check(M:Summary(311).total==2 and M:Summary(311).fresh==0,"unknown guilds preserved")
GuildLoomDB = { schema=2, marker="keep" }
check(not ns:Initialize() and GuildLoomDB.marker=="keep","newer schema never overwritten")
GuildLoomDB = { schema=1, scale=99 }
check(ns:Initialize() and GuildLoomRecovery.scale==99 and ns.db.scale==1,"bad config backed up")
local resets,reconnects=0,0
local savedModel=ns.Model
ns.Model={Reset=function() resets=resets+1 end}
ns.Transport={Reconfigure=function() reconnects=reconnects+1 end}
local appearance=ns.Copy(ns.db);appearance.style="classic"
check(ns:ApplyConfig(appearance) and resets==0 and reconnects==0,"appearance changes preserve data and active connections")
local connection=ns.Copy(ns.db);connection.channel="GuildLoomChanged"
check(ns:ApplyConfig(connection) and resets==1 and reconnects==1,"network changes reconfigure transport and data once")
ns.Model=savedModel;ns.Transport=nil
print("Core/protocol/model: "..checks.." checks passed")
dofile("tests/transport.lua")
dofile("tests/ui.lua")
dofile("tests/bootstrap.lua")
dofile("tests/features.lua")
dofile("tests/services.lua")
dofile("tests/suite-ui.lua")
