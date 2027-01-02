-- Peer-to-peer roll history. The name is always the authenticated whisper
-- sender. There is deliberately no field for another player or a roster.
local _,private=...
local ns,R=private.ns,private.R
if not R then return end
local A,L=ns.Access,ns.L
local S={PREFIX="GLMRL1"}
ns.RollSync=S
local LIMIT,MAX_ROWS,MAX_PEERS=64,2048,512
local choice={need="n",greed="g",pass="p",de="d",unknown="u",master="m"}
local action={}
for k,v in pairs(choice) do action[v]=k end
local function number(v,max)
    return type(v)=="number" and v>=1 and v<=max and v==math.floor(v)
end
local function secret(v) return issecretvalue and issecretvalue(v) end
local function plain(s,max)
    return type(s)=="string" and #s<=max and not s:find("[|%c]")
end
local function label(s,max)
    if secret(s) or type(s)~="string" then return "" end
    if s:find("|Hitem:",1,true) then s=s:match("%[([^%[%]]+)%]") or "" end
    if s:find("[|%c]") then return "" end
    if #s<=max then return s end
    while max>0 and s:byte(max+1)>=128 and s:byte(max+1)<192 do max=max-1 end
    return s:sub(1,max)
end
local function active() return R:Active() end
local function consent(kind)
    if not active() then return end
    local settings=R.db.consent
    local own=type(settings)=="table" and settings[A.name]
    local cfg=type(own)=="table" and own[kind]
    if type(cfg)=="table" and cfg.network==ns.db.network and cfg.home==A:Home()
        and type(cfg.guilds)=="table" then return cfg end
end
function S:Sharing() return consent("history")~=nil end
function S:DropSharing() return consent("drops")~=nil end
local function setting(kind,on)
    if not active() or type(on)~="boolean" then return nil,L["Access restricted"] end
    local db=R.db
    if type(db.consent)~="table" then db.consent={} end
    if type(db.consent[A.name])~="table" then db.consent[A.name]={} end
    local own=db.consent[A.name]
    if on then
        if not S.running then return nil,L["Loot messaging is unavailable. Try reloading the UI."] end
        if consent(kind) then return true end
        local guilds={}
        for _,guild in ipairs(ns.db.guilds) do
            if ns:Allows(guild,"loot","send") then guilds[guild:lower()]=true end
        end
        if not next(guilds) then return nil,L["Enable loot sharing for a guild first."] end
        own[kind]={network=ns.db.network,home=A:Home(),guilds=guilds}
    else
        own[kind]=nil
    end
    if kind=="history" then S.copy,S.due=nil,nil end
    for _,state in pairs(S.peers or {}) do
        if kind=="history" then state.offer,state.send=nil,nil else state.live=nil end
        if on and not state.subscribed then state.initial,state.hello=true,GetTime() end
    end
    if kind=="history" and on then S:Changed() end
    return true
end
function S:SetSharing(on) return setting("history",on) end
function S:SetDropSharing(on) return setting("drops",on) end
function S:Changed()
    if self.running and not self.due and self:Sharing() then self.due=GetTime()+1 end
end

local function eligible(p,direction)
    return p and active() and not p.retired and A:PeerCan(p.name,"other")
        and ns.Plugins:Permitted("rolls",p.name) and ns:Allows(p.home,"loot",direction)
end
local function canSend(p,kind)
    local cfg=consent(kind)
    return cfg and cfg.guilds[p.home:lower()]==true and eligible(p,"send")
end
local function valid(r)
    return type(r)=="table" and plain(r.uid,22) and r.uid:match("^%d+%-%d+$")
        and number(r.time,GetServerTime()+300) and number(r.itemID,100000000) and choice[r.choice]
        and (r.roll==nil or number(r.roll,100)) and type(r.won)=="boolean" and type(r.master)=="boolean"
        and (not r.master or r.won) and (r.choice~="master" or r.master)
        and plain(r.item,64) and plain(r.instance,48)
end
local function encode(r)
    local row={uid=r.uid,time=r.time,itemID=r.itemID,choice=r.choice,roll=r.roll,
        won=r.won==true,master=r.master==true,item=label(r.item,64),instance=label(r.instance,48)}
    if not valid(row) then return end
    return table.concat({row.uid,row.time,row.itemID,choice[row.choice],row.roll or 0,
        row.won and 1 or 0,row.master and 1 or 0,row.item,row.instance},"|")
end
local function decode(body,name)
    local uid,time,id,code,roll,won,master,item,zone=body:match(
        "^(%d+%-%d+)|(%d+)|(%d+)|([a-z])|(%d+)|([01])|([01])|([^|]*)|([^|]*)$")
    if not uid then return end
    local row={name=name,shared=true,uid=uid,time=tonumber(time),itemID=tonumber(id),choice=action[code],
        roll=roll~="0" and tonumber(roll) or nil,won=won=="1",master=master=="1",item=item,instance=zone}
    if valid(row) then return row end
end
local function newer(a,b)
    if a.time~=b.time then return a.time>b.time end
    local x,y=tonumber(a.uid:match("%-(%d+)$")),tonumber(b.uid:match("%-(%d+)$"))
    if x~=y then return x>y end
    return a.uid>b.uid
end
-- An incremental update contains the changed rows plus a count of retained
-- rows. Keep full snapshots for new players, gaps and changes to ordering.
local function build()
    S.due=nil
    if not S:Sharing() then return end
    local rows,seen={},{}
    for _,r in ipairs(R:LocalRows()) do
        if r.name==A.name and not r.shared and not seen[r.uid] then
            local line=encode(r)
            if line then
                rows[#rows+1]={line=line,time=r.time,uid=r.uid}
                seen[r.uid]=true
                if #rows==LIMIT then break end
            end
        end
    end
    table.sort(rows,newer)
    local previous=S.copy
    local n=0
    if previous then
        while rows[n+1] and previous.rows[n+1] and rows[n+1].line==previous.rows[n+1].line do n=n+1 end
        if n==#rows and n==#previous.rows then return end
    end
    local last=R.db.serialSync
    local revision=math.max(GetServerTime(),number(last,1e12-1) and last+1 or 1)
    R.db.serialSync=revision
    local copy={rows=rows,revision=revision}
    if previous and #rows>1 then
        -- Reuse the largest exact suffix of the new list found at the start
        -- of the old one. This includes eviction at the 64-result limit.
        for i=2,#rows do
            if previous.rows[1] and rows[i].line==previous.rows[1].line then
                local j=i
                while j<=#rows and previous.rows[j-i+1] and rows[j].line==previous.rows[j-i+1].line do j=j+1 end
                if j>#rows then copy.base,copy.delta=previous.revision,i-1 end
                break
            end
        end
    end
    S.copy=copy
    for _,state in pairs(S.peers) do if state.subscribed then state.offer=true end end
end

local function inbox()
    if type(R.db.rollInbox)~="table" then R.db.rollInbox={} end
    return R.db.rollInbox
end
local function prune(loading)
    local all,order,total=inbox(),{},0
    for key,v in pairs(all) do
        if type(v)=="table" and type(v.rows)=="table" and #v.rows>0 and #v.rows<=LIMIT
            and v.network==ns.db.network and type(v.name)=="string" and v.name:lower()==key
            and type(v.home)=="string" and type(v.main)=="string" and number(v.revision,1e12)
            and number(v.at,1e12) then
            if loading then
                -- Validate SavedVariables once, before exposing them to the
                -- journal. New rows already passed the same checks on receipt.
                for i=1,#v.rows do
                    local r=v.rows[i]
                    if not valid(r) or r.name~=v.name then all[key]=nil;break end
                end
            end
            if all[key] then total=total+#v.rows;order[#order+1]=v end
        else all[key]=nil end
    end
    if total<=MAX_ROWS and #order<=MAX_PEERS then return end
    -- Retain a baseline for every recent publisher. Evicting whole
    -- histories would request the same records again on every heartbeat.
    table.sort(order,function(a,b) return a.at>b.at end)
    local cap=math.floor(MAX_ROWS/math.min(#order,MAX_PEERS))
    for i,v in ipairs(order) do
        if i>MAX_PEERS then all[v.name:lower()]=nil
        elseif #v.rows>cap then
            for j=#v.rows,cap+1,-1 do v.rows[j]=nil end
        end
    end
end
function S:Rows()
    local rows={}
    if not active() or not ns.db.shareRoster then return rows end
    local a=A.account
    for key,v in pairs(inbox()) do
        local known=a.known[key]
        if known and known.main==v.main and known.role~="guest" and not a.blocked[key] and not a.blocked[v.main:lower()]
            and ns.Plugins:Permitted("rolls",v.name) and ns:Allows(v.home,"loot","receive") then
            for _,r in ipairs(v.rows) do rows[#rows+1]=r end
        end
    end
    table.sort(rows,newer)
    return rows
end
local function commit(state,p)
    local job=state.job
    state.job=nil
    local all,key=inbox(),p.name:lower()
    local old=all[key]
    if job.delta then
        if not old or old.revision~=job.base or old.main~=p.main or old.home~=p.home then return end
        -- A busy network may have kept only the head of this baseline.
        -- Reuse that head instead of fetching 64 rows for every new drop.
        for i=1,math.min(#old.rows,job.size-job.total) do
            local r=old.rows[i]
            if not valid(r) or r.name~=p.name then return end
            job.rows[#job.rows+1]=r
        end
    end
    local seen={}
    for i,r in ipairs(job.rows) do
        if seen[r.uid] or i>1 and not newer(job.rows[i-1],r) then return end
        seen[r.uid]=true
    end
    all[key]={name=p.name,main=p.main,home=p.home,network=ns.db.network,at=GetServerTime(),
        rows=job.rows,revision=job.revision}
    prune()
    R:HistoryChanged()
end

function S:OnConnect(p)
    if not self.running or not p or not p.session then return end
    self.peers[p.name:lower()]={name=p.name,session=p.session,hello=GetTime()+1,initial=true}
end
function S:Reset()
    self.running,self.peers,self.seen=false,{},{}
    self.copy,self.due,self.cursor,self.maintenance=nil,nil,nil,0
end
function S:Start()
    self:Reset()
    if not active() then return end
    prune(true)
    if not self.ready and C_ChatInfo and C_ChatInfo.SendAddonMessage then
        local ok,value=pcall(C_ChatInfo.RegisterAddonMessagePrefix,self.PREFIX)
        self.ready=ok and (value==0 or value==true)
    end
    if not self.ready then return end
    self.running=true
    self:Changed()
    for _,p in pairs(A.online) do if p.ready then self:OnConnect(p) end end
end

-- Master-loot notices are live only. Never include a proposed recipient,
-- a master-loot assignment, free text, an item link or a callable action.
local function raid()
    local ok,inRaid=pcall(IsInRaid)
    return ok and not secret(inRaid) and inRaid==true
end
local function member(name)
    if not raid() then return end
    for _,other in ipairs(R:Members()) do if other==name then return true end end
end
local function dropKey(key)
    return plain(key,48) and key:match("^[%w_.:%-]+$")
end
function R:SendDrop(drop)
    if not S.running or not S:DropSharing() or not raid() or not self:IsMaster(A.name)
        or not drop.master or not dropKey(drop.key) or not number(drop.itemID,100000000) then return end
    local item=label(drop.item,80)
    if item=="" then return end
    local stamp=GetTime()
    local data=table.concat({GetServerTime(),drop.key,drop.itemID,number(drop.quality,8) and drop.quality or 0,
        number(drop.icon,2147483647) and drop.icon or 0,item},"|")
    for _,other in ipairs(self:Members()) do
        local state,p=S.peers[other:lower()],A:Peer(other)
        if state and p and p.session==state.session and canSend(p,"drops") then
            state.live=state.live or {}
            if #state.live<16 then state.live[#state.live+1]={expires=stamp+30,data=data} end
        end
    end
end
local function receiveDrop(body,p,stamp)
    local at,key,id,q,icon,item=body:match("^(%d+)|([^|]+)|(%d+)|(%d+)|(%d+)|([^|]+)$")
    if not at or not dropKey(key) or not number(tonumber(id),100000000) or not plain(item,80)
        or not number(tonumber(q)+1,9) or not number(tonumber(icon)+1,2147483648)
        or math.abs(GetServerTime()-tonumber(at))>35 then return end
    local token=p.session..":"..key
    if S.seen[token] or not member(p.name) or not R:IsMaster(p.name) then return end
    local count=0
    for _ in pairs(S.seen) do count=count+1 end
    if count>=128 then return end
    S.seen[token]=stamp+75
    R:RemoteDrop({key=key,itemID=tonumber(id),item=item,quality=tonumber(q),master=true,
        icon=tonumber(icon)>0 and tonumber(icon) or nil},p.name)
end

-- H subscribes to this peer. O offers a revision. Q requests rows starting
-- at the first missing index. D and U transfer full and incremental lists.
local function offer(state,p,body,stamp)
    local revision,size=body:match("^(%d+)|(%d+)$")
    revision,size=tonumber(revision),tonumber(size)
    if not number(revision,GetServerTime()+600) or not number(size,LIMIT) then return end
    local old=inbox()[p.name:lower()]
    if old and (old.main~=p.main or old.home~=p.home) then old=nil end
    if old and old.revision>=revision or state.job and state.job.revision>=revision then return end
    state.job={revision=revision,size=size,base=old and old.revision or 0,rows={},next=1,request=true,at=stamp}
end
local function request(state,body)
    local revision,base,index=body:match("^(%d+)|(%d+)|(%d+)$")
    revision,base,index=tonumber(revision),tonumber(base),tonumber(index)
    local copy=S.copy
    if not copy or not revision then return end
    if copy.revision~=revision then state.offer=true;return end
    local mode=base==copy.base and "U" or "D"
    local total=mode=="U" and copy.delta or #copy.rows
    if not number(index,total) then return end
    state.send={copy=copy,index=index,mode=mode,total=total}
end
local function receiveRow(state,p,body,delta,stamp)
    local job=state.job
    if not job then return end
    local rev,total,i,line=body:match("^(%d+)|(%d+)|(%d+)|(.+)$")
    total,i=tonumber(total),tonumber(i)
    if tonumber(rev)~=job.revision or not number(total,job.size) or not number(i,total)
        or job.rows[i] or (job.total and total~=job.total)
        or delta~=(total<job.size) or (delta and job.base==0) then return end
    local r=decode(line,p.name)
    if not r then return end
    job.delta,job.total,job.at,job.rows[i],job.attempts=delta,total,stamp,r,0
    while job.rows[job.next] do job.next=job.next+1 end
    if job.next>total then commit(state,p) end
end
function S:Receive(msg,distribution,sender)
    if not self.running or secret(msg) or secret(distribution) or secret(sender) or distribution~="WHISPER"
        or type(msg)~="string" or #msg>240 or type(sender)~="string" or ns.ChatGuard:IsLocked() then return end
    local cmd,network,session,body=msg:match("^([HOQDUM])|(%x+)|(%x+)|(.*)$")
    if not cmd or network~=ns.db.network then return end
    local p=A:Peer(ns:CanonicalName(sender))
    if not p or p.session~=session then return end
    local state=self.peers[p.name:lower()]
    if not state or state.session~=session then return end
    local stamp=GetTime()
    if stamp>=(state.untilTime or 0) then state.untilTime,state.rate=stamp+1,0 end
    state.rate=state.rate+1
    if state.rate>16 then return end
    if cmd=="H" then
        if (body=="" or body=="?") and eligible(p,"send") then state.subscribed,state.offer=stamp+150,true end
        -- New or re-enabled publishers need to know about subscribers
        -- immediately instead of waiting for their next periodic hello.
        if (body=="?" or body=="!") and eligible(p,"receive") then
            state.hello=math.min(state.hello,math.max(stamp,state.replyAfter or 0))
            if stamp>=(state.replyAfter or 0) then state.replyAfter=stamp+10 end
        end
    elseif cmd=="Q" then
        if state.subscribed and state.subscribed>stamp and canSend(p,"history") then request(state,body) end
    elseif eligible(p,"receive") then
        if cmd=="O" then offer(state,p,body,stamp)
        elseif cmd=="M" then receiveDrop(body,p,stamp)
        else receiveRow(state,p,body,cmd=="U",stamp) end
    end
end

local function send(state,cmd,body,stamp)
    local data=table.concat({cmd,ns.db.network,A.session,body},"|")
    if #data>240 then return end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,S.PREFIX,data,"WHISPER",state.name)
    if ok and (result==0 or result==true) then state.failures=nil;return true end
    state.failures=math.min(5,(state.failures or 0)+1)
    state.retry=stamp+state.failures
end
local function transmit(state,p,stamp)
    if state.retry and stamp<state.retry then return end
    local subscribed=state.subscribed and state.subscribed>stamp
    if state.live and subscribed then
        local live=state.live
        while live[1] and live[1].expires<stamp do table.remove(live,1) end
        if not live[1] or not canSend(p,"drops") or not member(p.name) or not R:IsMaster(A.name) then
            state.live=nil
        else
            if send(state,"M",live[1].data,stamp) then table.remove(live,1) end
            return true
        end
    end
    if stamp>=state.hello then
        state.hello=stamp+60
        local body
        if eligible(p,"receive") then
            body=state.initial and not subscribed and "?" or ""
        elseif state.initial and not subscribed and (canSend(p,"history") or canSend(p,"drops")) then
            body="!" -- Ask if this peer listens, without subscribing to incoming results.
        end
        if body then
            if send(state,"H",body,stamp) then state.initial=nil else state.hello=stamp+1 end
            return true
        end
    end
    local job=state.job
    if job and job.request then
        if not eligible(p,"receive") then state.job=nil;return end
        if send(state,"Q",table.concat({job.revision,job.base,job.next},"|"),stamp) then
            job.request,job.at=nil,stamp
            job.attempts=(job.attempts or 0)+1
        end
        return true
    end
    if not subscribed or not (state.send or state.offer) then return end
    if not canSend(p,"history") then state.send,state.offer=nil,nil;return end
    local tx=state.send
    if tx then
        local line=tx.copy.rows[tx.index].line
        if send(state,tx.mode,table.concat({tx.copy.revision,tx.total,tx.index,line},"|"),stamp) then
            tx.index=tx.index+1
            if tx.index>tx.total then state.send=nil end
        end
        return true
    end
    local copy=S.copy
    if not copy or #copy.rows==0 then state.offer=nil;return end
    if send(state,"O",copy.revision.."|"..#copy.rows,stamp) then state.offer=nil end
    return true
end

-- One whisper per transport tick, rotating across recipients. Keep one
-- pending snapshot per direction per peer, never an unbounded row queue.
function S:Tick(stamp)
    if not self.running or not active() or ns.ChatGuard:IsLocked() then return end
    if self.due and stamp>=self.due then build() end
    if stamp>=self.maintenance then
        self.maintenance=stamp+1
        for token,expiry in pairs(self.seen) do if stamp>=expiry then self.seen[token]=nil end end
        for key,state in pairs(self.peers) do
            local p=A:Peer(state.name)
            if state.live and (not state.live[1] or state.live[#state.live].expires<stamp) then state.live=nil end
            if state.subscribed and state.subscribed<=stamp then state.subscribed,state.send,state.offer=nil,nil,nil end
            if not p or p.session~=state.session then self.peers[key]=nil
            elseif state.job then
                local job=state.job
                if not eligible(p,"receive") or stamp-job.at>=45 then state.job=nil
                elseif stamp-job.at>=10 then
                    if (job.attempts or 0)>=3 then state.job=nil else job.request=true end
                end
            end
        end
    end
    local cursor=self.cursor
    if cursor and not self.peers[cursor] then cursor=nil end
    local start=next(self.peers,cursor) or next(self.peers)
    if not start then return end
    local key=start
    repeat
        local state=self.peers[key]
        if stamp>=state.hello or state.job and state.job.request or state.send or state.live or state.offer then
            local p=A:Peer(state.name)
            if p and p.session==state.session and transmit(state,p,stamp) then self.cursor=key;return end
        end
        key=next(self.peers,key) or next(self.peers)
    until key==start
end
