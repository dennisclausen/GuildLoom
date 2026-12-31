-- Wiring checks for login, late addon loading, event dispatch and slash commands.
local checks = 0
local function check(value,label) checks=checks+1; assert(value,label) end
local function scenario(loggedIn, saved)
    local env = setmetatable({ GuildLoomDB=saved, SlashCmdList={}, logs={} },{__index=_G})
    env._G=env
    env.GetNormalizedRealmName=function() return "TestRealm" end
    env.IsLoggedIn=function() return loggedIn end
    env.GetBuildInfo=function() return "1.60.1","71619","Dec 21 2026",16001 end
    local frame = { events={},scripts={} }
    function frame:RegisterEvent(event)
        if event=="CHANNEL_ROSTER_UPDATE" then error("unsupported event") end
        self.events[event]=true
    end
    function frame:SetScript(event,fn) self.scripts[event]=fn end
    env.CreateFrame=function() return frame end
    local ns={}
    local function load(name)
        local chunk
        if setfenv then chunk=assert(loadfile("GuildLoom/"..name..".lua")); setfenv(chunk,env)
        else chunk=assert(loadfile("GuildLoom/"..name..".lua","t",env)) end
        chunk("GuildLoom",ns)
    end
    load("Locale"); load("Core")
    ns.Access={Active=function() return true end,Start=function() ns:AccessChanged(true);return true end,OnEvent=function() end}
    ns.Crypto={}
    ns.ChatGuard={OnEvent=function() end}
    ns.Emoji={Start=function(self) self.started=(self.started or 0)+1 end,Close=function() end,
        Toggle=function(self) self.toggled=(self.toggled or 0)+1 end}
    ns.AccessUI={Refresh=function() end, Open=function(self) self.opens=(self.opens or 0)+1 end}
    ns.UI={created=0,toggled=0,settings=0,refreshes=0}
    function ns.UI:Create() self.created=self.created+1 end
    function ns.UI:Toggle() self.toggled=self.toggled+1 end
    function ns.UI:OpenSettings() self.settings=self.settings+1 end
    function ns.UI:Refresh() self.refreshes=self.refreshes+1 end
    ns.Transport={started=0,events={}}
    function ns.Transport:Start() self.started=self.started+1 end
    function ns.Transport:OnEvent(event) self.events[#self.events+1]=event end
    function ns.Transport:OpenChat(text) self.chat=text end
    function ns.Transport:Connect() self.connected=true end
    function ns.Transport:RequestRefresh() self.requested=true end
    function ns.Transport:Status() return "Mock connected" end
    load("Bootstrap")
    local function event(name,...) frame.scripts.OnEvent(frame,name,...) end
    return env,ns,frame,event
end
do
    local env,ns,frame,event=scenario(false)
    event("ADDON_LOADED","OtherAddon")
    check(not ns.db,"foreign addon event ignored")
    env.SlashCmdList.GUILDLOOMCHAT("early")
    check(ns.Transport.chat==nil,"slash waits for login")
    event("ADDON_LOADED","GuildLoom")
    check(ns.db and ns.UI.created==0,"configuration initializes before login")
    check(frame.events.CHAT_MSG_ADDON and frame.events.GUILD_ROSTER_UPDATE,"transport events registered")
    check(frame.events.PLAYER_REGEN_ENABLED,"an unavailable channel event cannot break startup")
    event("PLAYER_LOGIN")
    event("PLAYER_LOGIN")
    check(ns.UI.created==1 and ns.Transport.started==1,"startup idempotent")
    env.SlashCmdList.GUILDLOOM("emoji")
    env.SlashCmdList.GUILDLOOM("emojis")
    check(ns.Emoji.started==1 and ns.Emoji.toggled==2,"emoji filter starts once and both picker commands work")
    check(env.BINDING_HEADER_GUILDLOOM=="GuildLoom" and type(env.GuildLoom_ToggleMain)=="function","keybinding registered")
    check(env.BINDING_NAME_GUILDLOOM_TOGGLE==ns.L["Toggle the GuildLoom main window"],"localized keybinding")
    check(env.SLASH_GUILDLOOMCHAT1=="/loom" and env.SLASH_GUILDLOOMCHAT2=="/bund","both chat commands")
    check(env.SLASH_GUILDLOOMGROUP1=="/loomgroup" and env.SLASH_GUILDLOOMGROUP2=="/bundgruppe","both group commands")
    check(env.SLASH_GUILDLOOMTRADE1=="/loomtrade" and env.SLASH_GUILDLOOMTRADE2=="/bundhandel","both trade commands")
    env.SlashCmdList.GUILDLOOM("access")
    env.SlashCmdList.GUILDLOOM("zugang")
    check(ns.AccessUI.opens==2,"both access commands open the same screen")
    env.GuildLoom_ToggleMain()
    check(ns.UI.toggled==1,"keybinding toggles main window")
    event("GUILD_ROSTER_UPDATE")
    check(ns.Transport.events[#ns.Transport.events]=="GUILD_ROSTER_UPDATE","event forwarded")
    local n=#ns.Transport.events
    event("PLAYER_GUILD_UPDATE","target")
    event("PLAYER_FLAGS_CHANGED","party2")
    event("CHAT_MSG_ADDON","OTHER")
    check(#ns.Transport.events==n,"irrelevant unit changes and third-party packets skip the pipeline")
    event("CHAT_MSG_ADDON",ns.PREFIX)
    check(#ns.Transport.events==n+1,"GuildLoom packets still reach the transport")
    ns.Welcome={Open=function(self) self.opened=true end}
    env.SlashCmdList.GUILDLOOM("help")
    check(ns.Welcome.opened,"English help opens the welcome guide")
    env.SlashCmdList.GUILDLOOMCHAT("Hallo")
    check(ns.Transport.chat=="Hallo","bund text preserved")
    env.SlashCmdList.GUILDLOOM("settings")
    check(ns.UI.settings==1,"settings command")
    env.SlashCmdList.GUILDLOOM("connect")
    check(ns.Transport.connected,"connect command")
    env.SlashCmdList.GUILDLOOM("refresh")
    check(ns.Transport.requested,"refresh command")
    ns.db.hud=false; ns.db.scale=2
    env.SlashCmdList.GUILDLOOM("reset")
    check(ns.db.hud and ns.db.scale==1 and ns.db.position.y==-180,"recover hidden offscreen HUD")
end
do
    local _,ns,_,event=scenario(true)
    event("ADDON_LOADED","GuildLoom")
    check(ns.UI.created==1 and ns.Transport.started==1,"late loading starts immediately")
end
do
    local env,ns,_,event=scenario(true,{schema=2,marker="keep"})
    event("ADDON_LOADED","GuildLoom")
    check(ns.UI.created==0 and env.GuildLoomDB.marker=="keep","newer schema stops startup safely")
end
do
    local _,ns,_,event=scenario(true)
    ns.Access=nil
    event("ADDON_LOADED","GuildLoom")
    event("PLAYER_LOGIN")
    event("PLAYER_ENTERING_WORLD")
    check(ns.UI.created==0 and ns.Transport.started==0 and not ns.Emoji.started,
        "an incomplete installation cannot start without Access")
end
print("Bootstrap: "..checks.." checks passed")
