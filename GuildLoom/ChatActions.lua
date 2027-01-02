local _,ns=...
local L,G=ns.L,ns.ChatGuard
local Actions={}
ns.ChatActions=Actions

-- Room selection is read-only. Only the Join control may open an extra
-- channel, and only the composer's own Enter or button may submit text.
local network={all="chat",group="groups",trade="craft"}
local native={guild="GUILD",officer="OFFICER",party="PARTY",raid="RAID",whisper="WHISPER"}
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function flag(fn)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn)
    if ok and plain(value) and type(value)=="boolean" then return value end
end
local function canJoin(id)
    return ns.Access:Can("chat") and ns.Access:Can(network[id])
end
local function channelNumber(id)
    local name=G:Channel(id)
    if not name or not GetChannelName then return end
    local n,actual=GetChannelName(name)
    if not plain(n) or not plain(actual) or type(n)~="number" or n<=0 or n~=math.floor(n) then return end
    if actual and actual~="" and (type(actual)~="string" or actual:lower()~=name:lower()) then return end
    -- Recheck the protected subscription. Never retain a numbered target
    -- between calls, even if the room has stayed open throughout.
    if G:JoinedRoom(n,name)==id then return tostring(n) end
end
local function whisperTarget(raw)
    if not plain(raw) or type(raw)~="string" or #raw>96 or raw:find("[^%a\128-\255' %-]") then return end
    local name=ns:CanonicalName(raw)
    if not name then return end
    if ns:RegionalNames() then
        -- A display name, missing surname or partially typed name is not
        -- a Forever whisper address. Chat events can include a realm suffix.
        if not name:match("^%S+ %S+$") then return end
    elseif name:find(" ",1,true) then return end
    return name
end
local function route(id,target)
    if not plain(id) or not (network[id] or native[id]) then return nil,L["Unknown room."],false end
    if not ns.Access:Active() then return nil,L["No active network membership."],false end
    if G:IsLocked() then return nil,L["WoW has paused chat."],false end
    if network[id] then
        if not canJoin(id) then return nil,L["You do not have access to this room."],false end
        local ok,n=pcall(channelNumber,id)
        if not ok then return nil,L["WoW has paused chat."],false end
        if not n then
            local state=G.rooms[id]
            return nil,state and (state.error or L["Waiting to join the channel."]) or L["Join this channel to read and write."],false
        end
        if ns.Ranks and not ns.Ranks:Can("chat") then return nil,L["Your rank cannot write in network chat."],true end
        return "CHANNEL",nil,true,n
    end
    if id=="guild" or id=="officer" then
        local ok,guild=pcall(GetGuildInfo,"player")
        if not ok or not plain(guild) or type(guild)~="string" or guild=="" then return nil,L["This character has no guild."],false end
        -- Native WoW permissions, never a GuildLoom rank. On clients
        -- without a speech query, the server still checks the action.
        local check
        if id=="guild" then check=(C_GuildInfo and C_GuildInfo.CanSpeakInGuildChat) or CanSpeakInGuildChat
        else check=(C_GuildInfo and C_GuildInfo.CanSpeakInOfficerChat) or CanSpeakInOfficerChat end
        if check and not flag(check) then return nil,L["WoW has disabled writing in this guild channel."],true end
    elseif id=="party" and not flag(IsInGroup) then return nil,L["Join a party to use party chat."],false
    elseif id=="raid" and not flag(IsInRaid) then return nil,L["Join a raid to use raid chat."],false
    elseif id=="whisper" then
        local name=whisperTarget(target)
        if not name then return nil,L["Choose a character to whisper to."],true end
        return "WHISPER",nil,true,name
    end
    return native[id],nil,true
end
function Actions:Status(id,target)
    local routeType,reason,connected=route(id,target)
    return routeType~=nil,reason,connected
end
function Actions:Join(id)
    if not plain(id) or not network[id] then return nil,L["Unknown room."] end
    if not ns.Access:Active() or not canJoin(id) then return nil,L["You do not have access to this room."] end
    if G:IsLocked() then return nil,L["WoW has paused chat."] end
    if G.rooms[id] and G.rooms[id].failed then G:Retry() end
    local frame=ns.Network and ns.Network:ChatFrame() or DEFAULT_CHAT_FRAME
    local ok,reason=G:Join(id,frame)
    if not ok then return nil,reason end
    if not G:Ready(id) then return nil,L["Waiting to join the channel."] end
    if ns.Network and ns.Network.AttachChat then ns.Network:AttachChat() end
    return true
end
local function prepare(id,text,target)
    -- Some Windows locales classify UTF-8 continuation bytes as controls.
    if not plain(text) or type(text)~="string" or text:find("[%z\1-\31\127]") or text:match("^%s*/") or not text:find("%S") then
        return nil,L["Enter one line of chat without slash commands."]
    end
    if #text<=255 and ns.Emoji then text=ns.Emoji:Encode(text,4096) end
    if #text>255 then return nil,L["Shorten your message to fit WoW chat."] end
    local kind,err,_,address=route(id,target)
    if not kind then return nil,err end
    return text,kind,address
end
function Actions:Draft(id,text,target)
    local message,kind,address=prepare(id,text,target)
    if not message then return nil,kind end
    if not ns.Transport:EditorFree() then return nil,L["Another chat is open. Close it and retry the room command."] end
    local frame=network[id] and ns.Network and ns.Network:ChatFrame() or DEFAULT_CHAT_FRAME
    local ok,result
    if kind=="WHISPER" then
        -- Let WoW format the recipient, including Forever surnames.
        local tell=ChatFrameUtil and ChatFrameUtil.SendTellWithMessage or ChatFrame_SendTellWithMessage
        if not tell then return nil,L["The WoW chat input is unavailable."] end
        if #address+#message+#(SLASH_WHISPER1 or "/w")+2>255 then return nil,L["Shorten your message to fit WoW chat."] end
        ok,result=pcall(tell,address,message,frame)
    else
        local commands={GUILD=SLASH_GUILD1 or "/g",OFFICER=SLASH_OFFICER1 or "/o",
            PARTY=SLASH_PARTY1 or "/p",RAID=SLASH_RAID1 or "/raid"}
        local prefix=kind=="CHANNEL" and "/"..address or commands[kind]
        local open=ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
        if not open or not prefix then return nil,L["The WoW chat input is unavailable."] end
        if #prefix+#message+1>255 then return nil,L["Shorten your message to fit WoW chat."] end
        ok,result=pcall(open,prefix.." "..message,frame)
    end
    if not ok or not plain(result) or result==false then return nil,L["The WoW chat input is unavailable."] end
    return true,L["Check the recipient in WoW chat and press Enter to send."],"draft"
end
function Actions:Send(id,text,target)
    local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    local restricted=C_ChatInfo and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted
    if not send or (restricted and flag(restricted)~=false) then
        return self:Draft(id,text,target)
    end
    local message,kind,address=prepare(id,text,target)
    if not message then return nil,kind end
    -- Never retry a submission via another API. Native chat events are
    -- the only source of displayed messages, including our own echoes.
    local ok,result=pcall(send,message,kind,nil,address)
    if not ok or not plain(result) or result==false then
        return nil,L["WoW could not send your message. Check the channel and try again."]
    end
    return true
end
