-- Independent transport integration tests. Each simulated WoW client loads its
-- own namespace and globals; the network delivers only GUILD and WHISPER events.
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

local function worldNew(discovery)
    local world = { now = 100, clients = {}, messages = {}, sent = {}, discovery = discovery }
    function world:Deliver()
        local messages = self.messages
        self.messages = {}
        for _, message in ipairs(messages) do
            if not self.drop or not self.drop(message) then
                for _, receiver in ipairs(self.clients) do
                    local eligible = message.distribution == "GUILD" and receiver.guild == message.from.guild
                        or message.distribution == "WHISPER" and receiver.full:lower() == tostring(message.target):lower()
                    if receiver.active and eligible then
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
                if client.active and client.ticker then client.ticker() end
            end
            self:Deliver()
        end
    end
    function world:Add(name, guild, roster, contacts, overrides)
        local client = { world = self, name = name, full = name .. "-TestRealm", guild = guild,
            roster = roster, active = true, joined = false, lines = {}, chatCalls = 0, sounds = {}, soundAttempts = {} }
        local env = setmetatable({}, { __index = _G })
        client.env = env
        env._G = env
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
        env.JoinPermanentChannel = function()
            client.joinAttempts = (client.joinAttempts or 0) + 1
            if not client.delayJoin then client.joined = true end
        end
        env.LeaveChannelByName = function() client.joined = false end
        env.GetChannelName = function() return client.joined and 7 or 0 end
        env.GetNumDisplayChannels = function() return client.joined and 1 or 0 end
        env.GetChannelDisplayInfo = function()
            local names = client.memberNames or world.memberNames
            return client.ns.db.channel, false, false, 7, world.discovery and (names and #names or #world.clients) or 0, true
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
                if names then return names[index] end
                return world.clients[index] and world.clients[index].name
            end,
            SendAddonMessage = function(prefix, packet, distribution, target)
                assert(distribution == "GUILD" or distribution == "WHISPER", "presence used CHANNEL")
                assert(type(packet) == "string" and #packet <= 240, "outgoing packet exceeds wire limit")
                if client.sendResult and client.sendResult ~= 0 then return client.sendResult end
                local message = { from = client, prefix = prefix, packet = packet,
                    distribution = distribution, target = target }
                world.sent[#world.sent + 1] = message
                world.messages[#world.messages + 1] = message
                return 0
            end,
        }
        env.C_Timer = { NewTicker = function(_, callback)
            client.ticker = callback
            return { Cancel = function() client.ticker = nil end }
        end }
        local ns = {}
        client.ns = ns
        loadIn("GuildLoom/Locale.lua", env, ns); loadIn("GuildLoom/Core.lua", env, ns)
        ns.db = ns.Copy(ns.DEFAULTS)
        ns.db.contacts = contacts or {}
        for key, value in pairs(overrides or {}) do ns.db[key] = value end
        for _, module in ipairs({ "Emoji", "OfficerAlerts", "Protocol", "Model", "RosterSync", "Transport" }) do
            loadIn("GuildLoom/" .. module .. ".lua", env, ns)
        end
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
    if (kind == "B" or kind == "E") and #fields == 4 then
        fields[5] = tostring(client.env.GetServerTime())
    end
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
    world:Start()
    world:Advance(8)
    check(modelCount(a, b.guild) == 2, "discovery must deliver the entire foreign roster")
    check(modelCount(b, a.guild) == 2, "foreign roster must flow in both directions")
    check(a.ns.Model:Summary(world.now).fresh == 2, "both guilds must have fresh snapshots")
    local foreign = a.ns.Model:Rows(nil, b.guild, world.now)
    check(foreign[1].status == "DND" and foreign[1].zone == "Duskwood", "status and zone must survive the wire")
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
    b.ns.Transport:Publish(true)
    world:Advance(15)
    check(modelCount(a, b.guild) == 1, "complete replacement must remove logged-out foreign members")
    foreign = a.ns.Model:Rows(nil, b.guild, world.now)
    check(foreign[1].level == 43 and foreign[1].zone == "Ironforge", "level and zone updates must propagate")
    b.active = false
    world:Advance(185)
    check(modelCount(a, b.guild) == 0, "an offline reporter must not leave permanently-online foreign names")
    check(a.ns.Model:Summary(world.now).fresh == 1, "expired foreign roster must be distinct from fresh local roster")
end

-- Contact fallback and GUILD forwarding through a non-elected endpoint.
do
    local world = worldNew(false)
    local roster = { row("Aaron Story"), row("Zora Story") }
    local a = world:Add("Aaron Story", "stories", roster, { "Birgit Garden-TestRealm" })
    local z = world:Add("Zora Story", "stories", roster, { "Birgit Garden-TestRealm" })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden"), row("No Addon Garden") },
        { "Aaron Story-TestRealm", "Zora Story-TestRealm" })
    world.drop = function(message)
        local decoded = b.ns.Protocol.Decode(message.packet)
        return message.from == b and message.distribution == "WHISPER" and message.target == a.full
            and decoded and decoded.kind ~= "H"
    end
    world:Start()
    world:Advance(65) -- allow the next gateway-flag GUILD handshake (45s)
    check(a.ns.Transport:IsReporter(), "lexically first connected gateway should be reporter")
    check(not z.ns.Transport:IsReporter(), "contact endpoint must actually be a non-reporter in this test")
    a.ns.Model:Reset()
    b.ns.Transport:Publish(true, z.full)
    world:Advance(15)
    check(modelCount(z, b.guild) == 2, "configured non-reporter endpoint must receive a complete snapshot")
    check(modelCount(a, b.guild) == 2, "non-reporter must forward foreign roster to its own guild")
    local forwarded = false
    for _, sent in ipairs(world.sent) do
        local decoded = z.ns.Protocol.Decode(sent.packet)
        if sent.from == z and sent.distribution == "GUILD" and decoded and (decoded.kind == "E" or decoded.kind == "D")
            and decoded.fields[1] == b.guild then forwarded = true end
    end
    check(forwarded, "foreign snapshot must reach the elected reporter over the contact endpoint's GUILD relay")
end

-- Contacts work without discovery when both endpoints know one another.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") }, { "Birgit Garden-TestRealm" })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world:Start()
    world:Advance(20)
    check(modelCount(a, b.guild) == 0 and modelCount(b, a.guild) == 0,
        "asymmetric contacts without discovery must not silently trust an unknown requester")
    local config = b.ns.Copy(b.ns.db)
    config.contacts = { a.full }
    check(b.ns:ApplyConfig(config), "a reciprocal contact must be a valid configuration")
    world:Advance(20)
    check(modelCount(a, b.guild) == 1 and modelCount(b, a.guild) == 1,
        "reciprocal contacts must establish the fallback connection without channel discovery")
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
    world:Advance(20)
    local initial = a.ns.Model.snapshots[b.guild:lower()]
    check(initial and #initial.rows == 1, "malformed-packet test requires an established foreign snapshot")
    local initialTime = initial.time
    receive(a, b, "B", { b.guild, "partial", "2", b.full })
    receive(a, b, "R", { b.guild, "partial", "1", "Half Garden-TestRealm", "20", "MAGE", "Westfall", "ONLINE" })
    receive(a, b, "E", { b.guild, "partial", "2", b.full })
    check(a.ns.Model.snapshots[b.guild:lower()].time == initialTime, "partial snapshot must not replace good data")
    receive(a, b, "B", { b.guild, "invalid", "1", b.full })
    receive(a, b, "R", { b.guild, "invalid", "1", "Bad Garden-TestRealm", "20", "FAKE_CLASS", "Westfall", "ONLINE" })
    receive(a, b, "E", { b.guild, "invalid", "1", b.full })
    check(a.ns.Model.snapshots[b.guild:lower()].time == initialTime, "model-invalid row must not replace good data")
    local queueBefore = #a.ns.Transport.queue
    receive(a, b, "B", { b.guild, "wrong-reporter", "0", "Impostor-TestRealm" })
    receive(a, b, "E", { b.guild, "wrong-reporter", "0", "Impostor-TestRealm" })
    receive(a, b, "B", { b.guild, "other-network", "0", b.full }, "another-network")
    receive(a, b, "E", { b.guild, "other-network", "0", b.full }, "another-network")
    a.ns.Transport:Receive("1|stories-zdf|R|bad%QZ", "WHISPER", b.full)
    a.ns.Transport:Receive(string.rep("x", 241), "WHISPER", b.full)
    check(a.ns.Model.snapshots[b.guild:lower()].time == initialTime, "malformed/foreign-network packets must be ignored")
    check(#a.ns.Transport.queue == queueBefore, "invalid snapshots must not be forwarded")
    receive(a, b, "B", { b.guild, "pending1", "1", b.full })
    receive(a, b, "B", { b.guild, "pending2", "1", b.full })
    receive(a, b, "B", { b.guild, "pending3", "1", b.full })
    check(size(a.ns.Transport.pending) <= 2, "one peer must not allocate unlimited incomplete transfers")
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

-- Network/queue delays must preserve observation age, including a GUILD relay.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") }, { "Birgit Garden-TestRealm" })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") }, { a.full })
    receive(a, b, "H", { b.guild, b.ns.VERSION, "1", "A" })
    local rows = { { name = b.full, level = 30, class = "MAGE", zone = "Westfall", status = "ONLINE" } }
    local packets = assert(b.ns.Transport:MakeSnapshot(b.guild, rows, b.full, "delayed20"))
    local generated = b.ns.Protocol.Decode(packets[1]).fields[5]
    a.ns.Transport:Receive(packets[1], "WHISPER", b.full)
    world.now = world.now + 20
    for index = 2, #packets do a.ns.Transport:Receive(packets[index], "WHISPER", b.full) end
    local observed = a.ns.Model:Rows(nil, b.guild, world.now)
    check(#observed == 1 and observed[1].age >= 20, "20-second transfer delay must remain in the model's age")
    local relay
    for _, batch in ipairs(a.ns.Transport.queue) do
        local first = a.ns.Protocol.Decode(batch.packets[1])
        if batch.channel == "GUILD" and first and first.kind == "B" and first.fields[1] == b.guild then relay = batch end
    end
    check(relay and a.ns.Protocol.Decode(relay.packets[1]).fields[5] == generated,
        "GUILD relay must retain the original server observation time")
    local c = world:Add("Carl Story", "stories", { row("Carl Story") })
    world.now = world.now + 5
    for _, forwarded in ipairs(relay.packets) do c.ns.Transport:Receive(forwarded, "GUILD", a.full) end
    local relayed = c.ns.Model:Rows(nil, b.guild, world.now)
    check(#relayed == 1 and relayed[1].age >= 25, "relay must not rejuvenate data by another hop")

    local oldPackets = assert(b.ns.Transport:MakeSnapshot(b.guild, rows, b.full, "delayed181"))
    a.ns.Transport:Receive(oldPackets[1], "WHISPER", b.full)
    world.now = world.now + 181
    receive(a, b, "H", { b.guild, b.ns.VERSION, "1", "A" }) -- current peer; freshness is the rejecting condition
    a.ns.Model:Reset()
    for index = 2, #oldPackets do a.ns.Transport:Receive(oldPackets[index], "WHISPER", b.full) end
    check(modelCount(a, b.guild) == 0, "snapshot older than 180 seconds at completion must be rejected")
    for _, oldPacket in ipairs(oldPackets) do a.ns.Transport:Receive(oldPacket, "WHISPER", b.full) end
    check(modelCount(a, b.guild) == 0, "fully delayed stale snapshot must also be rejected at begin")

    local future = tostring(a.env.GetServerTime() + 60)
    receive(a, b, "B", { b.guild, "future", "0", b.full, future })
    receive(a, b, "E", { b.guild, "future", "0", b.full, future })
    check(modelCount(a, b.guild) == 0, "future-dated observation must not bypass freshness expiry")
end

-- Protocol preflight and queue limits: no half-batch should be emitted.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    local longRows = { { name = string.rep("N", 70) .. "-TestRealm", level = 30,
        class = "MAGE", zone = string.rep("Z", 160), status = "ONLINE" } }
    local packets = a.ns.Transport:MakeSnapshot("stories", longRows, a.full, "oversized")
    check(packets == nil and #a.ns.Transport.queue == 0, "oversized row must abort before a begin frame is queued")
    local short = packet(a, "H", { "stories", "0.1.0", "0", "Q" })
    local frames = {}
    for index = 1, 4097 do frames[index] = short end
    check(not a.ns.Transport:QueuePackets(frames, "GUILD", nil, "oversized-queue"), "queued frame count must be bounded")
    for index = 1, 24 do
        check(a.ns.Transport:QueuePackets({ short }, "GUILD", nil, "batch" .. index), "valid bounded batch should enqueue")
    end
    check(not a.ns.Transport:QueuePackets({ short }, "GUILD", nil, "overflow"), "batch count must be bounded")
    local queued = a.ns.Transport.queuedFrames
    a.sendResult = 3
    a.ns.Transport:Pump(world.now)
    check(a.ns.Transport.queuedFrames == queued, "throttled send must retain the unsent frame")
    a.sendResult = 0
    world.now = world.now + 2
    a.ns.Transport:Pump(world.now)
    check(a.ns.Transport.queuedFrames == queued - 1, "accepted send must advance exactly one frame")
end

-- Installation alone is enough on a working shared realm/faction channel. A
-- delayed channel-roster cache must be requested again after the old 10s window.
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
-- must eventually reach a valid peer beyond slot48, even if its first incoming
-- hello cannot be verified until that slot is read locally.
do
    local world = worldNew(true)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world.memberNames = { a.name }
    for i = 1, 80 do world.memberNames[#world.memberNames + 1] = "NoAddon" .. i end
    world.memberNames[#world.memberNames + 1] = b.name
    world:Start()
    world:Advance(120)
    check(modelCount(a, b.guild) == 1 and modelCount(b, a.guild) == 1,
        "rotating discovery must reach and verify a peer beyond the first48 channel slots")
    check(size(a.ns.Transport.candidates) <= 256 and size(b.ns.Transport.candidates) <= 256,
        "continuous rotating discovery must keep a bounded membership cache")
    local probes, seen = 0, {}
    for _, sent in ipairs(world.sent) do
        local decoded = a.ns.Protocol.Decode(sent.packet)
        if sent.from == a and sent.distribution == "WHISPER" and tostring(sent.target):find("NoAddon", 1, true)
            and decoded.kind == "H" and decoded.fields[4] == "Q" then
            probes = probes + 1
            seen[sent.target] = (seen[sent.target] or 0) + 1
        end
    end
    check(probes >= 80 and probes <= 4 * math.ceil(120 / 5),
        "discovery must make progress under its four-new-probes-per-five-seconds budget")
    for _, times in pairs(seen) do check(times == 1, "unresponsive channel members must not be whispered every second") end
end

-- Each guild elects a primary and backup scout. An observed foreign endpoint
-- is advertised inside the local guild so every client knows a recovery route.
do
    local world = worldNew(true)
    local roster = { row("Aaron Story"), row("Bella Story"), row("Zora Story") }
    local a = world:Add("Aaron Story", "stories", roster)
    local backup = world:Add("Bella Story", "stories", roster)
    local z = world:Add("Zora Story", "stories", roster)
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") })
    world:Start()
    world:Advance(20)
    check(a.ns.Transport:IsScout() and backup.ns.Transport:IsScout() and not z.ns.Transport:IsScout(),
        "exactly the two lexically first active guild clients should scout")
    check(a.ns.Transport:IsReporter() and not backup.ns.Transport:IsReporter(),
        "connected gateways must converge on one deterministic reporter")
    local advertised = false
    for _, sent in ipairs(world.sent) do
        local decoded = a.ns.Protocol.Decode(sent.packet)
        if sent.from.guild == "stories" and sent.distribution == "GUILD" and decoded.kind == "H" then
            for i = 5, #decoded.fields, 2 do
                if decoded.fields[i] == b.guild and decoded.fields[i + 1] == b.full then advertised = true end
            end
        end
        if sent.distribution == "WHISPER" and decoded.kind == "H" then
            check(#decoded.fields == 4, "endpoint advertisements must not leak into foreign whispers")
        end
    end
    check(advertised, "confirmed foreign endpoints must be shared through the local guild handshake")
    a.active = false
    world:Advance(160)
    check(backup.ns.Transport:IsReporter(), "the surviving backup must replace an expired primary gateway")
    check(modelCount(z, b.guild) == 1 and modelCount(b, "stories") == 3,
        "backup routing must keep complete rosters fresh after primary logout")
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
    check(a.joinAttempts <= 5, "automatic channel joins must respect the30-second backoff")
    check(a.ns.Transport.pendingChat and a.ns.Transport.pendingChat.expired,
        "expired automatic-editor requests must retain their text for a manual reopen")
    a.joined = true
    world:Advance(2)
    check(not a.openedChat, "an expired draft must not unexpectedly grab focus")
    check(a.ns.Transport:OpenChat("") and a.openedChat == "/7 Spaeter weiterschreiben",
        "an empty /bund command must recover the retained draft")
end

-- Unverified direct hellos consume only a bounded verification backlog. They
-- are not trusted merely because they claim an allowlisted guild name.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") })
    world:Start()
    for i = 1, 40 do
        receive(a, { full = "Unknown" .. i .. "-TestRealm" }, "H", { "ZDF Fernsehgarten", "0.1.0", "1", "Q" })
    end
    check(size(a.ns.Transport.awaiting) <= 16 and size(a.ns.Transport.peers) == 0,
        "unverified hellos must stay bounded and cannot establish a trusted peer")
end

-- A requester is a candidate until it also acknowledges our reciprocal hello.
-- Half-open endpoints must not become advertised routes or elected gateways.
do
    local world = worldNew(false)
    local a = world:Add("Alice Story", "stories", { row("Alice Story") }, { "Birgit Garden-TestRealm" })
    local b = world:Add("Birgit Garden", "ZDF Fernsehgarten", { row("Birgit Garden") }, { a.full })
    receive(a, b, "H", { b.guild, b.ns.VERSION, "0", "Q" })
    check(a.ns.Transport.peers[b.full] and not a.ns.Transport.peers[b.full].confirmed,
        "an incoming request alone must leave a half-open handshake")
    check(not a.ns.Transport:HasRemote() and #a.ns.Transport:Endpoints() == 0,
        "half-open handshakes must not be advertised as working gateway routes")
    world:Start(); world:Advance(10)
    check(a.ns.Transport:HasRemote() and b.ns.Transport:HasRemote(),
        "reciprocal acknowledgements must establish both directions automatically")
    local requests = 0
    for _, sent in ipairs(world.sent) do
        local decoded = a.ns.Protocol.Decode(sent.packet)
        if sent.distribution == "WHISPER" and decoded.kind == "H" and decoded.fields[4] == "Q" then requests = requests + 1 end
    end
    check(requests <= 6, "reciprocal confirmation must not form a self-sustaining hello loop")
end

-- Four route pairs may not fit together when real guild/player names are long.
-- Preflight trims complete pairs and rotates by the number actually advertised.
do
    local world = worldNew(false)
    local firstGuild, secondGuild = string.rep("G", 63) .. "1", string.rep("G", 63) .. "2"
    local a = world:Add("Alice Story", "stories", { row("Alice Story") }, {}, { guilds = { "stories", firstGuild, secondGuild } })
    local expected = {}
    for i = 1, 4 do
        local sender = { full = string.rep("P", 50) .. i .. "-TestRealm" }
        expected[sender.full] = true
        a.ns.Transport:RememberCandidate(sender.full)
        receive(a, sender, "H", { i <= 2 and firstGuild or secondGuild, "0.1.0", "1", "A" })
    end
    local advertised = {}
    for _ = 1, 8 do
        a.ns.Transport:Hello()
        for _, batch in ipairs(a.ns.Transport.queue) do
            if batch.key == "hello:guild" then
                local decoded = assert(a.ns.Protocol.Decode(batch.packets[1]))
                check(#batch.packets[1] <= 240 and (#decoded.fields - 4) % 2 == 0,
                    "long route advertisements must contain only complete pairs within the wire budget")
                for i = 6, #decoded.fields, 2 do advertised[decoded.fields[i]] = true end
            end
        end
    end
    for endpoint in pairs(expected) do check(advertised[endpoint], "trimming long route pairs must not starve later endpoints") end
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
        local m=a.ns.Protocol.Decode(msg.packet)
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

-- Both wire formats enforce directional permissions and never put a suppressed
-- zone in a packet to a partner or into a forwarded local guild update.
for _,legacy in ipairs({false,true}) do
    local w=worldNew(true)
    local a=w:Add("A","stories",{row("A",30,"MAGE","HiddenArea")})
    local b=w:Add("B","ZDF Fernsehgarten",{row("B",30,"DRUID","SecretArea")})
    if legacy then a.ns.VERSION="0.2.2";b.ns.VERSION="0.2.2" end
    a.ns.db.sharing[b.guild:lower()]={send={zone=false},receive={zone=false}}
    w:Start()
    w:Advance(12)
    local sentFormat=false
    for _,msg in ipairs(w.sent) do
        if msg.from==a then
            local m=a.ns.Protocol.Decode(msg.packet)
            if m.kind==(legacy and "R" or "D") then sentFormat=true end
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

-- An incoming permission never overrides a local ban on forwarding zones.
for _,legacy in ipairs({false,true}) do
    local w=worldNew(false)
    local a=w:Add("A","stories",{row("A"),row("C")},{"B"})
    local b=w:Add("B","ZDF Fernsehgarten",{row("B",31,"DRUID","DoNotRelay")},{"A"})
    local c=w:Add("C","stories",a.roster)
    if legacy then a.ns.VERSION="0.2.2";b.ns.VERSION="0.2.2" end
    a.ns.db.sharing.stories={send={zone=false}}
    w.drop=function(msg) return msg.distribution=="WHISPER" and (msg.target==c.full or msg.from==c) end
    w:Start()
    w:Advance(15)
    local received=a.ns.Model:Rows(nil,b.guild,w.now)
    local relayed=c.ns.Model:Rows(nil,b.guild,w.now)
    check(received[1] and received[1].zone=="DoNotRelay","direct recipient may see zone")
    check(relayed[1] and relayed[1].zone=="","local guild relay must remove restricted zone")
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
    ns.ChatGuard={Retry=function() retries=retries+1 end}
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
    t:Receive(packet(a,"H",{"ZDF Fernsehgarten","0.8.0","0","Q"}),"WHISPER","Other")
    check(inspected and not next(t.inbound),"a protected distribution is ignored before routing")
end

print("Transport integration: " .. checks .. " assertions passed")
