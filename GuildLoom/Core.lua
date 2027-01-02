local ADDON, ns = ...
local L = ns.L
ns.VERSION = "1.22.1"
ns.PREFIX = "GLM4"
ns.TARGET_BUILD = 71619
-- Version 0.4 uses this literal to identify generated recipe batches on the
-- wire and in saved records. Changing it would duplicate old listings.
ns.RECIPE_PREFIX = "Rezepte · "
ns.DEFAULTS = {
    schema = 1, network = "unconfigured",
    label = L["Guild Network"], labelVersion = 2,
    channel = "GuildLoomSetup", guilds = { L["Guild"] },
    contacts = {}, style = "modern", theme = "horizon", locked = true, scale = 1, hud = true,
    shareRoster = true, hudAnchor = "minimap", sharing = {}, chatTab = 0, chatTabName = "", chatCopies = {}, chatEmoji = true, officerSound = true,
    compactChat = true, chatLabel = "", displayNameOnly = false, showChatRanks = false, compactHUD = true, fadeHUD = true, loginAnimations = true,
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
    -- Discard gsub's match count. As the last argument to GameTooltip:SetText
    -- it would otherwise be interpreted as the start of an RGB color.
    return (tostring(value or ""):gsub("[%c]", " "):gsub("|", "||"))
end
-- Forever uses region-wide character names. Realm strings can remain empty
-- for the whole login, and the second UnitName return is a surname.
local function protected(value) return issecretvalue and issecretvalue(value) end
local function textValue(value)
    if not protected(value) and type(value)=="string" and value~="" then return value end
end
local regions={"US","KR","EU","TW","CN"}
local regionalKey
function ns:RegionalNames()
    if regionalKey then return true end
    if RegionalUniqueNamesEnabled then return RegionalUniqueNamesEnabled()==true end
    return C_GameRules~=nil and GetNormalizedRealmName~=nil and GetNormalizedRealmName()==""
end
function ns:RealmKey()
    if regionalKey then return regionalKey end
    if not self:RegionalNames() then
        local realm=textValue(GetNormalizedRealmName and GetNormalizedRealmName())
            or textValue(GetRealmName and GetRealmName())
        if realm then return (realm:gsub("%s","")) end
        return
    end
    local region=regions[GetCurrentRegion and GetCurrentRegion()]
        or textValue(GetCurrentRegionName and GetCurrentRegionName())
    local rules=Enum and Enum.GameRule
    local enabled=C_GameRules and C_GameRules.IsGameRuleActive
    if not region or not rules or not enabled or not rules.HardcoreRuleset
        or not rules.RPRuleset or not rules.PvPRuleset then return end
    local hc,rp,pvp=enabled(rules.HardcoreRuleset),enabled(rules.RPRuleset),enabled(rules.PvPRuleset)
    if type(hc)~="boolean" or type(rp)~="boolean" or type(pvp)~="boolean" then return end
    local mode=hc and "HC" or (rp and "RP-" or "")..(pvp and "PVP" or "PVE")
    -- A storage namespace only. Never append this token to whisper targets.
    regionalKey="Forever-"..region:upper().."-"..mode
    return regionalKey
end
function ns:CanonicalName(value)
    if protected(value) then return nil end
    value = trim(value)
    if not clean(value, 96) then return nil end
    if self:RegionalNames() then
        -- Some chat and roster events still attach a hidden realm suffix.
        local full=trim(value:match("^([^-]+)") or "")
        return full~="" and full or nil
    end
    local name, realm = value:match("^(.+)%-(.+)$")
    if not name then
        name = value
        realm = self:RealmKey()
    end
    realm = trim(realm):gsub("%s", "")
    if name == "" or realm == "" then return nil end
    return name .. "-" .. realm
end
function ns:PlayerName()
    local regional=self:RegionalNames()
    if regional and GetUnitName then
        local full=textValue(GetUnitName("player"))
        if full and full:find(" ",1,true) then return self:CanonicalName(full) end
    end
    local name,second
    if UnitFullName then name,second=UnitFullName("player") end
    if protected(name) or protected(second) then return end
    if not textValue(name) and UnitName then name,second=UnitName("player") end
    if not textValue(name) or protected(second) then return end
    if textValue(second) then
        if not regional then name=name.."-"..second
        elseif not name:find(" ",1,true) then name=name.." "..second end
    end
    return self:CanonicalName(name)
end
-- A click on a character invites that character, including players who
-- do not run GuildLoom. Event and request eligibility is checked by the
-- organizer's workflow before it calls this same native action.
function ns:InviteToParty(name)
    local full=self:CanonicalName(name)
    local me=self:PlayerName()
    if full and me and full:lower()==me:lower() then return nil,L["You cannot invite yourself."] end
    if not full or (InCombatLockdown and InCombatLockdown()) then
        return nil,L["To invite someone, leave combat and check your group permissions and the character name."]
    end
    local invite=C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
    if not invite then return nil,L["WoW group invitations are unavailable."] end
    local ok,result=pcall(invite,full)
    if not ok or protected(result) or result==false then return nil,L["WoW rejected the group invitation."] end
    return true
end
function ns:IsMemberGuild(guild)
    return self:GuildName(guild)~=nil
end
function ns:GuildName(guild)
    if type(guild) ~= "string" or not self.db then return nil end
    local key = trim(guild):lower()
    for _, allowed in ipairs(self.db.guilds) do
        if key == allowed:lower() then return allowed end
    end
end

ns.Categories = {
    {"roster",L["Online roster"]}, {"zone",L["Zone"]}, {"notices",L["Notice board"]},
    {"events",L["Events and sign-ups"]}, {"groups",L["Group finder and requests"]},
    {"craft",L["Professions and recipes"]}, {"polls",L["Polls and votes"]},
    {"pvp",L["Optional map pins and calls for help"]}, {"other",L["Offices, games and feedback"]},
    {"loot",L["Loot history and BiS lists"]},
}
local categories = {}
for _, item in ipairs(ns.Categories) do categories[item[1]] = true end
-- Unclassified kinds are local. Never infer visibility from an officer title.
local recordCategories = { LOOT="loot", NOTICE="notices", EVENT="events", RSVP="events", GROUP="groups",
    REQUEST="groups", CRAFT="craft", POLL="polls", VOTE="polls", OFFICE="other", GAME="other", HELP="pvp" }
function ns:RecordCategory(kind) return recordCategories[kind] end
function ns:Allows(guild, category, direction)
    if not self.db or not self.db.shareRoster or not categories[category]
        or (direction ~= "send" and direction ~= "receive") then return false end
    local name = self:GuildName(guild)
    if not name then return false end
    local rules = self.db.sharing and self.db.sharing[name:lower()]
    local options = rules and rules[direction]
    return not options or (options[category] ~= false and (category ~= "pvp" or options.zone ~= false))
end
function ns:SharingLabel(kind)
    local category, names = self:RecordCategory(kind), {}
    for _, guild in ipairs(self.db.guilds) do
        if self:Allows(guild, category, "send") then names[#names+1] = guild end
    end
    if #names == 0 then return L["Local only"] end
    if #names == #self.db.guilds then return L["Shared with the entire network"] end
    if #names > 2 then return string.format(L["Shared with %d guilds · See network options for details"],#names) end
    return string.format(L["Shared with %s"],table.concat(names, ", "))
end
local function sharingKey(c)
    local denied = {}
    for _, name in ipairs(c.guilds) do
        local rule = c.sharing and c.sharing[name:lower()]
        for _, dir in ipairs({"send","receive"}) do
            for _, item in ipairs(ns.Categories) do
                if rule and rule[dir] and rule[dir][item[1]] == false then
                    denied[#denied+1] = name:lower() .. "\031" .. dir .. item[1]
                end
            end
        end
    end
    return table.concat(denied, "\030")
end
-- The label is local display text, never an address or a format string.
function ns:ChatLabel(value)
    -- WoW interprets a colon between numbers as a community link.
    if type(value)~="string" or #value>64 or value:find("[%c|%%:%[%]]") then return end
    value=trim(value)
    local _,length=value:gsub("[^\128-\191]","")
    if length<=16 then return value end
end
function ns:ValidateConfig(candidate)
    if type(candidate) ~= "table" then return nil, L["Invalid settings."] end
    local c = copy(candidate)
    c.network, c.label, c.channel = trim(c.network), trim(c.label), trim(c.channel)
    if not c.network:match("^[a-zA-Z0-9_-]+$") or #c.network > 32 then
        return nil, L["Use 1–32 letters, numbers, underscores or hyphens for the network ID."]
    end
    if not clean(c.label, 48) then return nil, L["The network name must be 1–48 bytes long and cannot contain control characters or |."] end
    if not c.channel:match("^[a-zA-Z][a-zA-Z0-9]+$") or #c.channel > 31 then
        return nil, L["The channel name must start with a letter and contain 2–31 letters or numbers."]
    end
    if type(c.guilds) ~= "table" or #c.guilds < 1 or #c.guilds > 32 then
        return nil, L["Enter 1–32 guilds."]
    end
    local seen = {}
    for i, guild in ipairs(c.guilds) do
        guild = trim(guild)
        if not clean(guild, 64) then return nil, L["Invalid guild name. Use up to 64 bytes."] end
        if seen[guild:lower()] then return nil, string.format(L["Duplicate guild: %s"],guild) end
        seen[guild:lower()], c.guilds[i] = true, guild
    end
    if type(c.contacts) ~= "table" or #c.contacts > 16 then return nil, L["You can add up to 16 contacts."] end
    if type(c.sharing) ~= "table" then return nil, L["Invalid sharing settings."] end
    local sharing = {}
    for key, rule in pairs(c.sharing) do
        if type(key) ~= "string" or type(rule) ~= "table" then return nil, L["Invalid sharing rule."] end
        key = key:lower()
        if seen[key] then
            local cleanRule = {send={}, receive={}}
            for dir, options in pairs(rule) do
                if not cleanRule[dir] or type(options) ~= "table" then return nil, L["Invalid direction."] end
                for category, yes in pairs(options) do
                    if not categories[category] or type(yes) ~= "boolean" then return nil, L["Invalid sharing rule."] end
                    if not yes then cleanRule[dir][category] = false end
                end
            end
            sharing[key] = cleanRule
        end
    end
    c.sharing = sharing
    if type(c.chatTab) ~= "number" or c.chatTab ~= math.floor(c.chatTab) or c.chatTab < 0 or c.chatTab > 50 then
        return nil, L["Invalid chat window."]
    end
    if c.chatTab==0 or not clean(c.chatTabName,128) then c.chatTabName="" end
    local copies={}
    if type(c.chatCopies)=="table" then
        for id,title in pairs(c.chatCopies) do
            if type(id)=="number" and id>=1 and id<=50 and id==math.floor(id) and clean(title,128) then
                copies[id]=title
            end
        end
    end
    c.chatCopies=copies
    if c.compactChat==nil then c.compactChat=true end
    if c.displayNameOnly==nil then c.displayNameOnly=false end
    if c.showChatRanks==nil then c.showChatRanks=false end
    if c.chatLabel==nil then c.chatLabel="" end
    c.chatLabel=self:ChatLabel(c.chatLabel)
    if not c.chatLabel then return nil,L["Use up to 16 characters for the chat label. Avoid brackets, colons, percent signs and vertical bars."] end
    seen = {}
    local contacts = {}
    for _, contact in ipairs(c.contacts) do
        local full = self:CanonicalName(contact)
        if not full then return nil, L["Invalid contact."] end
        if not seen[full:lower()] then
            contacts[#contacts+1], seen[full:lower()] = full, true
        end
    end
    c.contacts = contacts
    if c.style ~= "modern" and c.style ~= "classic" then return nil, L["Choose the Modern or Classic style."] end
    -- Bad or missing cosmetic preferences must never discard a working profile.
    if c.theme~="obsidian" and c.theme~="ember" then c.theme=self.DEFAULTS.theme end
    c.hudAnchor=c.hudAnchor or "minimap"
    if c.hudAnchor~="minimap" and c.hudAnchor~="free" then return nil,L["Invalid HUD anchor."] end
    c.scale = tonumber(c.scale)
    if not c.scale or c.scale ~= c.scale or c.scale < 0.6 or c.scale > 2 then
        return nil, L["Set the HUD scale between 0.6 and 2.0."]
    end
    if c.compactHUD==nil then c.compactHUD=self.DEFAULTS.compactHUD end
    if c.fadeHUD==nil then c.fadeHUD=self.DEFAULTS.fadeHUD end
    if c.loginAnimations==nil then c.loginAnimations=self.DEFAULTS.loginAnimations end
    for _, k in ipairs({ "locked", "hud", "compactHUD", "fadeHUD", "loginAnimations", "shareRoster", "chatEmoji", "compactChat", "displayNameOnly", "showChatRanks", "officerSound" }) do
        if type(c[k]) ~= "boolean" then return nil, string.format(L["Invalid option: %s"],k) end
    end
    local p = c.position
    if type(p) ~= "table" or not points[p.point] or not points[p.relativePoint]
        or type(p.x) ~= "number" or type(p.y) ~= "number"
        or p.x ~= p.x or p.y ~= p.y or math.abs(p.x) > 10000 or math.abs(p.y) > 10000 then
        return nil, L["Invalid HUD position."]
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
    self.refreshPending=nil
    if self.UI and self.UI.Refresh then self.UI:Refresh() end
    if self.SuiteUI and self.SuiteUI.window then self.SuiteUI:Refresh() end
    if self.NetworkUI then self.NetworkUI:Refresh() end
    if self.RankUI and self.RankUI.window then self.RankUI:Refresh() end
    local loot=self.LootUI
    if loot and loot.window and loot.window:IsShown() then loot:Refresh() end
    local standings=self.ChessStandingsUI
    if standings and standings.window and standings.window:IsShown() then standings:Refresh() end
end
-- A burst of remote records should cost one redraw. Local actions and
-- permission changes still redraw immediately and consume any pending work.
function ns:DataChanged()
    if not C_Timer or not C_Timer.After then return self:Changed() end
    if self.refreshPending then return end
    local function flush()
        if self.refreshPending==flush then self:Changed() end
    end
    self.refreshPending=flush
    C_Timer.After(0.1,flush)
end
function ns:Status()
    return self.Transport and self.Transport:Status() or L["Starting"]
end
function ns:ApplyConfig(candidate)
    local checked, err = self:ValidateConfig(candidate)
    if not checked then return nil, err end
    if not self.Access:Matches(checked) then return nil,L["Use Access to switch networks."] end
    self.Access.account.label=checked.label
    self.Access:SavePreferences(checked)
    local old = self.db
    self.db = checked
    GuildLoomDB = checked
    if self.ChatStyle and old and (old.compactChat~=checked.compactChat or old.chatLabel~=checked.chatLabel
        or old.style~=checked.style or old.label~=checked.label) then self.ChatStyle:RefreshEditor() end
    local connectionChanged=not old or old.network~=checked.network or old.channel~=checked.channel or old.shareRoster~=checked.shareRoster
        or sharingKey(old)~=sharingKey(checked)
        or table.concat(old.guilds,"\031")~=table.concat(checked.guilds,"\031") or table.concat(old.contacts,"\031")~=table.concat(checked.contacts,"\031")
    if self.Network and old and (old.chatTab~=checked.chatTab or old.chatTabName~=checked.chatTabName or old.channel~=checked.channel) then
        self.Network:SwitchTab(old)
    end
    if connectionChanged then
        if self.LootSync then self.LootSync:Start() end
        if self.Rolls and self.Rolls.enabled then self.Rolls:HistoryChanged() end
        if self.Model then self.Model:Reset() end
        if self.Transport then self.Transport:Reconfigure(old) end
        if self.Features then self.Features:Reconfigure() end
        if self.Activities then self.Activities:Reconfigure(old) end
        if self.Services then self.Services:Reconfigure() end
        if self.Network then self.Network:Reset() end
    end
    if self.ChatUI then self.ChatUI.peopleDirty,self.ChatUI.dirty=true,true end
    self:Changed()
    return true, connectionChanged
end

-- Recognize the original public profile only for SavedVariables migration.
-- Private GL4 credentials supply their own network, guilds and channel.
local preset = {network="stories-zdf",channel="GuildLoomStoriesZDF",guilds={"stories","ZDF Fernsehgarten"}}
ns.LEGACY_LABEL = "G‘schichten aus dem Fernsehgarten"
local previousLabel = "Gschichten aus dem Fernsehgarten"
local function isStartNetwork(config)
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
    self.recoveredSettings=nil
    local damaged = GuildLoomDB ~= nil and type(GuildLoomDB) ~= "table" and GuildLoomDB ~= false
    local saved = type(GuildLoomDB) == "table" and GuildLoomDB or {}
    if saved.schema~=nil and (type(saved.schema)~="number" or saved.schema~=saved.schema or saved.schema~=math.floor(saved.schema) or saved.schema<1) then
        GuildLoomRecovery=copy(saved)
        self.recoveredSettings=true
        self:Print(L["GuildLoom backed up the invalid settings and will load the defaults."])
        saved={shareRoster=false}
    end
    if saved.schema and saved.schema > self.DEFAULTS.schema then
        self:Print(L["Your settings require a newer version of GuildLoom. Update the addon to use them. Your saved data is intact."])
        return false
    end
    local merged = copy(self.DEFAULTS)
    if saved.network==preset.network or saved.channel==preset.channel
        or (saved.labelVersion==1 and saved.label==previousLabel and not saved.network and not saved.channel) then
        for key,value in pairs(preset) do merged[key]=copy(value) end
    elseif not saved.guilds and GetGuildInfo then
        -- WoW may not have supplied a guild yet at ADDON_LOADED. The
        -- creation form reads it again when the player opens setup.
        local ok,guild=pcall(GetGuildInfo,"player")
        if ok and not protected(guild) and clean(trim(guild),64) then merged.guilds={trim(guild)} end
    end
    if damaged then
        GuildLoomRecovery=GuildLoomDB
        self.recoveredSettings=true
        merged.shareRoster=false
        self:Print(L["Your settings are damaged. Review them before turning sharing back on."])
    end
    for k in pairs(self.DEFAULTS) do if saved[k] ~= nil then merged[k] = copy(saved[k]) end end
    if saved.position and not saved.hudAnchor then merged.hudAnchor="free" end
    local checked, err = self:ValidateConfig(merged)
    if not checked then
        -- Preserve the original table for recovery instead of silently destroying it.
        GuildLoomRecovery = copy(saved)
        self.recoveredSettings=true
        checked = copy(self.DEFAULTS)
        checked.shareRoster = false
        self:Print(string.format(L["GuildLoom repaired your settings. %s A backup is saved in GuildLoomRecovery."],err))
    elseif saved.labelVersion == nil and (saved.label == nil or checked.label == "Gildenbund") then
        -- Migrate the former placeholder once. A later explicit "Gildenbund" must stick.
        checked.label = isStartNetwork(checked) and self.LEGACY_LABEL or saved.label or self.DEFAULTS.label
    elseif saved.labelVersion == 1 and checked.label == previousLabel
        and isStartNetwork(checked) then
        checked.label = self.LEGACY_LABEL
    end
    self.db, GuildLoomDB = checked, checked
    return true
end
