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
local function login(name,guild,account,roster,fullUI,locale,faction,legacyMinor)
    local c={ns={},playing=true,account=account or {},name=name,full=name.."-TestRealm",guild=guild,zone="Thunder Bluff",tickers={},joins=0,roster=roster or {name}}
    local e=setmetatable({},{__index=_G})
    e._G=e;e.SlashCmdList={};c.e=e
    if legacyMinor then
        assert(not fullUI and legacyMinor>=4 and legacyMinor<=8)
        e.fixtureRoot=".tools/upgrade-0."..legacyMinor..".0/GuildLoom/"
    end
    if locale then e.GetLocale=function() return locale end end
    for _,k in ipairs({"GuildLoomDB","GuildLoomAccess","GuildLoomPersonal","GuildLoomData","GuildLoomRecovery"}) do e[k]=c.account[k] or false end
    e.GetTime=function() return world.time end
    e.GetServerTime=function() return math.floor(world.time+1700000000) end
    e.GetNormalizedRealmName=function() return "TestRealm" end
    c.faction=faction==nil and "Horde" or faction
    e.UnitFactionGroup=function() return c.faction end
    e.UnitFullName=function() return name,"TestRealm" end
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
            assert(distribution=="WHISPER" and target and #data<=240,"private WHISPER only")
            local m={sender=c.full,target=target,data=data,prefix=prefix}
            world.sent[#world.sent+1]=m;world.messages[#world.messages+1]=m
            return 0
        end}
    e.ChatFrameUtil={OpenChat=function(text) c.editor=text end}
    e.DEFAULT_CHAT_FRAME={AddMessage=function(_,m) c.log=m end,GetID=function() return 1 end,AddChannel=function() end}
    e.C_Timer={NewTicker=function(interval,fn)
        c.tickers[#c.tickers+1]={interval=interval,fn=fn,next=world.time+interval}
        return c.tickers[#c.tickers]
    end}
    e.CreateFrame=function()
        return {RegisterEvent=function() end,SetScript=function(_,ev,fn) if ev=="OnEvent" then c.event=fn end end}
    end
    local ns=c.ns
    for _,module in ipairs({"Locale","Core","OfficerAlerts","Crypto","Access","ChatGuard","Emoji","Protocol","Model","RosterSync","Transport","Features","Community","Activities","Services","Alliance"}) do
        local unavailable=legacyMinor and ((module=="OfficerAlerts" and legacyMinor<8) or (module=="Locale" and legacyMinor==4))
        if not unavailable and (fullUI or module~="Emoji") then loadIn(module,e,ns) end
    end
    if fullUI then
        for _,module in ipairs({"UI","EmojiUI","SuiteUI","AllianceUI","MasterKeyUI","AccessUI","Welcome"}) do loadIn(module,e,ns) end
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
        return self.account
    end
    c:event("ADDON_LOADED","GuildLoom")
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
    "client locale is independent of alliance name and credentials")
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
    local c=login("Privacy","stories")
    local api=c.ns.Access
    assert(api:Create("Local",{"stories"},crypto.SHA256("horde profile")))
    local cfg=c.ns.Copy(c.ns.db)
    cfg.contacts={"Old Friend-TestRealm"}
    cfg.sharing={stories={send={zone=false}}}
    assert(c.ns:ApplyConfig(cfg))
    local stored=c:logout()
    local another=login("Other Faction","Guild B",stored,nil,false,nil,"Alliance")
    check(not another.ns.Access:Active(),"factions require separate memberships")
    assert(another.ns.Access:Create("Other",{"Guild B"},crypto.SHA256("alliance profile")))
    check(#another.ns.db.contacts==0,"another network does not inherit contacts")
    local back=login("Privacy","stories",another:logout(),nil,true,nil,false)
    check(not back.ns.Access:Active() and not back.ns.AccessUI.window and not back.channel,"missing faction delays setup and all access")
    back.faction="Horde"
    world:Advance(2)
    check(back.ns.Access:Active() and not back.ns.AccessUI.window and back.ns.Access:Role()=="admin","late faction restores the correct membership without a reload")
    check(back.ns.db.contacts[1]=="Old Friend-TestRealm" and back.ns.db.shareRoster and not back.ns:Allows("stories","zone","send"),
        "settings saved after activation survive a round trip through another faction")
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
print("Closed alliance: "..checks.." checks passed")
