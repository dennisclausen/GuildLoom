local ADDON, ns = ...
local L = ns.L

-- Wire v1: H=guild,version,gateway,Q|A, then (GUILD only) up to four
-- foreignGuild,endpoint pairs. Advertisements stay inside the sender's guild.
-- B/E=guild,id,count,reporter,generatedServerTime;
-- R=guild,id,index,name,level,class,zone,status. A snapshot is committed only
-- after all rows and its matching end frame have arrived. No Lua is evaluated.
local T = { peers = {}, candidates = {}, guildPeers = {}, pending = {}, seen = {}, queue = {}, probes = {}, inbound = {}, awaiting = {} }
ns.Transport = T

local MAX_PEERS, MAX_CANDIDATES, MAX_CONTACTS = 64, 256, 16
local DISCOVERY_SLOTS, DISCOVERY_PROBES, DISCOVERY_INTERVAL = 16, 4, 5
local MAX_ROWS, MAX_PENDING, MAX_QUEUED, MAX_BATCHES = 1000, 12, 4096, 24
-- Bound the time spent waiting behind another full roster. A single large
-- transaction may exceed this soft cap, but later ones wait for fresh data.
local PUBLISH_BACKLOG = 96
local PEER_TTL, TRANSFER_TTL, SNAPSHOT_INTERVAL = 150, 240, 60
local function now() return GetTime and GetTime() or 0 end
local function secret(value) return issecretvalue and issecretvalue(value) end
local function plain(value) return not secret(value) end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end
local function integer(value, minimum, maximum)
    local n = tonumber(value)
    if not n or n ~= math.floor(n) or n < minimum or n > maximum then return nil end
    return n
end
local function ownName()
    local name, realm
    if UnitFullName then name, realm = UnitFullName("player") end
    if not plain(name) then return end
    if not name and UnitName then name, realm = UnitName("player") end
    if not plain(name) or not name then return nil end
    if not plain(realm) then return nil end
    if realm and realm ~= "" then return ns:CanonicalName(name .. "-" .. realm) end
    return ns:CanonicalName(name)
end
local function ownGuild()
    if not GetGuildInfo then return nil end
    local guild = GetGuildInfo("player")
    if plain(guild) and guild and ns:IsMemberGuild(guild) then return ns:GuildName(guild) end
end
local function blocked()
    if ns.Access and not ns.Access:Active() then return true end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return true end
    if C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Chat then
        return C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Chat) == true
    end
    return false
end
local function normalize(value)
    if not plain(value) or type(value) ~= "string" or #value > 120 then return nil end
    return ns:CanonicalName(value)
end
local function connectedChannel()
    if ns.Access and not ns.ChatGuard:Ready("all") then return end
    if not ns.db or not GetChannelName then return nil end
    local id = GetChannelName(ns.db.channel)
    if plain(id) and type(id) == "number" and id > 0 then T.lastChannelID = id; return id end
end
local function configured(name)
    for i, contact in ipairs(ns.db.contacts or {}) do
        if i > MAX_CONTACTS then break end
        local full = normalize(contact)
        if full and full:lower() == name:lower() then return true end
    end
    return false
end

function T:RememberCandidate(name, stamp)
    name = normalize(name)
    if not name then return end
    local key = name:lower()
    if not self.candidates[key] and count(self.candidates) >= MAX_CANDIDATES then
        local oldestKey, oldestTime
        for candidate, time in pairs(self.candidates) do
            if not oldestTime or time < oldestTime then oldestKey, oldestTime = candidate, time end
        end
        if oldestKey then self.candidates[oldestKey] = nil end
    end
    self.candidates[key] = stamp or now()
    local waiting = self.awaiting[key]
    if waiting then
        self.awaiting[key] = nil
        if now() - waiting.time < PEER_TTL then self:Receive(waiting.packet, "WHISPER", waiting.sender) end
    end
end

function T:IsScout()
    local selfName, stamp = ownName(), now()
    if not selfName or stamp < (self.scoutAfter or 0) then return false end
    local ahead = 0
    for name, peer in pairs(self.guildPeers) do
        if stamp - peer.last <= PEER_TTL and name:lower() < selfName:lower() then ahead = ahead + 1 end
    end
    return ahead < 2
end

function T:Endpoints()
    local endpoints, byGuild, stamp = {}, {}, now()
    for name, peer in pairs(self.peers) do
        if peer.confirmed and stamp - peer.last <= PEER_TTL then
            byGuild[peer.guild] = byGuild[peer.guild] or {}
            byGuild[peer.guild][#byGuild[peer.guild] + 1] = name
        end
    end
    for guild, names in pairs(byGuild) do
        table.sort(names, function(a, b)
            if configured(a) ~= configured(b) then return configured(a) end
            return a:lower() < b:lower()
        end)
        for i = 1, math.min(2, #names) do endpoints[#endpoints + 1] = { guild = guild, name = names[i] } end
    end
    table.sort(endpoints, function(a, b)
        if a.guild ~= b.guild then return a.guild:lower() < b.guild:lower() end
        return a.name:lower() < b.name:lower()
    end)
    return endpoints
end

function T:HasRemote()
    local stamp = now()
    for _, peer in pairs(self.peers) do if peer.confirmed and stamp - peer.last <= PEER_TTL then return true end end
    return false
end

function T:IsReporter()
    local selfName, stamp = ownName(), now()
    if not selfName then return false end
    local best = selfName
    local gateway = self:HasRemote()
    for name, peer in pairs(self.guildPeers) do
        if stamp - peer.last <= PEER_TTL and peer.gateway and (not gateway or name:lower() < best:lower()) then
            best, gateway = name, true
        end
    end
    return best == selfName
end

function T:QueuePackets(packets, channel, target, key, priority)
    if ns.Access and (channel~="WHISPER" or not ns.Access:Can("roster") or not ns.Access:PeerCan(target,"roster")) then return false end
    if #packets == 0 then return false end
    for _, batch in ipairs(self.queue) do
        if key and batch.key == key then
            if priority and batch.index == 1 then batch.packets, batch.created = packets, now() end
            return false
        end
    end
    if priority and (#self.queue >= MAX_BATCHES or (self.queuedFrames or 0) + #packets > MAX_QUEUED) then
        for i = #self.queue, 1, -1 do
            if not self.queue[i].priority and self.queue[i].index == 1 then self:DropBatch(i); break end
        end
    end
    if #self.queue >= MAX_BATCHES or (self.queuedFrames or 0) + #packets > MAX_QUEUED then
        self.queueProblem = L["Sync queue full. Try again later"]
        return false
    end
    self.queueProblem = nil
    local batch = { packets = packets, channel = channel, target = target, key = key, index = 1, retries = 0, created = now(), priority = priority }
    if priority then table.insert(self.queue, 1, batch) else self.queue[#self.queue + 1] = batch end
    self.queuedFrames = (self.queuedFrames or 0) + #packets
    return true
end

function T:Queue(kind, fields, channel, target, key)
    local packet, err = ns.Protocol.Encode(ns.db.network, kind, fields)
    if not packet then self.problem = string.format(L["Protocol: %s"],tostring(err)); return false end
    return self:QueuePackets({ packet }, channel, target, key, kind == "H")
end

function T:Hello(target, reply)
    if ns.Access then
        if target then return ns.Access:Probe(target) end
        return
    end
    local guild = ownGuild()
    if not guild or not ns.db.shareRoster then return end
    local stamp = now()
    if target then
        target = normalize(target)
        local selfName = ownName()
        if not target or (selfName and target:lower() == selfName:lower()) then return end
        local cooldown = self.peers[target] and 45 or 300
        if not reply and stamp - (self.probes[target:lower()] or -1000) < cooldown then return end
    end
    local fields = { guild, ns.VERSION, self:HasRemote() and "1" or "0", reply and "A" or "Q" }
    if not target then
        local endpoints = self:Endpoints()
        local first = self.advertCursor or 1
        for i = 1, math.min(4, #endpoints) do
            local endpoint = endpoints[(first + i - 2) % #endpoints + 1]
            fields[#fields + 1], fields[#fields + 2] = endpoint.guild, endpoint.name
        end
        self.advertTotal, self.advertFirst = #endpoints, first
    end
    -- Large legal names may not fit four advertisements in one 240-byte frame.
    while #fields > 4 and not ns.Protocol.Encode(ns.db.network, "H", fields) do
        table.remove(fields); table.remove(fields)
    end
    if not target and (self.advertTotal or 0) > 0 then
        self.advertCursor = (self.advertFirst + math.max(1, (#fields - 4) / 2) - 1) % self.advertTotal + 1
    end
    local key = target and ((reply and "ack:" or "hello:") .. target:lower()) or "hello:guild"
    local queued = self:Queue("H", fields, target and "WHISPER" or "GUILD", target, key)
    if queued and target and not reply then self.probes[target:lower()] = stamp end
    return queued
end

function T:DropBatch(index)
    local batch = table.remove(self.queue, index)
    if not batch then return end
    self.queuedFrames = math.max(0, (self.queuedFrames or 0) - (#batch.packets - batch.index + 1))
    if ns.Access and batch.target and batch.key=="snapshot:"..batch.target then
        ns.RosterSync:DiscardSent(self.localGuild,batch.target)
        self.nextPublish=math.min(self.nextPublish or 0,now()+4)
    end
end

function T:Pump(stamp)
    if blocked() or stamp < (self.nextSend or 0) or not self.queue[1] then return end
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then self.sendProblem = L["Addon messaging is unavailable"]; return end
    local batch = self.queue[1]
    if ns.Access and (batch.channel~="WHISPER" or not ns.Access:Can("roster") or not ns.Access:PeerCan(batch.target,"roster")) then
        self:DropBatch(1);return
    end
    if stamp - batch.created > TRANSFER_TTL then self:DropBatch(1); self.sendProblem = L["Sync timed out"]; return end
    if batch.channel == "GUILD" and not ownGuild() then self:DropBatch(1); return end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, batch.packets[batch.index], batch.channel, batch.target)
    self.nextSend = stamp + 0.125
    if ok and (result == 0 or result == true) then
        batch.index, batch.retries = batch.index + 1, 0
        self.queuedFrames = math.max(0, self.queuedFrames - 1)
        if batch.index > #batch.packets then table.remove(self.queue, 1) end
        self.sendProblem = nil
    elseif ok and (result == 3 or result == 8 or result == 11) then
        -- Results are enum values, not booleans. A throttle never commits a row.
        self.nextSend = stamp + (result == 11 and 3 or 1.5)
        self.sendProblem = result == 11 and L["WoW has paused addon messaging"] or L["WoW is throttling sync"]
    else
        self.sendProblem = string.format(L["Send failed (%s)"],tostring(ok and result or "API"))
        self:DropBatch(1)
        if batch.target and result == 12 then
            if ns.Access then ns.Access:Drop(batch.target) else self.peers[batch.target] = nil end
        end
    end
end

function T:ScanRoster()
    if ns.Access and (not ns.Access:Can("roster") or ns.Access:Role()=="guest") then return false end
    local guild = ownGuild()
    if not guild or not GetNumGuildMembers or not GetGuildRosterInfo then return false end
    local total, expectedOnline = GetNumGuildMembers()
    if not plain(total) or not integer(total, 0, MAX_ROWS) then return false end
    -- While this reporting character is logged into a guild, its total roster
    -- cannot be empty. Some login events precede cache population; keep that
    -- state unknown even if GUILD_ROSTER_UPDATE has already fired once.
    if total == 0 then return false end
    local rows = {}
    for i = 1, total do
        local name, rank, index, level, _, zone, _, _, online, status, class = GetGuildRosterInfo(i)
        if not plain(name) or not name or not plain(online) then return false end
        if online then
            name = normalize(name)
            if not name or not plain(level) or not plain(zone) or not plain(class) or not plain(status) then return false end
            rows[#rows + 1] = {
                name = name, level = level or 0, class = class or "UNKNOWN", zone = zone or "",
                status = status == 1 and "AFK" or status == 2 and "DND" or "ONLINE",
                officer = ns.OfficerAlerts and plain(rank) and plain(index) and ns.OfficerAlerts:IsOfficer(rank,index) or false,
            }
        end
    end
    -- A partial cache must not look like a logout followed by a fresh login.
    if #rows==0 or not plain(expectedOnline)
        or (type(expectedOnline)=="number" and #rows<expectedOnline) then return false end
    local stamp,player = now(),ownName()
    local changed=self.localGuild~=guild or ns.RosterSync:Changed(self.localRows,rows)
    local snapshot=ns.Model.snapshots[guild:lower()]
    -- Login and manual refresh can deliver the very same roster several
    -- times in one frame. Avoid cloning and redrawing it on every event.
    if not changed and snapshot and snapshot.source=="local" and stamp-snapshot.time<1 then return true end
    local ok,previous,current=ns.Model:Replace(guild,rows,player,stamp,"local")
    if not ok then return false end
    if ns.OfficerAlerts then ns.OfficerAlerts:Observe(previous,current,player,stamp) end
    if changed then
        self.nextPublish = math.min(self.nextPublish or 0, stamp + 1)
    end
    self.localRows, self.localGuild, self.lastScan = rows, guild, stamp
    return true
end

function T:MakeSnapshot(guild, rows, reporter, id, observation)
    self.sequence = (self.sequence or 0) + 1
    id = id or ((self.session or "0") .. ":" .. self.sequence)
    if not GetServerTime then self.problem = L["Server time is unavailable for roster sync"]; return end
    local generated = observation or GetServerTime() - math.max(0, math.floor(now() - (self.lastScan or now())))
    local packets = {}
    local function add(kind, fields)
        local packet, err = ns.Protocol.Encode(ns.db.network, kind, fields)
        if not packet then self.problem = string.format(L["Roster exceeds protocol limits: %s"],tostring(err)); return false end
        packets[#packets + 1] = packet
        return true
    end
    if not add("B", { guild, id, tostring(#rows), reporter, tostring(generated) }) then return end
    for i, row in ipairs(rows) do
        if not add("R", { guild, id, tostring(i), row.name, tostring(row.level), row.class, row.zone, row.status }) then return end
    end
    if not add("E", { guild, id, tostring(#rows), reporter, tostring(generated) }) then return end
    return packets, id
end

function T:Publish(force, target)
    if not ns.db.shareRoster or not ownGuild() or blocked() then return end
    if not force and not self:IsReporter() then return end
    if not self.localRows or now() - (self.lastScan or 0) > 40 then self:ScanRoster() end
    if not self.localRows or now() - (self.lastScan or 0) > 40 or self.localGuild ~= ownGuild() then
        self.problem = L["Local guild roster is not available yet"]
        return
    end
    local reporter = ownName()
    if not reporter then return end
    if not GetServerTime then self.problem = L["Server time is unavailable for roster sync"]; return end
    local generated = GetServerTime() - math.max(0, math.floor(now() - self.lastScan))
    self.problem = nil
    if ns.Access then
        if not ns.Access:Can("roster") or ns.Access:Role()=="guest" then return end
        local names={}
        for name,p in pairs(self.peers) do
            if (not target or target==name) and ns.Access:PeerCan(name,"roster")
                and (not p.native or p.guild~=self.localGuild) and ns:Allows(p.guild,"roster","send") then
                names[#names+1]=name
            end
        end
        table.sort(names)
        local first=((self.publishCursor or 1)-1)%math.max(1,#names)+1
        for i=1,#names do
            local index=(first+i-2)%#names+1
            local name=names[index]
            local p=ns.Access:Peer(name)
            local key="snapshot:"..name
            local busy=false
            for _,batch in ipairs(self.queue) do if batch.key==key then busy=true;break end end
            if p and not busy then
                if not target and (self.queuedFrames or 0)>=PUBLISH_BACKLOG then
                    self.publishCursor=index
                    self.nextPublish=now()+1
                    return
                end
                local rows=self.localRows
                if p.role=="guest" or not ns:Allows(p.home,"zone","send") then rows=ns.RosterSync:WithoutZones(rows) end
                if not ns.RosterSync:Send(self.localGuild,rows,generated,name,key,false,reporter) then
                    if not target then self.publishCursor=index end
                    self.nextPublish=now()+4
                    return
                end
            elseif busy then self.nextPublish=math.min(self.nextPublish or 0,now()+4) end
        end
        return
    end
    local destinations = {}
    for name, peer in pairs(self.peers) do
        if peer.confirmed and (not target or target == name) and now() - peer.last <= PEER_TTL and peer.guild ~= self.localGuild
            and ns:Allows(peer.guild,"roster","send") then
            local previous = destinations[peer.guild]
            if not previous or (configured(name) and not configured(previous)) or (configured(name) == configured(previous) and name < previous) then destinations[peer.guild] = name end
        end
    end
    local guilds = {}
    for guild in pairs(destinations) do guilds[#guilds + 1] = guild end
    table.sort(guilds)
    local first = target and 1 or ((self.publishCursor or 1) - 1) % math.max(1, #guilds) + 1
    for i = 1, #guilds do
        local index = (first + i - 2) % #guilds + 1
        local guild = guilds[index]
        local key = "snapshot:" .. self.localGuild .. ":" .. guild
        local exists = false
        for _, batch in ipairs(self.queue) do if batch.key == key then exists = true; break end end
        if exists then
            self.nextPublish=math.min(self.nextPublish or 0,now()+3)
        else
            local name,rows = destinations[guild],self.localRows
            if not ns:Allows(guild,"zone","send") then rows=ns.RosterSync:WithoutZones(rows) end
            if not ns.RosterSync:Send(self.localGuild,rows,generated,name,key,not ns.RosterSync:Compatible(self.peers[name].version),reporter) then
                if not target then self.publishCursor = index end
                return
            end
        end
        if not target then self.publishCursor = index % #guilds + 1 end
    end
end

function T:ChannelMembers(request)
    if not ns.db.shareRoster or blocked() or not connectedChannel() or not GetNumDisplayChannels or not GetChannelDisplayInfo then return end
    local stamp, scout = now(), self:IsScout()
    if not scout and not next(self.awaiting) then return end
    if not request and stamp < (self.nextChannelScan or 0) then return end
    self.nextChannelScan = stamp + DISCOVERY_INTERVAL
    local total = GetNumDisplayChannels()
    if not plain(total) or not integer(total, 0, 200) then return end
    for displayIndex = 1, total do
        local name, header, _, channelID, members, active = GetChannelDisplayInfo(displayIndex)
        if plain(name) and name and plain(header) and not header and plain(channelID) and channelID == connectedChannel() then
            if not plain(members) or not plain(active) then return end
            self.displayIndex = displayIndex
            local refresh = self.missingChannelRows and stamp - (self.requestedAt or -100) >= 10
            if (request or self.requestedDisplay ~= displayIndex or refresh) and SetSelectedDisplayChannel then
                SetSelectedDisplayChannel(displayIndex)
                self.requestedDisplay, self.requestedAt = displayIndex, stamp
            end
            members = integer(members, 0, 100000)
            self.channelMemberCount = members
            self.missingChannelRows = not members or members == 0
            if members and members > 0 and active ~= false and C_ChatInfo and C_ChatInfo.GetChannelRosterInfo then
                local cursor, probes = ((self.discoveryCursor or 1) - 1) % members + 1, 0
                for _ = 1, math.min(members, DISCOVERY_SLOTS) do
                    local member = C_ChatInfo.GetChannelRosterInfo(displayIndex, cursor)
                    member = normalize(member)
                    if not member then self.missingChannelRows = true end
                    if member and member ~= ownName() then
                        self:RememberCandidate(member, stamp)
                        local cooling = stamp - (self.probes[member:lower()] or -1000) < (self.peers[member] and 45 or 300)
                        local denied=ns.Access and ns.Access.account.blocked[member:lower()]
                        if scout and not denied and not self.guildPeers[member] and not self.peers[member] and not cooling then
                            -- Leave the cursor on an unsent candidate when the
                            -- budget or queue is full. Later rows cannot starve.
                            if probes >= DISCOVERY_PROBES or not self:Hello(member) then break end
                            probes = probes + 1
                        end
                    end
                    cursor = cursor % members + 1
                    self.discoveryCursor = cursor
                end
            end
            return
        end
    end
end

function T:Discover(request)
    if not ns.db.shareRoster or blocked() then return end
    for i, contact in ipairs(ns.db.contacts or {}) do
        if i > MAX_CONTACTS then break end
        self:Hello(contact)
    end
    for name in pairs(self.peers) do self:Hello(name) end
    self:ChannelMembers(request)
end

local function chatFrame()
    return ns.Alliance and ns.Alliance:ChatFrame() or DEFAULT_CHAT_FRAME
end
local function attachChannel()
    local frame = chatFrame()
    if frame and frame.AddChannel then pcall(frame.AddChannel,frame,ns.db.channel) end
end

function T:JoinChannel()
    if ns.Access then
        if not ns.Access:Active() then return false end
        local ok,err=ns.ChatGuard:Join("all",chatFrame())
        self.chatProblem=not ok and err or nil
        if ok and ns.ChatGuard:Ready("all") then attachChannel() end
        return ok
    end
    if connectedChannel() then
        attachChannel()
        return true
    end
    if now() - (self.lastJoin or -100) < 30 then return false end
    self.lastJoin = now()
    if JoinPermanentChannel then
        local frame = chatFrame()
        local frameID = frame and frame.GetID and frame:GetID() or 1
        local ok = pcall(JoinPermanentChannel, ns.db.channel, "", frameID, 1)
        if not ok then self.problem = L["Could not join the chat channel"] end
        return ok
    end
    self.problem = L["Chat channel API unavailable"]
    return false
end

function T:Connect(automatic)
    if not automatic and ns.ChatGuard and ns.ChatGuard.Retry then ns.ChatGuard:Retry() end
    if not self.started then self:Start() end
    self:JoinChannel()
    self:RequestRefresh()
    self:Discover(true)
    self:Hello()
    self.nextChannelScan, self.nextDiscovery = 0, 0
    ns:Changed()
end

function T:RequestRefresh()
    local stamp = now()
    if stamp - (self.lastRequest or -100) < 10 then return false end
    self.lastRequest = stamp
    if ownGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    self:ScanRoster()
    self:Discover(false)
    self:Publish()
    return true
end

function T:FlushChat(automatic)
    local draft, id = self.pendingChat, connectedChannel()
    if not draft or not id or draft.channel ~= ns.db.channel then return false end
    if automatic then
        -- Rejoining can take long enough for the player to start a whisper.
        -- Leave that editor untouched and offer manual recovery instead.
        local get=ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
        local active=ACTIVE_CHAT_EDIT_BOX
        if get then
            local ok,box=pcall(get)
            if not ok then return false end
            active=box
        end
        if active then
            draft.expired=true
            ns:Print(L["Your draft has been saved. Use /loom to open it once connected."])
            return false
        end
    end
    local prefix = "/" .. id .. " "
    local initial = prefix .. (ns.Emoji and ns.Emoji:Encode(draft.text, 255 - #prefix) or draft.text)
    local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    local ok,editor=pcall(open,initial,chatFrame())
    if not ok or editor==false then
        draft.expired=true
        ns:Print(L["WoW chat input is unavailable. Your draft has been saved."])
        return false
    end
    self.pendingChat = nil
    if ns.Emoji and ns.Emoji.OnDraft then ns.Emoji:OnDraft(editor, id) end
    return true
end

function T:OpenChat(text)
    if ns.Access and not ns.Access:Can("chat") then return false end
    text = text or ""
    if text == "" and self.pendingChat and self.pendingChat.channel == ns.db.channel then text = self.pendingChat.text end
    self.pendingChat = { text = text, channel = ns.db.channel, expires = now() + 120 }
    local id = connectedChannel()
    if not id then
        self:Connect(true)
        if self:FlushChat() then return true end
        ns:Print(L["Joining chat. Your draft will open in WoW chat once connected. Press Enter to send."])
        return false -- The draft is retained, but no editor or delivery is claimed.
    end
    -- The user's Enter key sends through Blizzard's native edit box. No chat
    -- message, hidden or visible, is sent by this method or by a timer.
    return self:FlushChat()
end

function T:AcceptRate(sender, stamp)
    local rate = self.inbound[sender]
    if not rate or stamp - rate.start >= 1 then
        if not rate and count(self.inbound) >= 1024 then return false end
        rate = { start = stamp, n = 0 }; self.inbound[sender] = rate
    end
    rate.n = rate.n + 1
    return rate.n <= 48
end

function T:Receive(packet, distribution, rawSender)
    if not ns.db.shareRoster or blocked() or not plain(packet) or not plain(rawSender) or not plain(distribution) then return end
    if distribution ~= "GUILD" and distribution ~= "WHISPER" then return end
    local sender, guild, stamp = normalize(rawSender), ownGuild(), now()
    if ns.Access and (distribution~="WHISPER" or not ns.Access:Can("roster") or not ns.Access:PeerCan(sender,"roster")) then return end
    if ns.Access and not guild then guild=ns.Access:Home() end
    if not sender or not guild or sender == ownName() or not self:AcceptRate(sender, stamp) then return end
    local message = ns.Protocol.Decode(packet)
    if not message or message.network ~= ns.db.network then return end
    local fields, kind = message.fields, message.kind
    local sourceGuild = fields[1]
    if not ns:IsMemberGuild(sourceGuild) then return end
    sourceGuild = ns:GuildName(sourceGuild)
    if ns.Access then
        local p=ns.Access:Peer(sender)
        if kind=="Q" then
            if #fields==2 and fields[2]==ownName() and ownGuild() then ns.RosterSync:Respond(sourceGuild,sender,distribution,stamp,ownGuild()) end
        elseif kind=="D" and p and p.native and sourceGuild==p.home and (sourceGuild~=ownGuild() or ns.Access:Role()=="guest")
            and ns:Allows(sourceGuild,"roster","receive") and fields[2] and #fields[2]<=48 then
            ns.RosterSync:Receive(fields,sourceGuild,sender,distribution,stamp,guild)
        end
        return
    end
    if kind == "H" then
        if #fields < 4 or (#fields - 4) % 2 ~= 0 or (fields[3] ~= "0" and fields[3] ~= "1") or (fields[4] ~= "Q" and fields[4] ~= "A") then return end
        if distribution == "GUILD" then
            if sourceGuild ~= guild then return end
            local routes = {}
            for i = 5, #fields, 2 do
                local routeGuild, endpoint = ns:GuildName(fields[i]), normalize(fields[i + 1])
                if not routeGuild or routeGuild == guild or not endpoint then return end
                routes[#routes + 1] = { guild = routeGuild, name = endpoint }
            end
            if self.guildPeers[sender] or count(self.guildPeers) < 1000 then self.guildPeers[sender] = { last = stamp, gateway = fields[3] == "1", version = fields[2] } end
            for _, route in ipairs(routes) do
                self:RememberCandidate(route.name, stamp)
                if self:IsScout() then self:Hello(route.name) end
            end
        elseif sourceGuild ~= guild and #fields == 4 then
            local candidate = self.candidates[sender:lower()]
            if not (configured(sender) or (candidate and stamp - candidate <= PEER_TTL) or self.peers[sender]) then
                if connectedChannel() and (self.awaiting[sender:lower()] or count(self.awaiting) < 16) then
                    self.awaiting[sender:lower()] = { sender = sender, packet = packet, time = stamp }
                    self.nextChannelScan = math.min(self.nextChannelScan or stamp, stamp + 1)
                end
                return
            end
            if not self.peers[sender] then
                local sameGuild = 0
                for _, other in pairs(self.peers) do if other.guild == sourceGuild then sameGuild = sameGuild + 1 end end
                if sameGuild >= 2 and not configured(sender) then return end
                if count(self.peers) >= MAX_PEERS then return end
            end
            local previous = self.peers[sender]
            local confirmed = fields[4] == "A" or (previous and previous.confirmed) or false
            local newlyConfirmed = confirmed and (not previous or not previous.confirmed)
            self.peers[sender] = { guild = sourceGuild, last = stamp, version = fields[2], confirmed = confirmed }
            if fields[4] == "Q" then
                if not confirmed then
                    self.probes[sender:lower()] = nil
                    self:Hello(sender)
                end
                -- Insert the acknowledgement after the reciprocal request so
                -- the priority queue sends A first and cannot form a Q loop.
                self:Hello(sender, true)
                -- A configured endpoint can be a non-reporter. Answer its
                -- explicit refresh request even if another gateway is elected.
                self:Publish(true, sender)
            end
            if newlyConfirmed then self:Hello(); self:Publish(true, sender) end
            ns:Changed()
        end
        return
    end
    local peer = self.peers[sender]
    if kind == "Q" then
        if #fields == 2 and fields[2] == ownName() then ns.RosterSync:Respond(sourceGuild,sender,distribution,stamp,guild) end
        return
    end
    if not ns:Allows(sourceGuild,"roster","receive") then return end
    if distribution == "WHISPER" and (not peer or not peer.confirmed or peer.guild ~= sourceGuild or stamp - peer.last > PEER_TTL) then return end
    if distribution == "GUILD" and sourceGuild == guild then return end
    if peer then peer.last = stamp end
    local id = fields[2]
    if type(id) ~= "string" or #id == 0 or #id > 48 then return end
    if kind == "D" then ns.RosterSync:Receive(fields,sourceGuild,sender,distribution,stamp,guild); return end
    local key = sender .. "\031" .. sourceGuild .. "\031" .. id
    if kind == "B" then
        if #fields ~= 5 or not GetServerTime then return end
        local rows, reporter = integer(fields[3], 0, MAX_ROWS), normalize(fields[4])
        local generated = integer(fields[5], 1, 4294967295)
        if not rows or not reporter or (distribution == "WHISPER" and reporter ~= sender) then return end
        local epoch = GetServerTime()
        if not generated or generated > epoch + 5 or epoch - generated >= 180 then return end
        local seenKey = reporter .. "\031" .. sourceGuild .. "\031" .. id
        if self.seen[seenKey] then return end
        if not self.pending[key] and count(self.pending) >= MAX_PENDING then return end
        local perSender = 0
        for _, pending in pairs(self.pending) do if pending.sender == sender then perSender = perSender + 1 end end
        if perSender >= 2 and not self.pending[key] then return end
        self.pending[key] = { sender = sender, guild = sourceGuild, id = id, reporter = reporter, generated = generated, expected = rows, rows = {}, received = 0, started = stamp, packets = { packet }, seenKey = seenKey, distribution = distribution }
    elseif kind == "R" then
        local pending = self.pending[key]
        if not pending or #fields ~= 8 then return end
        local index, level = integer(fields[3], 1, pending.expected), integer(fields[5], 1, 255)
        local name = normalize(fields[4])
        if not index or not level or not name or #fields[6] > 24 or #fields[7] > 160 then self.pending[key] = nil; return end
        if fields[8] ~= "ONLINE" and fields[8] ~= "AFK" and fields[8] ~= "DND" then self.pending[key] = nil; return end
        if pending.rows[index] then return end
        if not ns:Allows(sourceGuild,"zone","receive") then
            fields[7]=""
            packet=ns.Protocol.Encode(ns.db.network,"R",fields)
            if not packet then self.pending[key]=nil; return end
        end
        pending.rows[index] = { name = name, level = level, class = fields[6], zone = fields[7], status = fields[8] }
        pending.received = pending.received + 1
        pending.packets[#pending.packets + 1] = packet
    elseif kind == "E" then
        local pending = self.pending[key]
        if not pending then return end
        self.pending[key] = nil
        if #fields ~= 5 or integer(fields[3], 0, MAX_ROWS) ~= pending.expected or normalize(fields[4]) ~= pending.reporter or pending.received ~= pending.expected or tonumber(fields[5]) ~= pending.generated or not GetServerTime then return end
        if stamp - pending.started > TRANSFER_TTL or self.seen[pending.seenKey] then return end
        local age = GetServerTime() - pending.generated
        if age < -5 or age >= 180 then return end
        age = math.max(0, age)
        for i = 1, pending.expected do if not pending.rows[i] then return end end
        local existing = ns.Model.snapshots[pending.guild:lower()]
        if existing and existing.generated and existing.generated > pending.generated then return end
        if not ns.Model:Replace(pending.guild, pending.rows, pending.reporter, stamp - age, "remote") then return end
        ns.Model.snapshots[pending.guild:lower()].generated = pending.generated
        if count(self.seen) >= 512 then
            local oldestKey, oldestTime
            for seenKey, time in pairs(self.seen) do if not oldestTime or time < oldestTime then oldestKey, oldestTime = seenKey, time end end
            if oldestKey then self.seen[oldestKey] = nil end
        end
        self.seen[pending.seenKey] = stamp
        if distribution == "WHISPER" and ns:Allows(guild,"roster","send") then
            if not ns:Allows(guild,"zone","send") then
                pending.packets=self:MakeSnapshot(pending.guild,ns.RosterSync:WithoutZones(pending.rows),pending.reporter,pending.id,pending.generated)
                if not pending.packets then return end
            else
                pending.packets[#pending.packets + 1] = packet
            end
            self:QueuePackets(pending.packets, "GUILD", nil, "relay:" .. pending.seenKey)
        end
    end
end

function T:Tick()
    if not self.started or not ns.db then return end
    if ns.Access and not ns.Access:Active() then return end
    local stamp, restricted = now(), blocked()
    if restricted and not self.wasBlocked then
        self.wasBlocked, self.pausedPeers = true, {}
        for name, peer in pairs(self.peers) do self.pausedPeers[name] = peer.guild end
        -- A paused transfer can outlive its observation. Restart complete fresh
        -- transactions on recovery instead of replaying an obsolete queue.
        self.queue, self.pending, self.queuedFrames = {}, {}, 0
        ns.RosterSync:Reset()
    elseif not restricted and self.wasBlocked then
        self.wasBlocked = false
        self.localRows, self.lastRequest = nil, nil
        self.nextRoster, self.nextHello, self.nextDiscovery, self.nextChannelScan, self.nextSend = 0, 0, 0, 0, 0
        for name in pairs(self.pausedPeers or {}) do
            self.probes[name:lower()] = nil
            self:RememberCandidate(name, stamp)
            self:Hello(name)
        end
        self.pausedPeers = nil
    end
    self:Pump(stamp)
    if stamp < (self.nextMaintenance or 0) then return end
    self.nextMaintenance = stamp + 1
    ns.RosterSync:Expire(stamp)
    for name, peer in pairs(self.peers) do if stamp - peer.last > PEER_TTL then self.peers[name] = nil end end
    for name, peer in pairs(self.guildPeers) do if stamp - peer.last > PEER_TTL then self.guildPeers[name] = nil end end
    for name, time in pairs(self.candidates) do if stamp - time > PEER_TTL then self.candidates[name] = nil end end
    for name, time in pairs(self.probes) do if stamp - time > 300 then self.probes[name] = nil end end
    for name, waiting in pairs(self.awaiting) do if stamp - waiting.time > PEER_TTL then self.awaiting[name] = nil end end
    for name, rate in pairs(self.inbound) do if stamp - rate.start > 60 then self.inbound[name] = nil end end
    for key, pending in pairs(self.pending) do if stamp - pending.started > TRANSFER_TTL then self.pending[key] = nil end end
    for key, time in pairs(self.seen) do if stamp - time > 300 then self.seen[key] = nil end end
    ns.Model:Expire(stamp)
    if not restricted then
        if not connectedChannel() then self:JoinChannel() end
        if stamp >= (self.nextRoster or 0) then self.nextRoster = stamp + 30; self:RequestRefresh() end
        if stamp >= (self.nextHello or 0) then self.nextHello = stamp + 45; self:Hello() end
        if stamp >= (self.nextDiscovery or 0) then self.nextDiscovery = stamp + DISCOVERY_INTERVAL; self:Discover(false) end
        if stamp >= (self.nextPublish or 0) then self.nextPublish = stamp + SNAPSHOT_INTERVAL; self:Publish() end
        if self.pendingChat and not self.pendingChat.expired then
            if stamp >= self.pendingChat.expires then
                self.pendingChat.expired = true
                ns:Print(L["Your draft has been saved. Use /loom to open it once connected."])
            else self:FlushChat(true) end
        end
    end
end

function T:Start()
    if self.started then return end
    self.started = true
    self.scoutAfter = now() + 2
    self.session = tostring(math.floor(now() * 1000)) .. ":" .. tostring(math.random(1000, 9999))
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, ns.PREFIX)
        if not ok or (result ~= 0 and result ~= true) then self.problem = L["Could not register the addon message prefix"] end
    end
    self:JoinChannel()
    self.nextDiscovery = now() + 2
    if C_Timer and C_Timer.NewTicker then
        self.ticker = C_Timer.NewTicker(0.125, function() T:Tick() end)
    else
        self.frame = self.frame or CreateFrame("Frame")
        self.frame:SetScript("OnUpdate", function() T:Tick() end)
    end
    self:RequestRefresh()
    self:Hello()
end

function T:Reconfigure(old)
    ns.RosterSync:Reset()
    if ns.Access then ns.Access:ResetOnline();self.pendingChat=nil end
    if old and old.channel ~= ns.db.channel and LeaveChannelByName then LeaveChannelByName(old.channel) end
    self.peers, self.candidates, self.guildPeers, self.pending, self.seen, self.awaiting = {}, {}, {}, {}, {}, {}
    self.queue, self.probes, self.inbound, self.queuedFrames = {}, {}, {}, 0
    self.localRows, self.localGuild, self.rosterReceived = nil, nil, nil
    self.lastRequest, self.nextRoster, self.nextHello, self.nextPublish = nil, 0, 0, 0
    self.lastJoin, self.lastChannelID, self.requestedDisplay, self.requestedAt = nil, nil, nil, nil
    self.nextDiscovery, self.nextChannelScan, self.discoveryCursor, self.channelMemberCount = 0, 0, 1, nil
    self.missingChannelRows, self.pausedPeers, self.wasBlocked = nil, nil, nil
    self.problem, self.sendProblem, self.queueProblem = nil, nil, nil
    self.advertCursor, self.publishCursor = 1, 1
    self.scoutAfter = now() + 2
    if not ns.Access or ns.Access:Active() then
        self:JoinChannel()
        if self.started then self:Connect(true) end
    end
end

function T:OnEvent(event, ...)
    if not self.started or not ns.db then return end
    if event == "CHAT_MSG_ADDON" then
        local prefix, packet, distribution, sender = ...
        if plain(prefix) and prefix == ns.PREFIX then self:Receive(packet, distribution, sender) end
    elseif event == "GUILD_ROSTER_UPDATE" then
        self.rosterReceived = true
        self:ScanRoster()
    elseif event == "PLAYER_GUILD_UPDATE" then
        local unit = ...
        if not plain(unit) or (unit and unit ~= "player") then return end
        ns.Model:Reset()
        self:Reconfigure()
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:JoinChannel(); self:RequestRefresh()
    elseif event == "CHANNEL_ROSTER_UPDATE" or event == "CHANNEL_COUNT_UPDATE" or event == "CHANNEL_UI_UPDATE" then
        self.nextChannelScan = math.min(self.nextChannelScan or 0, now() + 1)
    elseif event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_CHANNEL_JOIN" then
        if blocked() then return end
        local _, sender, _, _, _, _, _, channelID = ...
        local id = connectedChannel()
        if id and plain(channelID) and channelID == id then
            sender = normalize(sender)
            if sender then self:RememberCandidate(sender); if self:IsScout() then self:Hello(sender) end end
        end
    elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
        if blocked() then return end
        local notice, _, _, channelName, _, _, _, channelID = ...
        local id = connectedChannel() or self.lastChannelID
        if id and plain(channelID) and channelID == id and plain(notice) then
            if notice == "YOU_CHANGED" then
                attachChannel()
                self.nextChannelScan, self.nextDiscovery = 0, 0
            elseif notice == "YOU_LEFT" then
                self.lastChannelID, self.requestedDisplay = nil, nil
                self.problem = L["Chat disconnected. GuildLoom will try again"]
            end
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" or event == "PLAYER_LEVEL_UP" or event == "PLAYER_FLAGS_CHANGED" then
        self.nextRoster = math.min(self.nextRoster or 0, now() + 1)
    end
end

function T:Status()
    if not self.started then return L["Not connected yet"] end
    if ns.Access and not ns.Access:Active() then return ns.Access:Status() end
    if ns.Access and ns.ChatGuard:Status() then return ns.ChatGuard:Status() end
    local channel = connectedChannel() and L["Chat connected"] or L["Chat disconnected"]
    if self.pendingChat then channel = channel .. L[" · Chat draft saved"] end
    if not ns.db.shareRoster then return channel .. L[" · Roster sharing disabled"] end
    if not ownGuild() and not ns.Access then return channel .. L[" · Your guild is outside the alliance"] end
    if ns.Access and not ownGuild() then channel=channel.." · "..(ns.Access:Role()=="guest" and L["Guest"] or L["Alt"]) end
    if blocked() then return channel .. L[" · Sync paused by WoW"] end
    local problem = self.problem or self.sendProblem or self.queueProblem
    local detail = problem and (" · " .. problem) or ""
    local confirmed, pending = 0, 0
    for _, peer in pairs(self.peers) do if peer.confirmed then confirmed = confirmed + 1 else pending = pending + 1 end end
    local discovery = confirmed == 0 and L[" · Finding peers"] or ""
    if pending > 0 then discovery = discovery .. " · " .. string.format(L["Pending handshakes: %d"],pending) end
    if self.missingChannelRows then discovery = discovery .. L[" · Requesting channel roster"] end
    local queued = (self.queuedFrames or 0) > 0 and (" · " .. string.format(L["Queued packets: %d"],self.queuedFrames)) or ""
    return channel .. " · " .. string.format(L["Peers: %d"],confirmed) .. discovery .. detail .. queued
end
