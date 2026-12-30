local ADDON, ns = ...
local frame = CreateFrame("Frame")
local initialized, started = false, false
local events = { "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "GUILD_ROSTER_UPDATE",
    "PLAYER_GUILD_UPDATE", "CHAT_MSG_ADDON", "CHAT_MSG_CHANNEL", "CHAT_MSG_CHANNEL_NOTICE",
    "CHANNEL_ROSTER_UPDATE", "CHANNEL_COUNT_UPDATE", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
    "PLAYER_LEVEL_UP", "PLAYER_FLAGS_CHANGED", "PLAYER_REGEN_ENABLED" }
local function start()
    if started or not initialized then return end
    started = true
    ns.UI:Create()
    ns.Transport:Start()
    local _, build, _, interface = GetBuildInfo()
    if tonumber(interface) ~= 16001 then
        ns:Print("Entwickelt für Forever Interface 16001; dieser Client meldet " .. tostring(interface) .. ".")
    elseif tonumber(build) ~= ns.TARGET_BUILD then
        ns:Print("Forever Build " .. tostring(build) .. "; Zielbuild ist 71619. Bitte die Client-Abnahme prüfen.")
    end
end
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent",function(_,event,...)
    if event == "ADDON_LOADED" then
        if (...) ~= ADDON then return end
        initialized = ns:Initialize()
        if not initialized then return end
        for _, name in ipairs(events) do frame:RegisterEvent(name) end
        if IsLoggedIn and IsLoggedIn() then start() end
    elseif initialized then
        if event == "PLAYER_LOGIN" then start() end
        if started then ns.Transport:OnEvent(event,...) end
    end
end)
local function ready()
    if not started then ns:Print("Wird gestartet. Bitte nach dem Login erneut versuchen."); return false end
    return true
end
BINDING_HEADER_GUILDLOOM = "GuildLoom"
BINDING_NAME_GUILDLOOM_TOGGLE = "GuildLoom-Hauptfenster öffnen / schließen"
function GuildLoom_ToggleMain()
    if ready() then ns.UI:Toggle() end
end
SLASH_GUILDLOOMCHAT1 = "/bund"
SlashCmdList.GUILDLOOMCHAT = function(text)
    if ready() then ns.Transport:OpenChat(text or "") end
end
SLASH_GUILDLOOM1 = "/guildloom"
SlashCmdList.GUILDLOOM = function(text)
    if not ready() then return end
    local command = ns.Trim(text):lower()
    if command == "" or command == "show" then ns.UI:Toggle()
    elseif command == "settings" or command == "config" then ns.UI:OpenSettings()
    elseif command == "connect" then ns.Transport:Connect(); ns:Print(ns:Status())
    elseif command == "refresh" then ns.Transport:RequestRefresh(); ns:Print(ns:Status())
    elseif command == "reset" then
        ns.db.position = ns.Copy(ns.DEFAULTS.position); ns.db.hud=true; ns.db.scale=1; ns:Changed()
        ns:Print("HUD-Position und Größe zurückgesetzt.")
    elseif command == "status" then ns:Print(ns:Status())
    else
        ns:Print("/bund [Text] – Verbundchat öffnen (Enter sendet). /guildloom [show|settings|connect|refresh|status|reset]")
    end
end
