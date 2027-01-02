-- Optional snapshots published by authorized mains. Only the publisher can serve a
-- snapshot. Recipients ask for missing data and commit complete lists only.
local _,ns=...
local L,A=ns.L,ns.Access
local S={PREFIX="GLML1"}
ns.LootSync=S
local CHUNK,MAX_PARTS,MAX_PUBLISHERS=144,1024,8
local codes={history="h",bis="b"}
local names={h="history",b="bis"}
local function db(kind)
    local module=kind=="history" and ns.LootCouncil or kind=="bis" and ns.BiS
    return module and module.enabled and module.db or nil
end
local function int(n,limit)
    return type(n)=="number" and n>=1 and n<=limit and n==math.floor(n)
end
local function entries(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
local function valid(s,n)
    return type(s)=="string" and #s<=n and not s:find("[|%c]")
end
local function field(s,n)
    return valid(s,n) and s or ""
end
local function empty(s) if s~="" then return s end end
local function flag(s) return s and "1" or "0" end
-- This is an allowlist, not a serialization of either addon's database.
-- Never send a tooltip, raw item link, note, vote or response text.
local function encode(kind,r)
    local name=r.name
    if not valid(name,96) or not ns:CanonicalName(name) or not int(r.itemID,100000000) then return end
    local item=type(r.item)=="string" and r.item or ""
    if kind=="history" then item=item:match("%[([^%[%]]+)%]") or item end
    local cols={name,tostring(r.itemID),field(item,160),field(r.class,48),flag(r.offspec)}
    if kind=="history" then
        cols[6],cols[7],cols[8],cols[9]=r.id,field(r.boss,120),field(r.instance,120),field(r.event,64)
    else
        cols[6],cols[7],cols[8]=r.kind,tostring(r.rank or ""),field(r.spec,48)
        cols[9],cols[10]=field(r.date,48),flag(r.received)
    end
    return table.concat(cols,"\t")
end
local function decode(kind,line,owner)
    local c={}
    for s in (line.."\t"):gmatch("(.-)\t") do
        if #c==10 or not valid(s,160) then return end
        c[#c+1]=s
    end
    if not valid(c[1],96) or not ns:CanonicalName(c[1]) or not int(tonumber(c[2]),100000000)
        or not valid(c[4],48) or (c[5]~="1" and c[5]~="0") then return end
    local r={name=c[1],itemID=tonumber(c[2]),item=c[3],class=c[4],offspec=c[5]=="1",issuer=owner,shared=true}
    if kind=="history" then
        if #c~=9 or not valid(c[6],30) or not c[6]:match("^%d+%-%d+$") or not valid(c[7],120)
            or not valid(c[8],120) or not valid(c[9],64) then return end
        r.time=tonumber(c[6]:match("^%d+"))
        if not int(r.time,GetServerTime()+300) or ns:CanonicalName(r.name)~=r.name then return end
        r.id,r.boss,r.instance,r.event,r.response=c[6],c[7],c[8],empty(c[9]),""
    else
        if #c~=10 or (c[6]~="prio" and c[6]~="wishlist" and c[6]~="received")
            or (c[7]~="" and not int(tonumber(c[7]),1000000)) or not valid(c[8],48)
            or not valid(c[9],48) or (c[10]~="0" and c[10]~="1") then return end
        r.kind,r.rank,r.spec,r.date,r.received,r.note=c[6],tonumber(c[7]),c[8],c[9],c[10]=="1",""
    end
    return r
end
local function localCopy(kind)
    local store=db(kind)
    local copy=store and store.publication
    if type(copy)=="table" and copy.owner==A.name and copy.home==A:Home()
        and type(copy.data)=="string" and type(copy.audience)=="table" and int(copy.version,9999999999) then return copy end
end
function S:Published(kind)
    local copy=localCopy(kind)
    if copy and copy.data~="" then return copy.stamp end
end
function S:Rows(kind)
    local store=db(kind)
    local result={}
    if not store or not ns.Plugins:Active() or not ns.db.shareRoster or type(store.inbox)~="table" then return result end
    local a=A.account
    local senders={}
    for key,b in pairs(store.inbox) do
        if type(b)=="table" and type(b.rows)=="table" and type(b.owner)=="string" and key==b.owner:lower()
            and type(b.version)=="number" and ns.Loot:Publisher(b.owner,kind) and not a.blocked[key]
            and ns:Allows(b.home,"loot","receive") then senders[#senders+1]=b end
    end
    table.sort(senders,function(a,b)
        if a.version==b.version then return a.owner<b.owner end
        return a.version>b.version
    end)
    for _,copy in ipairs(senders) do
        for _,r in ipairs(copy.rows) do
            if type(r)=="table" and type(r.name)=="string" and not a.blocked[r.name:lower()] and int(r.itemID,100000000) then
                result[#result+1]=r
            end
        end
    end
    return result
end
function S:Publish(kind,withdraw)
    local store=db(kind)
    if not store or not ns.Loot:Can("publish") then return nil,L["Access restricted"] end
    if not self.ready then return nil,L["Loot messaging is unavailable. Try reloading the UI."] end
    local prior=localCopy(kind)
    local audience={}
    for _,guild in ipairs(ns.db.guilds) do
        if ns:Allows(guild,"loot","send") then audience[guild:lower()]=true end
    end
    local lines,bytes={},0
    if not withdraw then
        if not next(audience) then return nil,L["Enable loot sharing for a guild first."] end
        local items=kind=="history" and ns.Loot:LocalHistory() or ns.BiS:LocalRows()
        for _,r in ipairs(items) do
            if r.kind~="note" then
                local line=encode(kind,r)
                if not line or not decode(kind,line,A.name) then return nil,L["Check the names and item IDs before publishing."] end
                bytes=bytes+#line+1
                if bytes>CHUNK*MAX_PARTS or #lines>=4000 then return nil,L["This list is too large to share. Import a smaller selection."] end
                lines[#lines+1]=line
            end
        end
        if #lines==0 then return nil,L["No local entries to publish."] end
    elseif not prior or prior.data=="" then return nil,L["No local entries to publish."] end
    local stamp=GetServerTime()
    store.publication={owner=A.name,home=A:Home(),stamp=stamp,version=math.max(stamp,prior and prior.version+1 or 1),
        audience=withdraw and prior.audience or audience,data=table.concat(lines,"\n")}
    for key,task in pairs(self.out) do
        if task.kind==kind and not task.request then self.out[key]=nil end
    end
    self:Announce(kind)
    if withdraw then
        for home in pairs(prior.audience) do
            if not audience[home] then
                return true,L["Publication withdrawn locally. Disabled routes and offline players may retain copies."]
            end
        end
    end
    return true,withdraw and L["Publication withdrawn. Offline copies may remain."]
        or string.format(L["Published %d entries. Connected members will sync in the background."],#lines)
end

local function authorized(kind,name,send)
    if not db(kind) or not ns.Plugins:Active() or not ns.db.shareRoster then return end
    local peer=A:Peer(name)
    if not peer or not A:PeerCan(name,"other") then return end
    if ns.Plugins.Permitted and not ns.Plugins:Permitted(kind=="history" and "loot" or "bis",name) then return end
    if not send then
        if ns.Loot:Publisher(name,kind) and ns:Allows(peer.home,"loot","receive") then return peer end
    elseif ns.Loot:Can("publish") and ns:Allows(peer.home,"loot","send") then
        local copy=localCopy(kind)
        if copy and copy.audience[peer.home:lower()] then return copy end
    end
end
local function slot(name,kind) return codes[kind]..name:lower() end
local function enqueue(target,key,value)
    if target[key] or entries(target)<128 then target[key]=value end
end
function S:Announce(kind,only)
    if not self.running or not ns.Loot:Can("publish") or not localCopy(kind) then return end
    local function offer(name)
        if authorized(kind,name,true) then
            local k=slot(name,kind)
            if not S.out[k] or S.out[k].version~=localCopy(kind).version then enqueue(S.out,k,{name=name,kind=kind}) end
        end
    end
    if only then offer(only) else
        for _,p in pairs(A.online) do if p.ready then offer(p.name) end end
    end
end
function S:OnConnect(peer)
    if not self.running then return end
    self:Announce("history",peer.name)
    self:Announce("bis",peer.name)
end
function S:Reset()
    self.running=false
    self.out,self.incoming,self.rates={},{},{}
    self.nextOffer,self.nextClean,self.nextSend=0,0,0
    ns.Loot.previous,ns.Loot.history=nil,nil
end
function S:OnPluginChanged(id)
    if not self.running then self:Start();return end
    local kind=id=="loot" and "history" or "bis"
    for _,queue in ipairs({self.out,self.incoming}) do
        for key,job in pairs(queue) do if job.kind==kind then queue[key]=nil end end
    end
    if not db("history") and not db("bis") then self:Reset();return end
    ns.Loot:Changed()
    if db(kind) then self:Announce(kind) end
end
function S:Start()
    self:Reset()
    if not db("history") and not db("bis") then return end
    if not self.ready and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
        local ok,result=pcall(C_ChatInfo.RegisterAddonMessagePrefix,self.PREFIX)
        self.ready=ok and (result==0 or result==true)
    end
    self.running=self.ready==true
    ns.Loot:Changed()
end
-- Withdrawals prevent stale offers without occupying a publisher slot.
local function inboxFor(store)
    if type(store.inbox)~="table" then store.inbox={} end
    if type(store.withdrawn)~="table" then store.withdrawn={} end
    local a=A.account
    for key,b in pairs(store.inbox) do
        if type(b)~="table" or type(b.owner)~="string" or key~=b.owner:lower()
            or not ns.Loot:Publisher(b.owner) or a.blocked[key]
            or type(b.rows)~="table" or not next(b.rows) or not int(b.version,9999999999) then
            store.inbox[key]=nil
        end
    end
    return store.inbox,store.withdrawn
end
local function commit(job)
    if not authorized(job.kind,job.name,false) then return end
    local raw=table.concat(job.parts)
    local rows={}
    if job.total>0 then
        if #raw==0 then return end
        for line in (raw.."\n"):gmatch("([^\n]*)\n") do
            if #rows>=4000 then return end
            local r=decode(job.kind,line,job.name)
            if not r then return end
            rows[#rows+1]=r
        end
    end
    local store=db(job.kind)
    local inbox,withdrawn=inboxFor(store)
    local k=job.name:lower()
    if job.total==0 then
        if not withdrawn[k] and entries(withdrawn)>=128 then withdrawn[next(withdrawn)]=nil end
        inbox[k],withdrawn[k]=nil,job.version
    else
        if not inbox[k] and entries(inbox)>=MAX_PUBLISHERS then return end
        withdrawn[k]=nil
        inbox[k]={owner=job.name,home=job.home,version=job.version,rows=rows}
    end
    ns.Loot:Changed()
end
local function request(job,stamp)
    job.retry=stamp+8
    enqueue(S.out,"?"..slot(job.name,job.kind),{name=job.name,kind=job.kind,request=job})
end
local function secret(x) return issecretvalue and issecretvalue(x) end
function S:Receive(msg,distribution,sender)
    if not self.running or secret(msg) or secret(sender) or secret(distribution) or distribution~="WHISPER"
        or type(msg)~="string" or #msg>240 or ns.ChatGuard:IsLocked() then return end
    local name=ns:CanonicalName(sender)
    if not name or not A:Peer(name) then return end
    local cmd,network,code,v,n,body=msg:match("^([OQDR])|(%x+)|([bh])|(%d+)|(%d+)|([%w+/=]*)$")
    local kind,version,i=names[code],tonumber(v),tonumber(n)
    if not kind or network~=ns.db.network or not int(version,GetServerTime()+600)
        or not int(i+1,MAX_PARTS+1) or (cmd~="D" and body~="") then return end
    local key,stamp=slot(name,kind),GetTime()
    local rate=self.rates[key]
    if not rate or stamp>=rate.untilTime then
        if not rate and entries(self.rates)>=256 then return end
        rate={untilTime=stamp+1,n=0};self.rates[key]=rate
    end
    rate.n=rate.n+1
    if rate.n>18 then return end
    if cmd=="Q" or cmd=="R" then
        local copy=authorized(kind,name,true)
        if not copy or version~=copy.version or i<1 or (i-1)*CHUNK>=#copy.data then return end
        local single=cmd=="R"
        enqueue(self.out,single and "!"..key or key,{name=name,kind=kind,version=version,index=i,single=single})
        return
    end
    local p=authorized(kind,name,false)
    if not p then return end
    local job=self.incoming[key]
    if cmd=="O" then
        local inbox,withdrawn=inboxFor(db(kind))
        local k=name:lower()
        if (inbox[k] and inbox[k].version>=version) or (tonumber(withdrawn[k]) or 0)>=version then return end
        if job and job.version>=version then return end
        if i>0 and not job and not inbox[k] then
            local used=entries(inbox)
            for _,other in pairs(self.incoming) do
                if other.kind==kind and not inbox[other.name:lower()] then used=used+1 end
            end
            if used>=MAX_PUBLISHERS then return end
        end
        job={name=name,kind=kind,home=p.home,parts={},version=version,total=i,next=1,highest=0,at=stamp}
        self.incoming[key]=nil
        if i==0 then commit(job) else self.incoming[key]=job;request(job,stamp) end
    elseif job and job.version==version and p.home==job.home and i>=job.next and i<=job.total
        and not job.parts[i] and #body<=CHUNK/3*4 and #body%4==0 then
        local ok,part=pcall(ns.Crypto.Decode,body)
        if not ok or not part or #part==0 or (i<job.total and #part~=CHUNK) or ns.Crypto.Encode(part)~=body then return end
        job.parts[i]=part
        job.highest=math.max(job.highest,i)
        job.at=stamp
        while job.parts[job.next] do job.next=job.next+1 end
        if job.next>job.total then
            self.incoming[key]=nil
            commit(job)
        end
    end
end
local function transmit(task)
    local cmd,i,version,body="O",0,nil,""
    if task.request then
        local job=S.incoming[slot(task.name,task.kind)]
        if job~=task.request or not authorized(job.kind,job.name,false) then return end
        cmd,version,i=job.highest>job.next and "R" or "Q",job.version,job.next
    else
        local copy=authorized(task.kind,task.name,true)
        if not copy or task.version and copy.version~=task.version then return end
        version=copy.version
        if task.index then
            i=task.index
            cmd,body="D",ns.Crypto.Encode(copy.data:sub((i-1)*CHUNK+1,i*CHUNK))
        else i=math.ceil(#copy.data/CHUNK) end
        task.total=math.ceil(#copy.data/CHUNK)
    end
    local msg=table.concat({cmd,ns.db.network,codes[task.kind],version,i,body},"|")
    if #msg>240 then return end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,S.PREFIX,msg,"WHISPER",task.name)
    if not ok or (result~=0 and result~=true) then return end
    if cmd=="D" and not task.single and i<task.total then task.index=i+1;return true end
end
-- Reuse the transport ticker. One chunk per frame budget, round-robin across
-- recipients. Retry gaps without repeatedly resending completed snapshots.
function S:Tick(stamp)
    if not self.running then return end
    if stamp>=self.nextClean then
        self.nextClean=stamp+1
        for key,r in pairs(self.rates) do if stamp>=r.untilTime then self.rates[key]=nil end end
        for key,job in pairs(self.incoming) do
            if stamp-job.at>90 or not authorized(job.kind,job.name,false) then self.incoming[key]=nil
            elseif stamp-job.at>6 and stamp>=job.retry then request(job,stamp) end
        end
        if stamp>=self.nextOffer then
            self.nextOffer=stamp+60
            for kind in pairs(codes) do self:Announce(kind) end
        end
    end
    if stamp<self.nextSend or not next(self.out) then return end
    self.nextSend=stamp+.12
    local target,first
    for key in pairs(self.out) do
        if not first or key<first then first=key end
        if key>(self.cursor or "") and (not target or key<target) then target=key end
    end
    target=target or first
    self.cursor=target
    if not transmit(self.out[target]) then self.out[target]=nil end
end
