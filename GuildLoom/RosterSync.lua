local ADDON, ns = ...
local L = ns.L
-- D = guild, revision, base ("0" for full), observation time, part, total, data.
-- Q = guild, intended responder. No delta is applied to an unknown baseline.
local S = {}
ns.RosterSync = S

function S:Reset()
    self.sent, self.pending, self.cooldown, self.received = {}, {}, {}, {}
end
S:Reset()

function S:Expire(stamp)
    for k,v in pairs(self.sent) do if stamp-v.full >= 120 then self.sent[k]=nil end end
    for k,v in pairs(self.pending) do if stamp-v.started >= 150 then self.pending[k]=nil end end
    for k,v in pairs(self.cooldown) do if stamp-v >= 15 then self.cooldown[k]=nil end end
    for _,sources in pairs(self.received) do
        for name,s in pairs(sources) do if stamp-s.time>=ns.Model.TTL then sources[name]=nil end end
    end
end

function S:Compatible(version)
    local major,minor = tostring(version):match("^(%d+)%.(%d+)%.")
    return major and (tonumber(major)>0 or tonumber(minor)>=3)
end

function S:WithoutZones(rows)
    local result={}
    for i,r in ipairs(rows) do
        result[i]={name=r.name,level=r.level,class=r.class,status=r.status,zone="",officer=r.officer}
    end
    return result
end

local function quote(s)
    return (s:gsub("[%%~;]",function(c) return string.format("%%%02X",c:byte()) end))
end
local function unquote(s)
    if s:gsub("%%%x%x",""):find("%%") then return nil end
    return (s:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end))
end
local function same(a,b)
    return a and b and a.name==b.name and a.level==b.level and a.class==b.class and a.zone==b.zone
        and a.status==b.status and a.officer==b.officer
end
function S:Changed(old,rows)
    if not old or #old~=#rows then return true end
    for i,r in ipairs(rows) do if not same(old[i],r) then return true end end
    return false
end

local status={ ONLINE="O", AFK="A", DND="D" }
local states={ O="ONLINE", A="AFK", D="DND" }
local function wireName(name,realm)
    -- Older GL4 parsers already canonicalize unqualified character names.
    -- Keep ambiguous names and explicit foreign realms intact.
    if realm then
        local short,suffix=name:match("^([^-]+)%-(.+)$")
        if suffix==realm then return quote(short) end
    end
    return quote(name)
end
local function serialize(rows,previous,officerFlags,realm)
    local parts,zones,current={}, {}, {}
    local zoneCount=0
    for _,r in ipairs(rows) do
        local key=r.name:lower()
        -- Remember the actual row sent on this route. When a peer advertises
        -- support after the first snapshot, only changed flags need a delta.
        if not officerFlags and r.officer then
            current[key]={name=r.name,level=r.level,class=r.class,zone=r.zone,status=r.status,officer=false}
        else current[key]=r end
        if not same(previous[key],current[key]) then
            if not zones[r.zone] then
                zoneCount=zoneCount+1
                zones[r.zone]=zoneCount
                parts[#parts+1]="Z"..quote(r.zone)
            end
            local flag=status[r.status]
            if officerFlags and r.officer then flag=flag.."!" end
            parts[#parts+1]=table.concat({"+"..wireName(r.name,realm),r.level,r.class,zones[r.zone],flag},";")
        end
    end
    for key,r in pairs(previous) do
        if not current[key] then parts[#parts+1]="-"..wireName(r.name,realm) end
    end
    return table.concat(parts,"~"),current
end

local function parse(data,previous,allowZone,allowOfficers)
    local zones,byName,changed={},{},{}
    for _,r in ipairs(previous) do byName[r.name:lower()]=r end
    if data~="" then
        for token in (data.."~"):gmatch("(.-)~") do
            local kind,value=token:sub(1,1),token:sub(2)
            if kind=="Z" then
                local zone=unquote(value)
                if not zone or #zones>=1000 or #zone>160 or zone:find("[%c|]") then return end
                zones[#zones+1]=allowZone and zone or ""
            elseif kind=="+" or kind=="-" then
                local name,level,class,index,flag,officer
                if kind=="+" then
                    name,level,class,index,flag,officer=value:match("^([^;]+);(%d+);([A-Z]+);(%d+);([OAD])(!?)$")
                    index=tonumber(index)
                    if not index or not zones[index] then return end
                else name=value end
                name=ns:CanonicalName(unquote(name))
                if not name or changed[name:lower()] then return end
                local key=name:lower()
                changed[key]=true
                if kind=="-" then
                    if not byName[key] then return end
                    byName[key]=nil
                else
                    byName[key]={name=name,level=tonumber(level),class=class,status=states[flag],zone=zones[index],
                        officer=allowOfficers and officer=="!"}
                end
            else return end
        end
    end
    local result={}
    for _,r in pairs(byName) do result[#result+1]=r end
    return result
end

local function packets(guild,id,base,generated,data)
    local function encode(i,n,chunk)
        return ns.Protocol.Encode(ns.db.network,"D",{guild,id,base,generated,i,n,chunk})
    end
    local header=encode(1500,1500,"")
    if not header then return end
    local capacity=math.min(160,ns.Protocol.MAX_PACKET-#header)
    if capacity<8 then return end
    local chunks,offset={},1
    repeat
        local last=math.min(#data,offset+capacity-1)
        -- The outer envelope escapes percent signs. Split only between UTF-8 characters.
        while last>=offset do
            local byte=data:byte(last+1)
            if (not byte or byte<128 or byte>=192) and encode(1500,1500,data:sub(offset,last)) then break end
            last=last-1
        end
        if (last<offset and #data>0) or #chunks>=1500 then return end
        chunks[#chunks+1]=data:sub(offset,last)
        offset=last+1
    until offset>#data
    for i,chunk in ipairs(chunks) do chunks[i]=encode(i,#chunks,chunk) end
    return chunks
end

local function route(guild,target)
    return guild.."\031"..(target or "GUILD")
end

function S:DiscardSent(guild,target)
    if guild then self.sent[route(guild,target)]=nil end
end

function S:Forget(name)
    for _,guild in ipairs(ns.db.guilds) do
        self.sent[route(guild,name)]=nil
        local sources=self.received[guild]
        if sources then sources[name]=nil end
    end
    for k,item in pairs(self.pending) do if item.sender==name then self.pending[k]=nil end end
end

function S:Send(guild,rows,generated,target,batchKey,legacy,reporter)
    local t,stamp=ns.Transport,GetTime()
    local key=route(guild,target)
    local last=self.sent[key]
    if last and stamp-last.full>=120 then last=nil end
    local frames,state
    if legacy then
        frames=t:MakeSnapshot(guild,rows,reporter,nil,generated)
    else
        t.sequence=(t.sequence or 0)+1
        local id=(t.session or "0")..":"..t.sequence
        local routePeer=target and t.peers[target]
        local peer=target and ns.Access and ns.Access:Peer(target)
        local flags=routePeer and routePeer.officerFlags and peer and peer.role~="guest" or false
        local realm=peer and GetNormalizedRealmName and GetNormalizedRealmName()
        if realm and target:match("%-([^-]+)$")~=realm then realm=nil end
        local data,current=serialize(rows,last and last.rows or {},flags,realm)
        if last and data=="" and stamp-last.sent<10 then return true end
        frames=packets(guild,id,last and last.id or "0",generated,data)
        -- A closed route has a single receiver which can request repair. Keep
        -- extending the baseline while active instead of flooding every peer
        -- with a fresh full copy at the same two-minute boundary.
        state={id=id,rows=current,full=not peer and last and last.full or stamp,sent=stamp}
    end
    if not frames then t.problem=L["Roster too large to send"]; return false end
    if not t:QueuePackets(frames,target and "WHISPER" or "GUILD",target,batchKey) then return false end
    self.sent[key]=state
    return true
end

function S:Relay(guild,snapshot,own)
    local t=ns.Transport
    if not next(t.guildPeers) or not ns:Allows(own,"roster","send") then return end
    local legacy=false
    for _,peer in pairs(t.guildPeers) do if not self:Compatible(peer.version) then legacy=true; break end end
    local rows=ns:Allows(own,"zone","send") and snapshot.rows or self:WithoutZones(snapshot.rows)
    self:Send(guild,rows,snapshot.generated,nil,"relay:"..guild,legacy,snapshot.reporter)
end

function S:Repair(guild,sender,distribution,stamp)
    local key="ask:"..route(guild,sender)
    if self.cooldown[key] then return end
    self.cooldown[key]=stamp
    ns.Transport:Queue("Q",{guild,sender},distribution,distribution=="WHISPER" and sender or nil,key)
end

function S:Respond(guild,sender,distribution,stamp,own)
    local t=ns.Transport
    local direct=distribution=="WHISPER"
    local key="reply:"..route(guild,direct and sender or nil)
    if self.cooldown[key] then return end
    if direct then
        local peer=t.peers[sender]
        if guild~=own or not peer or not peer.confirmed or stamp-peer.last>150 or not ns:Allows(peer.guild,"roster","send") then return end
        self.cooldown[key]=stamp
        self.sent[route(guild,sender)]=nil
        t:Publish(true,sender)
    elseif guild~=own and t.guildPeers[sender] and ns:Allows(guild,"roster","receive") then
        local snapshot=ns.Model.snapshots[guild:lower()]
        if not snapshot or not snapshot.generated or stamp-snapshot.time>=ns.Model.TTL then return end
        self.cooldown[key]=stamp
        self.sent[route(guild)]=nil
        self:Relay(guild,snapshot,own)
    end
end

local function integer(x,max)
    local n=tonumber(x)
    if n and n>=1 and n<=max and n==math.floor(n) then return n end
end
function S:Receive(fields,guild,sender,distribution,stamp,own)
    if #fields~=7 or not GetServerTime then return end
    local id,base=fields[2],fields[3]
    local generated=integer(fields[4],4294967295)
    local index,total=integer(fields[5],1500),integer(fields[6],1500)
    if not index or not total or index>total or not generated or not id:match("^[%d:]+$") or id=="0"
        or #base>48 or not base:match("^[%d:]+$") or base==id then return end
    local age=GetServerTime()-generated
    if age < -5 or age>=ns.Model.TTL then return end
    local key=route(guild,sender).."\031"..id
    local snap=ns.Model.snapshots[guild:lower()]
    -- Direct and relayed streams have independent revision chains. Retain a
    -- bounded baseline per route so alternating reporters do not trigger Q loops.
    local sources=self.received[guild] or {}
    local prior=sources[sender]
    if (snap and snap.generated and snap.generated>generated) or (prior and prior.syncID==id) then return end
    if base~="0" and (not prior or prior.syncID~=base or stamp-prior.time>=ns.Model.TTL) then
        -- Only four independent baselines are retained. If the guild is
        -- already covered, more reporters should not start a repair storm.
        if not (ns.Access and snap and snap.reporter~=sender and stamp-snap.time<60) then
            self:Repair(guild,sender,distribution,stamp)
        end
        return
    end
    local p=self.pending[key]
    if not p then
        local n,perSender=0,0
        for _,other in pairs(self.pending) do
            n=n+1
            if other.sender==sender then perSender=perSender+1 end
        end
        if n>=12 or perSender>=2 then return end
        p={base=base,total=total,generated=generated,sender=sender,started=stamp,chunks={},count=0}
        self.pending[key]=p
    end
    if p.total~=total or p.generated~=generated or p.base~=base or p.chunks[index] then return end
    p.chunks[index]=fields[7]
    p.count=p.count+1
    if p.count~=total then return end
    self.pending[key]=nil
    if ns.Access and base~="0" and prior==snap and total==1 and p.chunks[1]=="" then
        -- Heartbeats extend the existing, validated snapshot. Do not copy
        -- every row and rebuild the UI solely for a new revision number.
        snap.syncID,snap.generated,snap.time=id,generated,stamp-math.max(0,age)
        return
    end
    local allowOfficers=ns.Access and ns.Access:Role()~="guest" and distribution=="WHISPER"
    local allowZones=ns:Allows(guild,"zone","receive") and (not ns.Access or ns.Access:Can("zone"))
    local rows=parse(table.concat(p.chunks),base~="0" and prior.rows or {},allowZones,allowOfficers)
    if not rows then return end
    local ok,previous,current=ns.Model:Replace(guild,rows,sender,stamp-math.max(0,age),"remote")
    if not ok then return end
    snap=current
    snap.syncID,snap.generated=id,generated
    if allowOfficers and ns.OfficerAlerts then ns.OfficerAlerts:Observe(previous,snap,ns.Access.name,stamp) end
    if not prior then
        local count,oldest=0,nil
        for name,s in pairs(sources) do
            count=count+1
            if not oldest or s.time<sources[oldest].time then oldest=name end
        end
        if count>=4 then sources[oldest]=nil end
    end
    sources[sender],self.received[guild]=snap,sources
    if distribution=="WHISPER" then self:Relay(guild,snap,own) end
end
