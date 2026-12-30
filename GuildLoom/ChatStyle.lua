local _,ns=...
local L=ns.L
local S={watched=setmetatable({},{__mode="k"}),registered={}}
ns.ChatStyle=S

local colors={
    modern={all="38c5ff",group="67e4c4",trade="ffc669"},
    classic={all="ffd15c",group="9de2b5",trade="ffad65"},
}
local topics={group=L["LFG"],trade=L["Trade"]}
local crest="|TInterface\\AddOns\\GuildLoom\\Media\\GuildLoom:14:14:0:0|t "
local function plain(x) return not (issecretvalue and issecretvalue(x)) end

function S:Color(room,style)
    return (colors[style or ns.db.style] or colors.modern)[room]
end

function S:Label(room,custom,name)
    local label=ns:ChatLabel(custom or ns.db.chatLabel)
    if not label or label=="" then
        name=ns.Trim(name or ns.db.label)
        if name==ns.DEFAULTS.label then name=name:match("^%S+") end
        label=ns:ChatLabel(name)
        if not label or label=="" then label=L["Loom"] end
    end
    return topics[room] and label.." · "..topics[room] or label
end

-- Forever uses the numbered display string for the clickable channel link.
-- It also discards lines whose display string is no longer than the real
-- channel name. Invisible color resets keep even a one-letter tag routable.
local function channelDisplay(room,id,name)
    local value=id..". |cff"..S:Color(room)..S:Label(room).."|r"
    if #value<=#name then value=value..string.rep("|r",math.floor((#name-#value)/2)+1) end
    return value
end

local function ownConfirmation(state,author)
    if not state.passwordNoticeUntil or not GetTime or GetTime()>state.passwordNoticeUntil
        or not state.secured or state.failed or not plain(author) or type(author)~="string" then return false end
    local me,who=ns:PlayerName(),ns:CanonicalName(author)
    return me and who and me:lower()==who:lower()
end

local events={
    CHAT_MSG_CHANNEL=true,CHAT_MSG_CHANNEL_NOTICE=true,CHAT_MSG_CHANNEL_NOTICE_USER=true,
    CHAT_MSG_CHANNEL_JOIN=true,CHAT_MSG_CHANNEL_LEAVE=true,
}
local function filter(_,event,text,sender,language,display,other,flags,zone,id,base,...)
    if not events[event] or not ns.db or not ns.db.compactChat or not plain(text)
        or not plain(id) or not plain(base) or not plain(display) or type(text)~="string"
        or type(id)~="number" or id<=0 or type(display)~="string" or type(base)~="string"
        or base=="" then return false end
    local guard=ns.ChatGuard
    local room=guard:JoinedRoom(id,base)
    if event=="CHAT_MSG_CHANNEL_NOTICE" or event=="CHAT_MSG_CHANNEL_NOTICE_USER" then
        -- A join or failure can arrive before the channel roster is known.
        -- Its real name must match the pending room. Never hide failures,
        -- other players' changes, or YOU_LEFT (WoW uses it to detach tabs).
        if room and text=="PASSWORD_CHANGED" and ownConfirmation(guard.rooms[room],sender) then return true end
        if not room and not guard:IsLocked() then
            for key,state in pairs(guard.rooms) do
                if state.name:lower()==base:lower() and guard:Channel(key)==state.name then
                    room=key
                    break
                end
            end
        end
    end
    if not room then return false end
    local name=guard.rooms[room].name
    return false,text,sender,language,channelDisplay(room,id,name),other,flags,zone,id,base,...
end

-- WoW reuses the edit box for whispers and other channels. Let its own
-- UpdateHeader set the target, font, language offset and draft first.
local function editorRoom(box)
    if not ns.db or not ns.db.compactChat or not box.GetChatType or not box.GetChannelTarget
        or not GetChannelName then return end
    local kind=box:GetChatType()
    if not plain(kind) or kind~="CHANNEL" or ns.ChatGuard:IsLocked() then return end
    local target=box:GetChannelTarget()
    if not plain(target) or not target then return end
    local id,name=GetChannelName(target)
    if not plain(name) or type(name)~="string" or name=="" then return end
    return ns.ChatGuard:JoinedRoom(id,name)
end
local function headerUpdated(box)
    S.watched[box]=true
    local room=editorRoom(box)
    if not room or not box.GetTextInsets or not box.SetTextInsets then return end
    local key=box.GetName and box:GetName()
    local header=key and _G[key.."Header"] or box.header
    local suffix=key and _G[key.."HeaderSuffix"] or box.headerSuffix
    if not header or not header.GetWidth or not header.SetWidth or not header.SetText then return end
    local left,right,top,bottom=box:GetTextInsets()
    local old=header:GetWidth()
    if not plain(old) or not plain(left) or not plain(right) or not plain(top) or not plain(bottom)
        or type(left)~="number" or type(old)~="number" then return end
    if suffix and suffix:IsShown() then
        local extra=suffix:GetWidth()
        if not plain(extra) or type(extra)~="number" then return end
        old=old+extra
    end
    local offset=left-old
    if offset<0 then return end
    local color="|cff"..S:Color(room)
    local function set(label,icon)
        header:SetWidth(0)
        header:SetText(icon..color.."["..label.."]|r ")
        return header:GetWidth()
    end
    local available=box.GetWidth and box:GetWidth() or 0
    if not plain(available) then return end
    local width=set(S:Label(room),crest)
    if available>0 and width>available/2 then
        width=set(topics[room] or L["Loom"],"")
    end
    if suffix then suffix:Hide() end
    box:SetTextInsets(offset+width,right,top,bottom)
    S.watched[box]="styled"
end

function S:Watch(box)
    if not box or not hooksecurefunc or not box.UpdateHeader or self.watched[box] then return end
    self.watched[box]=pcall(hooksecurefunc,box,"UpdateHeader",headerUpdated)
end

function S:WatchFrames()
    self:Watch(DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    for i=1,NUM_CHAT_WINDOWS or 10 do
        local frame=_G["ChatFrame"..i]
        self:Watch(frame and frame.editBox or _G["ChatFrame"..i.."EditBox"])
    end
end

function S:RefreshEditor()
    local get=ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
    local box=ACTIVE_CHAT_EDIT_BOX
    if get then box=get() end
    if plain(box) and box and self.watched[box] and (self.watched[box]=="styled" or editorRoom(box)) then
        box:UpdateHeader()
    end
end

function S:Start()
    local register=ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
    if register then
        for event in pairs(events) do
            if not self.registered[event] then self.registered[event]=pcall(register,event,filter) end
        end
    end
    self:WatchFrames()
    if not self.showHook and EventRegistry and EventRegistry.RegisterCallback then
        self.showHook=pcall(EventRegistry.RegisterCallback,EventRegistry,"ChatFrame.OnEditBoxShow",self.Watch,self)
    end
end
