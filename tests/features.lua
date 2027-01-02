-- Exercise real Core/Model/Transport/Features/Activities/Services modules in
-- isolated clients. Only native WoW platform functions are simulated here.
local setup=dofile("tests/access-fixture.lua")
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
        faction=options.faction or "Alliance", now=1000000, channels={}, logs={}, drafts={}, invitations={}, partyInvitations={}, leaves={}, tickers={} }
    local env=setmetatable({}, {__index=_G}); c.env=env; env._G=env
    -- WoW's Lua5.1 uses doubles. Fengari's Lua5.3 has32-bit integers; convert
    -- numeric input to floating point so copper multiplication models WoW and
    -- does not manufacture an offline-only overflow above214748 gold.
    env.tonumber=function(value,base)
        local n=tonumber(value,base)
        return n and n+0.0
    end
    env.GuildLoomDB=dofile("tests/network-fixture.lua")()
    env.GuildLoomData=options.data or false
    env.GetTime=function() return c.now-999900 end
    env.GetServerTime=function() return math.floor(c.now) end
    env.GetNormalizedRealmName=function() return c.realm end
    env.GetRealmName=env.GetNormalizedRealmName
    env.UnitFullName=function() return c.name,c.realm end
    env.UnitName=env.UnitFullName
    env.UnitFactionGroup=function() return c.faction end
    env.GetGuildInfo=function() return c.guild,"Rank"..c.rank,c.rank end
    env.CanGuildInvite=function() return c.canInvite end
    env.IsInGroup=function() return c.inGroup==true end
    env.UnitIsGroupLeader=function() return c.groupLeader==true end
    env.UnitIsGroupAssistant=function() return c.groupAssistant==true end
    env.C_PartyInfo={InviteUnit=function(name) if c.rejectPartyInvite then error("party invite blocked") end;c.partyInvitations[#c.partyInvitations+1]=name end}
    env.InCombatLockdown=function() return c.combat == true end
    env.issecretvalue=function(value) return type(value)=="table" and value.secret == true end
    env.GetNumGuildMembers=function() return 1 end
    env.GetGuildRosterInfo=function() return c.name,"Member",c.rank,30,"Mage","Westfall","","",true,0,"MAGE" end
    env.GetChannelName=function(channel) return c.channels[channel] or 0 end
    env.JoinTemporaryChannel=function(channel,key)
        assert(type(key)=="string" and #key>=16)
        c.joinCalls=(c.joinCalls or 0)+1
        if not c.delayJoin then c.channels[channel]=6+c.joinCalls end
    end
    env.SetChannelPassword=function() return true end
    env.LeaveChannelByName=function(channel) c.leaves[#c.leaves+1]=channel; c.channels[channel]=nil end
    env.GetNumDisplayChannels=function() return size(c.channels) end
    env.GetChannelDisplayInfo=function(i)
        local k
        for _=1,i do k=next(c.channels,k) end
        return k,false,nil,c.channels[k],1,true
    end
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
    loadIn("Locale",env,ns); loadIn("Core",env,ns)
    assert(ns:Initialize())
    c.peer=setup(ns,{env=env,name=c.name,home=c.guild,role=options.role,owner=options.owner})
    for _,module in ipairs({"Protocol","Model","RosterSync","Transport","Features","Community","Activities","Services"}) do
        loadIn(module,env,ns)
    end
    c.started=ns.Features:Start()
    c.peer("Birgit Garden-TestRealm","ZDF Fernsehgarten")
    return c,ns.Features,ns.Activities
end

local function link(a,b)
    assert(a.ns.db.network==b.ns.db.network)
    for _,pair in ipairs({{a,b},{b,a}}) do
        local receiver,sender=pair[1],pair[2]
        local name,home=sender.ns.Features:Self()
        receiver.peer(name,home,sender.ns.Access:Role())
        receiver.ns.Transport.peers[name]={guild=home,last=receiver.env.GetTime(),confirmed=true}
    end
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

-- Titles cannot grant permissions. Only inviting into an actual WoW guild
-- checks the character's native capability.
do
    local c,F=scenario()
    check(not F:CanManage() and F:CanBook() and not F:CanInvite(),"ordinary members can keep a private ledger without management permissions")
    check(not F:AssignOffice("Other","Gildenmeister") and F:Book(1,"Private note"),"a personal booking does not confer authority to assign titles")
    local claim=record(c,"OFFICE","remote:office",{F:Self(),"Gildenmeister"})
    check(not F:Receive(claim,"reported",claim.owner),"ordinary network members cannot report offices")
    c.peer(claim.owner,claim.guild,"admin")
    check(F:Receive(claim,"reported",claim.owner),"verified administrator titles may be stored as reported claims")
    check(not F:CanManage() and F:CanBook() and not F:CanInvite(),"a reported title must never elevate permissions")
    check(F:Find(claim.id).source=="reported","foreign claims must retain their reported provenance")
    c.rank=0; c.canInvite=true
    check(not F:CanManage() and not F:CanInvite(),"native rank alone cannot grant network management or invitation rights")
    c,F=scenario({role="admin",rank=0})
    check(F:CanManage("stories") and not F:CanManage("ZDF Fernsehgarten"),"the network leader writes records from their current home")
    local office=assert(F:AssignOffice("Other Story","Organisator"))
    check(office.guild=="stories" and office.owner==F:Self(),"office assignment must retain the actual author and guild")
    c.rank=1
    check(F:CanManage() and F:CanBook(),"native demotion leaves network titles and private bookings available")
    c.canInvite=true
    check(F:CanInvite("stories") and not F:CanInvite("ZDF Fernsehgarten"),"invite capability must be scoped to the current guild")
    c.rank=4
    check(F:CanInvite() and F:CanBook() and F:CanManage(),"native capability changes do not affect titles or ledger authority")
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
    check(not F:Receive(spoof,"reported",spoof.owner) and F:Find(updated.id).fields[1]=="Neuer Inhalt","foreign packets must not overwrite records owned by the current character")
    local foreign=record(c,"NOTICE","remote:notice",{"Original"})
    check(not F:Receive(foreign,"reported"),"a report without an authenticated sender must fail")
    check(F:Receive(foreign,"reported",foreign.owner),"a valid foreign report may be stored")
    for _,mutation in ipairs({
        function(r) r.owner="Mallory-TestRealm" end,
        function(r) r.kind="CRAFT";r.fields={"Alchemy","Offer"} end,
        function(r) r.guild="stories" end,
        function(r) r.created=r.created-1 end,
    }) do
        local changed=c.ns.Copy(foreign); changed.revision=2; mutation(changed)
        check(not F:Receive(changed,"reported",changed.owner),"an existing ID cannot change its immutable author/kind/guild/creation identity")
    end
    local revision=c.ns.Copy(foreign); revision.revision=2; revision.fields={"Revision2"}
    check(F:Receive(revision,"reported",revision.owner),"same-second monotone updates must work without artificial timestamp increments")
    check(not F:Receive(foreign,"reported",foreign.owner) and F:Find(foreign.id).fields[1]=="Revision2","older revisions must not roll back current data")
    local tombstone=c.ns.Copy(revision); tombstone.revision=3; tombstone.deleted=true; tombstone.fields={}
    check(F:Receive(tombstone,"reported",tombstone.owner) and #F:List("NOTICE")==1,"a complete tombstone must remove only its matching visible record")
    check(not F:Receive(revision,"reported",revision.owner),"an older live record cannot resurrect a tombstone")
    check(not F:Update(foreign.id,{"Hijack"}) and not F:Delete(foreign.id),"local UI actions cannot edit or delete another author's records")
    check(F:Delete(localNotice.id) and #F:List("NOTICE")==0,"owners may remove their own active records")
    check(F:Find(localNotice.id).deleted and F:Find(localNotice.id).revision==3,"deletion must persist a revisioned tombstone")
    local invalid=record(c,"NOTICE","remote:bad",{"Valid"});invalid.updated=c.now+301
    check(not F:Receive(invalid,"reported",invalid.owner),"records too far in the future must be rejected")
    invalid.updated=c.now; invalid.fields.extra="hidden"
    check(not F:Receive(invalid,"reported",invalid.owner),"unindexed hidden fields must be rejected")
    invalid.fields={"bad|markup"}
    check(not F:Receive(invalid,"reported",invalid.owner),"active records must reject pipe markup")
    invalid.fields={"Good"};invalid.audience=false
    check(not F:Receive(invalid,"reported",invalid.owner),"damaged audience must never become unrestricted")
    invalid.audience=nil;invalid.kind="APPLICATION";invalid.fields={[1]="Applicant",[2]="stories",[4]=true}
    check(not F:Validate(invalid,true),"sparse fields cannot break saved data loading")
    invalid.kind="NOTICE";invalid.fields={"Safe"}
    local timers,draws={},0
    c.env.C_Timer.After=function(_,fn) timers[#timers+1]=fn end
    c.ns.UI={Refresh=function() draws=draws+1 end}
    for i=1,20 do invalid.id="burst:"..i;assert(F:Receive(invalid,"reported",invalid.owner)) end
    check(#timers==1 and draws==0,"a remote burst schedules just one redraw")
    timers[1]();check(draws==1,"one refresh after the burst")
    c.ns:DataChanged();c.ns:Changed();timers[2]()
    check(draws==2,"an immediate refresh consumes an outstanding redraw")
end

-- Permission changes apply to modifications as well as record creation.
do
    local c,F=scenario({rank=1})
    local booking=assert(F:Book(100,"Original booking"))
    c.rank=4
    check(F:CanBook(),"WoW demotion cannot revoke a local booking permission")
    c.ns.Ranks={Can=function(_,key) return key~="ledger" end}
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
    local inactive,other=scenario({owner="Other Owner",data=c.env.GuildLoomData})
    check(inactive.ns.db.network~=c.ns.db.network and #other:AllRecords()==0,"network IDs must isolate durable data")
    assert(other:PostNotice("Andere Verbindung"))
    RF:Reconfigure()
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
    local c,F=scenario({rank=0,canInvite=true,role="admin"})
    local office=assert(F:AssignOffice("Other Story","Organisator"))
    local booking=assert(F:Book(100,"Former guild booking"))
    c.guild="ZDF Fernsehgarten"
    check(F:CanManage(c.guild) and not F:CanManage("stories"),"guild transfer must scope management rights to the new native guild")
    check(F:CanBook(c.guild) and not F:CanBook("stories"),"guild transfer must scope ledger rights to the new native guild")
    check(not F:Update(office.id,{"Other Story-TestRealm","Changed title"}),"new-guild leadership must not edit a former-guild office")
    check(not F:Delete(office.id),"new-guild leadership must not remove a former-guild office")
    check(not F:Update(booking.id,{"200","Changed booking",""}),"new-guild ledger rights must not edit a former-guild booking")
    check(not F:Delete(booking.id),"new-guild ledger rights must not delete a former-guild booking")
    check(not F:Find(office.id) and not F:Find(booking.id),"records from the previous home are hidden until the player returns")
    check(F.store[office.id].revision==1 and F.store[booking.id].revision==1,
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
    assert(F:Receive(foreign,"reported",foreign.owner))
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
    assert(c.ns.Access:PeerCan(partner,"notices"))
    c.ns.Transport.peers[partner]={guild="ZDF Fernsehgarten",confirmed=true,last=c.env.GetTime()}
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
    local c,F=scenario({role="officer"})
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
    check(A:Rooms()[1].label==c.ns.L["Network"] and #A:Rooms()==4,"room descriptions must be returned as independent values")
    assert(c.ns.ChatGuard:Join("all"))
    check(A:OpenRoom("all","Hallo Bund") and c.drafts[#c.drafts]=="/7 Hallo Bund","the main room must delegate to the native shared-channel input")
    check(A:OpenRoom("officer","Nur eigene Offiziere") and c.drafts[#c.drafts]=="/o Nur eigene Offiziere","officer room must open the native own-guild officer input")
    check(not A:OpenRoom("unknown","text"),"unknown room IDs must be rejected")
    local group=A:Channel("group")
    c.delayJoin=true
    check(not A:OpenRoom("group","Suche Gruppe") and not c.channels[group],"opening a pending protected room cannot submit text")
    c.channels[group]=8
    check(A:OpenRoom("group","Suche Gruppe") and c.drafts[#c.drafts]=="/8 Suche Gruppe","a joined group room must use the native channel editor")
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

-- Protected room names and lifetimes belong to the authenticated session.
do
    local c,_,A=scenario()
    local group,trade=A:Channel("group"),A:Channel("trade")
    local alt,_,other=scenario({owner="Other Owner"})
    check(alt.ns.db.network~=c.ns.db.network and other:Channel("group")~=group and other:Channel("trade")~=trade,
        "distinct memberships use distinct room names")
    check(A:Channel("all")==c.ns.db.channel and not A:Channel("other"),"only configured rooms can be resolved")
    check(group~=trade and #group<=31 and #trade<=31,"group and trade rooms stay distinct and fit native channel limits")
    assert(A:OpenRoom("group","Group draft"));assert(A:OpenRoom("trade","Trade draft"))
    local changed=c.ns.Copy(c.ns.db);changed.network="another-network"
    check(not c.ns:ApplyConfig(changed) and c.channels[group] and c.channels[trade],
        "editing a network ID cannot switch an authenticated session")
    c.ns.Access:Leave()
    check(not c.channels[group] and not c.channels[trade] and not A:OpenRoom("group","Former member"),
        "leaving the network unsubscribes former rooms and prevents reopening")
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

-- Sensitive records remain local, including old remotely cached copies.
do
    local c,F=scenario({rank=0,canInvite=true,role="admin"});local published={}
    c.ns.Services={Publish=function(_,r) published[#published+1]=r.kind end,Reconfigure=function() end}
    local app=assert(F:Apply("stories","Internal note","Tank"));assert(F:Decide(app.id,"accepted","Internal decision"));local ledger=assert(F:Book(100,"Private receipt"))
    check(#published==0 and F:Find(ledger.id)~=nil,"applications, decisions and ledger never enter Services Publish")
    local foreign={
        record(c,"APPLICATION","old:application",{"Prospect-TestRealm","stories","Confidential","Tank"}),
        record(c,"DECISION","old:decision",{"old:application","accepted","Confidential"}),
        record(c,"LEDGER","old:ledger",{"100","Confidential receipt","Private ref"}),
    }
    for _,r in ipairs(foreign) do
        check(not F:Receive(r,"reported",r.owner) and not F:Receive(r,"guild",r.owner),"sensitive remote kind rejected at the Features boundary: "..r.kind)
        r.source="reported";F.saved.records[r.id]=r
    end
    F:Reconfigure()
    check(size(F.isolated)==3 and F:Find("old:application")==nil and F:Find("old:ledger")==nil,"legacy sensitive foreign records move to isolated storage")
    check(#F:List("APPLICATION")==1 and #F:List("LEDGER")==1 and F:Find(ledger.id).source=="local","own sensitive records survive isolation")
    check(#F:Applications("Internal","accepted")==1 and #F:Applications("Internal","pending")==0,"local recruitment filters combine notes and decision status")
    local notice=assert(F:PostNotice("Public notice"));check(#published==1 and published[1]=="NOTICE","shared kinds retain their publication path")
    local received=c.ns.Copy(notice);received.id="remote:audience";received.owner="Other-TestRealm";received.guild="ZDF Fernsehgarten";received.audience="stories"
    c.peer(received.owner,received.guild)
    check(F:Receive(received,"reported",received.owner) and F:Find(received.id).audience=="stories","validated records preserve bounded audience metadata")
end

-- Group lifecycle: offer, request, explicit confirmation, manual native invite,
-- withdrawal, renewed request, full capacity and current native permissions.
do
    local host,H=scenario({name="Host Story"});local guest,G=scenario({name="Guest Garden",guild="ZDF Fernsehgarten"})
    link(host,guest)
    local group=assert(H:PostGroup("need","Wailing Caverns","Heiler",1,30,"Evening run"))
    check(#host.partyInvitations==0 and H:GroupState(group.id).free==1,"group listing never invites and advertises the chosen capacity")
    assert(G:Receive(group,"reported",group.owner));local request=assert(G:RequestGroup(group.id,"Heiler","Ready"));assert(H:Receive(request,"reported",request.owner))
    check(H:RequestState(request.id)=="pending" and not H:InviteGroup(request.id),"a pending group request is not an invitation authorization")
    local accepted=assert(H:RespondGroup(request.id,true,"Come along"));assert(G:Receive(accepted,"reported",accepted.owner))
    check(H:GroupState(group.id).free==0 and G:RequestState(request.id)=="accepted" and #host.partyInvitations==0,"confirmation reserves capacity without inviting automatically")
    check(H:InviteGroup(request.id) and host.partyInvitations[1]=="Guest Garden-TestRealm","explicit confirmed group invitation reaches the native party API")
    check(not G:InviteGroup(request.id),"the joining side cannot act as the group's inviter")
    host.inGroup=true;host.groupLeader=false
    check(not H:InviteGroup(request.id),"current native group leadership is rechecked on every invitation")
    host.groupAssistant=true;check(H:InviteGroup(request.id),"native raid assistants may explicitly invite")
    host.combat=true;check(not H:InviteGroup(request.id),"party invitation is blocked during combat");host.combat=false
    local withdrawn=assert(G:WithdrawGroup(request.id));assert(H:Receive(withdrawn,"reported",withdrawn.owner))
    check(H:RequestState(request.id)=="withdrawn" and H:GroupState(group.id).free==1,"withdrawal releases the advertised place")
    check(not H:RespondGroup(request.id,true,"Too late"),"a withdrawn request cannot be approved retroactively")
    local renewed=assert(G:RequestGroup(group.id,"Heiler","Again"));assert(H:Receive(renewed,"reported",renewed.owner))
    check(renewed.id~=request.id and #H:GroupRequests(group.id)==1,"renewed requests replace prior history in the active request overview")
    local sameRequest=assert(G:RequestGroup(group.id,"Heiler","Updated note"))
    check(sameRequest.id==renewed.id and sameRequest.revision>renewed.revision,"editing a pending request does not create duplicates")
    host.now=host.now+1801;link(host,guest)
    check(#H:Groups()==0 and H:GroupState(group.id).expired,"group listings expire without needing a network event")
    check(not H:RespondGroup(renewed.id,true,"Expired"),"expired listings cannot approve new requests")
    check(not H:PostGroup("need","Bad","",0,30,"") and not H:PostGroup("need","Bad","",41,30,"") and not H:PostGroup("need","Bad","",1,0,""),"group places and lifetime are bounded")
    local notice=assert(H:PostNotice("Not a group"))
    local malformed=record(host,"REQUEST","bad:groupref",{notice.id,"pending","Tank","Wrong kind",""})
    host.peer(malformed.owner,malformed.guild)
    assert(H:Receive(malformed,"reported",malformed.owner))
    local safe,requests=pcall(H.GroupRequests,H,nil,"")
    check(safe and #requests==1 and H:RequestState(malformed.id)=="missing","an unrelated remote parent reference cannot crash or enter the request view")
end

-- An 'I am looking' request is an offer from a group leader to that player.
do
    local seeker,S=scenario({name="Seeker Story"});local lead,L=scenario({name="Leader Garden",guild="ZDF Fernsehgarten"})
    link(seeker,lead)
    local listing=assert(S:PostGroup("looking","Dungeon","Tank",1,15,"Available"));assert(L:Receive(listing,"reported",listing.owner))
    local offer=assert(L:RequestGroup(listing.id,"Tank","Our group has room"));assert(S:Receive(offer,"reported",offer.owner))
    local accepted=assert(S:RespondGroup(offer.id,true,"Thanks"));assert(L:Receive(accepted,"reported",accepted.owner))
    check(L:InviteGroup(offer.id) and lead.partyInvitations[1]=="Seeker Story-TestRealm","looking-mode confirmation lets the offering leader invite the seeker")
    check(not S:InviteGroup(offer.id),"the seeker does not accidentally invite the offering leader")
end

-- Invitation and pull can fall on different dates, including leap days.
do
    local c,F=scenario()
    local C=c.ns.Community
    for _,value in ipairs({"1970-01-01 00:00","2000-02-29 12:45","2038-01-19 03:15","2099-12-31 23:59"}) do
        check(C.FormatUTC(C.ParseUTC(value)+59)==value,"UTC minute roundtrip "..value)
    end
    check(not C.FormatUTC(-1) and not C.FormatUTC(4102444800) and not C.FormatUTC(0/0),"UTC bounds")
    local pull="2028-03-01 00:05"
    local raid=assert(F:AddRaidEvent("UBRS",pull,"OG",120))
    local p,i=C.EventTimes(raid)
    check(p==pull and i=="2028-02-29 23:50","default invitation crosses leap day")
    check(#raid.fields==5 and tonumber(raid.fields[4])==C.ParseUTC(pull) and raid.fields[5]=="120"
        and raid.fields[2]=="Invite 2028-02-29 23:50 · Pull 2028-03-01 00:05 UTC","older clients can read both times")
    local _,detail=F:FormatRecord(raid)
    check(detail==string.format(c.ns.L["Invite %s · Pull %s UTC"],i,p).." · OG","full dates and meeting point in localized detail")
    for _,bad in ipairs({"bad","2028-02-30 20:00",pull,"2028-03-01 00:06","2028-02-29 00:04"}) do
        check(not F:AddRaidEvent("Invalid",pull,"",180,bad) and not F:UpdateEvent(raid.id,"Invalid",pull,"",bad),
            "invalid invite is refused on create and edit "..bad)
    end
    check(#F:Events()==1 and F:Find(raid.id).revision==1,"failed edits leave the original intact")
    local forgeries=c.ns.Copy(raid)
    forgeries.fields[4]=tostring(C.ParseUTC(pull)+60)
    check(not F:Validate(forgeries),"reject inconsistent advertised and numeric pull times")
    forgeries.fields[4]=raid.fields[4]
    forgeries.fields[2]="Invite 2028-03-01 00:06 · Pull 2028-03-01 00:05 UTC"
    check(not F:Validate(forgeries),"reject a reported invite after the pull")
    local custom=assert(F:UpdateEvent(raid.id,"UBRS",pull,"UC","2028-02-29 23:35"))
    local shifted=assert(F:UpdateEvent(raid.id,"UBRS","2029-01-01 00:05","UC"))
    check(select(2,C.EventTimes(shifted))=="2028-12-31 23:35" and shifted.fields[5]=="120"
        and shifted.revision==custom.revision+1,"preserve the custom gap and duration on reschedule")
    local fullDay=assert(F:UpdateEvent(raid.id,"UBRS",pull,"UC","2028-02-29 00:05"))
    check(select(2,C.EventTimes(fullDay))=="2028-02-29 00:05","exactly one day is valid")
    local old=assert(F:Create("EVENT",{"Old",pull.." UTC","",raid.fields[4],"60"}))
    check(C.EventTimes(old)==pull and not select(2,C.EventTimes(old)),"old schedules keep their single time")
    old=assert(F:UpdateEvent(old.id,"Renamed",pull,"OG"))
    check(old.fields[2]==pull.." UTC" and old.fields[5]=="60","editing old titles does not invent an invite")
    local text=assert(F:AddEvent("Old text","After the raid","OG"))
    check(not C.EventTimes(text) and C.EventSummary(text)=="After the raid","preserve dates written as free text")
    c.now=C.ParseUTC("2028-02-29 23:56")
    local ongoing=assert(F:AddRaidEvent("Quick run",pull,"Instance"))
    check(C.ParseUTC(select(2,C.EventTimes(ongoing)))<c.now and #c.partyInvitations==0,
        "players may already be gathering, the schedule never auto-invites")
    c.now=C.ParseUTC(pull)
    check(not F:AddRaidEvent("Late",pull,"OG"),"new pulls must be in the future")
end

-- UTC raid planning and mutable character RSVPs on both new and legacy events.
do
    local c,F=scenario({name="Raid Leader"});local guest,G=scenario({name="Healer Garden",guild="ZDF Fernsehgarten"})
    link(c,guest)
    check(c.ns.Community.ParseUTC("1970-01-01 00:00 UTC")==0 and c.ns.Community.ParseUTC("2000-02-29 12:00 UTC")~=nil,"UTC parser uses Gregorian dates without client timezone assumptions")
    check(not c.ns.Community.ParseUTC("2027-02-29 20:00") and not c.ns.Community.ParseUTC("2027-13-01 20:00"),"invalid UTC calendar dates are rejected")
    local late=assert(F:AddRaidEvent("Late raid","2027-01-10 20:00 UTC","Orgrimmar",180))
    local early=assert(F:AddRaidEvent("Early raid","2027-01-01 20:00","Orgrimmar",120))
    local legacy=assert(F:AddEvent("Legacy event","Freitag 20:00 CET","Meeting point"))
    check(F:Events()[1].id==early.id and F:Events()[2].id==late.id and F:Events()[3].id==legacy.id,"structured raids sort chronologically before explicitly unparsed legacy text")
    assert(G:Receive(early,"reported",early.owner));local signup=assert(G:RespondEvent(early.id,"yes","Heiler","Ready"));assert(F:Receive(signup,"reported",signup.owner))
    local attendance=F:EventRoster(early.id)
    check(attendance.yes==1 and attendance.roles.Heiler==1 and #attendance.players==1,"raid overview includes per-character attendance and declared roles")
    local edit=assert(F:UpdateEvent(early.id,"Early raid updated","2027-01-01 20:30 UTC","Thunder Bluff"))
    check(edit.id==early.id and #edit.fields==5 and F:EventRoster(early.id).yes==1,"editing a scheduled raid preserves its structured time and existing signups")
    early=edit
    check(not F:UpdateEvent(early.id,"Invalid date","Next Friday","Somewhere"),"editing cannot silently turn a structured raid into an ambiguous text date")
    check(F:InviteEvent(early.id,"Healer Garden") and #c.partyInvitations==1,"organizer can consciously invite a confirmed attendee")
    local change=assert(G:RespondEvent(early.id,"no","Heiler","Unavailable"));assert(F:Receive(change,"reported",change.owner))
    check(change.id==signup.id and F:EventRoster(early.id).yes==0 and F:EventRoster(early.id).no==1,"RSVP changes replace the character's previous answer")
    check(not F:InviteEvent(early.id,"Healer Garden"),"a declined RSVP cannot be group-invited through the event action")
    local maybe=assert(F:RespondEvent(legacy.id,"maybe","Flex","Depends"));check(F:EventRoster(legacy.id).maybe==1 and maybe.kind=="RSVP","existing text-only events gain the same signup flow")
    c.now=tonumber(early.fields[4])+tonumber(early.fields[5])*60+1
    check(not F:RespondEvent(early.id,"yes","Tank","") and #F:Events()==2,"finished UTC events reject new signups and leave the upcoming calendar")
end

-- Polls count the latest valid vote per character; choices freeze after votes.
do
    local c,F=scenario();local guest,G=scenario({name="Voter Garden",guild="ZDF Fernsehgarten"})
    link(c,guest)
    local poll=assert(F:CreatePoll("Raid day?",{"Friday","Saturday"},30));assert(G:Receive(poll,"reported",poll.owner))
    local vote=assert(G:CastVote(poll.id,1));assert(F:Receive(vote,"reported",vote.owner))
    check(F:PollResults(poll.id).total==1 and F:PollResults(poll.id).options[1].count==1,"poll reports the known character vote distribution")
    local changed=assert(G:CastVote(poll.id,2));assert(F:Receive(changed,"reported",changed.owner))
    check(changed.id==vote.id and F:PollResults(poll.id).total==1 and F:PollResults(poll.id).options[2].count==1,"changing a vote cannot count a character twice")
    check(not F:Update(poll.id,{"Changed?",poll.fields[2],"Other","Labels"}),"poll options cannot be rewritten after a vote")
    check(not G:CastVote(poll.id,3) and not G:CastVote(poll.id,1.5),"out-of-range and fractional choices are rejected")
    check(not F:CreatePoll("Duplicate",{"same","same"},30) and not F:CreatePoll("Too few",{"one"},30),"polls require2–8 distinct answers")
    guest.now=guest.now+1801;c.now=c.now+1801;link(c,guest)
    check(not G:CastVote(poll.id,1) and F:PollResults(poll.id).closed,"expired polls reject voting while retaining results")
end

-- Real Services exchange carries public group/organization records while all
-- sensitive records remain absent from the recipient's normal and raw store.
do
    local host,H=scenario({name="Host Story",rank=0,canInvite=true,role="officer"});local guest,G=scenario({name="Guest Garden",guild="ZDF Fernsehgarten"})
    link(host,guest)
    local hn,gn=H:Self(),G:Self()
    host.ns.Services:Start();guest.ns.Services:Start()
    local cursor={[host]=0,[guest]=0}
    local function exchange(seconds)
        for _=1,seconds*4 do
            host.now=host.now+.25;guest.now=guest.now+.25
            host.ns.Access.online[gn:lower()].last=host.env.GetTime(); guest.ns.Access.online[hn:lower()].last=guest.env.GetTime()
            host.ns.Transport.peers[gn].last=host.env.GetTime();guest.ns.Transport.peers[hn].last=guest.env.GetTime()
            host.ns.Services:Tick();guest.ns.Services:Tick()
            for _,sender in ipairs({host,guest}) do
                local receiver=sender==host and guest or host
                for i=cursor[sender]+1,#(sender.sent or {}) do
                    local m=sender.sent[i]
                    if m.prefix=="GLMS4" and m.distribution=="WHISPER" then receiver.ns.Services:OnEvent("CHAT_MSG_ADDON",m.prefix,m.packet,m.distribution,sender==host and hn or gn) end
                end
                cursor[sender]=#(sender.sent or {})
            end
        end
    end
    local private=assert(H:Apply("stories","Internal applicant note","Heiler"));assert(H:Decide(private.id,"accepted","Internal decision"));local ledger=assert(H:Book(100,"Internal money note"))
    local listing=assert(H:PostGroup("need","Network dungeon","Heiler",1,30,"Public"));exchange(30)
    check(G:Find(listing.id)~=nil,"public group listing crosses the actual service codec and recipient rules")
    check(#G:List("APPLICATION")==0 and #G:List("DECISION")==0 and G:Find(ledger.id)==nil,"service synchronization never delivers local recruitment or ledger content")
    local request=assert(G:RequestGroup(listing.id,"Heiler","Available"));exchange(20)
    local confirmation=assert(H:RespondGroup(request.id,true,"Accepted"));exchange(20)
    check(G:RequestState(request.id)=="accepted" and G:Find(confirmation.id)~=nil and #host.partyInvitations==0,"confirmed group state synchronizes without automatic social actions")
    check(H:InviteGroup(request.id) and host.partyInvitations[1]==gn,"network-confirmed group request still requires an explicit native invite action")
    local event=assert(H:AddEvent("Network raid","Friday 20:00 UTC","Orgrimmar"));local poll=assert(H:CreatePoll("Start?",{"20:00","21:00"},30));exchange(30)
    local signup=assert(G:RespondEvent(event.id,"yes","Heiler","Public signup"));local vote=assert(G:CastVote(poll.id,2));exchange(25)
    check(H:Find(signup.id) and H:EventRoster(event.id).roles.Heiler==1,"raid role signups survive real service exchange")
    check(H:Find(vote.id) and H:PollResults(poll.id).options[2].count==1,"poll votes survive real service exchange")
    host.ns.db.shareRoster=false
    local muted=assert(H:PostGroup("need","Created while private","Tank",1,30,"Stay local"))
    check(type(H:Find(muted.id).audience)=="string" and not H:Find(muted.id).audience:find("zdf",1,true),"even a muted public-kind mutation captures its empty original audience through real Services Publish")
    host.ns.db.shareRoster=true;host.ns.Services:Reconfigure();exchange(30)
    check(G:Find(muted.id)==nil,"re-enabling sharing and replay cannot retroactively expose an originally local group listing")
end

if #failures>0 then
    for _,failure in ipairs(failures) do print("FEATURE FAILURE: "..failure) end
    error("Features/activities: "..#failures.." failures across "..checks.." assertions")
end
print("Features/activities: "..checks.." assertions passed")
