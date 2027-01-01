-- Exercise the guided setup through real buttons, slash commands and account
-- reloads. Only WoW itself is mocked by the shared multi-client fixture.
local world,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
local checks=0
local function check(value,label)
    checks=checks+1
    assert(value,label)
end
local function shown(frame) return frame and frame:IsShown() end
local function closed(c)
    return c.ns.Welcome.step==nil and not shown(c.ns.AccessUI.window)
end
local function command(c,name) c.e.SlashCmdList.GUILDLOOM(name) end
local function press(c,button)
    assert(shown(button),"wizard control is not visible at step "..tostring(c.ns.Welcome.step))
    c.click(button)
end
local function choose(c,path)
    local w,v=c.ns.Welcome,c.ns.AccessUI
    check(w.step=="intro" and shown(v.window),path.." starts in the shared access window")
    check(not c.ns.Access:Active() and not c.channel and c.joins==0,path.." starts disconnected")
    press(c,w[path])
    check(w.step=="options" and shown(v.window),path.." opens appearance and sharing choices")
    return w,v
end
local function advance(c,path)
    local w,v=c.ns.Welcome,c.ns.AccessUI
    press(c,w.next)
    check(w.step==path and shown(v.panels[path]),path.." uses the existing access form")
    return v.panels[path]
end
-- SavedVariables may hold derived credentials. Check for the complete raw input.
local function contains(value,needle,seen)
    if type(value)=="string" then return value:find(needle,1,true)~=nil end
    if type(value)~="table" then return false end
    seen=seen or {}
    if seen[value] then return false end
    seen[value]=true
    for k,v in pairs(value) do
        if contains(k,needle,seen) or contains(v,needle,seen) then return true end
    end
    return false
end

do
    local c=login("Postpone","stories",nil,nil,true,"enUS")
    local w,v=c.ns.Welcome,c.ns.AccessUI
    check(w.step=="intro" and shown(v.window),"first login opens the introduction")
    check(w.logo.texture=="Interface\\AddOns\\GuildLoom\\Media\\GuildLoom.tga","welcome uses the addon list icon")
    check(shown(w.steps[1].nav) and not shown(w.steps[1].text) and shown(w.headline) and not shown(w.logo),
        "Modern shows one heading and the side progress list without duplicate branding")
    press(c,w.steps[3].nav)
    check(w.step=="intro" and c.joins==0,"future steps cannot skip setup")
    press(c,w.explore)
    for i=1,5 do
        check(w.topic==i and shown(w.tour) and w.tips[3].body:GetText()~="" and not shown(v.panels.join),
            "tour topic "..i.." explains features without requesting credentials")
        press(c,w.next)
    end
    check(not w.topic and shown(w.pages.intro) and c.joins==0,"tour returns to the original screen without activating access")
    press(c,w.later)
    world:Advance(2)
    check(closed(c) and not c.ns.Access:Active() and c.joins==0 and #world.sent==0,
        "postponing setup leaves the client disconnected and silent")
    local account=c:logout()
    local separate={GuildLoomAccess={welcome={["otherrealm:Horde"]=true}}}
    local fresh=login("Separate Realm",nil,separate,nil,true,"enGB")
    check(fresh.ns.Welcome.step=="intro","dismissing on a different realm never suppresses first login")
    fresh:logout()
    c=login("Postpone Alt",nil,account,nil,true,"deDE")
    w,v=c.ns.Welcome,c.ns.AccessUI
    check(closed(c) and not c.ns.Access:Active(),"postponing survives a character and language change")
    local parent=c.e.UIParent
    parent:SetSize(640,420)
    for _,alias in ipairs({"welcome","setup","help","hilfe"}) do
        command(c,alias)
        check(w.step=="intro" and shown(v.window),alias.." reopens a postponed setup")
        local window=v.window
        command(c,alias)
        check(v.window==window and shown(window),"repeating "..alias.." reuses the same access window")
        local scale=v.window:GetEffectiveScale()
        check(scale>0 and v.window:GetWidth()*scale<=parent:GetWidth()+.01
            and v.window:GetHeight()*scale<=parent:GetHeight()+.01,"wizard fits a narrow UI")
        press(c,w.later)
        check(closed(c),alias.." closes cleanly")
    end
    command(c,"access")
    check(w.step==nil and shown(v.window) and shown(v.panels.join),"access still opens the ordinary join form")
    press(c,v.guideButton)
    check(w.step=="intro" and not shown(v.guideButton),"access provides a direct route back to the guide")
    choose(c,"join")
    press(c,w.themes.classic)
    press(c,w.sharing)
    check(c.ns.db.style=="modern" and c.ns.db.shareRoster and v.window.backdrop.edgeSize==12,
        "style preview does not save unfinished choices")
    check(not shown(w.steps[2].nav) and shown(w.steps[2].text) and shown(w.logo)
        and not shown(w.headline) and v.window:GetWidth()==860,
        "Classic restores the compact guide and horizontal steps")
    press(c,w.back)
    check(w.step=="intro" and not c.channel,"back from preferences lets a player change paths")
    press(c,w.join)
    local panel=advance(c,"join")
    local draft="UNSUBMITTED-PRIVATE-INVITATION"
    panel.code:SetText(draft)
    local saved=c:logout()
    check(not contains(saved,draft),"logging out never saves a pending invitation field")
end

do
    local c=login("Preview Logout","stories",nil,nil,true,"enUS")
    choose(c,"create")
    local form=advance(c,"create")
    local key=c.ns.Crypto.SHA256("temporary logout test")
    press(c,form.advanced)
    form.master:SetText(key);press(c,form.showKey)
    local saved=c:logout()
    check(form.master:GetText()=="" and not shown(form.preview) and form.preview:GetText()=="" and not contains(saved,key),
        "logout clears the revealed key and the original without persisting either field")
end

local owner=login("Welcome Leader","stories",nil,nil,true,"enUS")
local master=owner.ns.Crypto.SHA256("offline welcome wizard test")
local invitation
do
    local w,v=choose(owner,"create")
    local form=advance(owner,"create")
    check(form.master.password and form.name:GetText()=="" and form.guilds:GetText()=="stories" and not shown(form.master),
        "creator starts with their own guild and can choose a private key")
    form.name:SetText("Welcome Network")
    form.guilds:SetText("stories\nZDF Fernsehgarten")
    press(owner,form.advanced)
    form.master:SetText(master)
    press(owner,form.showKey)
    press(owner,w.back)
    check(w.step=="options" and form.master:GetText()=="" and not shown(form.preview) and form.preview:GetText()=="" and not owner.ns.Access:Active(),
        "going back clears the master key without creating a network")
    press(owner,w.themes.classic)
    press(owner,w.themes.horizon)
    press(owner,w.themes.ember)
    check(w.theme=="ember" and shown(w.themes.ember.check) and owner.ns.db.theme=="horizon",
        "the warm preview is local to the guide")
    press(owner,w.themes.obsidian)
    check(w.theme=="obsidian" and w.style=="modern" and v.window.loomPalette.bg[1]<.05
        and owner.ns.UI.Widgets.theme().bg[1]>.10,"the black guide preview leaves the HUD on its saved palette")
    form=advance(owner,"create")
    press(owner,form.advanced)
    form.master:SetText(master)
    press(owner,form.showKey)
    press(owner,w.steps[2].nav)
    check(w.step=="options" and form.master:GetText()=="" and form.preview:GetText()=="" and not shown(form.preview),
        "returning through the Modern sidebar clears the master input and visible copy")
    form=advance(owner,"create")
    press(owner,form.advanced)
    form.master:SetText(master:sub(1,63))
    press(owner,form.create)
    check(w.step=="create" and owner.joins==0 and not owner.ns.Access:Active(),
        "invalid master key leaves the creator disconnected and able to retry")
    form.master:SetText(master)
    press(owner,form.create)
    check(owner.ns.Access:Role()=="admin" and w.step=="invite" and shown(v.panels.invite),
        "creating a network advances to the real invitation form")
    check(form.master:GetText()=="" and owner.ns.db.style=="modern" and owner.ns.db.theme=="obsidian",
        "creation clears the key and keeps the selected style and theme")
    local invite=v.panels.invite
    check(not shown(invite.input) and not shown(invite.days),"reusable keys have no character or duration fields")
    check(shown(invite.guildInfo) and invite.marker:GetText()==owner.ns.GuildJoin:Marker() and shown(invite.selectMarker),
        "organizers see the public marker for their own guild, separate from invitations")
    press(owner,w.kinds.guest)
    check(shown(invite.input) and shown(invite.days) and shown(invite.roster) and shown(invite.events),"guest invitation shows all guest options")
    press(owner,w.kinds.personal)
    check(shown(invite.input) and not shown(invite.days) and not shown(invite.roster),"personal invitation only requests a name")
    press(owner,w.kinds.member)
    press(owner,v.panels.invite.issue)
    check(v.pendingCode and not shown(v.copy),"the member invitation stays private until requested")
    press(owner,v.panels.invite.reveal)
    invitation=v.copy.edit:GetText()
    check(shown(v.copy) and v.copy.heading:GetText()==owner.ns.L["Reusable guild key"] and v.copy.edit.highlighted
        and invitation:sub(1,4)=="GL4." and not contains(invite.marker:GetText(),invitation),"the creator can copy a real invitation")
    v.copy:Hide()
    press(owner,w.next)
    check(w.step=="finish" and not shown(v.copy) and v.copy.edit:GetText()=="","finishing hides and clears the invitation")
    press(owner,w.roster)
    check(closed(owner) and shown(owner.ns.UI.window),"the final roster action opens the network roster")
    owner.ns.UI.window:Hide()
    command(owner,"setup")
    press(owner,w.chat)
    check(closed(owner) and owner.editor=="/7 ","chat shortcut opens a native draft")
    command(owner,"setup")
    press(owner,w.hub)
    check(closed(owner) and shown(owner.ns.SuiteUI.window) and owner.ns.SuiteUI.tab=="groups","hub shortcut opens the group finder")
    owner.ns.SuiteUI.window:Hide()
    command(owner,"setup")
    press(owner,w.settings)
    check(closed(owner) and shown(owner.ns.UI.settingsFallback),"settings shortcut opens the configuration window")
    press(owner,owner.ns.UI.settings.diagnose)
    check(not shown(owner.ns.UI.settingsFallback) and shown(owner.ns.NetworkUI.window) and
        owner.ns.NetworkUI.active=="diagnose","settings lead directly to channel and roster diagnostics")
    owner.ns.NetworkUI.window:Hide()
    command(owner,"setup")
    press(owner,w.more)
    check(w.step=="invite" and owner.ns.Access:Can("invite"),"an organizer can return to invitations")
    press(owner,w.next)
    press(owner,w.done)
end

do
    local c=login("Welcome Member","ZDF Fernsehgarten",nil,nil,true,"deDE")
    local w,v=choose(c,"join")
    local form=advance(c,"join")
    check(form.code.password and form.join.label:GetText()=="Beitreten","the German join form masks invitations")
    form.code:SetText(invitation)
    press(c,w.back)
    check(w.step=="options" and form.code:GetText()=="" and not c.ns.Access:Active(),
        "going back clears the invitation without redeeming it")
    press(c,w.themes.classic)
    press(c,w.hud)
    press(c,w.sharing)
    form=advance(c,"join")
    form.code:SetText(invitation.."0")
    press(c,form.join)
    check(not c.ns.Access:Active() and w.step=="join" and not c.channel and v.status:GetText()~="",
        "invalid invitation shows an error without advancing or connecting")
    check(form.code:GetText()=="" and not contains(v.status:GetText(),invitation),"failed redemption clears the private input")
    form.code:SetText(invitation:sub(1,70).." \r\n"..invitation:sub(71))
    press(c,form.join)
    check(c.ns.Access:Role()=="member" and w.step=="finish" and form.code:GetText()=="",
        "a privately pasted line-wrapped invitation joins with a cleared input")
    check(c.ns.db.style=="classic" and c.ns.db.hud==false and c.ns.db.shareRoster==false
        and not shown(c.ns.UI.hud),"the confirmed member choices apply to the live UI")
    world:Advance(5)
    check(not c.ns.Access:Peer(owner.full) and not owner.ns.Access:Peer(c.full),
        "disabled sharing prevents peer discovery on the first connection")
    press(c,w.done)
    check(closed(c) and c.ns.Access:Active(),"Done closes the wizard without disconnecting")
    local channel=c.channel
    command(c,"welcome")
    check(w.step=="finish" and shown(v.window) and c.channel==channel and c.ns.Access:Role()=="member",
        "replaying setup opens the final step without changing the existing connection")
    press(c,w.explore)
    press(c,w.tabs[5])
    check(w.topic==5 and not shown(w.pages.finish) and c.channel==channel,"member can jump to a topic without reconnecting")
    press(c,w.back)
    check(not w.topic and shown(w.pages.finish) and not shown(w.more),"tour returns to the same member shortcuts")
    press(c,w.done)
    command(c,"access")
    check(w.step==nil and shown(v.panels.members),"ordinary member management stays available after setup")
    local account=c:logout()
    check(not contains(account,invitation),"the original invitation text is not saved with account settings")
    local alt=login("Welcome Alt",nil,account,nil,true,"enUS")
    check(closed(alt) and alt.ns.Access:Role()=="twink","an authorized guildless alt bypasses setup")
    check(alt.ns.db.style=="classic" and alt.ns.db.hud==false and alt.ns.db.shareRoster==false,
        "style, HUD visibility and sharing persist across characters and languages")
    alt:logout()
end

do
    -- The same guild invitation must also work in the other guild, even if
    -- the issuer has logged out and WoW is still loading guild information.
    owner.playing=false
    local c=login("Another Member","stories",nil,nil,true,"enUS")
    local w,v=choose(c,"join")
    local form=advance(c,"join")
    local readGuild=c.e.GetGuildInfo
    c.e.IsInGuild=function() return true end
    c.e.GetGuildInfo=function() return nil end
    form.code:SetText(invitation)
    press(c,form.join)
    check(w.step=="join" and not form.guild:IsEnabled() and not form.join:IsEnabled() and form.code:GetText()==""
        and v.status:GetText()==c.ns.L["Waiting for WoW to load your guild. Keep this window open."],
        "reusable invitation redemption waits for the guild locally and suppresses duplicate requests")
    c.e.GetGuildInfo=readGuild
    world:Advance(3)
    check(c.ns.Access:Role()=="member" and w.step=="finish","a second guild can reuse the same invitation while the issuer is offline")
    c:logout()
    owner.playing=true
end

do
    local c=login("Delayed Reply",nil,nil,nil,true,"deDE")
    local code=assert(owner.ns.Access:Invite("personal",c.full))
    owner.playing=false
    local w,v=choose(c,"join")
    local form=advance(c,"join")
    form.code:SetText(code)
    press(c,form.join)
    check(not w.back:IsEnabled() and not form.join:IsEnabled() and w.step=="join","waiting prevents duplicate submissions")
    world:Advance(62)
    check(w.step=="join" and not c.channel and form.join:IsEnabled() and w.back:IsEnabled()
        and v.status:GetText()==c.ns.Access:Status(),"timeout leaves the player on the same form with a retry")
    owner.playing=true
    form.code:SetText(code)
    press(c,form.join)
    world:Advance(4)
    check(w.step=="finish" and c.ns.Access:Active(),"retry after issuer reconnects completes setup")
    c:logout()
end

do
    local c=login("Cancel Request",nil,nil,nil,true,"enUS")
    local code=assert(owner.ns.Access:Invite("personal",c.full))
    local w,v=choose(c,"join")
    local form=advance(c,"join")
    form.code:SetText(code)
    press(c,form.join)
    check(w.step~="finish" and not c.ns.Access:Active(),"a named request waits for the issuer")
    v.window:Hide()
    world:Advance(3)
    check(closed(c) and not c.ns.Access:Active() and c.joins==0,
        "closing setup invalidates a request before the issuer's delayed reply arrives")
    check(not contains(c:logout(),code),"canceling a named request leaves no saved input")
end

do
    local c=login("Direct Cancel",nil,nil,nil,true,"enUS")
    local code=assert(owner.ns.Access:Invite("personal",c.full))
    command(c,"access")
    local v=c.ns.AccessUI
    local form=v.panels.join
    form.code:SetText(code)
    press(c,form.join)
    check(c.ns.Access.pending and not form.join:IsEnabled() and not v.nav.create:IsEnabled()
        and not c.ns.Access:Join(code),"direct access prevents duplicate submissions and conflicting setup")
    v.window:Hide()
    world:Advance(3)
    check(not c.ns.Access.pending and closed(c) and not c.ns.Access:Active() and not c.channel,
        "closing direct access cancels the request before a delayed response arrives")
    command(c,"access")
    check(form.join:IsEnabled() and v.nav.create:IsEnabled(),"direct access is usable after cancel")
    c.locked=true
    form.code:SetText(assert(owner.ns.Access:Invite("personal",c.full)))
    press(c,form.join)
    world:Advance(61)
    check(not c.ns.Access.pending and form.join:IsEnabled() and not c.ns.Access:Active()
        and v.status:GetText()==c.ns.Access:Status(),"lockdown does not extend an outstanding confirmation")
    c:logout()
end

do
    local guest=login("Welcome Guest",nil,nil,nil,true,"enUS")
    local code=assert(owner.ns.Access:Invite("guest",guest.full,1,false,false))
    local w=choose(guest,"join")
    local form=advance(guest,"join")
    form.code:SetText(code)
    press(guest,form.join)
    check(w.step~="finish" and not guest.ns.Access:Active(),"a pending named invitation cannot complete setup")
    world:Advance(4)
    check(guest.ns.Access:Role()=="guest" and w.step=="finish","issuer confirmation advances the guest asynchronously")
    check(not shown(w.roster) or not w.roster:IsEnabled(),"a guest without roster permission cannot open the roster")
    press(guest,w.done)
    command(guest,"setup")
    check(w.step=="finish" and (not shown(w.roster) or not w.roster:IsEnabled()),
        "replaying setup preserves guest restrictions")
    press(guest,w.done)
    check(closed(guest) and not shown(guest.ns.UI.window),"guest completion does not expose a roster")
    guest:logout()
    local saved=owner:logout()
    check(not contains(saved,master) and not contains(saved,invitation),
        "the creator's saved data excludes raw master and invitation inputs")
end

do
    local c=login("Skip Invitations","stories",nil,nil,true,"enUS")
    local w,v=choose(c,"create")
    local form=advance(c,"create")
    form.name:SetText("Skip Network")
    press(c,form.advanced)
    form.master:SetText(c.ns.Crypto.SHA256("offline skip test"))
    press(c,form.create)
    check(w.step=="invite" and not v.pendingCode,"creating a network does not issue a key automatically")
    press(c,w.next)
    check(w.step=="finish" and not v.pendingCode and c.ns.Access:Role()=="admin",
        "skipping invitations leaves the network active")
    press(c,w.done)
    c:logout()
end

do
    -- Simulate a pre-wizard account with valid credentials and no wizard history.
    local leader,member=setup(1,"upgrade")
    local returning=login(member.name,member.guild,member:logout(),nil,true,"enUS")
    check(returning.ns.Access:Active() and closed(returning),"an existing account needs no setup after upgrading")
    local alt=login("Upgrade Alt",nil,leader:logout(),nil,true,"deDE")
    check(alt.ns.Access:Role()=="twink" and closed(alt),"a guildless alt can be the first login after upgrading")
    alt:logout()
    returning:logout()
end
-- Drive the private key workflow with deterministic fixture input. This
-- checks control flow and data boundaries, not the strength of real input.
for _,locale in ipairs({"enUS","deDE"}) do
    local c=login("New Organizer","Night Watch",nil,nil,true,locale)
    local w,v=choose(c,"create")
    if locale=="deDE" then press(c,w.themes.classic) end
    local n=0
    c.e.GetCursorPosition=function() n=n+1;return 40+n*19%580,60+n*17%193 end
    c.e.GetTimePreciseSec=function() return 10+n*.031 end
    local p=advance(c,"create")
    local a=p.auto
    local function move(frame,count)
        for i=1,count do
            if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,.031) end
        end
    end
    check(shown(a) and not shown(p.master) and p.name:GetText()=="" and p.guilds:GetText()==c.guild,
        "a new organizer sees only the guild of their current character")
    move(a,5)
    check(n==0 and a.percent==0,"no automatic collection outside the visible creation form")
    press(c,p.create)
    check(v.error and not c.ns.MasterKeyUI.dialog,"name validation precedes generation")
    p.name:SetText("Night Sky")
    p.guilds:SetText("Another Guild");press(c,p.create)
    check(v.error and not c.ns.MasterKeyUI.dialog,"the guild list must include the creator's current guild")
    p.guilds:SetText(c.guild)
    p.hovered=true
    move(a,32)
    check(a.percent>0 and not c.ns.Access:Active(),"only in-form movement advances preparation")
    press(c,p.advanced)
    check(not a.scripts.OnUpdate and not shown(a) and shown(p.master),"manual entry discards automatic collection")
    p.master:SetText(c.ns.Crypto.SHA256("fixture manual entry"));press(c,p.showKey)
    press(c,p.advanced)
    check(p.master:GetText()=="" and p.preview:GetText()=="" and not shown(p.preview) and a.percent==0,
        "switching back removes both manual copies and starts fresh")
    local submitted
    local access=c.ns.Access
    local create=access.Create
    function access:Create(name,guilds,key)
        submitted=key
        return create(self,name,guilds,key)
    end
    if locale=="enUS" then
        move(a,300)
        check(a.percent==100 and not a.scripts.OnUpdate and not submitted and not access:Active(),
            "a ready key waits for an explicit create action")
        press(c,p.create)
        check(not c.ns.MasterKeyUI.dialog,"a prepared key needs no extra dialog")
    else
        move(a,128)
        press(c,p.create)
        local d=c.ns.MasterKeyUI.dialog
        check(shown(d) and not shown(d.start) and not d.apply:IsEnabled() and d.percent==50 and not a.scripts.OnUpdate,
            "the existing pad resumes partial input without a second start button")
        d.pad.hovered=true
        move(d,128)
        check(d.apply:IsEnabled() and not submitted and not d.scripts.OnUpdate,"completion never submits on its own")
        press(c,d.cancel)
        check(not shown(d) and not d.submit and not submitted and not a.scripts.OnUpdate,"cancel discards progress and the pending creation")
        press(c,p.create)
        check(d.percent==0 and d.scripts.OnUpdate,"the creation action restarts a canceled pad")
        move(d,256)
        press(c,d.apply)
    end
    check(submitted and #submitted==64 and access:Role()=="admin" and w.step=="invite"
        and access.account.label=="Night Sky" and #access.account.guilds==1 and access.account.guilds[1]==c.guild,
        "name and current guild suffice for a real single-guild network")
    check(p.master:GetText()=="" and not contains(c:logout(),submitted),"automatic creation never saves a raw key")
end
for _,locale in ipairs({"enUS","deDE"}) do
    local c=login("Local Owner","stories",nil,nil,true,locale)
    local w,v=choose(c,"create")
    if locale=="deDE" then press(c,w.themes.classic) end
    local p=advance(c,"create")
    p.name:SetText("Local Network")
    press(c,p.create)
    check(not c.ns.Access:Active() and not c.ns.MasterKeyUI.dialog and not p.auto.scripts.OnUpdate
        and p.auto.hint:GetText()~="","no automatic clock or pseudo-random fallback without the precise timer")
    press(c,p.advanced)
    local previous=c.ns.Crypto.SHA256("fixture before generation")
    p.master:SetText(previous)
    press(c,p.generate)
    local d=c.ns.MasterKeyUI.dialog
    check(shown(d) and not d.scripts.OnUpdate and not d.apply:IsEnabled(),"opening alone never samples the cursor")
    check(d:GetFrameLevel()>p.generate:GetFrameLevel(),"key dialog covers the setup controls")
    local edge=0
    for _,button in ipairs({d.cancel,d.start,d.apply}) do
        local _,x,y=button:GetPoint()
        local _,_,padY=d.pad:GetPoint()
        check(button.parent==d.pad.parent and x>=edge and x+button:GetWidth()<=button.parent:GetWidth()
            and -y>=-padY+d.pad:GetHeight() and -y+button:GetHeight()<=button.parent:GetHeight(),
            "generator actions stay below the pad without covering each other or the instructions")
        edge=x+button:GetWidth()
    end
    press(c,d.start)
    check(not d.apply:IsEnabled() and not d.scripts.OnUpdate,"missing timing API never falls back to weak values")
    press(c,d.cancel)
    check(p.master:GetText()==previous and not shown(d),"cancel keeps the previous key")
    local n,t=0,10
    c.e.GetCursorPosition=function() n=n+1;return 40+n*19%580,60+n*17%193 end
    c.e.GetTimePreciseSec=function() t=t+.031;return t end
    local function fill()
        press(c,d.start)
        d.pad.hovered=true
        for i=1,300 do if d.scripts.OnUpdate then d.scripts.OnUpdate(d,.031) end end
        check(d.apply:IsEnabled() and not d.result and not d.session,"the dialog holds no raw key or input history")
        check(not d.scripts.OnUpdate and d.percent==100,"completion stops collection")
    end
    press(c,p.generate);press(c,d.start)
    d.scripts.OnUpdate(d,.1)
    check(n==0,"no collection outside the pad")
    d.pad.hovered=true
    local cursor=c.e.GetCursorPosition
    c.e.GetCursorPosition=function() return 125,200 end
    for i=1,300 do d.scripts.OnUpdate(d,.05) end
    check(d.percent==0 and not d.apply:IsEnabled(),"idle input cannot generate a key")
    c.e.GetCursorPosition=function() error("restricted") end
    d.scripts.OnUpdate(d,.05)
    check(not d.apply:IsEnabled() and not d.scripts.OnUpdate,"unavailable cursor data stops collection")
    press(c,d.cancel)
    c.e.GetCursorPosition=cursor
    press(c,p.generate);press(c,d.start)
    d.scripts.OnUpdate(d,91)
    check(not d.scripts.OnUpdate and not shown(d) and p.master:GetText()==previous and v.status:GetText()~="","timeout reports the canceled session and preserves the input")
    press(c,p.generate);press(c,d.start)
    c.e.GetCursorPosition=function() n=n+1;return n*4,120 end
    for i=1,300 do d.scripts.OnUpdate(d,.03) end
    check(not d.result and not d.apply:IsEnabled(),"a straight sweep is insufficient")
    press(c,d.cancel)
    c.e.GetCursorPosition=cursor
    press(c,p.generate)
    fill()
    press(c,d.cancel)
    check(not d.apply:IsEnabled() and not d.target and p.master:GetText()==previous,"a ready key is discarded on cancellation")
    press(c,p.generate)
    fill()
    check(not c.ns.Access:Active() and c.joins==0 and p.master:GetText()==previous,
        "generation is local and never submits or overwrites the form by itself")
    press(c,d.apply)
    local key=p.master:GetText()
    check(#key==64 and key:match("^[0-9a-f]+$") and key~=previous and p.master.password and not shown(d),
        "apply fills only the masked field with a fresh master key")
    press(c,p.showKey)
    check(p.master.password and not shown(p.master) and shown(p.preview) and p.preview.displayed==key
        and p.preview.focused and p.preview.highlighted and not p.preview.passwordConfigured,"explicit reveal selects the actual generated key for backup")
    press(c,p.showKey)
    check(p.master.password and not c.ns.Access:Active(),"hide restores masking")
    press(c,p.showKey)
    p.name:SetFocus()
    check(shown(p.master) and p.master.password and not shown(p.preview) and p.preview:GetText()==""
        and v.status:GetText()=="","moving focus away masks the key and clears the copy hint")
    local guilds=p.guilds:GetText()
    p.guilds:SetText("Different Guild")
    press(c,p.showKey)
    press(c,p.create)
    check(not c.ns.Access:Active() and p.master:GetText()==key and p.master.password and p.preview:GetText()=="" and not shown(p.preview),
        "a recoverable guild mismatch keeps the key masked for retry")
    p.guilds:SetText(guilds)
    press(c,p.create)
    check(w.step=="invite" and c.ns.Access:Role()=="admin" and p.master:GetText()=="","generated key works in the normal create flow")
    v:Close();command(c,"access");press(c,v.nav.rotate)
    local r=v.panels.rotate
    local oldID=c.ns.Access.account.id
    r.master:SetText(key);press(c,r.apply);press(c,r.apply)
    check(not v.rotateKey and r.master:GetText()==key and r.master.password and c.ns.Access.account.id==oldID,
        "rejected rotation leaves the key masked and requires fresh confirmation")
    r.master:SetText(previous);press(c,r.apply)
    press(c,r.generate)
    fill()
    press(c,d.apply)
    local replacement=r.master:GetText()
    check(r.master.password and not v.rotateKey and replacement~=key and replacement~=previous,"a generated replacement resets pending confirmation")
    press(c,r.showKey)
    check(r.preview.displayed==replacement and r.preview.focused and r.preview.highlighted and r.master.password,
        "generated rotation key is visible only in its selected copy")
    press(c,r.apply)
    check(v.rotateKey==replacement and c.ns.Access.account.id==oldID,"preparation preserves the current network")
    press(c,r.apply)
    check(c.ns.Access.account.id~=oldID and not v.rotateKey,"only confirmation rotates credentials")
    press(c,v.nav.rotate);press(c,r.generate);press(c,d.start)
    v:Close()
    check(not d.scripts.OnUpdate and not d.session and not shown(d),"close stops active collection")
    command(c,"access");press(c,v.nav.rotate);press(c,r.generate)
    fill()
    local saved=c:logout()
    check(not d.apply:IsEnabled() and not shown(d) and not contains(saved,key) and not contains(saved,replacement),
        "logout clears the dialog and no raw keys are persisted")
end
print("Welcome wizard: "..checks.." checks passed (mock clients)")
