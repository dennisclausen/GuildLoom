-- Native guild information is writable by guild leadership. It pins a
-- specific network and issuer. The marker contains no invitation material.
local _,ns=...
local A,L=ns.Access,ns.L
local G={nextCheck=0}
ns.GuildJoin=G

local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function same(a,b) return a and b and a:lower()==b:lower() end
local function guild()
    local name=GetGuildInfo and GetGuildInfo("player")
    if plain(name) and type(name)=="string" and ns.Trim(name)~="" then return ns.Trim(name) end
end
local function marker()
    local read=C_GuildInfo and C_GuildInfo.GetInfoText or GetGuildInfoText
    if not read then return end
    local ok,info=pcall(read)
    if not ok or not plain(info) or type(info)~="string" or #info>8192 then return end
    local network,issuer
    for id,name in info:gmatch("%[GuildLoom:([a-f0-9]+):([^%[%]|:%c]+)%]") do
        if network or #id~=16 or ns:CanonicalName(name)~=name then return end
        network,issuer=id,name
    end
    return network,issuer
end
local function roster(name)
    if not GetNumGuildMembers or not GetGuildRosterInfo then return false end
    local n=GetNumGuildMembers()
    if not plain(n) or type(n)~="number" or n<1 or n>5000 then return false end
    for i=1,n do
        local member,_,_,_,_,_,_,_,online=GetGuildRosterInfo(i)
        if plain(member) and plain(online) and online and same(ns:CanonicalName(member),name) then return true end
    end
    return false
end

function G:Marker()
    if not A:Can("invite") or not ns:GuildName(guild()) then return end
    return "[GuildLoom:"..A.account.id..":"..A.name.."]"
end
function G:MayIssue(name,home)
    if not A:Can("invite") or not same(guild(),home) or not ns:GuildName(home) or A.account.blocked[name:lower()] then return false end
    local known=A.account.known[name:lower()]
    if known and A.account.blocked[known.main:lower()] then return false end
    local id,issuer=marker()
    return id==A.account.id and issuer==A.name and roster(name)
end
local function matches(request)
    local id,issuer=marker()
    return request and request.id==id and request.issuer==issuer and same(guild(),request.guild)
        and roster(issuer)
end
function G:ValidClaim(t)
    return not t.auto or (t.account.id==t.auto.id and t.issuer==t.auto.issuer
        and same(t.account.home,t.auto.guild) and matches(t.auto))
end

function G:Reset()
    self.request,self.nextCheck,self.attempts,self.explicit=nil,0,0,nil
end
function G:Pause()
    self:Reset()
    self.nextCheck=math.huge
end
function G:Leave()
    self:Reset()
    if A.store and A.scope then
        if type(A.store.declinedGuilds)~="table" then A.store.declinedGuilds={} end
        A.store.declinedGuilds[A.scope]=true
    end
end
local function idle()
    if A.account or not A.session or not A.verified or A.pending or not A.store or not A.scope
        or A.store.accounts[A.scope] or ns.ChatGuard:IsLocked() then return false end
    if ns.Welcome and (ns.Welcome.step=="create" or ns.Welcome.path=="create") then return false end
    local v=ns.AccessUI
    if v and v.window and v.window:IsShown() then
        if v.page=="create" then return false end
        local edit=v.panels and v.panels.join and v.panels.join.code
        if edit then
            local value=edit:GetText()
            if not plain(value) or value~="" then return false end
        end
    end
    return (G.explicit and GetTime()<G.explicit) or type(A.store.declinedGuilds)~="table" or not A.store.declinedGuilds[A.scope]
end

-- The only discovery target is a named online guildmate. Never broadcast
-- credentials, including the personal invitation, to a guild channel.
function G:Tick(t,send,nonce)
    if A.account or t<self.nextCheck then return end
    self.nextCheck=t+5
    if not idle() then return end
    local home=guild()
    if not home then return end
    -- Before access is active the usual roster timers have not started.
    local requestRoster=C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster
    if requestRoster and t>=(self.rosterAt or 0) then
        self.rosterAt=t+60
        pcall(requestRoster)
    end
    local id,issuer=marker()
    if not id or same(issuer,A.name) or not roster(issuer) then return end
    self.attempts=(self.attempts or 0)+1
    self.nextCheck=t+(self.attempts<3 and 20 or 120)
    local request={id=id,issuer=issuer,guild=home,token=nonce(),parts={},started=t}
    self.request=request
    send("U|"..id.."|"..request.token,issuer)
end
function G:Retry()
    local ready,err=A:EnsureSession()
    if not ready then return nil,err end
    if A.account or A.pending then return nil,L["Guild access is unavailable right now."] end
    self:Reset()
    self.explicit=GetTime()+120
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
    if not guild() or not marker() then return nil,L["No GuildLoom marker found in the guild information."] end
    return true,L["Checking guild membership. The designated issuer must be online."]
end

local CHUNK=176
function G:Offer(sender,f)
    if #f~=3 or not A:Can("invite") or f[2]~=A.account.id or #f[3]~=24 or f[3]:find("[^0-9a-f]")
        or #A.outbox>=32 or same(sender,A.name) then return end
    local stamp=GetServerTime()
    local count=0
    for _,ticket in pairs(A.account.tickets) do
        if ticket.autoUntil and ticket.autoUntil>=stamp then
            if same(sender,ticket.name) and ticket.autoUntil-stamp>55 then return end
            count=count+1
        end
    end
    if count>=48 then return end
    local home=guild()
    if not self:MayIssue(sender,home) then return end
    local code=A:Invite("personal",sender)
    if not code then return end
    local key=code:match("%.([a-f0-9]+)$")
    local ticket=A.account.tickets[key]
    ticket.autoGuild,ticket.autoUntil=home,stamp+70
    local n=math.ceil(#code/CHUNK)
    for i=1,n do
        local part=code:sub((i-1)*CHUNK+1,i*CHUNK)
        A:Queue(sender,{"D",f[2],f[3],i,n,part})
    end
end

function G:Receive(sender,f)
    local r=self.request
    if #f~=6 or not r or sender~=r.issuer or f[2]~=r.id or f[3]~=r.token
        or GetTime()-r.started>18 or not idle() then return end
    local i,n=tonumber(f[4]),tonumber(f[5])
    if not i or not n or i%1~=0 or n%1~=0 or i<1 or i>n or n>24 or (r.count and n~=r.count)
        or #f[6]>CHUNK or not f[6]:match("^[%w./+=]+$") then return end
    r.count,r.parts[i]=n,f[6]
    for j=1,n do if not r.parts[j] then return end end
    self.request=nil
    if not matches(r) then return end
    local code=table.concat(r.parts)
    r.parts=nil
    -- Join checks the issuer, network ID and invitation type before Claim.
    if A:Join(code,r) and A.pending and ns.AccessUI then ns.AccessUI:Refresh() end
end
