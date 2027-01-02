local _,ns=...
local L=ns.L
local S={watched=setmetatable({},{__mode="k"}),registered={}}
ns.ChatStyle=S

local colors={
    modern={group="67e4c4",trade="ffc669"},
    classic={group="9de2b5",trade="ffad65"},
}
local topics={group=L["LFG"],trade=L["Trade"]}
local crest="|TInterface\\AddOns\\GuildLoom\\Media\\GuildLoom:14:14:0:0|t "
local function plain(x) return not (issecretvalue and issecretvalue(x)) end

local function component(x)
    return plain(x) and type(x)=="number" and x>=0 and x<=1
end
local function rgbHex(r,g,b)
    return string.format("%02x%02x%02x",math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5))
end
local function guildColor()
    local g=ChatTypeInfo and ChatTypeInfo.GUILD
    if g and component(g.r) and component(g.g) and component(g.b) then return g.r,g.g,g.b end
    return .25,1,.25
end

function S:Color(room,style)
    if room=="all" then return rgbHex(guildColor()) end
    return (colors[style or ns.db.style] or colors.modern)[room]
end

function S:Label(room,custom,name)
    local label=ns:ChatLabel(custom or ns.db.chatLabel)
    if not label or label=="" then
        name=ns.Trim(name or ns.db.label)
        if name==ns.LEGACY_LABEL then name=name:match("^%S+") end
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

-- EllesmereUI Chat 10.2.8 mirrors Blizzard history into a second message
-- frame. It abbreviates custom channels AFTER message filters have run.
-- The visible text and the invisible native link targets must stay aligned.
local function mirrorFor(frame)
    local modules=type(EllesmereUI)=="table" and EllesmereUI._ModuleNS
    local chat=type(modules)=="table" and modules.EllesmereUIChat
    local windows=type(chat)=="table" and chat._chatWins
    local win=type(windows)=="table" and windows[frame]
    return type(win)=="table" and win.smf
end
function S:ShortPreview()
    local frame=ns.Network and ns.Network.ChatFrame and ns.Network:ChatFrame() or DEFAULT_CHAT_FRAME
    local profile=type(_ECHAT_DB)=="table" and _ECHAT_DB.profile
    return mirrorFor(frame) and type(profile)=="table" and type(profile.chat)=="table" and profile.chat.abbreviateChannels
end

local observed=setmetatable({},{__mode="k"})
local function latest(frame,text,eventSlot)
    local history=frame.historyBuffer
    local entry=history and history.GetEntryAtIndex and history:GetEntryAtIndex(1)
    if not plain(entry) or type(entry)~="table" or not plain(entry.message) or entry.message~=text then return end
    local data=entry.extraData
    if plain(data) and type(data)=="table" and plain(data[eventSlot]) and data[eventSlot]=="CHAT_MSG_CHANNEL" then
        return entry,data
    end
end

function S:LevelText(level)
    if not plain(level) or type(level)~="number" or not (level>=1 and level<60) or level~=math.floor(level) then return "" end
    -- Forever tops out at 60 even if the account owns a newer expansion.
    if GetMaxLevelForPlayerExpansion then
        local ok,cap=pcall(GetMaxLevelForPlayerExpansion)
        if ok and plain(cap) and type(cap)=="number" and cap>0 and level>=cap then return "" end
    end
    return "|cff999999("..level..")|r "
end

local function speakerColor(class,characterText)
    local c=plain(class) and type(class)=="string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if plain(c) and type(c)=="table" and component(c.r) and component(c.g) and component(c.b) then
        return "|cff"..rgbHex(c.r,c.g,c.b)
    end
    -- The client can color a speaker even when roster sharing is disabled.
    return characterText:match("|c%x%x%x%x%x%x%x%x") or characterText:match("|cn[%w_]+:") or "|cffffffff"
end

-- Only an explicit display name can stand alone. A main is context for an
-- alt, never the source of the speaking character's class or level.
function S:SenderLabel(name,nickname,main,characterText,displayNameOnly,class)
    if not plain(name) or not plain(nickname) or not plain(main) or not plain(characterText) then return characterText end
    local only=displayNameOnly and type(nickname)=="string" and nickname~=""
    local alias=only and nickname or ns.Model:ProfileLabel(name,nickname,main)
    if type(alias)~="string" or alias=="" or alias:find("[%c|%[%]]") then return characterText end
    if only then return speakerColor(class,characterText)..alias.."|r" end
    if characterText:find(" · ",1,true) then return characterText end
    return alias.." · "..characterText
end

function S:RankTag(name)
    if not ns.db.showChatRanks or not ns.Ranks or not name then return "" end
    local label=ns.Ranks:Label(name)
    return label and ("["..label.."] ") or ""
end

-- Only the first player link following the channel can be the sender.
-- Leave its target and the original event untouched.
local function decorateSender(text,afterChannelLink,sender)
    local name=ns:CanonicalName(sender)
    if not name then return text end
    local channelEnd=text:find("|h",afterChannelLink,true)
    local first=channelEnd and text:find("|H",channelEnd+2,true)
    if not first then return text end
    local target,label=text:match("^|Hplayer:([^:|]+)[^|]*|h%[()",first)
    local linked=target and ns:CanonicalName(target)
    if not linked or linked:lower()~=name:lower() then return text end
    local close,last=text:find("]|h",label,true)
    if not close then return text end
    local level,class=ns.Model:ChatLevel(name)

    -- Blizzard can put a recent-ally icon between the link and the colon.
    local after=text:match("^|r()",last+1) or last+1
    after=text:match("^%s*|A:friendslist%-recentallies%-yellow:[^|]*|a()",after) or after
    local body=text:match("^%s*:%s*()",after)
    if body then
        local prefix=S:LevelText(level)
        if prefix~="" then
            local leading=text:sub(body,body+28):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            if not leading:match("^%(%d+%)%s") then
                local space=text:sub(body-1,body-1)==":" and " " or ""
                text=text:sub(1,body-1)..space..prefix..text:sub(body)
            end
        end
    end
    local nickname,main=ns.Access:Profile(name)
    local characterText=text:sub(label,close-1)
    local styled=S:SenderLabel(name,nickname,main,characterText,ns.db.displayNameOnly,class)
    if styled~=characterText then text=text:sub(1,label-1)..styled..text:sub(close) end
    -- Keep rank outside both links, preserving the original clickable
    -- character, its color, and the rest of the line on native and EUI.
    local rank=S:RankTag(name)
    if rank~="" and not text:sub(channelEnd+2,first-1):find(rank,1,true) then
        text=text:sub(1,channelEnd+1).." "..rank..text:sub(channelEnd+2):gsub("^ ","")
    end
    return text
end

local channelLink="|Hchannel:channel:"
-- Only touch an already accepted, formatted channel line. Do not replay
-- messages, change chat settings or infer a room from a recycled number.
local function decorate(frame,mirror,text,lineID)
    if not ns.db or not plain(text) or type(text)~="string"
        or not plain(lineID) or type(lineID)~="number" or ns.ChatGuard:IsLocked() then return end
    local start=text:find("|H",1,true)
    if not start or text:sub(start,start+#channelLink-1)~=channelLink then return end
    local entry,data=latest(frame,text,4)
    local args=data and data[5]
    if not plain(args) or type(args)~="table" or not plain(args[11]) or args[11]~=lineID
        or not plain(args[1]) or not plain(args[2]) then return end
    local id,base=args[8],args[9]
    if not plain(base) or type(base)~="string" or base=="" then return end
    local room=ns.ChatGuard:JoinedRoom(id,base)
    if not room then return end
    if C_ChatInfo and C_ChatInfo.IsChatLineCensored then
        local ok,censored=pcall(C_ChatInfo.IsChatLineCensored,lineID)
        if not ok or not plain(censored) or censored then return end
    end
    local link=channelLink..id.."|h"
    if text:sub(start,start+#link-1)~=link then return end
    local copy
    if mirror then
        local meta
        copy,meta=latest(mirror,text,3)
        if not copy or not plain(meta[2]) or meta[2]~=lineID then return end
        local abbreviated=link.."["..id.."]|h"
        if ns.db.compactChat and text:sub(start,start+#abbreviated-1)==abbreviated then
            -- Put the color inside the link but outside its brackets. EUI's
            -- scrollback rebuild then preserves our label and the link ID.
            local label="|cff"..S:Color(room).."["..S:Label(room).."]|r"
            text=text:sub(1,start-1)..link..label.."|h"..text:sub(start+#abbreviated)
        end
    end
    text=decorateSender(text,start+#link,args[2])
    entry.message=text
    if copy then copy.message=text end
    if ns.db.compactChat then
        local r,g,b=guildColor()
        entry.r,entry.g,entry.b=r,g,b
        if copy then copy.r,copy.g,copy.b=r,g,b end
    end
end

-- The native and EUI AddMessage signatures carry different metadata.
-- Both have already marked the new entry dirty, before the next paint.
local function onMirror(smf,text,r,g,b,kind,lineID,event)
    if not plain(event) or event~="CHAT_MSG_CHANNEL" then return end
    local frame=observed[smf]
    if frame and mirrorFor(frame)==smf then decorate(frame,smf,text,lineID) end
end
local function onNative(frame,text,r,g,b,kind,accessID,typeID,event,args)
    if not plain(event) or event~="CHAT_MSG_CHANNEL" or not plain(args) or type(args)~="table" then return end
    if not mirrorFor(frame) then decorate(frame,nil,text,args[11]) end
end
local function watchOutput(frame,base)
    if not frame or not hooksecurefunc or not frame.historyBuffer then return end
    local mirror=mirrorFor(frame)
    local target=mirror or frame
    local owner=observed[target]
    if owner==frame or not target.AddMessage or not target.historyBuffer then return end
    -- Blizzard visits filters on other tabs before deciding where to display
    -- a message. Avoid installing observers on those tabs or the combat log.
    if type(frame.channelList)=="table" then
        local subscribed=false
        for _,name in pairs(frame.channelList) do
            if plain(name) and type(name)=="string" and name:lower()==base:lower() then subscribed=true;break end
        end
        if not subscribed then return end
    end
    -- A rebuilt tab can reuse a hooked EllesmereUI mirror. Follow the
    -- subscribed replacement frame without installing another callback.
    if owner then
        if mirror then observed[target]=frame end
    elseif pcall(hooksecurefunc,target,"AddMessage",mirror and onMirror or onNative) then
        observed[target]=frame
    end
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
local function filter(frame,event,text,sender,language,display,other,flags,zone,id,base,...)
    if not events[event] or not ns.db or (not ns.db.compactChat and event~="CHAT_MSG_CHANNEL")
        or not plain(text) or not plain(sender)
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
    if event=="CHAT_MSG_CHANNEL" then
        if ns.Ranks and ns.Ranks.Muted and ns.Ranks:Muted(sender) then return true end
        watchOutput(frame,base)
    end
    if not ns.db.compactChat then return false end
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
    if box.SetTextColor then box:SetTextColor(guildColor()) end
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
