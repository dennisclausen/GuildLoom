-- Exercise real Core/Model/Transport/Features/Activities/Services modules in
-- isolated clients. Only native WoW platform functions are simulated here.
local checks, failures = 0, {}
local function check(value, label)
    checks = checks + 1
    if not value then failures[#failures + 1] = label end
    return value
end
local function size(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end
local function loadIn(name, env, ns)
    local chunk, err
    if setfenv then
        chunk, err = loadfile("GuildLoom/" .. name .. ".lua")
        if chunk then setfenv(chunk, env) end
    else chunk, err = loadfile("GuildLoom/" .. name .. ".lua", "t", env) end
    assert(chunk, err)("GuildLoom", ns)
end
local function scenario(options)
    options = options or {}
    local c = { name=options.name or "Alice Story", guild=options.guild or "stories",
        rank=options.rank or 3, canInvite=options.canInvite == true, realm=options.realm or "TestRealm",
        faction=options.faction or "Alliance", now=1000000, channels={}, logs={}, drafts={}, invitations={}, leaves={}, tickers={} }
    local env=setmetatable({}, {__index=_G}); c.env=env; env._G=env
    -- WoW's Lua5.1 uses doubles. Fengari's Lua5.3 has32-bit integers; convert
    -- numeric input to floating point so copper multiplication models WoW and
    -- does not manufacture an offline-only overflow above214748 gold.
    env.tonumber=function(value,base)
        local n=tonumber(value,base)
        return n and n+0.0
    end
    env.GuildLoomData=options.data
    env.GetTime=function() return c.now-999900 end
    env.GetServerTime=function() return c.now end
    env.GetNormalizedRealmName=function() return c.realm end
    env.GetRealmName=env.GetNormalizedRealmName
    env.UnitFullName=function() return c.name,c.realm end
    env.UnitName=env.UnitFullName
    env.UnitFactionGroup=function() return c.faction end
    env.GetGuildInfo=function() return c.guild,"Rank"..c.rank,c.rank end
    env.CanGuildInvite=function() return c.canInvite end
    env.InCombatLockdown=function() return c.combat == true end
    env.issecretvalue=function(value) return type(value)=="table" and value.secret == true end
    env.GetNumGuildMembers=function() return 1 end
    env.GetGuildRosterInfo=function() return c.name,"Member",c.rank,30,"Mage","Westfall","","",true,0,"MAGE" end
    env.GetChannelName=function(channel) return c.channels[channel] or 0 end
    env.JoinPermanentChannel=function(channel)
        c.joinCalls=(c.joinCalls or 0)+1
        if not c.delayJoin then c.channels[channel]=7 end
    end
    env.LeaveChannelByName=function(channel) c.leaves[#c.leaves+1]=channel; c.channels[channel]=nil end
    env.GetNumDisplayChannels=function() return 0 end
    env.DEFAULT_CHAT_FRAME={GetID=function() return 1 end, AddChannel=function() end,
        AddMessage=function(_,value) c.logs[#c.logs+1]=value end}
    env.ChatFrameUtil={OpenChat=function(value) c.drafts[#c.drafts+1]=value end}
    env.C_GuildInfo={GuildRoster=function() end, Invite=function(name)
        if c.rejectInvite then error("native invitation blocked") end
        c.invitations[#c.invitations+1]=name
    end}
    env.C_ChatInfo={RegisterAddonMessagePrefix=function() return 0 end,
        InChatMessagingLockdown=function() return c.chatLockdown == true end,
        AreOutgoingAddonChatMessagesRestricted=function() return false end,
        SendAddonMessage=function(prefix,packet,distribution,target)
            c.addonSends=(c.addonSends or 0)+1
            c.sent=c.sent or {}; c.sent[#c.sent+1]={prefix=prefix,packet=packet,distribution=distribution,target=target}
            return 0
        end,
        SendChatMessage=function() c.plainSends=(c.plainSends or 0)+1 end}
    env.SendChatMessage=env.C_ChatInfo.SendChatMessage
    env.C_Timer={NewTicker=function(_,fn) c.tickers[#c.tickers+1]=fn; return {Cancel=function() end} end}
    local ns={}; c.ns=ns
    for _,module in ipairs({"Core","Protocol","Model","OfficerAlerts","Transport","Features","Activities","Services"}) do
        loadIn(module,env,ns)
    end
    ns.db=ns.Copy(ns.DEFAULTS)
    c.channels[ns.db.channel]=7
    c.started=ns.Features:Start()
    return c,ns.Features,ns.Activities
end

-- Store limits retain existing records and tombstones instead of silently
-- replacing earlier data; another kind has an independent bounded budget.
do
    local _,F=scenario()
    F.MAX_PER_KIND=3
    local first=assert(F:PostNotice("One"))
    assert(F:PostNotice("Two")); assert(F:PostNotice("Three"))
    check(not F:PostNotice("Overflow") and #F:List("NOTICE")==3,"per-kind capacity must reject overflow without losing existing records")
    check(F:Update(first.id,{"Updated at cap"})~=nil,"a full store must still allow an existing record to advance its revision")
    assert(F:Delete(first.id))
    check(not F:PostNotice("No tombstone eviction") and F:Find(first.id).deleted,"capacity handling must retain tombstones instead of allowing stale resurrection")
    check(F:OfferCraft("Alchemy","Independent kind")~=nil,"one full record kind must not consume another kind's budget")
end
local function record(c, kind, id, fields, owner, guild)
    return {kind=kind,id=id,fields=fields,owner=owner or "Birgit Garden-TestRealm",
        guild=guild or "ZDF Fernsehgarten",created=c.now,updated=c.now,revision=1,deleted=false}
end

-- Copper amounts must stay exact throughout parsing, formatting and booking.
do
    local c,F=scenario({rank=0})
    local examples={
        {"1",10000},{"+1",10000},{"-1",-10000},{"0,0001",1},{"0.001",10},
        {"12,3456",123456},{"12.3456",123456},{"12g 34s 56c",123456},
        {"-12g34s56c",-123456},{"99s99c",9999},{" 2G 03S 04C ",20304},
        {"999999.9999",9999999999},{"-999999.9999",-9999999999},
    }
    for _,example in ipairs(examples) do
        check(F:ParseMoney(example[1])==example[2],"exact money parse: "..example[1])
        check(F:ParseMoney(F:FormatMoney(example[2]))==example[2],"exact money format roundtrip: "..example[1])
    end
    for _,value in ipairs({"0","-0","0.0000","0.00001","1000000","1e3","nan","1g 2g","100s","100c","1.2g","--1","1g garbage","","1/2"}) do
        check(not F:ParseMoney(value),"reject invalid or out-of-range money: "..value)
    end
    check(F:FormatMoney(-1)=="-0g 00s 01c","negative one copper must retain its sign")
    local credit=assert(F:Book(123456,"Raidspende","Beleg A"))
    local debit=assert(F:Book(-3456,"Reparaturen","Beleg B"))
    check(F:LedgerBalance()==120000 and F:LedgerBalance("stories")==120000,"signed ledger entries must sum to exact copper")
    check(not F:Book(1.5,"fractional") and not F:Book(0,"zero"),"bookings must reject fractional and zero copper")
    check(F:Find(credit.id).fields[1]=="123456" and F:Find(debit.id).fields[1]=="-3456","durable ledger amounts must be decimal integers")
    check((c.plainSends or 0)==0 and #c.invitations==0,"booking must not transfer money or perform native social actions")
end

-- Native rank and invitation capabilities remain authoritative even when a
-- remote record claims to assign a powerful-looking title to the current user.
do
    local c,F=scenario()
    check(not F:CanManage() and not F:CanBook() and not F:CanInvite(),"ordinary native members must begin without management permissions")
    check(not F:AssignOffice("Other","Gildenmeister") and not F:Book(1,"No rights"),"titles and ledger writes require current native rights")
    local claim=record(c,"OFFICE","remote:office",{F:Self(),"Gildenmeister"})
    check(F:Receive(claim,"reported"),"foreign titles may be stored as reported claims")
    check(not F:CanManage() and not F:CanBook() and not F:CanInvite(),"a reported title must never elevate native permissions")
    check(F:Find(claim.id).source=="reported","foreign claims must retain their reported provenance")
    c.rank=0
    check(F:CanManage("stories") and not F:CanManage("ZDF Fernsehgarten"),"the native leader may manage only the current guild")
    local office=assert(F:AssignOffice("Other Story","Organisator"))
    check(office.guild=="stories" and office.owner==F:Self(),"office assignment must retain the actual author and guild")
    c.rank=1
    check(not F:CanManage() and F:CanBook(),"rank1 may book but cannot assign titles")
    c.canInvite=true
    check(F:CanInvite("stories") and not F:CanInvite("ZDF Fernsehgarten"),"invite capability must be scoped to the current guild")
    c.rank=4
    check(F:CanInvite() and not F:CanBook(),"a custom invite-enabled native rank need not have ledger authority")
    c.canInvite=false
    check(not F:CanInvite(),"revoking native invite permission must take effect immediately")
end

-- Immutable identity, monotone revisions and owned-record protection prevent
-- stale, contradictory or self-spoofed updates from replacing good local data.
do
    local c,F=scenario()
    local localNotice=assert(F:PostNotice("Erster Inhalt"))
    local copy=F:Find(localNotice.id); copy.fields[1]="Mutated copy"
    check(F:Find(localNotice.id).fields[1]=="Erster Inhalt","Find must not expose mutable store references")
    local updated=assert(F:Update(localNotice.id,{"Neuer Inhalt"}))
    check(updated.revision==2 and updated.created==localNotice.created and updated.id==localNotice.id,"edits must preserve identity and advance revisions")
    local spoof=c.ns.Copy(updated); spoof.revision=100; spoof.fields={"Spoofed self"}
    check(not F:Receive(spoof,"reported") and F:Find(updated.id).fields[1]=="Neuer Inhalt","foreign packets must not overwrite records owned by the current character")
    local foreign=record(c,"NOTICE","remote:notice",{"Original"})
    check(F:Receive(foreign,"reported"),"a valid foreign report may be stored")
    for _,mutation in ipairs({
        function(r) r.owner="Mallory-TestRealm" end,
        function(r) r.kind="CRAFT";r.fields={"Alchemy","Offer"} end,
        function(r) r.guild="stories" end,
        function(r) r.created=r.created-1 end,
    }) do
        local changed=c.ns.Copy(foreign); changed.revision=2; mutation(changed)
        check(not F:Receive(changed,"reported"),"an existing ID cannot change its immutable author/kind/guild/creation identity")
    end
    local revision=c.ns.Copy(foreign); revision.revision=2; revision.fields={"Revision2"}
    check(F:Receive(revision,"reported"),"same-second monotone updates must work without artificial timestamp increments")
    check(not F:Receive(foreign,"reported") and F:Find(foreign.id).fields[1]=="Revision2","older revisions must not roll back current data")
    local tombstone=c.ns.Copy(revision); tombstone.revision=3; tombstone.deleted=true; tombstone.fields={}
    check(F:Receive(tombstone,"reported") and #F:List("NOTICE")==1,"a complete tombstone must remove only its matching visible record")
    check(not F:Receive(revision,"reported"),"an older live record cannot resurrect a tombstone")
    check(not F:Update(foreign.id,{"Hijack"}) and not F:Delete(foreign.id),"local UI actions cannot edit or delete another author's records")
    check(F:Delete(localNotice.id) and #F:List("NOTICE")==0,"owners may remove their own active records")
    check(F:Find(localNotice.id).deleted and F:Find(localNotice.id).revision==3,"deletion must persist a revisioned tombstone")
    local invalid=record(c,"NOTICE","remote:bad",{"Valid"});invalid.updated=c.now+301
    check(not F:Receive(invalid,"reported"),"records too far in the future must be rejected")
    invalid.updated=c.now; invalid.fields.extra="hidden"
    check(not F:Receive(invalid,"reported"),"unindexed hidden fields must be rejected")
    invalid.fields={"bad|markup"}
    check(not F:Receive(invalid,"reported"),"active records must reject pipe markup")
end

-- Permission changes apply to modifications as well as record creation.
do
    local c,F=scenario({rank=1})
    local booking=assert(F:Book(100,"Original booking"))
    c.rank=4
    check(not F:Update(booking.id,{"200","Changed booking",""}),"loss of booking rank must block ledger edits")
    check(not F:Delete(booking.id),"loss of booking rank must also block deletion of an existing ledger entry")
end

-- Save/reload, network, faction and realm scopes must preserve durable records
-- without showing data from another scope; tombstones must survive reload too.
do
    local c,F=scenario()
    local notice=assert(F:PostNotice("Persistente Nachricht"))
    assert(F:Delete(notice.id))
    local craft=assert(F:OfferCraft("Alchemie","Tränke nach Absprache"))
    local reloaded,RF=scenario({data=c.env.GuildLoomData})
    check(RF:Find(notice.id).deleted and #RF:List("NOTICE")==0,"deleted records must remain deleted after reload")
    check(RF:Find(craft.id).fields[1]=="Alchemie","active records must survive reload")
    local nextRecord=assert(RF:PostNotice("Neue Sitzung"))
    check(nextRecord.id~=notice.id and nextRecord.id~=craft.id,"a reload at the same server second must not reuse an occupied ID")
    reloaded.ns.db.network="separate-network"; RF:Reconfigure()
    check(#RF:AllRecords()==0,"network IDs must isolate durable data")
    assert(RF:PostNotice("Andere Verbindung"))
    reloaded.ns.db.network="stories-zdf"; RF:Reconfigure()
    check(RF:Find(craft.id)~=nil,"returning to a network must restore its retained data")
    reloaded.faction="Horde"; RF:Reconfigure()
    check(#RF:AllRecords()==0,"faction scopes must isolate durable data")
    reloaded.faction="Alliance"; reloaded.realm="AnotherRealm"; RF:Reconfigure()
    check(#RF:AllRecords()==0,"realm scopes must isolate durable data")
    reloaded.realm="TestRealm"; RF:Reconfigure()
    check(RF:Find(craft.id)~=nil,"changing scope must not erase the previous scope")
    local future={schema=2,networks={marker="retain"}}
    local newer,NF=scenario({data=future})
    check(not newer.started and newer.env.GuildLoomData==future and future.networks.marker=="retain","newer saved-data schemas must be preserved without starting the suite")
end

-- Keeping the same character name after a guild transfer does not carry native
-- management privileges over to records belonging to the former guild.
do
    local c,F=scenario({rank=0,canInvite=true})
    local office=assert(F:AssignOffice("Other Story","Organisator"))
    local booking=assert(F:Book(100,"Former guild booking"))
    c.guild="ZDF Fernsehgarten"
    check(F:CanManage(c.guild) and not F:CanManage("stories"),"guild transfer must scope management rights to the new native guild")
    check(F:CanBook(c.guild) and not F:CanBook("stories"),"guild transfer must scope ledger rights to the new native guild")
    check(not F:Update(office.id,{"Other Story-TestRealm","Changed title"}),"new-guild leadership must not edit a former-guild office")
    check(not F:Delete(office.id),"new-guild leadership must not remove a former-guild office")
    check(not F:Update(booking.id,{"200","Changed booking",""}),"new-guild ledger rights must not edit a former-guild booking")
    check(not F:Delete(booking.id),"new-guild ledger rights must not delete a former-guild booking")
    check(F:Find(office.id).revision==1 and F:Find(booking.id).revision==1,
        "rejected cross-guild mutations must leave durable record revisions unchanged")
    check(F:AssignOffice("Garden Member","New guild office")~=nil,"the same native leader may create a new record in their current guild")
    c.guild="stories"
    check(F:Update(office.id,{"Other Story-TestRealm","Restored rights"})~=nil and F:Delete(booking.id),
        "returning to the matching guild with native rights must restore permitted record actions")
end

-- Invalid SavedVariables schema values are recoverable data, not numeric
-- comparisons that may crash initialization before an addon UI can appear.
do
    for _,schema in ipairs({"1","not-a-version",0/0,0,-1,1.5,false,{}}) do
        local c=scenario()
        local original={schema=schema,marker="keep-corrupt-settings",scale=1.7}
        c.env.GuildLoomDB=original
        local ok,result=pcall(c.ns.Initialize,c.ns)
        check(ok and result==true,"malformed configuration schema must initialize safe defaults without throwing")
        check(c.env.GuildLoomRecovery and c.env.GuildLoomRecovery.marker==original.marker,
            "malformed configuration schema must preserve a recovery copy")
        check(c.ns.db.schema==1 and c.ns.db.scale==c.ns.DEFAULTS.scale,
            "invalid-version recovery must apply a coherent current default configuration")
    end
    local c=scenario()
    local newer={schema=2,marker="keep-newer-config"};c.env.GuildLoomDB=newer
    local ok,result=pcall(c.ns.Initialize,c.ns)
    check(ok and result==false and c.env.GuildLoomDB==newer,
        "a valid newer numeric configuration schema must remain untouched rather than being repaired")
end

-- Changing the visible guild allowlist is a filter, not an instruction to erase
-- previously received durable records from that same named network.
do
    local c,F=scenario()
    local foreign=record(c,"NOTICE","foreign:retained",{"Partner notice"})
    assert(F:Receive(foreign,"reported"))
    c.ns.db.guilds={"stories"}; F:Reconfigure()
    check(#F:List("NOTICE")==0,"a removed guild must disappear from the visible feature lists")
    c.ns.db.guilds={"stories","ZDF Fernsehgarten"}; F:Reconfigure()
    check(F:Find(foreign.id)~=nil,"restoring an allowlisted guild must recover its durable records instead of losing them")
end

-- CSV has literal newlines, RFC-style quote escaping and formula-safe cells.
do
    local _,F=scenario()
    assert(F:PostNotice('=HYPERLINK("https://example.invalid","click")'))
    assert(F:PostNotice('+SUM(1,2)'))
    assert(F:PostNotice('-1+2'))
    assert(F:PostNotice('@value'))
    assert(F:PostNotice('Text, "quoted"'))
    local csv=F:ExportCSV("NOTICE")
    check(csv:find("\n",1,true)~=nil and not csv:find("\\n",1,true),"CSV must contain real row separators")
    for _,prefix in ipairs({"=HYPERLINK","+SUM","-1+2","@value"}) do
        check(csv:find('"\''..prefix,1,true)~=nil,"spreadsheet formulas must be exported as inert text: "..prefix)
    end
    check(csv:find('Text, ""quoted""',1,true)~=nil,"CSV must escape embedded quotes while preserving commas")
end

-- Forever's realm-wide outgoing-addon flag can be true while ordinary addon
-- WHISPERs still work. The social suite must follow actual messaging lockdown
-- and send results rather than disable every otherwise-confirmed endpoint.
do
    local c,F=scenario()
    local partner="Birgit Garden-TestRealm"
    c.ns.Transport:RememberCandidate(partner)
    c.ns.Transport:Receive(assert(c.ns.Protocol.Encode(c.ns.db.network,"H",{
        "ZDF Fernsehgarten","0.1.0","1","A",
    })),"WHISPER",partner)
    c.env.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=function() return true end
    c.ns.Services:Start()
    assert(F:PostNotice("Confirmed peer sync"))
    for _=1,20 do c.now=c.now+1; c.ns.Services:Tick() end
    local whispered=false
    for _,sent in ipairs(c.sent or {}) do if sent.distribution=="WHISPER" then whispered=true end end
    check(whispered,"realm-wide outgoing-addon flag alone must not disable verified social WHISPER delivery")
end

-- Recruitment uses target-guild permissions; accepting a record never sends
-- a native invite. The explicit invite action must respect combat and API errors.
do
    local c,F=scenario()
    local ownApplication=assert(F:Apply("ZDF Fernsehgarten","Ich suche Anschluss","Heiler"))
    check(ownApplication.fields[1]==F:Self() and ownApplication.fields[2]=="ZDF Fernsehgarten","self applications must retain applicant and target guild")
    check(not F:Decide(ownApplication.id,"accepted","No rights"),"an ordinary applicant cannot accept their own application")
    check(F:Decide(ownApplication.id,"withdrawn","Zurückgezogen")~=nil,"an author may withdraw their own application")
    c.canInvite=true
    check(not F:Decide(ownApplication.id,"accepted","Wrong guild"),"invite rights in another guild cannot approve the target-guild application")
    local candidate=assert(F:AddCandidate("Future Story","stories","Erfasst","Tank"))
    check(F:Decide(candidate.id,"accepted","Willkommen")~=nil and #c.invitations==0,"application approval must not automatically invite anyone")
    check(not F:AddCandidate("Future Garden","ZDF Fernsehgarten","Wrong guild","Tank"),"staff may register external candidates only for their own target guild")
    check(not F:Decide("missing:application","accepted","Missing"),"decisions require an existing active application")
    check(F:Invite("Future Story") and c.invitations[1]=="Future Story-TestRealm","explicit invitation must call the native namespaced API with the full name")
    c.combat=true
    check(not F:Invite("Blocked Story") and #c.invitations==1,"combat must prevent a native guild invitation")
    c.combat=false; c.rejectInvite=true
    check(not F:Invite("Blocked Story") and #c.invitations==1,"native API refusal must be reported without claiming success")
    c.rejectInvite=false; c.canInvite=false
    check(not F:Invite("No Rights") and #c.invitations==1,"revoked native invite rights must prevent the action")
end

-- Room actions use only native editors. Officer history is local to the client's
-- native OFFICER event and never becomes a durable network record.
do
    local c,_,A=scenario()
    local rooms=A:Rooms(); rooms[1].label="Mutated"
    check(A:Rooms()[1].label=="Verbund" and #A:Rooms()==4,"room descriptions must be returned as independent values")
    check(A:OpenRoom("all","Hallo Bund") and c.drafts[#c.drafts]=="/7 Hallo Bund","the main room must delegate to the native shared-channel input")
    check(A:OpenRoom("officer","Nur eigene Offiziere") and c.drafts[#c.drafts]=="/o Nur eigene Offiziere","officer room must open the native own-guild officer input")
    check(not A:OpenRoom("unknown","text"),"unknown room IDs must be rejected")
    local group=A:Channel("group")
    check(not A:OpenRoom("group","Suche Gruppe") and c.channels[group]==7,"opening a new public room may join it without submitting its text")
    check(A:OpenRoom("group","Suche Gruppe") and c.drafts[#c.drafts]=="/7 Suche Gruppe","a joined group room must use the native channel editor")
    local before=#c.ns.Features:AllRecords()
    A:OnEvent("CHAT_MSG_OFFICER","Internal plan","Own Officer-TestRealm")
    check(#A:History("officer")==1 and #c.ns.Features:AllRecords()==before,"officer messages must remain local history and must not be published as records")
    c.chatLockdown=true
    A:OnEvent("CHAT_MSG_OFFICER",{secret=true},{secret=true})
    check(#A:History("officer")==1,"chat lockdown must avoid reading or retaining secret officer text")
    c.chatLockdown=false
    for i=1,105 do A:OnEvent("CHAT_MSG_OFFICER","Message"..i,"Officer-TestRealm") end
    check(#A:History("officer")==100 and A:History("officer")[1].text=="Message105","room history must be bounded and newest first")
    check(#A:History("officer","message105")==1,"room history search must match message text")
    c.ns.db.channel=string.rep("A",31)
    check(#A:Channel("group")<=31 and #A:Channel("trade")<=31,"derived room names must fit the native channel-name limit")
    check((c.plainSends or 0)==0,"no room action may submit plain-text chat automatically")
end

-- Zone grouping uses fresh presence. Map resolution must be unique, native,
-- nullable and applied after OnShow has reset the map to the player's area.
do
    local c,_,A=scenario()
    assert(c.ns.Model:Replace("stories",{
        {name="Alice Story-TestRealm",level=30,class="MAGE",zone="Westfall",status="ONLINE"},
        {name="Other Story-TestRealm",level=40,class="DRUID",zone="Duskwood",status="ONLINE"},
    },"Local",c.env.GetTime(),"local"))
    assert(c.ns.Model:Replace("ZDF Fernsehgarten",{
        {name="Birgit Garden-TestRealm",level=45,class="PRIEST",zone="Westfall",status="ONLINE"},
    },"Remote",c.env.GetTime(),"remote"))
    check(A:ZoneGroups()[1].zone=="Westfall" and A:ZoneGroups()[1].count==2,"zone grouping must combine fresh members across guilds")
    check(#A:ZoneGroups("Birgit")==1 and A:ZoneGroups("Birgit")[1].count==1,"zone search must match a player without including unmatched rows")
    c.mapLog={}
    c.env.C_Map={GetBestMapForUnit=function(unit) check(unit=="player","map lookup must not invent a remote unit token"); return 10 end,
        GetMapInfo=function(id) return {mapID=id,parentMapID=id==10 and 1 or 0} end,
        GetMapChildrenInfo=function() return {{mapID=42,name="Westfall"},{mapID=43,name="Duskwood"}} end}
    c.env.WorldMapFrame={shown=false,IsShown=function(self) return self.shown end,
        SetMapID=function(_,id) c.mapLog[#c.mapLog+1]="set:"..id end}
    c.env.ShowUIPanel=function(frame) frame.shown=true; c.mapLog[#c.mapLog+1]="show-reset-to-player" end
    check(A:OpenMap("Westfall") and c.mapLog[1]=="show-reset-to-player" and c.mapLog[2]=="set:42","a target map must be applied after native map opening")
    c.mapLog={};c.env.WorldMapFrame.shown=false
    c.env.C_Map.GetMapChildrenInfo=function() return {{mapID=42,name="Duplicate"},{mapID=44,name="Duplicate"}} end
    local opened,err=A:OpenMap("Duplicate")
    check(not opened and type(err)=="string" and #c.mapLog==0,"ambiguous localized zones must report failure without showing another map")
    opened,err=A:OpenMap("Missing zone")
    check(not opened and type(err)=="string" and #c.mapLog==0,"an unknown localized zone must report failure without showing a stale map")
    c.env.C_Map.GetBestMapForUnit=function() return nil end
    c.env.WorldMapFrame=nil
    c.env.UIParentLoadAddOn=function() c.mapLog[#c.mapLog+1]="load-map-addon" end
    c.env.ToggleWorldMap=function() c.mapLog[#c.mapLog+1]="toggle-map" end
    opened,err=A:OpenMap("Unknown")
    check(not opened and type(err)=="string" and #c.mapLog==0,"nil map access must not load, toggle or show an unrelated map")
    c.now=c.now+181
    check(#A:ZoneGroups()==0,"stale presence must disappear from zone grouping")
end

-- Derived public room namespaces use the complete base channel and network,
-- including suffixes that were lost by the earlier first23-character scheme.
do
    local c,_,A=scenario()
    local prefix=string.rep("A",23)
    c.ns.db.channel=prefix.."One"
    local firstGroup,firstTrade=A:Channel("group"),A:Channel("trade")
    c.ns.db.channel=prefix.."Two"
    check(A:Channel("group")~=firstGroup and A:Channel("trade")~=firstTrade,
        "different complete channel names sharing their first23 characters must derive different public rooms")
    c.ns.db.channel=prefix.."One";c.ns.db.network="another-network"
    check(A:Channel("group")~=firstGroup and A:Channel("trade")~=firstTrade,
        "distinct network IDs must derive distinct group and trade rooms even with the same base channel")
    c.ns.db.network="stories-zdf";c.ns.db.channel=(prefix.."One"):lower()
    check(A:Channel("group"):lower()==firstGroup:lower(),"native channel case-insensitivity must be preserved by derived room names")
    check(firstGroup~=firstTrade and #firstGroup<=31 and #firstTrade<=31,
        "group and trade namespaces must remain distinct and fit native channel limits")
end

-- A network change alters derived room names too. Former public rooms must be
-- left rather than remain subscribed in the user's native chat window.
do
    local c,_,A=scenario()
    local oldGroup,oldTrade=A:Channel("group"),A:Channel("trade")
    A:OpenRoom("group","Group draft");A:OpenRoom("trade","Trade draft")
    local changed=c.ns.Copy(c.ns.db);changed.network="another-network"
    assert(c.ns:ApplyConfig(changed))
    check(not c.channels[oldGroup] and not c.channels[oldTrade],
        "changing only network ID must unsubscribe former derived group/trade channels")
end

-- Corrupt or out-of-range stored counters must not turn a new game or its first
-- move into arithmetic on strings, infinities or invalid negative statistics.
do
    local _,F,A=scenario()
    for _,stats in ipairs({"broken-stats",{wins="3",losses=-1,draws=0/0},
        {wins=1.5,losses=math.huge,draws=1000000001}}) do
        F.saved.gameStats=stats
        local ok,state=pcall(A.NewGame,A)
        check(ok and state.wins==0 and state.losses==0 and state.draws==0,
            "malformed persisted game statistics must become safe zero counters")
        check(pcall(A.Play,A,5),"a game recovered from malformed statistics must accept a legal move without throwing")
    end
    F.saved.gameStats={wins=12,losses=3,draws=7}
    local state=A:NewGame()
    check(state.wins==12 and state.losses==3 and state.draws==7,"valid persisted game counters must survive repair logic unchanged")
end

-- Explore every legal human continuation against the actual deterministic AI.
-- This checks game outcomes rather than reproducing the implementation's search.
do
    local c,F,A=scenario()
    local terminals,wonByHuman=0,0
    local function explore(moves)
        A:NewGame()
        for _,cell in ipairs(moves) do assert(A:Play(cell)) end
        local state=A:GameState()
        if state.status~="playing" then
            terminals=terminals+1
            local b,hasHumanLine=state.board,false
            for start=1,7,3 do if b[start]=="X" and b[start+1]=="X" and b[start+2]=="X" then hasHumanLine=true end end
            for col=1,3 do if b[col]=="X" and b[col+3]=="X" and b[col+6]=="X" then hasHumanLine=true end end
            if b[5]=="X" and ((b[1]=="X" and b[9]=="X") or (b[3]=="X" and b[7]=="X")) then hasHumanLine=true end
            if state.status=="won" or hasHumanLine then wonByHuman=wonByHuman+1 end
            return
        end
        for cell=1,9 do
            if state.board[cell]=="" then
                moves[#moves+1]=cell; explore(moves); moves[#moves]=nil
            end
        end
    end
    explore({})
    check(terminals>100 and wonByHuman==0,"optimal tic-tac-toe must prevent a human win for every legal human continuation")
    local scores=A:GameScores()
    check(#scores>0 and #scores<=F.MAX_PER_KIND,"finished games must create bounded durable game-score records")
    local state=A:GameState(); local again=A:GameState(); again.board[1]="Injected"
    check(A:GameState().board[1]==state.board[1],"game-state snapshots must not expose mutable internal boards")
    local countBefore=#A:GameScores()
    check(not A:Play(1) and #A:GameScores()==countBefore,"playing after a finished game must not create duplicate scores")
    local persisted=c.ns.Copy(F.saved.gameStats)
    local reload,_,RA=scenario({data=c.env.GuildLoomData})
    local restored=RA:NewGame()
    check(restored.wins==persisted.wins and restored.losses==persisted.losses and restored.draws==persisted.draws,"game statistics must survive reload within their scoped feature store")
    RA:NewGame(); assert(RA:Play(5))
    check(not RA:Play(5) and not RA:Play(0) and not RA:Play(1.5),"occupied and invalid tic-tac-toe cells must be rejected")
end

if #failures>0 then
    for _,failure in ipairs(failures) do print("FEATURE FAILURE: "..failure) end
    error("Features/activities: "..#failures.." failures across "..checks.." assertions")
end
print("Features/activities: "..checks.." assertions passed")
