-- A guild-info pin is authoritative. Otherwise unjoined players can ask
-- their guild for offers and choose a network before requesting access.
local _,ns=...
local A,L=ns.Access,ns.L
local G={nextCheck=0,offers={},issued={}}
ns.GuildJoin=G

local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function same(a,b) return a and b and a:lower()==b:lower() end
local function hex(s,n) return type(s)=="string" and #s==n and not s:find("[^0-9a-f]") end
local function changed()
    if ns.AccessUI and ns.AccessUI.DiscoveryChanged then ns.AccessUI:DiscoveryChanged() end
end
local function guild()
    local name=GetGuildInfo and GetGuildInfo("player")
    if plain(name) and type(name)=="string" and ns.Trim(name)~="" then return ns.Trim(name) end
end
local function marker()
    local read=C_GuildInfo and C_GuildInfo.GetInfoText or GetGuildInfoText
    if not read then return end
    local ok,info=pcall(read)
    -- nil means no pin. false means ambiguous, malformed or unreadable.
    -- Never bypass a broken or temporarily unreadable pin via discovery.
    if not ok or not plain(info) or type(info)~="string" or #info>8192 then return false end
    local start=info:find("[GuildLoom:",1,true)
    if not start then return end
    local id,name=info:match("%[GuildLoom:([a-f0-9]+):([^%[%]|:%c]+)%]")
    if info:find("[GuildLoom:",start+1,true) or not hex(id,16) or ns:CanonicalName(name)~=name then return false end
    return id,name
end
local function roster(name,members,offline)
    if not GetNumGuildMembers or not GetGuildRosterInfo then return false end
    local n=GetNumGuildMembers()
    if not plain(n) or type(n)~="number" or n<1 or n>5000 then return false end
    for i=1,n do
        local member,_,_,_,_,_,_,_,online=GetGuildRosterInfo(i)
        if plain(member) and plain(online) and ((offline and online==false) or (not offline and online)) then
            local canonical=ns:CanonicalName(member)
            if same(canonical,name) then return true end
            if members and canonical then members[canonical:lower()]=true end
        end
    end
    return false
end
-- A manual invitation also works across guilds. Only an explicit offline
-- flag in the issuer's own guild is evidence to defer a private claim.
function G:IssuerOffline(name,home)
    return same(guild(),home) and roster(name,nil,true)
end

function G:Marker()
    if not A:Can("invite") or not ns:GuildName(guild()) then return end
    return "[GuildLoom:"..A.account.id..":"..A.name.."]"
end
-- Discovery is a narrow alternative to manual invitations. Even an alt
-- must be online in the actual listed guild, never just mapped to a home.
local function canOffer(home)
    if not A:Active() then return false end
    local a=A.account
    return a.discovery==true and not a.guest and ns:GuildName(home)~=nil
        and (A:Can("invite") or a.memberDiscovery==true
            and (a.policyRevision~=nil or not a.assistGuild or same(a.assistGuild,home)))
end
function G:MayIssue(name,home,discovery)
    if not A:Active() or not same(guild(),home) or not ns:GuildName(home) or A.account.blocked[name:lower()] then return false end
    local known=A.account.known[name:lower()]
    if known and A.account.blocked[known.main:lower()] then return false end
    local id,issuer=marker()
    if discovery then
        return canOffer(home) and (id==nil or id==A.account.id and A.account.memberDiscovery==true) and roster(name)
    end
    return A:Can("invite") and id==A.account.id and issuer==A.name and roster(name)
end
local function matchingPin(r)
    local id,issuer=marker()
    return id==r.pin and issuer==r.pinnedIssuer and (id==nil or id==r.id)
end
local function matches(request)
    local id,issuer=marker()
    if not request or not same(guild(),request.guild) then return false end
    if request.discovery then return matchingPin(request) and roster(request.issuer) end
    return request.id==id and request.issuer==issuer and roster(issuer)
end
function G:ValidClaim(t)
    local r=t.auto
    if not r then return true end
    if r.discovery and (t.account.label~=r.label or t.account.owner~=r.owner or #t.account.guilds~=r.guildCount) then return false end
    return t.account.id==r.id and t.issuer==r.issuer and same(t.account.home,r.guild) and matches(r)
end

function G:Reset()
    self.request,self.nextCheck,self.attempts,self.explicit=nil,0,0,nil
    self.query,self.offers,self.issued=nil,{},{}
end
function G:Pause()
    self:Reset()
    self.nextCheck=math.huge
end
function G:Later()
    if A.pending and A.pending.auto and A.pending.auto.discovery then A:CancelClaim()
    elseif not A.pending and not A.account and not (self.request and not self.request.discovery) then self:Pause() end
    changed()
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

-- Q is the only public packet and contains only a correlation nonce. All
-- network details, invitations and claims use server-attributed whispers.
local OFFER_TTL=90
local function queue(sender,parts,home,discovery)
    if not A:Queue(sender,parts) then return false end
    local packet=A.outbox[#A.outbox]
    packet.autoGuild,packet.discovery=home,discovery
    return true
end
function G:AllowQueued(packet)
    return self:MayIssue(packet.target,packet.autoGuild,packet.discovery)
end
function G:Query(sender,f)
    if #f~=2 or not hex(f[2],24) or not canOffer(guild())
        or same(sender,A.name) or #A.outbox>=32 then return end
    local t,key=GetTime(),sender:lower()
    local previous=self.issued[key]
    if previous and t-previous.at<10 then return end
    local count=0
    for k,item in pairs(self.issued) do
        if t-item.at>OFFER_TTL then self.issued[k]=nil else count=count+1 end
    end
    local home=guild()
    if count>=64 and not previous then return end
    -- Throttle denied queries too so a repeated request cannot force
    -- an unbounded number of expensive native guild roster scans.
    self.issued[key]={at=t}
    if not self:MayIssue(sender,home,true) then return end
    local a=A.account
    local offer={"W",f[2],a.id,#a.guilds,a.networkLabel,a.owner,home}
    -- The requesting guild is already known on both ends. Drop only the
    -- redundant echo if long localized names would exceed the packet budget.
    if #table.concat(offer,"|")>240 then offer[7]="" end
    if queue(sender,offer,home,true) then
        self.issued[key]={token=f[2],at=t,guild=home,id=a.id}
    end
end
local function sameNetwork(a,b)
    return a.id==b.id and a.owner==b.owner and a.label==b.label and a.guildCount==b.guildCount
end
function G:Advert(sender,f)
    local q,t=self.query,GetTime()
    if #f~=7 or not q or self.request or q.token~=f[2] or t-q.at>35 or not idle()
        or not hex(f[3],16) or not f[4]:match("^%d%d?$") or tonumber(f[4])<1 or tonumber(f[4])>32
        or #f[5]>48 or not f[5]:find("%S") or ns.Trim(f[5])~=f[5] or ns:CanonicalName(f[6])~=f[6]
        or (f[7]~="" and not same(q.guild,f[7])) or not same(q.guild,guild()) or not matchingPin(q)
        or (q.pin and q.pin~=f[3]) or same(sender,A.name) then return end
    local key=sender:lower()
    if self.offers[key] or q.count>=32 then return end
    local offer={id=f[3],guildCount=tonumber(f[4]),label=f[5],owner=f[6],issuer=sender,guild=q.guild,
        pin=q.pin,pinnedIssuer=q.pinnedIssuer}
    -- A late reply cannot change the identity behind a displayed choice,
    -- even if the first officer has gone offline in the meantime.
    local identity=q.identities[offer.id]
    -- Reserve room for other networks even at raid login. One issuer plus
    -- two alternates is enough. Later replies need no roster scan or redraw.
    if identity and (not sameNetwork(identity,offer) or identity.responses>=3) then return end
    if not roster(sender) then return end
    identity=identity or {id=offer.id,owner=offer.owner,label=offer.label,guildCount=offer.guildCount,responses=0}
    identity.responses=identity.responses+1
    q.count=q.count+1
    self.offers[key],q.identities[offer.id]=offer,identity
    changed()
end
local function available(self)
    local q=self.query
    return q and GetTime()-q.at<=OFFER_TTL and same(q.guild,guild()) and matchingPin(q) and idle()
end
function G:Options()
    local options,byId={},{}
    if self.request or not next(self.offers) or not available(self) then return options end
    for _,offer in pairs(self.offers) do
        local item=byId[offer.id]
        if not item then
            item=ns.Copy(offer)
            item.issuers=1
            byId[item.id],options[#options+1]=item,item
        elseif sameNetwork(item,offer) then
            item.issuers=item.issuers+1
            if offer.issuer<item.issuer then item.issuer=offer.issuer end
        end
    end
    table.sort(options,function(a,b)
        if a.label==b.label then return a.id<b.id end
        return a.label<b.label
    end)
    return options
end

-- Only try another helper of the *same* selected network. A different
-- offer, even one with the same display name, needs its own user choice.
local function requestOffer(self,selected)
    if not available(self) then return false end
    local members,nextOffer={}
    roster(nil,members)
    for key,offer in pairs(self.offers) do
        if members[key] and sameNetwork(selected,offer) and (not nextOffer or offer.issuer<nextOffer.issuer) then
            nextOffer=offer
        end
    end
    if not nextOffer then return false end
    self.offers[nextOffer.issuer:lower()]=nil
    local r=ns.Copy(nextOffer)
    r.discovery,r.token,r.parts,r.started=true,self.nonce(),{},GetTime()
    self.request,self.nextCheck=r,r.started+5
    self.send("U|"..r.id.."|"..r.token.."|"..self.query.token,r.issuer)
    return true
end
function G:Choose(id)
    for _,option in ipairs(self:Options()) do
        if option.id==id and requestOffer(self,option) then
            changed()
            return true,L["Request sent. Waiting for a guildmate."]
        end
    end
    return nil,L["That offer is no longer available. Search again."]
end

-- Before access is active the usual roster timers have not started.
local function refreshRoster(self,t)
    local requestRoster=C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster
    if requestRoster and t>=(self.rosterAt or 0) then
        self.rosterAt=t+60
        pcall(requestRoster)
    end
end
function G:Tick(t,send,nonce)
    if A.account or t<self.nextCheck then return end
    self.nextCheck=t+5
    local r=self.request
    if r and r.discovery then
        if idle() and t-r.started<=18 and matches(r) then return end
        self.request=nil
        if requestOffer(self,r) then return end
        changed()
    end
    if self.query then
        if not available(self) then
            self.query,self.offers=nil,{}
            changed()
        elseif next(self.offers) then
            local members,removed={}
            roster(nil,members)
            for key in pairs(self.offers) do
                if not members[key] then self.offers[key],removed=nil,true end
            end
            if removed then changed() end
            if next(self.offers) then return end
        end
    end
    if not idle() then self.request=nil;return end
    local home=guild()
    if not home then return end
    refreshRoster(self,t)
    local id,issuer=marker()
    -- If the named character is offline or did not respond, allow an
    -- explicit offer for that network. Only the named issuer can auto-enrol.
    local timedOut=r and not r.discovery and r.id==id and r.issuer==issuer and t-r.started>=18
    if id==nil or (id and (timedOut or not roster(issuer))) then
        self.request=nil
        if t<(self.queryAt or 0) or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return end
        self.attempts=(self.attempts or 0)+1
        self.queryAt,self.minQuery=t+(self.attempts<3 and 20 or 120),t+10
        self.send,self.nonce=send,nonce
        self.query={guild=home,token=nonce(),at=t,count=0,identities={},id=id,pin=id,pinnedIssuer=issuer}
        pcall(C_ChatInfo.SendAddonMessage,A.PREFIX,"Q|"..self.query.token,"GUILD")
        return
    end
    if not id or t<(self.pinAt or 0) or same(issuer,A.name) then return end
    self.query,self.offers=nil,{}
    self.attempts=(self.attempts or 0)+1
    self.pinAt=t+(self.attempts<3 and 10 or 120)
    self.nextCheck=t+20
    local request={id=id,issuer=issuer,guild=home,token=nonce(),parts={},started=t}
    self.request=request
    send("U|"..id.."|"..request.token,issuer)
end
function G:Retry()
    local ready,err=A:EnsureSession()
    if not ready then return nil,err end
    if A.account or A.pending then return nil,L["Guild access is unavailable right now."] end
    self:Reset()
    self.queryAt=self.minQuery
    self.explicit=GetTime()+120
    if not guild() then return nil,L["Log in with a guild character to find networks."] end
    refreshRoster(self,GetTime())
    local id=marker()
    if id==nil then return true,L["Searching your guild for networks. Keep a member character online."] end
    if not id then return nil,L["Guild access is unavailable right now."] end
    return true,L["Checking your guild for the designated issuer or a matching offer."]
end

local CHUNK=176
function G:Selected(sender,home,token)
    local offer=self.issued[sender:lower()]
    return offer and hex(token,24) and offer.token==token and GetTime()-offer.at<=OFFER_TTL
        and offer.id==A.account.id and same(home,offer.guild)
end
function G:Offer(sender,f)
    local discovery=#f==4 or nil
    if (#f~=3 and not discovery) or not A:Active() or f[2]~=A.account.id or not hex(f[3],24)
        or #A.outbox>=32 or same(sender,A.name) then return end
    local home=guild()
    if discovery and not self:Selected(sender,home,f[4]) or not discovery and not A:Can("invite") then return end
    local stamp=GetServerTime()
    local count=0
    for _,ticket in pairs(A.account.tickets) do
        if ticket.autoUntil and ticket.autoUntil>=stamp then
            if same(sender,ticket.name) and ticket.autoUntil-stamp>55 then return end
            count=count+1
        end
    end
    if count>=48 then return end
    local code=A:GuildInvitation(sender,home,f[4])
    if not code then return end
    self.issued[sender:lower()]=nil
    local n=math.ceil(#code/CHUNK)
    for i=1,n do
        local part=code:sub((i-1)*CHUNK+1,i*CHUNK)
        queue(sender,{"D",f[2],f[3],i,n,part},home,discovery)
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
    if not matches(r) then return end
    self.request=nil
    local code=table.concat(r.parts)
    r.parts=nil
    -- Join checks the issuer, network ID and invitation type before Claim.
    if A:Join(code,r) and A.pending and ns.AccessUI then ns.AccessUI:Refresh() end
    if r.discovery then changed() end
end
