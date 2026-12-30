local ADDON, ns = ...
ns.VERSION = "0.3.0"
ns.PREFIX = "GLM1"
ns.TARGET_BUILD = 71619
ns.DEFAULTS = {
    schema = 1, network = "stories-zdf",
    label = "G‘schichten aus dem Fernsehgarten", labelVersion = 2,
    channel = "GuildLoomStoriesZDF", guilds = { "stories", "ZDF Fernsehgarten" },
    contacts = {}, style = "modern", locked = true, scale = 1, hud = true,
    shareRoster = true, officerSound = true, hudAnchor = "minimap",
    position = { point = "CENTER", relativePoint = "CENTER", x = 0, y = -180 },
}

local function trim(value)
    return type(value) == "string" and value:match("^%s*(.-)%s*$") or ""
end
ns.Trim = trim
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end
ns.Copy = copy
local points = { TOPLEFT=true, TOP=true, TOPRIGHT=true, LEFT=true, CENTER=true,
    RIGHT=true, BOTTOMLEFT=true, BOTTOM=true, BOTTOMRIGHT=true }
local function clean(value, max)
    return type(value) == "string" and #value > 0 and #value <= max
        and not value:find("[%c|]")
end
function ns:SafeText(value)
    return tostring(value or ""):gsub("[%c]", " "):gsub("|", "||")
end
function ns:CanonicalName(value)
    value = trim(value)
    if not clean(value, 96) then return nil end
    local name, realm = value:match("^(.+)%-(.+)$")
    if not name then
        name = value
        realm = GetNormalizedRealmName and GetNormalizedRealmName()
            or (GetRealmName and GetRealmName()) or "UnknownRealm"
    end
    realm = trim(realm):gsub("%s", "")
    if name == "" or realm == "" then return nil end
    return name .. "-" .. realm
end
function ns:IsMemberGuild(guild)
    if type(guild) ~= "string" or not self.db then return false end
    for _, allowed in ipairs(self.db.guilds) do
        if trim(guild):lower() == allowed:lower() then return true end
    end
    return false
end
function ns:GuildName(guild)
    if type(guild) ~= "string" or not self.db then return nil end
    for _, allowed in ipairs(self.db.guilds) do
        if trim(guild):lower() == allowed:lower() then return allowed end
    end
end
function ns:ValidateConfig(candidate)
    if type(candidate) ~= "table" then return nil, "Ungültige Einstellungen." end
    local c = copy(candidate)
    c.network, c.label, c.channel = trim(c.network), trim(c.label), trim(c.channel)
    if not c.network:match("^[a-zA-Z0-9_-]+$") or #c.network > 32 then
        return nil, "Verbund-ID: 1–32 Buchstaben, Ziffern, _ oder -."
    end
    if not clean(c.label, 48) then return nil, "Name der Gildenallianz: 1–48 Bytes ohne Steuerzeichen oder |." end
    if not c.channel:match("^[a-zA-Z][a-zA-Z0-9]+$") or #c.channel > 31 then
        return nil, "Channel: 2–31 Buchstaben/Ziffern, mit Buchstaben beginnen."
    end
    if type(c.guilds) ~= "table" or #c.guilds < 1 or #c.guilds > 32 then
        return nil, "Bitte 1–32 Gilden angeben."
    end
    local seen = {}
    for i, guild in ipairs(c.guilds) do
        guild = trim(guild)
        if not clean(guild, 64) then return nil, "Ungültiger Gildenname (maximal 64 Bytes)." end
        if seen[guild:lower()] then return nil, "Gilde doppelt eingetragen: " .. guild end
        seen[guild:lower()], c.guilds[i] = true, guild
    end
    if type(c.contacts) ~= "table" or #c.contacts > 16 then return nil, "Maximal 16 Kontaktspieler." end
    seen = {}
    local contacts = {}
    for _, contact in ipairs(c.contacts) do
        local full = self:CanonicalName(contact)
        if not full then return nil, "Ungültiger Kontaktspieler." end
        if not seen[full:lower()] then
            contacts[#contacts+1], seen[full:lower()] = full, true
        end
    end
    c.contacts = contacts
    if c.style ~= "modern" and c.style ~= "classic" then return nil, "Stil muss modern oder classic sein." end
    c.hudAnchor=c.hudAnchor or "minimap"
    if c.hudAnchor~="minimap" and c.hudAnchor~="free" then return nil,"Ungültiger HUD-Anker." end
    c.scale = tonumber(c.scale)
    if not c.scale or c.scale ~= c.scale or c.scale < 0.6 or c.scale > 2 then
        return nil, "HUD-Skalierung: 0.6 bis 2.0."
    end
    for _, k in ipairs({ "locked", "hud", "shareRoster", "officerSound" }) do
        if type(c[k]) ~= "boolean" then return nil, "Ungültige Option: " .. k end
    end
    local p = c.position
    if type(p) ~= "table" or not points[p.point] or not points[p.relativePoint]
        or type(p.x) ~= "number" or type(p.y) ~= "number"
        or p.x ~= p.x or p.y ~= p.y or math.abs(p.x) > 10000 or math.abs(p.y) > 10000 then
        return nil, "Ungültige HUD-Position."
    end
    c.position = { point=p.point, relativePoint=p.relativePoint, x=p.x, y=p.y }
    c.schema = 1
    c.labelVersion = self.DEFAULTS.labelVersion
    return c
end
function ns:Print(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff69d8c6GuildLoom|r " .. self:SafeText(text)) end
end
function ns:Changed()
    if self.UI and self.UI.Refresh then self.UI:Refresh() end
    if self.SuiteUI and self.SuiteUI.window then self.SuiteUI:Refresh() end
end
function ns:Status()
    return self.Transport and self.Transport:Status() or "Wird gestartet"
end
function ns:ApplyConfig(candidate)
    local checked, err = self:ValidateConfig(candidate)
    if not checked then return nil, err end
    local old = self.db
    self.db = checked
    GuildLoomDB = checked
    local connectionChanged=not old or old.network~=checked.network or old.channel~=checked.channel or old.shareRoster~=checked.shareRoster
        or table.concat(old.guilds,"\031")~=table.concat(checked.guilds,"\031") or table.concat(old.contacts,"\031")~=table.concat(checked.contacts,"\031")
    if connectionChanged then
        if self.Model then self.Model:Reset() end
        if self.Transport then self.Transport:Reconfigure(old) end
        if self.Features then self.Features:Reconfigure() end
        if self.Activities then self.Activities:Reconfigure(old) end
        if self.Services then self.Services:Reconfigure() end
    end
    self:Changed()
    return true, connectionChanged
end

local function isStartAlliance(config)
    local preset = ns.DEFAULTS
    if config.network ~= preset.network or config.channel:lower() ~= preset.channel:lower()
        or #config.guilds ~= #preset.guilds then return false end
    -- Validation has already ruled out duplicate names. Guild order is cosmetic.
    local guilds = {}
    for _, guild in ipairs(config.guilds) do guilds[guild:lower()] = true end
    for _, guild in ipairs(preset.guilds) do
        if not guilds[guild:lower()] then return false end
    end
    return true
end

function ns:Initialize()
    local saved = type(GuildLoomDB) == "table" and GuildLoomDB or {}
    if saved.schema~=nil and (type(saved.schema)~="number" or saved.schema~=saved.schema or saved.schema~=math.floor(saved.schema) or saved.schema<1) then
        GuildLoomRecovery=copy(saved)
        self:Print("Ungültige Einstellungs-Version gesichert; Standardwerte werden geladen.")
        saved={}
    end
    if saved.schema and saved.schema > self.DEFAULTS.schema then
        self:Print("Neuere Einstellungs-Version erkannt. Bitte GuildLoom aktualisieren; gespeicherte Daten bleiben erhalten.")
        return false
    end
    local merged = copy(self.DEFAULTS)
    for k in pairs(self.DEFAULTS) do if saved[k] ~= nil then merged[k] = copy(saved[k]) end end
    if saved.position and not saved.hudAnchor then merged.hudAnchor="free" end
    local checked, err = self:ValidateConfig(merged)
    if not checked then
        -- Preserve the original table for recovery instead of silently destroying it.
        GuildLoomRecovery = copy(saved)
        checked = copy(self.DEFAULTS)
        self:Print("Einstellungen repariert: " .. err .. " Sicherung: GuildLoomRecovery.")
    elseif saved.labelVersion == nil and (saved.label == nil or checked.label == "Gildenbund") then
        -- Migrate the former placeholder once. A later explicit "Gildenbund" must stick.
        checked.label = isStartAlliance(checked) and self.DEFAULTS.label or "Gildenbund"
    elseif saved.labelVersion == 1 and checked.label == "Gschichten aus dem Fernsehgarten"
        and isStartAlliance(checked) then
        checked.label = self.DEFAULTS.label
    end
    self.db, GuildLoomDB = checked, checked
    return true
end
