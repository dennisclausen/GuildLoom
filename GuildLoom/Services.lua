local ADDON, ns = ...
local L = ns.L

-- Independent, report-only record transport. No received record grants a role
-- or permission. Payloads are length-prefixed data, never executable Lua.
local S = { PREFIX = ns.Access and "GLMS4" or "GLMS1" }
ns.Services = S
local MAX_PACKET, MAX_RECORD, MAX_FIELDS = 240, 4096, 12
local CHUNK_BYTES, MAX_CHUNKS, MAX_INCOMPLETE = 80, 80, 16
local MAX_QUEUE_FRAMES, MAX_QUEUE_BATCHES, MAX_TASKS = 512, 64, 128
local MAX_REQUESTS, MAX_REPLIES, PAGE_SIZE = 8, 16, 10
local PEER_TTL, INCOMPLETE_TTL, QUERY_WAIT, SYNC_INTERVAL = 150, 30, 360, 180
local KINDS = { OFFICE=true, APPLICATION=true, DECISION=true, LEDGER=true,
    NOTICE=true, EVENT=true, CRAFT=true, GAME=true, GROUP=true, REQUEST=true,
    RSVP=true, POLL=true, VOTE=true, HELP=true }
local function now() return GetTime and GetTime() or 0 end
local function count(t) local n=0; for _ in pairs(t) do n=n+1 end; return n end
local function secret(v) return issecretvalue and issecretvalue(v) end
local function integer(v, lo, hi)
    local n=tonumber(v)
    return n and n==math.floor(n) and n>=lo and n<=hi and n or nil
end
local function blocked()
    if not ns.db or ns.db.shareRoster==false then return true end
    if ns.Access and not ns.Access:Active() then return true end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return true end
    if C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Chat then
        return C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Chat)==true
    end
    return false
end
local function own()
    local name, guild
    if ns.Features and ns.Features.Self then name,guild=ns.Features:Self() end
    if not name and UnitFullName then
        local n,r=UnitFullName("player")
        if not secret(n) and not secret(r) and n then name=ns:CanonicalName(r and r~="" and (n.."-"..r) or n) end
    end
    if ns.Access then guild=ns.Access:Active() and ns.Access:Home() or nil
    elseif not guild and GetGuildInfo then guild=GetGuildInfo("player") end
    if secret(guild) or not ns:IsMemberGuild(guild) then return name,nil end
    return name,ns:GuildName(guild)
end
local function canonical(v)
    if secret(v) or type(v)~="string" then return nil end
    return ns:CanonicalName(v)
end
local function same(a,b) return type(a)=="string" and type(b)=="string" and a:lower()==b:lower() end
local function peerLookup(list, name)
    if list[name] then return list[name],name end
    for key,p in pairs(list) do if same(key,name) then return p,key end end
end
local function confirmed(distribution, sender)
    local T=ns.Transport
    if not T then return nil end
    if ns.Access and (distribution~="WHISPER" or not ns.Access:Active() or not ns.Access:Peer(sender)) then return nil end
    local list=distribution=="GUILD" and T.guildPeers or distribution=="WHISPER" and T.peers
    if not list then return nil end
    local p,key=peerLookup(list,sender)
    if not p or type(p.last)~="number" or now()-p.last>PEER_TTL then return nil end
    if distribution=="WHISPER" and (p.confirmed~=true or not ns:IsMemberGuild(p.guild)) then return nil end
    if ns.Access then
        local identity=ns.Access:Peer(sender)
        if not identity or not same(identity.home,p.guild) then return nil end
    end
    return p,key
end
-- Capture the origin's ceiling on publication. It follows records through
-- own-guild gateways and page replay. Relays cannot expand the audience.
local function audience(kind,ceiling)
    local allowed = {}
    local category=ns:RecordCategory(kind)
    for _,guild in ipairs(ns.db.guilds) do
        if (not ns.Access or (ns.Access:Active() and ns.Access:Can(category))) and ns:Allows(guild,category,"send")
            and (not ceiling or ceiling:find("\031"..guild:lower().."\031",1,true)) then
            allowed[#allowed+1]=guild:lower()
        end
    end
    return "\031"..table.concat(allowed,"\031").."\031"
end
local function addressed(record,guild)
    return guild and (record.audience==nil or
        record.audience:find("\031"..guild:lower().."\031",1,true)~=nil)
end
local function deliverable(record,route)
    local category=ns:RecordCategory(record.kind)
    if not category then return false end
    if record.kind=="HELP" and (not GetServerTime or GetServerTime()-record.created>=120) then return false end
    local name,guild=own()
    if not guild then return false end
    if ns.Access then
        local peer=route.distribution=="WHISPER" and confirmed("WHISPER",route.target)
        if not peer or not same(record.owner,name) or not same(record.guild,guild)
            or not ns.Access:Can(category) or not ns.Access:PeerCan(route.target,category) then return false end
        if record.kind=="OFFICE" and (not ns.Access:Can("manage") or not ns.Features or not ns.Features.CanManage or not ns.Features:CanManage(record.guild)) then return false end
        return addressed(record,peer.guild) and ns:Allows(peer.guild,category,"send")
    end
    if not same(record.guild,guild) and not ns:Allows(record.guild,category,"receive") then return false end
    local target=guild
    if route.distribution=="WHISPER" then
        local peer=confirmed("WHISPER",route.target)
        if not peer or not same(record.guild,guild) then return false end
        target=peer.guild
    end
    return addressed(record,target) and ns:Allows(target,category,"send")
end
local function recordKey(r)
    return r.owner:lower().."\031"..r.kind.."\031"..r.id.."\031"..r.revision.."\031"..r.updated.."\031"..(r.deleted and "1" or "0")
end
local function identity(r) return r.owner:lower().."\031"..r.kind.."\031"..r.id end
local function hex(s) return (s:gsub(".",function(c) return string.format("%02X",c:byte()) end)) end
local function unhex(s)
    if #s%2~=0 or s:find("[^0-9A-Fa-f]") then return nil end
    return (s:gsub("%x%x",function(v) return string.char(tonumber(v,16)) end))
end
local function packFields(fields)
    local out={}
    for _,v in ipairs(fields) do v=tostring(v); out[#out+1]=#v..":"..v end
    return table.concat(out)
end
local function unpackFields(raw)
    if type(raw)~="string" or #raw>MAX_RECORD then return nil end
    local out,pos={},1
    while pos<=#raw do
        local colon=raw:find(":",pos,true)
        if not colon or colon-pos>5 or colon==pos then return nil end
        local nText=raw:sub(pos,colon-1)
        if not nText:match("^%d+$") then return nil end
        local n=tonumber(nText)
        if n>MAX_RECORD or colon+n>#raw then return nil end
        out[#out+1]=raw:sub(colon+1,colon+n)
        if #out>MAX_FIELDS+11 then return nil end
        pos=colon+n+1
    end
    return out
end
local Codec={ MAX_PACKET=MAX_PACKET, MAX_RECORD=MAX_RECORD, MAX_FIELDS=MAX_FIELDS }
S.Codec=Codec
function Codec.Encode(record)
    if type(record)~="table" or not KINDS[record.kind]
        or type(record.id)~="string" or #record.id<1 or #record.id>64 or record.id:find("[^%w_:%-%.]")
        or type(record.owner)~="string" or #record.owner<1 or #record.owner>120 or record.owner:find("[%c|]")
        or type(record.guild)~="string" or #record.guild<1 or #record.guild>64 or record.guild:find("[%c|]")
        or type(record.fields)~="table" or #record.fields>MAX_FIELDS or type(record.deleted)~="boolean" then return nil,"record" end
    for _,key in ipairs({"created","updated","revision"}) do
        if not integer(record[key],0,9007199254740991) then return nil,"number" end
    end
    local fields={"1",record.kind,record.id,record.owner,record.guild,record.created,record.updated,record.revision,record.deleted and "1" or "0",#record.fields}
    if record.audience~=nil then
        if type(record.audience)~="string" or #record.audience>2200 then return nil,"audience" end
        fields[1]="2"; fields[#fields+1]=record.audience
    end
    for _,value in ipairs(record.fields) do
        if type(value)~="string" or #value>256 then return nil,"field" end
        fields[#fields+1]=value
    end
    local raw=packFields(fields)
    if #raw>MAX_RECORD then return nil,"size" end
    return raw
end
function Codec.Decode(raw)
    local p=unpackFields(raw)
    if not p or #p<10 or (p[1]~="1" and p[1]~="2") or not KINDS[p[2]] then return nil,"record" end
    local offset=p[1]=="2" and 11 or 10
    local n=integer(p[10],0,MAX_FIELDS)
    if not n or #p~=offset+n or (p[9]~="0" and p[9]~="1") then return nil,"fields" end
    local record={kind=p[2],id=p[3],owner=p[4],guild=p[5],created=tonumber(p[6]),updated=tonumber(p[7]),revision=tonumber(p[8]),deleted=p[9]=="1",fields={}}
    if offset==11 then record.audience=p[11] end
    for i=1,n do record.fields[i]=p[offset+i] end
    if not Codec.Encode(record) then return nil,"validation" end
    return record
end
function S:Token()
    self.sequence=(self.sequence or 0)+1
    if self.sequence>9999999 then self.session=tostring(math.random(10000000,99999999)); self.sequence=1 end
    return (self.session or "10000000").."-"..self.sequence
end
function S:Packet(kind, fields)
    local parts={ns.Access and "S4" or "S1",ns.db.network,kind}
    for _,v in ipairs(fields) do
        v=tostring(v)
        if v:find("[|%c]") then return nil end
        parts[#parts+1]=v
    end
    local result=table.concat(parts,"|")
    return #result<=MAX_PACKET and result or nil
end
function S:DecodePacket(packet)
    if type(packet)~="string" or #packet>MAX_PACKET or packet:find("[%c]") then return nil end
    local p={}
    for field in (packet.."|"):gmatch("(.-)|") do p[#p+1]=field end
    if p[1]~=(ns.Access and "S4" or "S1") or p[2]~=ns.db.network then return nil end
    if p[3]=="R" and #p==8 and p[4]:match("^[%w_-]+$") and #p[4]<=16 and p[5]:match("^[%w_-]+$") and #p[5]<=16 then return p end
    if p[3]=="Q" and #p==7 and p[4]:match("^[%w_-]+$") and #p[4]<=16 then return p end
    if p[3]=="P" and #p==7 and p[4]:match("^[%w_-]+$") and #p[4]<=16 then return p end
end
function S:Queue(packets, distribution, target, key, done)
    if not packets or #packets==0 then return false end
    if ns.Access and (blocked() or distribution~="WHISPER" or not confirmed(distribution,target)) then return false end
    if key then for _,b in ipairs(self.queue) do if b.key==key then return true end end end
    if #self.queue>=MAX_QUEUE_BATCHES or self.frames+#packets>MAX_QUEUE_FRAMES then
        self.problem=L["Waiting for available bandwidth to sync"]
        return false
    end
    self.queue[#self.queue+1]={packets=packets,index=1,distribution=distribution,target=target,key=key,done=done}
    self.frames=self.frames+#packets
    return true
end
function S:QueueRecord(raw, route, query)
    local record=Codec.Decode(raw)
    if not record or not ns:RecordCategory(record.kind) then return false end
    if ns.Access and not deliverable(record,route) then return false end
    -- Narrow cached or pre-0.3 records again before another gateway sees
    -- them. A local restriction must also survive a GUILD page response.
    local _,guild=own()
    if route.distribution=="GUILD" and same(guild,record.guild) then
        record.audience=audience(record.kind,record.audience)
        raw=Codec.Encode(record)
        if not raw then return false end
    end
    local token=self:Token()
    local packets,total={},math.ceil(#raw/CHUNK_BYTES)
    if total<1 or total>MAX_CHUNKS then return false end
    for i=1,total do
        local packet=self:Packet("R",{query or "0",token,i,total,hex(raw:sub((i-1)*CHUNK_BYTES+1,i*CHUNK_BYTES))})
        if not packet then return false end
        packets[#packets+1]=packet
    end
    local ok=self:Queue(packets,route.distribution,route.target)
    if ok then self.queue[#self.queue].record=record end
    return ok
end
function S:Routes(distribution, recordGuild)
    local routes={}
    if ns.Access then
        -- Every authenticated character receives its own direct stream. No
        -- guild-wide channel and no gateway may relay another author's data.
        if distribution then return routes end
        local name=own()
        for target in pairs(ns.Transport and ns.Transport.peers or {}) do
            if not same(target,name) and confirmed("WHISPER",target) then
                routes[#routes+1]={distribution="WHISPER",target=target}
            end
        end
        table.sort(routes,function(a,b) return a.target:lower()<b.target:lower() end)
        return routes
    end
    if not distribution or distribution=="WHISPER" then routes[#routes+1]={distribution="GUILD"} end
    if distribution=="WHISPER" then return routes end
    local _,guild=own()
    local destinations={}
    for name,p in pairs(ns.Transport and ns.Transport.peers or {}) do
        if confirmed("WHISPER",name) and not same(p.guild,guild) and (not distribution or not same(p.guild,recordGuild)) then
            local key=p.guild:lower()
            if not destinations[key] or name<destinations[key] then destinations[key]=name end
        end
    end
    local keys={}; for key in pairs(destinations) do keys[#keys+1]=key end; table.sort(keys)
    for _,key in ipairs(keys) do routes[#routes+1]={distribution="WHISPER",target=destinations[key]} end
    return routes
end
function S:Schedule(record, raw, distribution)
    if not ns:RecordCategory(record.kind) then return false end
    if ns.Access then
        local name,guild=own()
        if distribution or not same(record.owner,name) or not same(record.guild,guild) or not ns.Access:Can(ns:RecordCategory(record.kind)) then return false end
    end
    local key=identity(record)
    local previous=self.tasks[key]
    if not previous and count(self.tasks)>=MAX_TASKS then
        -- The durable feature store is the backlog. A bounded replay cursor
        -- recovers accepted records rather than silently dropping a full queue.
        self.replayDirty=true
        self.problem=L["Changes queued for background sync"]
        return false
    end
    self.tasks[key]={record=record,raw=raw,routes=self:Routes(distribution,record.guild),nextRoute=1}
    return true
end
function S:Publish(record)
    if not self.queue then self:Reconfigure() end
    local name=own()
    if not same(record and record.owner,name) then return nil,"owner" end
    if not ns:RecordCategory(record.kind) then return true end -- local-only
    record.audience=audience(record.kind)
    local saved=ns.Features and ns.Features.store and ns.Features.store[record.id]
    if saved and saved.owner==record.owner and saved.revision==record.revision then saved.audience=record.audience end
    if ns.Access and (not ns.Access:Active() or not ns.Access:Can(ns:RecordCategory(record.kind))) then return nil,"permission" end
    if not ns.db.shareRoster then return true end
    local raw,err=Codec.Encode(record)
    if not raw then return nil,err end
    self.seen[recordKey(record)]=now()
    self:Schedule(record,raw,nil)
    return true
end
local function discardBatch(self,b)
    self.problem=L["Peer unavailable. Saved data will sync again"]
    self.frames=self.frames-(#b.packets-b.index+1)
    table.remove(self.queue,1)
    if b.done then b.done(false) end
end
function S:Pump()
    if blocked() or not self.queue[1] or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return end
    local b=self.queue[1]
    if (ns.Access and b.distribution~="WHISPER") or (b.record and not deliverable(b.record,b)) or (b.distribution=="WHISPER" and not confirmed("WHISPER",b.target)) then
        return discardBatch(self,b)
    end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,self.PREFIX,b.packets[b.index],b.distribution,b.target)
    if ok and (result==0 or result==true) then
        self.problem,b.failures=nil,nil
        self.frames=self.frames-1; b.index=b.index+1
        if b.index>#b.packets then table.remove(self.queue,1); if b.done then b.done(true) end end
    elseif ok and (result==3 or result==8 or result==11) then
        self.nextSend=now()+(result==11 and 3 or 1.5)
        self.problem=L["WoW is throttling sync. It will resume automatically"]
    else
        -- Only throttling and lockdown warrant an indefinite pause. A
        -- disconnected recipient must not block everyone else's updates.
        b.failures=(b.failures or 0)+1
        if (ok and result==12) or b.failures>=3 then
            discardBatch(self,b)
            if ok and result==12 and b.target and ns.Access and ns.Access.Drop then
                ns.Access:Drop(b.target)
            end
            return
        end
        self.nextSend=now()+5
        self.problem=string.format(L["Sending paused (%s)"],tostring(ok and result or "API"))
    end
end
local function recordsFor(mode,route)
    if not ns.Features then return {} end
    local records=not ns.Access and mode=="A" and ns.Features:AllRecords() or ns.Features:OwnRecords()
    local available={}
    for _,r in ipairs(records or {}) do
        if ns:RecordCategory(r.kind) and (not route or deliverable(r,route)) then available[#available+1]=r end
    end
    records=available
    table.sort(records,function(a,b)
        if a.owner~=b.owner then return a.owner<b.owner end
        if a.kind~=b.kind then return a.kind<b.kind end
        return a.id<b.id
    end)
    return records
end
function S:Request(peer, cursor, mode, token)
    if ns.Access and (peer.distribution~="WHISPER" or not confirmed("WHISPER",peer.name)) then return false end
    token=token or self:Token()
    local name=own()
    local target=peer.distribution=="GUILD" and peer.name or "*"
    local packet=self:Packet("Q",{token,cursor,mode,target})
    if not packet then return false end
    local key=peer.distribution..":"..peer.name:lower()
    local job=self.requests[key] or {peer=peer}
    job.token,job.cursor,job.mode,job.received,job.expected,job.nextCursor=token,cursor,mode,{},nil,nil
    job.sentAt=nil; job.queued=true
    self.requests[key]=job
    if not self:Queue({packet},peer.distribution,peer.distribution=="WHISPER" and peer.name or nil,"query:"..token,function(sent)
        job.queued=false; job.sentAt=now(); if not sent then job.sentAt=now()-QUERY_WAIT+30 end
    end) then job.queued=false; job.sentAt=now()-QUERY_WAIT+2; return false end
    return true
end
function S:Reply(sender, distribution, token, cursor, mode)
    if ns.Access and (distribution~="WHISPER" or not confirmed("WHISPER",sender)) then return end
    local key=distribution..":"..sender:lower()..":"..token
    if self.replies[key] then return end
    if count(self.replies)>=MAX_REPLIES then return end -- requester retains its cursor and retries
    local route={distribution=distribution,target=distribution=="WHISPER" and sender or nil}
    local all=recordsFor(mode,route)
    if cursor>#all+1 then return end
    local records={}
    for i=cursor,math.min(#all,cursor+PAGE_SIZE-1) do
        local raw=Codec.Encode(all[i])
        if raw then records[#records+1]=raw end
    end
    self.replies[key]={token=token,cursor=cursor,nextCursor=cursor+PAGE_SIZE<=#all and cursor+PAGE_SIZE or 0,
        records=records,index=1,route=route}
end
function S:PageProgress(sender, distribution, token, record)
    local job=self.requests[distribution..":"..sender:lower()]
    if job and job.token==token and count(job.received)<PAGE_SIZE then job.received[recordKey(record)]=true end
end
function S:Receive(packet, distribution, rawSender)
    if blocked() or secret(packet) or secret(distribution) or secret(rawSender) then return end
    local sender=canonical(rawSender)
    local selfName,guild=own()
    if not sender or not guild or same(sender,selfName) or not confirmed(distribution,sender) then return end
    local p=self:DecodePacket(packet)
    if not p then return end
    local rateKey=distribution..":"..sender:lower()
    local rate=self.rates[rateKey]
    if not rate or now()-rate.at>=1 then
        if not rate and count(self.rates)>=2048 then return end
        rate={at=now(),n=0}; self.rates[rateKey]=rate
    end
    rate.n=rate.n+1; if rate.n>64 then return end
    if p[3]=="Q" then
        local cursor=integer(p[5],1,100000)
        if not cursor or (p[6]~="O" and p[6]~="A") then return end
        if distribution=="GUILD" and not same(p[7],selfName) then return end
        if distribution=="GUILD" and p[6]=="A" and not next(ns.Transport and ns.Transport.peers or {}) then return end
        if distribution=="WHISPER" and p[7]~="*" then return end
        self:Reply(sender,distribution,p[4],cursor,p[6])
    elseif p[3]=="P" then
        local job=self.requests[rateKey]
        local cursor,nextCursor,expected=integer(p[5],1,100000),integer(p[6],0,100000),integer(p[7],0,PAGE_SIZE)
        if job and job.token==p[4] and cursor==job.cursor and nextCursor and expected
            and (nextCursor==0 or nextCursor>cursor) then job.expected,job.nextCursor=expected,nextCursor end
    elseif p[3]=="R" then
        local index,total=integer(p[6],1,MAX_CHUNKS),integer(p[7],1,MAX_CHUNKS)
        if not index or not total or index>total or #p[8]>160 then return end
        local chunk=unhex(p[8]); if not chunk or #chunk==0 or #chunk>CHUNK_BYTES then return end
        local key=rateKey..":"..p[5]
        local pending=self.incomplete[key]
        if not pending then
            if count(self.incomplete)>=MAX_INCOMPLETE then return end
            local per=0; for _,entry in pairs(self.incomplete) do if entry.sender==rateKey then per=per+1 end end
            if per>=2 then return end
            pending={sender=rateKey,total=total,query=p[4],chunks={},bytes=0,n=0,at=now()}; self.incomplete[key]=pending
        end
        if pending.total~=total or pending.query~=p[4] or now()-pending.at>INCOMPLETE_TTL then self.incomplete[key]=nil; return end
        if pending.chunks[index] then if pending.chunks[index]~=chunk then self.incomplete[key]=nil end; return end
        pending.chunks[index]=chunk; pending.bytes=pending.bytes+#chunk; pending.n=pending.n+1
        if pending.bytes>MAX_RECORD then self.incomplete[key]=nil; return end
        if pending.n~=pending.total then return end
        self.incomplete[key]=nil
        local raw=table.concat(pending.chunks)
        local record=Codec.Decode(raw)
        if not record or not ns:IsMemberGuild(record.guild) then return end
        local category=ns:RecordCategory(record.kind)
        if not category or not addressed(record,guild) then return end
        if ns.Access then
            local peer=ns.Access:Peer(sender)
            if not peer or not same(record.owner,sender) or not same(record.guild,peer.home)
                or not ns.Access:Can(category) or not ns.Access:PeerCan(sender,category) then return end
            if record.kind=="OFFICE" and not ns.Access:PeerCan(sender,"manage") then return end
        end
        if distribution=="WHISPER" then
            local peer=confirmed(distribution,sender)
            if not peer or not same(peer.guild,record.guild) then return end
        end
        -- Count complete, authorized deliveries, even when local preferences
        -- discard their contents. Otherwise one muted category stalls all
        -- later pages from this author. Never cache or relay those contents.
        self:PageProgress(sender,distribution,pending.query,record)
        if not ns:Allows(record.guild,category,"receive") then return end
        local keyRecord=recordKey(record)
        if self.seen[keyRecord] then return end
        local source=distribution=="GUILD" and same(record.guild,guild) and same(record.owner,sender) and "guild" or "reported"
        local accepted
        if record.kind=="HELP" then
            accepted=ns.Alliance and ns.Alliance:ReceivePoint(record,sender)
        else
            accepted=ns.Features and ns.Features:Receive(record,source,sender)
        end
        if accepted then
            self.seen[keyRecord]=now()
            self:Schedule(record,raw,distribution)
        end
    end
end
function S:Work()
    for key,task in pairs(self.tasks) do
        local route=task.routes[task.nextRoute]
        if not route then self.tasks[key]=nil
        elseif not deliverable(task.record,route) or self:QueueRecord(task.raw,route,"0") then task.nextRoute=task.nextRoute+1
        else break end
    end
    for key,reply in pairs(self.replies) do
        if ns.Access and not confirmed(reply.route.distribution,reply.route.target) then
            self.replies[key]=nil
        else
            while reply.records[reply.index] do
                local record=Codec.Decode(reply.records[reply.index])
                if ns.Access and (not record or not deliverable(record,reply.route)) then
                    -- Revocation must neither leak a stale page nor pin one
                    -- of the bounded reply slots until permissions return.
                    reply.index=reply.index+1
                elseif self:QueueRecord(reply.records[reply.index],reply.route,reply.token) then
                    reply.sentRecords=(reply.sentRecords or 0)+1;reply.index=reply.index+1
                else break end
            end
            if not reply.records[reply.index] then
                local packet=self:Packet("P",{reply.token,reply.cursor,reply.nextCursor,reply.sentRecords or 0})
                if packet and self:Queue({packet},reply.route.distribution,reply.route.target) then self.replies[key]=nil end
            end
        end
    end
    for key,job in pairs(self.requests) do
        if not confirmed(job.peer.distribution,job.peer.name) then
            self.requests[key]=nil; self.syncDue[key]=now()+30
        elseif job.expected and count(job.received)>=job.expected then
            if job.nextCursor>0 then self:Request(job.peer,job.nextCursor,job.mode)
            else self.requests[key]=nil; self.syncDue[key]=now()+SYNC_INTERVAL end
        elseif not job.queued and job.sentAt and now()-job.sentAt>=QUERY_WAIT then
            self:Request(job.peer,job.cursor,job.mode,job.token)
        end
    end
    if self.replayDirty and not self.replay then self.replay={records=recordsFor("A"),index=1}; self.replayDirty=false end
    if self.replay and count(self.tasks)<MAX_TASKS then
        local record=self.replay.records[self.replay.index]
        if not record then self.replay=nil
        else
            local raw=Codec.Encode(record)
            if raw then self:Schedule(record,raw,nil) end
            self.replay.index=self.replay.index+1
        end
    end
end
function S:Discover()
    local peers,known={},{}
    local _,guild=own()
    for name in pairs(not ns.Access and ns.Transport and ns.Transport.guildPeers or {}) do
        local p=confirmed("GUILD",name)
        if p then peers[#peers+1]={name=name,distribution="GUILD",gateway=p.gateway==true} end
    end
    local routes
    if ns.Access then routes=self:Routes() else routes=self:Routes("GUILD",guild) end
    for _,route in ipairs(routes) do peers[#peers+1]={name=route.target,distribution="WHISPER"} end
    table.sort(peers,function(a,b) return a.distribution..a.name<b.distribution..b.name end)
    for _,peer in ipairs(peers) do known[peer.distribution..":"..peer.name:lower()]=true end
    for key,due in pairs(self.syncDue) do if not known[key] and now()-due>600 then self.syncDue[key]=nil end end
    if #peers==0 then return end
    local launched=0
    for _=1,#peers do
        self.peerCursor=(self.peerCursor or 0)%#peers+1
        local peer=peers[self.peerCursor]
        local key=peer.distribution..":"..peer.name:lower()
        if not self.requests[key] and now()>=(self.syncDue[key] or 0) and count(self.requests)<MAX_REQUESTS then
            self:Request(peer,1,(peer.distribution=="WHISPER" or peer.gateway) and "A" or "O")
            launched=launched+1
            if launched>=2 then break end
        end
    end
end
function S:Tick()
    if not self.started or not ns.db then return end
    local _,guild=own()
    if self.network~=ns.db.network or self.guild~=guild then self:Reconfigure(); return end
    local stamp=now()
    if stamp>=self.nextCleanup then
        self.nextCleanup=stamp+1
        for key,p in pairs(self.incomplete) do if stamp-p.at>INCOMPLETE_TTL then self.incomplete[key]=nil end end
        for key,r in pairs(self.rates) do if stamp-r.at>60 then self.rates[key]=nil end end
        local retained=0
        for key,time in pairs(self.seen) do
            if stamp-time>600 then self.seen[key]=nil else retained=retained+1 end
        end
        if retained>16384 then self.seen={} end
    end
    if not guild or blocked() then return end
    if now()>=(self.nextSend or 0) then self:Pump() end
    self:Work()
    if now()>=(self.nextDiscovery or 0) then self.nextDiscovery=now()+5; self:Discover() end
end
function S:Reconfigure()
    self.PREFIX=ns.Access and "GLMS4" or "GLMS1"
    self.queue,self.tasks,self.incomplete,self.seen={},{},{},{}
    self.frames=0
    self.requests,self.replies,self.rates,self.syncDue={},{},{},{}
    self.replay,self.replayDirty=nil,true
    self.sequence,self.session=0,tostring(math.random(10000000,99999999))
    self.network=ns.db and ns.db.network
    local _,guild=own(); self.guild=guild
    self.nextDiscovery,self.nextSend,self.nextCleanup,self.problem=0,0,0,nil
end
function S:Start()
    if self.started then return end
    self.started=true
    self:Reconfigure()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        local ok,result=pcall(C_ChatInfo.RegisterAddonMessagePrefix,self.PREFIX)
        if not ok or (result~=0 and result~=true) then self.problem=L["Could not register the alliance hub message prefix"] end
    end
    if C_Timer and C_Timer.NewTicker then self.ticker=C_Timer.NewTicker(0.25,function() S:Tick() end) end
end
function S:OnEvent(event,...)
    if not self.started then return end
    if event=="CHAT_MSG_ADDON" then
        local prefix,packet,distribution,sender=...
        if not secret(prefix) and prefix==self.PREFIX then self:Receive(packet,distribution,sender) end
    elseif event=="PLAYER_GUILD_UPDATE" then
        local unit=...
        if not secret(unit) and (unit==nil or unit=="player") then self:Reconfigure() end
    end
end
function S:Status()
    if not self.started then return L["Sync has not started"] end
    if blocked() then return L["Sync paused"] end
    if self.problem then return self.problem end
    if self.frames>0 or next(self.tasks) or next(self.requests) or next(self.replies) or self.replay then
        return string.format(L["Sync in progress · Packets: %d"],self.frames)
    end
    return L["Ready to sync"]
end
