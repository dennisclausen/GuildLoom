-- Independent transport integration tests. Each simulated WoW client loads its
-- own namespace and globals. Real GL4 challenges precede all roster traffic.
local checks = 0
local function check(condition, message)
    checks = checks + 1
    assert(condition, message)
end
local function size(value)
    local n = 0
    for _ in pairs(value) do n = n + 1 end
    return n
end
local function loadIn(path, env, ns)
    local chunk, err
    if setfenv then
        chunk, err = loadfile(path)
        if chunk then setfenv(chunk, env) end
    else
        chunk, err = loadfile(path, "t", env)
    end
    assert(chunk, err)
    chunk("GuildLoom", ns)
end

-- The hashing library has no client state. Reuse its lookup tables.
local library = {}
loadIn("GuildLoom/Crypto.lua", _G, library)
local function worldNew(discovery)
    local world = { now = 100, clients = {}, messages = {}, sent = {}, discovery = discovery }
    function world:Deliver()
        local messages = self.messages
        self.messages = {}
        for _, message in ipairs(messages) do
            if not self.drop or not self.drop(message) then
                for _, receiver in ipairs(self.clients) do
                    if receiver.active and receiver.full:lower() == message.target:lower() then
                        receiver.ns.Access:OnEvent("CHAT_MSG_ADDON", message.prefix,
                            message.packet, message.distribution, message.from.full)
                        receiver.ns.Transport:OnEvent("CHAT_MSG_ADDON", message.prefix,
                            message.packet, message.distribution, message.from.full)
                    end
                end
            end
        end
    end
    function world:Advance(seconds)
        local steps = math.ceil(seconds / 0.125)
        for _ = 1, steps do
            self.now = self.now + 0.125
            for _, client in ipairs(self.clients) do
                if client.active then
                    for _, tick in ipairs(client.tickers) do tick() end
                end
            end
            self:Deliver()
        end
    end
    function world:Add(name, guild, roster, contacts, overrides)
        local client = { world = self, name = name, full = name .. "-TestRealm", guild = guild,
            roster = roster, tickers = {}, active = true, joined = false, lines = {}, chatCalls = 0, sounds = {}, soundAttempts = {} }
        local env = setmetatable({}, { __index = _G })
        client.env = env
        env._G = env
        env.GuildLoomAccess = {}
        env.UnitFactionGroup = function() return "Horde" end
        env.GetTime = function() return world.now end
        env.GetServerTime = function() return math.floor(world.now + 1000000) end
        env.GetNormalizedRealmName = function() return "TestRealm" end
        env.GetRealmName = env.GetNormalizedRealmName
        env.UnitFullName = function() return client.name, "TestRealm" end
        env.UnitName = env.UnitFullName
        env.GetGuildInfo = function() return client.guild end
        env.GetNumGuildMembers = function() return #client.roster end
        env.GetGuildRosterInfo = function(index)
            local row = client.roster[index]
            if not row then return end
            return row.name, row.rankName or "Member", row.rankIndex == nil and 4 or row.rankIndex, row.level, row.class, row.zone, "", "",
                row.online ~= false, row.status or 0, row.class
        end
        env.PlaySoundFile = function(path, channel)
            assert(path == "Interface\\AddOns\\GuildLoom\\Media\\Achtung.ogg", "officer alert used the wrong sound asset")
            assert(channel == "SFX", "officer alert must respect the SFX channel")
            client.soundAttempts[#client.soundAttempts + 1] = { path = path, channel = channel, at = world.now }
            if client.soundThrow then error("audio API unavailable") end
            if client.soundFail then return false end
            client.sounds[#client.sounds + 1] = { path = path, channel = channel, at = world.now }
            return true, #client.sounds
        end
        env.issecretvalue = function(value) return type(value) == "table" and value.secret == true end
        env.C_GuildInfo = { GuildRoster = function() client.rosterRequests = (client.rosterRequests or 0) + 1 end }
        env.DEFAULT_CHAT_FRAME = {
            AddMessage = function(_, line) client.lines[#client.lines + 1] = line end,
            AddChannel = function() end,
            GetID = function() return 1 end,
        }
        env.JoinPermanentChannel = function() error("permanent channel join") end
        env.JoinTemporaryChannel = function(channel,password)
            assert(channel == client.ns.db.channel and #password>=16, "expected a private channel")
            client.password = password
            client.joinAttempts = (client.joinAttempts or 0) + 1
            if not client.delayJoin then client.joined = true end
        end
        env.LeaveChannelByName = function() client.joined = false end
        env.SetChannelPassword = function(channel,password)
            assert(channel == client.ns.db.channel and password == client.password)
        end
        env.GetChannelName = function(channel) return client.joined and channel==client.ns.db.channel and 7 or 0 end
        env.GetNumDisplayChannels = function() return client.joined and 1 or 0 end
        env.GetChannelDisplayInfo = function()
            local names = client.memberNames or world.memberNames
            return client.ns.db.channel, false, false, 7, world.discovery and (names and #names or #world.clients) or 1, true
        end
        env.SetSelectedDisplayChannel = function()
            client.selectionRequests = (client.selectionRequests or 0) + 1
        end
        env.ChatFrameUtil = { OpenChat = function(text) client.openedChat = text end }
        env.SendChatMessage = function() client.chatCalls = client.chatCalls + 1 end
        env.C_ChatInfo = {
            RegisterAddonMessagePrefix = function() return 0 end,
            InChatMessagingLockdown = function() return client.blocked == true end,
            AreOutgoingAddonChatMessagesRestricted = function() return client.blocked == true end,
            GetChannelRosterInfo = function(_, index)
                client.channelReads = (client.channelReads or 0) + 1
                if world.now < (client.rosterReadyAt or 0) or (client.selectionRequests or 0) < (client.requiredSelections or 0) then return end
                local names = client.memberNames or world.memberNames
                if not world.discovery then return client.name, true end
                if names then return names[index], index==1 end
                return world.clients[index] and world.clients[index].name, index==1
            end,
            SendAddonMessage = function(prefix, packet, distribution, target)
                assert(distribution == "WHISPER" and target, "network traffic must be private")
                assert(type(packet) == "string" and #packet <= 240, "outgoing packet exceeds wire limit")
                if client.sendResult and client.sendResult ~= 0 then return client.sendResult end
                local message = { from = client, prefix = prefix, packet = packet,
                    distribution = distribution, target = target }
                world.sent[#world.sent + 1] = message
                world.messages[#world.messages + 1] = message
                return 0
            end,
        }
        env.C_Timer = { NewTicker = function(interval, callback)
            assert(interval == 0.125)
            client.tickers[#client.tickers+1] = callback
            return {}
        end }
        local ns = {Crypto=library.Crypto}
        client.ns = ns
        for _, module in ipairs({ "Locale", "Core", "OfficerAlerts", "Access", "ChatGuard", "Emoji",
            "Protocol", "Model", "RosterSync", "Transport" }) do
            loadIn("GuildLoom/" .. module .. ".lua", env, ns)
        end
        env.GuildLoomDB = dofile("tests/network-fixture.lua")(ns.Copy(ns.DEFAULTS))
        for key, value in pairs(overrides or {}) do env.GuildLoomDB[key] = value end
        assert(ns:Initialize())
        ns.Access:Start()
        if not self.invite then
            assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline transport fixture")))
            self.invite = assert(ns.Access:Invite("member"))
        else
            assert(ns.Access:Join(self.invite))
        end
        assert(ns.Access:Active() and ns.Access:Can("roster"))
        -- Joining an invitation resets the previous network's contacts.
        ns.db.contacts = contacts or {}
        self.clients[#self.clients + 1] = client
        return client
    end
    function world:Start()
        for _, client in ipairs(self.clients) do client.ns.Transport:Start() end
        for _, client in ipairs(self.clients) do client.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE") end
    end
    return world
end

local function row(name, level, class, zone, status, rankName, rankIndex)
    return { name = name, level = level or 30, class = class or "MAGE",
        zone = zone or "Westfall", status = status or 0, rankName = rankName, rankIndex = rankIndex }
end
local function modelCount(client, guild)
    return #client.ns.Model:Rows(nil, guild, client.world.now)
end
local function packet(client, kind, fields, network)
    return assert(client.ns.Protocol.Encode(network or client.ns.db.network, kind, fields))
end
local function receive(client, sender, kind, fields, network, distribution)
    client.ns.Transport:Receive(packet(client, kind, fields, network), distribution or "WHISPER", sender.full)
end

if ...=="benchmark" then return worldNew,row end

-- End-to-end discovery: each roster includes a character with no addon client.
do
    local world = worldNew(true)
    local a = world:Add("Alice Story", "stories", {
        row("Alice Story", 40, "MAGE", "Westfall"), row("Silent Story", 21, "PRIEST", "Stormwind", 1),
    })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", {
        row("Birgit Garden", 42, "DRUID", "Duskwood", 2), row("Silent Garden", 11, "WARRIOR", "Elwynn"),
    })
    b.ns.VERSION="11.22.33"
    world:Start()
    world:Advance(8)
    check(modelCount(a, b.guild) == 2, "discovery must deliver the entire foreign roster")
    check(modelCount(b, a.guild) == 2, "foreign roster must flow in both directions")
    check(a.ns.Model:Summary(world.now).fresh == 2, "both guilds must have fresh snapshots")
    local foreign = a.ns.Model:Rows(nil, b.guild, world.now)
    check(foreign[1].status == "DND" and foreign[1].zone == "Duskwood", "status and zone must survive the wire")
    local own,localVersion=a.ns.Access:AddonStatus(a.full)
    local active,version=a.ns.Access:AddonStatus(b.full:lower())
    check(own and localVersion==a.ns.VERSION and active and version==b.ns.VERSION
        and a.ns.Transport.peers[b.full].version==version,"each character reports its own running version")
    check(not a.ns.Access:AddonStatus("Silent Story-TestRealm") and not a.ns.Access:AddonStatus(foreign[2].name),
        "neither local nor remote roster entries inherit the reporter's badge")
    check(a.ns.Transport:OpenChat("Hallo") and a.openedChat == "/7 Hallo", "chat must use native channel input")
    local line="Good run! ❤️ :joy: :)"
    check(a.ns.Transport:OpenChat(line) and a.openedChat=="/7 Good run! :heart: :joy: :)", "only shortcodes go into the native draft")
    local full=string.rep("x",244).." 👍"
    check(a.ns.Transport:OpenChat(full) and a.openedChat=="/7 "..full,"expansion cannot truncate a draft with its channel prefix")
    a.ns.db.chatEmoji=false
    check(a.ns.Transport:OpenChat(line) and a.openedChat=="/7 "..line,"disabled emoji leave native text alone")
    a.ns.db.chatEmoji=true
    check(a.chatCalls == 0 and b.chatCalls == 0, "no automatic plain-text chat may be sent")
    b.roster = { row("Birgit Garden", 43, "DRUID", "Ironforge") }
    b.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    b.ns.Transport:Publish()
    world:Advance(15)
    check(modelCount(a, b.guild) == 1, "complete replacement must remove logged-out foreign members")
    foreign = a.ns.Model:Rows(nil, b.guild, world.now)
    check(foreign[1].level == 43 and foreign[1].zone == "Ironforge", "level and zone updates must propagate")
    b.active = false
    world:Advance(185)
    check(not a.ns.Access:AddonStatus(b.full),"an expired endpoint loses its badge even without a logout")
    check(modelCount(a, b.guild) == 0, "an offline reporter must not leave permanently-online foreign names")
    check(a.ns.Model:Summary(world.now).fresh == 1, "expired foreign roster must be distinct from fresh local roster")
end

-- A verified client may predate the optional version announcement. The
-- capability belongs to a single live sender and cannot refresh its lease.
do
    local world=worldNew(true)
    local a=world:Add("Reader","stories",{row("Reader")})
    local b=world:Add("Sender","ZDF Fernsehgarten",{row("Sender")})
    local access=a.ns.Access
    local prefix="F|"..access.account.id.."|version|"
    local packet=prefix..b.ns.Access.session.."|"
    local announcements=0
    world.drop=function(m)
        if m.prefix=="GLA4" and m.packet:sub(1,#prefix)==prefix then
            announcements=announcements+1
            return m.from==b
        end
    end
    world:Start()
    access:Receive(packet.."1.2.3","WHISPER",b.full)
    check(not access:AddonStatus(b.full),"a version announcement alone cannot establish a peer")
    world:Advance(8)
    local active,version=access:AddonStatus(b.full)
    check(active and not version and not a.ns.Transport.peers[b.full].version,"older peers have an unknown version")
    local before=access:Peer(b.full).last
    access:Receive(packet.."1.2.3","GUILD",b.full)
    access:Receive(prefix..access.session.."|1.2.3","WHISPER",b.full)
    for _,bad in ipairs({"1.2","01.2.3","1.2.3|extra","1.2.3%","|cff00ff00Green","1.2.33333333333"}) do
        access:Receive(packet..bad,"WHISPER",b.full)
    end
    check(not access:Peer(b.full).version,"ignore stale sessions, public, malformed and oversized version reports")
    a.ns.db.sharing[b.guild:lower()]={receive={roster=false}}
    access:Receive(packet.."1.2.3","WHISPER",b.full)
    check(not access:AddonStatus(b.full) and not access:Peer(b.full).version,"receive opt-out hides badges and rejects incoming versions")
    a.ns.db.sharing={}
    access:Receive(packet.."1.2.3","WHISPER",b.full)
    access:Receive(packet.."2.0.0","WHISPER",b.full)
    check(access:Peer(b.full).version=="1.2.3" and access:Peer(b.full).last==before,
        "one self-report per session cannot extend peer expiry")
    world:Advance(90)
    check(announcements==2 and select(2,access:AddonStatus(b.full))=="1.2.3",
        "proof renewals preserve the version without repeated messages")
    local p=access:Peer(b.full)
    p.versionPending=true
    access.nextCheck=0
    access:Tick()
    check(not p.versionPending and access.outbox[#access.outbox].packet:find("|version|",1,true),
        "version publication uses the existing bounded queue")
    a.ns.db.sharing[b.guild:lower()]={send={roster=false}}
    world:Advance(3)
    check(announcements==2,"per-guild send restrictions also apply to already queued capabilities")
end

do
    local world=worldNew(true)
    local a=world:Add("First","stories",{row("First")})
    local b=world:Add("Second","ZDF Fernsehgarten",{row("Second")})
    local send,attempts=b.env.C_ChatInfo.SendAddonMessage,0
    b.env.C_ChatInfo.SendAddonMessage=function(prefix,data,...)
        if prefix=="GLA4" and data:find("|version|",1,true) then
            attempts=attempts+1
            if attempts<=4 then return 1 end
        end
        return send(prefix,data,...)
    end
    world:Start()
    world:Advance(10)
    local active,version=a.ns.Access:AddonStatus(b.full)
    check(active and not version and attempts==4,"a failed version send stops retrying without affecting authentication")
    world:Advance(125)
    check(select(2,a.ns.Access:AddonStatus(b.full))==b.ns.VERSION and attempts==5,
        "the next peer verification retries once after a failed announcement")
end

-- Connect can start mutual authentication without a full channel roster.
-- A second member needs its own permissions and connection.
do
    local world = worldNew(false)
    local roster = { row("Aaron Story"), row("Zora Story") }
    local a = world:Add("Aaron Story", "stories", roster, { "Birgit Garden-TestRealm" })
    local z = world:Add("Zora Story", "stories", roster)
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden"), row("No Addon Garden") })
    world:Start()
    a.ns.Transport:Connect()
    world:Advance(10)
    check(a.ns.Access:Peer(b.full) and b.ns.Access:Peer(a.full),"one contact can start reciprocal authentication")
    check(modelCount(a,b.guild)==2 and modelCount(b,a.guild)==2,"authenticated contacts exchange full snapshots")
    check(not z.ns.Access:Peer(b.full) and modelCount(z,b.guild)==0,"a guildmate cannot inherit another member's route")
    local config = z.ns.Copy(z.ns.db)
    config.contacts = { b.full }
    check(z.ns:ApplyConfig(config), "a new contact must be a valid configuration")
    z.ns.Transport:Connect()
    world:Advance(15)
    check(z.ns.Access:Peer(b.full) and modelCount(z,b.guild)==2, "adding a contact establishes a separate route")
    b.roster[1].level=45
    b.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    b.ns.Transport:Publish(z.full)
    world:Advance(0.5)
    check(z.ns.Model:Rows(nil,b.guild,world.now)[1].level==45,"a targeted update reaches the requested member")
    check(a.ns.Model:Rows(nil,b.guild,world.now)[1].level~=45,"no guild-wide forwarding of targeted updates")
end

-- An addon WHISPER to a stale name can print the same system error as a
-- normal /w. Assert directly on the packets instead of hiding chat errors.
local function sentTo(world,source,name,after)
    local total=0
    for i=(after or 0)+1,#world.sent do
        local m=world.sent[i]
        if m.from==source and m.target:lower()==name:lower() then total=total+1 end
    end
    return total
end
do
    local world=worldNew(true)
    local main="Roberto Blinko-TestRealm"
    local offline=row("Offline Guildmate");offline.online=false
    local other="My Old Character-TestRealm"
    local a=world:Add("Me","stories",{row("Me"),offline},{main,other,"Offline Guildmate-TestRealm","Not Connected-TestRealm"})
    local b=world:Add("Hans Werneri","ZDF Fernsehgarten",{row("Hans Werneri")})
    a.ns.Access.account.profile.characters[other:lower()]=other
    b.ns.Access.account.main=main
    world:Start()
    world:Advance(10)
    check(a.ns.Access:Peer(b.full).main==main,"the authenticated alt is the only active endpoint for its main")
    check(sentTo(world,a,main)==0 and sentTo(world,a,"Not Connected-TestRealm")==0,
        "a complete channel list takes priority over stale manual contacts")
    -- Older clients may keep rows for other characters in the channel cache.
    a.memberNames={a.name,b.name,"Roberto Blinko","My Old Character","Offline Guildmate"}
    local t=a.ns.Transport
    for _=1,4 do
        t:OnEvent("CHAT_MSG_CHANNEL","hello",b.full,nil,nil,nil,nil,nil,7,a.ns.db.channel)
        world:Advance(15)
    end
    check(sentTo(world,a,main)==0 and sentTo(world,a,other)==0 and sentTo(world,a,"Offline Guildmate-TestRealm")==0,
        "a stale channel list cannot redirect chat probes to a main, own alt or offline guildmate")
    check(a.ns.Access:Peer(b.full) and sentTo(world,a,b.full)>0,"the active alt maintains a verified route")
    t:OnEvent("CHAT_MSG_CHANNEL_LEAVE","",b.full,nil,nil,nil,nil,nil,7,"General")
    t:OnEvent("CHAT_MSG_CHANNEL_LEAVE","",b.full,nil,nil,nil,nil,nil,8,a.ns.db.channel)
    t:OnEvent("CHAT_MSG_CHANNEL_LEAVE","",{secret=true},nil,nil,nil,nil,nil,7,a.ns.db.channel)
    check(a.ns.Access:Peer(b.full),"protected data and other channels cannot revoke a healthy route")
    a.memberNames={a.name,b.name}
    b.active=false
    t:Publish(b.full)
    t:OnEvent("CHAT_MSG_CHANNEL_LEAVE","",b.full,nil,nil,nil,nil,nil,7,a.ns.db.channel)
    local after=#world.sent
    world:Advance(45)
    check(not a.ns.Access:Peer(b.full) and sentTo(world,a,b.full,after)==0,
        "channel departure drops queued packets and suppresses probes from stale roster rows")
    b.active=true
    t:OnEvent("CHAT_MSG_CHANNEL_JOIN","",b.full,nil,nil,nil,nil,nil,7,a.ns.db.channel)
    world:Advance(5)
    check(a.ns.Access:Peer(b.full),"a fresh join bypasses logout backoff immediately")
end
do
    local w=worldNew(false)
    local stale="Missing Friend-TestRealm"
    local a=w:Add("Me","stories",{row("Me")},{stale})
    w:Start()
    w:Advance(315)
    check(sentTo(w,a,stale)==0,"a saved name alone never triggers a background whisper")
    a.ns.Transport:Connect()
    w:Advance(315)
    check(sentTo(w,a,stale)==1,"explicit reconnect can try an unconfirmed contact once")
end
do
    local w=worldNew(false)
    local list={row("Me"),row("Friend")}
    local a=w:Add("Me","stories",list,{"Friend-TestRealm"})
    local b=w:Add("Friend","stories",list)
    w:Start();w:Advance(70)
    check(a.ns.Access:Peer(b.full) and b.ns.Access:Peer(a.full),
        "online guild contacts still connect automatically even with self-only channel lists")
end
do
    local w=worldNew(true)
    local a=w:Add("Me","stories",{row("Me")})
    local b=w:Add("Friend","ZDF Fernsehgarten",{row("Friend")})
    b.active=false -- Stale WoW row at login, no prior leave event.
    w:Start();w:Advance(315)
    check(sentTo(w,a,b.full)==2,"an unanswered channel row backs off after one retry")
    b.active=true
    a.ns.Transport:OnEvent("CHAT_MSG_CHANNEL_JOIN","",b.full,nil,nil,nil,nil,nil,7,a.ns.db.channel)
    w:Advance(5)
    check(a.ns.Access:Peer(b.full),"a real arrival bypasses backoff for an unanswered row")
    a.rosterReadyAt=w.now+30
    w:Advance(20)
    check(a.ns.Access:Peer(b.full),"unreadable channel rows cannot establish a departure")
end
-- Both clients can temporarily report only themselves. WoW need not send
-- another join event when the two caches fill in again.
do
    local w=worldNew(true)
    local a=w:Add("Me","stories",{row("Me")},{"Friend-TestRealm"})
    local b=w:Add("Friend","ZDF Fernsehgarten",{row("Friend")},{a.full})
    w:Start();w:Advance(15)
    check(a.ns.Access:Peer(b.full) and b.ns.Access:Peer(a.full),"cross-guild pair starts connected")
    a.memberNames,b.memberNames={a.name},{b.name}
    w:Advance(12)
    check(not a.ns.Access:Peer(b.full) and not b.ns.Access:Peer(a.full),"two complete absences retire both routes")
    local before=#w.sent
    w:Advance(25)
    check(#w.sent==before,"no traffic while both channel lists remain empty of peers")
    a.memberNames,b.memberNames=nil,nil
    w:Advance(12)
    check(a.ns.Access:Peer(b.full) and b.ns.Access:Peer(a.full),
        "returning channel rows reconnect without a join event or a manual retry")
end
do
    local w=worldNew(true)
    local list={row("Me"),row("Friend")}
    local a=w:Add("Me","stories",list)
    local b=w:Add("Friend","stories",list)
    w:Start();w:Advance(10)
    check(a.ns.Access:Peer(b.full),"native roster has a verified guildmate")
    b.active=false
    list[2].online=false
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    local before=#w.sent
    w:Advance(12)
    check(not a.ns.Access:Peer(b.full) and sentTo(w,a,b.full,before)==0,"native logout overrides a stale channel row")
    list[2].online=true
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    w:Advance(6)
    check(sentTo(w,a,b.full,before)>0,"native online status immediately allows rediscovery")
end

-- The longest allowed zone field must round-trip when the complete frame fits.
do
    local world = worldNew(true)
    local a = world:Add("A", "s", { row("A") }, {}, { guilds = { "s", "z" }, network = "n" })
    local b = world:Add("B", "z", { row("B", 30, "MAGE", string.rep("Z", 160)) }, {},
        { guilds = { "s", "z" }, network = "n" })
    world:Start()
    world:Advance(20)
    local rows = a.ns.Model:Rows(nil, "z", world.now)
    check(#rows == 1 and #rows[1].zone == 160, "sender and receiver field limits must agree for a legal zone")
end

-- Receiver transaction boundaries, malformed packets and unauthorized sources.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") }, { "Birgit Garden-TestRealm" })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") }, { a.full })
    world:Start()
    a.ns.Transport:Connect()
    world:Advance(20)
    local initial = a.ns.Model.snapshots[b.guild:lower()]
    check(initial and #initial.rows == 1, "malformed-packet test requires an established foreign snapshot")
    local initialTime = initial.time
    local epoch = a.env.GetServerTime()
    local function frame(id,source)
        return {source or b.guild,id,"0",epoch,1,1,"ZTown~+Guest;20;MAGE;1;O"}
    end
    receive(a,b,"D",{b.guild,"811:1","0",epoch,1,2,"ZTown~+Guest"})
    check(a.ns.Model.snapshots[b.guild:lower()].time == initialTime, "partial snapshot must not replace good data")
    receive(a,b,"D",{b.guild,"811:2","0",epoch,1,1,"ZTown~+Guest;20;FAKE;1;O"})
    check(a.ns.Model.snapshots[b.guild:lower()].time == initialTime, "model-invalid row must not replace good data")
    local queueBefore = #a.ns.Transport.queue
    receive(a,b,"D",frame("811:3",a.guild))
    receive(a,b,"D",frame("811:4"),"another-network")
    receive(a,b,"D",frame("811:5"),nil,"GUILD")
    receive(a,{full="Other-TestRealm"},"D",frame("811:6"))
    a.ns.Transport:Receive("1|"..a.ns.db.network.."|D|bad%QZ", "WHISPER", b.full)
    a.ns.Transport:Receive(string.rep("x", 241), "WHISPER", b.full)
    check(a.ns.Model.snapshots[b.guild:lower()]==initial,"malformed, wrong guild, unauthorized or foreign packets must be ignored")
    check(a.ns.Model.snapshots[a.guild:lower()].source=="local","a remote client cannot replace the local snapshot")
    check(#a.ns.Transport.queue == queueBefore, "invalid snapshots must not be forwarded")
    for i=1,3 do receive(a,b,"D",{b.guild,"812:"..i,"0",epoch,1,2,"ZTown~+Guest"}) end
    check(size(a.ns.RosterSync.pending)==2, "one peer must not allocate unlimited incomplete transfers")
    a.blocked = true
    local sentBefore = #world.sent
    a.ns.Transport:Receive({ secret = true }, "WHISPER", { secret = true })
    world:Advance(1)
    local fromA = 0
    for index = sentBefore + 1, #world.sent do if world.sent[index].from == a then fromA = fromA + 1 end end
    check(fromA == 0, "messaging lockdown must pause outgoing addon messages")
    a.blocked = false
end

-- Sharing disabled means no background roster traffic or foreign ingestion.
do
    local world = worldNew(true)
    local a = world:Add("Private Story", "stories", { row("Private Story") }, {}, { shareRoster = false })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world:Start()
    world:Advance(15)
    local sent = 0
    for _, message in ipairs(world.sent) do if message.from == a then sent = sent + 1 end end
    check(sent == 0, "disabled roster sharing must not send handshakes or snapshots")
    check(modelCount(a, b.guild) == 0, "disabled exchange must ignore foreign roster traffic")
    check(a.ns.Transport:OpenChat("Privater Roster, gemeinsamer Chat"), "roster privacy must preserve native shared chat")
end

-- A transaction retains the observation time even when its parts arrive
-- seconds apart. Keep peers authenticated to isolate packet expiry.
do
    local world = worldNew(true)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world:Start()
    world:Advance(15)
    check(a.ns.Access:Peer(b.full),"age test requires an authenticated peer")
    local function part(id,epoch,index)
        local chunk=index==1 and "ZWestfall~+Birgit Garden" or ";30;MAGE;1;O"
        receive(a,b,"D",{b.guild,id,"0",epoch,index,2,chunk})
    end
    local epoch = a.env.GetServerTime()
    part("813:1",epoch,1)
    world.now = world.now + 20
    part("813:1",epoch,2)
    local observed = a.ns.Model:Rows(nil, b.guild, world.now)
    check(#observed == 1 and observed[1].age >= 20, "20-second transfer delay must remain in the model's age")
    check(a.ns.Model.snapshots[b.guild:lower()].generated==epoch,"the original server observation time is preserved")

    a.ns.Model:Reset()
    a.ns.RosterSync:Reset()
    local old = a.env.GetServerTime()-170
    part("813:2",old,1)
    check(size(a.ns.RosterSync.pending)==1,"a 170-second-old observation can still begin")
    world.now = world.now + 11
    part("813:2",old,2)
    check(a.ns.Access:Peer(b.full) and modelCount(a,b.guild)==0,"snapshot older than 180 seconds at completion must be rejected")
    part("813:3",old,1)
    part("813:3",old,2)
    check(size(a.ns.RosterSync.pending)==1 and modelCount(a,b.guild)==0,"an already stale observation cannot begin")
    local future = a.env.GetServerTime() + 60
    part("813:4",future,1)
    part("813:4",future,2)
    check(size(a.ns.RosterSync.pending)==1 and modelCount(a,b.guild)==0,"future-dated observation must not bypass freshness expiry")
end

-- Protocol preflight and queue limits: no half-batch should be emitted.
do
    local world = worldNew(true)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world:Start()
    world:Advance(15)
    local t = a.ns.Transport
    check(a.ns.Access:PeerCan(b.full,"roster") and #t.queue==0,"queue tests start with a verified recipient")
    local invalid=string.rep("X",161)
    check(not a.ns.RosterSync:Send(invalid,t.localRows,a.env.GetServerTime(),b.full,"bad")
        and #t.queue==0,"oversized field must abort before any packet is queued")
    local short = packet(a, "Q", { b.guild,b.full })
    check(not t:QueuePackets({short},"GUILD",b.full,"guild"),"roster data must never be broadcast")
    check(not t:QueuePackets({short},"WHISPER","Other-TestRealm","unknown"),"unknown peers cannot be queued")
    local frames = {}
    for index = 1, 4097 do frames[index] = short end
    check(not a.ns.Transport:QueuePackets(frames, "WHISPER", b.full, "oversized-queue"), "queued frame count must be bounded")
    for index = 1, 24 do
        check(a.ns.Transport:QueuePackets({ short }, "WHISPER", b.full, "batch" .. index), "valid bounded batch should enqueue")
    end
    check(not a.ns.Transport:QueuePackets({ short }, "WHISPER", b.full, "overflow"), "batch count must be bounded")
    local queued = a.ns.Transport.queuedFrames
    a.sendResult = 3
    a.ns.Transport:Pump(world.now)
    check(a.ns.Transport.queuedFrames == queued, "throttled send must retain the unsent frame")
    a.sendResult = 0
    world.now = world.now + 2
    a.ns.Transport:Pump(world.now)
    check(a.ns.Transport.queuedFrames == queued - 1, "accepted send must advance exactly one frame")
    local sent=#world.sent
    a.ns.Access.account.blocked[b.full:lower()]=true
    a.ns.Transport:Pump(world.now+1)
    check(#world.sent==sent and a.ns.Transport.queuedFrames == queued - 2 and a.ns.Transport.queue[1].key=="batch3",
        "revocation removes an already queued batch at send time")
end

-- A delayed channel-roster cache must be requested again after the old 10s window.
do
    local world = worldNew(true)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    a.rosterReadyAt, b.rosterReadyAt = world.now + 25, world.now + 25
    a.requiredSelections, b.requiredSelections = 3, 3
    world:Start()
    world:Advance(35)
    check(modelCount(a, b.guild) == 1 and modelCount(b, a.guild) == 1,
        "delayed channel cache must recover automatically without connect/refresh or contacts")
    check(a.selectionRequests >= 3 and b.selectionRequests >= 3,
        "an unavailable roster cache must be requested again beyond the initial login window")
end

-- Some clients announce a roster update before filling their login cache.
-- A guild containing the current reporting player cannot have zero members.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", {})
    world:Start()
    check(a.ns.Model:Summary(world.now).fresh == 0,
        "an empty login cache must remain unknown even after the initial roster event")
    a.roster = { row("Alice Story") }
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(modelCount(a, "stories") == 1, "a later valid cache must populate local presence automatically")
end

-- The channel can contain players without the addon. Walking a bounded cursor
-- must eventually reach a valid peer beyond slot 48. Only the first client
-- can discover the other through its channel list in this scenario.
do
    local world = worldNew(true)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world.memberNames = { a.name }
    b.memberNames={b.name}
    for i = 1, 80 do world.memberNames[#world.memberNames + 1] = "NoAddon" .. i end
    world.memberNames[#world.memberNames + 1] = b.name
    world:Start()
    world:Advance(120)
    check(modelCount(a, b.guild) == 1 and modelCount(b, a.guild) == 1,
        "rotating discovery must reach and verify a peer beyond the first 48 channel slots")
    check(size(a.ns.Access.challenges) <= 256 and size(b.ns.Access.challenges) <= 256,
        "continuous rotating discovery must keep a bounded membership cache")
    local probes, seen = 0, {}
    for _, sent in ipairs(world.sent) do
        if sent.from == a and sent.distribution == "WHISPER" and tostring(sent.target):find("NoAddon", 1, true)
            and sent.prefix==a.ns.Access.PREFIX and sent.packet:sub(1,2)=="C|" then
            probes = probes + 1
            seen[sent.target] = (seen[sent.target] or 0) + 1
        end
    end
    check(probes >= 80 and probes <= 4 * math.ceil(120 / 5),
        "discovery must make progress under its four-new-probes-per-five-seconds budget")
    check(size(seen)==80,"all unknown names are reached")
    for _, times in pairs(seen) do check(times <= 2, "unresponsive channel members must not be whispered every second") end
end

-- Each route has a separate authenticated endpoint. Losing one reporter
-- must not stop updates from the other members of their guild.
do
    local world = worldNew(true)
    local roster = { row("Aaron Story"), row("Bella Story"), row("Zora Story") }
    local a = world:Add("Aaron Story", "stories", roster)
    local backup = world:Add("Bella Story", "stories", roster)
    local z = world:Add("Zora Story", "stories", roster)
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world:Start()
    world:Advance(20)
    for _,c in ipairs({a,backup,z}) do
        check(c.ns.Access:Peer(b.full) and b.ns.Access:Peer(c.full),"mutual verification for "..c.name)
        check(modelCount(c,b.guild)==1,"each member sees the remote guild")
        check(c.ns.Model.snapshots.stories.source=="local","a local snapshot is never replaced by a remote one")
    end
    for _,sent in ipairs(world.sent) do
        if sent.prefix==a.ns.PREFIX then
            local message=assert(a.ns.Protocol.Decode(sent.packet))
            check(message.kind=="D" and message.fields[1]==sent.from.guild,
                "only direct updates for the reporter's own guild are sent")
        end
    end
    a.active = false
    roster[1].online=false
    backup.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    z.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    world:Advance(160)
    check(not b.ns.Access:Peer(a.full) and b.ns.Access:Peer(backup.full), "lost routes expire independently")
    check(modelCount(z,b.guild)==1 and modelCount(b,"stories")==2,"surviving reporters keep complete rosters fresh")
end

-- Encounter/instance chat lockdown may last longer than both peer and roster
-- TTL. Recovery must reconnect known endpoints without waiting five minutes.
do
    local world = worldNew(true)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world:Start(); world:Advance(15)
    check(modelCount(a, b.guild) == 1, "pause recovery fixture must begin connected")
    a.blocked, b.blocked = true, true
    local before = #world.sent
    world:Advance(200)
    check(#world.sent == before, "a sustained messaging restriction must stop all outgoing addon traffic")
    check(modelCount(a, b.guild) == 0, "paused presence must expire instead of becoming permanently online")
    a.blocked, b.blocked = false, false
    world:Advance(15)
    check(modelCount(a, b.guild) == 1 and modelCount(b, a.guild) == 1,
        "leaving a long restriction must automatically restart fresh complete transfers")
end

-- A slash-command draft survives asynchronous channel joining. The timer may
-- open Blizzard's editor, but it never submits the user's text.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    a.delayJoin = true
    world:Start()
    check(not a.ns.Transport:OpenChat("Dieser Text bleibt erhalten"), "an asynchronous join must not claim an already-open editor")
    world:Advance(5)
    check(a.ns.Transport.pendingChat and not a.openedChat, "an unconnected channel must retain its pending draft")
    a.joined = true
    world:Advance(2)
    check(a.openedChat == "/7 Dieser Text bleibt erhalten" and not a.ns.Transport.pendingChat,
        "joining the channel must open the original draft once without requiring it to be retyped")
    check(a.chatCalls == 0, "automatic editor recovery must never submit a message")
end

do
    local world=worldNew(false)
    local a=world:Add("Alice Story","stories",{row("Alice Story")})
    a.delayJoin=true
    world:Start()
    a.ns.Transport:OpenChat("Retain this")
    a.env.ChatFrameUtil.GetActiveWindow=function() return {chatType="WHISPER"} end
    a.joined=true;world:Advance(3)
    check(not a.openedChat and a.ns.Transport.pendingChat.expired,"a late reconnect cannot overwrite a whisper")
    local open=a.env.ChatFrameUtil.OpenChat
    a.env.ChatFrameUtil.OpenChat=function() error("editor blocked") end
    check(not a.ns.Transport:OpenChat("") and a.ns.Transport.pendingChat.expired,"blocked editor preserves recoverable draft")
    local n=#a.lines;world:Advance(5)
    check(#a.lines==n,"an unavailable chat editor cannot spam errors on the timer")
    a.env.ChatFrameUtil.OpenChat=open
    check(a.ns.Transport:OpenChat("") and a.openedChat=="/7 Retain this" and a.chatCalls==0,"manual recovery after an editor error")
end

-- Long failed joins use backoff; an old draft remains manually recoverable and
-- must not steal focus when the channel finally appears several minutes later.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    a.delayJoin = true
    world:Start()
    a.ns.Transport:OpenChat("Spaeter weiterschreiben")
    world:Advance(125)
    check(a.joinAttempts <= 5, "automatic channel joins must respect the 30-second backoff")
    check(a.ns.Transport.pendingChat and a.ns.Transport.pendingChat.expired,
        "expired automatic-editor requests must retain their text for a manual reopen")
    a.joined = true
    world:Advance(2)
    check(not a.openedChat, "an expired draft must not unexpectedly grab focus")
    check(a.ns.Transport:OpenChat("") and a.openedChat == "/7 Spaeter weiterschreiben",
        "an empty /bund command must recover the retained draft")
end

-- Neither an obsolete hello nor an unauthenticated compact frame can add
-- peers, claim an allowlisted guild, or allocate pending snapshot buffers.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    world:Start()
    for i = 1, 40 do
        local name="Unknown"..i.."-TestRealm"
        a.ns.Transport:Receive("1|"..a.ns.db.network.."|H|ZDF Fernsehgarten|0.1.0|1|Q","WHISPER",name)
        receive(a,{full=name},"D",{"ZDF Fernsehgarten","814:1","0",a.env.GetServerTime(),1,2,"ZTown"})
        check(not a.ns.Access:Peer(name),"unauthenticated sender "..i.." cannot become a recipient")
    end
    check(not next(a.ns.RosterSync.pending) and not next(a.ns.Transport.peers),
        "unknown senders cannot establish trusted routes or allocate incomplete transfers")
end

-- Receiving a proof alone does not permit roster traffic. Both peers must
-- finish the handshake before the transport becomes usable.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") }, { "Birgit Garden-TestRealm" })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") }, { a.full })
    local confirmations={}
    world.drop=function(msg)
        if msg.prefix==a.ns.Access.PREFIX and msg.packet:sub(1,2)=="V|" then
            confirmations[#confirmations+1]=msg
            return true
        end
    end
    world:Start()
    a.ns.Transport:Connect()
    world:Advance(4)
    check(a.ns.Access.online[b.full:lower()] and not a.ns.Access:Peer(b.full),"missing confirmation leaves a pending peer")
    check(not next(a.ns.Transport.peers) and not next(b.ns.Transport.peers),"neither half-open endpoint may publish a roster")
    check(modelCount(a,b.guild)==0 and modelCount(b,a.guild)==0,"half-open peers cannot exchange snapshots")
    world.messages=confirmations
    world.drop=nil
    world:Advance(10)
    check(a.ns.Access:Peer(b.full) and b.ns.Access:Peer(a.full),"confirmations establish both directions")
    check(modelCount(a,b.guild)==1 and modelCount(b,a.guild)==1,"verified peers exchange normal snapshots")
    local requests = 0
    for _, sent in ipairs(world.sent) do
        if sent.prefix==a.ns.Access.PREFIX and sent.packet:sub(1,2)=="C|" then requests=requests+1 end
    end
    check(requests<=6,"reciprocal confirmation must not form a self-sustaining challenge loop")
end

-- A lost fragment must not partially commit, including on an immediate delta.
-- A receiver with a different baseline asks for a full repair.
do
    local w=worldNew(true)
    local list={row("B")}
    for i=2,25 do list[i]=row("Mitglied "..i) end
    local a=w:Add("A","stories",{row("A")})
    local b=w:Add("B","ZDF Fernsehgarten",list)
    w:Start()
    w:Advance(10)
    check(modelCount(a,b.guild)==25,"initial compact roster")
    local before=a.ns.Model.snapshots[b.guild:lower()]
    local dropped,repairs=false,0
    w.drop=function(msg)
        if msg.prefix~=a.ns.PREFIX then return end
        local m=assert(a.ns.Protocol.Decode(msg.packet))
        if msg.from==a and m.kind=="Q" then repairs=repairs+1 end
        if not dropped and msg.from==b and m.kind=="D" and m.fields[5]=="2" then
            dropped=true
            return true
        end
    end
    for i,r in ipairs(list) do r.level=40;r.zone="Höhle~Mitte; 20% der Größe" end
    b.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    w:Advance(5)
    check(dropped and a.ns.Model.snapshots[b.guild:lower()]==before,"partial compact roster does not commit")
    list[2].online=false
    list[3].status=1
    b.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    w:Advance(10)
    check(repairs==1 and modelCount(a,b.guild)==24,"missing delta repaired by one full request")
    for _,r in ipairs(a.ns.Model:Rows(nil,b.guild,w.now)) do
        check(r.zone==list[1].zone and r.level==40 and r.name~="Mitglied 2-TestRealm","escaped zones and deletes restored")
    end
    local s=a.ns.Model.snapshots[b.guild:lower()]
    local epoch=tostring(a.env.GetServerTime())
    receive(a,b,"D",{b.guild,"987:1",s.syncID,epoch,2,2,";60;MAGE;1;D"})
    receive(a,b,"D",{b.guild,"987:1",s.syncID,epoch,2,2,";60;MAGE;1;D"})
    check(s==a.ns.Model.snapshots[b.guild:lower()],"duplicate fragment cannot complete an update")
    receive(a,b,"D",{b.guild,"987:1",s.syncID,epoch,1,2,"ZBerlin~+C-TestRealm"})
    local fresh=a.ns.Model.snapshots[b.guild:lower()]
    check(fresh.syncID=="987:1" and #fresh.rows==25,"out-of-order compact delta applied once")
    receive(a,b,"D",{b.guild,"987:2","0",epoch,1,1,"ZTown~+X;99;FAKE;1;O"})
    receive(a,b,"D",{b.guild,"987:3","0",epoch,1,1,"ZTown~+X;99;MAGE;1;O~+x;99;MAGE;1;O"})
    receive(a,b,"D",{b.guild,"987:4","0",epoch,1,1,"ZTown~+X;99;MAGE;2;O"})
    receive(a,b,"D",{b.guild,"987:5","0",tonumber(epoch)-181,1,1,""})
    receive(a,b,"D",{b.guild,"987:6","0",tonumber(epoch)-1,1,1,""})
    check(a.ns.Model.snapshots[b.guild:lower()]==fresh,"invalid or old frames never replace valid data")
end

-- A denied zone never goes on the wire. Inbound policy is enforced again,
-- independently of the partner's outbound setting.
do
    local w=worldNew(true)
    local a=w:Add("A","stories",{row("A",30,"MAGE","HiddenArea")})
    local b=w:Add("B","ZDF Fernsehgarten",{row("B",30,"DRUID","SecretArea")})
    a.ns.db.sharing[b.guild:lower()]={send={zone=false},receive={zone=false}}
    w:Start()
    w:Advance(12)
    local sentFormat=false
    for _,msg in ipairs(w.sent) do
        if msg.from==a and msg.prefix==a.ns.PREFIX then
            local m=assert(a.ns.Protocol.Decode(msg.packet))
            if m.kind=="D" then sentFormat=true end
            check(not msg.packet:find("HiddenArea") and not msg.packet:find("SecretArea"),"never leak a suppressed zone")
        end
    end
    check(sentFormat and a.ns.Model:Rows(nil,b.guild,w.now)[1].zone=="" and b.ns.Model:Rows(nil,a.guild,w.now)[1].zone=="","directional zone policy")
    local config=a.ns.Copy(a.ns.db)
    config.sharing[b.guild:lower()]={send={roster=false}}
    check(a.ns:ApplyConfig(config),"turn off outbound roster")
    b.ns.Model:Reset()
    w:Advance(65)
    check(modelCount(a,b.guild)==1 and modelCount(b,a.guild)==0,"outbound disabled without disabling inbound")
    config.sharing[b.guild:lower()]={receive={roster=false}}
    check(a.ns:ApplyConfig(config),"turn off inbound roster")
    w:Advance(65)
    check(modelCount(a,b.guild)==0 and modelCount(b,a.guild)==1,"inbound disabled without disabling outbound")
end

-- A valid route never authorizes forwarding a different guild's data or
-- answering a repair request on that other guild's behalf.
do
    local w=worldNew(true)
    local guilds={"stories","ZDF Fernsehgarten","Third"}
    local a=w:Add("A","stories",{row("A")},{},{guilds=guilds})
    local b=w:Add("B","ZDF Fernsehgarten",{row("B",31,"DRUID","DoNotRelay")})
    local c=w:Add("C","Third",{row("C")})
    b.ns.db.sharing.third={send={roster=false}}
    w:Start()
    w:Advance(15)
    check(a.ns.Access:Peer(c.full) and b.ns.Access:Peer(c.full),"all three endpoints are confirmed")
    check(a.ns.Model:Rows(nil,b.guild,w.now)[1].zone=="DoNotRelay","direct recipient may see zone")
    receive(a,c,"Q",{b.guild,a.full})
    receive(c,a,"D",{b.guild,"815:1","0",c.env.GetServerTime(),1,1,"ZDoNotRelay~+B;31;DRUID;1;O"})
    w:Advance(1)
    check(modelCount(c,b.guild)==0,"a third guild receives no unauthorized relay")
    for _,msg in ipairs(w.sent) do
        if msg.target==c.full then check(not msg.packet:find("DoNotRelay",1,true),"restricted zone stays private") end
    end
end

-- Officer audio is an online-transition cue, not a greeting for the login
-- snapshot and not a reaction to a rank change of someone already online.
do
    local world = worldNew(false)
    local roster = {
        row("Alice Story"), row("Existing Leader",30,"MAGE","Westfall",0,"Guild Master",0),
        row("Existing Offi",30,"MAGE","Westfall",0,"Offi",5),
    }
    local a = world:Add("Alice Story","stories",roster)
    world:Start()
    check(a.ns.db.officerSound==true,"officer cue must be enabled in the default configuration")
    check(#a.sounds==0,"first own-guild roster must establish a silent baseline")
    local cases = {
        {"Native Leader","Guild Master",0}, {"Native Rank One","Raider",1},
        {"Named Offi","Offi",5}, {"Named Offis","Offis",5},
        {"Named Officer","Officer",5}, {"Named Officers","Officers",5},
        {"Named Offizier","Offizier",5}, {"Named Offiziere","Offiziere",5},
        {"Named Offizierin","Offizierin",5}, {"Named Offizierinnen","Offizierinnen",5},
        {"Case Insensitive","  oFfI  ",5},
    }
    for _,case in ipairs(cases) do
        world.now=world.now+3
        local before=#a.sounds
        roster[#roster+1]=row(case[1],30,"MAGE","Westfall",0,case[2],case[3])
        a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
        check(#a.sounds==before+1,"new officer must sound for exact native/name rule: "..case[2])
    end
    for _,name in ipairs({"Offi Alt","Senior Officer","OfficerAlt","Offiziersanwaerter","Ex-Offi"}) do
        world.now=world.now+3
        local before=#a.sounds
        roster[#roster+1]=row(name,30,"MAGE","Westfall",0,name,5)
        a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
        check(#a.sounds==before,"similar but non-exact rank name must not count as officer: "..name)
    end
    local promoted=row("Already Online")
    roster[#roster+1]=promoted
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    local before=#a.sounds
    world.now=world.now+3; promoted.rankName,promoted.rankIndex="Offi",5
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    world.now=world.now+3; promoted.rankName,promoted.rankIndex="Member",4
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    world.now=world.now+3; promoted.rankName,promoted.rankIndex="Officer",1
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    promoted.status,promoted.zone,promoted.level=1,"Ironforge",31
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==before,"promotion, demotion, AFK, zone and level changes are not online transitions")
end

do
    local world=worldNew(false)
    local roster={row("Alice Story")}
    local a=world:Add("Alice Story","stories",roster)
    world:Start()
    a.ns.db.officerSound=false
    roster[#roster+1]=row("Disabled Join",30,"MAGE","Westfall",0,"Offi",5)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==0,"disabled officer preference suppresses the sound")
    a.ns.db.officerSound=true; world.now=world.now+3
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==0,"re-enabling cannot replay an officer already observed while muted")
    roster[#roster+1]=row("First Audible",30,"MAGE","Westfall",0,"Officer",5)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==1,"new login after re-enabling is audible")
    world.now=world.now+.5
    roster[#roster+1]=row("Rate Limited",30,"MAGE","Westfall",0,"Offi",5)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==1,"two joins within 2 seconds share the global sound lock")
    world.now=world.now+3; a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==1,"rate-limited joins must not be replayed after the lock expires")
    roster[#roster+1]=row("Next Audible",30,"MAGE","Westfall",0,"Offi",5)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==2,"a subsequent real login after 2 seconds may play another cue")
end

do
    local world=worldNew(false)
    local roster={row("Alice Story")}
    local a=world:Add("Alice Story","stories",roster,{}, {shareRoster=false})
    world:Start()
    roster[2]=row("New Officer",30,"MAGE","Westfall",0,"Offi",5)
    roster[3]=row("New Leader",30,"MAGE","Westfall",0,"Leader",0)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    world:Advance(5)
    check(#a.sounds==1 and #world.sent==0,"simultaneous local logins share a cue even without roster sharing")
    local original=a.env.GetGuildRosterInfo
    a.env.GetGuildRosterInfo=function(i)
        if i==2 then return {secret=true} end
        return original(i)
    end
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(modelCount(a,a.guild)==3,"a protected row cannot erase an officer from the baseline")
    a.env.GetGuildRosterInfo=original
    a.env.GetNumGuildMembers=function() return 3,3 end
    roster[2].online=false
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(modelCount(a,a.guild)==3,"partial online rows cannot replace a complete cache")
    roster[2].online=true
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==1,"recovered protected roster rows must not play another cue")
end

do
    local world=worldNew(false)
    local roster={row("Guildmate")}
    local a=world:Add("Me","stories",roster)
    world:Start()
    roster[2]=row("Me",30,"MAGE","Duskwood",0,"Officer",1)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==0,"never announce the local character")
    world.now=world.now+a.ns.Model.TTL
    roster[3]=row("After Gap",30,"MAGE","Duskwood",0,"Officer",1)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==0,"unobserved joins after a gap start a silent baseline even before expiry maintenance")
    roster[4]=row("Protected Rank",30,"MAGE","Duskwood",0,{secret=true},1)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==0 and modelCount(a,a.guild)==4,"protected rank information cannot trigger a login")
    roster[4].rankName="Officer"
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==0,"recovering missing rank information is not a new login")
    roster[5]=row("Fresh Officer",30,"MAGE","Duskwood",0,"Officer",1)
    a.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
    check(#a.sounds==1,"a fresh login still plays after coverage recovers")
end

do
    local world=worldNew(false)
    local a=world:Add("Alice Story","stories",{row("Alice Story")})
    world:Start()
    check(a.ns.OfficerAlerts:Preview()==true and #a.sounds==1,"preview plays the packaged officer sound through SFX")
    world.now=world.now+3; a.soundFail=true
    local ok,message=a.ns.OfficerAlerts:Preview()
    check(ok==nil and type(message)=="string" and #message>0 and #a.sounds==1,"preview returns a readable failure when the sound cannot play")
    world.now=world.now+3; a.soundFail=false; a.soundThrow=true
    ok,message=a.ns.OfficerAlerts:Preview()
    check(ok==nil and type(message)=="string" and #a.sounds==1,"preview contains audio API exceptions")
    a.soundThrow=false; a.env.PlaySoundFile=false
    ok,message=a.ns.OfficerAlerts:Preview()
    check(ok==nil and type(message)=="string","preview reports a missing native audio API")
end

do
    local world=worldNew(false)
    local a=world:Add("Me","stories",{row("Me")})
    local t,ns=a.ns.Transport,a.ns
    local retries=0
    local retry=ns.ChatGuard.Retry
    ns.ChatGuard.Retry=function(self) retries=retries+1;return retry(self) end
    a.delayJoin=true
    world:Start()
    t:OpenChat("Draft")
    t:Reconfigure()
    world:Advance(5)
    check(retries==0,"automatic channel recovery must respect the previous refusal")
    t:Connect()
    check(retries==1,"the manual reconnect control requests exactly one fresh channel attempt")
    t:OnEvent("GUILD_ROSTER_UPDATE")
    local baseline=ns.Model.snapshots.stories
    t:OnEvent("GUILD_ROSTER_UPDATE")
    check(baseline==ns.Model.snapshots.stories,"duplicate same-frame roster notifications do not rebuild the UI")
    a.roster[1].level=42
    t:OnEvent("GUILD_ROSTER_UPDATE")
    check(ns.Model.snapshots.stories.rows[1].level==42,"genuine same-frame roster changes still apply")
    local inspected=false
    a.env.issecretvalue=function(value) if value=="WHISPER" then inspected=true;return true end end
    t:Receive(packet(a,"Q",{"stories",a.full}),"WHISPER","Other")
    check(inspected and not next(t.inbound),"a protected distribution is ignored before routing")
end

print("Transport integration: " .. checks .. " assertions passed")
