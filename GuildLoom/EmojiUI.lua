local _,ns=...
local E,L,W=ns.Emoji,ns.L,ns.UI.Widgets
local unpack=unpack or table.unpack
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function activeBox()
    local get=ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
    if not get then return ACTIVE_CHAT_EDIT_BOX end
    return get()
end
local function available()
    return ns.db and ns.db.chatEmoji and ns.Access:Active() and ns.Access:Can("chat") and not ns.ChatGuard:IsLocked()
end
local function target(box)
    if not box or box.setText==1 or (box.HasFocus and not box:HasFocus()) then return end
    local kind=box.GetChatType and box:GetChatType() or box:GetAttribute("chatType")
    if not plain(kind) or kind~="CHANNEL" then return end
    local id
    if box.GetChannelTarget then id=box:GetChannelTarget()
    elseif ChatEdit_GetChannelTarget then id=ChatEdit_GetChannelTarget(box)
    else id=box:GetAttribute("channelTarget") end
    if not plain(id) then return end
    if type(id)=="string" then id=tonumber(id) or GetChannelName(id) end
    if ns.ChatGuard:JoinedRoom(id) then return id end
end

function E:Close()
    if self.picker then self.picker:Hide() end
    if self.shortcut then
        self.shortcut:Hide()
        self.shortcut:ClearAllPoints()
    end
    self.editor,self.channel,self.pendingDraft=nil,nil,nil
end

-- Insert at the caret only after checking the *current* editor and room.
-- Never use the last active window or replace a draft in a different chat.
local function insert(code)
    if not available() then return end
    local box=activeBox()
    if not box then
        if E.editor or ns.Transport.pendingChat then return end
        E:Close()
        return ns.Transport:OpenChat(code)
    end
    local id=target(box)
    if not id or (E.editor and (box~=E.editor or id~=E.channel)) then return end
    local text=box:GetText()
    if not plain(text) or type(text)~="string" or text:match("^%s*/") then return end
    local limit=box.GetVisibleTextByteLimit and box:GetVisibleTextByteLimit()
    if not plain(limit) then return end
    if type(limit)~="number" or limit<=0 then limit=255 end
    if #text+#code>math.min(255,limit) then
        ns:Print(L["There is not enough room in this chat draft."])
        return false
    end
    box:Insert(code)
    return true
end
local function choose(entry)
    if E.reader then
        local insertCode=E.reader
        E.picker:Hide()
        insertCode(entry.code)
        return
    end
    local ok,result=pcall(insert,entry.code)
    if not ok or result==nil then
        ns:Print(L["Open a GuildLoom chat draft first. Other chats are left untouched."])
    end
end

local function icon(entry,size)
    return (entry.icon:gsub(":0:0:",":"..size..":"..size..":",1))
end
function E:Button(parent,x,y)
    local button=W.button(parent,icon(self.entries[1],20),32,x,y,function(b) E:Toggle(b) end)
    button:SetScript("OnEnter",function(b)
        b:SetBackdropBorderColor(unpack(W.theme().accent))
        if GameTooltip then
            GameTooltip:SetOwner(b,"ANCHOR_TOP")
            GameTooltip:SetText(L["Emoji"].."   /guildloom emoji")
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave",function(b)
        b:SetBackdropBorderColor(unpack(W.theme().border))
        if GameTooltip then GameTooltip:Hide() end
    end)
    return button
end

local function createPicker()
    local f=W.surface("Frame","GuildLoomEmojiPicker",UIParent)
    f:SetSize(328,238)
    W.fit(f)
    f:SetFrameStrata("DIALOG")
    W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomEmojiPicker" end
    f.title=W.text(f,15,"TOPLEFT",15,-15,125)
    f.title:SetText(L["Emoji"])
    f.code=W.text(f,13,"TOPRIGHT",-51,-16,151)
    f.code:SetJustifyH("RIGHT")
    W.button(f,"×",27,290,-10,function() f:Hide() end)
    f.buttons={}
    for i,entry in ipairs(E.entries) do
        local x,y=14+entry.x/32*38,44+entry.y/32*38
        local b=W.surface("Button",nil,f)
        f.buttons[i]=b
        b:SetPoint("TOPLEFT",x,-y)
        b:SetSize(34,34)
        b.label=W.text(b,13,"CENTER",0,0,30)
        b.label:SetJustifyH("CENTER")
        b.label:SetText(icon(entry,26))
        b:SetScript("OnEnter",function(btn)
            btn:SetBackdropBorderColor(unpack(W.theme().accent))
            f.code:SetText(entry.code)
        end)
        b:SetScript("OnLeave",function(btn)
            btn:SetBackdropBorderColor(unpack(W.theme().border))
            f.code:SetText("")
        end)
        b:SetScript("OnClick",function() choose(entry) end)
    end
    f.hint=W.text(f,11,"TOPLEFT",15,-199,298)
    f.hint:SetWordWrap(true)
    f.hint:SetHeight(31)
    f.hint:SetText(L["Click to insert a shortcode. Press Enter in chat to send."])
    return f
end
function E:Toggle(owner,reader)
    if self.picker and self.picker:IsShown() then self.picker:Hide();return end
    if ns.UI:DialogOpen() then return end
    if not ns.db.chatEmoji then ns:Print(L["Enable chat emoji in GuildLoom settings."]);return end
    if not available() then ns:Print(L["GuildLoom chat is unavailable."]);return end
    if GameTooltip then GameTooltip:Hide() end
    ns.UI:DismissPopups()
    self.picker=self.picker or createPicker()
    local f=self.picker
    self.reader=reader
    f:SetScript("OnHide",function() E.reader=nil end)
    f:ClearAllPoints()
    if owner then f:SetPoint("BOTTOMLEFT",owner,"TOPLEFT",0,4)
    else f:SetPoint("CENTER",UIParent,"CENTER",0,0) end
    f.code:SetText("")
    f.code:SetTextColor(unpack(W.theme().accent))
    f.hint:SetTextColor(unpack(W.theme().muted))
    ns.UI:ShowPopup(f)
end

-- Forever parses the /channel prefix on the next frame. Watch only a
-- GuildLoom-opened draft, without installing hooks on Blizzard editors.
local function updateShortcut(b,elapsed)
    b.elapsed=b.elapsed+elapsed
    if b.elapsed<0.10 then return end
    b.elapsed=0
    local ok,id=pcall(function()
        if available() and activeBox()==E.editor then return target(E.editor) end
    end)
    if not ok or id~=E.channel then E:Close() end
end
local function attach(editor,id)
    if not available() then return end
    local box=activeBox()
    if not box or (editor and box~=editor) or target(box)~=id then return end
    local right=box:GetRight()
    if not plain(right) then return end
    if not E.shortcut then
        E.shortcut=E:Button(UIParent,0,0)
        E.shortcut:Hide()
    end
    local b=E.shortcut
    b:SetFrameStrata("HIGH")
    b:SetClampedToScreen(true)
    b:ClearAllPoints()
    if right and right*box:GetEffectiveScale() < (UIParent:GetWidth()-40)*UIParent:GetEffectiveScale() then
        b:SetPoint("LEFT",box,"RIGHT",4,0)
    else
        b:SetPoint("BOTTOMRIGHT",box,"TOPRIGHT",0,4)
    end
    E.editor,E.channel=box,id
    b.elapsed=0
    b:SetScript("OnUpdate",updateShortcut)
    b:Show()
end
function E:OnDraft(editor,id)
    self:Close()
    if not ns.db.chatEmoji or not C_Timer or not C_Timer.After then return end
    local request={}
    self.pendingDraft=request
    C_Timer.After(0.05,function()
        if self.pendingDraft~=request then return end
        self.pendingDraft=nil
        pcall(attach,editor,id)
    end)
end
