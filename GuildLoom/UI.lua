local ADDON, ns = ...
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

local function theme()
    return palettes[(ns.db and ns.db.style) or "modern"] or palettes.modern
end

local function text(parent, size, anchor, x, y, width)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(theme().font, size)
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
    if not age then return "noch keine Meldung" end
    if age < 60 then return string.format("vor %d s", math.max(0, math.floor(age))) end
    return string.format("vor %d min", math.floor(age / 60))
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

function UI:ShowHover()
    if not self.hover then
        self.hover = surface("Frame", nil, UIParent)
        self.hover:SetWidth(610)
        self.hover:SetClampedToScreen(true)
        self.hover:SetFrameStrata("TOOLTIP")
        self.hover:EnableMouse(true)
        self.hover:SetScript("OnLeave", function() UI:HideHoverLater() end)
        self.hover.title = text(self.hover, 14, "TOPLEFT", 14, -13, 580)
        self.hover.subtitle = text(self.hover, 11, "TOPLEFT", 14, -34, 580)
        self.hover.headers = {}
        for _, h in ipairs({ { "SPIELER", 14, 180 }, { "STUFE", 199, 38 }, { "GILDE", 244, 165 }, { "GEBIET", 416, 178 } }) do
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
            row:SetScript("OnClick", function(self) whisper(self.playerName) end)
            self.hover.rows[i] = row
        end
        self.hover.footer = text(self.hover, 11, "BOTTOMLEFT", 14, 12, 580)
    end
    local rows = ns.Model:Rows(nil, nil, now()) or {}
    local summary = ns.Model:Summary(now())
    local count = math.min(#rows, #self.hover.rows)
    self.hover:SetHeight(108 + count * 21)
    self.hover:ClearAllPoints()
    self.hover:SetPoint("BOTTOMLEFT", self.hud, "TOPLEFT", 0, 5)
    self.hover.title:SetText(safe(ns.db.label) .. "  ·  " .. summary.online .. " online")
    self.hover.subtitle:SetText(guildSummary(summary))
    self.hover.subtitle:SetTextColor(unpack(theme().muted))
    for _, header in ipairs(self.hover.headers) do header:SetTextColor(unpack(theme().muted)) end
    for i, row in ipairs(self.hover.rows) do
        local item = rows[i]
        row:SetShown(item ~= nil)
        if item then
            row.playerName = item.name
            row.name:SetText(safe(item.name) .. (item.status == "AFK" and " [AFK]" or item.status == "DND" and " [DND]" or ""))
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.class]
            row.name:SetTextColor(color and color.r or theme().text[1], color and color.g or theme().text[2], color and color.b or theme().text[3])
            row.level:SetText(tostring(item.level or "?"))
            row.guild:SetText(safe(item.guild))
            row.zone:SetText(safe(item.zone ~= "" and item.zone or "Unbekannt"))
        end
    end
    self.hover.footer:SetText(#rows > count and string.format("+ %d weitere im Verbundfenster · Klick auf Spieler: flüstern", #rows - count)
        or "Klick auf Spieler: flüstern · HUD-Klick: Verbundfenster")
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
        if mouseButton == "RightButton" then UI:OpenSettings() else UI:Toggle() end
    end)
    hud:RegisterEvent("UI_SCALE_CHANGED")
    hud:RegisterEvent("DISPLAY_SIZE_CHANGED")
    hud:SetScript("OnEvent", function() UI:Refresh() end)
end

local function sizeHUD(hud)
    -- Measure independently of the visible columns, so their previous widths
    -- cannot truncate the measurement after a rename or a theme/scale change.
    local measure = hud.measure
    local function width()
        if measure.GetUnboundedStringWidth then return measure:GetUnboundedStringWidth() end
        return measure:GetStringWidth()
    end
    measure:SetWidth(0)
    measure:SetWordWrap(false)
    measure:SetFont(theme().font, 14)
    measure:SetText(hud.count:GetText())
    local countWidth = math.max(52, math.ceil(width()) + 2)
    measure:SetFont(theme().font, 12)
    measure:SetText(hud.label:GetText())
    local desired = math.max(202, math.ceil(width()) + countWidth + 34)
    local parentWidth = UIParent:GetWidth()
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

local function createMain()
    local f = surface("Frame", "GuildLoomWindow", UIParent)
    UI.window = f
    f:SetSize(760, 540)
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
    f.search:SetFont(theme().font, 13)
    f.search:SetMaxLetters(80)
    f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.search:SetScript("OnTextChanged", function() UI.offset = 0 UI:RefreshRows() end)
    f.searchHint = text(searchBG, 12, "LEFT", 9, 0, 355)
    f.searchHint:SetText("Suchen: Spieler, Gilde oder Gebiet")
    f.searchHint:SetTextColor(unpack(theme().muted))
    f.filter = button(f, "Alle Gilden", 205, 413, -68, function()
        local guilds = ns.db.guilds
        UI.filterIndex = ((UI.filterIndex or 0) + 1) % (#guilds + 1)
        UI.offset = 0
        UI:RefreshRows()
    end)
    button(f, "Aktualisieren", 112, 628, -68, function() ns.Transport:RequestRefresh() end)
    local headers = { { "SPIELER", 22, 234 }, { "STUFE", 263, 49 }, { "GILDE", 322, 184 }, { "GEBIET", 512, 198 } }
    for _, h in ipairs(headers) do
        local label = text(f, 11, "TOPLEFT", h[2], -112, h[3])
        label:SetText(h[1])
    end
    f.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, f)
        row:SetPoint("TOPLEFT", 20, -134 - (i - 1) * ROW_HEIGHT)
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
            if not self.item or not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(safe(self.item.name))
            GameTooltip:AddLine(safe(self.item.guild), 1, 0.82, 0.36)
            GameTooltip:AddLine("Quelle: " .. (self.item.source == "local" and "eigener Gildenroster" or "Verbund-Reporter"), 0.7, 0.7, 0.7)
            if self.item.reporter then GameTooltip:AddLine("Reporter: " .. safe(self.item.reporter), 0.7, 0.7, 0.7) end
            GameTooltip:AddLine("Aktualisiert " .. ageLabel(self.item.age), 0.7, 0.7, 0.7)
            GameTooltip:AddLine("Klicken zum Flüstern", 0.36, 0.88, 0.74)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self)
            self.highlight:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
            if GameTooltip then GameTooltip:Hide() end
        end)
        row:SetScript("OnClick", function(self) if self.item then whisper(self.item.name) end end)
        f.rows[i] = row
    end
    f.scroll = CreateFrame("Slider", nil, f, "BackdropTemplate")
    f.scroll:SetPoint("TOPLEFT", 729, -134)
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
        UI:RefreshRows()
    end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        UI.offset = math.max(0, math.min(UI.maxOffset or 0, (UI.offset or 0) - delta * 3))
        UI:RefreshRows()
    end)
    f.empty = text(f, 13, "TOPLEFT", 24, -152, 680)
    f.empty:SetText("Noch keine Online-Daten. Verbinden und einen Reporter je Partnergilde erreichen.")
    f.page = text(f, 11, "TOPLEFT", 22, -430, 690)
    f.guildSummary = text(f, 12, "TOPLEFT", 22, -453, 713)
    f.guildSummary:SetHeight(35)
    f.guildSummary:SetWordWrap(true)
    button(f, "Verbundchat", 122, 20, -498, function() ns.Transport:OpenChat("") end)
    button(f, "Verbinden", 112, 152, -498, function() ns.Transport:Connect() end)
    button(f, "Einstellungen", 122, 274, -498, function() UI:OpenSettings() end)
    button(f, "Verbund-Zentrale", 138, 406, -498, function() if ns.SuiteUI then ns.SuiteUI:Toggle() end end)
    f.brand = text(f, 11, "TOPRIGHT", -20, -507, 180)
    f.brand:SetJustifyH("RIGHT")
    f.brand:SetText("GuildLoom " .. tostring(ns.VERSION or ""))
    f:SetScript("OnShow", function() UI:Refresh() end)
    f:Hide()
end

function UI:RefreshRows()
    if not self.window or not ns.db then return end
    local f = self.window
    local index = self.filterIndex or 0
    if index > #ns.db.guilds then index = 0 self.filterIndex = 0 end
    local guild = index > 0 and ns.db.guilds[index] or nil
    local search = f.search:GetText() or ""
    f.searchHint:SetShown(search == "")
    f.filter.label:SetText(guild and safe(guild) or "Alle Gilden")
    local rows = ns.Model:Rows(search, guild, now()) or {}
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
            row.name:SetText(safe(item.name) .. suffix)
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.class]
            row.name:SetTextColor(color and color.r or theme().text[1], color and color.g or theme().text[2], color and color.b or theme().text[3])
            row.level:SetText(tostring(item.level or "?"))
            row.guild:SetText(safe(item.guild))
            row.zone:SetText(safe(item.zone ~= "" and item.zone or "Unbekannt"))
        end
    end
    f.empty:SetShown(#rows == 0)
    f.empty:SetText(search ~= "" and "Keine Spieler für diese Suche gefunden." or "Noch keine Online-Daten. Verbinden und einen Reporter je Partnergilde erreichen.")
    f.page:SetText(#rows == 0 and "0 Spieler" or string.format("%d–%d von %d Spielern · Mausrad zum Scrollen · Klick zum Flüstern", self.offset + 1, math.min(#rows, self.offset + ROWS), #rows))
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
    if multiline then
        edit:SetWidth(width - 18)
        edit:SetHeight(height - 10)
        clip:SetScrollChild(edit)
        local measure = frame:CreateFontString(nil, "BACKGROUND")
        measure:SetFont(theme().font, 13)
        measure:SetWidth(width - 18)
        measure:SetWordWrap(true)
        measure:Hide()
        edit:SetScript("OnTextChanged", function(self)
            measure:SetFont(theme().font, 13)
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
    edit:SetFont(theme().font, 13)
    edit:SetMultiLine(multiline or false)
    edit:SetMaxLetters(multiline and 2500 or 120)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    if not multiline then edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end) end
    return edit
end

local function checkbox(parent, title, x, y)
    local check = surface("CheckButton", nil, parent)
    check:SetSize(20, 20)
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
    c:SetSize(640, 760)
    scroll:SetScrollChild(c)
    panel.scroll, panel.content = scroll, c
    local title = text(c, 22, "TOPLEFT", 18, -16, 590)
    title:SetText("GuildLoom")
    local intro = text(c, 12, "TOPLEFT", 18, -48, 590)
    intro:SetWordWrap(true)
    intro:SetText("Dein lokaler Anzeigename (max. 48 Bytes) ist unabhängig von der Verbindung. Verbundkennung, Channel und Gildenliste müssen in allen Gilden übereinstimmen.")
    intro:SetHeight(36)
    panel.fields = {}
    local fields = panel.fields
    fields.label = input(c, "Name der Gildenallianz", 18, -96, 290, 28)
    fields.label:SetMaxLetters(48)
    fields.network = input(c, "Verbundkennung (z. B. stories-zdf)", 326, -96, 290, 28)
    fields.channel = input(c, "Gemeinsamer WoW-Channel", 18, -158, 598, 28)
    fields.guilds = input(c, "Gilden – ein Name pro Zeile", 18, -220, 290, 78, true)
    fields.contacts = input(c, "Kontaktspieler – Name-Realm pro Zeile", 326, -220, 290, 78, true)
    local hint = text(c, 11, "TOPLEFT", 18, -326, 598)
    hint:SetWordWrap(true)
    hint:SetText("Kontakte helfen, wenn die automatische Erkennung ausbleibt. Ein erreichbarer Addon-Nutzer pro Partnergilde genügt als Ansprechpartner. Gildenangaben fremder Clients sind nicht authentifiziert.")
    hint:SetHeight(45)
    fields.style = button(c, "Stil: Modern", 190, 18, -385, function(self)
        panel.pendingStyle = panel.pendingStyle == "classic" and "modern" or "classic"
        self.label:SetText(panel.pendingStyle == "classic" and "Stil: Classic" or "Stil: Modern")
    end)
    fields.scale = input(c, "HUD-Skalierung (0.60–2.00)", 326, -367, 290, 28)
    fields.hud = checkbox(c, "HUD anzeigen", 18, -437)
    fields.locked = checkbox(c, "HUD-Position sperren", 326, -437)
    fields.shareRoster = checkbox(c, "Online-Roster meiner Gilde teilen", 18, -475)
    fields.hudDock = checkbox(c, "HUD neben der Minimap", 326, -475)
    fields.officerSound = checkbox(c, "„Achtung!“ bei Offiziers-Login", 18, -513)
    fields.officerPreview = button(c, "Anhören", 112, 326, -510, function()
        local ok, message
        if ns.OfficerAlerts and ns.OfficerAlerts.Preview then
            ok, message = ns.OfficerAlerts:Preview()
        else
            message = "Sprachhinweis ist noch nicht verfügbar."
        end
        panel.error:SetText(safe(message or (ok and "„Achtung!“ wird abgespielt." or "Sprachhinweis konnte nicht abgespielt werden.")))
        panel.error:SetTextColor(unpack(ok and theme().accent or { 1, 0.35, 0.3 }))
    end)
    local soundHint = text(c, 11, "TOPLEFT", 18, -546, 598)
    soundHint:SetWordWrap(true)
    soundHint:SetText("Für die Gildenleitung und Offiziere im Verbund. „Anhören“ funktioniert auch bei deaktiviertem Hinweis.")
    soundHint:SetHeight(30)
    local explanation = text(c, 11, "TOPLEFT", 18, -588, 598)
    explanation:SetWordWrap(true)
    explanation:SetText("Teilen meldet Namen, Stufe, Klasse, Gebiet, Status und Offiziersmarkierung an die Allianz. Bewerbungen, Entscheidungen und Buchungen sind für andere Mitglieder sichtbar. /g bleibt in deiner Gilde.")
    explanation:SetHeight(48)
    panel.error = text(c, 12, "TOPLEFT", 18, -648, 598)
    panel.error:SetWordWrap(true)
    panel.error:SetHeight(40)
    button(c, "Speichern", 194, 18, -698, function()
        local candidate = copyConfig(ns.db)
        candidate.label = fields.label:GetText()
        candidate.network = fields.network:GetText()
        candidate.channel = fields.channel:GetText()
        candidate.guilds = lines(fields.guilds:GetText())
        candidate.contacts = lines(fields.contacts:GetText())
        candidate.style = panel.pendingStyle
        local scaleText = (fields.scale:GetText() or ""):gsub(",", ".")
        candidate.scale = tonumber(scaleText)
        candidate.hud = fields.hud:GetChecked() and true or false
        candidate.locked = fields.locked:GetChecked() and true or false
        candidate.shareRoster = fields.shareRoster:GetChecked() and true or false
        candidate.officerSound = fields.officerSound:GetChecked() and true or false
        candidate.hudAnchor = fields.hudDock:GetChecked() and "minimap" or "free"
        local applied, connectionChanged = ns:ApplyConfig(candidate)
        if not applied then
            panel.error:SetText(safe(connectionChanged or "Einstellungen konnten nicht gespeichert werden."))
            panel.error:SetTextColor(1, 0.35, 0.3)
            return
        end
        panel.error:SetText(connectionChanged and "Gespeichert. Verbundverbindung wird aktualisiert."
            or "Gespeichert. Lokale Anzeige aktualisiert.")
        panel.error:SetTextColor(unpack(theme().accent))
    end)
    button(c, "HUD zurücksetzen", 166, 224, -698, function()
        ns.db.position = { point = "CENTER", relativePoint = "CENTER", x = 0, y = -180 }
        ns.db.hudAnchor = "minimap"
        UI:Refresh()
        panel.error:SetText("HUD-Position zurückgesetzt.")
    end)
    button(c, "Verbundfenster", 166, 402, -698, function() UI:Toggle() end)
    panel:SetScript("OnShow", function()
        if not ns.db then return end
        fields.label:SetText(ns.db.label)
        fields.network:SetText(ns.db.network)
        fields.channel:SetText(ns.db.channel)
        fields.guilds:SetText(table.concat(ns.db.guilds, "\n"))
        fields.contacts:SetText(table.concat(ns.db.contacts or {}, "\n"))
        fields.scale:SetText(string.format("%.2f", ns.db.scale))
        fields.hud:SetChecked(ns.db.hud)
        fields.locked:SetChecked(ns.db.locked)
        fields.shareRoster:SetChecked(ns.db.shareRoster)
        fields.officerSound:SetChecked(ns.db.officerSound ~= false)
        fields.hudDock:SetChecked(ns.db.hudAnchor=="minimap")
        panel.pendingStyle = ns.db.style
        fields.style.label:SetText(ns.db.style == "classic" and "Stil: Classic" or "Stil: Modern")
        panel.error:SetText("")
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, "GuildLoom")
        Settings.RegisterAddOnCategory(category)
        UI.category = category
    else
        local fallback = surface("Frame", "GuildLoomSettingsWindow", UIParent)
        fallback:SetSize(710, 710)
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
    local p = theme()
    for _, item in ipairs(self.fonts or {}) do
        item.object:SetFont(p.font, item.size)
        item.object:SetTextColor(unpack(p.text))
    end
    self.hud:SetScale(ns.db.scale or 1)
    for _, frame in ipairs(self.surfaces or {}) do backdrop(frame) end
    self.window.search:SetFont(p.font, 13)
    for _, field in pairs(self.settings.fields) do
        if field.GetObjectType and field:GetObjectType() == "EditBox" then field:SetFont(p.font, 13) end
    end
    self.window.scroll:GetThumbTexture():SetVertexColor(unpack(p.accent))
    if not self.hud.moving then
        local pos = ns.db.position or ns.DEFAULTS.position
        self.hud:ClearAllPoints()
        if ns.db.hudAnchor=="minimap" and Minimap then self.hud:SetPoint("BOTTOMRIGHT",Minimap,"BOTTOMLEFT",-36,0)
        else self.hud:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or -180) end
    end
    self.hud:SetShown(ns.db.hud ~= false)
    if ns.db.hud == false and self.hover then self.hover:Hide() end
    local summary = ns.Model:Summary(now())
    self.hud.label:SetText(safe(ns.db.label))
    self.hud.count:SetText(tostring(summary.online) .. " ●")
    sizeHUD(self.hud)
    self.hud.count:SetTextColor(unpack(summary.fresh == summary.total and p.accent or p.muted))
    self.window.title:SetText(safe(ns.db.label) .. "  ·  " .. tostring(summary.online) .. " online")
    self.window.title:SetTextColor(unpack(p.accent))
    self.window.caption:SetText(safe(ns:Status()))
    self.window.caption:SetTextColor(unpack(p.muted))
    self.window.guildSummary:SetText(guildSummary(summary) .. (summary.fresh < summary.total and "\n? = keine aktuelle Meldung; die Online-Liste ist unvollständig." or ""))
    self.window.guildSummary:SetTextColor(unpack(p.muted))
    self.window.brand:SetTextColor(unpack(p.muted))
    self.window.searchHint:SetTextColor(unpack(p.muted))
    self:RefreshRows()
    if self.hover and self.hover:IsShown() then self:ShowHover() end
end

function UI:Toggle()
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
