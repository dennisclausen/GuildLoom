-- Production login -> invitations -> authenticated peers. No old transport
-- fallback is enabled in these clients. Only native UI and game APIs are mocked.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local function loadIn(module,env,ns)
    local f,err
    local path=(env.fixtureRoot or "GuildLoom/")..module..".lua"
    if setfenv then f,err=loadfile(path);if f then setfenv(f,env) end
    else f,err=loadfile(path,"t",env) end
    assert(f,err)("GuildLoom",ns)
end
local world={time=100,clients={},messages={},sent={}}
function world:Advance(seconds)
    for i=1,seconds*8 do
        self.time=self.time+.125
        for _,c in ipairs(self.clients) do
            if c.playing then
                for _,t in ipairs(c.tickers) do
                    if t.next<=self.time then t.next=self.time+t.interval;t.fn() end
                end
            end
        end
        local msgs=self.messages; self.messages={}
        for _,m in ipairs(msgs) do
            for _,c in ipairs(self.clients) do
                if c.playing and c.full==m.target then c:event("CHAT_MSG_ADDON",m.prefix,m.data,"WHISPER",m.sender) end
            end
        end
    end
end
local function login(name,guild,account,roster,fullUI,locale,faction,version,regional,disabled,api)
    local c={ns={},playing=true,account=account or {},name=name,full=name.."-TestRealm",guild=guild,zone="Thunder Bluff",tickers={},joins=0,roster=roster or {name}}
    local e=setmetatable({},{__index=_G})
    e._G=e;e.SlashCmdList={};c.e=e
    if version then
        assert(not fullUI and version:match("^%d+%.%d+%.%d+$"))
        e.fixtureRoot=".tools/upgrade-"..version.."/GuildLoom/"
    end
    if locale then e.GetLocale=function() return locale end end
    for _,k in ipairs({"GuildLoomDB","GuildLoomAccess","GuildLoomPersonal","GuildLoomData","GuildLoomRecovery"}) do e[k]=c.account[k] or false end
    -- Multi-guild scenarios may supply only a UI style for the original
    -- guild pair. Leave real saved accounts and unrelated guilds untouched.
    local db=e.GuildLoomDB
    if (guild=="stories" or guild=="ZDF Fernsehgarten") and (not db
        or type(db)=="table" and db.style and not db.network and not db.guilds and not db.schema) then
        e.GuildLoomDB=dofile("tests/network-fixture.lua")(db)
    end
    e.GetTime=function() return world.time end
    e.GetServerTime=function() return math.floor(world.time+1700000000) end
    e.GetNormalizedRealmName=function() return "TestRealm" end
    c.faction=faction==nil and "Horde" or faction
    e.UnitFactionGroup=function() return c.faction end
    e.UnitFullName=function() return name,"TestRealm" end
    if regional then
        -- Forever returns the surname in the slot normally used for a realm.
        -- Both public realm strings can remain empty for the entire session.
        c.full=name
        e.GetNormalizedRealmName=function() return "" end
        e.GetRealmName=function() return "" end
        e.RegionalUniqueNamesEnabled=function() return true end
        e.GetCurrentRegion=function() return regional.region or 3 end
        e.GetRealmID=function() return regional.realmID or 999 end
        e.GetNativeRealmID=e.GetRealmID
        e.GetUnitName=function() return name end
        e.UnitFullName=function() return name:match("^(%S+)%s+(.+)$") end
        e.UnitName=e.UnitFullName
        e.UnitNameUnmodified=e.UnitFullName
        local rules={HardcoreRuleset=1,PvPRuleset=2,RPRuleset=3}
        e.Enum={GameRule=rules}
        e.C_GameRules={IsGameRuleActive=function(rule)
            if rule==rules.HardcoreRuleset then return regional.hardcore==true end
            if rule==rules.PvPRuleset then return regional.pvp~=false end
            if rule==rules.RPRuleset then return regional.rp==true end
            error("unexpected rule")
        end}
    end
    e.UnitClass=function() return "Magier","MAGE" end
    e.UnitLevel=function() return 42 end
    e.GetRealZoneText=function() return c.zone end
    e.GetGuildInfo=function() return c.guild,"Mitglied",4 end
    e.GetNumGuildMembers=function() return #c.roster end
    e.GetGuildRosterInfo=function(i) return c.roster[i],"Member",4,42,"Mage",c.zones and c.zones[i] or c.zone,"","",true,0,"MAGE" end
    e.C_GuildInfo={GuildRoster=function() end}
    e.GetBuildInfo=function() return "1.60.1","71619","Dec 21 2026",16001 end
    e.IsLoggedIn=function() return false end
    e.issecretvalue=function() return false end
    e.GetChannelName=function(channel) return c.channel==channel and 7 or 0 end
    e.LeaveChannelByName=function(ch) if c.channel==ch then c.channel=nil end end
    e.JoinPermanentChannel=function() error("permanent join in closed client") end
    e.JoinTemporaryChannel=function(ch,pw)
        assert(ch~="GuildLoomStoriesZDF" and type(pw)=="string" and #pw>=16,"open channel")
        c.joins=c.joins+1;c.channel=ch;c.pw=pw
    end
    e.SetChannelPassword=function(ch,pw) assert(ch==c.channel and pw==c.pw) end
    e.GetNumDisplayChannels=function() return c.channel and 1 or 0 end
    local function present()
        local result={}
        for _,other in ipairs(world.clients) do
            if other.playing and c.channel and c.channel==other.channel and c.pw==other.pw then result[#result+1]=other.name end
        end
        return result
    end
    e.GetChannelDisplayInfo=function() return c.channel,false,false,7,#present(),true end
    e.C_ChatInfo={
        RegisterAddonMessagePrefix=function() return 0 end,
        GetChannelRosterInfo=function(_,i) return present()[i],i==1 end,
        InChatMessagingLockdown=function() return c.locked end,
        SendAddonMessage=function(prefix,data,distribution,target)
            if distribution=="GUILD" then
                assert(prefix=="GLA4" and not target and data:match("^Q|[a-f0-9]+$") and #data==26,"only a discovery nonce may be broadcast")
                return 0
            end
            assert(distribution=="WHISPER" and target and #data<=240,"private WHISPER only")
            local m={sender=c.full..(regional and regional.senderSuffix or ""),target=target,data=data,prefix=prefix}
            world.sent[#world.sent+1]=m;world.messages[#world.messages+1]=m
            return 0
        end}
    e.ChatFrameUtil={OpenChat=function(text) c.editor=text end}
    e.DEFAULT_CHAT_FRAME={AddMessage=function(_,m) c.log=m end,GetID=function() return 1 end,AddChannel=function() end}
    e.C_Timer={NewTicker=function(interval,fn)
        c.tickers[#c.tickers+1]={interval=interval,fn=fn,next=world.time+interval}
        return c.tickers[#c.tickers]
    end}
    c.registered={}
    e.CreateFrame=function()
        return {RegisterEvent=function(_,name) c.registered[name]=true end,
            UnregisterEvent=function(_,name) c.registered[name]=nil end,SetScript=function(_,ev,fn) if ev=="OnEvent" then c.event=fn end end}
    end
    for key,value in pairs(api or {}) do e[key]=value end
    local ns=c.ns
    if version then
        -- Load non-UI modules shipped by this release. Historical names
        -- and load order come from its manifest, including pre-1.2 clients.
        for line in io.lines(e.fixtureRoot.."GuildLoom.toc") do
            local module=line:match("^([%w_]+)%.lua%s*$")
            if module and module~="Bootstrap" and module~="Welcome" and module~="Emoji" and module~="EventPicker" and not module:match("UI$") then
                loadIn(module,e,ns)
            end
        end
    else
        for _,module in ipairs({"Locale","Core","OfficerAlerts","Crypto","Access","Ranks","RankSync","GuildJoin","GuildPolicy","ChatGuard","Emoji","ChatStyle","Protocol","Model","RosterSync","Transport","Features","Community","Activities","ChatArchive","ChatInbox","ChatActions","ChatPeople","Services","Network","PrivateChat","Plugins","Bundled","Loot","RaidTracker","LootInsights","LootSync"}) do
            if fullUI or module~="Emoji" then loadIn(module,e,ns) end
        end
    end
    if fullUI then
        for _,module in ipairs({"UI","HUDArrival","PluginUI","LootUI","EmojiUI","ChatUI","SuiteUI","RankUI","EventPicker","NetworkUI","MasterKeyUI","AccessUI","Welcome"}) do loadIn(module,e,ns) end
    else
        ns.UI={Create=function() end,Toggle=function() c.main=true end,Refresh=function() end}
        ns.AccessUI={Open=function() c.prompt=true end,Refresh=function() end}
    end
    loadIn("Bootstrap",e,ns)
    if fullUI then
        local frames,click=assert(loadfile("tests/access-ui.lua"))("frames")
        for _,k in ipairs({"CreateFrame","UIParent","Settings","Minimap","UISpecialFrames"}) do e[k]=frames[k] end
        c.click=click
    end
    world.clients[#world.clients+1]=c
    function c:logout()
        self:event("PLAYER_LOGOUT")
        self.playing=false
        for _,k in ipairs({"GuildLoomDB","GuildLoomAccess","GuildLoomPersonal","GuildLoomData"}) do self.account[k]=e[k] end
        if self.reportsLoaded then self.account.GuildLoomReports=e.GuildLoomReports end
        return self.account
    end
    c:event("ADDON_LOADED","GuildLoom")
    if not version then
        -- A child gets its own private table in WoW. Exercise the bridge and
        -- child load order even in the JS test runtime, where io.lines is absent.
        local files={loot={"LootCouncil"},bis={"BiS"},craft={"Directory","Plugin"},
            rolls={"Rolls","Native","Sync","Insights","RollWindows","RollHUD","RollUI","Plugin"},
            games={"Chess","ChessMatch","ChessStandings","ChessUI","ChessStandingsUI","Plugin"},
            reports={"Reports","NetworkReports","InboxUI","ReportUI","Plugin"}}
        function c:loadChild(id)
            local addon=ns.Plugins.byID[id].addon
            local private={}
            for _,name in ipairs(files[id] or {"Plugin"}) do
                if fullUI or not (name:match("UI$") or name=="RollHUD") then
                    local path=addon.."/"..name..".lua"
                    local chunk
                    if setfenv then chunk=setfenv(assert(loadfile(path)),e)
                    else chunk=assert(loadfile(path,"t",e)) end
                    chunk(addon,private)
                end
            end
            -- WoW restores child SavedVariables after loading its scripts
            -- and before the child's ADDON_LOADED event.
            if id=="reports" then
                c.reportsLoaded=true
                e.GuildLoomReports=c.account.GuildLoomReports
            end
            c:event("ADDON_LOADED",addon)
        end
        for _,m in ipairs(ns.Plugins.list) do
            if m.addon and not (disabled and disabled[m.id]) then c:loadChild(m.id) end
        end
    end
    c:event("PLAYER_LOGIN")
    return c
end
local function find(c,full)
    for _,r in ipairs(c.ns.Model:RosterRows()) do if r.name==full then return r end end
end
local function setup(n,k)
    local a,b={},{}
    for i=1,n do a[i]="Story "..i;b[i]="Garden "..i end
    local first=login(a[1],"stories",nil,a)
    local second=login(b[1],"ZDF Fernsehgarten",nil,b)
    local api=first.ns.Access
    assert(api:Create(first.ns.db.label,first.ns.db.guilds,first.ns.Crypto.SHA256("offline fixture "..k)))
    local invitation=assert(api:Invite("member"))
    assert(second.ns.Access:Join(invitation))
    return first,second,invitation
end
if ...=="benchmark" then return world,setup,login end

local outsider=login("Unbekannt",nil)
local other=login("Other","Andere")
check(outsider.ns.db.guilds[1]==outsider.ns.L["Guild"] and outsider.ns.db.label==outsider.ns.L["Guild Network"],
    "fresh guildless accounts have no preset affiliation")
check(other.ns.db.network=="unconfigured" and #other.ns.db.guilds==1 and other.ns.db.guilds[1]=="Andere"
    and other.ns.db.label==other.ns.L["Guild Network"],"fresh accounts see only their actual guild")
world:Advance(3)
check(outsider.prompt and other.prompt and #world.sent==0 and outsider.joins==0 and other.joins==0,"no subscription before approval")
outsider.e.SlashCmdList.GUILDLOOMCHAT("Hallo")
check(not outsider.editor and not outsider.ns.Transport.started and not outsider.ns.Access:Join("GL1/123"),"no chat or legacy profiles when locked")
local a,b,code=setup(3,1)
local x,y=a.ns.Access,b.ns.Access
local crypto=a.ns.Crypto
check(crypto.SHA256("abc")=="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad","SHA256 known answer")
check(crypto.HMAC(string.rep(string.char(11),20),"Hi There")=="b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7","RFC 4231 HMAC test case 1")
check(a.channel==b.channel and a.pw==b.pw and x:Can("manage") and not y:Can("invite"),"derived channel with owner only")
check(not outsider.ns.Access:Join(code) and not other.ns.Access:Join(code),"reusable code requires affiliated main")
check(not outsider.ns.Access:Join(code.."0") and not outsider.ns.Access:Join("GL4.====.aa"),"reject damaged and malformed keys")
world:Advance(12)
check(x:Peer(b.full) and y:Peer(a.full),"mutual proof of key possession")
check(#a.ns.Model:Rows()==6 and #b.ns.Model:Rows()==6,"authenticated complete cross-guild lists")
check(not x:Peer(outsider.full),"outsider is not authenticated")
local countBefore=#x.outbox
a:event("CHAT_MSG_ADDON","GLA4","C|"..x.account.id.."|"..string.rep("0",24).."|M|0|11|"..string.rep("c",24).."|"..string.rep("0",48),"WHISPER",outsider.full)
check(#x.outbox==countBefore and not x:Peer(outsider.full),"network ID by itself cannot solicit a proof or roster")
local old=world.sent[1]
for _,m in ipairs(world.sent) do
    check(m.prefix=="GLA4" or m.prefix=="GLM4" or m.prefix=="GLMS4","closed prefixes")
    check(not m.data:find(a.pw,1,true) and not m.data:find(x.key,1,true) and not m.data:find(code,1,true),"no chat password, membership key or invite in ordinary traffic")
    if m.sender==b.full and m.data:sub(1,2)=="P|" then old=m end
end
local seen=x:Peer(b.full).last
a:event("CHAT_MSG_ADDON",old.prefix,old.data,"WHISPER",b.full)
check(x:Peer(b.full).last==seen,"stale challenge proof rejected")

check(x:Officer(b.full,true),"delegate officer")
world:Advance(3)
check(y:Can("invite") and not y:Can("manage") and not y:Officer(a.full,true),"officer rights granted by authenticated admin")
check(x:Officer(b.full,false),"remove officer")
world:Advance(2)
check(not y:Can("invite"),"officer permissions removed")
local saved=b:logout()
local alt=login("B Twink",nil,saved)
world:Advance(12)
local z=alt.ns.Access
check(z:Active() and z:Role()=="twink" and z:Home()==b.guild and not alt.prompt,"once per account including guildless alt")
check(z:Peer(a.full) and x:Peer(alt.full),"guildless alt authenticated")
check(x:AddonStatus(alt.full) and not x:AddonStatus(b.full),"only the logged-in alt is marked, never its main")
local visible=find(a,alt.full)
check(visible and visible.level==42 and visible.zone=="Thunder Bluff" and visible.main==b.full and visible.affiliation==string.format(a.ns.L["Alt · %s"],a.ns.Model:DisplayName(b.full)),"alt presence in main roster")
check(#a.ns.Model:HoverRows(14)==4 and a.ns.Model:Summary().online==4,"alt included in HUD and total")
check(not a.ns.Model.snapshots[b.guild:lower()] and find(alt,a.full),"alt reports no guild roster while receiving partner roster")
alt.zone="Orgrimmar"
alt:event("ZONE_CHANGED_NEW_AREA")
world:Advance(4)
check(find(a,alt.full).zone=="Orgrimmar","twink zone update")
alt.e.SlashCmdList.GUILDLOOMCHAT("Hallo")
check(alt.editor=="/7 Hallo" and not z:Can("manage") and not z:Can("invite"),"native chat for alt with no management authority")
local named=assert(x:Invite("personal",outsider.full))
check(not other.ns.Access:Join(named),"name-bound claim")
check(outsider.ns.Access:Join(named) and not outsider.ns.Access:Active(),"no personal entry until issuer responds")
world:Advance(14)
check(outsider.ns.Access:Active() and x:Peer(outsider.full) and find(a,outsider.full),"genuinely guildless participant via personal key")
check(outsider.ns.Access:Leave() and not outsider.channel,"leave clears chat")
check(outsider.ns.Access:Join(named),"second claim must contact issuer")
world:Advance(10)
check(not outsider.ns.Access:Active() and not outsider.channel,"personal code cannot be redeemed twice")
local guest=login("Guest",nil)
local g=guest.ns.Access
check(g:Join(assert(x:Invite("guest",guest.full,1,false,true))),"guest claim")
world:Advance(12)
check(g:Active() and g:Role()=="guest" and g:Can("events") and g:Can("groups") and not g:Can("roster") and not g:Can("craft"),"limited guest rights")
check(g:Peer(a.full) and x:Peer(guest.full) and not x:PeerCan(guest.full,"roster"),"guest-specific proof without member credential")
check(not g:AddonStatus(a.full) and not x:AddonStatus(guest.full),"chat-only guests cannot see or publish addon status")
local guestVersion=false
for _,m in ipairs(world.sent) do
    if (m.sender==guest.full or m.target==guest.full) and m.data:find("|version|",1,true) then guestVersion=true end
end
check(not guestVersion,"no version announcements to or from a chat-only guest")
check(#guest.ns.Model:Rows()==0 and guest.ns.Model:Summary().online==0 and not find(a,guest.full),"guest has no roster or presence by default")
check(not g:Block(a.full,true) and not g:Invite("member"),"no guest escalation")
local guestAccount=guest:logout()
local stranger=login("Guest Other",nil,guestAccount)
check(not stranger.ns.Access:Active() and not stranger.channel,"guest invitation excludes alts")
local again=login("Guest",nil,guestAccount)
world:Advance(12)
check(again.ns.Access:Active(),"guest access survives reload of intended character")
local oldTime=world.time
world.time=world.time+86400
again.ns.Access:Tick()
check(not again.ns.Access:Active() and not again.channel,"expired guest leaves native channel")
world.time=oldTime
check(x:Block(alt.full,true),"blocking authorized")
world:Advance(3)
check(not x:Peer(alt.full) and not find(a,alt.full) and not z:Active() and not alt.channel,"blocked user loses live access")
local altAccount=alt:logout()
local stillBlocked=login(alt.name,nil,altAccount)
check(not stillBlocked.ns.Access:Active() and not stillBlocked.channel,"a blocked alt remains disconnected on login")
local original=login(b.name,b.guild,stillBlocked:logout())
check(original.ns.Access:Active() and original.ns.Access:Role()=="member","a block targeting only the alt preserves main membership")
original:logout()
check(x:Block(alt.full,false),"unblock")
local oldChannel=a.channel
local clock=a.e.GetServerTime
a.e.GetServerTime=function() return 0 end
local sentBefore=#world.sent
check(not x:Rotate(crypto.SHA256("offline fixture rotated")) and oldChannel==a.channel and x:Active()
    and #world.sent==sentBefore,"temporary world loading during rotation cannot disconnect the owner or peers")
a.e.GetServerTime=clock
check(x:Rotate(crypto.SHA256("offline fixture rotated")) and oldChannel~=a.channel,"rotation replaces channel")
local stale=login("Stale","stories")
assert(stale.ns.Access:Join(code))
world:Advance(8)
check(not x:Peer(stale.full) and not stale.ns.Access:Peer(a.full) and a.channel~=stale.channel,"old credential cannot join new network")
local main=login("UI Admin","stories",nil,nil,true,"enGB")
local v=main.ns.AccessUI
local wizard=main.ns.Welcome
check(wizard.step=="intro" and not main.channel and not main.ns.UI.hud,"first login only opens the welcome screen")
main.click(wizard.create);main.click(wizard.next)
v.panels.create.name:SetText("Cross Guild Test")
v.panels.create.guilds:SetText("stories\nZDF Fernsehgarten")
main.click(v.panels.create.advanced)
v.panels.create.master:SetText(crypto.SHA256("UI test seed"))
main.click(v.panels.create.create)
check(main.ns.Access:Active() and wizard.step=="invite" and main.ns.UI.hud:IsShown(),"wizard activates real transport and HUD")
main.click(v.panels.invite.issue)
local client=login("UI Member","ZDF Fernsehgarten",nil,nil,true,"deDE")
client.click(client.ns.Welcome.join);client.click(client.ns.Welcome.next)
check(v.nav.join.label:GetText()=="Join" and client.ns.AccessUI.panels.join.join.label:GetText()=="Beitreten","mixed client languages")
local join=client.ns.AccessUI.panels.join
join.code:SetText(v.pendingCode);client.click(join.join)
main.click(wizard.next);main.click(wizard.done)
client.click(client.ns.Welcome.done)
world:Advance(10)
check(client.ns.Access:Peer(main.full) and find(client,main.full),"real invite copy, join, handshake and roster")
check(main.channel==client.channel and main.pw==client.pw and main.ns.db.label==client.ns.db.label,
    "client locale is independent of network name and credentials")
local note=assert(main.ns.Features:PostNotice("Schlüssel · Keep this text!"))
world:Advance(10)
check(client.ns.Features:Find(note.id).fields[1]=="Schlüssel · Keep this text!","shared player text is never translated")
local memberSave=client:logout()
world.messages={} -- simulate a lost logout message
client=login("UI Member","ZDF Fernsehgarten",memberSave,nil,false,"enUS")
check(client.ns.Access:Active() and client.ns.L["Join"]=="Join","language change retains account access")
world:Advance(14)
check(client.ns.Access:Peer(main.full) and find(client,main.full),"quick login recovers even if logout was not delivered")
local approved=login("Allowed Guest",nil)
assert(approved.ns.Access:Join(assert(main.ns.Access:Invite("guest",approved.full,7,true,false))))
world:Advance(18)
check(approved.ns.Access:Can("roster") and not approved.ns.Access:Can("events"),"explicit guest list right independent of events")
check(select(2,approved.ns.Access:AddonStatus(client.full))==client.ns.VERSION
    and select(2,client.ns.Access:AddonStatus(approved.full))==approved.ns.VERSION,"roster-enabled guests share client status")
check(find(approved,client.full) and find(approved,client.full).zone=="","guest list omits detailed zones")
check(find(client,approved.full) and find(client,approved.full).affiliation==client.ns.L["Guest"],"authorized guest visible in other guild")
local switch=main.ns.Copy(main.ns.db);switch.network="open"
check(not main.ns:ApplyConfig(switch),"network cannot be changed through legacy configuration")
local changed=main.ns.Copy(main.ns.db);changed.shareRoster=false
assert(main.ns:ApplyConfig(changed))
world:Advance(12)
check(not main.ns.Access:Peer(client.full) and not find(main,client.full),"master switch pauses sharing and removes peer data")
changed.shareRoster=true
assert(main.ns:ApplyConfig(changed))
world:Advance(18)
check(main.ns.Access:Peer(client.full) and find(main,client.full),"re-enabling sharing requires fresh authentication")
main.e.SlashCmdList.GUILDLOOM("access")
main.click(v.nav.leave);main.click(v.panels.leave.apply);main.click(v.panels.leave.apply)
check(not main.ns.Access:Active() and not main.channel and not main.ns.UI.hud:IsShown(),"real leave tears down UI and transport")
do
    local c=login("Privacy","stories",nil,nil,true)
    local api=c.ns.Access
    assert(api:Create("Local",{"stories"},crypto.SHA256("horde profile")))
    local cfg=c.ns.Copy(c.ns.db)
    cfg.contacts={"Old Friend-TestRealm"}
    cfg.sharing={stories={send={zone=false}}}
    assert(c.ns:ApplyConfig(cfg))
    c.ns.UI:OpenSettings()
    local label=c.ns.UI.settings.fields.chatLabel
    label:SetText("Garden")
    label.scripts.OnTextChanged(label,true)
    local stored=c:logout()
    local another=login("Other Faction","Guild B",stored,nil,false,nil,"Alliance")
    check(not another.ns.Access:Active(),"factions require separate memberships")
    assert(another.ns.Access:Create("Other",{"Guild B"},crypto.SHA256("network profile")))
    check(#another.ns.db.contacts==0,"another network does not inherit contacts")
    check(another.ns.db.chatLabel=="","another membership does not inherit a personal chat label")
    local back=login("Privacy","stories",another:logout(),nil,true,nil,false)
    check(not back.ns.Access:Active() and not back.ns.AccessUI.window and not back.channel,"missing faction delays setup and all access")
    back.faction="Horde"
    world:Advance(2)
    check(back.ns.Access:Active() and not back.ns.AccessUI.window and back.ns.Access:Role()=="admin","late faction restores the correct membership without a reload")
    check(back.ns.db.contacts[1]=="Old Friend-TestRealm" and back.ns.db.shareRoster and not back.ns:Allows("stories","zone","send"),
        "settings saved after activation survive a round trip through another faction")
    check(back.ns.db.chatLabel=="Garden","returning to the original network restores the live chat label")
    local saved=back:logout()
    local damaged=c.ns.Copy(saved)
    damaged.GuildLoomDB={schema="bad"}
    local recovered=login("Privacy","stories",damaged)
    check(recovered.ns.Access:Active() and not recovered.ns.db.shareRoster,"repair cannot re-enable sharing from the network profile")
    recovered:logout()
    for _,field in ipairs({"known","rules","tickets","blocked","officers"}) do
        local broken=c.ns.Copy(saved)
        local bucket=broken.GuildLoomAccess.accounts["testrealm:Horde"][field]
        bucket.bad=42
        local locked=login("Privacy","stories",broken)
        world:Advance(1)
        check(not locked.ns.Access:Active() and locked.prompt and not locked.channel and bucket.bad==42,
            "damaged "..field.." remains locked without erasing saved data")
        locked:logout()
    end
end
do
    -- Repeat the reported direct Create click past the old 20-second timeout.
    -- Isolate these clients so no earlier traffic can satisfy a handshake.
    local w,_,enter=assert(loadfile("tests/access.lua"))("benchmark")
    local owner=enter("Mira North","stories",nil,nil,true,"enUS","Horde",nil,{region=3,pvp=true,realmID=0,senderSuffix="-HiddenShard"})
    w:Advance(22)
    owner.e.SlashCmdList.GUILDLOOM("access")
    local v,access=owner.ns.AccessUI,owner.ns.Access
    owner.click(v.nav.create)
    v.panels.create.name:SetText("Regional Network")
    v.panels.create.guilds:SetText("stories\nZDF Fernsehgarten")
    owner.click(v.panels.create.advanced)
    v.panels.create.master:SetText(owner.ns.Crypto.SHA256("offline regional setup"))
    owner.click(v.panels.create.create)
    check(access:Active() and access:Role()=="admin","Forever direct creation with empty realm names failed: "..v.status:GetText())
    check(access.name==owner.full and access.account.owner==owner.full and access.scope and access.session,
        "regional owner keeps first name and surname with a valid scope and session")
    owner.click(v.nav.invite)
    owner.click(v.panels.invite.issue)
    local invitation=v.pendingCode
    check(invitation and invitation:sub(1,4)=="GL4.","regional owner issues a membership invitation")
    local peer=enter("Mira South","ZDF Fernsehgarten",nil,nil,true,"deDE","Horde",nil,{realmID=1001})
    local guide=peer.ns.Welcome
    peer.click(guide.join);peer.click(guide.next)
    local join=peer.ns.AccessUI.panels.join
    join.code:SetText(invitation);peer.click(join.join)
    check(peer.ns.Access:Active() and peer.ns.Access.scope==access.scope and peer.ns.Access.name==peer.full,
        "same region and ruleset on another shard accepts the invitation and retains the surname")
    w:Advance(15)
    check(access:Peer(peer.full) and peer.ns.Access:Peer(owner.full),"regional whispers reach both authenticated clients")
    check(find(owner,owner.full) and find(owner,peer.full) and find(peer,owner.full) and find(peer,peer.full)
        and #owner.ns.Model:Rows()==2 and #peer.ns.Model:Rows()==2,
        "both rosters distinguish two players with the same first name")
    local targets={}
    for _,packet in ipairs(w.sent) do targets[packet.target]=true end
    check(targets[owner.full] and targets[peer.full] and not targets["Mira-North"] and not targets["Mira-South"],
        "native whisper targets use full regional names without a synthetic realm")
    owner.e.GetUnitName=nil
    check(owner.ns:PlayerName()==owner.full and owner.ns.Features:Self()==owner.full
        and owner.ns.Model:DisplayName("Mira South-HiddenShard")==peer.full,
        "split name APIs preserve surnames even without the full-name convenience function")
    local invite=v.panels.invite
    owner.click(invite.kinds.personal)
    invite.target:SetText("Mira");owner.click(invite.issue)
    check(not v.pendingCode,"an incomplete regional target is rejected")
    invite.target:SetText("Mira Lake");owner.click(invite.issue)
    local personal=v.pendingCode
    local named=enter("Mira Lake",nil,nil,nil,false,"enUS","Horde",nil,{})
    check(personal and named.ns.Access:Join(personal),"personal invitation accepts a full name without a realm")
    w:Advance(5)
    check(named.ns.Access:Active() and named.ns.Access.name=="Mira Lake","regional named redemption uses the full native whisper target")
    named:logout()
    local alt=enter("Mira West",nil,peer:logout(),nil,false,"enUS","Horde",nil,{realmID=1002})
    w:Advance(15)
    local row=find(owner,alt.full)
    check(alt.ns.Access:Active() and alt.ns.Access:Role()=="twink" and row and row.main==peer.full,
        "a guildless regional alt joins from the saved account with the correct main")
    local profile=alt:logout()
    for _,otherScope in ipairs({{pvp=false},{rp=true},{rp=true,pvp=false},{hardcore=true},{region=1},{faction="Alliance"}}) do
        local other=enter("Mira South","ZDF Fernsehgarten",owner.ns.Copy(profile),nil,false,"enUS",otherScope.faction,nil,otherScope)
        local otherAccess=other.ns.Access
        check(otherAccess.scope and otherAccess.scope~=access.scope and not otherAccess:Active()
            and not otherAccess:Join(invitation) and not other.channel,
            "regional access and invitations remain separate by region, ruleset and faction")
        other:logout()
    end
    owner:logout()
end
do
    local w,_,enter=assert(loadfile("tests/access.lua"))("benchmark")
    local c=enter("Delayed Leader","stories",nil,nil,true,"enUS",false,nil,{})
    local v,a=c.ns.AccessUI,c.ns.Access
    local key=c.ns.Crypto.SHA256("delayed profile fixture")
    w:Advance(22)
    check(not a.loading and not a.session and v.window:IsShown() and a:Status():find("Faction"),
        "the login timeout names the unavailable input")
    c.click(v.nav.create)
    local p=v.panels.create
    p.name:SetText("Delayed Network");p.guilds:SetText("stories\nZDF Fernsehgarten");c.click(p.advanced)
    p.master:SetText(key);c.click(p.create)
    check(not a:Active() and p.master:GetText()==key and v.status:GetText():find("Faction"),
        "access stays locked and the user can retry with the same masked key")
    c.faction="Horde"
    c.click(p.create)
    check(a:Active() and a:Role()=="admin" and a.name==c.full and not a.problem,
        "Create recovers after the initial timeout without a reload")
    local invitation=assert(a:Invite("member"))
    local firstID=a.account.id
    local alt=enter("Delayed Alt",nil,c:logout(),nil,false,"enUS",false,nil,{})
    w:Advance(22)
    alt.faction="Horde"
    check(not alt.ns.Access:Create("Replacement",{"stories"},key) and alt.ns.Access:Active()
        and alt.ns.Access.account.id==firstID and alt.ns.Access:Role()=="twink",
        "late credentials restore a saved membership before allowing replacement")
    alt:logout()
    local peer=enter("Delayed Member","ZDF Fernsehgarten",nil,nil,false,"enUS",false,nil,{})
    w:Advance(22)
    peer.faction="Horde"
    check(peer.ns.Access:Join(invitation) and peer.ns.Access:Active(),"Join retries a timed-out login")
    peer:logout()
    local late=enter("Delayed Guest","stories",nil,nil,false,"enUS",false,nil,{})
    w:Advance(22)
    late.faction="Horde";late:event("PLAYER_ENTERING_WORLD")
    check(late.ns.Access.session and not late.ns.Access.problem and not late.ns.Access:Active(),
        "world entry restores readiness without an automatic enrollment")
    late:logout()
end
print("Closed network: "..checks.." checks passed")
