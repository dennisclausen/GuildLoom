-- Closed-mode integration: real feature/record logic, simulated WoW network.
local checks=0
local function check(value,message) checks=checks+1;assert(value,message) end
local function loadIn(name,env,ns)
    local f,err
    if setfenv then f,err=loadfile("GuildLoom/"..name..".lua");if f then setfenv(f,env) end
    else f,err=loadfile("GuildLoom/"..name..".lua","t",env) end
    assert(f,err)("GuildLoom",ns)
end
local function same(a,b) return type(a)=="string" and type(b)=="string" and a:lower()==b:lower() end
local function worldNew()
    local w={now=100,clients={},sent={},pending={}}
    function w:Add(name,home,guild)
        local c={name=name,home=home,guild=guild,rank=0,active=true,permissions={},identities={},peerPermissions={},invites=0}
        c.full=name.."-TestRealm";local ns={};c.ns=ns
        local e=setmetatable({},{__index=_G});e._G=e;c.env=e
        e.GuildLoomData=false;e.GuildLoomDB=false;e.GuildLoomPersonal=false
        e.GetTime=function() return w.now end;e.GetServerTime=function() return math.floor(1000000+w.now) end
        e.GetNormalizedRealmName=function() return "TestRealm" end;e.GetRealmName=e.GetNormalizedRealmName
        e.UnitFullName=function() return c.name,"TestRealm" end;e.UnitName=e.UnitFullName
        e.UnitFactionGroup=function() return "Alliance" end
        e.GetGuildInfo=function() return c.guild,"Guild Master",c.rank end
        e.CanGuildInvite=function() return true end
        e.C_PartyInfo={InviteUnit=function() c.invites=c.invites+1 end}
        e.IsInGroup=function() return false end
        e.C_Timer={NewTicker=function(_,fn) c.tick=fn;return {} end}
        e.C_ChatInfo={RegisterAddonMessagePrefix=function(prefix) c.prefix=prefix;return 0 end,
            InChatMessagingLockdown=function() return false end,
            SendAddonMessage=function(prefix,packet,distribution,target)
                check(prefix=="GLMS4","closed mode registers and sends GLMS4")
                check(distribution=="WHISPER","closed mode never uses GUILD or public channels")
                check(#packet<=240,"closed packets stay bounded")
                local m={from=c,prefix=prefix,packet=packet,distribution=distribution,target=target}
                w.sent[#w.sent+1]=m;w.pending[#w.pending+1]=m;return 0
            end}
        loadIn("Locale",e,ns); loadIn("Core",e,ns);ns.db=dofile("tests/network-fixture.lua")(ns.Copy(ns.DEFAULTS))
        ns.Access={}
        function ns.Access:Active() return c.active end
        function ns.Access:Home() return c.home end
        function ns.Access:Role() return c.role or "member" end
        function ns.Access:Can(category) return c.active and type(category)=="string" and c.permissions[category]~=false end
        function ns.Access:Peer(name)
            for key,p in pairs(c.identities) do
                if same(key,name) and not p.blocked and p.expires>e.GetServerTime() then return p end
            end
        end
        function ns.Access:PeerCan(name,category)
            local p=self:Peer(name)
            return p and type(category)=="string" and (not c.peerPermissions[p.name] or c.peerPermissions[p.name][category]~=false) or false
        end
        ns.Transport={peers={}}
        function ns.Access:Drop(name)
            c.identities[name]=nil
            ns.Transport.peers[name]=nil
        end
        for _,module in ipairs({"Features","Community","Network","Services"}) do loadIn(module,e,ns) end
        dofile("tests/craft-fixture.lua")(ns)
        assert(ns.Features:Start());ns.Services:Start()
        function c:Record(id,text,owner,guild)
            return {kind="NOTICE",id=id,owner=owner or self.full,guild=guild or self.home,
                created=e.GetServerTime(),updated=e.GetServerTime(),revision=1,deleted=false,fields={text or id}}
        end
        w.clients[#w.clients+1]=c;return c
    end
    function w:Link(a,b)
        for _,pair in ipairs({{a,b},{b,a}}) do
            local c,p=pair[1],pair[2]
            c.identities[p.full]={name=p.full,home=p.home,role=p.role or "member",expires=2000000}
            c.ns.Transport.peers[p.full]={guild=p.home,last=self.now,confirmed=true,version="0.4.0"}
        end
    end
    function w:Advance(seconds)
        for _=1,math.ceil(seconds/.25) do
            self.now=self.now+.25
            for _,c in ipairs(self.clients) do
                for _,p in pairs(c.ns.Transport.peers) do p.last=self.now end
                if c.tick then c.tick() end
            end
            local messages=self.pending;self.pending={}
            for _,m in ipairs(messages) do for _,c in ipairs(self.clients) do
                if c.full==m.target then c.ns.Services:OnEvent("CHAT_MSG_ADDON",m.prefix,m.packet,m.distribution,m.from.full) end
            end end
        end
    end
    function w:Inject(from,to,record,distribution)
        local service=from.ns.Services;local raw=assert(service.Codec.Encode(record))
        local token=service:Token();local total=math.ceil(#raw/80)
        for i=1,total do
            local chunk=raw:sub((i-1)*80+1,i*80):gsub(".",function(x) return string.format("%02X",x:byte()) end)
            local p=assert(service:Packet("R",{"0",token,i,total,chunk}))
            to.ns.Services:Receive(p,distribution or "WHISPER",from.full)
        end
    end
    return w
end

do
    local w=worldNew();local a=w:Add("Alice","stories","stories");local b=w:Add("Bob","stories","stories");local c=w:Add("Clara","ZDF Fernsehgarten","ZDF Fernsehgarten")
    w:Link(a,b);w:Link(a,c);w:Link(b,c)
    check(a.prefix=="GLMS4","closed prefix at startup")
    local r=assert(a.ns.Features:PostNotice("Only authenticated contacts"));w:Advance(25)
    check(b.ns.Features.store[r.id]~=nil and c.ns.Features.store[r.id]~=nil,"each contact receives, including two same-guild contacts")
    check(#w.sent>0,"authenticated network actually sends")
    for _,m in ipairs(w.sent) do check(m.packet:sub(1,3)=="S4|","separate wire version rejects older suites") end
    local spoof=b:Record("spoof-author","forged",c.full,c.home);w:Inject(b,a,spoof)
    check(a.ns.Features.store[spoof.id]==nil,"authenticated peer cannot replay a third-party owner")
    local wrong=b:Record("wrong-home","forged",nil,c.home);w:Inject(b,a,wrong)
    check(a.ns.Features.store[wrong.id]==nil,"authenticated author must match registered home")
    local guild=b:Record("guild-injection");w:Inject(b,a,guild,"GUILD")
    check(a.ns.Features.store[guild.id]==nil,"GUILD injection is rejected even for a native guild member")
    check(a.ns.Features:Receive(b:Record("direct-unverified"),"reported")==nil,"Features cannot ingest unverified direct reports")
    local d=w:Add("Mallory","stories","stories");a.ns.Transport.peers[d.full]={guild=d.home,last=w.now,confirmed=true}
    local unknown=d:Record("unknown-peer");w:Inject(d,a,unknown)
    check(a.ns.Features.store[unknown.id]==nil,"transport presence without Access authentication is insufficient")
    local routes=a.ns.Services:Routes();local found=false;for _,p in ipairs(routes) do if p.target==d.full then found=true end end
    check(not found,"unauthenticated transport peer never becomes destination")
    a.ns.Transport.peers[b.full].confirmed=false
    local half=b:Record("half-open");w:Inject(b,a,half)
    check(a.ns.Features.store[half.id]==nil,"half-open authorized presence is insufficient")
    a.ns.Transport.peers[b.full].confirmed=true
    a.peerPermissions[b.full]={notices=false}
    local denied=b:Record("denied-category");w:Inject(b,a,denied)
    check(a.ns.Features.store[denied.id]==nil,"incoming peer category is enforced")
    check(a.ns.Features:Find(r.id)~=nil,"own permitted data remains visible")
    a.peerPermissions[b.full]=nil
    local queued=assert(a.ns.Features:PostNotice("Revoke before actual send"));a.ns.Services:Work()
    a.peerPermissions[b.full]={notices=false};a.peerPermissions[c.full]={notices=false}
    w:Advance(20)
    check(not b.ns.Features.store[queued.id] and not c.ns.Features.store[queued.id],"send-time revocation blocks already scheduled record batches")
    a.peerPermissions[b.full]=nil;a.peerPermissions[c.full]=nil
    local before=#w.sent;a.active=false;w:Advance(5)
    local fromA=0;for i=before+1,#w.sent do if w.sent[i].from==a then fromA=fromA+1 end end
    check(fromA==0 and #a.ns.Features:AllRecords()==0,"inactive membership neither sends nor exposes cached records")
    check(a.ns.Features:PostGroup("looking","Dungeon","DD",1,30,"")==nil,"inactive membership cannot create groups")
end

do
    local w=worldNew();local a=w:Add("Author","stories","stories");local b=w:Add("Cache","ZDF Fernsehgarten","ZDF Fernsehgarten");local c=w:Add("Newcomer","ZDF Fernsehgarten","ZDF Fernsehgarten")
    w:Link(a,b);local r=assert(a.ns.Features:PostNotice("Owner must be online directly"));w:Advance(20)
    check(b.ns.Features.store[r.id]~=nil,"fixture has cached third-party record")
    a.active=false;w:Link(b,c);w:Advance(25)
    check(c.ns.Features.store[r.id]==nil,"catchup cannot relay third-party cached owners")
    local own=assert(b.ns.Features:PostNotice("Direct owner's own record"));w:Advance(25)
    check(c.ns.Features.store[own.id]~=nil,"same-home newcomer receives direct authored data")
    c.identities[b.full].blocked=true
    check(c.ns.Features:Find(own.id)==nil and #c.ns.Features:List("NOTICE")==0,"blocked source disappears from normal and direct lookup")
end

do
    local w=worldNew();local host=w:Add("Host","stories","stories");local guest=w:Add("Guest","stories",nil)
    guest.role="guest";w:Link(host,guest)
    local group=assert(host.ns.Features:PostGroup("need","Dungeon","Tank",2,30,""));w:Advance(20)
    local name,home=guest.ns.Features:Self()
    check(name==guest.full and home=="stories","guildless guest uses registered logical home")
    local request=assert(guest.ns.Features:RequestGroup(group.id,"Healer","guest"));w:Advance(25)
    check(host.ns.Features.store[request.id]~=nil,"guildless guest can publish allowed group requests")
    check(not guest.ns.Features:CanManage() and not guest.ns.Features:CanInvite() and not guest.ns.Features:CanBook(),"logical home never fabricates native guild privileges")
    guest.permissions.groups=false
    check(guest.ns.Features:RequestGroup(group.id,"Healer","")==nil and #guest.ns.Features:GroupRequests()==0,"revoking groups blocks API and cached request views")
    check(guest.ns.Features:InviteParty(host.full)==nil,"revoked group permission blocks native invitation at action time")
    guest.permissions.groups=true
    host.permissions["local"]=true
    local ledger=assert(host.ns.Features:Book(100,"Sensitive own-character entry",""))
    local saved=host.env.GuildLoomData
    host.name="Different Character";host.full=host.name.."-TestRealm"
    assert(host.ns.Features:Reconfigure())
    check(host.ns.Features:Find(ledger.id)==nil and #host.ns.Features:List("LEDGER")==0,"another character cannot see sensitive local source records")
    check(host.ns.Features.isolated[ledger.id]~=nil and host.env.GuildLoomData==saved,"foreign local sensitive history is isolated without deletion")
    host.name="Host";host.full="Host-TestRealm";assert(host.ns.Features:Reconfigure())
    check(host.ns.Features:Find(ledger.id)~=nil and not host.ns.Features.isolated[ledger.id],"returning original character recovers its own isolated local history")
    host.permissions.craft=false
    check(host.ns.Network:Scan()==nil and #host.ns.Network:RecipeRows("")==0,"craft APIs enforce current category permission")
    host.permissions.pvp=false
    check(host.ns.Network:SendPoint(true)==nil and #host.ns.Network:Points()==0,"PvP actions and cached points require current permission")
end

do
    local w=worldNew();local a=w:Add("Page Author","stories","stories");local b=w:Add("Page Reader","stories","stories")
    for i=1,25 do assert(a.ns.Features:PostNotice("Paged record "..i)) end
    w:Link(a,b);w:Advance(70)
    check(#b.ns.Features:List("NOTICE")==25,"late same-guild authenticated contact receives every own page")
    local r=assert(a.ns.Features:PostNotice("Permission removed after queueing"));a.ns.Services:Work();a.permissions.notices=false;w:Advance(15)
    check(not b.ns.Features.store[r.id],"sender category revocation is enforced again at actual send")
    a.permissions.notices=true
    b.identities[a.full].expires=b.env.GetServerTime()
    check(#b.ns.Features:List("NOTICE")==0,"expired access identity hides cached public data immediately")
    local inject=a:Record("expired-source");w:Inject(a,b,inject)
    check(not b.ns.Features.store[inject.id],"expired identity cannot ingest a new transfer")
end

-- One offline recipient or a persistent send error must not block other peers.
for _,result in ipairs({12,9}) do
    local w=worldNew();local a=w:Add("Sender","stories","stories")
    local b=w:Add("Absent","stories","stories");local c=w:Add("Present","stories","stories")
    w:Link(a,b);w:Link(a,c)
    for _,client in ipairs(w.clients) do
        client.ns.Services.nextDiscovery=math.huge;client.ns.Services.replayDirty=false
    end
    local send=a.env.C_ChatInfo.SendAddonMessage
    local attempts=0
    a.env.C_ChatInfo.SendAddonMessage=function(prefix,data,dist,name)
        if name==b.full then attempts=attempts+1;return result end
        return send(prefix,data,dist,name)
    end
    local note=assert(a.ns.Features:PostNotice("Reach the healthy player"))
    w:Advance(15)
    check(c.ns.Features:Find(note.id) and not b.ns.Features:Find(note.id),"another recipient remains reachable")
    check(attempts==(result==12 and 1 or 3) and a.ns.Services.frames==0,"refusals have bounded retries and release the entire batch")
    if result==12 then
        check(not a.ns.Access:Peer(b.full),"an offline recipient must be verified again")
        w:Link(a,b)
    end
    local sent
    assert(a.ns.Services:Queue({"stub","never"},"WHISPER",b.full,nil,function(ok) sent=ok end))
    w:Advance(15)
    check(sent==false and a.ns.Services.frames==0,"failure releases the caller's cursor")
end

-- Local filtering must neither store forbidden data nor block the next page.
do
    local w=worldNew();local a=w:Add("Crafter","stories","stories");local b=w:Add("Reader","ZDF Fernsehgarten","ZDF Fernsehgarten")
    b.ns.db.sharing.stories={send={},receive={craft=false}}
    for i=1,10 do assert(a.ns.Features:OfferCraft("Tailoring","Pattern "..i)) end
    local note=assert(a.ns.Features:PostNotice("Second page"))
    a.ns.Services.replayDirty=false
    w:Link(a,b);w:Advance(40)
    check(b.ns.Features:Find(note.id),"a muted first page cannot stall the next permitted category")
    for _,r in pairs(b.ns.Features.store) do check(r.kind~="CRAFT","muted records never persist") end
    local queue=b.ns.Services.queue
    b.ns.Services:OnEvent("PLAYER_GUILD_UPDATE","target")
    check(queue==b.ns.Services.queue,"another player's guild event preserves service transfers")
    local job={token="page",received={}}
    b.ns.Services.requests["WHISPER:"..a.full:lower()]=job
    for i=1,30 do b.ns.Services:PageProgress(a.full,"WHISPER","page",a:Record("N"..i)) end
    local n=0;for _ in pairs(job.received) do n=n+1 end
    check(n==10,"page receipts stay bounded at a single page")
end

-- A stored profession is a snapshot of both recipes and authorized guilds.
-- New sharing permissions alone must never re-publish a private scan.
do
    local w=worldNew()
    local author=w:Add("Smith","stories","stories")
    local guildmate=w:Add("Buyer","stories","stories")
    local partner=w:Add("Customer","ZDF Fernsehgarten","ZDF Fernsehgarten")
    w:Link(author,guildmate);w:Link(author,partner)
    local ns=author.ns
    local timers,draws={},0
    author.env.C_Timer.After=function(_,callback) timers[#timers+1]=callback end
    ns.UI={Refresh=function() draws=draws+1 end}
    ns.db.shareRoster=false
    ns.Network.recipes.Smithing={string.rep("A",160),string.rep("B",160)}
    assert(ns.Network:PublishRecipes("Smithing"))
    local before=ns.Features:List("CRAFT")
    check(#before==2 and #timers==1 and draws==0,"a multi-batch profession schedules just one redraw")
    timers[1]()
    check(draws==1 and not ns.refreshPending,"one catch-up redraw covers every saved batch")
    ns.db.shareRoster=true
    ns.db.sharing["zdf fernsehgarten"]={send={craft=false},receive={}}
    ns.Services:Reconfigure()
    w:Advance(15)
    check(#guildmate.ns.Features:List("CRAFT")==0 and #partner.ns.Features:List("CRAFT")==0,
        "unmuting and replay do not expose previously private recipes")
    assert(ns.Network:PublishRecipes("Smithing"))
    w:Advance(15)
    check(#guildmate.ns.Features:List("CRAFT")==2 and #partner.ns.Features:List("CRAFT")==0,
        "explicit sharing of the same recipes reaches only the selected guild")
    guildmate.home=partner.home
    assert(guildmate.ns.Features:Reconfigure())
    check(not guildmate.ns.Features:Find(before[1].id) and #guildmate.ns.Features:List("CRAFT")==0,
        "cached recipes disappear after moving to an excluded home guild")
    local legacy=guildmate.ns.Copy(guildmate.ns.Features.store[before[1].id])
    legacy.audience=nil
    check(guildmate.ns.Features:Visible(legacy),"older author records with no audience remain readable")
    guildmate.home=author.home
    check(#guildmate.ns.Features:List("CRAFT")==2,"returning to an authorized home restores visibility")
    ns.db.sharing["zdf fernsehgarten"].send.craft=true
    ns.Services:Reconfigure()
    w:Advance(15)
    check(#partner.ns.Features:List("CRAFT")==0,"adding a guild alone never expands an existing audience")
    assert(ns.Network:PublishRecipes("Smithing"))
    w:Advance(15)
    check(#partner.ns.Features:List("CRAFT")==2,"explicit re-share authorizes the new guild")
    assert(ns.Network:PublishRecipes("Smithing"))
    for _,r in ipairs(before) do
        local current=ns.Features:Find(r.id)
        check(current.revision==r.revision+2 and partner.ns.Features:Find(r.id).revision==current.revision,
            "only actual changes to the audience revise identical recipes")
    end
    check(not next(ns.Services.tasks),"an unchanged share does not enqueue redundant sends")
end

-- Withdrawing a shared list while muted must not strand older copies or
-- disclose even a deletion to guilds outside the original audience.
do
    local w=worldNew()
    local author=w:Add("Brewer","stories","stories")
    local guildmate=w:Add("Neighbor","stories","stories")
    local partner=w:Add("Reader","ZDF Fernsehgarten","ZDF Fernsehgarten")
    w:Link(author,guildmate);w:Link(author,partner)
    local ns=author.ns
    ns.db.sharing.stories={send={craft=false},receive={}}
    ns.Network.recipes.Alchemy={"Old potion"}
    assert(ns.Network:PublishRecipes("Alchemy"))
    w:Advance(15)
    local original=assert(partner.ns.Features:List("CRAFT")[1])
    check(not guildmate.ns.Features.store[original.id],"only the original recipient received the recipe")
    ns.db.sharing.stories=nil
    ns.db.sharing["zdf fernsehgarten"]={send={craft=false},receive={}}
    assert(ns.Network:WithdrawRecipes("Alchemy"))
    w:Advance(15)
    local removed=ns.Features.store[original.id]
    check(removed.deleted and removed.audience==original.audience,"withdrawal preserves the original audience")
    check(not partner.ns.Features.store[original.id].deleted and not guildmate.ns.Features.store[original.id],
        "current send settings and original audience both gate deletions")
    partner.ns.db.sharing.stories={send={},receive={craft=false}}
    ns.db.sharing["zdf fernsehgarten"]=nil
    ns.Services:Reconfigure()
    w:Advance(15)
    check(not partner.ns.Features.store[original.id].deleted,"receiver preference also blocks replay of a deletion")
    partner.ns.db.sharing.stories=nil
    ns.Network.recipes.Alchemy={"New potion"}
    assert(ns.Network:PublishRecipes("Alchemy"))
    w:Advance(200)
    local visible=partner.ns.Network:RecipeRows("")
    check(partner.ns.Features.store[original.id].deleted and #visible==1 and visible[1].text=="New potion",
        "after both sides resume, catch-up removes the withdrawn recipe and leaves the new one")
    check(not guildmate.ns.Features.store[original.id],"a new audience never learns about old deletions")
end

-- Exercise access-aware UI entry points and stale callbacks in both themes.
do
    local w=worldNew();local a=w:Add("UI Author","stories","stories");local b=w:Add("UI Reader","ZDF Fernsehgarten","ZDF Fernsehgarten")
    w:Link(a,b)
    local r=a:Record("ui-source");w:Inject(a,b,r)
    loadIn("SuiteUI",b.env,b.ns);local S=b.ns.SuiteUI
    local function noop() end
    local function label() return {SetText=noop,SetTextColor=noop} end
    local function button() return {label=label(),SetShown=noop,SetEnabled=noop,ClearAllPoints=noop,SetPoint=noop} end
    S.window={search={GetText=function() return "" end},actions={button()},hint={ClearAllPoints=noop,SetPoint=noop,SetHeight=noop}}
    S.tab="notice";S.items={b.ns.Features:Find(r.id)};S.selected.notice=r.id
    S.Refresh=function() end;S.Message=function(_,message) S.lastMessage=message end
    for _,style in ipairs({"classic","modern"}) do
        b.ns.db.style=style;b.identities[a.full].blocked=false
        local clicked=false;S:SetActions({{"Copy",function() clicked=true end}})
        b.identities[a.full].blocked=true;S.window.actions[1].callback()
        check(not clicked and S.lastMessage~=nil,style.." stale callback cannot export a newly blocked author's cached record")
        b.permissions.notices=false
        check(not S:AllowedTab("notice") and #S:GetItems()==0,style.." denied tab has no cached rows")
        b.permissions.notices=true;b.active=false
        check(not S:AllowedTab("groups") and not S:AllowedTab("applications"),style.." inactive access gates shared and local forms")
        b.active=true
    end
    b.permissions.other=false
    check(S:AllowedTab("rooms"),"chatrooms do not unnecessarily require non-guest other permission")
end
print("Access services/features: "..checks.." assertions passed")
