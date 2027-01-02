local ADDON,ns=...
local L = ns.L
-- Native chat is a separate, server-managed permission boundary. Channel
-- membership never grants access to the addon's private WHISPER protocol.
local G={rooms={},leaving={}}
ns.ChatGuard=G

local rights={all="chat",group="groups",trade="craft"}
local function now() return GetTime and GetTime() or 0 end
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function locked()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return true end
    return C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and Enum and Enum.AddOnRestrictionType
        and Enum.AddOnRestrictionType.Chat and C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Chat)
end
local function channelID(name)
    if not name or not GetChannelName then return end
    local ok,id,actual=pcall(GetChannelName,name)
    if not ok or not plain(id) or not plain(actual) then return end
    if actual and actual~="" and (type(actual)~="string" or actual:lower()~=name:lower()) then return end
    if type(id)=="number" and id>0 then return id end
end
local function can(room)
    -- The primary channel also discovers peers. Closing it would lock a
    -- read-only member out of future permission updates from the owner.
    return rights[room] and ns.Access:Active() and ns.Access:Can("chat")
        and (room=="all" or ns.Access:Can(rights[room]))
end
local function password(room)
    if not can(room) then return end
    local value=ns.Access:Password(room)
    if type(value)=="string" and #value>=16 and value:match("^[%w]+$") then return value end
end
local function leave(name)
    if LeaveChannelByName and channelID(name) then pcall(LeaveChannelByName,name) end
end
local function retire(state)
    G.leaving[state.name:lower()]={name=state.name,untilTime=now()+60}
    leave(state.name)
end

function G:Channel(room)
    if not rights[room] or not ns.db then return end
    local name=ns.db.channel
    if type(name)~="string" or #name>31 or not name:match("^[a-zA-Z][a-zA-Z0-9]+$") then return end
    if room=="all" then return name end
    return (room=="group" and "G" or "H")..name:sub(1,30)
end

function G:IsLocked()
    return locked()
end

-- A chat filter may run once per visible tab. Unlike Ready(), this lookup
-- must never rejoin, change a password or alter the selected channel.
function G:JoinedRoom(id,base)
    if locked() or not plain(id) or not plain(base) or type(id)~="number" or id<=0 then return end
    if base~=nil and type(base)~="string" then return end
    for room,state in pairs(self.rooms) do
        if not state.failed and (state.secured or state.knownOwner)
            and (not base or base=="" or base:lower()==state.name:lower())
            and channelID(state.name)==id and self:Channel(room)==state.name and can(room) then
            return room
        end
    end
end

-- Old permanent subscriptions belong to each character. Remember the old
-- names once, before the first private setup replaces the account's profile.
function G:Migrate()
    if not ns.db or type(GuildLoomAccess)~="table" then return end
    local names=GuildLoomAccess.legacyChannels
    if type(names)~="table" then names={};GuildLoomAccess.legacyChannels=names end
    if not next(names) and not ns.Access:Active() and ns.db.network~=ns.DEFAULTS.network then
        local name,network=ns.db.channel,ns.db.network
        if type(name)~="string" or type(network)~="string" or not self:Channel("all") then return end
        -- Restore runs after this migration. An existing GL4 room is already
        -- private even when no session or legacy subscriptions exist yet.
        if #network==16 and network:match("^%x+$") and #name==20 and name:match("^GL%x+$") then return end
        local value=name:lower()..":"..network
        local suffix=7.0
        for i=1,#value do suffix=(suffix*31+value:byte(i))%100000000 end
        names[1]=name
        for i,letter in ipairs({"G","H"}) do
            names[i+1]=name:sub(1,15)..letter..string.format("%08d",suffix)
        end
    end
    self.legacy={}
    for i=1,3 do
        local name=names[i]
        if type(name)=="string" and #name<=31 and name:match("^[a-zA-Z][a-zA-Z0-9]+$") then
            self.legacy[name:lower()]=name
            leave(name)
        end
    end
end

function G:Leave()
    local previous=self.rooms
    self.rooms={}
    for _,state in pairs(previous) do retire(state) end
    if ns.Activities then ns.Activities.history={} end
end

-- A manual reconnect permits a fresh keyed attempt after a failed join.
-- Leave healthy rooms alone. Topic channels reopen only on explicit use.
function G:Retry()
    if locked() or not can("all") then return end
    for room,state in pairs(self.rooms) do
        if state.failed then
            self.rooms[room]=nil
            retire(state)
        end
    end
end

local function ownName()
    return ns:PlayerName()
end

-- C_ChatInfo expects the display index, which need not equal /<channel>.
-- Avoid changing the channel selection while the user is browsing it.
local function isOwner(id,state)
    if not GetNumDisplayChannels or not GetChannelDisplayInfo then return end
    local me=ownName()
    for i=1,math.min(200,GetNumDisplayChannels() or 0) do
        local _,header,_,number,members,active=GetChannelDisplayInfo(i)
        if plain(header) and plain(active) and plain(number) and plain(members) and not header and active~=false and number==id then
            if C_ChatInfo and C_ChatInfo.GetChannelRosterInfo and me then
                local playerGUID=UnitGUID and UnitGUID("player")
                for j=1,math.min(1000,members or 0) do
                    local name,owner,_,guid=C_ChatInfo.GetChannelRosterInfo(i,j)
                    if plain(playerGUID) and plain(guid) and playerGUID and playerGUID~="" and guid and guid~="" then
                        if playerGUID==guid and plain(owner) and type(owner)=="boolean" then return owner end
                    elseif plain(name) and plain(owner) and type(name)=="string" then
                        local full=ns:CanonicalName(name)
                        if full and full:lower()==me:lower() and type(owner)=="boolean" then return owner end
                    end
                end
            end
            if IsDisplayChannelOwner and GetSelectedDisplayChannel and GetSelectedDisplayChannel()==i
                and members and members>0 then
                local owner=IsDisplayChannelOwner()
                if plain(owner) and type(owner)=="boolean" then return owner end
            end
            if members==1 then return true end
            -- The roster can remain empty until its display index is selected.
            -- Zero and a stale previous index both occur on login.
            if SetSelectedDisplayChannel and now()>=(state.requestAt or 0)
                and not (ChannelFrame and ChannelFrame.IsShown and ChannelFrame:IsShown()) then
                state.requestAt=now()+10
                SetSelectedDisplayChannel(i)
            end
            return
        end
    end
end

local function reject(state,reason)
    state.error=reason
    state.failed=true
    leave(state.name)
    return nil,reason
end
function G:Ready(room)
    local state=self.rooms[room]
    if not state or state.failed or locked() then return false end
    if not can(room) or self:Channel(room)~=state.name then
        self.rooms[room]=nil
        retire(state)
        return false
    end
    local id=channelID(state.name)
    if not id then return false end
    -- JoinTemporaryChannel supplies a password on every attempt. On a
    -- newly created channel, also establish the server-side join requirement.
    if not state.secured and now()>=(state.checkAt or 0) then
        state.checkAt=now()+2
        local ok,owner=pcall(isOwner,id,state)
        if ok and owner==false then state.checkAt=now()+45;state.knownOwner=true end
        if ok and owner then
            local key=password(room)
            if not key or not SetChannelPassword then
                reject(state,L["WoW could not set the password for your channel."])
                return false
            end
            state.secured=true
            -- Only our own immediate acknowledgement is routine. A later
            -- password change by a player should still appear in chat.
            state.passwordNoticeUntil=now()+5
            local applied,result=pcall(SetChannelPassword,state.name,key)
            if not applied or result==false or state.failed then
                state.passwordNoticeUntil=nil
                reject(state,L["WoW rejected password protection. Check your access."])
                return false
            end
        end
    end
    if not state.secured and not state.knownOwner then
        state.error=L["Waiting for channel information from WoW."]
        return false
    end
    state.error=nil
    return true
end
function G:Join(room,frame)
    if not can(room) then
        local state=self.rooms[room]
        if state then self.rooms[room]=nil;retire(state) end
        return nil,L["You do not have access to this room."]
    end
    if locked() then return nil,L["WoW has paused chat."] end
    local name,key=self:Channel(room),password(room)
    if not name or not key or self.legacy and self.legacy[name:lower()] then
        return nil,L["No valid password-protected channel is configured."]
    end
    local state=self.rooms[room]
    if state and state.name~=name then
        self.rooms[room]=nil
        retire(state)
        state=nil
    end
    if self:Ready(room) then return true end
    if state and state.failed then return nil,state.error end
    if state and now()-state.at<30 then return false,L["Waiting to join the channel."] end
    if not JoinTemporaryChannel or not GetChannelName or not LeaveChannelByName then
        return nil,L["The WoW API for temporary channels is unavailable."]
    end
    if channelID(name) then
        -- A pre-existing subscription is not proof of a keyed join.
        leave(name)
        if channelID(name) then return nil,L["Disconnecting from the previous channel."] end
    end
    local frameID=frame and frame.GetID and frame:GetID() or 1
    state={name=name,at=now()}
    self.rooms[room]=state
    self.leaving[name:lower()]=nil
    local ok,result=pcall(JoinTemporaryChannel,name,key,frameID,false)
    if not ok or result==false then
        return reject(state,L["WoW rejected the request to join the channel."])
    end
    self:Ready(room)
    if state.failed then return nil,state.error end
    return true
end

local refused={
    WRONG_PASSWORD=L["WoW rejected the channel password. Check your access."],
    BANNED=L["WoW will not let you join this channel."],
    YOU_ARE_BANNED=L["You are banned from this channel."],
    INVALID_NAME=L["WoW rejected this channel name. Check your connection."],
    NOT_ALLOWED=L["WoW denied access to the channel."],
    NOT_MODERATOR=L["WoW rejected the channel password change."],
    NOT_OWNER=L["WoW rejected the channel password change."],
}
function G:OnEvent(event,...)
    if event~="PLAYER_ENTERING_WORLD" and event~="CHAT_MSG_CHANNEL_NOTICE" and event~="CHAT_MSG_CHANNEL_NOTICE_USER"
        and event~="CHANNEL_PASSWORD_REQUEST" and event~="CHANNEL_ROSTER_UPDATE" and event~="CHANNEL_COUNT_UPDATE"
        and event~="CHANNEL_UI_UPDATE" then return end
    if locked() then return end
    if event=="PLAYER_ENTERING_WORLD" then
        for _,name in pairs(self.legacy or {}) do leave(name) end
    end
    if event=="CHAT_MSG_CHANNEL_NOTICE" or event=="CHAT_MSG_CHANNEL_NOTICE_USER" or event=="CHANNEL_PASSWORD_REQUEST" then
        local notice,who,_,display,_,_,_,id,base=...
        if not plain(notice) or not plain(base) or not plain(display) or not plain(id) then return end
        if event=="CHANNEL_PASSWORD_REQUEST" then base,notice=notice,"WRONG_PASSWORD" end
        local name=type(base)=="string" and base~="" and base or type(display)=="string" and display:gsub("^%d+%.%s*","") or ""
        name=name:lower()
        local retired=self.leaving[name]
        local closed=self.legacy and self.legacy[name] or retired and retired.untilTime>=now() and retired.name
        if (notice=="YOU_CHANGED" or notice=="YOU_JOINED") and closed then
            leave(closed)
            return
        end
        for room,state in pairs(self.rooms) do
            if name==state.name:lower() or name=="" and type(id)=="number" and id>0 and id==channelID(state.name) then
                if state.failed then
                    if notice=="YOU_CHANGED" or notice=="YOU_JOINED" then leave(state.name) end
                    return
                end
                -- A moderation notice may describe a different channel user.
                if notice=="BANNED" and event=="CHAT_MSG_CHANNEL_NOTICE_USER" then
                    if not plain(who) then return end
                    local me=ownName()
                    if not me or me:lower()~=(ns:CanonicalName(who) or ""):lower() then return end
                end
                if refused[notice] then reject(state,refused[notice]);return end
                if notice=="YOU_LEFT" then self.rooms[room]=nil;return end
                if notice=="OWNER_CHANGED" then state.secured,state.checkAt,state.knownOwner=nil,nil,nil end
                if notice=="THROTTLED" then state.error=L["WoW is throttling chat."];return end
                if notice=="KICKED" and plain(who) and type(who)=="string" then
                    local me=ownName()
                    if me and me:lower()==(ns:CanonicalName(who) or ""):lower() then
                        reject(state,L["You were removed from the channel."]);return
                    end
                end
                self:Ready(room)
                return
            end
        end
    elseif event=="CHANNEL_ROSTER_UPDATE" or event=="CHANNEL_COUNT_UPDATE" or event=="CHANNEL_UI_UPDATE"
        or event=="PLAYER_ENTERING_WORLD" then
        for room in pairs(self.rooms) do self:Ready(room) end
    end
end
function G:Status()
    if not ns.Access:Active() then return L["No active network access."] end
    if locked() then return L["WoW has paused chat."] end
    if not JoinTemporaryChannel or not GetChannelName or not LeaveChannelByName then
        return L["The WoW API for temporary channels is unavailable."]
    end
    for _,room in ipairs({"all","group","trade"}) do
        local state=self.rooms[room]
        if state and state.error then return state.error end
        if state and now()-state.at>=15 and not channelID(state.name) then
            return L["Channel membership is unconfirmed. Check your access and available chat slots."]
        end
    end
end
