-- Real GL4 access, transport and receiving models. WoW supplies the source
-- roster and sound API through the shared simulated game clients.
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local checks=0
local function check(value,label)
    checks=checks+1
    assert(value,label)
end
local function client(name,guild)
    local c=login(name,guild)
    c.sounds={}
    c.e.PlaySoundFile=function(path,channel)
        c.sounds[#c.sounds+1]={path=path,channel=channel}
        return true
    end
    c.ranks={}
    local info=c.e.GetGuildRosterInfo
    c.e.GetGuildRosterInfo=function(index)
        local full,title,rank,level,class,zone,note,private,online,status,token=info(index)
        local entry=c.ranks[full]
        if entry then title,rank,online=entry.title,entry.rank,entry.online end
        return full,title,rank,level,class,zone,note,private,online,status,token
    end
    return c
end
local function add(c,name,title,rank,online)
    local entry={name=name,title=title,rank=rank,online=online}
    c.roster[#c.roster+1]=name
    c.ranks[name]=entry
    return entry
end
local function visible(c,entry)
    local full=c.ns:CanonicalName(entry.name)
    for _,row in ipairs(c.ns.Model:Rows()) do if row.name==full then return row end end
end
local function publish(c)
    c:event("GUILD_ROSTER_UPDATE")
    world:Advance(7)
end
local function mute(c,value)
    local config=c.ns.Copy(c.ns.db)
    config.officerSound=not value
    local ok,reset=c.ns:ApplyConfig(config)
    check(ok and not reset and c.ns.db.officerSound==(not value),"changing sound preserves the connection")
end
local a=client("Story Scout","stories")
local b=client("Garden Scout","ZDF Fernsehgarten")
local guest=client("Visiting Player",nil)
local existing=add(b,"Already Here","Officer",4,true)
local leader=add(b,"Garden Leader","Guild Master",0,false)
local deputy=add(b,"Garden Deputy","Raider",1,false)
local named=add(b,"Garden Captain","  oFfI  ",5,false)
local member=add(b,"Garden Recruit","Officer Alt",4,false)
local reverse=add(a,"Story Captain","Offizier",5,false)
local owner=a.ns.Access
assert(owner:Create(a.ns.db.label,a.ns.db.guilds,a.ns.Crypto.SHA256("offline officer sync fixture")))
assert(b.ns.Access:Join(assert(owner:Invite("member"))))
assert(guest.ns.Access:Join(assert(owner:Invite("guest",guest.full,1,false,false))))
world:Advance(15)
check(a.ns.db.officerSound==true and b.ns.db.officerSound==true,"officer alerts are enabled by default")
check(owner:Peer(b.full) and b.ns.Access:Peer(a.full),"guilds mutually authenticated")
check(guest.ns.Access:Active() and owner:Peer(guest.full) and not guest.ns.Access:Can("roster"),
    "guest is connected without roster access")
check(visible(a,existing) and visible(b,existing) and not visible(a,leader),"the baseline contains only online members")
check(#a.sounds==0 and #b.sounds==0 and #guest.sounds==0,"initial local and partner rosters are silent")

-- A guild reporter observes people who have never installed the addon.
local start=#world.sent
leader.online=true
publish(b)
check(visible(a,leader) and not owner:Peer(a.ns:CanonicalName(leader.name)),"non-addon guild leader reaches the partner roster")
check(#b.sounds==1 and #a.sounds==1,"rank zero login plays once in both guilds")
check(a.sounds[1].channel=="SFX" and b.sounds[1].channel=="SFX" and a.sounds[1].path==b.sounds[1].path
    and a.sounds[1].path=="Interface\\AddOns\\GuildLoom\\Media\\Achtung.ogg",
    "both clients use the bundled sound on the effects channel")
local replayed=0
for i=start+1,#world.sent do
    local m=world.sent[i]
    if m.sender==b.full and m.target==a.full and m.prefix=="GLM4" then
        local packet=assert(a.ns.Protocol.Decode(m.data))
        if packet.kind=="D" then
            a:event("CHAT_MSG_ADDON",m.prefix,m.data,"WHISPER",m.sender)
            replayed=replayed+1
        end
    end
end
check(replayed>0 and #a.sounds==1,"duplicate compact roster packets do not replay the alert")
publish(b)
check(#a.sounds==1 and #b.sounds==1,"a repeated native roster event is silent")

member.online=true
publish(b)
check(visible(a,member) and #a.sounds==1 and #b.sounds==1,"a rank containing the word officer is not an exact match")
member.rank,member.title=1,"Officer"
publish(b)
check(#a.sounds==1 and #b.sounds==1,"promotion of an online member plays no sound")
leader.online=false
publish(b)
check(not visible(a,leader) and #a.sounds==1 and #b.sounds==1,"officer logout is propagated silently")
leader.online=true
publish(b)
check(visible(a,leader) and #a.sounds==2 and #b.sounds==2,"an observed logout followed by login produces a new alert")

mute(b,true)
deputy.online=true
publish(b)
check(visible(a,deputy) and #b.sounds==2 and #a.sounds==3,"muting the reporter still delivers a rank one login to the listener")
mute(b,false)
publish(b)
check(#b.sounds==2 and #a.sounds==3,"unmuting never replays an observed login")
mute(a,true)
named.online=true
publish(b)
check(visible(a,named) and #a.sounds==3 and #b.sounds==3,"a muted listener still sees a named officer without affecting the reporter")
mute(a,false)
publish(b)
check(#a.sounds==3,"a listener does not replay officers seen while muted")
reverse.online=true
publish(a)
check(visible(b,reverse) and #b.sounds==4 and #a.sounds==4,"a named officer in the first guild reaches the second guild")
check(not b.ns.Access:Can("invite") and not b.ns.Access:Can("manage"),"receiving officer flags grants no network permissions")
check(#guest.sounds==0 and #guest.ns.Model:Rows()==0,"no officer alerts or roster entries for guests without roster permission")

-- A guest with roster access can see online characters but should receive
-- neither the optional officer marker nor the native rank title.
local viewer=client("Guest Viewer",nil)
assert(viewer.ns.Access:Join(assert(owner:Invite("guest",viewer.full,1,true,false))))
world:Advance(15)
check(visible(viewer,leader) and #viewer.sounds==0,"roster-enabled guest receives the initial roster silently")
local nextOfficer=add(b,"New Arrival","Offi",5,true)
publish(b)
check(visible(viewer,nextOfficer) and #viewer.sounds==0 and #a.sounds==5 and #b.sounds==5,
    "only full members hear the fresh officer login")
for _,m in ipairs(world.sent) do
    if m.prefix=="GLM4" and assert(a.ns.Protocol.Decode(m.data)).kind=="D" then
        assert(m.target~=guest.full,"a restricted guest received a roster packet")
        assert(not m.data:find("oFfI",1,true) and not m.data:find("Offizier",1,true),"native rank titles leaked into the roster")
    end
end
check(not visible(viewer,nextOfficer).officer,"the guest's visible roster excludes officer flags")

local config=a.ns.Copy(a.ns.db)
config.shareRoster=false
assert(a.ns:ApplyConfig(config))
local missed=add(b,"During Pause","Officer",5,true)
publish(b)
check(not owner:Peer(b.full) and #a.sounds==5 and #b.sounds==6,"disabling sharing stops remote alerts while local detection continues")
config=a.ns.Copy(a.ns.db)
config.shareRoster=true
assert(a.ns:ApplyConfig(config))
world:Advance(20)
check(owner:Peer(b.full) and visible(a,missed) and #a.sounds==5,
    "resuming roster exchange starts with a silent fresh baseline")

-- A peer that has not advertised support gets the original compact status
-- format. Restoring support updates rank metadata without another login.
local route=b.ns.Transport.peers[a.full]
check(route and route.officerFlags,"the receiver advertised support after signing in")
route.officerFlags=nil
local old=add(b,"Old Client","Officer",1,true)
publish(b)
check(visible(a,old) and not visible(a,old).officer and #a.sounds==5,"ordinary compact rows still work without capability")
b:event("CHAT_MSG_ADDON","GLA4","F|"..b.ns.Access.account.id.."|officer","WHISPER",a.full)
publish(b)
check(visible(a,old).officer and #a.sounds==5,"late capability updates only metadata for people already online")
local cfg=b.ns.Copy(b.ns.db)
cfg.sharing.stories={send={zone=false}}
assert(b.ns:ApplyConfig(cfg))
world:Advance(18)
local hidden=add(b,"No Zone","Officer",1,true)
publish(b)
check(visible(a,hidden) and visible(a,hidden).zone=="" and #a.sounds==6,"zone privacy preserves authorized alerts")
local saved=a:logout()
local reloaded=login(a.name,a.guild,saved)
local played=0
reloaded.e.PlaySoundFile=function() played=played+1;return true end
world:Advance(18)
check(visible(reloaded,hidden) and played==0,"reloaded member hears no greeting for an already online officer")
-- Exercise authenticated roster recovery separately so early invitations
-- and the guest clients above cannot supply alternative routes.
do
    local w,setup=assert(loadfile("tests/access.lua"))("benchmark")
    local left,right=setup(3,10)
    right.roster[3]="Traveler Abroad-OtherRealm"
    right:event("GUILD_ROSTER_UPDATE")
    w:Advance(12)
    local source=right.ns.Transport
    local received=left.ns.Model.snapshots[right.guild:lower()]
    local names={}
    for _,r in ipairs(received.rows) do names[r.name]=true end
    check(names["Garden 2-TestRealm"] and names["Traveler Abroad-OtherRealm"],"compact names keep both local and foreign identities")
    local revision=received.syncID
    w:Advance(32)
    check(left.ns.Model.snapshots[right.guild:lower()]==received and received.syncID~=revision,
        "authenticated heartbeat advances without rebuilding rows")
    right.zones={[2]="New Area"}
    right:event("GUILD_ROSTER_UPDATE")
    source:Publish(left.full)
    local batch=source.queue[1]
    check(batch and right.ns.Protocol.Decode(batch.packets[1]).fields[3]~="0","an established route sends a delta")
    source:DropBatch(1)
    source:Publish(left.full)
    batch=source.queue[1]
    check(batch and right.ns.Protocol.Decode(batch.packets[1]).fields[3]=="0","a locally failed send clears its outbound baseline")
    w:Advance(3)
    check(visible(left,{name="Garden 2"}).zone=="New Area","the next complete delivery repairs a failed send")

    local discovered
    local probe=left.ns.Access.Probe
    left.ns.Access.account.blocked["blocked-testrealm"]=true
    left.ns.Access.Probe=function(self,name)
        if name=="Newcomer-TestRealm" then discovered=true;return true end
        return probe(self,name)
    end
    left.e.C_ChatInfo.GetChannelRosterInfo=function(_,i) return i==1 and "Blocked" or "Newcomer" end
    left.ns.Transport.discoveryCursor=1
    left.ns.Transport:ChannelMembers(true)
    check(discovered,"a blocked channel member cannot prevent discovery of later users")
end
do
    local w,setup,newClient=assert(loadfile("tests/access.lua"))("benchmark")
    local host,partner=setup(3,12)
    local member=newClient("Story 3","stories")
    assert(member.ns.Access:Join(assert(host.ns.Access:Invite("guest",member.full,1,true,false))))
    w:Advance(30)
    local model=member.ns.Model
    check(model:Summary().fresh==2 and #model:Rows()==6,"roster-enabled guest sees both guilds including their own exactly once")
    check(model.snapshots.stories.source=="remote" and not member.ns.Transport.localRows,"a guest cannot become the guild reporter")
    for _,s in pairs(model.snapshots) do
        for _,r in ipairs(s.rows) do check(not r.officer and r.zone=="","guest snapshots exclude zones and officer flags") end
    end
    local previous=model.individuals[member.full:lower()]
    member.e.GetRealZoneText=function() return false end
    member.e.issecretvalue=function(x) return x==false end
    member.e.GetZoneText=function() error("restricted zone must not trigger fallback") end
    member.ns.Access:Presence()
    check(previous and model.individuals[member.full:lower()]==previous,"restricted presence leaves the last valid row intact")
end
-- Verify both the real remote login path and frame lifetime. Mock frames
-- deliberately need explicit OnUpdate calls, just like rendered game frames.
do
    local w,_,newClient=assert(loadfile("tests/access.lua"))("benchmark")
    local listener=newClient("Sun Watch","Sunrise",nil,nil,true)
    local reporter=newClient("Lake Watch","Lakeside")
    local ns=listener.ns
    local owner=ns.Access
    assert(owner:Create("Morning Light",{"Sunrise","Lakeside"},ns.Crypto.SHA256("hud arrival fixture")))
    assert(reporter.ns.Access:Join(assert(owner:Invite("member"))))
    w:Advance(15)
    ns.UI:Refresh()
    local arrivals,hud=ns.HUDArrival,ns.UI.hud
    check(hud:IsShown() and arrivals and not arrivals.frame,"no animation or allocated card on first snapshots")
    check(ns.db.loginAnimations==true,"the HUD shows arrival animations by default")
    ns.db.officerSound=false
    hud.GetRight=function() return 1000 end
    reporter.roster[#reporter.roster+1]="Lake Guest"
    reporter:event("GUILD_ROSTER_UPDATE")
    w:Advance(7)
    local f=assert(arrivals.frame)
    check(f:IsShown() and f.member:IsShown() and not f.crown:IsShown() and f.title:GetText()=="Lake Guest",
        "a regular member arriving via GL4 animates while sounds are muted")
    local tick=assert(f.scripts.OnUpdate)
    tick(f,.25)
    check(f.alpha==1 and f.point[2]==hud and f.point[1]=="RIGHT" and f.point[5]==0,
        "a right-side HUD has a visible inward-facing arrival")
    check(f.wash:IsShown() and f.glow:IsShown() and f:GetWidth()<192 and f:GetHeight()==46,
        "short modern announcements stay compact with a soft icon highlight")
    local memberGlow=f.glow.alpha
    tick(f,3)
    check(not f:IsShown() and not f.scripts.OnUpdate,"fade-out releases all idle updates")
    local leader={name="Sun Leader-TestRealm",class="MAGE",officer=true}
    local ordinary={name="Sun Member-TestRealm",class="MAGE",officer=false}
    local me={name=listener.full,officer=true}
    local function snapshot(t,reporter,...)
        local s={source="local",guild=listener.guild,time=t,reporter=reporter,byName={}}
        for _,r in ipairs({...}) do s.byName[r.name:lower()]=r end
        return s
    end
    local old=snapshot(100,"Sun Watch")
    local many=snapshot(101,"Sun Watch",me,ordinary,leader)
    local function observe(before,after,stamp) ns.OfficerAlerts:Observe(before,after,listener.full,stamp) end
    observe(old,snapshot(101,"Sun Watch",me),101)
    observe(old,snapshot(101,"Other Watch"),101)
    observe(old,many,100+ns.Model.TTL)
    check(not f:IsShown(),"self, repeat rosters and stale baselines do not animate")
    hud.GetRight=function() return 120 end
    observe(old,many,101)
    check(f:IsShown() and f.officer and f.crown:IsShown() and not f.member:IsShown()
        and f.title:GetText()=="Sun Leader" and f.caption:GetText():find("+1",1,true),
        "the same frame prioritizes an officer and counts only other new characters")
    tick(f,.4)
    check(f.point[1]=="LEFT" and f.stars[1]:IsShown() and f.crown:GetWidth()>22,
        "the officer has a golden crown animation with sparks")
    local peak=f.glow.alpha
    check(peak>memberGlow,"an officer's crown receives a stronger entrance glow")
    local duration=f.duration
    observe(old,snapshot(102,"Sun Watch",ordinary),102)
    check(f.officer and f.count==3 and f.elapsed==.4 and f.duration==duration,
        "a rapid burst only changes the count and does not restart the animation")
    tick(f,1)
    check(not f.stars[1]:IsShown() and not f.stars[3]:IsShown(),"one short star burst")
    check(f.glow.alpha<peak,"the glow settles with the crown without a loop")
    ns.db.style="classic"
    ns.UI:Refresh()
    tick(f,.01)
    check(not f.wash:IsShown() and not f.glow:IsShown() and f:GetWidth()==192 and f.lineInset==6,
        "switching to Classic during an arrival restores the original card")
    ns.db.style="modern"
    ns.UI:Refresh()
    tick(f,.01)
    check(f.wash:IsShown() and f.glow:IsShown() and not f.stars[1]:IsShown() and f.count==3,
        "switching back restores the accents without restarting the arrival")
    do
        tick(f,2)
        local original,sounds=ns.Ranks,0
        local lead={name="Raid lead",animation="officer",sound="on"}
        local quiet={name="Trial",animation="off",sound="off"}
        ns.Ranks=setmetatable({For=function(_,name) return name==ordinary.name and lead or quiet end},{__index=original})
        ns.db.officerSound=true
        listener.e.PlaySoundFile=function() sounds=sounds+1;return true end
        observe(old,many,105)
        check(f:IsShown() and f.officer and f.count==1 and f.caption:GetText()=="Raid lead" and sounds==1,
            "a rank can select the special entrance without claiming the officer title")
        check(leader.officer and not ordinary.officer,"rank effects do not change native flags")
        tick(f,4)
        lead.animation="off"
        quiet.animation="normal"
        observe(old,many,108)
        check(f:IsShown() and not f.officer and f.caption:GetText()=="Trial" and sounds==2,
            "an ordinary entrance and a different member's sound are independent")
        tick(f,4)
        quiet.animation="off"
        ns.db.officerSound=false
        observe(old,many,111)
        check(not f:IsShown() and sounds==2,"per-rank animation suppression and global sound mute are honored")
        ns.Ranks=original
    end
    ns.db.loginAnimations=false
    tick(f,.1)
    observe(old,many,104)
    check(not f:IsShown() and not f.scripts.OnUpdate,"turning visuals off stops and suppresses notifications")
    check(arrivals:Preview() and f:IsShown() and f.officer and not ns.db.loginAnimations,
        "a muted preview does not change settings")
    hud:Hide()
    tick(f,.1)
    check(not f:IsShown() and not f.scripts.OnUpdate and not arrivals:Preview(),
        "hidden HUD cannot leave a detached animation")
end
print("Officer sync: "..checks.." checks passed")
