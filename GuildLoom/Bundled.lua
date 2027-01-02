-- Declare all supplied modules even when WoW skips their companion folders.
-- Each child installs its own callbacks before PLAYER_LOGIN.
local _,ns=...
local L,P=ns.L,ns.Plugins
local folders={}
local function declare(id,addon,order,category,title,description)
    local m=P:Register(id,{addon=addon,order=order,category=category,title=title,description=description,
        permission="plugin_"..id,installed=false})
    folders[addon]=m
    return m
end
ns.LootCouncil=declare("loot","GuildLoom_Loot",10,L["Raid loot"],L["Loot (experimental)"],
    L["Track raid loot and show wishlists and previous awards in RCLootCouncil."])
-- The companion loads with the suite. Only an explicit per-network choice
-- starts the RCLootCouncil adapter, including on upgrades from 1.21.0.
ns.LootCouncil.defaultEnabled=false
ns.BiS=declare("bis","GuildLoom_BiS",20,L["Raid loot"],L["That's My BiS"],
    L["Import wishlists, priorities and item notes. Export awarded loot for That's My BiS."])
ns.Rolls=declare("rolls","GuildLoom_Rolls",25,L["Raid loot"],L["Loot rolls (experimental)"],
    L["Roll on group loot, track winners and see BiS drops without RCLootCouncil."])
ns.Rolls.defaultEnabled=false
ns.Rolls.permission="plugin_loot"
declare("polls","GuildLoom_Polls",30,L["Community"],L["Polls"],
    L["Create network polls, cast votes and review results."])
declare("management","GuildLoom_Management",40,L["Community"],L["Guild management"],
    L["Organize applications, decisions and the local guild ledger."])
declare("craft","GuildLoom_Crafting",50,L["World"],L["Crafting"],
    L["Scan professions, search recipes and share crafting offers."])
declare("pvp","GuildLoom_PvP",60,L["World"],L["PvP assistance"],
    L["Share temporary map pins, call for help and set waypoints."])
declare("games","GuildLoom_Games",70,L["Games"],L["Games"],
    L["Play chess or tic-tac-toe and follow network chess standings."])

declare("reports","GuildLoom_Reports",80,L["Other plugins"],L["Bugs & suggestions"],
    L["Send bugs and ideas to the listed recipient. Review local Lua errors. Account-wide switch."])

-- Only supplied dependencies use this bridge. Other addons keep using
-- GuildLoom_RegisterPlugin and their own private addon tables.
function GuildLoom_BundledPlugin(addon)
    local module=folders[addon]
    if module and not module.installed then return ns,module end
end
local kinds={GAME="games",CRAFT="craft",HELP="pvp",APPLICATION="management",
    DECISION="management",LEDGER="management",POLL="polls",VOTE="polls"}
function P:AllowsKind(kind,peer)
    local id=kinds[kind]
    if not id then return true end
    if peer then return self:Permitted(id,peer) end
    return self:IsEnabled(id)
end
