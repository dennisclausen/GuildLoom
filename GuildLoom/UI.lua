local ADDON, ns = ...
local L = ns.L
local unpack = unpack or table.unpack

local UI = {}
ns.UI = UI

local ROWS, ROW_HEIGHT = 12, 24
local palettes = {
    modern = {
        bg = { 0.105, 0.113, 0.121, 0.96 }, border = { 0.02, 0.025, 0.03, 1 },
        accent = { 0.24, 0.72, 0.95, 1 }, text = { 0.93, 0.94, 0.96, 1 },
        muted = { 0.62, 0.65, 0.69, 1 }, font = "Fonts\\ARIALN.TTF",
    },
    classic = {
        bg = { 0.09, 0.07, 0.045, 0.98 }, border = { 0.68, 0.51, 0.24, 1 },
        accent = { 1, 0.82, 0.36, 1 }, text = { 1, 0.94, 0.81, 1 },
        muted = { 0.72, 0.66, 0.52, 1 }, font = "Fonts\\FRIZQT__.TTF",
    },
}

local function now()
    return GetTime and GetTime() or 0
end

local function safe(value)
    return ns:SafeText(tostring(value or ""))
end

local function theme(style)
    return palettes[style or (ns.db and ns.db.style) or "modern"] or palettes.modern
end

local function text(parent, size, anchor, x, y, width)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(theme().font, size, "")
    f:SetTextColor(unpack(theme().text))
    f:SetJustifyH("LEFT")
    f:SetWordWrap(false)
    f:SetPoint(anchor or "TOPLEFT", parent, anchor or "TOPLEFT", x or 0, y or 0)
    if width then f:SetWidth(width) end
    UI.fonts = UI.fonts or {}
    UI.fonts[#UI.fonts + 1] = { object = f, size = size }
    return f
end

local function backdrop(frame, isTooltip)
    local p = theme()
    local classic = ns.db and ns.db.style == "classic"
    local scale = frame:GetEffectiveScale() or 1
    if frame.loomPalette==p and frame.loomScale==scale then return end
    frame.loomPalette,frame.loomScale=p,scale
    if frame.SetSnapToPixelGrid then frame:SetSnapToPixelGrid(true) end
    frame:SetBackdrop({
        bgFile = classic and "Interface\\Tooltips\\UI-Tooltip-Background" or "Interface\\Buttons\\WHITE8X8",
        edgeFile = classic and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\Buttons\\WHITE8X8",
        tile = classic, tileSize = 16, edgeSize = classic and 12 or (1 / math.max(scale, 0.1)),
        insets = { left = classic and 3 or 1, right = classic and 3 or 1, top = classic and 3 or 1, bottom = classic and 3 or 1 },
    })
    frame:SetBackdropColor(unpack(p.bg))
    frame:SetBackdropBorderColor(unpack(p.border))
    if isTooltip then frame:SetFrameStrata("TOOLTIP") end
end

local function fit(frame)
    if not frame then return end
    local scale = math.max(.1, math.min(1, (UIParent:GetWidth()-24) / frame:GetWidth(),
        (UIParent:GetHeight()-24) / frame:GetHeight()))
    if frame.loomFit~=scale then
        frame:SetScale(scale);frame.loomFit=scale
        if frame.loomPalette then backdrop(frame) end
    end
end

local function surface(kind, name, parent)
    local f = CreateFrame(kind or "Frame", name, parent, "BackdropTemplate")
    UI.surfaces = UI.surfaces or {}
    UI.surfaces[#UI.surfaces + 1] = f
    backdrop(f)
    return f
end

local function button(parent, caption, width, x, y, callback)
    local b = surface("Button", nil, parent)
    b:SetSize(width, 26)
    b:SetPoint("TOPLEFT", x, y)
    b.label = text(b, 12, "CENTER", 0, 0, width - 10)
    b.label:SetJustifyH("CENTER")
    b.label:SetText(caption)
    b:SetScript("OnClick", callback)
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(theme().accent)) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(theme().border)) end)
    return b
end

local function makeMovable(frame)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetScript("OnDragStart", function(self)
        if self ~= UI.hud or not ns.db.locked then
            self:StartMoving()
            self.moving = true
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self:StopMovingOrSizing()
        self.moving = nil
        if self == UI.hud then
            local point, _, relativePoint, x, y = self:GetPoint(1)
            ns.db.position = { point = point, relativePoint = relativePoint, x = x, y = y }
            ns.db.hudAnchor = "free"
        end
    end)
end

UI.Widgets={surface=surface,text=text,button=button,movable=makeMovable,theme=theme,fit=fit}

local function whisper(name)
    if not name then return end
    if ChatFrameUtil and ChatFrameUtil.SendTell then
        ChatFrameUtil.SendTell(name)
    elseif ChatFrame_SendTell then
        ChatFrame_SendTell(name)
    elseif ChatFrameUtil and ChatFrameUtil.OpenChat then
        ChatFrameUtil.OpenChat("/w " .. name .. " ", DEFAULT_CHAT_FRAME)
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat("/w " .. name .. " ", DEFAULT_CHAT_FRAME)
    end
end

local function ageLabel(age)
    if not age then return L["No updates yet."] end
    if age < 60 then return string.format(L["Updated %d s ago"], math.max(0, math.floor(age))) end
    return string.format(L["Updated %d min ago"], math.floor(age / 60))
end

local function guildSummary(summary)
    local parts = {}
    for _, guild in ipairs(summary.guilds or {}) do
        parts[#parts + 1] = safe(guild.name) .. ": " .. (guild.fresh and tostring(guild.count or 0) or "?")
    end
    return table.concat(parts, "    ·    ")
end

function UI:HideHoverLater()
    if not self.hover then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.12, function()
            if UI.hover and not UI.hover:IsMouseOver() and not UI.hud:IsMouseOver() then UI.hover:Hide() end
        end)
    else
        self.hover:Hide()
    end
end

function UI:ShowHover(summary)
    if ns.Access and (not ns.Access:Active() or not ns.Access:Can("roster")) then if self.hover then self.hover:Hide() end;return end
    if not self.hover then
        self.hover = surface("Frame", nil, UIParent)
        self.hover:SetWidth(610)
        self.hover:SetClampedToScreen(true)
        self.hover:SetFrameStrata("TOOLTIP")
        self.hover:EnableMouse(true)
        self.hover:EnableMouseWheel(true)
        self.hover:SetScript("OnMouseWheel",function(_,delta)
            UI.hoverOffset=(UI.hoverOffset or 0)-delta*3;UI.hoverSnapshot=nil;UI:ShowHover()
        end)
        self.hover:SetScript("OnHide",function() UI.hoverSnapshot=nil;UI.hoverOffset=0 end)
        self.hover:SetScript("OnLeave", function() UI:HideHoverLater() end)
        self.hover.title = text(self.hover, 14, "TOPLEFT", 14, -13, 580)
        self.hover.subtitle = text(self.hover, 11, "TOPLEFT", 14, -34, 580)
        self.hover.headers = {}
        for _, h in ipairs({ { L["PLAYER"], 14, 180 }, { L["LEVEL"], 199, 38 }, { L["GUILD"], 244, 165 }, { L["ZONE"], 416, 178 } }) do
            local label = text(self.hover, 11, "TOPLEFT", h[2], -56, h[3])
            label:SetText(h[1])
            self.hover.headers[#self.hover.headers + 1] = label
        end
        self.hover.rows = {}
        for i = 1, 14 do
            local row = CreateFrame("Button", nil, self.hover)
            row:SetPoint("TOPLEFT", 14, -75 - (i - 1) * 21)
            row:SetSize(580, 21)
            row.name = text(row, 12, "TOPLEFT", 0, 0, 180)
            row.level = text(row, 12, "TOPLEFT", 185, 0, 38)
            row.guild = text(row, 11, "TOPLEFT", 230, 0, 165)
            row.zone = text(row, 11, "TOPLEFT", 402, 0, 178)
            row:RegisterForClicks("LeftButtonUp","RightButtonUp")
            row:SetScript("OnClick",function(self,mouseButton)
                if mouseButton=="RightButton" then UI:OpenPlayerMenu(self.playerName,self) else whisper(self.playerName) end
            end)
            row:SetScript("OnEnter",function(self) UI:PlayerTooltip(self,self.item) end)
            row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end UI:HideHoverLater() end)
            self.hover.rows[i] = row
        end
        self.hover.footer = text(self.hover, 11, "BOTTOMLEFT", 14, 12, 580)
    end
    local rows,total,offset
    local pinned=self.hover:IsMouseOver() or (self.playerMenu and self.playerMenu:IsShown())
    for _,row in ipairs(self.hover.rows) do if row:IsMouseOver() then pinned=true;break end end
    if not pinned then self.hoverSnapshot=nil end
    local stamp, fresh = now()
    if self.hoverSnapshot then
        rows,total,offset=self.hoverSnapshot,self.hoverTotal,self.hoverOffset
        -- Only a pinned list needs to reconcile old targets with a new roster.
        fresh={}
        for _,entry in ipairs(ns.Model:RosterRows({},stamp,true)) do fresh[entry.name:lower()]=entry end
    else
        rows,total,offset=ns.Model:HoverRows(14,self.hoverOffset,stamp)
        self.hoverSnapshot,self.hoverTotal,self.hoverOffset=rows,total,offset
    end
    summary = summary or ns.Model:Summary(stamp)
    local count = math.min(#rows, #self.hover.rows)
    self.hover:SetHeight(count==0 and 130 or 108 + count * 21)
    local modern=ns.db.style=="modern"
    self.hover:SetWidth(modern and 500 or 610)
    fit(self.hover)
    self.hover:ClearAllPoints()
    local scale=self.hud.GetScale and self.hud:GetScale() or 1
    local top=self.hud.GetTop and self.hud:GetTop()
    local right=self.hud.GetRight and self.hud:GetRight()
    local below=top and UIParent:GetHeight()-top*scale<self.hover:GetHeight()*self.hover.loomFit+5
    local side=right and right*scale>UIParent:GetWidth()/2 and "RIGHT" or "LEFT"
    self.hover:SetPoint((below and "TOP" or "BOTTOM")..side,self.hud,
        (below and "BOTTOM" or "TOP")..side,0,below and -3 or 3)
    self.hover.title:SetWidth(modern and 472 or 580)
    self.hover.headers[3]:SetWidth(modern and 74 or 165)
    self.hover.headers[4]:SetWidth(modern and 158 or 178)
    self.hover.title:SetText(safe(ns.db.label) .. "  ·  " .. string.format(L["%d online"], summary.online))
    self.hover.subtitle:SetText(guildSummary(summary))
    self.hover.subtitle:SetTextColor(unpack(theme().muted))
    for _, header in ipairs(self.hover.headers) do header:SetTextColor(unpack(theme().muted)) end
    for i, row in ipairs(self.hover.rows) do
        row:SetWidth(modern and 472 or 580)
        local original = rows[i]
        local item=original
        if original and fresh then
            item=fresh[original.name:lower()]
            if not item then item=ns.Copy(original);item.obsolete=true end
        end
        row:SetShown(item ~= nil)
        if item then
            row.item=item
            row.playerName = item.name
            row.name:SetText((item.favorite and "* " or "")..safe(modern and ns.Model:DisplayName(item.name) or item.name)
                ..(item.obsolete and " [?]" or item.status == "AFK" and " [AFK]" or item.status == "DND" and " [DND]" or ""))
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.class]
            row.name:SetTextColor(color and color.r or theme().text[1], color and color.g or theme().text[2], color and color.b or theme().text[3])
            row.level:SetText(tostring(item.level or "?"))
            row.guild:SetWidth(modern and 74 or 165)
            row.guild:SetText(safe(item.affiliation or (modern and ns.Model:GuildTag(item.guild) or item.guild)))
            row.zone:ClearAllPoints();row.zone:SetPoint("TOPLEFT",modern and 312 or 402,0)
            row.zone:SetWidth(modern and 158 or 178)
            row.zone:SetText(safe(item.zone ~= "" and item.zone or L["Unknown"]))
            row.zone:SetTextColor(unpack(item.sameZone and theme().accent or theme().text))
        end
    end
    self.hover.headers[4]:ClearAllPoints();self.hover.headers[4]:SetPoint("TOPLEFT",modern and 326 or 416,-56)
    self.hover.subtitle:SetWidth(modern and 472 or 580);self.hover.footer:SetWidth(modern and 472 or 580)
    self.hover.footer:SetWordWrap(count==0)
    self.hover.footer:SetHeight(count==0 and 40 or 15)
    self.hover.footer:SetText(count==0 and (ns.db.shareRoster and L["No roster data yet. Connect to a GuildLoom user in each partner guild."]
        or L["Data sharing is off. Enable it in Settings to see other guilds in the roster."])
        or total>count and string.format(L["%d more · Scroll for more players · Right-click for actions"],total-count)
        or L["Left-click to whisper · Right-click for actions"])
    self.hover.footer:SetTextColor(unpack(theme().muted))
    backdrop(self.hover, true)
    self.hover:Show()
end

local function createHUD()
    local hud = surface("Button", "GuildLoomHUD", UIParent)
    UI.hud = hud
    hud:SetSize(202, 36)
    hud:SetFrameStrata("MEDIUM")
    hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    makeMovable(hud)
    hud.label = text(hud, 12, "LEFT", 12, 0, 124)
    hud.count = text(hud, 14, "RIGHT", -12, 0, 52)
    hud.count:SetJustifyH("RIGHT")
    hud.measure = hud:CreateFontString(nil, "BACKGROUND")
    hud.measure:Hide()
    hud.label:SetWordWrap(true)
    if hud.label.SetNonSpaceWrap then hud.label:SetNonSpaceWrap(true) end
    hud:SetScript("OnEnter", function() UI:ShowHover() end)
    hud:SetScript("OnLeave", function() UI:HideHoverLater() end)
    hud:SetScript("OnClick", function(_, mouseButton)
        if UI.hover then UI.hover:Hide() end
        if mouseButton == "RightButton" then UI:OpenSettings() else UI:Toggle() end
    end)
    hud:RegisterEvent("UI_SCALE_CHANGED")
    hud:RegisterEvent("DISPLAY_SIZE_CHANGED")
    hud:SetScript("OnEvent", function()
        fit(UI.window);fit(UI.settingsFallback);fit(UI.personalEditor);fit(UI.playerMenu)
        fit(ns.AllianceUI and ns.AllianceUI.window)
        fit(ns.Emoji and ns.Emoji.picker)
        UI.parentScale=nil
        UI.hud.lastWidth=nil
        UI:Refresh()
    end)
end

local function sizeHUD(hud)
    -- Measure independently of the visible columns, so their previous widths
    -- cannot truncate the measurement after a rename or a theme/scale change.
    local measure = hud.measure
    local parentWidth = UIParent:GetWidth()
    local font=theme().font
    if hud.lastWidth==parentWidth and hud.lastScale==ns.db.scale and hud.lastFont==font
        and hud.lastLabel==hud.label:GetText() and hud.lastCount==hud.count:GetText() then return end
    hud.lastWidth,hud.lastScale,hud.lastFont=parentWidth,ns.db.scale,font
    hud.lastLabel,hud.lastCount=hud.label:GetText(),hud.count:GetText()
    local function width()
        if measure.GetUnboundedStringWidth then return measure:GetUnboundedStringWidth() end
        return measure:GetStringWidth()
    end
    measure:SetWidth(0)
    measure:SetWordWrap(false)
    measure:SetFont(theme().font, 14, "")
    measure:SetText(hud.count:GetText())
    local countWidth = math.max(52, math.ceil(width()) + 2)
    measure:SetFont(theme().font, 12, "")
    measure:SetText(hud.label:GetText())
    local desired = math.max(202, math.ceil(width()) + countWidth + 34)
    local maximum = parentWidth and parentWidth > 24 and (parentWidth - 24) / (ns.db.scale or 1) or desired
    local hudWidth = math.min(desired, math.floor(maximum))
    countWidth = math.min(countWidth, math.max(1, hudWidth - 58))
    local labelWidth = math.max(1, hudWidth - countWidth - 34)
    measure:SetWidth(labelWidth)
    measure:SetWordWrap(true)
    if measure.SetNonSpaceWrap then measure:SetNonSpaceWrap(true) end
    local labelHeight = math.ceil(measure:GetStringHeight()) + 2
    hud.label:SetWidth(labelWidth)
    hud.label:SetHeight(labelHeight)
    hud.count:SetWidth(countWidth)
    hud:SetSize(hudWidth, math.max(36, labelHeight + 16))
end

function UI:PlayerTooltip(owner,item)
    if not item or not GameTooltip then return end
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:SetText(safe(item.name))
    GameTooltip:AddLine(safe(item.guild),1,.82,.36)
    if item.affiliation then GameTooltip:AddLine(string.format(L["Alliance role · %s"],safe(item.affiliation)),.8,.85,.9,true) end
    if item.obsolete then GameTooltip:AddLine(L["No recent online status."],1,.65,.3) end
    GameTooltip:AddLine(ageLabel(item.age),.7,.7,.7)
    local note=ns.Model:Note(item.name);local main=ns.Model:Main(item.name)
    if note~="" then GameTooltip:AddLine(string.format(L["Private note · %s"],safe(note)),.8,.85,.9,true) end
    if main and main~=item.name then GameTooltip:AddLine(string.format(L["Local main · %s"],safe(main)),.8,.85,.9,true) end
    for _,alt in ipairs(item.alts or {}) do GameTooltip:AddLine(string.format(L["Alt · %s"],safe(alt)),.8,.85,.9,true) end
    GameTooltip:AddLine(L["Left-click to whisper · Right-click for actions"],.36,.88,.74);GameTooltip:Show()
end
function UI:InvitePlayer(name)
    local full=ns:CanonicalName(name);if not full then return end
    local open=ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    if not open then ns:Print(L["Chat input is unavailable."]);return end
    open("/invite "..full,DEFAULT_CHAT_FRAME)
    ns:Print(L["Group invite ready. Press Enter to send it."])
end
function UI:EditPersonal(name,kind)
    if not self.personalEditor then
        local f=surface("Frame","GuildLoomPersonalEditor",UIParent);self.personalEditor=f
        f:SetSize(420,190);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:EnableMouse(true)
        f.title=text(f,15,"TOPLEFT",15,-15,390)
        f.caption=text(f,11,"TOPLEFT",15,-42,390);f.caption:SetWordWrap(true);f.caption:SetHeight(32)
        local bg=surface("Frame",nil,f);bg:SetSize(390,28);bg:SetPoint("TOPLEFT",15,-84)
        f.edit=CreateFrame("EditBox",nil,bg);f.edit:SetPoint("TOPLEFT",8,-5);f.edit:SetPoint("BOTTOMRIGHT",-8,5)
        f.edit:SetFont(theme().font,12,"");f.edit:SetAutoFocus(false);f.edit:SetMaxLetters(256)
        f.edit:SetScript("OnEscapePressed",function() f:Hide() end)
        f.error=text(f,11,"TOPLEFT",15,-120,390)
        button(f,L["Save"],120,15,-151,function()
            local ok,err
            if f.kind=="note" then ok,err=ns.Model:SetNote(f.target,f.edit:GetText()) else ok,err=ns.Model:SetMain(f.target,f.edit:GetText()) end
            if ok then f:Hide() else f.error:SetText(safe(err));f.error:SetTextColor(1,.35,.3) end
        end)
        button(f,L["Remove"],120,145,-151,function()
            if f.kind=="note" then ns.Model:SetNote(f.target,"") else ns.Model:SetMain(f.target,"") end;f:Hide()
        end)
        button(f,L["Close"],120,275,-151,function() f:Hide() end)
        f:Hide();if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomPersonalEditor" end
    end
    local f=self.personalEditor;f.target=name;f.kind=kind
    f.title:SetText(kind=="note" and L["Private note"] or L["Link alt to main"])
    f.caption:SetText(safe(name).."\n"..(kind=="note" and L["Saved locally. Up to 256 bytes."] or L["Saved locally. Enter the main character's full name."]))
    f.edit:SetText(kind=="note" and ns.Model:Note(name) or ((ns.Model:Main(name)~=name and ns.Model:Main(name)) or ""))
    fit(f);f.error:SetText("");f:Show()
end
function UI:OpenPlayerMenu(name,owner)
    local target=ns:CanonicalName(name);if not target then return end
    if not self.playerMenu then
        local f=surface("Frame","GuildLoomPlayerMenu",UIParent);self.playerMenu=f
        f:SetSize(310,270);f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true);f:EnableMouse(true)
        f.title=text(f,12,"TOPLEFT",12,-12,285)
        f.title:SetWordWrap(true);f.title:SetHeight(48)
        if f.title.SetNonSpaceWrap then f.title:SetNonSpaceWrap(true) end
        f.actions={}
        local function action(caption,fn)
            local b=button(f,caption,286,12,-70-#f.actions*31,function() local captured=f.target;f:Hide();fn(captured) end)
            f.actions[#f.actions+1]=b;return b
        end
        action(L["Whisper"],whisper)
        action(L["Invite to group"],function(full) UI:InvitePlayer(full) end)
        f.favorite=action(L["Add to favorites"],function(full) local ok,err=ns.Model:SetFavorite(full,not ns.Model:IsFavorite(full));if not ok then ns:Print(err) end end)
        action(L["Private note"],function(full) UI:EditPersonal(full,"note") end)
        action(L["Link alt to main"],function(full) UI:EditPersonal(full,"main") end)
        action(L["Close"],function() end)
        f:Hide();if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomPlayerMenu" end
    end
    local f=self.playerMenu;f.target=target;f.title:SetText(safe(target))
    f.favorite.label:SetText(ns.Model:IsFavorite(target) and L["Remove from favorites"] or L["Add to favorites"])
    fit(f);f:ClearAllPoints();f:SetPoint("TOPLEFT",owner or self.hud,"BOTTOMLEFT",0,-3);f:Show()
end
local function openAllianceOptions()
    if ns.AllianceUI and ns.AllianceUI.Toggle then ns.AllianceUI:Toggle() else ns:Print(L["Alliance options are not available yet."]) end
end

local function createMain()
    local f = surface("Frame", "GuildLoomWindow", UIParent)
    UI.window = f
    f:SetSize(760, 582)
    fit(f)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    makeMovable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "GuildLoomWindow" end
    f.title = text(f, 20, "TOPLEFT", 20, -17, 570)
    f.caption = text(f, 11, "TOPLEFT", 20, -43, 675)
    button(f, "×", 28, 716, -14, function() f:Hide() end)
    local searchBG = surface("Frame", nil, f)
    searchBG:SetSize(383, 29)
    searchBG:SetPoint("TOPLEFT", 20, -68)
    f.search = CreateFrame("EditBox", nil, searchBG)
    f.search:SetPoint("TOPLEFT", 9, -4)
    f.search:SetPoint("BOTTOMRIGHT", -9, 4)
    f.search:SetAutoFocus(false)
    f.search:SetFont(theme().font, 13, "")
    f.search:SetMaxLetters(80)
    f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.search:SetScript("OnTextChanged", function() UI.offset = 0;UI.allowReorder=true;UI:RefreshRows() end)
    f.searchHint = text(searchBG, 12, "LEFT", 9, 0, 355)
    f.searchHint:SetText(L["Search by player, guild or zone"])
    f.searchHint:SetTextColor(unpack(theme().muted))
    f.filter = button(f, L["All guilds"], 205, 413, -68, function()
        local guilds = ns.db.guilds
        UI.filterIndex = ((UI.filterIndex or 0) + 1) % (#guilds + 1)
        UI.offset = 0
        UI.allowReorder=true
        UI:RefreshRows()
    end)
    button(f, L["Refresh"], 112, 628, -68, function() ns.Transport:RequestRefresh() end)
    local function filterChanged() UI.offset=0;UI.allowReorder=true;UI:RefreshRows() end
    local classOrder={false,"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID","DEATHKNIGHT","MONK","DEMONHUNTER","EVOKER"}
    f.classFilter=button(f,L["All classes"],110,20,-107,function()
        UI.classIndex=((UI.classIndex or 1)%#classOrder)+1;UI.classToken=classOrder[UI.classIndex] or nil;filterChanged()
    end)
    f.zoneFilter=button(f,L["My zone"],98,136,-107,function() UI.myZone=not UI.myZone;filterChanged() end)
    f.favoriteFilter=button(f,L["Favorites"],90,240,-107,function() UI.onlyFavorites=not UI.onlyFavorites;filterChanged() end)
    f.altFilter=button(f,L["Group alts"],122,336,-107,function() UI.collapseAlts=not UI.collapseAlts;filterChanged() end)
    local levelLabel=text(f,11,"TOPLEFT",466,-114,42);levelLabel:SetText(L["Level"])
    local function levelInput(x)
        local bg=surface("Frame",nil,f);bg:SetSize(42,26);bg:SetPoint("TOPLEFT",x,-107)
        local edit=CreateFrame("EditBox",nil,bg);edit:SetPoint("TOPLEFT",6,-5);edit:SetPoint("BOTTOMRIGHT",-6,5)
        edit:SetFont(theme().font,12,"");edit:SetAutoFocus(false);edit:SetMaxLetters(3)
        if edit.SetNumeric then edit:SetNumeric(true) end
        edit:SetScript("OnTextChanged",filterChanged);edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end);return edit
    end
    f.minLevel=levelInput(508);local dash=text(f,12,"TOPLEFT",554,-113,12);dash:SetText("–");f.maxLevel=levelInput(566)
    button(f,L["Reset filters"],124,616,-107,function()
        UI:ResetFilters()
    end)
    local headers = { { L["PLAYER"], 22, 234,"name" }, { "LVL", 263, 49,"level" }, { L["GUILD"], 322, 184,"guild" }, { L["ZONE"], 512, 198,"zone" } }
    f.headers={}
    for _, h in ipairs(headers) do
        local key=h[4]
        f.headers[key]=button(f,h[1],h[3],h[2],-141,function()
            if UI.sortKey==key then UI.sortDescending=not UI.sortDescending else UI.sortKey=key;UI.sortDescending=false end
            filterChanged()
        end)
    end
    f.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, f)
        row:SetPoint("TOPLEFT", 20, -170 - (i - 1) * ROW_HEIGHT)
        row:SetSize(702, ROW_HEIGHT)
        row.highlight = row:CreateTexture(nil, "BACKGROUND")
        row.highlight:SetAllPoints()
        row.highlight:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
        row.name = text(row, 13, "LEFT", 4, 0, 233)
        row.level = text(row, 12, "LEFT", 243, 0, 48)
        row.guild = text(row, 12, "LEFT", 302, 0, 181)
        row.zone = text(row, 12, "LEFT", 492, 0, 203)
        row:SetScript("OnEnter", function(self)
            self.highlight:SetColorTexture(1, 1, 1, 0.09)
            UI:PlayerTooltip(self,self.item)
        end)
        row:SetScript("OnLeave", function(self)
            self.highlight:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
            if GameTooltip then GameTooltip:Hide() end
            if UI.pendingRosterRefresh then UI:RefreshRows() end
        end)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(self,mouseButton)
            if not self.item then return end
            if mouseButton=="RightButton" then UI:OpenPlayerMenu(self.item.name,self) else whisper(self.item.name) end
        end)
        f.rows[i] = row
    end
    f.scroll = CreateFrame("Slider", nil, f, "BackdropTemplate")
    f.scroll:SetPoint("TOPLEFT", 729, -170)
    f.scroll:SetSize(10, ROWS * ROW_HEIGHT)
    f.scroll:SetOrientation("VERTICAL")
    f.scroll:SetMinMaxValues(0, 0)
    f.scroll:SetValueStep(1)
    if f.scroll.SetObeyStepOnDrag then f.scroll:SetObeyStepOnDrag(true) end
    f.scroll:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    f.scroll:GetThumbTexture():SetSize(7, 34)
    f.scroll:GetThumbTexture():SetVertexColor(unpack(theme().accent))
    f.scroll:SetScript("OnValueChanged", function(_, value)
        if UI.refreshingRows then return end
        UI.offset = math.floor(value + 0.5)
        UI.allowReorder=true
        UI:RefreshRows()
    end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        UI.offset = math.max(0, math.min(UI.maxOffset or 0, (UI.offset or 0) - delta * 3))
        UI.allowReorder=true
        UI:RefreshRows()
    end)
    f.empty = text(f, 13, "TOPLEFT", 24, -188, 680)
    f.empty:SetWordWrap(true)
    f.empty:SetText(L["No roster data yet. Connect to a GuildLoom user in each partner guild."])
    f.page = text(f, 11, "TOPLEFT", 22, -466, 690)
    f.guildSummary = text(f, 12, "TOPLEFT", 22, -489, 713)
    f.guildSummary:SetHeight(35)
    f.guildSummary:SetWordWrap(true)
    button(f, L["Alliance chat"], 122, 20, -534, function() ns.Transport:OpenChat("") end)
    if ns.Emoji then f.emoji=ns.Emoji:Button(f,148,-534) end
    button(f, L["Connect"], 112, 190, -534, function() ns.Transport:Connect() end)
    button(f, L["Settings"], 122, 312, -534, function() UI:OpenSettings() end)
    button(f, L["Alliance hub"], 138, 444, -534, function() if ns.SuiteUI then ns.SuiteUI:Toggle() end end)
    button(f,L["Alliance options"],148,592,-534,openAllianceOptions)
    if ns.Access then button(f,L["Access"],110,594,-17,function() if ns.AccessUI then ns.AccessUI:Open() end end) end
    f.brand = text(f, 11, "TOPRIGHT", -20, -507, 180)
    f.brand:SetJustifyH("RIGHT")
    f.brand:SetText("GuildLoom " .. tostring(ns.VERSION or ""))
    f.brand:ClearAllPoints();f.brand:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-20,4)
    f:SetScript("OnShow", function() UI.allowReorder=true;UI:Refresh() end)
    f:Hide()
end

function UI:ResetFilters()
    local f=self.window
    self.filterIndex,self.classIndex,self.classToken=0,1,nil
    self.myZone,self.onlyFavorites,self.collapseAlts=false,false,false
    self.resettingFilters=true
    f.minLevel:SetText("");f.maxLevel:SetText("");f.search:SetText("")
    self.resettingFilters=nil
    self.offset,self.allowReorder=0,true
    self:RefreshRows()
end

function UI:RefreshRows()
    if self.resettingFilters or not self.window or not self.window:IsShown() or not ns.db then return end
    local f = self.window
    if not self.allowReorder then
        for _,row in ipairs(f.rows) do if row:IsShown() and row:IsMouseOver() then self.pendingRosterRefresh=true;return end end
    end
    self.allowReorder=nil;self.pendingRosterRefresh=nil
    local index = self.filterIndex or 0
    if index > #ns.db.guilds then index = 0 self.filterIndex = 0 end
    local guild = index > 0 and ns.db.guilds[index] or nil
    local search = f.search:GetText() or ""
    f.searchHint:SetShown(search == "")
    f.filter.label:SetText(guild and safe(guild) or L["All guilds"])
    local minText,maxText=f.minLevel:GetText() or "",f.maxLevel:GetText() or ""
    local minLevel,maxLevel=tonumber(minText),tonumber(maxText)
    local invalid=(minText~="" and (not minLevel or minLevel<1 or minLevel>255 or minLevel~=math.floor(minLevel)))
        or (maxText~="" and (not maxLevel or maxLevel<1 or maxLevel>255 or maxLevel~=math.floor(maxLevel))) or (minLevel and maxLevel and minLevel>maxLevel)
    local rows=invalid and {} or ns.Model:RosterRows({search=search,guild=guild,class=self.classToken,
        minLevel=minLevel,maxLevel=maxLevel,myZone=self.myZone,favorites=self.onlyFavorites,collapseAlts=self.collapseAlts,
        sort=self.sortKey or "name",descending=self.sortDescending},now())
    f.classFilter.label:SetText(self.classToken and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[self.classToken]) or self.classToken) or L["All classes"])
    f.zoneFilter.label:SetText(L["My zone"]);f.zoneFilter.label:SetTextColor(unpack(self.myZone and theme().accent or theme().text))
    f.favoriteFilter.label:SetText(L["Favorites"]);f.favoriteFilter.label:SetTextColor(unpack(self.onlyFavorites and theme().accent or theme().text))
    f.altFilter.label:SetText(L["Group alts"]);f.altFilter.label:SetTextColor(unpack(self.collapseAlts and theme().accent or theme().text))
    for key,header in pairs(f.headers) do
        local title=({name=L["PLAYER"],level="LVL",guild=L["GUILD"],zone=L["ZONE"]})[key]
        header.label:SetText(title..((self.sortKey or "name")==key and (self.sortDescending and "↓" or "↑") or ""))
    end
    self.maxOffset = math.max(0, #rows - ROWS)
    self.offset = math.max(0, math.min(self.offset or 0, self.maxOffset))
    self.refreshingRows = true
    f.scroll:SetMinMaxValues(0, self.maxOffset)
    f.scroll:SetValue(self.offset)
    f.scroll:SetShown(self.maxOffset > 0)
    self.refreshingRows = nil
    for i, row in ipairs(f.rows) do
        local item = rows[i + self.offset]
        row.item = item
        row:SetShown(item ~= nil)
        if item then
            local suffix = item.status == "AFK" and " [AFK]" or item.status == "DND" and " [DND]" or ""
            row.name:SetText((item.favorite and "* " or "")..safe(ns.db.style=="modern" and ns.Model:DisplayName(item.name) or item.name)
                ..suffix..(item.alts and #item.alts>0 and (" (+"..#item.alts..")") or ""))
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.class]
            row.name:SetTextColor(color and color.r or theme().text[1], color and color.g or theme().text[2], color and color.b or theme().text[3])
            row.level:SetText(tostring(item.level or "?"))
            row.guild:SetText(safe(item.affiliation or (ns.db.style=="modern" and ns.Model:GuildTag(item.guild) or item.guild)))
            row.zone:SetText(safe(item.zone ~= "" and item.zone or L["Unknown"]))
            row.zone:SetTextColor(unpack(item.sameZone and theme().accent or theme().text))
        end
    end
    f.empty:SetShown(#rows == 0)
    local filtered=search~="" or guild or self.classToken or minLevel or maxLevel or self.myZone or self.onlyFavorites
    f.empty:SetText(invalid and L["Check the level range. Use 1–255 and keep the minimum at or below the maximum."]
        or filtered and L["No players match. Check your filters and alliance connection."]
        or not ns.db.shareRoster and L["Data sharing is off. Enable it in Settings to see other guilds in the roster."]
        or L["No roster data yet. Connect to a GuildLoom user in each partner guild."])
    f.page:SetText(#rows == 0 and L["0 players"] or string.format(L["%d–%d of %d players · Use the mouse wheel to scroll · Click to whisper"], self.offset + 1, math.min(#rows, self.offset + ROWS), #rows))
    f.page:SetTextColor(unpack(theme().muted))
end

local function copyConfig(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = copyConfig(item) end
    return copy
end

local function lines(value)
    local result = {}
    for line in (value or ""):gmatch("[^\r\n,;]+") do
        local item = line:match("^%s*(.-)%s*$")
        if item ~= "" then result[#result + 1] = item end
    end
    return result
end

local function input(parent, title, x, y, width, height, multiline)
    local label = text(parent, 12, "TOPLEFT", x, y, width)
    label:SetText(title)
    local frame = surface("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", x, y - 20)
    frame:SetSize(width, height)
    local clip
    if multiline then
        clip = CreateFrame("ScrollFrame", nil, frame)
        clip:SetPoint("TOPLEFT", 7, -5)
        clip:SetPoint("BOTTOMRIGHT", -7, 5)
        clip:EnableMouseWheel(true)
        clip:SetScript("OnMouseWheel", function(self, delta)
            self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 24)))
        end)
    end
    local edit = CreateFrame("EditBox", nil, clip or frame)
    edit.container,edit.caption=frame,label
    if multiline then
        edit:SetWidth(width - 18)
        edit:SetHeight(height - 10)
        clip:SetScrollChild(edit)
        local measure = frame:CreateFontString(nil, "BACKGROUND")
        measure:SetFont(theme().font, 13, "")
        measure:SetWidth(width - 18)
        measure:SetWordWrap(true)
        measure:Hide()
        edit:SetScript("OnTextChanged", function(self)
            measure:SetFont(theme().font, 13, "")
            measure:SetText(self:GetText() or "")
            self:SetHeight(math.max(height - 10, measure:GetStringHeight() + 8))
        end)
        edit:SetScript("OnCursorChanged", function(self, _, cursorY, _, cursorHeight)
            local position = -cursorY
            local offset = clip:GetVerticalScroll()
            local visible = clip:GetHeight()
            if position < offset then clip:SetVerticalScroll(position)
            elseif position + cursorHeight > offset + visible then clip:SetVerticalScroll(position + cursorHeight - visible) end
        end)
    else
        edit:SetPoint("TOPLEFT", 8, -6)
        edit:SetPoint("BOTTOMRIGHT", -8, 6)
    end
    edit:SetAutoFocus(false)
    edit:SetFont(theme().font, 13, "")
    edit:SetMultiLine(multiline or false)
    edit:SetMaxLetters(multiline and 2500 or 120)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    if not multiline then edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end) end
    return edit
end

local function checkbox(parent, title, x, y)
    local check = surface("CheckButton", nil, parent)
    check:SetSize(20, 20)
    if check.SetHitRectInsets then check:SetHitRectInsets(0,-270,-3,-3) end
    check:SetPoint("TOPLEFT", x, y)
    check:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check.label = text(check, 12, "LEFT", 28, 0, 270)
    check.label:SetText(title)
    return check
end

local function createSettings()
    local panel = CreateFrame("Frame", "GuildLoomSettingsPanel", UIParent)
    panel.name = "GuildLoom"
    panel:SetSize(700, 690)
    panel:Hide()
    UI.settings = panel
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -28, 0)
    local c = CreateFrame("Frame", nil, scroll)
    c:SetSize(640, 756)
    scroll:SetScrollChild(c)
    local title = text(c, 22, "TOPLEFT", 18, -16, 590)
    title:SetText("GuildLoom")
    local intro = text(c, 12, "TOPLEFT", 18, -48, 590)
    intro:SetWordWrap(true)
    intro:SetText(ns.Access and L["Your local display name and appearance are independent of your access settings. Manage membership and keys under Access. Never paste keys into chat."]
        or L["Your local display name (up to 48 bytes) is independent of the connection. All guilds must use the same alliance ID, channel and guild list."])
    intro:SetHeight(36)
    panel.fields = {}
    local fields = panel.fields
    fields.label = input(c, L["Alliance name"], 18, -96, 290, 28)
    fields.label:SetMaxLetters(48)
    fields.network = input(c, L["Alliance ID (e.g. stories-zdf)"], 326, -96, 290, 28)
    fields.channel = input(c, L["Shared WoW channel"], 18, -158, 598, 28)
    fields.guilds = input(c, L["Guilds – one name per line"], 18, -220, 290, 78, true)
    fields.contacts = input(c, L["Contacts – one full name per line"], 326, ns.Access and -238 or -220, 290, ns.Access and 62 or 78, true)
    local accessEntry
    if ns.Access then
        accessEntry=button(c,L["Manage access"],290,326,-116,function() if ns.AccessUI then ns.AccessUI:Open() end end)
        local contactsHint=text(c,11,"TOPLEFT",18,-238,290)
        contactsHint:SetWordWrap(true);contactsHint:SetHeight(82)
        contactsHint:SetText(L["Optional fallback if discovery fails. Add an online alliance member from each missing guild. Both players should add each other."])
        local accessHint=text(c,11,"TOPLEFT",18,-150,598)
        accessHint:SetWordWrap(true);accessHint:SetHeight(84)
        accessHint:SetText(L["Your invitation sets up the guilds and chat channels automatically. Use Manage access for invitations and membership.\n\nMissing a guild? Open Chat & status below to check the connection and the age of each roster."])
    end
    local hint = text(c, 11, "TOPLEFT", 18, -326, 598)
    hint:SetWordWrap(true)
    hint:SetText(ns.Access and L["Keep access keys private. Never include them in WoW chat, public profiles, screenshots or bug reports."]
        or L["If automatic discovery fails, add one online GuildLoom user from each partner guild as a contact. Guild names reported by other clients are unverified."])
    hint:SetHeight(45)
    fields.style = button(c, L["Modern style"], 190, 18, -385, function(self)
        panel.pendingStyle = panel.pendingStyle == "classic" and "modern" or "classic"
        self.label:SetText(panel.pendingStyle == "classic" and L["Classic style"] or L["Modern style"])
    end)
    fields.scale = input(c, L["HUD scale (0.60–2.00)"], 326, -367, 290, 28)
    fields.hud = checkbox(c, L["Show HUD"], 18, -423)
    fields.locked = checkbox(c, L["Lock HUD position"], 326, -423)
    fields.shareRoster = checkbox(c, L["Enable alliance data sharing"], 18, -453)
    fields.hudDock = checkbox(c, L["Dock HUD by the minimap"], 326, -453)
    fields.chatEmoji = checkbox(c, L["Show emoji in GuildLoom chat"], 18, -483)
    fields.officerSound = checkbox(c, L["Play “Achtung!” on officer login"], 18, -513)
    fields.officerPreview = button(c, L["Preview sound"], 144, 326, -510, function()
        local ok, message
        if ns.OfficerAlerts and ns.OfficerAlerts.Preview then
            ok, message = ns.OfficerAlerts:Preview()
        end
        panel.error:SetText(ok and L["Playing “Achtung!”"] or message
            or L["Sound unavailable. Check your sound effects and addon installation."])
        panel.error:SetTextColor(unpack(ok and theme().accent or { 1, 0.35, 0.3 }))
    end)
    local soundHint = text(c, 11, "TOPLEFT", 18, -541, 598)
    soundHint:SetWordWrap(true)
    soundHint:SetText(L["The alert covers guild leaders and officers across the alliance. You can preview it even when alerts are off."])
    soundHint:SetHeight(30)
    local explanation = text(c, 11, "TOPLEFT", 18, -574, 598)
    explanation:SetWordWrap(true)
    explanation:SetText(L["Turning off data sharing pauses roster and hub updates. Alliance chat still works. Other members can still report your guild roster. Choose guilds and categories in Alliance options."])
    explanation:SetHeight(48)
    panel.error = text(c, 12, "TOPLEFT", 18, -625, 598)
    panel.error:SetWordWrap(true)
    panel.error:SetHeight(34)
    button(c, L["Save"], 194, 18, -663, function()
        local candidate = copyConfig(ns.db)
        candidate.label = fields.label:GetText()
        if not ns.Access then
            candidate.network = fields.network:GetText()
            candidate.channel = fields.channel:GetText()
            candidate.guilds = lines(fields.guilds:GetText())
        end
        candidate.contacts = lines(fields.contacts:GetText())
        candidate.style = panel.pendingStyle
        local scaleText = (fields.scale:GetText() or ""):gsub(",", ".")
        candidate.scale = tonumber(scaleText)
        candidate.hud = fields.hud:GetChecked() and true or false
        candidate.locked = fields.locked:GetChecked() and true or false
        candidate.shareRoster = fields.shareRoster:GetChecked() and true or false
        candidate.chatEmoji = fields.chatEmoji:GetChecked() and true or false
        candidate.officerSound = fields.officerSound:GetChecked() and true or false
        candidate.hudAnchor = fields.hudDock:GetChecked() and "minimap" or "free"
        local applied, connectionChanged = ns:ApplyConfig(candidate)
        if not applied then
            panel.error:SetText(safe(connectionChanged or L["Could not save settings."]))
            panel.error:SetTextColor(1, 0.35, 0.3)
            return
        end
        panel.error:SetText(connectionChanged and L["Saved. Updating the alliance connection."]
            or L["Saved. Local display updated."])
        panel.error:SetTextColor(unpack(theme().accent))
    end)
    button(c, L["Reset HUD"], 166, 224, -663, function()
        ns.db.position = ns.Copy(ns.DEFAULTS.position)
        ns.db.hudAnchor,ns.db.scale,ns.db.hud = "minimap",1,true
        fields.hudDock:SetChecked(true);fields.scale:SetText("1.00");fields.hud:SetChecked(true)
        UI:Refresh()
        panel.error:SetText(L["HUD position reset."])
        panel.error:SetTextColor(unpack(theme().accent))
    end)
    button(c, L["Alliance roster"], 166, 402, -663, function() UI:Toggle() end)
    button(c,L["Alliance options"],194,18,-701,openAllianceOptions)
    if ns.AllianceUI then
        panel.diagnose=button(c,L["Chat & status"],190,426,-701,function()
            if UI.settingsFallback then UI.settingsFallback:Hide() end
            ns.AllianceUI:Open("diagnose")
        end)
    end
    if ns.Welcome then
        button(c,L["Welcome guide"],194,222,-701,function()
            if UI.settingsFallback then UI.settingsFallback:Hide() end
            ns.Welcome:Open()
        end)
    end
    function panel:LoadSettings()
        if not ns.db then return end
        fields.label:SetText(ns.db.label)
        fields.network:SetText(ns.db.network)
        fields.channel:SetText(ns.db.channel)
        fields.guilds:SetText(table.concat(ns.db.guilds, "\n"))
        fields.contacts:SetText(table.concat(ns.db.contacts or {}, "\n"))
        if ns.Access then
            for _,key in ipairs({"network","channel","guilds"}) do fields[key].container:Hide();fields[key].caption:Hide() end
        end
        fields.scale:SetText(string.format("%.2f", ns.db.scale))
        fields.hud:SetChecked(ns.db.hud)
        fields.locked:SetChecked(ns.db.locked)
        fields.shareRoster:SetChecked(ns.db.shareRoster)
        fields.chatEmoji:SetChecked(ns.db.chatEmoji)
        fields.officerSound:SetChecked(ns.db.officerSound ~= false)
        fields.hudDock:SetChecked(ns.db.hudAnchor=="minimap")
        panel.pendingStyle = ns.db.style
        fields.style.label:SetText(ns.db.style == "classic" and L["Classic style"] or L["Modern style"])
        panel.error:SetText("")
    end
    panel:SetScript("OnShow", panel.LoadSettings)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory and Settings.OpenToCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "GuildLoom")
        Settings.RegisterAddOnCategory(category)
        UI.category = category
    else
        local fallback = surface("Frame", "GuildLoomSettingsWindow", UIParent)
        fallback:SetSize(710, 710)
        fit(fallback)
        fallback:SetPoint("CENTER")
        fallback:SetFrameStrata("DIALOG")
        makeMovable(fallback)
        panel:SetParent(fallback)
        panel:SetPoint("TOPLEFT", 8, -8)
        panel:SetPoint("BOTTOMRIGHT", -8, 8)
        button(fallback, "×", 26, 673, -8, function() fallback:Hide() end)
        fallback:SetScript("OnShow", function() panel:Show() end)
        fallback:SetScript("OnHide", function() panel:Hide() end)
        fallback:Hide()
        UI.settingsFallback = fallback
        if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "GuildLoomSettingsWindow" end
    end
end

function UI:Create()
    if self.hud or not ns.db then return end
    createHUD()
    createMain()
    createSettings()
    self:Refresh()
end

function UI:Refresh()
    if not self.hud or not ns.db then return end
    if self.network and self.network~=ns.db.network then
        if self.hover then self.hover:Hide() end
        if self.playerMenu then self.playerMenu:Hide() end
        if self.personalEditor then self.personalEditor:Hide() end
        if self.settings:IsShown() then self.settings:LoadSettings() end
        self:ResetFilters()
    end
    self.network=ns.db.network
    if self.window.emoji then
        self.window.emoji:SetShown(ns.db.chatEmoji)
        if not ns.db.chatEmoji then ns.Emoji:Close() end
    end
    local p = theme()
    local scale = UIParent:GetEffectiveScale()
    if self.appliedTheme~=p or self.appliedScale~=ns.db.scale or self.parentScale~=scale then
        self.appliedTheme,self.appliedScale,self.parentScale=p,ns.db.scale,scale
        for _, item in ipairs(self.fonts or {}) do
            item.object:SetFont(p.font, item.size, "")
            item.object:SetTextColor(unpack(p.text))
        end
        self.hud:SetScale(ns.db.scale or 1)
        for _, frame in ipairs(self.surfaces or {}) do backdrop(frame) end
        self.window.search:SetFont(p.font, 13, "")
        self.window.minLevel:SetFont(p.font,12,"");self.window.maxLevel:SetFont(p.font,12,"")
        if self.personalEditor then self.personalEditor.edit:SetFont(p.font,12,"") end
        for _, field in pairs(self.settings.fields) do
            if field.GetObjectType and field:GetObjectType() == "EditBox" then field:SetFont(p.font, 13, "") end
        end
        self.window.scroll:GetThumbTexture():SetVertexColor(unpack(p.accent))
    end
    if ns.Access and (not ns.Access:Active() or not ns.Access:Can("roster")) then
        self.hud:Hide();self.window:Hide()
        if self.hover then self.hover:Hide() end
        if self.playerMenu then self.playerMenu:Hide() end
        if self.personalEditor then self.personalEditor:Hide() end
        return
    end
    if not self.hud.moving then
        local pos = ns.db.position or ns.DEFAULTS.position
        local anchor=ns.db.hudAnchor=="minimap" and Minimap or UIParent
        if self.hudAnchor~=anchor or self.hudPosition~=pos then
            self.hudAnchor,self.hudPosition=anchor,pos
            self.hud:ClearAllPoints()
            if anchor==UIParent then self.hud:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or -180)
            else self.hud:SetPoint("BOTTOMRIGHT",Minimap,"BOTTOMLEFT",-36,0) end
        end
    end
    self.hud:SetShown(ns.db.hud ~= false)
    if ns.db.hud == false and self.hover then self.hover:Hide() end
    if not self.hud:IsShown() and not self.window:IsShown() then return end
    local summary = ns.Model:Summary(now())
    self.hud.label:SetText(safe(ns.db.label))
    self.hud.count:SetText(tostring(summary.online) .. (summary.fresh == summary.total and " ●" or " ?"))
    sizeHUD(self.hud)
    self.hud.count:SetTextColor(unpack(summary.fresh == summary.total and p.accent or p.muted))
    if self.hover and self.hover:IsShown() then self:ShowHover(summary) end
    if not self.window:IsShown() then return end
    self.window.title:SetText(safe(ns.db.label) .. "  ·  " .. string.format(L["%d online"], summary.online))
    self.window.title:SetTextColor(unpack(p.accent))
    self.window.caption:SetText(safe(ns:Status()))
    self.window.caption:SetTextColor(unpack(p.muted))
    self.window.guildSummary:SetText(guildSummary(summary) .. (summary.fresh < summary.total and "\n"..L["? = no recent update. The roster is incomplete."] or ""))
    self.window.guildSummary:SetTextColor(unpack(p.muted))
    self.window.brand:SetTextColor(unpack(p.muted))
    self.window.searchHint:SetTextColor(unpack(p.muted))
    self:RefreshRows()
end

function UI:Toggle()
    if ns.Access and (not ns.Access:Active() or not ns.Access:Can("roster")) then if ns.AccessUI then ns.AccessUI:Open() end;return end
    if not self.window then self:Create() end
    if self.window then self.window:SetShown(not self.window:IsShown()) end
end

function UI:OpenSettings()
    if not self.settings then self:Create() end
    if self.category and Settings and Settings.OpenToCategory then
        local id = self.category.GetID and self.category:GetID() or self.category.ID
        Settings.OpenToCategory(id or "GuildLoom")
    elseif self.settingsFallback then
        self.settingsFallback:Show()
        self.settingsFallback:Raise()
    end
end
