-- Pure logic tests run under Lua 5.1 in CI, and Fengari for the local Windows check.
dofile("tests/locale.lua")
local ns = {}
GetNormalizedRealmName = function() return "ForeverPvE" end
GetTime = function() return 100 end
local function load(name) assert(loadfile("GuildLoom/"..name..".lua"))("GuildLoom",ns) end
load("Locale"); load("Core"); load("Protocol"); load("Model")
local checks = 0
local function check(value, label)
    checks = checks+1
    assert(value,label)
end
check(ns:Initialize(),"initialize defaults")
do
    local old=ns.Copy(ns.db)
    old.displayNameOnly=nil
    check(ns:ValidateConfig(old).displayNameOnly==false,"existing clients keep visible character names")
    old.displayNameOnly="yes"
    check(not ns:ValidateConfig(old),"display name option requires a boolean")
end
check(#ns.db.guilds==1 and ns.db.guilds[1]==ns.L["Guild"] and ns.db.network=="unconfigured","no starter network")
do
    local name = "G‘schichten aus dem Fernsehgarten"
    local previous = "Gschichten aus dem Fernsehgarten"
    check(ns.db.label==ns.L["Guild Network"] and GuildLoomDB.label==ns.db.label,"fresh install uses a neutral title")
    check(name:sub(2,4)==string.char(226,128,152),"use U+2018 after G")
    local function upgrade(old)
        GuildLoomDB = old
        assert(ns:Initialize())
        return ns.db.label
    end
    local old = dofile("tests/network-fixture.lua")(ns.Copy(ns.DEFAULTS))
    old.label, old.labelVersion, old.scale = "Gildenbund", nil, 1.4
    old.guilds = {"ZDF Fernsehgarten","STORIES"}
    check(upgrade(old)==name and ns.db.scale==1.4,"migrate the old preset regardless of order and case")
    check(ns.db.network=="stories-zdf" and ns.db.channel=="GuildLoomStoriesZDF" and ns.db.guilds[1]=="ZDF Fernsehgarten",
        "display name leaves the connection and guild order intact")
    check(ns:Initialize() and ns.db.label==name,"upgraded name survives reload")
    check(upgrade({schema=1,labelVersion=1,label=previous})==name and GuildLoomDB.labelVersion==2,
        "upgrade the 0.2.1 preset to the corrected spelling")
    check(ns:Initialize() and ns.db.label==name,"corrected spelling survives reload")
    check(upgrade({schema=1,labelVersion=1,label=previous,network="other"})==previous,
        "same text on another network is a custom name")
    check(upgrade({schema=1,labelVersion=1,label="Gildenbund"})=="Gildenbund",
        "preserve a deliberately restored generic name on 0.2.1")
    check(upgrade({schema=1,labelVersion=1,label="Eigener Name"})=="Eigener Name",
        "preserve a custom 0.2.1 label")
    dofile("tests/access-fixture.lua")(ns)
    local restored=ns.Copy(ns.db); restored.label=previous
    check(ns:ApplyConfig(restored) and ns:Initialize() and ns.db.label==previous,
        "an explicit choice of the earlier spelling survives reload")
    local edited=ns.Copy(ns.db); edited.label="Gildenbund"
    local ok,changed=ns:ApplyConfig(edited)
    check(ok and changed==false and ns:Initialize() and ns.db.label=="Gildenbund","explicit choice of the old label survives reload")
    check(upgrade({schema=1,label="Eigener Name"})=="Eigener Name","retain a custom name on the original preset")
    check(upgrade({schema=1,label="Gildenbund",channel="OtherChannel"})=="Gildenbund","preserve other channels")
    check(upgrade({schema=1,label="Gildenbund",network="other"})=="Gildenbund","preserve other networks")
    check(upgrade({schema=1,label="Gildenbund",guilds={"stories","Third"}})=="Gildenbund","preserve unrelated guilds")
    check(upgrade({schema=1,guilds={"stories","ZDF Fernsehgarten","Third"}})==ns.L["Guild Network"],"unnamed custom groups keep a generic label")
    check(upgrade({schema=1})==ns.L["Guild Network"],"empty legacy settings use the generic title")
    check(upgrade({schema=1,network="stories-zdf"})==name,"missing label on the original preset")
    for _,bad in ipairs({"   ","Bad|text",string.rep("x",49)}) do
        local invalid=ns.Copy(ns.db);invalid.label=bad
        check(not ns:ApplyConfig(invalid) and ns.db.label==name,"invalid names leave prior settings intact")
    end
end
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
local encoded = assert(P.Encode("stories-zdf","D",{"ZDF Fernsehgarten","First Surname-Realm", "zone|with%delimiter", ""}))
local decoded = assert(P.Decode(encoded))
check(decoded.network == "stories-zdf" and decoded.kind == "D" and #decoded.fields == 4,"packet structure")
check(decoded.fields[3] == "zone|with%delimiter" and decoded.fields[4] == "","escaped delimiter and empty field roundtrip")
check(not P.Decode("2|stories-zdf|Q"),"reject protocol version")
check(not P.Decode("1|stories-zdf|X"),"reject packet kind")
for _,kind in ipairs({"H","B","R","E"}) do
    check(not P.Decode("1|stories-zdf|"..kind) and not P.Encode("stories-zdf",kind,{}),
        "retired public roster frame stays unavailable: "..kind)
end
check(P.Decode(assert(P.Encode("stories-zdf","Q",{"stories","Test Player"}))).kind=="Q","snapshot request roundtrip")
check(not P.Decode("1|stories-zdf|Q|bad%0"),"reject invalid escape")
check(not P.Decode("1|stories-zdf|Q|bad%00"),"reject embedded NUL")
check(not P.Decode("1|stories-zdf|Q|raw\ncontrol"),"reject raw control")
check(not P.Decode(string.rep("x",241)),"incoming size limit")
check(not P.Encode("stories-zdf","D",{string.rep("x",160),string.rep("y",160)}),"outgoing size limit")
check(not P.Encode("stories-zdf","D",{"\0"}),"outgoing NUL rejection")
local many = {}; for i=1,13 do many[i]="x" end
check(not P.Encode("stories-zdf","D",many),"field count limit")
dofile("tests/access-fixture.lua")(ns)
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
GuildLoomDB = { schema="damaged",shareRoster=false }
check(ns:Initialize() and not ns.db.shareRoster and GuildLoomRecovery.schema=="damaged","damaged schema cannot reopen private data")
GuildLoomDB = "damaged"
check(ns:Initialize() and not ns.db.shareRoster and GuildLoomRecovery=="damaged","bad settings type cannot enable sharing")
GuildLoomDB = { schema=1, scale=99 }
check(ns:Initialize() and GuildLoomRecovery.scale==99 and ns.db.scale==1,"bad config backed up")
local resets,reconnects=0,0
dofile("tests/network-fixture.lua")(ns.db)
dofile("tests/access-fixture.lua")(ns)
local savedModel=ns.Model
ns.Model={Reset=function() resets=resets+1 end}
ns.Transport={Reconfigure=function() reconnects=reconnects+1 end}
local appearance=ns.Copy(ns.db);appearance.style="classic"
check(ns:ApplyConfig(appearance) and resets==0 and reconnects==0,"appearance changes preserve data and active connections")
local rename=ns.Copy(ns.db); rename.label="  Zwei Gilden  "
check(ns:ApplyConfig(rename) and ns.db.label=="Zwei Gilden" and resets==0 and reconnects==0,"renaming preserves the live connection")
local connection=ns.Copy(ns.db);connection.channel="GuildLoomChanged"
local applied,changed=ns:ApplyConfig(connection)
check(not applied and changed==ns.L["Use Access to switch networks."] and resets==0 and reconnects==0,
    "only Access may replace the configured channel")
connection=ns.Copy(ns.db);connection.contacts={"First Surname"}
applied,changed=ns:ApplyConfig(connection)
check(applied and changed and resets==1 and reconnects==1,"contact changes reconfigure transport and data once")
assert(M:Replace("stories",{row("Anna")},"Reporter",100,"local"))
check(M:Summary().online==1,"visible before losing membership")
ns.Access.account.disabled=true
check(not ns:ApplyConfig(connection) and #M:Rows()==0 and M:Summary().online==0 and #M:Summary().guilds==0,
    "an inactive membership cannot save settings or view the roster")
ns.Access.account.disabled=nil
ns.Model=savedModel;ns.Transport=nil
print("Core/protocol/model: "..checks.." checks passed")
GuildLoomAccess,GetServerTime,GetGuildInfo,UnitFactionGroup=nil,nil,nil,nil
dofile("tests/transport.lua")
dofile("tests/ui.lua")
dofile("tests/bootstrap.lua")
dofile("tests/features.lua")
dofile("tests/services.lua")
dofile("tests/network.lua")
dofile("tests/suite-ui.lua")
dofile("tests/event-picker.lua")
dofile("tests/chess.lua")
dofile("tests/chess-match.lua")
dofile("tests/chess-standings.lua")
dofile("tests/chatguard.lua")
dofile("tests/chat-input.lua")
dofile("tests/chat-archive.lua")
dofile("tests/chat-inbox.lua")
dofile("tests/chat-actions.lua")
dofile("tests/chat-people.lua")
dofile("tests/chat-ui.lua")
dofile("tests/private-chat.lua")
dofile("tests/chat-windows.lua")
dofile("tests/chat-style.lua")
dofile("tests/ellesmere.lua")
dofile("tests/emoji.lua")
dofile("tests/access.lua")
dofile("tests/solo.lua")
dofile("tests/ranks.lua")
dofile("tests/rank-features.lua")
dofile("tests/rank-ui.lua")
dofile("tests/access-feedback.lua")
dofile("tests/guild-join.lua")
dofile("tests/discovery.lua")
dofile("tests/guild-policy.lua")
dofile("tests/onboarding-ui.lua")
dofile("tests/member-key.lua")
dofile("tests/profiles.lua")
dofile("tests/profile-ui.lua")
dofile("tests/windows.lua")
dofile("tests/plugins.lua")
dofile("tests/plugins-ui.lua")
dofile("tests/plugin-navigation.lua")
dofile("tests/reports.lua")
dofile("tests/network-reports.lua")
dofile("tests/suggestions.lua")
dofile("tests/feedback-delivery.lua")
dofile("tests/inbox-ui.lua")
dofile("tests/report-ui.lua")
dofile("tests/games-plugin.lua")
dofile("tests/services-plugins.lua")
dofile("tests/craft-directory.lua")
dofile("tests/loot-council.lua")
dofile("tests/raid-tracker.lua")
dofile("tests/loot-insights.lua")
dofile("tests/rolls-native.lua")
dofile("tests/rolls-hud.lua")
dofile("tests/rolls-sync.lua")
dofile("tests/rolls-journal.lua")
dofile("tests/rolls-windows.lua")
dofile("tests/bis.lua")
dofile("tests/loot-sync.lua")
dofile("tests/loot-ui.lua")
dofile("tests/officer-sync.lua")
dofile("tests/access-services.lua")
dofile("tests/access-ui.lua")
dofile("tests/welcome.lua")
