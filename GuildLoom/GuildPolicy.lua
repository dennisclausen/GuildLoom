local _,ns=...
local A,L=ns.Access,ns.L
local Policy={}
ns.GuildPolicy=Policy

local function lookup(guilds,name)
    if type(name)~="string" then return end
    local key=ns.Trim(name):lower()
    for _,g in ipairs(guilds) do if type(g)=="string" and g:lower()==key then return g end end
end

-- A missing guild name during login, zoning or a restricted query is unknown.
-- Only an explicit false from IsInGuild proves a character is guildless.
local function currentGuild()
    if not GetGuildInfo or (IsPlayerInWorld and not IsPlayerInWorld()) then return end
    local name=GetGuildInfo("player")
    local joined=IsInGuild and IsInGuild()
    if issecretvalue and (issecretvalue(name) or issecretvalue(joined)) then return end
    if type(name)=="string" and ns.Trim(name)~="" then
        if joined~=false then return ns.Trim(name) end
    elseif joined==false then return false end
end

function Policy:CanRestore(a)
    return type(a)=="table" and not a.guest and type(a.guilds)=="table" and type(a.main)=="string"
        and A.name and A.name:lower()==a.main:lower()
        and lookup(a.guilds,currentGuild())~=nil or false
end

function Policy:CheckDeparture(t)
    local a=A.account
    if not a or a.guest or (a.mustBelong and not a.revokeOnLeave)
        or a.owner:lower()==a.main:lower() or A.name:lower()~=a.main:lower() then
        self.departure=nil
        return
    end
    local guild=currentGuild()
    local listed=lookup(a.guilds,guild)
    if listed then a.mustBelong=true end
    if guild==nil or not a.revokeOnLeave or not a.mustBelong or listed then
        self.departure=nil
        return
    end
    -- Require uninterrupted observations on the membership main. A loading
    -- screen, changed guild, changed policy or different session starts over.
    local d=self.departure
    if not d or d.session~=A.session or d.guild~=guild or d.revision~=a.policyRevision or t-d.last>3 then
        self.departure={session=A.session,guild=guild,revision=a.policyRevision,first=t,last=t}
        return
    end
    d.last=t
    if t-d.first<30 then return end
    self.departure=nil
    a.suspended=true
    A:Leave(L["Network access paused. Log in on your main after rejoining a listed guild."],true)
    return true
end

local function validate(guilds)
    if type(guilds)~="table" or #guilds<1 or #guilds>32 then return nil,L["Enter 1–32 guilds."] end
    for i,g in pairs(guilds) do
        if type(i)~="number" or i<1 or i>#guilds or i~=math.floor(i) or type(g)~="string" then
            return nil,L["Invalid guild name. Use up to 64 bytes."]
        end
    end
    for i=1,#guilds do if not guilds[i] then return nil,L["Enter 1–32 guilds."] end end
    local c=ns.Copy(ns.db)
    c.guilds=guilds
    return ns:ValidateConfig(c)
end

-- Let the normal configuration path update roster, sharing rules and UI.
-- Keep the same account and channel. No rotation or re-invitation is needed.
local function apply(c,slots,discover,revoke,revision,memberDiscovery)
    local a=A.account
    local oldGuilds,oldSlots,oldHome=a.guilds,a.guildSlots,a.home
    local oldDiscovery,oldRevoke,oldRevision=a.discovery,a.revokeOnLeave,a.policyRevision
    local oldMembers=a.memberDiscovery
    local same=table.concat(c.guilds,"\031")==table.concat(oldGuilds,"\031")
    for i,slot in ipairs(slots) do
        if slot~=(oldSlots and oldSlots[i] or i) then same=false;break end
    end
    -- An initial owner sync often confirms the exact list from the invite.
    -- Leave in-progress edits, roster state and the live session alone.
    if same then
        local changed=discover~=(oldDiscovery==true) or revoke~=(oldRevoke==true) or memberDiscovery~=(oldMembers==true)
        a.discovery,a.revokeOnLeave,a.policyRevision=discover,revoke,revision
        a.memberDiscovery=memberDiscovery
        if changed then Policy.departure=nil end
        return true,L["Guild settings saved."],changed
    end
    -- Removing and re-adding a guild must not silently lift local opt-outs.
    -- Validate restored rules through ApplyConfig before changing the archive.
    local oldSharing=ns.db.sharing
    local removed=type(a.removedSharing)=="table" and a.removedSharing or {}
    for _,g in ipairs(c.guilds) do
        local k=g:lower()
        if not c.sharing[k] then c.sharing[k]=removed[k] end
    end
    a.home=lookup(c.guilds,a.home) or lookup(c.guilds,currentGuild()) or c.guilds[1]
    a.guilds,a.guildSlots=ns.Copy(c.guilds),slots
    a.discovery,a.revokeOnLeave,a.policyRevision=discover,revoke,revision
    a.memberDiscovery=memberDiscovery
    local ok,result=ns:ApplyConfig(c)
    if not ok then
        a.guilds,a.guildSlots,a.home=oldGuilds,oldSlots,oldHome
        a.discovery,a.revokeOnLeave,a.policyRevision=oldDiscovery,oldRevoke,oldRevision
        a.memberDiscovery=oldMembers
        return nil,result
    end
    -- An offline removal and re-add may change only the proof slots.
    if not result then ns.Transport:Reconfigure(ns.db) end
    for k,rule in pairs(oldSharing) do
        if not lookup(c.guilds,k) and (next(rule.send or {}) or next(rule.receive or {})) then removed[k]=rule end
    end
    for _,g in ipairs(c.guilds) do removed[g:lower()]=nil end
    a.removedSharing=next(removed) and removed or nil
    Policy.departure=nil
    return true,L["Guild settings saved."],true
end

function Policy:Set(guilds,discovery,revokeOnLeave,memberDiscovery)
    if not A:Can("manage") then return nil,L["Insufficient permissions or invalid character."] end
    local a=A.account
    if memberDiscovery==nil then memberDiscovery=a.memberDiscovery==true end
    if type(discovery)~="boolean" or type(revokeOnLeave)~="boolean" or type(memberDiscovery)~="boolean" then
        return nil,L["Invalid settings."]
    end
    local c,err=validate(guilds)
    if not c then return nil,err end
    if not lookup(c.guilds,a.home) or not lookup(c.guilds,currentGuild()) then
        return nil,L["Keep your home guild in the network."]
    end
    -- Old clients use the original 1-based position in authenticated proofs.
    -- Never recycle a dropped position. New guilds use name-based IDs (slot 0).
    local ordered,slots={},{}
    for i,g in ipairs(a.guilds) do
        if lookup(c.guilds,g) then
            ordered[#ordered+1]=g
            slots[#slots+1]=a.guildSlots and a.guildSlots[i] or i
        end
    end
    for _,g in ipairs(c.guilds) do
        if not lookup(a.guilds,g) then
            ordered[#ordered+1]=g
            slots[#slots+1]=0
        end
    end
    c.guilds=ordered
    if table.concat(ordered,"\031")==table.concat(a.guilds,"\031")
        and discovery==(a.discovery==true) and revokeOnLeave==(a.revokeOnLeave==true)
        and memberDiscovery==(a.memberDiscovery==true) then
        return true,L["Guild settings saved."]
    end
    local revision=(a.policyRevision or 0)+1
    if revision>9999999999 then return nil,L["Invalid settings."] end
    local ok,msg=apply(c,slots,discovery,revokeOnLeave,revision,memberDiscovery)
    if ok then
        -- Reconfiguration may have reset peers. Confirm schedules the same
        -- snapshot for each returning peer, including offline members.
        for _,p in pairs(A.online) do self:Connected(p) end
    end
    return ok,msg
end

-- At most 32 names of 64 bytes plus two slot digits and one separator each.
-- Base64 keeps separators and UTF-8 fragments out of the GL4 framing.
local CHUNK,MAX_PARTS=176,17
local function encode(a)
    local fields={}
    for i,g in ipairs(a.guilds) do
        fields[i]=string.format("%02d",a.guildSlots and a.guildSlots[i] or i)..g
    end
    return ns.Crypto.Encode((a.discovery and "1" or "0")..(a.revokeOnLeave and "1" or "0")
        ..a.networkLabel.."\031"..table.concat(fields,"\031"))
end

local function eligible(p)
    return p and p.role~="guest" and A:Peer(p.name)==p and A:Can("manage") and (A.account.policyRevision or 0)>0
end
-- Rule whispers precede the snapshot, but can be delayed or dropped. Do
-- not enable a helper with an incomplete block list. No names go in I.
local function permission(a)
    if not next(a.blocked) then return "members" end
    local names={}
    for k in pairs(a.blocked) do names[#names+1]=k end
    table.sort(names)
    return "members-"..ns.Crypto.SHA256(table.concat(names,"\031")):sub(1,16)
end
function Policy:Connected(p)
    if eligible(p) then p.policyPending=true end
end
function Policy:Queue(p)
    if not eligible(p) then p.policyPending=nil;return end
    local a=A.account
    if self.session~=A.session or self.revision~=a.policyRevision then
        self.session,self.revision,self.encoded=A.session,a.policyRevision,encode(a)
    end
    local count=math.ceil(#self.encoded/CHUNK)
    -- 1.16 clients ignore index zero. Preserve every byte of the original
    -- snapshot, and send the opt-in before a list edit can reconnect a peer.
    local first=(a.discovery and a.memberDiscovery) and 0 or 1
    if #A.outbox+count+1-first>32 then return end
    p.policyPending=nil
    for i=first,count do
        local chunk=i==0 and permission(a) or self.encoded:sub(1+(i-1)*CHUNK,i*CHUNK)
        if not A:Queue(p.name,{"I",a.id,a.policyRevision,A.session,i,count,chunk}) then
            p.policyRetry=true
            return
        end
        local b=A.outbox[#A.outbox]
        b.revision,b.peerSession=a.policyRevision,p.session
    end
end
function Policy:AllowQueued(b,t)
    local p=A:Peer(b.target)
    if not eligible(p) or b.revision~=A.account.policyRevision then return false end
    if t-b.created>35 or b.peerSession~=p.session then p.policyPending=true;return false end
    return true
end
function Policy:Retry(b)
    local p=A:Peer(b.target)
    if eligible(p) and b.revision==A.account.policyRevision then p.policyRetry=true end
end

local function decode(encoded,revision,memberDiscovery)
    local ok,raw=pcall(ns.Crypto.Decode,encoded)
    if not ok or type(raw)~="string" or not raw:match("^[01][01]") or ns.Crypto.Encode(raw)~=encoded then return end
    local name,list=raw:match("^..([^\031]+)\031(.+)$")
    if not name or #name>48 or name:find("[%c|]") or ns.Trim(name)~=name then return end
    local a,original=A.account,{}
    for i,g in ipairs(a.guilds) do original[a.guildSlots and a.guildSlots[i] or i]=g end
    local guilds,slots,last={},{},0
    for field in (list.."\031"):gmatch("(.-)\031") do
        local slot=tonumber(field:match("^(%d%d)"))
        if #guilds>=32 or not slot or (slot>0 and (slot<=last or original[slot]~=field:sub(3))) then return end
        last=slot==0 and 33 or slot
        guilds[#guilds+1]=field:sub(3)
        slots[#slots+1]=slot
    end
    local c=validate(guilds)
    if not c then return end
    local discovery=raw:sub(1,1)=="1"
    local applied,_,changed=apply(c,slots,discovery,raw:sub(2,2)=="1",revision,discovery and memberDiscovery)
    if applied and name~=a.networkLabel then a.networkLabel,changed=name,true end
    if changed and ns.AccessUI then
        if ns.AccessUI.InvalidateCode then ns.AccessUI:InvalidateCode() end
        ns.AccessUI:Refresh()
    end
    return applied
end

function Policy:Receive(p,f)
    local a=A.account
    if not a or a.guest or not p or p.name:lower()~=a.owner:lower() or A:Peer(p.name)~=p
        or not A:PeerCan(p.name,"manage") or not p.session or #f~=7 or f[1]~="I" or f[2]~=a.id
        or f[4]~=p.session or not f[3]:match("^[1-9]%d*$") or #f[3]>10
        or (f[5]~="0" and not f[5]:match("^[1-9]%d?$")) or not f[6]:match("^[1-9]%d?$") then return end
    local revision,i,count,chunk=tonumber(f[3]),tonumber(f[5]),tonumber(f[6]),f[7]
    local current=a.policyRevision or 0
    if revision<current or i>count or count>MAX_PARTS then return end
    if i==0 then
        if chunk~="members" and (#chunk~=24 or not chunk:match("^members%-%x+$")) then return end
        -- Reordering and upgrades from 1.16 can deliver the permission
        -- after the full snapshot. Only the matching owner revision counts.
        if revision==current then
            if a.discovery then a.memberDiscovery=chunk==permission(a) end
            return
        end
    elseif revision==current or #chunk>CHUNK or (i<count and #chunk~=CHUNK)
        or not chunk:match("^[A-Za-z0-9+/=]+$") then return end
    -- Stage just one owner snapshot. Old or incomplete data never touches
    -- live settings. A new login cannot finish a previous session's update.
    local t=GetTime()
    local r=self.incoming
    if not r or r.session~=A.session or r.owner~=p.session or t-r.start>30 or revision>r.revision then
        r={session=A.session,owner=p.session,start=t,revision=revision,count=count,parts={},received=0}
        self.incoming=r
    end
    if r.revision~=revision or r.count~=count or r.parts[i] then return end
    r.parts[i]=chunk
    if i==0 then return end
    r.received=r.received+1
    if r.received==count then
        self.incoming=nil
        -- Missing index zero (including a 1.16 owner) means officers only.
        return decode(table.concat(r.parts),revision,r.parts[0]~=nil and r.parts[0]==permission(a))
    end
end
