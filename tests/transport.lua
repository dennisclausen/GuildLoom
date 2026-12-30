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
            roster = roster, active = true, joined = false, lines = {}, chatCalls = 0 }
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
            return row.name, "Member", 4, row.level, row.class, row.zone, "", "",
                row.online ~= false, row.status or 0, row.class
        end
        env.issecretvalue = function(value) return type(value) == "table" and value.secret == true end
        env.C_GuildInfo = { GuildRoster = function() client.rosterRequests = (client.rosterRequests or 0) + 1 end }
        env.DEFAULT_CHAT_FRAME = {
            AddMessage = function(_, line) client.lines[#client.lines + 1] = line end,
            AddChannel = function() end,
            GetID = function() return 1 end,
        }
        env.JoinPermanentChannel = function() client.joined = true end
        env.LeaveChannelByName = function() client.joined = false end
        env.GetChannelName = function() return client.joined and 7 or 0 end
        env.GetNumDisplayChannels = function() return client.joined and 1 or 0 end
        env.GetChannelDisplayInfo = function()
            return client.ns.db.channel, false, false, 7, world.discovery and #world.clients or 0, true
        end
        env.SetSelectedDisplayChannel = function() end
        env.ChatFrameUtil = { OpenChat = function(text) client.openedChat = text end }
        env.SendChatMessage = function() client.chatCalls = client.chatCalls + 1 end
        env.C_ChatInfo = {
            RegisterAddonMessagePrefix = function() return 0 end,
            InChatMessagingLockdown = function() return client.blocked == true end,
            AreOutgoingAddonChatMessagesRestricted = function() return client.blocked == true end,
            GetChannelRosterInfo = function(_, index)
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
        loadIn("GuildLoom/Core.lua", env, ns)
        ns.db = ns.Copy(ns.DEFAULTS)
        ns.db.contacts = contacts or {}
        for key, value in pairs(overrides or {}) do ns.db[key] = value end
        for _, module in ipairs({ "Protocol", "Model", "Transport" }) do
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

local function row(name, level, class, zone, status)
    return { name = name, level = level or 30, class = class or "MAGE",
        zone = zone or "Westfall", status = status or 0 }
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
    world:Advance(30)
    check(modelCount(a, b.guild) == 2, "discovery must deliver the entire foreign roster")
    check(modelCount(b, a.guild) == 2, "foreign roster must flow in both directions")
    check(a.ns.Model:Summary(world.now).fresh == 2, "both guilds must have fresh snapshots")
    local foreign = a.ns.Model:Rows(nil, b.guild, world.now)
    check(foreign[1].status == "DND" and foreign[1].zone == "Duskwood", "status and zone must survive the wire")
    check(a.ns.Transport:OpenChat("Hallo") and a.openedChat == "/7 Hallo", "chat must use native channel input")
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
        if sent.from == z and sent.distribution == "GUILD" and decoded and decoded.kind == "E"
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

print("Transport integration: " .. checks .. " assertions passed")
