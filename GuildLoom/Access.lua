local _,ns=...
local L = ns.L
local A={PREFIX="GLA4",online={},challenges={},outbox={},rates={}}
ns.Access=A
local C=ns.Crypto
local function epoch() return GetServerTime and GetServerTime() or 0 end
local function now() return GetTime and GetTime() or 0 end
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function same(a,b) return a and b and a:lower()==b:lower() end
local function size(t) local n=0;for _ in pairs(t) do n=n+1 end;return n end
local function guild()
    local g=GetGuildInfo and GetGuildInfo("player")
    return plain(g) and ns:GuildName(g) or nil
end
local function environment()
    local r=ns:RealmKey()
    local f=UnitFactionGroup and UnitFactionGroup("player")
    if not plain(r) or not r or r=="" then return nil,L["Region or game mode unavailable. Try again after entering the world."] end
    if not plain(f) or not f or f=="" then return nil,L["Faction unavailable. Try again after entering the world."] end
    return r:lower()..":"..f
end
local function hex(s,n) return type(s)=="string" and #s==n and not s:find("[^a-f0-9]") end
local function equal(a,b)
    if type(a)~="string" or type(b)~="string" or #a~=#b then return false end
    local bad=0
    for i=1,#a do if a:byte(i)~=b:byte(i) then bad=bad+1 end end
    return bad==0
end
local function mac(key,context)
    return C.HMAC(C.Unhex(key),"GuildLoom/4/"..context)
end
local function secret(a,b) return mac(a,"access/"..b) end
local function ownerID(key,name) return mac(key,"network/"..name:lower()):sub(1,16) end
local function split(value,delimiter)
    local f={}
    for part in (value..delimiter):gmatch("(.-)"..delimiter) do f[#f+1]=part end
    return f
end
local function validName(name) return type(name)=="string" and ns:CanonicalName(name)==name end
local function goodMaster(value)
    local master=ns.Trim(value):lower()
    if not hex(master,64) or master:sub(1,32)==master:sub(33) then return end
    return master
end
local function restricted()
    return (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
        or (C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and Enum and Enum.AddOnRestrictionType
        and Enum.AddOnRestrictionType.Chat and C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Chat))
end

function A:Active()
    local a=self.account
    if not a or a.disabled or not self.name or not self.key or self.scope~=environment()
        or not ns.db or ns.db.network~=a.id or ns.db.channel~=a.channel then return false end
    return (a.expires==0 or epoch()<a.expires) and not a.blocked[self.name:lower()] and not a.blocked[a.main:lower()]
        and (not a.guest or same(a.main,self.name)) or false
end
function A:Home()
    if not self:Active() then return end
    local native=not self.account.guest and guild()
    return native or ns:GuildName(self.account.home)
end
function A:Role()
    if not self:Active() then return end
    local a=self.account
    if a.guest then return "guest" end
    if not guild() or not same(self.name,a.main) then return "twink" end
    if same(self.name,a.owner) then return "admin" end
    local k=self.name:lower()
    local assigned=a.ranks and type(a.ranks)=="table" and type(a.ranks.assigned)=="table" and a.ranks.assigned[k]
    return (assigned=="officer" or not assigned and a.officers[k]) and "officer" or "member"
end
local function allowed(role,flags,category)
    if not role then return false end
    if category=="manage" then return role=="admin" end
    if category=="invite" then return role=="admin" or role=="officer" end
    if category=="local" then return role~="guest" and role~="twink" end
    if category=="chat" or category=="groups" then return true end
    if role=="guest" then
        return (category=="roster" and flags:sub(1,1)=="1") or (category=="events" and flags:sub(2,2)=="1")
    end
    return category=="roster" or category=="zone" or category=="events" or category=="notices" or
        category=="pvp" or category=="other" or category=="craft" or category=="polls"
end
function A:Can(category)
    if not self:Active() then return false end
    if ns.Ranks and not self.account.guest and (category=="invite" or category=="block" or
        category=="roster" or category=="zone") then return ns.Ranks:Can(category) end
    return allowed(self:Role(),self.account.flags,category=="block" and "invite" or category)
end
function A:Peer(name)
    if not self:Active() or type(name)~="string" then return end
    local p=self.online[name:lower()]
    if p and p.ready and not self.account.blocked[name:lower()] and not self.account.blocked[p.main:lower()]
        and now()-p.last<135 and (p.expires==0 or epoch()<p.expires) then return p end
end
function A:PeerCan(name,category)
    local p=self:Peer(name)
    if p and p.retired then return category=="manage" and p.role=="admin" end
    if ns.Ranks and p and p.role~="guest" and (category=="invite" or category=="block" or
        category=="roster" or category=="zone") then return ns.Ranks:Can(category,name) end
    return p and allowed(p.role,p.flags,category=="block" and "invite" or category) or false
end

-- A display name is optional, untrusted text. Count the supported visible
-- characters in Lua 5.1 without accepting escape codes or direction marks.
local function profileText(value,limit)
    if not plain(value) or type(value)~="string" or #value>3*limit or value:find("%c") then return end
    value=ns.Trim(value):gsub(" +"," ")
    if value=="" then return "" end
    local chars=value:gsub("\226\128[\152\153]","'") -- typographic apostrophes
        :gsub("\195[\128-\150\152-\182\184-\191]","a") -- Latin letters including umlauts
        :gsub("[\196-\200\206-\209][\128-\191]","a") -- extended Latin, Greek, Cyrillic
        :gsub("[\228-\233\235\236][\128-\191][\128-\191]","a") -- CJK and Hangul
        :gsub("\234[\176-\191][\128-\191]","a"):gsub("\237[\128-\158][\128-\191]","a")
    if #chars<=limit and chars:find("[a-zA-Z0-9]") and not chars:find("[^a-zA-Z0-9 '%-]") then return value end
end
function A:Nickname(value)
    return profileText(value,20)
end
function A:RankName(value)
    return profileText(value,24)
end
local function profileCharacter(name)
    return validName(name) and profileText(name,96)==name
end

-- Personal() is account-wide and scoped by realm, faction and network.
-- A renewed membership can restore display choices but never roles or keys.
local function saveDisplay(a)
    if a.guest or not ns.Model or not ns.Model.Personal then return end
    local personal=ns.Model:Personal()
    local profile=a.profile
    if profile.nickname or profile.displayMain then
        personal.display={nickname=profile.nickname,displayMain=profile.displayMain}
    else
        personal.display=nil
    end
end
local function restoreProfile(a,current)
    local saved=type(a.profile)=="table" and a.profile or {}
    local display
    if not a.guest and ns.Model and ns.Model.Personal then
        display=ns.Model:Personal().display
        -- A partially restored character list can be present without its
        -- account settings. Saving/clearing a field updates both locations.
        if type(display)=="table" then
            if saved.nickname==nil or saved.nickname=="" then saved.nickname=display.nickname end
            if saved.displayMain==nil then saved.displayMain=display.displayMain end
        end
    end
    local characters,n={},0
    local function rememberOwn(name)
        if n>=128 or not profileCharacter(name) then return end
        local key=name:lower()
        if not characters[key] and not a.blocked[key] then characters[key]=name;n=n+1 end
    end
    rememberOwn(current)
    rememberOwn(a.main)
    if type(display)=="table" and display.displayMain==saved.displayMain then rememberOwn(display.displayMain) end
    if not a.guest and type(saved.characters)=="table" then
        if type(saved.displayMain)=="string" then rememberOwn(saved.characters[saved.displayMain:lower()]) end
        for _,name in pairs(saved.characters) do
            rememberOwn(name)
            if n>=128 then break end
        end
    end
    local nickname=A:Nickname(saved.nickname)
    local main=type(saved.displayMain)=="string" and characters[saved.displayMain:lower()]
    a.profile={characters=characters,nickname=nickname~="" and nickname or nil,displayMain=main or nil}
end
function A:ProfileCharacters()
    local names={}
    if not self:Active() then return names end
    for key,name in pairs(self.account.profile.characters) do
        if not self.account.blocked[key] then names[#names+1]=name end
    end
    table.sort(names,function(a,b)
        if a==self.name or b==self.name then return a~=b and a==self.name end
        return a:lower()<b:lower()
    end)
    return names
end
local function allowProfile(p,direction)
    return p and A:Can("roster") and A:PeerCan(p.name,"roster") and ns:Allows(p.home,"roster",direction)
end
-- A guild snapshot identifies its reporter, not the clients of all its
-- members. Only the player and a live, verified character can be marked.
function A:AddonStatus(name)
    if not plain(name) or type(name)~="string" then return false end
    if same(name,self.name) then return true,ns.VERSION end
    local peer=self.online[name:lower()]
    if allowProfile(peer,"receive") then return true,peer.version end
    return false
end
function A:Profile(name)
    if name==nil then name=self.name end
    if not plain(name) or type(name)~="string" then return nil,nil end
    local profile
    if same(name,self.name) then
        if self:Active() then profile=self.account.profile end
    else
        local peer=self.online[name:lower()]
        if peer and peer.profile and allowProfile(peer,"receive") then profile=peer.profile end
    end
    if profile then return profile.nickname,profile.displayMain end
    return nil,nil
end
function A:SetProfile(nickname,displayMain)
    if not self:Active() then return nil,L["No valid access"] end
    nickname=self:Nickname(nickname)
    if not nickname then return nil,L["Use up to 20 letters, numbers, spaces, hyphens or apostrophes for your nickname."] end
    local profile=self.account.profile
    if not plain(displayMain) then return nil,L["Choose a character you have logged in with on this network."] end
    if displayMain=="" then displayMain=nil end
    if displayMain~=nil then
        local key=type(displayMain)=="string" and displayMain:lower()
        if not profile.characters[key] or self.account.blocked[key] then
            return nil,L["Choose a character you have logged in with on this network."]
        end
        displayMain=profile.characters[key]
    end
    if nickname=="" then nickname=nil end
    if nickname==profile.nickname and displayMain==profile.displayMain then return true end
    profile.nickname,profile.displayMain=nickname,displayMain
    saveDisplay(self.account)
    -- Coalesce repeated saves before the next send, including explicit clears.
    for i=#self.outbox,1,-1 do
        if self.outbox[i].packet:sub(1,2)=="N|" then table.remove(self.outbox,i) end
    end
    for _,p in pairs(self.online) do
        p.profilePending=allowProfile(p,"send") or nil
        p.profileRetry=nil
    end
    ns:Changed()
    return true
end

function A:Password(room)
    if self:Active() and (room=="all" or room=="group" or room=="trade" and self:Can("craft")) then
        self.passwords=self.passwords or {}
        self.passwords[room]=self.passwords[room] or mac(self.chat,"room/"..room):sub(1,20)
        return self.passwords[room]
    end
end
function A:Status()
    if self.pending and self.pending.member then return L["Waiting for WoW to load your guild. Keep this window open."] end
    return self.problem or (self.pending and L["Redeeming invitation. The issuer must be online."])
        or (self:Active() and L["Access active"] or L["No valid access"])
end
function A:Members()
    if not self:Active() then return {} end
    local result,canManage={},self:Can("invite") or self:Can("block")
    for key,m in pairs(self.account.known) do
        if canManage or same(self.name,m.name) then
            local row=ns.Copy(m)
            row.blocked=self.account.blocked[key]==true
            if row.role=="member" or row.role=="officer" then
                local rank=ns.Ranks and ns.Ranks:For(row.name)
                row.role=(rank and rank.id=="officer" or not rank and self.account.officers[key]) and "officer" or "member"
            end
            result[#result+1]=row
        end
    end
    table.sort(result,function(a,b) return a.name:lower()<b.name:lower() end)
    return result
end
local function remember(a,name,main,role,expires)
    local key=name:lower()
    if a.known[key] or size(a.known)<2000 then
        a.known[key]={name=name,main=main,role=role,expires=expires}
    end
end
-- GuildLoomDB is shared by all characters. Keep network-specific choices
-- with the membership too, so another faction cannot discard these opt-outs.
function A:SavePreferences(c)
    if self.account and c.network==self.account.id then
        self.account.preferences={contacts=ns.Copy(c.contacts),sharing=ns.Copy(c.sharing),shareRoster=c.shareRoster,
            chatLabel=c.chatLabel}
    end
end
-- Keep this local preference with the membership when another network
-- becomes active. Do not copy all sharing rules on every keystroke.
function A:SetChatLabel(value)
    local label=ns:ChatLabel(value)
    if not label or ns.db.chatLabel==label or not self:Active() then return end
    ns.db.chatLabel=label
    if type(self.account.preferences)=="table" then
        self.account.preferences.chatLabel=label
    else
        self:SavePreferences(ns.db)
    end
    if ns.ChatStyle then ns.ChatStyle:RefreshEditor() end
end
local function config(a)
    local c=ns.Copy(ns.db)
    c.label,c.guilds,c.network,c.channel=a.label,ns.Copy(a.guilds),a.id,a.channel
    if ns.db.network~=a.id then
        c.contacts,c.chatLabel={},""
        if a.preferences~=nil then
            local p=a.preferences
            if type(p)~="table" then return end
            c.contacts,c.sharing,c.shareRoster=p.contacts,p.sharing,p.shareRoster
            c.chatLabel=ns:ChatLabel(p.chatLabel) or ""
        end
        if ns.recoveredSettings then c.shareRoster=false end
    end
    return ns:ValidateConfig(c)
end
function A:Matches(c)
    local a=self.account
    return self:Active() and c.network==a.id and c.channel==a.channel and table.concat(c.guilds,"\031")==table.concat(a.guilds,"\031")
end
local roles={admin=true,officer=true,member=true,twink=true,guest=true}
local function timestamp(value)
    return type(value)=="number" and value>=0 and value<10000000000 and value==math.floor(value)
end
-- Feedback routing is a single owner decision, separate from access roles.
-- An explicit clear keeps its revision so a delayed assignment cannot win.
local function validFeedback(a,name,revision)
    return timestamp(revision) and revision>0 and revision<=epoch()+300
        and (name==nil or (profileCharacter(name) and not same(name,a.owner)
            and (not ns:RegionalNames() or name:match("^%S+ %S+$"))))
end
local function clearBlockedFeedback(a)
    local f=a.feedback
    f.name=nil
    -- If an officer's block reached the owner's alt, the owner's next
    -- main login must still publish a strictly newer clear to other peers.
    if same(a.main,a.owner) then f.revision=math.max(epoch(),f.revision+1) end
end
local function restoreFeedback(a)
    local f=a.feedback
    if a.guest or type(f)~="table" or not validFeedback(a,f.name,f.revision) then
        a.feedback=nil
    elseif f.name and a.blocked[f.name:lower()] then
        clearBlockedFeedback(a)
    end
end
function A:FeedbackRecipient()
    if not self:Active() or self.account.guest then return nil end
    local f=self.account.feedback
    if f and f.name and not self.account.blocked[f.name:lower()] then return f.name end
    return nil
end
local function feedbackChanged()
    if ns.InboxUI then ns.InboxUI:Changed() end
    if ns.AccessUI then ns.AccessUI:Refresh() end
end
function A:SetFeedbackRecipient(name)
    if not self:Can("manage") or not plain(name) then return nil,L["Insufficient permissions or invalid character."] end
    local a=self.account
    if name~=nil then
        local full=ns:CanonicalName(name)
        local m=full and a.known[full:lower()]
        if not m or not same(m.main,m.name) or (m.role~="member" and m.role~="officer")
            or a.blocked[full:lower()] or m.expires~=0 then return nil,L["Select a known member."] end
        name=m.name
    end
    local previous=a.feedback
    if name==(previous and previous.name) then return true,L["Saved."] end
    local revision=math.max(epoch(),previous and previous.revision+1 or 1)
    if not validFeedback(a,name,revision) then return nil,L["Insufficient permissions or invalid character."] end
    a.feedback={name=name,revision=revision}
    for _,p in pairs(self.online) do
        if p.ready and p.role~="guest" then p.feedbackPending=true end
    end
    feedbackChanged()
    return true,L["Feedback recipient saved. Members receive the update when they connect to you."]
end
-- Validate nested SavedVariables before timers, member lists or pending
-- invitations can consume them. Leave a damaged profile in place for recovery.
local function validLists(a)
    if not timestamp(a.sequence) then return false end
    for _,field in ipairs({"blocked","officers","known","tickets","rules"}) do
        if type(a[field])~="table" then return false end
    end
    for _,list in ipairs({a.blocked,a.officers}) do
        for key,value in pairs(list) do
            if not validName(key) or value~=true then return false end
        end
    end
    for key,m in pairs(a.known) do
        if type(m)~="table" or not validName(m.name) or m.name:lower()~=key
            or not validName(m.main) or not roles[m.role] or not timestamp(m.expires) then return false end
    end
    for id,ticket in pairs(a.tickets) do
        if not hex(id,32) or type(ticket)~="table" or not validName(ticket.name)
            or not hex(ticket.key,64) or type(ticket.guest)~="boolean" or not timestamp(ticket.expires)
            or (ticket.issuer~=nil and not validName(ticket.issuer))
            or (ticket.discovery~=nil and (ticket.discovery~=true or not ticket.autoUntil))
            or ((ticket.autoUntil~=nil or ticket.autoGuild~=nil) and
                (not timestamp(ticket.autoUntil) or type(ticket.autoGuild)~="string" or ticket.guest))
            or (ticket.used~=nil and (not timestamp(ticket.used) or not hex(ticket.nonce,24))) then return false end
    end
    for id,rule in pairs(a.rules) do
        if type(rule)~="table" or (rule.kind~="O" and rule.kind~="B") or not validName(rule.name)
            or id~=rule.kind..rule.name:lower() or not validName(rule.author) or type(rule.value)~="boolean"
            or not timestamp(rule.time) then return false end
    end
    return true
end
-- Original GL4 proofs identify guilds by position. Keep those positions
-- forever. A zero is a later addition, identified independently of order.
local function validPolicy(a)
    if a.assistGuild~=nil and type(a.assistGuild)~="string" then return false end
    if a.policyRevision~=nil and not timestamp(a.policyRevision) then return false end
    for _,k in ipairs({"revokeOnLeave","discovery","memberDiscovery","suspended","mustBelong"}) do
        if a[k]~=nil and type(a[k])~="boolean" then return false end
    end
    local slots,last=a.guildSlots,0
    if slots==nil then return true end
    if type(slots)~="table" or size(slots)~=#a.guilds then return false end
    for i=1,#a.guilds do
        local n=slots[i]
        if not timestamp(n) or n>32 or (n>0 and n<=last) then return false end
        last=n==0 and 33 or n
    end
    return true
end
local function prepare(a)
    if type(a)~="table" or a.schema~=4 or type(a.flags)~="string" or not a.flags:match("^[01][01]$")
        or not timestamp(a.expires) or type(a.guilds)~="table" or type(a.home)~="string"
        or not validName(a.main) or not validName(a.owner) or not hex(a.first,64) or not hex(a.second,64)
        or type(a.guest)~="boolean" then return end
    if #a.guilds>32 or size(a.guilds)~=#a.guilds or not validLists(a) or not validPolicy(a) then return end
    for i=1,#a.guilds do if type(a.guilds[i])~="string" then return end end
    local key=a.guest and a.first or secret(a.first,a.second)
    local chat=a.guest and a.second or mac(key,"chat")
    if not hex(a.id,16) or (not a.guest and ownerID(key,a.owner)~=a.id) then return end
    if a.channel~="GL"..mac(chat,"channel"):sub(1,18) then return end
    local c=config(a)
    if not c then return end
    for _,g in ipairs(c.guilds) do if same(g,a.home) then return c,key,chat end end
end
function A:ResetOnline()
    if ns.Ranks then ns.Ranks:ResetSync() end
    self.online,self.challenges,self.outbox,self.rates,self.passwords,self.waiting={},{},{},{},nil,{}
    self.sessions={}
    if self.session then self.session=C.SHA256(self.session.."/reset/"..now()):sub(1,24) end
    self.nextPresence=0
end
function A:Activate(a,beforeCommit)
    local c,key,chat=prepare(a)
    if not c or not self.name or not self.scope or epoch()==0 then return nil,L["Invalid credentials or the game world is still loading."] end
    if a.disabled or (a.expires>0 and epoch()>=a.expires) or a.blocked[self.name:lower()] or a.blocked[a.main:lower()]
        or (a.guest and not same(self.name,a.main)) then return nil,L["Access is blocked, expired or tied to a different character."] end
    if a.suspended then
        if not ns.GuildPolicy or not ns.GuildPolicy:CanRestore(a) then
            return nil,L["Network access paused. Log in on your main after rejoining a listed guild."]
        end
        a.suspended=nil
    end
    if beforeCommit then beforeCommit() end
    -- Settings can override the title locally. Keep the invitation name
    -- independent and let an older officer learn it from the owner.
    if type(a.networkLabel)~="string" or #a.networkLabel>48 or a.networkLabel:find("[%c|]") or ns.Trim(a.networkLabel)=="" then
        a.networkLabel=c.label
    end
    self:ResetOnline()
    if ns.GuildJoin then ns.GuildJoin:Reset() end
    self.account,self.key,self.chat,self.pending,self.problem=a,key,chat,nil,nil
    self.store.accounts[self.scope]=a
    ns.db,GuildLoomDB=c,c
    if ns.Ranks then ns.Ranks:Start() end
    restoreFeedback(a)
    restoreProfile(a,self.name)
    saveDisplay(a)
    remember(a,self.name,a.main,self:Role(),a.expires)
    if ns.AccessChanged then ns:AccessChanged(true) end
    self:SavePreferences(ns.db)
    return true,L["Access active."]
end

local function newAccount(label,guilds,owner,main,home)
    return {schema=4,label=label,guilds=ns.Copy(guilds),owner=owner,main=main,home=home,guest=false,
        expires=0,flags="11",officers={},blocked={},known={},tickets={},rules={},sequence=0}
end
local function create(self,label,guilds,master,beforeCommit)
    local seed=goodMaster(master)
    if not seed then return nil,L["Use KeyGenerator.html or a password manager to generate 64 random hex digits."] end
    local c=ns.Copy(ns.db)
    c.label,c.guilds=label,guilds
    local checked,err=ns:ValidateConfig(c)
    if not checked then return nil,err end
    local actual=GetGuildInfo and GetGuildInfo("player")
    if not plain(actual) then return nil,L["Guild information is not available yet."] end
    for _,g in ipairs(checked.guilds) do
        if same(g,actual) then
            local a=newAccount(checked.label,checked.guilds,self.name,self.name,g)
            a.newRankSetup=not self.account
            if self.account and ns.Ranks and ns.Ranks.policy then
                -- A key rotation invalidates identities, not the owner's rank templates.
                a.ranks=ns.Copy(ns.Ranks.policy)
                a.ranks.assigned={}
            end
            a.networkLabel=self.account and self.account.networkLabel or checked.label
            a.policyRevision=1
            a.discovery=not self.account or self.account.discovery==true
            a.memberDiscovery=not self.account or self.account.memberDiscovery==true
            a.revokeOnLeave=self.account and self.account.revokeOnLeave or false
            a.first,a.second=mac(seed,"first"),mac(seed,"second")
            local key=secret(a.first,a.second)
            a.id=ownerID(key,a.owner)
            a.channel="GL"..mac(mac(key,"chat"),"channel"):sub(1,18)
            return self:Activate(a,beforeCommit)
        end
    end
    return nil,L["To create this network, you must belong to one of the listed guilds."]
end
function A:Create(label,guilds,master)
    local ready,err=self:EnsureSession()
    if not ready then return nil,err end
    if self:Active() then return nil,L["Leave your current network first."] end
    if self.pending then return nil,L["Redeeming invitation. The issuer must be online."] end
    return create(self,label,guilds,master)
end

-- Standard member invitations are reusable bearer credentials. Named invitations
-- carry only one component. The issuer releases the other to the named WoW
-- sender over a direct whisper, after verifying a fresh proof of possession.
local function guestKey(key,name,expires,flags)
    return mac(key,"guest/"..name:lower().."/"..expires.."/"..flags)
end
local function issue(self,kind,target,days,roster,events,automatic)
    local a=self.account
    local first,second,expires,flags=a.first,a.second,0,"11"
    if kind=="member" then target=""
    elseif kind=="guest" or kind=="personal" then
        target=ns:CanonicalName(target)
        if not validName(target) or same(target,self.name) or a.blocked[target:lower()]
            or (ns:RegionalNames() and not target:match("^%S+ %S+$")) then
            return nil,L["Enter another player's full character name."]
        end
        if size(a.tickets)>=500 then return nil,L["Too many pending invitations."] end
        if kind=="guest" then
            days=tonumber(days)
            if days~=0 and days~=1 and days~=7 then return nil,L["Invalid guest duration."] end
            expires=days==0 and 0 or epoch()+days*86400
            flags=(roster and "1" or "0")..(events and "1" or "0")
            first=guestKey(self.key,target,expires,flags)
        end
        a.sequence=a.sequence+1
        second=mac(self.key,table.concat({"ticket",self.name,target,epoch(),a.sequence,now()},"/"))
    else return nil,L["Unknown invitation type."] end
    -- Preserve the original invitation format whenever the list is unchanged.
    local positions,extended={},a.revokeOnLeave
    for i=1,#a.guilds do
        positions[i]=a.guildSlots and a.guildSlots[i] or i
        if positions[i]~=i then extended=true end
    end
    local mode=extended and (kind.."~"..(a.revokeOnLeave and "1" or "0").."~"..table.concat(positions,",")) or kind
    local data={mode,self.scope,a.id,a.channel,a.owner,self.name,target,self:Home(),expires,flags,first,second,a.networkLabel}
    for _,g in ipairs(a.guilds) do data[#data+1]=g end
    local raw=table.concat(data,"|")
    local digest=C.SHA256(raw):sub(1,32)
    if kind~="member" then
        local ticket={name=target,key=second,guest=kind=="guest",expires=expires}
        if automatic then
            ticket.autoGuild,ticket.autoUntil=automatic.home,epoch()+70
            ticket.discovery,ticket.issuer=automatic.discovery,self.name
        end
        a.tickets[digest]=ticket
    end
    return "GL4."..C.Encode(raw).."."..digest
end
function A:Invite(kind,target,days,roster,events)
    if not self:Can("invite") then return nil,L["Your network rank cannot issue invitations."] end
    return issue(self,kind,target,days,roster,events)
end
-- No reusable, guest or arbitrary personal keys for helpers. The applicant
-- must have just selected this particular offer, or used the named pin.
function A:GuildInvitation(sender,home,token)
    local g=ns.GuildJoin
    if not g or not self:Active() or same(self.name,sender) then return end
    local discovery=token~=nil
    if discovery and not g:Selected(sender,home,token) then return end
    if not g:MayIssue(sender,home,discovery) then return end
    return issue(self,"personal",sender,nil,nil,nil,{home=home,discovery=discovery or nil})
end
local function send(packet,target)
    if restricted() or not C_ChatInfo or not C_ChatInfo.SendAddonMessage or #packet>240 then return false end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,A.PREFIX,packet,"WHISPER",target)
    return ok and (result==0 or result==true)
end
function A:Queue(target,parts)
    if #self.outbox>=256 then return false end
    local packet=table.concat(parts,"|")
    if #packet>240 then return false end
    self.outbox[#self.outbox+1]={packet=packet,target=target,created=now()}
    return true
end
local function nonce()
    A.serial=(A.serial or 0)+1
    return C.SHA256(table.concat({A.name,epoch(),now(),A.serial,math.random(10000000,99999999)},"/")):sub(1,24)
end
local function validPending(self,t)
    if environment()==self.scope and same(self.name,ns:PlayerName())
        and (not t.auto or ns.GuildJoin:ValidClaim(t)) then return true end
    self:CancelClaim(L["Guild access changed. Check your guild and try again."])
    return false
end
function A:Claim()
    local t=self.pending
    if not validPending(self,t) then return end
    t.nextTry=now()+8
    t.issuerOffline=not t.auto and ns.GuildJoin and ns.GuildJoin:IssuerOffline(t.issuer,t.account.home)
    if t.issuerOffline then
        -- Keep the original deadline and nonce. WoW reports failed addon
        -- whispers to offline players as ordinary chat errors.
        self.problem=nil
        return false
    end
    local proof=mac(t.key,"claim/"..t.id.."/"..t.nonce)
    local sent=send(table.concat({"J",t.id,t.nonce,proof},"|"),t.issuer)
    self.problem=not sent and L["Waiting for a connection to redeem the invitation."] or nil
    return sent
end
-- Once a player cancels, a delayed confirmation must no longer grant access.
function A:CancelClaim(reason)
    if ns.GuildJoin and not self.account then ns.GuildJoin:Pause() end
    if self.pending then
        self.pending,self.problem=nil,reason
        if reason and ns.AccessUI then ns.AccessUI:Refresh() end
    end
end
local function tryMember(a)
    local actual=GetGuildInfo and GetGuildInfo("player")
    if plain(actual) and type(actual)=="string" and ns.Trim(actual)~="" then
        for _,g in ipairs(a.guilds) do
            if same(ns.Trim(actual),g) then
                a.home,a.mustBelong=g,true
                return A:Activate(a)
            end
        end
    else
        local native=IsInGuild and IsInGuild()
        if plain(native) and native then return false end
    end
    return nil,L["Redeem your member key on a character in a participating guild first. Guildless players can use personal invitations."]
end

function A:Join(code,automatic)
    local ready,err=self:EnsureSession()
    if not ready then return nil,err end
    if self:Active() then return nil,L["Already connected. Leave this network before switching."] end
    if self.pending then return nil,L["Redeeming invitation. The issuer must be online."] end
    local bad=L["This invitation is incomplete, invalid or outdated."]
    if type(code)~="string" or #code>8192 then return nil,bad end
    -- Line breaks from private copy/paste do not belong to the GL4 alphabet.
    code=code:gsub("%s","")
    if #code>4096 then return nil,bad end
    local encoded,id=code:match("^GL4%.([%w+/]+=*=*)%.([a-f0-9]+)$")
    if not encoded or #encoded%4~=0 or not hex(id,32) then return nil,bad end
    local ok,raw=pcall(C.Decode,encoded)
    if not ok or not raw or raw:find("[%c]") or C.Encode(raw)~=encoded or C.SHA256(raw):sub(1,32)~=id then return nil,bad end
    local f=split(raw,"|")
    if #f<14 or #f>45 or not hex(f[3],16) or not validName(f[5]) or not validName(f[6])
        or not f[9]:match("^%d+$") or #f[9]>10 or not f[10]:match("^[01][01]$") or not hex(f[11],64) or not hex(f[12],64) then return nil,bad end
    local kind,limit,map=f[1]:match("^(%a+)~([01])~([%d,]+)$")
    if kind then f[1]=kind end
    if automatic and (f[1]~="personal" or f[3]~=automatic.id or f[6]~=automatic.issuer
        or not same(f[8],automatic.guild)) then return nil,bad end
    if f[2]~=self.scope then return nil,L["This network belongs to a different region, game mode or faction."] end
    local guilds={}
    for i=14,#f do guilds[#guilds+1]=f[i] end
    local a=newAccount(f[13],guilds,f[5],self.name,f[8])
    if map then
        a.revokeOnLeave,a.guildSlots=limit=="1",split(map,",")
        for i,v in ipairs(a.guildSlots) do
            if not v:match("^%d%d?$") then return nil,bad end
            a.guildSlots[i]=tonumber(v)
        end
        if not validPolicy(a) then return nil,bad end
    end
    if automatic then a.mustBelong=true end
    a.id,a.channel,a.expires,a.flags,a.first=f[3],f[4],tonumber(f[9]),f[10],f[11]
    local c=config(a)
    if not c or (a.expires>0 and a.expires<=epoch()) then return nil,L["This invitation is invalid or has expired."] end
    if f[1]=="member" then
        if f[7]~="" or a.expires~=0 or f[10]~="11" then return nil,bad end
        a.second=f[12]
        local ok,reason=tryMember(a)
        if ok~=false then return ok,reason end
        -- A guilded character can log in before GetGuildInfo has a name.
        -- Wait locally, without sending the reusable credential to anyone.
        self.pending={member=true,account=a,started=now(),nextTry=now()+1}
        self.problem=nil
        if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
        return true,self:Status()
    end
    if f[1]~="personal" and f[1]~="guest" then return nil,bad end
    if not same(self.name,f[7]) then return nil,L["This key is tied to a different character."] end
    a.guest=f[1]=="guest"
    self.pending={auto=automatic,issuer=f[6],account=a,key=f[12],nonce=nonce(),id=id,started=now()}
    self.problem=nil
    if not self:Claim() then return self.pending~=nil,self:Status() end
    return true,L["Request sent. The issuer must be online to confirm the first login."]
end

function A:Redeem(sender,f)
    if #f~=4 or not self:Active() or not hex(f[2],32) or not hex(f[3],24) then return end
    local a=self.account
    local t=a.tickets[f[2]]
    if not t or not same(sender,t.name) or (t.expires>0 and t.expires<=epoch()) or a.blocked[sender:lower()] then return end
    if t.autoUntil then
        if t.autoUntil<epoch() or (t.issuer and t.issuer~=self.name) or not ns.GuildJoin
            or not ns.GuildJoin:MayIssue(sender,t.autoGuild,t.discovery) then return end
    elseif not self:Can("invite") then return end
    if t.used and (t.nonce~=f[3] or epoch()-t.used>60) then return end
    if not equal(f[4],mac(t.key,"claim/"..f[2].."/"..f[3])) then return end
    t.used,t.nonce=t.used or epoch(),f[3]
    local value=t.guest and self.chat or a.second
    local proof=mac(t.key,"accept/"..f[2].."/"..f[3].."/"..value)
    if t.autoUntil and a.discovery and a.memberDiscovery and not next(a.blocked) then
        -- Both pinned and selected guild enrollments can pass on help.
        -- The ticket has no block list. When there are exclusions, require
        -- a direct owner sync before enabling the next helper.
        send(table.concat({"M",f[2],f[3]},"|"),sender)
    end
    send(table.concat({"K",f[2],f[3],value,proof},"|"),sender)
end
function A:Accept(sender,f)
    local t=self.pending
    if not t or t.member or now()-t.started>=60 or not same(t.issuer,sender) or #f~=5 or f[2]~=t.id or f[3]~=t.nonce or not hex(f[4],64) then return end
    if not equal(f[5],mac(t.key,"accept/"..t.id.."/"..t.nonce.."/"..f[4])) then return end
    if not validPending(self,t) then return end
    t.account.second=f[4]
    if t.assist and t.auto then
        t.account.discovery,t.account.memberDiscovery=true,true
        t.account.assistGuild=t.auto.guild
    end
    local ok,msg=self:Activate(t.account,function()
        if t.auto and ns.Welcome and (ns.Welcome.step=="intro" or ns.Welcome.step=="options") then
            ns.Welcome.step,ns.Welcome.path="join","join"
        end
    end)
    if not ok then
        self.problem,self.pending=msg,nil
        if ns.AccessUI then ns.AccessUI:Refresh() end
    end
end

-- Mutual fresh challenges, keyed proofs bound to both WoW sender names.
-- Only this module can add a peer in a live 0.4 client. A channel member
-- or an advertised guild name alone never establishes a data route.
function A:Probe(target,force)
    if not self:Active() or not ns.db.shareRoster or restricted() then return false end
    target=ns:CanonicalName(target)
    if not target or same(target,self.name) or self.account.blocked[target:lower()] then return false end
    local k=target:lower()
    local last=self.challenges[k]
    if last and now()-last.time<12 then return true end
    local peer=self:Peer(target)
    if not force and peer and now()-peer.last<45 then return true end
    if not last and size(self.challenges)>=256 then return false end
    local n=nonce()
    local a=self.account
    local parts={"C",a.id,n,a.guest and "G" or "M",tostring(a.expires),a.flags,self.session}
    parts[8]=mac(self.key,"hello/"..self.name:lower().."|"..target:lower().."|"..table.concat(parts,"|")):sub(1,48)
    if not self:Queue(target,parts) then return false end
    self.challenges[k]={nonce=n,time=now()}
    return true
end
local function proofKey(a,name,kind,expiry,flags)
    if kind=="G" then
        if a.guest or not timestamp(expiry) or (expiry~=0 and (expiry<=epoch() or expiry>epoch()+604810))
            or not flags:match("^[01][01]$") then return end
        return guestKey(A.key,name,expiry,flags)
    end
    if (kind=="M" or kind=="T") and expiry==0 and flags=="11" then return A.key end
end
local function sign(key,from,to,f)
    return mac(key,"proof/"..from:lower().."|"..to:lower().."|"..table.concat(f,"|",1,8)):sub(1,48)
end
-- Keep proofs inside the whisper size limit even with long UTF-8 names.
local function guildRef(a,i)
    local n=a.guildSlots and a.guildSlots[i] or i
    if n~=0 then return tostring(n) end
    if A.refGuilds~=a.guilds then A.refGuilds,A.guildRefs=a.guilds,{} end
    if not A.guildRefs[i] then A.guildRefs[i]="g"..C.SHA256(a.guilds[i]:lower()):sub(1,16) end
    return A.guildRefs[i]
end
function A:Answer(sender,f)
    if #f~=8 or not hex(f[3],24) or not hex(f[7],24) then return end
    local a=self.account
    local key=proofKey(a,sender,f[4],tonumber(f[5]),f[6])
    if not key then return end
    if a.guest then
        -- Guests lack the member secret. Require a reply to our own guest
        -- challenge first, then answer the member with our scoped credential.
        if not self.online[sender:lower()] then
            if self:Probe(sender) then self.waiting[sender:lower()]=f end
            return
        end
    else
        local expected=mac(key,"hello/"..sender:lower().."|"..self.name:lower().."|"..table.concat(f,"|",1,7)):sub(1,48)
        if not equal(expected,f[8]) then return end
    end
    local home=self:Home()
    local idx
    for i,g in ipairs(a.guilds) do if home==g then idx=guildRef(a,i);break end end
    if not idx then return end
    local kind=a.guest and "G" or guild() and "M" or "T"
    local parts={"P",a.id,f[3],kind,tostring(a.expires),a.flags,tostring(idx),a.main}
    parts[9]=sign(key,self.name,sender,parts)
    -- If a logout notice was lost, a new login must not wait for the full
    -- peer timeout or inherit the previous character's outstanding transfers.
    local old=self.online[sender:lower()]
    if old and old.session and old.session~=f[7] then
        self:Drop(sender)
        old=nil
    end
    self.sessions[sender:lower()]=f[7]
    if old then old.session=f[7] end
    if self:Queue(sender,parts) and not old then self:Probe(sender) end
end
function A:Verify(sender,f)
    local k=sender:lower()
    local pending=self.challenges[k]
    if not pending or #f~=9 or pending.nonce~=f[3] or now()-pending.time>40 or not validName(f[8]) then return end
    local a=self.account
    local ref=f[7]
    if not ((ref:match("^[1-9]%d?$") and tonumber(ref)<=32) or (ref:sub(1,1)=="g" and hex(ref:sub(2),16))) then return end
    if a.blocked[f[8]:lower()] or (f[4]=="G" and not same(sender,f[8])) then return end
    local key=proofKey(a,sender,f[4],tonumber(f[5]),f[6])
    if not key or not equal(f[9],sign(key,sender,self.name,f)) then return end
    local home
    for i,g in ipairs(a.guilds) do if guildRef(a,i)==ref then home=g;break end end
    -- An offline member may still use a retired reference. Allow an
    -- authenticated account to catch up with the owner as a non-native alt.
    local retired=not home
    local owner=f[4]=="M" and same(sender,a.owner) and same(sender,f[8])
    if retired then
        if not owner and (not a.guildSlots or not self:Can("manage") or f[4]=="G") then return end
        home=a.home
    end
    if not self.online[k] and size(self.online)>=512 then return end
    self.challenges[k]=nil
    local role=f[4]=="G" and "guest" or owner and "admin" or (retired or f[4]=="T" or not same(sender,f[8])) and "twink"
        or a.officers[k] and "officer" or "member"
    local p={name=sender,main=f[8],home=home,role=role,flags=f[6],expires=tonumber(f[5]),last=now(),native=not retired and f[4]=="M"}
    local previous=self.online[k]
    p.session,p.retired=self.sessions[k],retired
    self.online[k]=p
    if self.waiting[k] then
        local request=self.waiting[k]
        self.waiting[k]=nil
        self:Answer(sender,request)
    end
    if previous and previous.ready and previous.retired==retired and previous.home==home and previous.native==p.native and previous.main==p.main then
        p.ready=true
        p.chess=previous.chess
        p.chessChanged=previous.chessChanged
        p.scorePending=previous.scorePending or previous.scoreRetry
        p.feedbackPending=previous.feedbackPending or previous.feedbackRetry
        p.feedbackSent=previous.feedbackSent
        p.profile,p.profilePending=previous.profile,previous.profilePending or previous.profileRetry
        p.version,p.versionPending=previous.version,previous.versionPending or previous.versionRetry
        p.policyPending=previous.policyPending or previous.policyRetry
        if ns.Transport.peers[sender] then ns.Transport.peers[sender].last=p.last end
    end
    self:Queue(sender,{"V",a.id})
end
local function chessAllowed(p)
    return p and A:Can("other") and A:PeerCan(p.name,"other")
        and (not ns.Plugins or not ns.Plugins.Permitted or ns.Plugins:Permitted("games",p.name))
        and ns:Allows(p.home,"other","send") and ns:Allows(p.home,"other","receive")
end
-- Leave unrelated GL4 traffic and office sharing intact. Use the regular
-- per-peer budget to announce a live toggle, even in a very large network.
function A:GamesChanged(enabled)
    for i=#self.outbox,1,-1 do
        local packet=self.outbox[i].packet
        if packet:sub(1,2)=="E|" or packet:match("^F|%x+|chess[01]$") then table.remove(self.outbox,i) end
    end
    for _,p in pairs(self.online) do
        p.scorePending,p.scoreRetry=nil,nil
        p.chessChanged=ns.ChessMatch and chessAllowed(p) and (enabled and ns.ChessMatch.ready and "chess1" or "chess0") or nil
        if enabled and ns.ChessStandings then ns.ChessStandings:OnConnect(p) end
    end
end
function A:Confirm(sender)
    local p=self.online[sender:lower()]
    if not p or now()-p.last>40 then return end
    if not p.ready then
        p.ready=true
        self:Queue(sender,{"V",self.account.id})
        if p.retired then
            -- Only exchange the guild list until both ends agree on a home.
            if ns.GuildPolicy then ns.GuildPolicy:Connected(p) end
            return
        end
        remember(self.account,sender,p.main,p.role,p.expires)
        if ns.Loot and ns.Loot.LinksChanged then ns.Loot:LinksChanged() end
        local t=ns.Transport
        if t.PeerArrived then t:PeerArrived(sender) end
        -- A disconnect can lose the old character's logout packet. Once
        -- the new session is verified, stop transfers to the previous one.
        for _,previous in pairs(self.online) do
            if previous~=p and previous.ready and same(previous.main,p.main) then
                if t.PeerLeft then t:PeerLeft(previous.name) end
                self:Drop(previous.name)
            end
        end
        t.peers[sender]={last=p.last,guild=p.home,confirmed=true,native=p.native}
        t.nextPublish=0
        -- Advertise support separately so older peers still understand V.
        -- This is a receiver capability, independent of the local mute setting.
        if ns.OfficerAlerts and not self.account.guest and p.native
            and ns:Allows(p.home,"roster","receive") then
            self:Queue(sender,{"F",self.account.id,"officer"})
        end
        if ns.ChessMatch and ns.ChessMatch.ready and chessAllowed(p) then
            self:Queue(sender,{"F",self.account.id,"chess1"})
        end
        if ns.ChessStandings then ns.ChessStandings:OnConnect(p) end
        if ns.LootSync then ns.LootSync:OnConnect(p) end
        if ns.RollSync and ns.RollSync.running then ns.RollSync:OnConnect(p) end
        self:SendRules(sender)
        if ns.GuildPolicy then ns.GuildPolicy:Connected(p) end
        if ns.Ranks then ns.Ranks:Connected(p) end
        if self.account.feedback and self:Can("manage") and p.role~="guest" then p.feedbackPending=true end
        self:Presence(sender)
        local profile=self.account.profile
        if profile.nickname or profile.displayMain then p.profilePending=true end
        if allowProfile(p,"send") then p.versionPending=true end
        ns:Changed()
        if ns.AccessUI then ns.AccessUI:Refresh() end
    end
end

-- Unaffiliated characters cannot replace a guild snapshot.
local function unitRow()
    local level=UnitLevel and UnitLevel("player")
    local _,class
    if UnitClass then _,class=UnitClass("player") end
    local zone
    if GetRealZoneText then zone=GetRealZoneText() end
    if not plain(zone) then return end
    if not zone and GetZoneText then zone=GetZoneText() end
    if not plain(level) or not plain(class) or not plain(zone) or type(level)~="number" or level<1 then return end
    local afk,dnd=UnitIsAFK and UnitIsAFK("player"),UnitIsDND and UnitIsDND("player")
    if not plain(afk) or not plain(dnd) then return end
    return level,class or "UNKNOWN",zone or "",dnd and "DND" or afk and "AFK" or "ONLINE"
end
function A:Presence(target)
    if not self:Can("roster") or not ns.db.shareRoster or (guild() and not self.account.guest) then return end
    local level,class,zone,status=unitRow()
    if not level then return end
    if not target then
        ns.Model:PersonalRow(self.name,self:Home(),self.account.main,self:Role(),level,class,zone,status)
    end
    for _,p in pairs(self.online) do
        if (not target or same(target,p.name)) and self:PeerCan(p.name,"roster") and ns:Allows(p.home,"roster","send") then
            local location=ns:Allows(p.home,"zone","send") and self:PeerCan(p.name,"zone") and zone or ""
            if #location>160 or location:find("[|%c]") then location="" end
            self:Queue(p.name,{"Y",self.account.id,level,class,status,location})
        end
    end
end
function A:Drop(name)
    local k=name:lower()
    self.online[k],self.challenges[k],self.sessions[k],self.waiting[k]=nil,nil,nil,nil
    ns.Transport.peers[name]=nil
    for i=#ns.Transport.queue,1,-1 do
        if same(ns.Transport.queue[i].target,name) then ns.Transport:DropBatch(i) end
    end
    for i=#self.outbox,1,-1 do
        if same(self.outbox[i].target,name) then table.remove(self.outbox,i) end
    end
    ns.RosterSync:Forget(name)
    ns.Model.individuals[k]=nil
    for key,s in pairs(ns.Model.snapshots) do
        if s.source=="remote" and same(s.reporter,name) then ns.Model.snapshots[key]=nil end
    end
    ns:Changed()
end
function A:Paused()
    if self.account or not self.scope or not self.store then return end
    local a=self.store.accounts[self.scope]
    if type(a)=="table" and a.suspended==true then return a end
end
function A:Leave(reason,keepMembership)
    if ns.GuildJoin then ns.GuildJoin:Leave() end
    self.pending=nil
    if self.account then
        if self:Active() then
            for _,p in pairs(self.online) do send("L|"..self.account.id,p.name) end
        end
        ns.ChatGuard:Leave()
        if not keepMembership then self.store.accounts[self.scope]=nil end
    elseif not keepMembership and self:Paused() then
        self.store.accounts[self.scope]=nil
    end
    self.account,self.key,self.chat=nil,nil,nil
    self.problem=type(reason)=="string" and reason or nil
    self:ResetOnline()
    if ns.AccessChanged then ns:AccessChanged(false) end
    return true,self.problem or L["You left the network. Your local data is still saved."]
end
function A:Rotate(master)
    if not self:Can("manage") then return nil,L["Only the administrator can rotate the key."] end
    local seed=goodMaster(master)
    if not seed or mac(seed,"first")==self.account.first then return nil,L["Use a new key with 64 hex digits."] end
    local old=self.account
    -- Keep the current rooms and peers until the new membership is valid.
    return create(self,ns.db.label,old.guilds,seed,function()
        for _,p in pairs(self.online) do send("X|"..old.id,p.name) end
        ns.ChatGuard:Leave()
    end)
end

-- Only direct, server-attributed messages from the owner may delegate.
local function applyRule(sender,kind,name,value,stamp)
    local a=A.account
    if not validName(name) or same(name,a.owner) or not timestamp(stamp) or stamp>epoch()+5 or stamp<1 then return end
    local k=name:lower()
    if kind~="O" and kind~="B" then return end
    if not same(sender,a.owner) then
        if kind=="O" then return end
        if ns.Ranks then
            if not ns.Ranks:CanBlock(name,not same(sender,A.name) and sender or nil) then return end
        elseif not a.officers[sender:lower()] or a.officers[k] then return end
    end
    local id=kind..k
    local old=a.rules[id]
    if old and (old.time>stamp or old.time==stamp and old.value==value) then return end
    if not old and size(a.rules)>=1500 then return end
    a.rules[id]={time=stamp,kind=kind,name=name,value=value,author=sender}
    if kind=="O" then
        a.officers[k]=value or nil
        if ns.Loot then ns.Loot:Changed() end
        local p=A.online[k]
        if p and p.native and same(p.main,p.name) then p.role=value and "officer" or "member" end
    else
        a.blocked[k]=value or nil
        if value and a.feedback and same(a.feedback.name,name) then
            -- An unblock never silently restores a previously revoked inbox.
            if A:Can("manage") then A:SetFeedbackRecipient(nil)
            else clearBlockedFeedback(a);feedbackChanged() end
        end
        if ns.Loot then ns.Loot:Changed() end
        local standings=ns.ChessStandingsUI
        if standings and standings.window and standings.window:IsShown() then standings:Refresh() end
        if value then
            for _,p in pairs(A.online) do
                if same(p.main,name) or same(p.name,name) then
                    A:Drop(p.name)
                elseif p.profile and same(p.profile.displayMain,name) then
                    p.profile.displayMain=nil
                    ns:DataChanged()
                end
            end
        end
        if a.profile.characters[k] and A:Active() then
            if value and same(a.profile.displayMain,name) then A:SetProfile(a.profile.nickname or "",nil) end
            if ns.UI and ns.UI.profile and ns.UI.profile:IsShown() then ns.UI.profile:RefreshCharacters() end
        end
    end
    if not A:Active() then
        -- Blocking one alt must not erase the main's membership or its block list.
        A:Leave(L["Access blocked."],a.blocked[A.name:lower()] and not a.blocked[a.main:lower()])
    end
    if ns.AccessUI then ns.AccessUI:Refresh() end
    if ns.Ranks and kind=="O" and A:Active() then ns.Ranks:Refresh() end
    return true
end
function A:SendRules(target)
    if not self:Can("block") then return end
    for _,r in pairs(self.account.rules) do
        if same(self.name,r.author) or (r.kind=="B" and self:Can("manage")) then
            self:Queue(target,{"R",self.account.id,r.kind,r.name,r.value and "1" or "0",r.time})
        end
    end
end
local function change(kind,name,value)
    name=ns:CanonicalName(name)
    if not A:Can(kind=="O" and "manage" or "block") or type(value)~="boolean" or not name or same(name,A.name) then
        return nil,L["Insufficient permissions or invalid character."]
    end
    local a=A.account
    local m=a.known[name:lower()]
    if not m or (kind=="O" and (m.role=="guest" or m.role=="twink" or a.blocked[name:lower()])) then
        return nil,L["Select a known member."]
    end
    local targets={}
    for _,p in pairs(A.online) do targets[#targets+1]=p.name end
    local stamp=epoch()
    if not applyRule(A.name,kind,name,value,stamp) then return nil,L["This change is not allowed or has already been saved."] end
    for _,target in ipairs(targets) do
        A:Queue(target,{"R",a.id,kind,name,value and "1" or "0",stamp})
    end
    return true,kind=="O" and L["Role saved."] or L["Access rule saved. Rotate the key to permanently exclude a member."]
end
function A:Block(name,value) return change("B",name,value) end
function A:RemoveOfficerGrant(name) return change("O",name,false) end
function A:Officer(name,value)
    if ns.Ranks and self:Can("manage") and type(name)=="string" and ns.Ranks.policy.assigned[name:lower()] and type(value)=="boolean" then
        return ns.Ranks:Assign(ns:CanonicalName(name),value and "officer" or ns.Ranks:Default())
    end
    local ok,msg=change("O",name,value)
    if ok and ns.Ranks then ns.Ranks:Log(self.name,name.." · "..(value and L["Officer"] or L["Member"])) end
    return ok,msg
end

function A:Receive(message,distribution,sender)
    if restricted() or not plain(message) or not plain(sender) or not plain(distribution) or (distribution~="WHISPER" and distribution~="GUILD") or
        type(message)~="string" or #message>240 or message:find("[%c]") then return end
    sender=ns:CanonicalName(sender)
    if not sender or same(sender,self.name) then return end
    local k=sender:lower()
    local rate=self.rates[k]
    if not rate or now()-rate.at>=1 then
        if not rate and size(self.rates)>=1024 then return end
        rate={at=now(),n=0};self.rates[k]=rate
    end
    rate.n=rate.n+1
    if rate.n>16 then return end
    local f=split(message,"|")
    if distribution=="GUILD" then
        if ns.GuildJoin and f[1]=="Q" then ns.GuildJoin:Query(sender,f) end
        return
    end
    if ns.GuildJoin then
        if f[1]=="W" then ns.GuildJoin:Advert(sender,f);return end
        if f[1]=="U" then ns.GuildJoin:Offer(sender,f);return end
        if f[1]=="D" then ns.GuildJoin:Receive(sender,f);return end
    end
    if f[1]=="M" then
        local t=self.pending
        if #f==3 and t and t.auto and t.issuer==sender and t.id==f[2] and t.nonce==f[3] then
            t.assist=true
        end
        return
    end
    if f[1]=="K" then self:Accept(sender,f);return end
    if not self:Active() or self.account.blocked[k] then return end
    if f[1]=="J" then self:Redeem(sender,f);return end
    if self.account.id~=f[2] or not ns.db.shareRoster then return end
    if f[1]=="C" then self:Answer(sender,f);return end
    if f[1]=="P" then self:Verify(sender,f);return end
    if f[1]=="V" and #f==2 then self:Confirm(sender);return end
    local p=self:Peer(sender)
    if not p then return end
    if f[1]=="I" and ns.GuildPolicy then ns.GuildPolicy:Receive(p,f);return end
    if p.retired then return end
    if f[1]=="Z" and ns.Ranks then ns.Ranks:Receive(p,f);return end
    if f[1]=="E" and ns.ChessStandings then
        ns.ChessStandings:Receive(p,f)
    elseif f[1]=="H" and #f==4 and not self.account.guest and same(sender,self.account.owner)
        and self:PeerCan(sender,"manage") and f[3]:match("^[1-9]%d*$") then
        local a,revision,name=self.account,tonumber(f[3]),f[4]~="" and f[4] or nil
        if not validFeedback(a,name,revision) or (a.feedback and revision<=a.feedback.revision) then return end
        if name and a.blocked[name:lower()] then name=nil end
        a.feedback={name=name,revision=revision}
        feedbackChanged()
    elseif f[1]=="N" and #f==4 and allowProfile(p,"receive") then
        -- The WoW whisper sender is the only subject. Older clients ignore N.
        local nickname=self:Nickname(f[3])
        local main=f[4]~="" and f[4] or nil
        if not nickname or (main and (not profileCharacter(main) or (p.role=="guest" and not same(main,sender)))) then return end
        if main and self.account.blocked[main:lower()] then main=nil end
        if nickname=="" then nickname=nil end
        local previous=p.profile
        if (previous and previous.nickname)==nickname and (previous and previous.displayMain)==main then return end
        p.profile=(nickname or main) and {nickname=nickname,displayMain=main} or nil
        ns:DataChanged()
    elseif f[1]=="F" and #f==5 and f[3]=="version" and p.session==f[4] and not p.version
        and #f[5]<=14 and f[5]:match("^%d+%.%d+%.%d+$") and not ("."..f[5]):match("%.0%d")
        and allowProfile(p,"receive") then
        -- Self-reported once per login. Never trust a delayed capability
        -- from the character's previous session or use it for permissions.
        p.version=f[5]
        local peer=ns.Transport.peers[p.name]
        if peer then peer.version=p.version end
        ns:DataChanged()
    elseif f[1]=="F" and #f==3 and (f[3]=="chess1" or f[3]=="chess0") and self:PeerCan(sender,"other") then
        -- Remember capabilities even if our own lobby is closed. This lets
        -- older clients be discovered when Games is enabled after login.
        local previous=p.chess
        p.chess=f[3]=="chess1"
        if not p.chess then p.scorePending,p.scoreRetry=nil,nil end
        if ns.ChessMatch and ns.ChessMatch.ready and p.chess~=previous then
            if p.chess and ns.ChessStandings then ns.ChessStandings:OnConnect(p) end
            -- Coalesce a burst of capabilities into one lobby refresh.
            if not ns.ChessMatch.game then self.chessLobbyChanged=true end
        end
    elseif f[1]=="F" and #f==3 and f[3]=="officer" and p.role~="guest" and self:PeerCan(sender,"roster") then
        local peer=ns.Transport.peers[sender]
        if peer and not peer.officerFlags then
            peer.officerFlags=true
            ns.Transport.nextPublish=0
        end
    elseif f[1]=="Y" and #f==6 and not p.native and self:Can("roster") and self:PeerCan(sender,"roster")
        and ns:Allows(p.home,"roster","receive") then
        ns.Model:PersonalRow(sender,p.home,p.main,p.role,tonumber(f[3]),f[4],self:Can("zone") and ns:Allows(p.home,"zone","receive") and f[6] or "",f[5])
    elseif f[1]=="R" and #f==6 and (f[5]=="1" or f[5]=="0") and self:PeerCan(sender,"block") then
        applyRule(sender,f[3],f[4],f[5]=="1",tonumber(f[6]))
    elseif f[1]=="L" and #f==2 then
        if ns.Transport.PeerLeft then ns.Transport:PeerLeft(p.name) end
        self:Drop(p.name)
    elseif f[1]=="X" and #f==2 and same(sender,self.account.owner) then self:Leave(L["The network key has changed. Redeem a new invitation."]) end
end

function A:Tick()
    local t=now()
    if self.loading then
        if t<self.retryAt then return end
        self.retryAt=t+1
        local active=self:Restore()
        if not active and not self.loading then
            if ns.Welcome then ns.Welcome:OnLogin() else ns.AccessUI:Open() end
        end
        return
    end
    if not self.account and not self.pending and not restricted() then
        local saved=self:Paused()
        if saved then
            if t>=(self.resumeAt or 0) then
                self.resumeAt=t+5
                if self.scope==environment() and ns.GuildPolicy and ns.GuildPolicy:CanRestore(saved) then self:Activate(saved) end
            end
        elseif ns.GuildJoin then ns.GuildJoin:Tick(t,send,nonce) end
    end
    if self.pending and self.pending.member then
        local job=self.pending
        if not validPending(self,job) then return end
        if t<job.nextTry then return end
        job.nextTry=t+1
        local ok,reason=tryMember(job.account)
        if ok==false and t-job.started<20 then return end
        if not ok then
            self.pending=nil
            self.problem=reason or L["Guild information is not available yet."]
            if ns.AccessUI then ns.AccessUI:Refresh() end
        end
        return
    elseif self.pending then
        if t-self.pending.started>=60 then
            self.pending=nil
            self.problem=L["No confirmation received. Make sure the issuer is online and the code is unused."]
            if ns.AccessUI then ns.AccessUI:Refresh() end
        elseif t>=self.pending.nextTry and not restricted() then self:Claim() end
    end
    if self.account and not self:Active() then
        -- A transient faction change during loading must not erase the
        -- membership and profile stored for the original scope.
        if self.scope~=environment() then return end
        self:Leave(L["Access expired or blocked."]);return
    end
    if self:Active() and not restricted() then
        local b=self.outbox[1]
        if b then
            -- A chat pause may outlive the queue TTL. Regenerate the latest
            -- preference (including a clear) if the same peer is still online.
            local kind=b.packet:sub(1,1)
            local profilePeer=kind=="N" and self.online[b.target:lower()]
            local packet=b.packet
            if kind=="Y" and not self:PeerCan(b.target,"zone") then packet=packet:gsub("[^|]*$","") end
            if kind=="Z" and (not ns.Ranks or not ns.Ranks:AllowQueued(b)) then packet=nil end
            if kind=="I" and not (ns.GuildPolicy and ns.GuildPolicy:AllowQueued(b,t)) then packet=nil end
            local versionPacket=kind=="F" and packet:find("|version|",1,true)
            local versionPeer=versionPacket and self.online[b.target:lower()]
            local feedbackPeer=kind=="H" and self:Peer(b.target)
            if kind=="H" then
                local f=self.account.feedback
                if feedbackPeer and t-b.created>35 then feedbackPeer.feedbackPending=true end
                -- Recheck the assignment at send time, even after a chat pause.
                if not feedbackPeer or feedbackPeer.role=="guest" or not self:Can("manage") or not f
                    or packet~=table.concat({"H",self.account.id,f.revision,f.name or ""},"|") then packet=nil end
            end
            local scorePeer=kind=="E" and self.online[b.target:lower()]
            if kind=="E" then
                packet=ns.ChessStandings and ns.ChessStandings:Packet(scorePeer)
                if scorePeer and t-b.created>35 then scorePeer.scorePending=true end
            end
            if profilePeer and t-b.created>35 then profilePeer.profilePending=true end
            if versionPeer and t-b.created>35 then versionPeer.versionPending=true end
            if t-b.created>35 or ((kind=="D" or kind=="W") and not ns.GuildJoin:AllowQueued(b))
                or (kind=="Y" and not self:PeerCan(b.target,"roster"))
                or (versionPacket and not allowProfile(versionPeer,"send"))
                or (kind=="F" and packet:match("|chess[01]$") and not chessAllowed(self:Peer(b.target)))
                or (kind=="N" and not allowProfile(profilePeer,"send"))
                or not packet then table.remove(self.outbox,1)
            elseif send(packet,b.target) then
                if feedbackPeer then feedbackPeer.feedbackSent=self.account.feedback.revision end
                table.remove(self.outbox,1)
            else
                b.retries=(b.retries or 0)+1
                if b.retries>3 then
                    if kind=="I" and ns.GuildPolicy then ns.GuildPolicy:Retry(b) end
                    -- Wait for the next peer verification before retrying a failed update.
                    if profilePeer then profilePeer.profileRetry=true end
                    if versionPeer then versionPeer.versionRetry=true end
                    if feedbackPeer then feedbackPeer.feedbackRetry=true end
                    if scorePeer then scorePeer.scoreRetry=true end
                    table.remove(self.outbox,1)
                end
            end
        end
    end
    if ns.Ranks and self.account and not restricted() then ns.Ranks:Tick(t) end
    if t<(self.nextCheck or 0) then return end
    self.nextCheck=t+1
    if self.chessLobbyChanged then
        self.chessLobbyChanged=nil
        local ui=ns.ChessUI
        if ui and ui.window and ui.window:IsShown() and not ns.ChessMatch.game then ui:Refresh() end
    end
    for k,r in pairs(self.rates) do if t-r.at>=20 then self.rates[k]=nil end end
    for k,p in pairs(self.challenges) do if t-p.time>=40 then self.challenges[k],self.waiting[k]=nil,nil end end
    if not self:Active() then return end
    if ns.GuildPolicy then
        ns.GuildPolicy:CheckDeparture(t)
        if not self:Active() then return end
    end
    for id,ticket in pairs(self.account.tickets) do
        if (ticket.autoUntil and epoch()>ticket.autoUntil) or (ticket.used and epoch()-ticket.used>60) or (ticket.expires>0 and epoch()>=ticket.expires) then self.account.tickets[id]=nil end
    end
    for _,p in pairs(self.online) do
        if (p.ready and not self:Peer(p.name)) or (not p.ready and t-p.last>40) then
            self:Drop(p.name)
        elseif p.feedbackPending and #self.outbox<32 and not restricted() then
            local f=self.account.feedback
            if f and self:Can("manage") and p.role~="guest" then
                self:Queue(p.name,{"H",self.account.id,f.revision,f.name or ""})
            end
            p.feedbackPending=nil
        elseif p.profilePending and #self.outbox<32 and not restricted() then
            -- Reserve queue capacity for access proofs and roster traffic.
            if allowProfile(p,"send") then
                local profile=self.account.profile
                self:Queue(p.name,{"N",self.account.id,profile.nickname or "",profile.displayMain or ""})
            end
            p.profilePending=nil
        elseif p.chessChanged and #self.outbox<32 and not restricted() then
            if chessAllowed(p) then self:Queue(p.name,{"F",self.account.id,p.chessChanged}) end
            p.chessChanged=nil
        elseif p.scorePending and ns.ChessStandings and #self.outbox<32 and not restricted() then
            ns.ChessStandings:Queue(p)
        elseif p.versionPending and #self.outbox<32 and not restricted() then
            -- Optional capability, behind roster, profile and game traffic.
            -- Previous releases ignore it and still complete the GL4 handshake.
            if allowProfile(p,"send") then
                self:Queue(p.name,{"F",self.account.id,"version",self.session,ns.VERSION})
            end
            p.versionPending=nil
        elseif p.policyPending and ns.GuildPolicy and #self.outbox<32 and not restricted() then
            ns.GuildPolicy:Queue(p)
        end
    end
    if not restricted() and t>=(self.nextPresence or 0) then
        self.nextPresence=t+35
        self:Presence()
    end
end
function A:Start()
    if self.started then return self:Active() end
    self.started=true
    self.sessions={}
    if type(GuildLoomAccess)~="table" then GuildLoomAccess={} end
    self.store=GuildLoomAccess
    if type(self.store.accounts)~="table" then self.store.accounts={} end
    ns.ChatGuard:Migrate()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix,self.PREFIX) end
    if C_Timer and C_Timer.NewTicker then self.timer=C_Timer.NewTicker(.125,function() A:Tick() end)
    elseif CreateFrame then
        self.timer=CreateFrame("Frame")
        self.timer:SetScript("OnUpdate",function() A:Tick() end)
    end
    if not C then self.problem=L["The game world or access module is unavailable. Try /reload."];return end
    local ok,digest=pcall(C.HMAC,string.rep(string.char(11),20),"Hi There")
    if not ok or digest~="b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7" then
        self.problem=L["The local key check failed. Access remains locked."]
        return false
    end
    self.verified=true
    self.loading,self.retryAt=now()+20,now()+1
    return self:Restore()
end
-- Recheck after the bounded login retry window. A late saved membership
-- must be restored before Create or Join can replace the active profile.
function A:EnsureSession()
    if not self.verified then return nil,self.problem or L["The local key check failed. Access remains locked."] end
    if not self.session then self:Restore() end
    if not self.session then return nil,self.problem or L["The game world is still loading."] end
    local scope,err=environment()
    if not scope or scope~=self.scope then return nil,err or L["This network belongs to a different region, game mode or faction."] end
    if epoch()==0 then return nil,L["Server time unavailable. Try again in a moment."] end
    if self:Paused() then
        return nil,L["Network access paused. Log in on your main after rejoining a listed guild."]
    end
    return true
end
function A:Restore()
    if not self.verified or self.session then return self:Active() end
    local scope,err=environment()
    local name=ns:PlayerName()
    if not scope or not name or epoch()==0 then
        if self.loading and now()>=self.loading then self.loading=nil end
        self.problem=err or (not name and L["Character name unavailable. Try again after entering the world."])
            or L["Server time unavailable. Try again in a moment."]
        return false
    end
    self.loading,self.problem=nil,nil
    self.scope,self.name=scope,name
    self.session=nonce()
    local saved=self.store.accounts[self.scope]
    if saved then
        local ok,err=self:Activate(saved)
        if not ok then self.problem=err end
        return ok
    end
    return false
end
function A:OnEvent(event,...)
    if event=="PLAYER_ENTERING_WORLD" and self.verified and not self.session and not self.loading then
        self:Restore()
        if ns.AccessUI then ns.AccessUI:Refresh() end
    elseif event=="GUILD_ROSTER_UPDATE" and self.pending and self.pending.issuerOffline then
        -- Coalesce bursts but catch a returning issuer shortly before expiry.
        self.pending.nextTry=math.min(self.pending.nextTry,now()+.5)
    elseif event=="CHAT_MSG_ADDON" then
        local prefix,message,distribution,sender=...
        if plain(prefix) and prefix==self.PREFIX then self:Receive(message,distribution,sender) end
    elseif event=="PLAYER_LOGOUT" then
        if self:Active() and ns.db.shareRoster then
            for _,p in pairs(self.online) do send("L|"..self.account.id,p.name) end
        end
        ns.ChatGuard:Leave()
    elseif event=="ZONE_CHANGED_NEW_AREA" or event=="ZONE_CHANGED" or event=="PLAYER_LEVEL_UP"
        or event=="PLAYER_FLAGS_CHANGED" or event=="PLAYER_GUILD_UPDATE" then
        self.nextPresence=now()+1
    end
end
