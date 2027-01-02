local ADDON, ns = ...
local L = ns.L
local frame = CreateFrame("Frame")
local initialized, started = false, false
local events = { "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "GUILD_ROSTER_UPDATE",
    "PLAYER_GUILD_UPDATE", "CHAT_MSG_ADDON", "CHAT_MSG_CHANNEL", "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE", "CHANNEL_UI_UPDATE",
    "CHANNEL_ROSTER_UPDATE", "CHANNEL_COUNT_UPDATE", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
    "PLAYER_LEVEL_UP", "PLAYER_FLAGS_CHANGED", "PLAYER_REGEN_ENABLED",
    "CHAT_MSG_GUILD", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "GROUP_JOINED", "GROUP_LEFT", "GROUP_ROSTER_UPDATE" }
-- Profession events are owned by the Crafting plugin, separate from chat.
function ns:WatchProfessions(enable)
    local operation=enable and frame.RegisterEvent or frame.UnregisterEvent
    if not operation then return end
    for _,name in ipairs({"TRADE_SKILL_SHOW","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_UPDATE",
        "TRADE_SKILL_CLOSE","CRAFT_SHOW","CRAFT_UPDATE","CRAFT_CLOSE"}) do
        pcall(operation,frame,name)
    end
end
local live=false
local pendingSlash
function ns:AccessChanged(active)
    pendingSlash=nil
    if ns.ChatUI then ns.ChatUI:Reset() end
    if ns.ChatInbox then
        if active then ns.ChatInbox:Start() else ns.ChatInbox:Reset() end
    end
    if ns.ChatStyle then ns.ChatStyle:RefreshEditor() end
    if ns.Emoji then ns.Emoji:Close() end
    if ns.Model then ns.Model:Reset() end
    if ns.Plugins and not active then ns.Plugins:Stop() end
    if not active then
        if ns.Transport.started then ns.Transport:Reconfigure() end
        if ns.Services then ns.Services:Reconfigure() end
        if ns.Network then ns.Network:Reset() end
        if ns.Activities then ns.Activities:Reconfigure() end
        for _,module in pairs({ns.UI,ns.SuiteUI,ns.NetworkUI,ns.ChessStandingsUI,ns.RankUI}) do
            if module.window then module.window:Hide() end
            if module.copy then module.copy:Hide() end
        end
        ns.UI:Refresh()
        ns.AccessUI:Open()
        return
    end
    -- Apply the first-run sharing choice before any transport or HUD starts.
    if ns.Welcome then ns.Welcome:OnActivation() end
    if ns.Plugins then ns.Plugins:Start() end
    if live then
        if ns.Features then ns.Features:Reconfigure() end
        ns.Transport:Reconfigure()
        if ns.Services then ns.Services:Reconfigure() end
        if ns.Network then ns.Network:Reset() end
        if ns.Activities then ns.Activities:Reconfigure() end
        ns:Changed()
        ns.AccessUI:Refresh()
        return
    end
    live=true
    if ns.Features and not ns.Features:Start() then ns:Print(ns.Features.problem or L["Could not load network hub data."]) end
    ns.UI:Create()
    ns.Transport:Start()
    if ns.Network then ns.Network:Start() end
    if ns.Services and ns.Features and ns.Features.started then ns.Services:Start() end
    ns.AccessUI:Refresh()
end
local function start()
    if started or not initialized then return end
    if not ns.Access or not ns.ChatGuard or not ns.AccessUI or not ns.Crypto then
        ns:Print(L["The access module is missing. Install the complete addon to connect."])
        return
    end
    started = true
    if ns.Plugins then ns.Plugins:RegisterOptions() end
    if ns.Emoji then ns.Emoji:Start() end
    if ns.ChatStyle then ns.ChatStyle:Start() end
    if not ns.Access:Start() then
        if ns.Welcome then ns.Welcome:OnLogin() else ns.AccessUI:Open() end
    end
    local _, build, _, interface = GetBuildInfo()
    if tonumber(interface) ~= 16001 then
        ns:Print(string.format(L["Designed for Forever interface 16001. This client reports %s."],tostring(interface)))
    elseif tonumber(build) ~= ns.TARGET_BUILD then
        ns:Print(string.format(L["Forever build %s. GuildLoom targets build 71619. Please check the in-game test plan."],tostring(build)))
    end
end
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent",function(_,event,...)
    if event == "ADDON_LOADED" then
        if (...) ~= ADDON then
            if (...)=="GuildLoom_Reports" and ns.LoadReports then ns:LoadReports() end
            if started and ns.Plugins then
                if (...)=="EllesmereUI" then ns.Plugins:RegisterOptions() end
                ns.Plugins:Dispatch("OnAddonLoaded",...)
            end
            return
        end
        initialized = ns:Initialize()
        if not initialized then return end
        -- Some client variants omit individual channel events. A missing
        -- notification must not abort registration of the login handler.
        for _, name in ipairs(events) do pcall(frame.RegisterEvent,frame,name) end
        pcall(frame.RegisterEvent,frame,"CHAT_MSG_CHANNEL_NOTICE_USER")
        pcall(frame.RegisterEvent,frame,"CHANNEL_PASSWORD_REQUEST")
        if ns.Network then pcall(frame.RegisterEvent,frame,"UPDATE_CHAT_WINDOWS") end
        if IsLoggedIn and IsLoggedIn() then start() end
    elseif initialized then
        if event == "PLAYER_LOGIN" then start() end
        if started then
            if event=="PLAYER_REGEN_ENABLED" and ns.LootCouncil and ns.LootCouncil.AfterCombat then
                ns.LootCouncil:AfterCombat()
            end
            if ns.LootCouncil and ns.LootCouncil.enabled and ns.Loot and ns.Loot.RefreshRaid
                and (event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" or event=="GROUP_JOINED"
                or event=="GROUP_LEFT" or event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_LOGOUT") then
                ns.Loot:RefreshRaid(event)
            end
            if event=="UPDATE_CHAT_WINDOWS" and ns.ChatStyle then ns.ChatStyle:WatchFrames() end
            if event=="PLAYER_LOGOUT" then
                if ns.ChatUI then ns.ChatUI:Reset() end
                if ns.ChatInbox then ns.ChatInbox:Reset() end
                if ns.Plugins then ns.Plugins:Stop() end
                pendingSlash=nil
                if ns.AccessUI.ClearSecrets then ns.AccessUI:ClearSecrets() end
            end
            if event=="PLAYER_GUILD_UPDATE" or event=="PLAYER_FLAGS_CHANGED" then
                local unit=...
                if (issecretvalue and issecretvalue(unit)) or (unit and unit~="player") then return end
            elseif event=="CHAT_MSG_ADDON" then
                local prefix=...
                if issecretvalue and issecretvalue(prefix) then return end
                if ns.NetworkReports and prefix==ns.NetworkReports.PREFIX then
                    ns.NetworkReports:Receive(select(2,...))
                    return
                end
                if ns.RollSync and prefix==ns.RollSync.PREFIX then
                    if ns.RollSync.running then ns.RollSync:Receive(select(2,...)) end
                    return
                end
                if ns.LootSync and prefix==ns.LootSync.PREFIX then
                    ns.LootSync:Receive(select(2,...))
                    return
                end
                if ns.ChessMatch and prefix==ns.ChessMatch.PREFIX then
                    ns.ChessMatch:Receive(select(2,...))
                    return
                end
                if (prefix~=ns.Access.PREFIX and prefix~=ns.PREFIX
                    and (not ns.Services or prefix~=ns.Services.PREFIX)) then return end
            end
            ns.ChatGuard:OnEvent(event,...)
            ns.Access:OnEvent(event,...)
            if event=="PLAYER_GUILD_UPDATE" and ns.InboxUI then ns.InboxUI:Changed() end
            if not ns.Access:Active() then return end
            ns.Transport:OnEvent(event,...)
            if ns.Network then ns.Network:OnEvent(event,...) end
            if event=="PLAYER_GUILD_UPDATE" and ((...)==nil or (...)=="player") then
                if ns.Features then ns.Features:Reconfigure() end
                if ns.Activities then ns.Activities:Reconfigure(ns.db) end
            end
            if ns.Services then ns.Services:OnEvent(event,...) end
            if ns.Activities then ns.Activities:OnEvent(event,...) end
            if ns.ChatInbox and event~="PLAYER_LOGOUT" then ns.ChatInbox:OnEvent(event,...) end
            if ns.ChatUI then ns.ChatUI:OnEvent(event) end
        end
    end
end)
local function ready()
    if not started then ns:Print(L["GuildLoom is starting. Try again after login."]); return false end
    if not ns.Access:Active() then
        if ns.Welcome and ns.Welcome.step then ns.AccessUI.window:Raise() else ns.AccessUI:Open() end
        return false
    end
    return true
end
BINDING_HEADER_GUILDLOOM = "GuildLoom"
BINDING_NAME_GUILDLOOM_TOGGLE = L["Toggle the GuildLoom main window"]
BINDING_NAME_GUILDLOOM_READER = L["Toggle GuildLoom chat"]
BINDING_NAME_GUILDLOOM_NEED = L["Loot rolls"].." · "..L["Need"]
BINDING_NAME_GUILDLOOM_GREED = L["Loot rolls"].." · "..L["Greed"]
BINDING_NAME_GUILDLOOM_PASS = L["Loot rolls"].." · "..L["Pass"]
function GuildLoom_RollChoice(choice)
    local r=ns.Rolls
    if not r or not r.enabled or not r:Active() or not r.hud or not r.hud:IsVisible() then return end
    for _,row in ipairs(r.hud.rows) do
        local d=row.drop
        if row:IsVisible() and d and d.rollID and not d.master and not d.reason and not d.picked then
            local ok,err=r:Choose(d,choice)
            if not ok and err then ns:Print(err) end
            return
        end
    end
end
function GuildLoom_ToggleReader()
    if ready() and ns.ChatUI then ns.ChatUI:Toggle() end
end
function GuildLoom_ToggleMain()
    if ready() then ns.UI:Toggle() end
end
-- Forever clears the native edit box after the slash callback returns.
-- Wait until that cleanup finishes before asking WoW to open a new draft.
local function chatCommand(room,text)
    if not ready() then return end
    local request={network=ns.db.network,channel=ns.db.channel}
    pendingSlash=request
    local delayed=C_Timer and C_Timer.After
    local function open()
        if pendingSlash~=request then return end
        pendingSlash=nil
        if not ns.Access:Active() or ns.db.network~=request.network or ns.db.channel~=request.channel then return end
        if room=="all" then
            ns.Transport:OpenChat(text or "",delayed~=nil)
        elseif ns.Activities then
            if delayed and not ns.Transport:EditorFree() then
                ns:Print(L["Another chat is open. Close it and retry the room command."])
                return
            end
            local ok,err=ns.Activities:OpenRoom(room,text)
            if not ok and err then ns:Print(err) end
        end
    end
    if delayed then delayed(0,open) else open() end
end
SLASH_GUILDLOOMCHAT1 = "/loom"
SLASH_GUILDLOOMCHAT2 = "/bund"
SlashCmdList.GUILDLOOMCHAT = function(text) chatCommand("all",text) end
local pluginCommands={craft="craft",pvp="pvp",games="games",chess="games",schach="games",
    leaderboard="games",rangliste="games",management="management",polls="polls"}
SLASH_GUILDLOOM1 = "/guildloom"
SlashCmdList.GUILDLOOM = function(text)
    local command = ns.Trim(text):lower()
    local craftQuery=ns.Trim(text):match("^%S+%s+(.+)$")
    if craftQuery and command:match("^craft%s") then command="craft" else craftQuery=nil end
    local suggest=command=="suggest" or command=="vorschlag" or command=="idee"
    if suggest or command=="errors" or command=="lua" or command=="reports" or command=="bugs" or command=="bug" or command=="fehler" then
        if not ns.Reports or not ns.ReportUI then
            ns:Print(L["Enable this plugin in WoW AddOns and reload the UI."])
        elseif not ns.Reports:Enabled() then
            if ns.Plugins:Active() then ns.Plugins:Open("reports")
            else ns:Print(L["Bugs & suggestions is disabled in GuildLoom plugins."]) end
        elseif suggest and not ns.Plugins:Active() then ns:Print(L["Access restricted"])
        elseif command=="errors" or command=="lua" or not ns.Plugins:Active() then
            ns.ReportUI:Open()
        elseif (suggest or command=="bug") and ns.Plugins:IsEnabled("reports") then
            ns.InboxUI:Open(suggest and "suggestion" or "new")
        else ns.Plugins:Open("reports") end
        return
    end
    if started and ns.Welcome and (command=="welcome" or command=="setup" or command=="help" or command=="hilfe") then
        ns.Welcome:Open();return
    end
    if started and (command=="access" or command=="zugang") then ns.AccessUI:Open();return end
    if started and ns.RankUI and (command=="ranks" or command=="raenge" or command=="ränge") then
        if not ns.Access:Active() then ns.AccessUI:Open()
        elseif ns.Access:Role()=="guest" then ns:Print(L["Access restricted"])
        else ns.RankUI:Open("ranks") end
        return
    end
    if started and (command=="profile" or command=="profil") then ns.UI:OpenProfile();return end
    if not ready() then return end
    local id=pluginCommands[command]
    if id and ns.Plugins and ns.Plugins.IsEnabled and not ns.Plugins:IsEnabled(id) then
        ns.Plugins:Open(id);return
    end
    if command == "" or command == "show" then ns.UI:Toggle()
    elseif (command == "emoji" or command == "emojis") and ns.Emoji then ns.Emoji:Toggle()
    elseif command == "settings" or command == "config" then ns.UI:OpenSettings()
    elseif craftQuery and ns.NetworkUI then ns.NetworkUI:Open("craft",craftQuery)
    elseif ns.NetworkUI and (command=="options" or command=="privacy"
        or command=="craft" or command=="stats" or command=="pvp" or command=="diagnose") then
        ns.NetworkUI:Toggle(command=="options" and "privacy" or command)
    elseif ns.Network and (command=="privat" or command=="private") then
        local _,message=ns.Network:UsePrivateChat()
        ns:Print(message)
    elseif command == "connect" then ns.Transport:Connect(); ns:Print(ns:Status())
    elseif command == "refresh" then ns.Transport:RequestRefresh(); ns:Print(ns:Status())
    elseif ns.Plugins and command=="rolltest" and ns.Plugins:IsEnabled("rolls") then ns.Rolls:Demo()
    elseif ns.Plugins and (command=="rolls" or command=="würfeln" or command=="rolltest") then ns.Plugins:Open("rolls")
    elseif ns.Plugins and (command=="loot" or command=="beute") then ns.Plugins:Open("loot")
    elseif ns.LootUI and (command=="recap" or command=="raidbericht") then ns.LootUI:Open("reports")
    elseif ns.Plugins and (command=="bis" or command=="tmb") then ns.Plugins:Open("bis")
    elseif ns.Plugins and command=="plugins" then ns.Plugins:Open()
    elseif ns.Plugins and (command=="management" or command=="polls") then ns.Plugins:Open(command)
    elseif command == "suite" then if ns.SuiteUI then ns.SuiteUI:Toggle() end
    elseif (command=="chat" or command=="rooms") and ns.ChatUI then ns.ChatUI:Toggle()
    elseif (command=="guild" or command=="gilde") and ns.ChatUI then ns.ChatUI:Open("guild")
    elseif (command=="leaderboard" or command=="rangliste") and ns.ChessStandingsUI then ns.ChessStandingsUI:Open()
    elseif (command=="chess" or command=="schach") and ns.ChessUI then ns.ChessUI:Open()
    elseif command=="events" and ns.SuiteUI then ns.SuiteUI:Toggle("events")
    elseif command == "games" then if ns.SuiteUI then ns.SuiteUI:Toggle("games") end
    elseif command == "map" then if ns.SuiteUI then ns.SuiteUI:Toggle("map") end
    elseif command == "reset" then
        ns.db.position = ns.Copy(ns.DEFAULTS.position); ns.db.hud=true; ns.db.scale=1; ns.db.hudAnchor="minimap"; ns:Changed()
        ns:Print(L["HUD position and size reset."])
    elseif command == "status" then ns:Print(ns:Status())
    else
        ns:Print(L["/loom [message] – Press Enter to send. /guildloom [welcome|show|profile|access|ranks|plugins|bug|suggest|reports|errors|loot|bis|suite|polls|management|chat|guild|rooms|emoji|events|games|chess|leaderboard|map|settings|privacy|craft|stats|pvp|diagnose|private|connect|refresh|status|reset]"])
    end
end
SLASH_GUILDLOOMGROUP1="/loomgroup"
SLASH_GUILDLOOMGROUP2="/bundgruppe"
SlashCmdList.GUILDLOOMGROUP=function(text) chatCommand("group",text) end
SLASH_GUILDLOOMTRADE1="/loomtrade"
SLASH_GUILDLOOMTRADE2="/bundhandel"
SlashCmdList.GUILDLOOMTRADE=function(text) chatCommand("trade",text) end
