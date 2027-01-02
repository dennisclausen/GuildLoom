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
-- Consent is bound to the publishing main, network and home guild. A new
-- route in Sharing never extends an earlier confirmation.
local function recipients(limit)
    local audience={}
    for _,guild in ipairs(ns.db.guilds) do
        local key=guild:lower()
        if (not limit or limit[key]==true) and ns:Allows(guild,"loot","send") then audience[key]=true end
    end
    return audience
end
local function configuration()
    local store=db("history")
    local cfg=store and store.autoHistory
    if type(cfg)=="table" and ns.Plugins:Active() and cfg.network==ns.db.network
        and cfg.owner==A.account.main and type(cfg.home)=="string" and type(cfg.audience)=="table" then return cfg end
end
-- Alts write to the same local history and must see the import warning,
-- even though only the confirmed main can ever publish those records.
function S:AutoConfigured() return configuration()~=nil end
local function consent()
    local cfg=configuration()
    if cfg and cfg.owner==A.name and cfg.home==A:Home() then return cfg end
end
function S:AutoHistory() return consent()~=nil end
function S:HistoryChanged()
    if self.running and not self.autoDue and consent() then
        self.autoDue,self.autoNotice=GetTime()+2,nil
    end
end
function S:SetAutoHistory(enabled)
    local store=db("history")
    if not store or type(enabled)~="boolean" or not ns.Plugins:Active() or A.name~=A.account.main then
        return nil,L["Access restricted"]
    end
    if not enabled then
        store.autoHistory,self.autoDue,self.autoNotice,self.autoLines=nil,nil,nil,nil
        return true,L["Automatic sync stopped. The last publication remains shared."]
    end
    if not ns.Loot:Publisher(nil,"history") then return nil,L["Access restricted"] end
    if not self.running then return nil,L["Loot messaging is unavailable. Try reloading the UI."] end
    local audience=recipients()
    if not next(audience) then return nil,L["Enable loot sharing for a guild first."] end
    if not consent() then
        store.autoHistory={owner=A.name,home=A:Home(),network=ns.db.network,audience=audience}
    end
    self:HistoryChanged()
    return true,L["Automatic history sync enabled."]
end
function S:AutoStatus()
    local cfg=consent()
    if not cfg then return L["Disabled"] end
    local count=entries(recipients(cfg.audience))
    if not self.running or not ns.Loot:Publisher(nil,"history") or count==0 then return L["Sync paused"] end
    if self.autoDue then return L["Sync pending"] end
    if self.autoNotice then return self.autoNotice end
    return count==1 and L["Auto-sync · 1 guild"] or string.format(L["Auto-sync · %d guilds"],count)
end
-- New awards sort first. Reuse an exact run of old rows, including when
-- reaching the history cap evicts the oldest rows. Other edits fall back
-- to a complete snapshot. Only the most recent delta is kept in memory.
local function historyDelta(prior,lines,data)
    if not prior or prior.data=="" or #data<=CHUNK then return end
    local first=prior.data:match("^[^\n]+")
    for i=2,#lines do
        if lines[i]==first then
            local tail=table.concat(lines,"\n",i)
            if prior.data:sub(1,#tail)==tail and (#prior.data==#tail or prior.data:sub(#tail+1,#tail+1)=="\n") then
                local patch=(#lines-i+1).."\n"..table.concat(lines,"\n",1,i-1)
                if math.ceil(#patch/CHUNK)<math.ceil(#data/CHUNK) then return {base=prior.version,data=patch} end
            end
            return
        end
    end
end
local function publish(self,kind,withdraw,auto)
    local store=db(kind)
    if not store or not ns.Loot:Publisher(nil,kind) then return nil,L["Access restricted"] end
    if not self.running then return nil,L["Loot messaging is unavailable. Try reloading the UI."] end
    local prior=localCopy(kind)
    local audience=recipients(auto and auto.audience)
    local lines,bytes={},0
    if not withdraw then
        if not next(audience) then return nil,L["Enable loot sharing for a guild first."] end
        local items=kind=="history" and ns.Loot:LocalHistory() or ns.BiS:LocalRows()
        -- Record stores immutable copies. Avoid serializing and parsing a
        -- thousand unchanged rows on every drop. Evicted rows can be GC'd.
        if auto and not self.autoLines then self.autoLines=setmetatable({},{__mode="k"}) end
        for _,r in ipairs(items) do
            if r.kind~="note" then
                local line=auto and self.autoLines[r]
                if not line then
                    line=encode(kind,r)
                    if not line or not decode(kind,line,A.name) then return nil,L["Check the names and item IDs before publishing."] end
                    if auto then self.autoLines[r]=line end
                end
                bytes=bytes+#line+(#lines>0 and 1 or 0)
                if bytes>CHUNK*MAX_PARTS or #lines>=4000 then
                    -- Auto history is newest first. Never block all future
                    -- drops just because old item labels fill the wire cap.
                    if auto and #lines>0 then
                        self.autoNotice=string.format(L["Auto-sync · newest %d of %d"],#lines,#items)
                        break
                    end
                    return nil,L["This list is too large to share. Import a smaller selection."]
                end
                lines[#lines+1]=line
            end
        end
        if #lines==0 then
            if auto then return true end -- armed before the first drop
            return nil,L["No local entries to publish."]
        end
    elseif not prior or prior.data=="" then return nil,L["No local entries to publish."] end
    local data=table.concat(lines,"\n")
    if auto and prior and prior.data==data and entries(audience)==entries(prior.audience) then
        local unchanged=true
        for key in pairs(audience) do if not prior.audience[key] then unchanged=false;break end end
        if unchanged then return true end
    end
    local stamp=GetServerTime()
    store.publication={owner=A.name,home=A:Home(),stamp=stamp,version=math.max(stamp,prior and prior.version+1 or 1),
        audience=withdraw and prior.audience or audience,data=data}
    if kind=="history" then
        self.delta=auto and historyDelta(prior,lines,data) or nil
        if withdraw then self:SetAutoHistory(false) end
    end
    for key,task in pairs(self.out) do
        if task.kind==kind and not task.request and not (auto and task.index) then self.out[key]=nil end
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
function S:Publish(kind,withdraw)
    return publish(self,kind,withdraw)
end
local function syncHistory(self,stamp)
    local cfg=consent()
    if not cfg then self.autoDue=nil;return end
    if not ns.Loot:Publisher(nil,"history") or not next(recipients(cfg.audience)) then
        self.autoDue=stamp+5
        return
    end
    self.autoDue=nil
    local ok,message=publish(self,"history",false,cfg)
    if not ok then self.autoNotice=message end
    if ns.LootUI and ns.LootUI.window and ns.LootUI.window:IsShown() then ns:DataChanged() end
end

local function authorized(kind,name,send)
    if not db(kind) or not ns.Plugins:Active() or not ns.db.shareRoster then return end
    local peer=A:Peer(name)
    if not peer or not A:PeerCan(name,"other") then return end
    if ns.Plugins.Permitted and not ns.Plugins:Permitted(kind=="history" and "loot" or "bis",name) then return end
    if not send then
        if ns.Loot:Publisher(name,kind) and ns:Allows(peer.home,"loot","receive") then return peer end
    elseif ns.Loot:Publisher(nil,kind) and ns:Allows(peer.home,"loot","send") then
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
            -- On connect the reciprocal handshake is still in the access
            -- queue. Give it a turn before the first private offer.
            if not S.out[k] then enqueue(S.out,k,{name=name,kind=kind,retry=only and GetTime()+1 or nil}) end
        end
    end
    if only then offer(only) else
        for _,p in pairs(A.online) do if p.ready then offer(p.name) end end
    end
end
function S:OnConnect(peer)
    if not self.running then return end
    for kind in pairs(codes) do
        local k=slot(peer.name,kind)
        self.out[k],self.out["!"..k],self.out["?"..k],self.incoming[k]=nil,nil,nil,nil
        self:Announce(kind,peer.name)
    end
end
function S:Reset()
    self.running=false
    self.autoDue,self.autoNotice,self.autoLines,self.delta=nil,nil,nil,nil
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
    if kind=="history" then
        self.autoDue,self.autoNotice,self.autoLines,self.delta=nil,nil,nil,nil
        self:HistoryChanged()
    end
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
    self:HistoryChanged()
    ns.Loot:Changed()
end
-- Withdrawals prevent stale offers without occupying a publisher slot.
local function inboxFor(kind)
    local store=db(kind)
    if type(store.inbox)~="table" then store.inbox={} end
    if type(store.withdrawn)~="table" then store.withdrawn={} end
    local a=A.account
    for key,b in pairs(store.inbox) do
        if type(b)~="table" or type(b.owner)~="string" or key~=b.owner:lower()
            or not ns.Loot:Publisher(b.owner,kind) or a.blocked[key]
            or type(b.rows)~="table" or not next(b.rows) or not int(b.version,9999999999) then
            store.inbox[key]=nil
        end
    end
    return store.inbox,store.withdrawn
end
local function commit(job)
    if not authorized(job.kind,job.name,false) then return end
    local raw=table.concat(job.parts)
    local inbox,withdrawn=inboxFor(job.kind)
    local k=job.name:lower()
    local keep,base
    if job.patch then
        base=inbox[k]
        keep,raw=raw:match("^(%d+)\n(.+)$")
        keep=tonumber(keep)
        if not base or base.version~=job.base or base.home~=job.home or not int(keep,#base.rows) then return end
    end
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
    if keep then
        if #rows+keep>1000 then return end
        local last,nextRow=rows[#rows],base.rows[1]
        if type(nextRow)~="table" or not int(nextRow.time,GetServerTime()+300) or type(nextRow.id)~="string"
            or last.time<nextRow.time or (last.time==nextRow.time and last.id<=nextRow.id) then return end
        for i=1,keep do rows[#rows+1]=base.rows[i] end
    end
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
    local cmd,network,code,v,n,body=msg:match("^([OQDRPU])|(%x+)|([bh])|(%d+)|(%d+)|([%w+/=]*)$")
    local kind,version,i=names[code],tonumber(v),tonumber(n)
    if not kind or network~=ns.db.network or not int(version,GetServerTime()+600)
        or not int(i+1,MAX_PARTS+1) then return end
    if cmd=="P" or cmd=="U" then
        if kind~="history" or (cmd=="P" and (not body:match("^%d+$") or not int(tonumber(body),version-1))) then return end
    elseif cmd~="D" and body~="" then return end
    local key,stamp=slot(name,kind),GetTime()
    local rate=self.rates[key]
    if not rate or stamp>=rate.untilTime then
        if not rate and entries(self.rates)>=256 then return end
        rate={untilTime=stamp+1,n=0};self.rates[key]=rate
    end
    rate.n=rate.n+1
    if rate.n>18 then return end
    if cmd=="Q" or cmd=="R" or cmd=="P" then
        local copy=authorized(kind,name,true)
        if not copy then return end
        if version~=copy.version then
            if version<copy.version then self:Announce(kind,name) end
            return
        end
        local patch=cmd=="P" and self.delta and self.delta.base==tonumber(body)
        local data=patch and self.delta.data or copy.data
        if i<1 or (i-1)*CHUNK>=#data then return end
        local single=cmd=="R"
        enqueue(self.out,single and "!"..key or key,{name=name,kind=kind,version=version,index=i,single=single,
            data=data,patch=patch,home=A:Peer(name).home})
        return
    end
    local p=authorized(kind,name,false)
    if not p then return end
    local job=self.incoming[key]
    if cmd=="O" then
        local inbox,withdrawn=inboxFor(kind)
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
        -- P asks for a delta against a known baseline. Old clients ignore
        -- P, so fall back to their original Q/D transfer on the first retry.
        if kind=="history" and i>1 and inbox[k] and inbox[k].home==p.home then job.base=inbox[k].version end
        self.incoming[key]=nil
        if i==0 then commit(job) else self.incoming[key]=job;request(job,stamp) end
    elseif job and job.version==version and p.home==job.home and i>=job.next and i<=job.total
        and not job.parts[i] then
        local total=job.total
        if cmd=="U" then
            total=tonumber(body:match("^(%d%d%d%d)"))
            if not job.base or not int(total,job.total) or i>total or (job.patch and job.total~=total) then return end
            body=body:sub(5)
        elseif job.patch then return end
        if #body>CHUNK/3*4 or #body%4~=0 then return end
        local ok,part=pcall(ns.Crypto.Decode,body)
        if not ok or not part or #part==0 or (i<total and #part~=CHUNK) or ns.Crypto.Encode(part)~=body then return end
        if cmd=="U" then job.patch,job.total=true,total else job.base=nil end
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
local function transmit(task,stamp)
    local cmd,i,version,body="O",0,nil,""
    if task.request then
        local job=S.incoming[slot(task.name,task.kind)]
        if job~=task.request or not authorized(job.kind,job.name,false) then return end
        cmd,version,i=job.highest>job.next and "R" or "Q",job.version,job.next
        if job.base then cmd,body="P",job.base end
    else
        local copy=authorized(task.kind,task.name,true)
        if not copy or (task.home and task.home~=A:Peer(task.name).home) then return end
        version=copy.version
        if task.index then
            -- Let a late joiner finish their snapshot even during a raid.
            -- A manual change, withdrawal or plugin reset cancels the job.
            i,version,task.total=task.index,task.version,math.ceil(#task.data/CHUNK)
            cmd,body="D",ns.Crypto.Encode(task.data:sub((i-1)*CHUNK+1,i*CHUNK))
            if task.patch then cmd,body="U",string.format("%04d",task.total)..body end
        else i=math.ceil(#copy.data/CHUNK) end
    end
    local msg=table.concat({cmd,ns.db.network,codes[task.kind],version,i,body},"|")
    if #msg>240 then return end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,S.PREFIX,msg,"WHISPER",task.name)
    if not ok or (result~=0 and result~=true) then
        task.failures=(task.failures or 0)+1
        if task.failures<=3 then task.retry=stamp+task.failures;return true end
        return
    end
    task.failures,task.retry=nil,nil
    if task.index and not task.single then
        if i<task.total then task.index=i+1;return true end
        local current=localCopy(task.kind)
        if current and current.version~=version then
            task.version,task.index,task.data,task.patch,task.home=nil,nil,nil,nil,nil
            return true
        end
    end
end
-- Reuse the transport ticker. One chunk per frame budget, round-robin across
-- recipients. Retry gaps without repeatedly resending completed snapshots.
function S:Tick(stamp)
    if not self.running then return end
    if self.autoDue and stamp>=self.autoDue then syncHistory(self,stamp) end
    if stamp>=self.nextClean then
        self.nextClean=stamp+1
        for key,r in pairs(self.rates) do if stamp>=r.untilTime then self.rates[key]=nil end end
        for key,job in pairs(self.incoming) do
            if stamp-job.at>90 or not authorized(job.kind,job.name,false) then self.incoming[key]=nil
            elseif stamp-job.at>6 and stamp>=job.retry then
                if not job.patch then job.base=nil end
                request(job,stamp)
            end
        end
        if stamp>=self.nextOffer then
            self.nextOffer=stamp+60
            for kind in pairs(codes) do self:Announce(kind) end
        end
    end
    if stamp<self.nextSend or not next(self.out) then return end
    self.nextSend=stamp+.12
    local target,first
    for key,task in pairs(self.out) do
        if not task.retry or stamp>=task.retry then
            if not first or key<first then first=key end
            if key>(self.cursor or "") and (not target or key<target) then target=key end
        end
    end
    target=target or first
    if not target then return end
    self.cursor=target
    if not transmit(self.out[target],stamp) then self.out[target]=nil end
end
