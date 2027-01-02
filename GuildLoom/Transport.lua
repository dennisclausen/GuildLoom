local ADDON, ns = ...
local L = ns.L

-- GL4 Access owns peer verification. Roster frames use direct whispers
-- between confirmed members or roster-enabled guests only.
local T = { peers = {}, queue = {}, inbound = {}, departed = {}, contactRetry = {} }
ns.Transport = T

local MAX_CONTACTS = 16
local DISCOVERY_SLOTS, DISCOVERY_PROBES, DISCOVERY_INTERVAL = 16, 4, 5
local MAX_ROWS, MAX_QUEUED, MAX_BATCHES = 1000, 4096, 24
-- Bound the time spent waiting behind another full roster. A single large
-- transaction may exceed this soft cap, but later ones wait for fresh data.
local PUBLISH_BACKLOG = 96
local PEER_TTL, TRANSFER_TTL, SNAPSHOT_INTERVAL = 150, 240, 60
local CONTACT_RETRY = 300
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
    return ns:PlayerName()
end
local function ownGuild()
    if not GetGuildInfo then return nil end
    local guild = GetGuildInfo("player")
    if plain(guild) and guild and ns:IsMemberGuild(guild) then return ns:GuildName(guild) end
end
local function blocked()
    if not ns.Access:Active() then return true end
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
    if not ns.ChatGuard:Ready("all") then return end
    if not ns.db or not GetChannelName then return nil end
    local id = GetChannelName(ns.db.channel)
    if plain(id) and type(id) == "number" and id > 0 then T.lastChannelID = id; return id end
end
local function canExchange(channel, name)
    return channel=="WHISPER" and ns.Access:Can("roster") and ns.Access:PeerCan(name,"roster")
end

-- WoW can keep a departed character in the channel list after logout.
-- Avoid creating the failed WHISPER in the first place. Never filter system
-- messages, which could also describe a player's own manual whisper.
function T:PeerLeft(name)
    local key=name:lower()
    if self.departed[key] or count(self.departed)<512 then self.departed[key]=now()+PEER_TTL end
    for _,contact in ipairs(ns.db.contacts or {}) do
        if contact:lower()==key then self.contactRetry[key]=now()+CONTACT_RETRY;break end
    end
end
function T:PeerArrived(name)
    local key=name:lower()
    self.departed[key],self.contactRetry[key]=nil,nil
    if self.offlineGuild then self.offlineGuild[key]=nil end
end
local function connectedMains()
    local mains={}
    for key,p in pairs(ns.Access.online) do
        if p.ready then mains[p.main:lower()]=key end
    end
    return mains
end
local function candidate(self,name,mains,stamp)
    local key=name:lower()
    local account=ns.Access.account
    if account.blocked[key] or account.profile.characters[key] or account.main:lower()==key
        or (self.departed[key] or 0)>stamp then return false end
    if self.offlineGuild and self.offlineGuild[key] and stamp-(self.lastScan or 0)<40 then return false end
    local known=account.known[key]
    local main=known and known.main:lower() or key
    return not account.blocked[main] and (not mains[main] or mains[main]==key)
end

function T:QueuePackets(packets, channel, target, key)
    if not canExchange(channel,target) then return false end
    if #packets == 0 then return false end
    for _, batch in ipairs(self.queue) do
        if key and batch.key == key then return false end
    end
    if #self.queue >= MAX_BATCHES or (self.queuedFrames or 0) + #packets > MAX_QUEUED then
        self.queueProblem = L["Sync queue full. Try again later"]
        return false
    end
    self.queueProblem = nil
    local batch = { packets = packets, channel = channel, target = target, key = key, index = 1, created = now() }
    self.queue[#self.queue + 1] = batch
    self.queuedFrames = (self.queuedFrames or 0) + #packets
    return true
end

function T:Queue(kind, fields, channel, target, key)
    local packet, err = ns.Protocol.Encode(ns.db.network, kind, fields)
    if not packet then self.problem = string.format(L["Protocol: %s"],tostring(err)); return false end
    return self:QueuePackets({ packet }, channel, target, key)
end

function T:DropBatch(index)
    local batch = table.remove(self.queue, index)
    if not batch then return end
    self.queuedFrames = math.max(0, (self.queuedFrames or 0) - (#batch.packets - batch.index + 1))
    if batch.target and batch.key=="snapshot:"..batch.target then
        ns.RosterSync:DiscardSent(self.localGuild,batch.target)
        self.nextPublish=math.min(self.nextPublish or 0,now()+4)
    end
end

function T:Pump(stamp)
    if blocked() or stamp < (self.nextSend or 0) or not self.queue[1] then return end
    if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then self.sendProblem = L["Addon messaging is unavailable"]; return end
    local batch = self.queue[1]
    if not canExchange(batch.channel,batch.target) then
        self:DropBatch(1);return
    end
    if stamp - batch.created > TRANSFER_TTL then self:DropBatch(1); self.sendProblem = L["Sync timed out"]; return end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, ns.PREFIX, batch.packets[batch.index], batch.channel, batch.target)
    self.nextSend = stamp + 0.125
    if ok and (result == 0 or result == true) then
        batch.index = batch.index + 1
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
            self:PeerLeft(batch.target)
            ns.Access:Drop(batch.target)
        end
    end
end

function T:ScanRoster()
    if not ns.Access:Can("roster") or ns.Access:Role()=="guest" then return false end
    local guild = ownGuild()
    if not guild or not GetNumGuildMembers or not GetGuildRosterInfo then return false end
    local total, expectedOnline = GetNumGuildMembers()
    if not plain(total) or not integer(total, 0, MAX_ROWS) then return false end
    -- While this reporting character is logged into a guild, its total roster
    -- cannot be empty. Some login events precede cache population; keep that
    -- state unknown even if GUILD_ROSTER_UPDATE has already fired once.
    if total == 0 then return false end
    local rows,offline = {},{}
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
        elseif online==false then
            local full=normalize(name)
            if full then offline[full:lower()]=true end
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
    if not changed and snapshot and snapshot.source=="local" and stamp-snapshot.time<1 then
        self.offlineGuild=offline
        return true
    end
    local ok,previous,current=ns.Model:Replace(guild,rows,player,stamp,"local")
    if not ok then return false end
    for key in pairs(self.offlineGuild or {}) do
        if current.byName[key] then self:PeerArrived(key) end
    end
    self.offlineGuild=offline
    -- A complete native roster can also report a logout during a lost
    -- channel notification. Drop the route before sending another batch.
    for name,p in pairs(self.peers) do
        if p.native and p.guild==guild and offline[name:lower()] then
            self:PeerLeft(name)
            ns.Access:Drop(name)
        end
    end
    if ns.OfficerAlerts then ns.OfficerAlerts:Observe(previous,current,player,stamp) end
    if changed then
        self.nextPublish = math.min(self.nextPublish or 0, stamp + 1)
    end
    self.localRows, self.localGuild, self.lastScan = rows, guild, stamp
    return true
end

function T:Publish(target)
    if not ns.db.shareRoster or not ownGuild() or blocked() then return end
    if not self.localRows or now() - (self.lastScan or 0) > 40 then self:ScanRoster() end
    if not self.localRows or now() - (self.lastScan or 0) > 40 or self.localGuild ~= ownGuild() then
        self.problem = L["Local guild roster is not available yet"]
        return
    end
    if not ownName() then return end
    if not GetServerTime then self.problem = L["Server time is unavailable for roster sync"]; return end
    local generated = GetServerTime() - math.max(0, math.floor(now() - self.lastScan))
    self.problem = nil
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
            if p.role=="guest" or not ns.Access:PeerCan(name,"zone") or not ns:Allows(p.home,"zone","send") then rows=ns.RosterSync:WithoutZones(rows) end
            if not ns.RosterSync:Send(self.localGuild,rows,generated,name,key) then
                if not target then self.publishCursor=index end
                self.nextPublish=now()+4
                return
            end
        elseif busy then self.nextPublish=math.min(self.nextPublish or 0,now()+4) end
    end
end

-- A disconnect can lose both the addon's logout and WoW's leave notice.
-- Only retire a route we have actually seen in this channel, after two
-- complete observations. Some clients can only ever see their own name.
local function reconcileChannel(self,seen,stamp)
    for name,p in pairs(self.peers) do
        local key=name:lower()
        if seen[key] then
            p.inChannel,p.missingSince=true,nil
        elseif p.inChannel or (self.lastChannelRows and self.lastChannelRows[key]) then
            p.inChannel=true
            if not p.missingSince or p.last>p.missingSince then
                p.missingSince=stamp
            elseif stamp-p.missingSince>=DISCOVERY_INTERVAL then
                -- A temporary cache gap can affect both players at once.
                -- Reserve stale-row suppression for an actual logout.
                self.contactRetry[key]=nil
                ns.Access:Drop(name)
            end
        end
    end
    self.lastChannelRows=seen
end

function T:ChannelMembers(request,mains)
    if not ns.db.shareRoster or blocked() or not connectedChannel() or not GetNumDisplayChannels or not GetChannelDisplayInfo then return end
    local stamp = now()
    local me=ownName()
    if not me or stamp < (self.scoutAfter or 0) then return end
    me=me:lower()
    if not request and stamp < (self.nextChannelScan or 0) then return end
    self.nextChannelScan = stamp + DISCOVERY_INTERVAL
    mains=mains or connectedMains()
    local total = GetNumDisplayChannels()
    if not plain(total) or not integer(total, 0, 200) then return end
    for displayIndex = 1, total do
        local name, header, _, channelID, members, active = GetChannelDisplayInfo(displayIndex)
        if plain(name) and name and plain(header) and not header and plain(channelID) and channelID == connectedChannel() then
            if not plain(members) or not plain(active) then return end
            self.displayIndex = displayIndex
            local refresh = self.missingChannelRows and stamp - (self.requestedAt or -100) >= 10
            if (request or self.requestedDisplay ~= displayIndex or refresh) and SetSelectedDisplayChannel
                and not (ChannelFrame and ChannelFrame.IsShown and ChannelFrame:IsShown()) then
                SetSelectedDisplayChannel(displayIndex)
                self.requestedDisplay, self.requestedAt = displayIndex, stamp
            end
            members = integer(members, 0, 100000)
            self.channelMemberCount = members
            self.missingChannelRows = not members or members == 0
            if members and members > 0 and active ~= false and C_ChatInfo and C_ChatInfo.GetChannelRosterInfo then
                local cursor, probes = ((self.discoveryCursor or 1) - 1) % members + 1, 0
                local seen={}
                for _ = 1, math.min(members, DISCOVERY_SLOTS) do
                    local member = normalize(C_ChatInfo.GetChannelRosterInfo(displayIndex, cursor))
                    if not member then
                        self.missingChannelRows = true
                    else
                        local key=member:lower()
                        seen[key]=true
                        local peer=self.peers[member]
                        if peer then
                            -- Even a partial scan can establish presence.
                            peer.inChannel,peer.missingSince=true,nil
                        elseif self.departed[key] then
                            -- A cached row cannot undo a logout. A join,
                            -- message or handshake clears the backoff.
                            self.departed[key]=stamp+PEER_TTL
                        elseif key~=me and stamp>=(self.contactRetry[key] or 0)
                            and candidate(self,member,mains,stamp) then
                            -- Leave the cursor on an unsent candidate when the
                            -- budget or queue is full. Later rows cannot starve.
                            if probes >= DISCOVERY_PROBES or not ns.Access:Probe(member) then break end
                            probes = probes + 1
                            -- Unknown rows may already be stale at login.
                            -- Retry once for packet loss, then back off.
                            self.contactRetry[key]=stamp+(self.contactRetry[key] and CONTACT_RETRY or 20)
                        end
                    end
                    cursor = cursor % members + 1
                    self.discoveryCursor = cursor
                end
                if seen[me] and count(seen)==members then reconcileChannel(self,seen,stamp) end
            end
            return
        end
    end
end

function T:Discover(request,manual)
    if not ns.db.shareRoster or blocked() then return end
    local stamp=now()
    if not manual and stamp<(self.scoutAfter or 0) then return end
    local mains=connectedMains()
    self:ChannelMembers(request,mains)
    -- A saved name is not proof of presence. When the channel list is
    -- unavailable, only try an unconfirmed contact on explicit Connect.
    local roster=self.localGuild and ns.Model.snapshots[self.localGuild:lower()]
    local online=roster and roster.source=="local" and stamp-roster.time<40 and roster.byName
    if manual or online then
        for i,contact in ipairs(ns.db.contacts or {}) do
            if i>MAX_CONTACTS then break end
            local key=contact:lower()
            if (manual or online[key]) and not self.peers[contact] and stamp>=(self.contactRetry[key] or 0)
                and candidate(self,contact,mains,stamp) and ns.Access:Probe(contact) then
                self.contactRetry[key]=stamp+CONTACT_RETRY
            end
        end
    end
    for name,p in pairs(self.peers) do
        if not p.missingSince and candidate(self,name,mains,stamp) then ns.Access:Probe(name) end
    end
end

local function chatFrame()
    return ns.Network and ns.Network:ChatFrame() or DEFAULT_CHAT_FRAME
end
local function attachChannel()
    if ns.Network and ns.Network.AttachChat then return ns.Network:AttachChat() end
    local frame = chatFrame()
    if frame and frame.AddChannel then pcall(frame.AddChannel,frame,ns.db.channel) end
end

function T:JoinChannel()
    if not ns.Access:Active() then return false end
    local ok,err=ns.ChatGuard:Join("all",chatFrame())
    self.chatProblem=not ok and err or nil
    if ok and ns.ChatGuard:Ready("all") then attachChannel() end
    return ok
end

function T:Connect(automatic)
    if not automatic then ns.ChatGuard:Retry();self.contactRetry={} end
    if not self.started then self:Start() end
    self:JoinChannel()
    self:RequestRefresh()
    self:Discover(true,not automatic)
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

function T:EditorFree()
    local get=ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
    if not get then return not ACTIVE_CHAT_EDIT_BOX end
    local ok,box=pcall(get)
    return ok and plain(box) and not box
end

function T:FlushChat(automatic)
    if self.pendingChat and ns.Ranks and not ns.Ranks:Can("chat") then self.pendingChat=nil;return false end
    local draft, id = self.pendingChat, connectedChannel()
    if not draft or not id or draft.channel ~= ns.db.channel then return false end
    -- A new whisper may have taken focus during a slash command or reconnect.
    if automatic and not self:EditorFree() then
        draft.expired=true
        ns:Print(L["Your draft has been saved. Use /loom to open it once connected."])
        return false
    end
    local prefix = "/" .. id .. " "
    attachChannel()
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

function T:OpenChat(text,delayed)
    if not ns.Access:Can("chat") then return false end
    if ns.Ranks and not ns.Ranks:Can("chat") then ns:Print(L["Your rank cannot write in network chat."]);return false end
    text = text or ""
    if text == "" and self.pendingChat and self.pendingChat.channel == ns.db.channel then text = self.pendingChat.text end
    self.pendingChat = { text = text, channel = ns.db.channel, expires = now() + 120 }
    local id = connectedChannel()
    if not id then
        self:Connect(true)
        if self:FlushChat(delayed) then return true end
        if self.pendingChat and self.pendingChat.expired then return false end
        ns:Print(L["Joining chat. Your draft will open in WoW chat once connected. Press Enter to send."])
        return false -- The draft is retained, but no editor or delivery is claimed.
    end
    -- The user's Enter key sends through Blizzard's native edit box. No chat
    -- message, hidden or visible, is sent by this method or by a timer.
    return self:FlushChat(delayed)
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
    local sender, guild, stamp = normalize(rawSender), ownGuild(), now()
    if not sender or not canExchange(distribution,sender) or sender == ownName() then return end
    if not (guild or ns.Access:Home()) or not self:AcceptRate(sender, stamp) then return end
    local message = ns.Protocol.Decode(packet)
    if not message or message.network ~= ns.db.network then return end
    local fields, kind = message.fields, message.kind
    local sourceGuild = fields[1]
    if not ns:IsMemberGuild(sourceGuild) then return end
    sourceGuild = ns:GuildName(sourceGuild)
    if kind=="Q" then
        if #fields==2 and fields[2]==ownName() and guild then ns.RosterSync:Respond(sourceGuild,sender,stamp,guild) end
    elseif kind=="D" then
        local p=ns.Access:Peer(sender)
        if p and p.native and sourceGuild==p.home and (sourceGuild~=guild or ns.Access:Role()=="guest")
            and ns:Allows(sourceGuild,"roster","receive") and fields[2] and #fields[2]<=48 then
            ns.RosterSync:Receive(fields,sourceGuild,sender,stamp)
        end
    end
end

function T:Tick()
    if not self.started or not ns.db then return end
    if not ns.Access:Active() then return end
    local stamp, restricted = now(), blocked()
    if ns.ChessMatch and ns.ChessMatch.ready then ns.ChessMatch:Tick(stamp) end
    if not restricted and ns.NetworkReports and ns.NetworkReports.running then ns.NetworkReports:Tick(stamp) end
    if not restricted and ns.LootSync and ns.LootSync.running then ns.LootSync:Tick(stamp) end
    if not restricted and ns.RollSync and ns.RollSync.running then ns.RollSync:Tick(stamp) end
    if ns.Rolls and ns.Rolls.enabled then ns.Rolls:Tick(stamp) end
    if not restricted and ns.LootCouncil and ns.LootCouncil.enabled and ns.Loot and ns.Loot.RaidTick then ns.Loot:RaidTick(stamp) end
    if restricted and not self.wasBlocked then
        self.wasBlocked = true
        -- A paused transfer can outlive its observation. Restart complete fresh
        -- transactions on recovery instead of replaying an obsolete queue.
        self.queue, self.queuedFrames = {}, 0
        ns.RosterSync:Reset()
    elseif not restricted and self.wasBlocked then
        self.wasBlocked = false
        self.localRows, self.lastRequest = nil, nil
        self.nextRoster, self.nextDiscovery, self.nextChannelScan, self.nextSend = 0, 0, 0, 0
        -- Re-read online names before probing. A pre-lockdown endpoint
        -- may have logged out while WoW suppressed channel events.
    end
    self:Pump(stamp)
    if stamp < (self.nextMaintenance or 0) then return end
    self.nextMaintenance = stamp + 1
    ns.RosterSync:Expire(stamp)
    for name, peer in pairs(self.peers) do if stamp - peer.last > PEER_TTL then self.peers[name] = nil end end
    for name, rate in pairs(self.inbound) do if stamp - rate.start > 60 then self.inbound[name] = nil end end
    for key,untilTime in pairs(self.departed) do if stamp>=untilTime then self.departed[key]=nil end end
    for key,retry in pairs(self.contactRetry) do
        if stamp-retry>=CONTACT_RETRY then self.contactRetry[key]=nil end
    end
    ns.Model:Expire(stamp)
    if not restricted then
        if not connectedChannel() then self:JoinChannel() end
        if stamp >= (self.nextRoster or 0) then self.nextRoster = stamp + 30; self:RequestRefresh() end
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
end

function T:Reconfigure(old)
    ns.RosterSync:Reset()
    ns.Access:ResetOnline()
    self.pendingChat=nil
    if old and old.channel ~= ns.db.channel and LeaveChannelByName then LeaveChannelByName(old.channel) end
    self.peers, self.queue, self.inbound, self.queuedFrames = {}, {}, {}, 0
    self.departed,self.contactRetry,self.offlineGuild={},{},nil
    self.localRows, self.localGuild = nil, nil
    self.lastRequest, self.nextRoster, self.nextPublish = nil, 0, 0
    self.lastChannelID, self.requestedDisplay, self.requestedAt = nil, nil, nil
    self.nextDiscovery, self.nextChannelScan, self.discoveryCursor, self.channelMemberCount = 0, 0, 1, nil
    self.missingChannelRows, self.wasBlocked, self.lastChannelRows = nil, nil, nil
    self.problem, self.sendProblem, self.queueProblem = nil, nil, nil
    self.publishCursor = 1
    self.scoutAfter = now() + 2
    if ns.Access:Active() then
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
    elseif event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_CHANNEL_JOIN" or event == "CHAT_MSG_CHANNEL_LEAVE" then
        if blocked() then return end
        local _, sender, _, _, _, _, _, channelID,base = ...
        if ns.ChatGuard:JoinedRoom(channelID,base)~="all" then return end
        sender = normalize(sender)
        local me=ownName()
        if not sender or not me or sender:lower()==me:lower() then return end
        if event=="CHAT_MSG_CHANNEL_LEAVE" then
            self:PeerLeft(sender)
            local peer=ns.Access.online[sender:lower()]
            if peer or ns.Access.challenges[sender:lower()] then ns.Access:Drop(peer and peer.name or sender) end
        else
            self:PeerArrived(sender)
            if now()>=(self.scoutAfter or 0) then ns.Access:Probe(sender) end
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
    if not ns.Access:Active() then return ns.Access:Status() end
    local status=ns.ChatGuard:Status()
    if status then return status end
    local channel = connectedChannel() and L["Chat connected"] or L["Chat disconnected"]
    if self.pendingChat then channel = channel .. L[" · Chat draft saved"] end
    if not ns.db.shareRoster then return channel .. L[" · Roster sharing disabled"] end
    if not ownGuild() then channel=channel.." · "..(ns.Access:Role()=="guest" and L["Guest"] or L["Alt"]) end
    if blocked() then return channel .. L[" · Sync paused by WoW"] end
    local problem = self.problem or self.sendProblem or self.queueProblem
    local detail = problem and (" · " .. problem) or ""
    -- Access adds a route only after both clients confirm the handshake.
    local confirmed = count(self.peers)
    local discovery = confirmed == 0 and L[" · Finding peers"] or ""
    if self.missingChannelRows then discovery = discovery .. L[" · Requesting channel roster"] end
    local queued = (self.queuedFrames or 0) > 0 and (" · " .. string.format(L["Queued packets: %d"],self.queuedFrames)) or ""
    return channel .. " · " .. string.format(L["Peers: %d"],confirmed) .. discovery .. detail .. queued
end
