-- Test the service transport with real Access permissions. Codec tests use
-- an in-memory sink and integration tests load the actual hub.
local setup=dofile("tests/access-fixture.lua")
local checks=0
local function check(value,message) checks=checks+1; assert(value,message) end
local function size(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end
local function loadIn(path,env,ns)
    local f,err
    if setfenv then f,err=loadfile(path); if f then setfenv(f,env) end
    else f,err=loadfile(path,"t",env) end
    assert(f,err); f("GuildLoom",ns)
end
local function worldNew()
    local world={now=100,clients={},messages={},sent={},links={}}
    function world:RefreshPeers()
        for _,link in ipairs(self.links) do
            local a,b=link[1],link[2]
            if a.active and b.active then
                a.ns.Access.online[b.full:lower()].last=self.now
                b.ns.Access.online[a.full:lower()].last=self.now
                a.ns.Transport.peers[b.full]={last=self.now,guild=b.guild,confirmed=link[3]}
                b.ns.Transport.peers[a.full]={last=self.now,guild=a.guild,confirmed=link[3]}
            end
        end
    end
    function world:Link(a,b,confirmed)
        assert(a.ns.db.network==b.ns.db.network)
        a.peer(b.full,b.guild,b.ns.Access:Role())
        b.peer(a.full,a.guild,a.ns.Access:Role())
        self.links[#self.links+1]={a,b,confirmed~=false}
        self:RefreshPeers()
    end
    function world:Deliver()
        local messages=self.messages; self.messages={}
        for _,m in ipairs(messages) do
            if not self.drop or not self.drop(m) then
                for _,client in ipairs(self.clients) do
                    if client.active and client.full==m.target then
                        client.ns.Services:OnEvent("CHAT_MSG_ADDON",m.prefix,m.packet,m.distribution,m.from.full)
                    end
                end
            end
        end
    end
    function world:Advance(seconds)
        for _=1,math.ceil(seconds/0.25) do
            self.now=self.now+0.25; self:RefreshPeers()
            for _,client in ipairs(self.clients) do if client.active and client.ticker then client.ticker() end end
            self:Deliver()
        end
    end
    function world:Add(name,guild)
        local c={name=name,full=name.."-TestRealm",guild=guild,active=true,records={},received=0}
        local env=setmetatable({}, {__index=_G}); c.env=env; env._G=env
        env.GetTime=function() return world.now end
        env.GetServerTime=function() return math.floor(world.now+1000000) end
        env.GetNormalizedRealmName=function() return "TestRealm" end
        env.GetRealmName=env.GetNormalizedRealmName
        env.UnitFullName=function() return name,"TestRealm" end
        env.GetGuildInfo=function() return c.guild end
        env.issecretvalue=function(v) return type(v)=="table" and v.secret==true end
        env.C_Timer={NewTicker=function(_,fn) c.ticker=fn; return {Cancel=function() c.ticker=nil end} end}
        env.C_ChatInfo={
            RegisterAddonMessagePrefix=function(prefix) c.registered=prefix; return 0 end,
            InChatMessagingLockdown=function() return c.blocked==true end,
            AreOutgoingAddonChatMessagesRestricted=function() return c.restrictedHint==true or c.blocked==true end,
            SendAddonMessage=function(prefix,packet,distribution,target)
                assert(prefix=="GLMS4" and packet:sub(1,3)=="S4|","wrong service protocol")
                assert(distribution=="WHISPER" and c.ns.Access:Peer(target),"service requires a verified target")
                assert(type(packet)=="string" and #packet<=240,"service packet exceeded 240 bytes")
                if c.sendResult and c.sendResult~=0 then return c.sendResult end
                local m={from=c,prefix=prefix,packet=packet,distribution=distribution,target=target}
                world.sent[#world.sent+1]=m; world.messages[#world.messages+1]=m
                return 0
            end,
        }
        local ns={}; c.ns=ns
        loadIn("GuildLoom/Locale.lua",env,ns); loadIn("GuildLoom/Core.lua",env,ns)
        env.GuildLoomDB=false
        assert(ns:Initialize())
        ns.db.guilds={"stories","ZDF Fernsehgarten","Third"}
        self.owner=self.owner or c.full
        c.peer=setup(ns,{env=env,name=c.full,home=guild,owner=self.owner,role=self.owner==c.full and "admin" or "member"})
        ns.Transport={peers={}}
        ns.Features={}
        function ns.Features:Self() return c.full,c.guild end
        function ns.Features:OwnRecords()
            local result={}; for _,record in pairs(c.records) do if record.owner==c.full then result[#result+1]=ns.Copy(record) end end
            return result
        end
        function ns.Features:Find(id) return c.records[id] and ns.Copy(c.records[id]) end
        function ns.Features:Receive(record,source,sender)
            assert(source=="reported" and sender==record.owner and ns.Access:Peer(sender),"unverified report")
            if record.owner==c.full then return nil,"local owner" end
            if not ns:IsMemberGuild(record.guild) then return nil,"guild" end
            local previous=c.records[record.id]
            if previous and previous.revision>=record.revision then return nil,"stale" end
            local saved=ns.Copy(record); saved.source=source
            c.records[record.id]=saved; c.received=c.received+1
            return true
        end
        loadIn("GuildLoom/Services.lua",env,ns)
        function c:Record(id,fields,kind,deleted,publish)
            local old=self.records[id]
            local record={kind=kind or "NOTICE",id=id,owner=self.full,guild=self.guild,created=1000000,
                updated=self.env.GetServerTime(),revision=old and old.revision+1 or 1,fields=fields or {"note"},deleted=deleted==true}
            self.records[id]=record
            if publish then assert(self.ns.Services:Publish(record)) end
            return record
        end
        self.clients[#self.clients+1]=c
        return c
    end
    function world:Start()
        self:RefreshPeers()
        for _,c in ipairs(self.clients) do c.ns.Services:Start() end
    end
    return world
end
-- Build wire frames independently of the outbound gate so invalid author
-- claims and half-open connections reach the receiver's own checks.
local function rawPacket(client,record)
    local service=client.ns.Services
    local raw=assert(service.Codec.Encode(record))
    local token,total,packets=service:Token(),math.ceil(#raw/80),{}
    for i=1,total do
        local hex=raw:sub((i-1)*80+1,i*80):gsub(".",function(ch) return string.format("%02X",ch:byte()) end)
        packets[i]=assert(service:Packet("R",{"0",token,i,total,hex}))
    end
    return packets
end

do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); w:Start()
    local codec=a.ns.Services.Codec
    local r=a:Record("codec-1",{"pipes|colon:%\n\0","ÄÖÜ stories",""})
    local raw=assert(codec.Encode(r)); local decoded=assert(codec.Decode(raw))
    check(decoded.kind==r.kind and decoded.owner==r.owner and #decoded.fields==3,"metadata and empty fields round-trip")
    for i=1,#r.fields do check(decoded.fields[i]==r.fields[i],"arbitrary field bytes must round-trip without code evaluation") end
    r.fields={string.rep("x",256)}; check(codec.Encode(r)~=nil,"256-byte field allowed")
    r.fields={string.rep("x",257)}; check(codec.Encode(r)==nil,"oversized field rejected")
    r.fields={}; for i=1,13 do r.fields[i]="x" end
    check(codec.Encode(r)==nil,"field count bounded")
    r.fields={"x"}; r.id=string.rep("x",65); check(codec.Encode(r)==nil,"ID length bounded")
    check(codec.Decode("99999:x")==nil,"impossible length prefix rejected")
    check(codec.Decode(raw.."garbage")==nil,"trailing garbage rejected")
    check(codec.Decode(string.rep("x",4097))==nil,"incoming record bytes bounded")
    check(a.registered=="GLMS4" and a.ns.Access:Active(),"protected service prefix registered")
    check(not a.ns.Services:DecodePacket("S1|"..a.ns.db.network.."|Q|token|1|A|*"),"reject old unverified wire formats")
end

-- Chunks may be reordered/duplicated; spoofed owners and unknown peers fail.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    w:Link(a,b); w:Start()
    local record=b:Record("incoming-1",{string.rep("x",256),"source"})
    local packets=rawPacket(b,record)
    a.ns.Services:Receive(packets[#packets],"WHISPER",b.full)
    a.ns.Services:Receive(packets[#packets],"WHISPER",b.full)
    check(a.records[record.id]==nil,"partial chunks must not publish half a record")
    for i=#packets-1,1,-1 do a.ns.Services:Receive(packets[i],"WHISPER",b.full) end
    check(a.records[record.id] and a.records[record.id].source=="reported","complete foreign record is attributed as reported")
    check(a.received==1,"duplicate chunk must not multiply a record")
    for _,packet in ipairs(packets) do a.ns.Services:Receive(packet,"WHISPER",b.full) end
    check(a.received==1,"duplicate complete transfer must not merge or forward again")
    local forged=b.ns.Copy(record); forged.id="local-spoof"; forged.owner=a.full
    for _,packet in ipairs(rawPacket(b,forged)) do a.ns.Services:Receive(packet,"WHISPER",b.full) end
    check(a.records[forged.id]==nil,"remote packet must not overwrite the local owner's records")
    local fakeOffice=b:Record("office-claim",{"Alice Story-TestRealm","Administrator"},"OFFICE")
    for _,packet in ipairs(rawPacket(b,fakeOffice)) do a.ns.Services:Receive(packet,"WHISPER",b.full) end
    check(not a.records[fakeOffice.id],"a verified member cannot report a management title")
    local office=a:Record("office",{"Birgit Garden-TestRealm","Administrator"},"OFFICE")
    for _,packet in ipairs(rawPacket(a,office)) do b.ns.Services:Receive(packet,"WHISPER",a.full) end
    check(b.records[office.id] and not b.ns.Access:Can("manage"),"an administrator's report never grants management rights")
    local unknown=b:Record("unknown-peer",{"x"})
    for _,packet in ipairs(rawPacket(b,unknown)) do a.ns.Services:Receive(packet,"WHISPER","Unknown-TestRealm") end
    check(a.records[unknown.id]==nil,"unknown whisper peer rejected")
    for _,distribution in ipairs({"CHANNEL","GUILD"}) do
        for _,packet in ipairs(rawPacket(b,unknown)) do a.ns.Services:Receive(packet,distribution,b.full) end
        check(not a.records[unknown.id] and not next(a.ns.Services.incomplete),distribution.." cannot carry service records")
    end
end

-- Half-open presence handshakes must never become feature-data endpoints.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    w:Link(a,b,false); w:Start()
    local record=b:Record("half-open-incoming",{"unconfirmed"})
    for _,packet in ipairs(rawPacket(b,record)) do a.ns.Services:Receive(packet,"WHISPER",b.full) end
    check(a.records[record.id]==nil,"half-open transport peer cannot ingest feature records")
    local query=b.ns.Services:Packet("Q",{"halfopen",1,"A","*"})
    a.ns.Services:Receive(query,"WHISPER",b.full)
    check(next(a.ns.Services.replies)==nil,"half-open peer cannot request a cached record page")
    a:Record("half-open-outgoing",{"local private until confirmation"},"NOTICE",false,true)
    w:Advance(10)
    local whispers=0
    for _,message in ipairs(w.sent) do if message.distribution=="WHISPER" then whispers=whispers+1 end end
    check(whispers==0 and b.records["half-open-outgoing"]==nil,"half-open endpoints are not publication or discovery destinations")
    local raw=assert(a.ns.Services.Codec.Encode(a.records["half-open-outgoing"]))
    local route={distribution="WHISPER",target=b.full}
    check(not a.ns.Services:QueueRecord(raw,route,"0"),"a half-open peer cannot enter the send queue")
    a.ns.Transport.peers[b.full].confirmed=true
    assert(a.ns.Services:QueueRecord(raw,route,"0"))
    a.ns.Transport.peers[b.full].confirmed=false
    local before=#w.sent
    for _=1,10 do a.ns.Services:Pump() end
    check(#w.sent==before,"an endpoint losing confirmation cannot drain an already queued feature batch")
end

-- Pagination supplies persisted records even when live publication was absent.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    for i=1,27 do a:Record(string.format("page-%03d",i),{"saved "..i}) end
    w:Link(a,b); w:Start()
    a.ns.Services.replayDirty=false -- require request/response, not initial live replay
    a.sendResult=3
    w:Advance(10)
    check(size(b.records)==0,"throttled sender must not pretend to have delivered a page")
    check(next(a.ns.Services.replies)~=nil or a.ns.Services.frames>0,"throttle retains resumable reply state")
    a.sendResult=0
    w:Advance(120)
    check(size(b.records)==27,"all three pages must eventually arrive after backpressure clears")
    local page2,page3=false,false
    for _,m in ipairs(w.sent) do
        local p=b.ns.Services:DecodePacket(m.packet)
        if m.from==b and p and p[3]=="Q" then
            if p[5]=="11" then page2=true elseif p[5]=="21" then page3=true end
        end
    end
    check(page2 and page3,"requester must advance its bounded page cursor")
    local before=b.received
    w:Advance(30)
    check(b.received==before,"periodic maintenance must not loop duplicate records")
end

-- Same-guild and cross-guild connections both require direct contact with
-- the author. A late member cannot fetch a third party's cached copies.
do
    local w=worldNew()
    local author=w:Add("Author Story","stories")
    local gateway=w:Add("Gateway Story","stories")
    local partner=w:Add("Partner Garden","ZDF Fernsehgarten")
    w:Link(author,gateway); w:Link(gateway,partner)
    for i=1,12 do author:Record(string.format("relay-%02d",i),{"shared "..i}) end
    w:Start(); w:Advance(90)
    check(size(gateway.records)==12 and size(partner.records)==0,"same-guild peers receive records without relaying them")
    w:Link(author,partner); w:Advance(30)
    check(size(partner.records)==12 and partner.records["relay-01"].owner==author.full,"the author can share directly across guilds")
    author.active=false
    local late=w:Add("Late Garden","ZDF Fernsehgarten")
    w:Link(partner,late); late.ns.Services:Start()
    w:Advance(90)
    check(size(late.records)==0 and not late.ns.Access:Peer(author.full),"an offline author's cached records remain private")
    check(not partner.ns.Services:Publish(partner.records["relay-01"]),"a peer cannot republish another author's record")
    author.active=true; w:Link(author,late); w:Advance(30)
    check(size(late.records)==12 and late.records["relay-01"].source=="reported","late joiner catches up directly from verified author")
    author:Record("relay-01",{},"NOTICE",true,true)
    w:Advance(90)
    check(partner.records["relay-01"].deleted and late.records["relay-01"].deleted,"direct recipients receive the author's tombstone")
    local sentBefore=#w.sent; w:Advance(20)
    check(#w.sent-sentBefore<200,"report forwarding must not create an unbounded relay loop")
end

-- Lost page completion is retried at the same cursor; seen records still count
-- toward page completion and do not produce duplicate feature mutations.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    for i=1,14 do a:Record(string.format("retry-%02d",i),{"retry "..i}) end
    w:Link(a,b); w:Start(); a.ns.Services.replayDirty=false
    local dropped=false
    w.drop=function(m)
        local p=b.ns.Services:DecodePacket(m.packet)
        if not dropped and m.from==a and p and p[3]=="P" then dropped=true; return true end
        return false
    end
    w:Advance(430)
    check(dropped and size(b.records)==14,"lost page completion must recover through a query retry")
    check(b.received==14,"retried page records must not create duplicate mutations")
end

-- Reconnecting endpoints free stale query slots and catch up from durable data.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    a:Record("reconnect-1",{"persistent"}); w:Link(a,b); w:Start(); w:Advance(20)
    b.active=false; w:Advance(160)
    check(size(a.ns.Services.requests)==0,"disappeared peers must not reserve query slots forever")
    b.records={}; b.ns.Services:Reconfigure(); b.active=true
    w:Advance(60)
    check(b.records["reconnect-1"]~=nil,"a reconnected peer catches up from the existing record store")
end

-- A full queue retains publication intent in bounded tasks and durable replay.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    w:Link(a,b); w:Start()
    a.ns.Services.nextDiscovery=math.huge; b.ns.Services.nextDiscovery=math.huge
    a.ns.Services.replayDirty=false; b.ns.Services.replayDirty=false
    a.blocked=true
    for i=1,140 do a:Record(string.format("busy-%03d",i),{"queued "..i},"NOTICE",false,true) end
    check(size(a.ns.Services.tasks)<=128 and a.ns.Services.replayDirty,"overflow must retain a replay intent, not grow without bound")
    w:Advance(2)
    check(size(b.records)==0,"lockdown pauses record exchange")
    a.blocked=false
    for _=1,40 do
        w:Advance(10)
        check(a.ns.Services.frames<=512 and #a.ns.Services.queue<=64,"send queue remains bounded while draining")
        if size(b.records)==140 then break end
    end
    check(size(b.records)==140,"overflowed publication must eventually resume from the durable record store")
end

-- Real Features integration: validated local creates, updates and tombstones
-- survive the codec and cannot be replaced from a foreign owner claim.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    for _,client in ipairs({a,b}) do
        client.env.GuildLoomData={schema=1,networks={}}
        loadIn("GuildLoom/Features.lua",client.env,client.ns)
        assert(client.ns.Features:Start())
    end
    w:Link(a,b); w:Start()
    a.restrictedHint=true; b.restrictedHint=true
    local created=assert(a.ns.Features:Create("NOTICE",{"Integration"}))
    w:Advance(20)
    local received=b.ns.Features:Find(created.id)
    check(received and received.fields[1]=="Integration" and received.source=="reported","real validated record round-trips despite outgoing-restriction hint")
    assert(a.ns.Features:Update(created.id,{"Updated integration"})); w:Advance(20)
    check(b.ns.Features:Find(created.id).fields[1]=="Updated integration","real revision replaces its previous value")
    assert(a.ns.Features:Delete(created.id)); w:Advance(20)
    check(b.ns.Features:Find(created.id).deleted and #b.ns.Features:List("NOTICE")==0,"real tombstone remains synced while hidden from active listings")
end

-- Bounds, chunk expiry, namespace reset and disabled sharing.
do
    local w=worldNew(); local a=w:Add("Alice Story","stories"); local b=w:Add("Birgit Garden","ZDF Fernsehgarten")
    w:Link(a,b); w:Start()
    for i=1,20 do
        local p=b.ns.Services:Packet("R",{"0","partial-"..i,1,2,"4142"})
        a.ns.Services:Receive(p,"WHISPER",b.full)
    end
    check(size(a.ns.Services.incomplete)<=2,"one sender cannot exhaust the incomplete-record pool")
    a.ns.Services:Receive(string.rep("x",241),"WHISPER",b.full)
    a.ns.Services:Receive({secret=true},"WHISPER",{secret=true})
    w.now=w.now+31; a.ns.Services:Tick()
    check(size(a.ns.Services.incomplete)==0,"incomplete chunks expire after 30 seconds")
    local record=b:Record("old-network",{"old"})
    local old=rawPacket(b,record)
    local original=a.ns.db.network
    a.ns.db.network="another-network"; a.records={}; a.ns.Services:Reconfigure()
    check(a.ns.Services.frames==0 and size(a.ns.Services.incomplete)==0 and size(a.ns.Services.requests)==0,"namespace reset clears old buffers")
    check(not a.ns.Access:Active() and not a.ns.Services:DecodePacket(old[1]),"switching network invalidates membership and the old packet")
    for _,p in ipairs(old) do a.ns.Services:Receive(p,"WHISPER",b.full) end
    check(a.records[record.id]==nil,"old network packet cannot cross a reconfiguration")
    a.ns.db.network=original; a.ns.db.shareRoster=false; a.ns.Services:Reconfigure()
    a:Record("private-local",{"local only"},"NOTICE",false,true)
    local before=#w.sent; w:Advance(5)
    local fromA=0; for i=before+1,#w.sent do if w.sent[i].from==a then fromA=fromA+1 end end
    check(fromA==0 and a.records["private-local"]~=nil,"disabled exchange preserves local work without sending it")
end

-- Verify the publication, replay, catch-up and old-client boundaries with
-- real business records. These fixtures never use actual player data.
local function fullClient(w,name,guild)
    local c=w:Add(name,guild)
    c.env.GuildLoomData={schema=1,networks={}}
    c.env.GetGuildInfo=function() return c.guild,"Master",0 end
    for _,m in ipairs({"Features","Community","Network"}) do loadIn("GuildLoom/"..m..".lua",c.env,c.ns) end
    assert(c.ns.Features:Start())
    return c
end
do
    local w=worldNew()
    local author=fullClient(w,"Original","stories")
    local partner=fullClient(w,"Partner","ZDF Fernsehgarten")
    local late=fullClient(w,"Later","ZDF Fernsehgarten")
    late.active=false
    w:Link(author,partner); w:Link(partner,late); w:Start()
    local F=author.ns.Features
    local app=assert(F:Apply("stories","confidential","Tank"))
    local decision=assert(F:Decide(app.id,"accepted","private"))
    local book=assert(F:Book(100,"private","memo"))
    check(next(author.ns.Services.tasks)==nil,"local-only records cannot even be scheduled")
    local note=assert(F:PostNotice("public"))
    w:Advance(30)
    for _,r in ipairs({app,decision,book}) do
        check(not partner.ns.Features:Find(r.id),"no live private data "..r.kind)
        local legacy=assert(author.ns.Services.Codec.Encode(r))
        local payload=legacy:gsub(".",function(ch) return string.format("%02X",ch:byte()) end)
        for i=1,math.ceil(#payload/160) do
            local packet=author.ns.Services:Packet("R",{"0","old"..r.kind,i,math.ceil(#payload/160),payload:sub((i-1)*160+1,i*160)})
            partner.ns.Services:Receive(packet,"WHISPER",author.full)
        end
        check(not partner.ns.Features:Find(r.id),"legacy peer cannot inject "..r.kind)
    end
    check(partner.ns.Features:Find(note.id),"non-private record still reaches the partner")
    author.ns.Services:Reconfigure(); w:Advance(35)
    author.active=false; late.active=true; w:Advance(60)
    check(not late.ns.Features.store[note.id],"the partner cannot relay a cached notice to a late client")
    author.active=true; w:Link(author,late); w:Advance(30)
    for _,c in ipairs({partner,late}) do
        check(c.ns.Features:Find(note.id) and not c.ns.Features:Find(book.id)
            and not c.ns.Features:Find(app.id) and not c.ns.Features:Find(decision.id),
            "replay and a later client get only the allowed notice")
    end
end
do
    local w=worldNew()
    local author=fullClient(w,"Author","stories")
    local relay=fullClient(w,"Relay","stories")
    local allowed=fullClient(w,"Allowed","ZDF Fernsehgarten")
    local other=fullClient(w,"Other","Third")
    author.ns.db.sharing.third={send={notices=false},receive={}}
    allowed.ns.db.sharing.stories={send={},receive={craft=false}}
    w:Link(author,relay);w:Link(author,allowed);w:Link(author,other);w:Link(relay,other);w:Link(allowed,other);w:Start()
    local f=author.ns.Features
    local notice=assert(f:PostNotice("restricted recipients"))
    local craft=assert(f:OfferCraft("Tailoring","Blue bag"))
    author.ns.db.shareRoster=false
    local never=assert(f:PostNotice("created while muted"))
    author.ns.db.shareRoster=true
    author.ns.Services:Reconfigure()
    w:Advance(65)
    check(relay.ns.Features:Find(notice.id) and allowed.ns.Features:Find(notice.id),"both allowed guilds receive a direct notice")
    check(other.ns.Features:Find(craft.id) and not other.ns.Features:Find(notice.id),"direct replay respects the author's original recipients per category")
    check(not allowed.ns.Features:Find(craft.id),"independent receiving rule filters crafts")
    check(not relay.ns.Features:Find(never.id) and not allowed.ns.Features:Find(never.id),"turning exchange back on keeps muted creations local")
    author.active=false;relay.ns.Features:Reconfigure();relay.ns.Services:Reconfigure();w:Advance(70)
    check(not other.ns.Features:Find(notice.id),"persisted pages after sender logout preserve exclusions")
end
do
    local w=worldNew()
    local a=fullClient(w,"Lead","stories")
    local b=fullClient(w,"Member","ZDF Fernsehgarten")
    w:Link(a,b);w:Start()
    local f,g=a.ns.Features,b.ns.Features
    local group=assert(f:PostGroup("need","Stratholme","Heiler",1,30,"Test"))
    local raid=assert(f:AddRaidEvent("Raid","2027-01-03 20:00","Tor",120,"2027-01-03 19:37"))
    local poll=assert(f:CreatePoll("Wann?",{"Heute","Morgen"},30))
    w:Advance(30)
    check(g:Find(group.id) and g:Find(poll.id) and g:Find(raid.id),"community kinds reach another guild")
    local p,i=b.ns.Community.EventTimes(g:Find(raid.id))
    check(p=="2027-01-03 20:00" and i=="2027-01-03 19:37","custom invite survives service exchange")
    check(b.ns.Community.EventSummary(g:Find(raid.id))==string.format(b.ns.L["%s · Invite %s · Pull %s UTC"],
        "2027-01-03","19:37","20:00"),"same-day dates are shown once in the recipient's locale")
    local req=assert(g:RequestGroup(group.id,"Heiler","bereit"))
    local vote=assert(g:CastVote(poll.id,2))
    local response=assert(g:RespondEvent(raid.id,"yes","Heiler",""))
    w:Advance(30)
    check(f:Find(req.id) and f:Find(vote.id) and f:Find(response.id),"community replies travel back")
    assert(f:UpdateEvent(raid.id,"Raid","2027-01-04 00:10","UC"))
    w:Advance(20)
    local edited=g:Find(raid.id)
    p,i=b.ns.Community.EventTimes(edited)
    check(p=="2027-01-04 00:10" and i=="2027-01-03 23:47" and edited.fields[3]=="UC" and edited.fields[5]=="120"
        and g:EventRoster(raid.id).yes==1,"cross-midnight edit keeps RSVP, gap, meeting point and duration on recipient")
    assert(f:RespondGroup(req.id,true,"OK"));w:Advance(20)
    check(g:RequestState(req.id)=="accepted","group confirmation reaches the applicant")
end
do
    local w=worldNew()
    local a=fullClient(w,"Scout","stories")
    local b=fullClient(w,"Team","ZDF Fernsehgarten")
    w:Link(a,b);w:Start()
    a.env.C_Map={GetBestMapForUnit=function() return 7 end,
        GetPlayerMapPosition=function() return {x=.153,y=.641} end}
    check(a.ns.Network:SendPoint(true),"explicit help request publishes one point")
    check(not a.ns.Network:SendPoint(false),"point rate limit")
    w:Advance(12)
    local p=b.ns.Network:Points()[1]
    check(p and p.owner==a.full and p.help and p.x==153 and p.y==641,"temporary point arrives with scaled coordinates")
    check(#b.ns.Features:AllRecords()==0 and #a.ns.Features:AllRecords()==0,"no persisted location or replay record")
    w:Advance(110)
    check(#b.ns.Network:Points()==0 and not b.ns.Network:Waypoint(p),"coordinates expire after 120 seconds")
end

print("Services sync: "..checks.." assertions passed")
