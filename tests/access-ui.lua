-- Access screens run against the public Access API contract, with no keys sent.
local checks=0
local unpack=unpack or table.unpack
local function check(value,label) checks=checks+1;assert(value,label) end
local function loadIn(name,env,ns)
    local chunk,err
    if setfenv then chunk,err=loadfile("GuildLoom/"..name..".lua");if chunk then setfenv(chunk,env) end
    else chunk,err=loadfile("GuildLoom/"..name..".lua","t",env) end
    assert(chunk,err);chunk("GuildLoom",ns)
end
local function fixture(style)
    local objects,M={},{}
    local function object(kind,parent)
        local f=setmetatable({kind=kind,parent=parent,scripts={},shown=true,enabled=true,width=0,height=0,scale=1,value=0},{__index=M});objects[#objects+1]=f;return f
    end
    for _,key in ipairs({"SetAutoFocus","SetJustifyH","SetClampedToScreen","SetMovable","EnableMouse","EnableMouseWheel","RegisterForDrag","RegisterForClicks","StartMoving","StopMovingOrSizing","SetAllPoints","SetFrameStrata","Raise","SetOrientation","SetValueStep","SetObeyStepOnDrag","SetNumeric","SetTextInsets","RegisterEvent"}) do M[key]=function() end end
    function M:SetAlpha(value) self.alpha=value end
    function M:SetFrameLevel(level) self.level=level end
    function M:GetFrameLevel() return self.level or (self.parent and self.parent:GetFrameLevel()+1 or 0) end
    function M:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function M:SetFont(font,size,flags)
        assert(type(font)=="string" and size>0,"invalid font")
        if self.kind=="EditBox" then assert(type(flags)=="string","bad argument #3 to 'SetFont' (flags expected)") end
        self.font,self.fontSize=font,size
        return true
    end
    function M:SetWordWrap(value) self.wrap=value end
    function M:SetNonSpaceWrap(value) self.nonspace=value end
    function M:SetMaxLetters(value) self.maxLetters=value end
    function M:SetMaxBytes(value) self.maxBytes=value end
    function M:SetMultiLine(value) self.multiline=value end
    -- Simulate a client that does not repaint existing glyphs when
    -- SetPassword changes. Reading GetText still returns the true value.
    function M:SetPassword(value) self.password=value;self.passwordConfigured=true end
    function M:SetText(value)
        self.text=tostring(value or "")
        if self.maxLetters then self.text=self.text:sub(1,self.maxLetters) end
        self.displayed=self.password and string.rep("*",#self.text) or self.text
        if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end
    end
    function M:GetText() return self.text or "" end
    function M:SetTextColor(...) self.color={...} end
    function M:SetPoint(...) self.point={...} end
    function M:GetPoint() return unpack(self.point) end
    function M:ClearAllPoints() self.point=nil end
    function M:SetWidth(v) self.width=v end
    function M:SetHeight(v) self.height=v end
    function M:SetSize(w,h) self.width,self.height=w,h end
    function M:GetWidth() return self.width end
    function M:GetHeight() return self.height end
    function M:SetScale(v) self.scale=v end
    function M:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
    function M:SetBackdrop(v) self.backdrop=v end
    function M:SetBackdropColor(...) self.bg={...} end
    function M:SetBackdropBorderColor(...) self.border={...} end
    function M:SetScript(name,callback) self.scripts[name]=callback end
    function M:SetShown(v) if v then self:Show() else self:Hide() end end
    function M:Show() local change=not self.shown;self.shown=true;if change and self.scripts.OnShow then self.scripts.OnShow(self) end end
    function M:Hide() local change=self.shown;self.shown=false;if change and self.scripts.OnHide then self.scripts.OnHide(self) end end
    function M:IsShown() return self.shown end
    function M:IsMouseOver() return self.hovered==true end
    function M:SetEnabled(v) self.enabled=v==true end
    function M:IsEnabled() return self.enabled end
    local focused
    function M:SetFocus()
        if focused and focused~=self then focused:ClearFocus() end
        focused=self;self.focused=true
    end
    function M:ClearFocus()
        if focused~=self then return end
        focused=nil;self.focused=false
        if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
    end
    function M:HighlightText() self.highlighted=true end
    function M:SetScrollChild(v) self.child=v end
    function M:SetVerticalScroll(v) self.scroll=v end
    function M:GetVerticalScroll() return self.scroll or 0 end
    function M:GetVerticalScrollRange() return math.max(0,(self.child and self.child.height or 0)-self.height) end
    function M:SetMinMaxValues(a,b) self.minimum,self.maximum=a,b end
    function M:SetValue(v) self.value=v end
    function M:SetThumbTexture() self.thumb=object("Texture",self) end
    function M:GetThumbTexture() return self.thumb end
    function M:SetColorTexture(...) self.color={...} end
    function M:SetTexture(path) self.texture=path end
    function M:SetVertexColor(...) self.color={...} end
    function M:SetCheckedTexture() end
    function M:SetChecked(v) self.checked=v end
    function M:GetChecked() return self.checked end
    function M:SetParent(v) self.parent=v end
    function M:CreateFontString() return object("FontString",self) end
    function M:CreateTexture() return object("Texture",self) end
    function M:GetUnboundedStringWidth() return #(self:GetText())*(self.fontSize or 12)*.55 end
    function M:GetStringWidth() return self:GetUnboundedStringWidth() end
    function M:GetStringHeight() local _,n=self:GetText():gsub("\n","");return math.max(n+1,math.ceil(#self:GetText()/70))*16 end
    local env=setmetatable({},{__index=_G});env._G=env
    env.UIParent=object("Frame");env.UIParent:SetSize(1024,720)
    env.CreateFrame=function(kind,_,parent) return object(kind,parent) end
    env.UISpecialFrames={};env.GetTime=function() return 100 end;env.GetServerTime=function() return 1000000 end
    env.GetNormalizedRealmName=function() return "TestRealm" end
    env.GetGuildInfo=function() return "Night Watch" end
    env.Settings=false;env.Minimap=false;env.GuildLoomDB=false;env.GuildLoomPersonal=false
    if style=="frames" then return env end
    local ns={};loadIn("Locale",env,ns); loadIn("Core",env,ns);ns.db=dofile("tests/network-fixture.lua")(ns.Copy(ns.DEFAULTS));ns.db.style=style
    loadIn("Model",env,ns)
    ns.ApplyConfig=function(self,candidate) self.applied=ns.Copy(candidate);self.db=ns.Copy(candidate);return true,false end
    local state={active=false,role=nil,calls={},pending=false,members={{name="Captain-TestRealm",main="Captain-TestRealm",role="admin",expires=0,blocked=false},{name="Friend-TestRealm",main="Captain-TestRealm",role="twink",expires=1001000,blocked=false}}}
    state.chat=0;env.DEFAULT_CHAT_FRAME={AddMessage=function() state.chat=state.chat+1 end}
    env.ChatFrameUtil={OpenChat=function() state.chat=state.chat+1 end}
    ns.Access={Active=function() return state.active end,Role=function() return state.role end,
        Status=function() return state.active and "Active" or "Access blocked" end,
        Can=function(_,cap) return state.active and ((cap=="invite" or cap=="block") and (state.role=="admin" or state.role=="officer") or cap=="manage" and state.role=="admin" or (cap=="roster" or cap=="events") and state.role~="guest") end,
        Members=function() state.reads=(state.reads or 0)+1;return ns.Copy(state.members) end}
    local function count(name,...) state.calls[name]=state.calls[name] or {};state.calls[name][#state.calls[name]+1]={...} end
    state.marker="[GuildLoom:0123456789abcdef:Captain-TestRealm]"
    ns.GuildJoin={Pause=function() count("GuildPause") end,Marker=function() return state.marker end,Retry=function() count("GuildRetry");return false,"No guild marker." end}
    function ns.Access:Create(...) count("Create",...);state.active=true;state.role="admin";return true,"Network created." end
    function ns.Access:Join(code) count("Join",code);if code=="invalid" then return nil,"Invalid key." end;if not state.pending then state.active=true;state.role="member" end;return true,state.pending and "Waiting for the issuer." or "Joined." end
    function ns.Access:Rotate(key) count("Rotate",key);return true,"Rotated." end
    function ns.Access:Leave() count("Leave");state.active=false;state.role=nil;return true,"Left." end
    function ns.Access:Block(name,yes) count("Block",name,yes);for _,m in ipairs(state.members) do if m.name==name then m.blocked=yes end end;return true end
    function ns.Access:Officer(name,yes) count("Officer",name,yes);for _,m in ipairs(state.members) do if m.name==name then m.role=yes and "officer" or "member" end end;return true end
    function ns.Access:Invite(...) count("Invite",...);return "TEST-PRIVATE-INVITE-"..string.rep("x",4096) end
    loadIn("UI",env,ns);loadIn("MasterKeyUI",env,ns);loadIn("AccessUI",env,ns)
    ns.Transport={Status=function() return "Ready" end,Connect=function() state.connects=(state.connects or 0)+1 end}
    return ns,env,state,objects
end
local function click(b) assert(b and b.scripts.OnClick);if b.IsEnabled then assert(b:IsEnabled(),"button disabled") end;b.scripts.OnClick(b,"LeftButton") end
if ...=="frames" then return fixture("frames"),click end
-- A client error on the first input used to leave a visible shell. Closing
-- that shell failed again because members.rows had not been created yet.
do
    local ns,env=fixture("modern")
    local V,create=ns.AccessUI,env.CreateFrame
    local root,attempts=nil,0
    env.CreateFrame=function(kind,name,...)
        if kind=="EditBox" then
            attempts=attempts+1
            if attempts==1 then error("interrupted field setup") end
        end
        local frame=create(kind,name,...)
        if name=="GuildLoomAccessWindow" then
            assert(not root,"access window registered twice")
            root=frame
        end
        return frame
    end
    local ok,err=pcall(V.Open,V)
    check(not ok and tostring(err):find("interrupted field setup",1,true) and not V.panels.members.rows,
        "interruption precedes member row creation")
    local visible=root:IsShown()
    V:Close()
    check(not V.closing and not root:IsShown(),"close is safe before the member rows exist")
    check(not visible and not V.window,"unfinished access forms are never shown or published")
    V:Open()
    check(V.window==root and root:IsShown() and V.panels.join.code.password and #V.panels.members.rows==10,
        "retry builds a complete access form in the same window")
    check(#env.UISpecialFrames==1,"retry registers one Escape handler")
    V:Close()
end
for _,style in ipairs({"modern","classic"}) do
    local ns,_,state=fixture(style)
    state.active,state.role=true,"admin"
    local saved={id="test-network",guilds={"Night Watch"},discovery=true}
    ns.Access.account=saved
    local saves=0
    ns.GuildPolicy={Set=function(_,names,discovery,revoke,helpers)
        saves=saves+1
        saved.guilds,saved.discovery,saved.revokeOnLeave,saved.memberDiscovery=names,discovery,revoke,helpers
        return true,"Saved"
    end}
    local v=ns.AccessUI
    v:Open();click(v.nav.guilds)
    local p=v.panels.guilds
    check(p.assist:IsEnabled() and p.assist.label:GetText()==ns.L["Invite permission"] and saved.memberDiscovery==nil,
        style.." existing networks must opt in to member help")
    click(p.assist);v:Refresh()
    check(p.helpers and p.assist.label:GetText()==ns.L["All members can help"] and saves==0,
        style.." member help stays a draft during refresh")
    click(v.nav.members);click(v.nav.guilds)
    check(not p.helpers,style.." navigating away discards unsaved access changes")
    click(p.assist);click(p.save)
    check(saves==1 and saved.discovery and saved.memberDiscovery and not saved.revokeOnLeave,
        style.." the owner can enable member help without changing the departure rule")
    click(p.find)
    check(not p.assist:IsEnabled() and p.assist.label:GetText()==ns.L["Member help off"],
        style.." member help cannot operate independently of discovery")
    click(p.save)
    check(not saved.discovery and not saved.memberDiscovery,style.." disabling discovery also disables member help")
    click(p.find);click(p.assist)
    state.role="officer";v:Refresh()
    p.save.scripts.OnClick(p.save,"LeftButton")
    check(saves==2 and v.page=="members" and not v.nav.guilds:IsShown() and not p:IsShown(),
        style.." an officer cannot apply a stale owner draft")
    v:Close()
end
for _,style in ipairs({"modern","classic"}) do
    local ns,env,state,objects=fixture(style);local V=ns.AccessUI
    V:Open()
    check(V.window:IsShown() and V.page=="join" and V.panels.join:IsShown(),style.." locked access opens join wizard")
    check(V.panels.join.code.password and V.panels.create.master.password and V.panels.rotate.master.password,style.." incoming keys and masters are masked")
    check(V.panels.create.name:GetText()=="" and V.panels.create.guilds:GetText()=="",style.." locked access never exposes an old network or bundled defaults")
    check(V.window.backdrop.edgeFile==(style=="classic" and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\Buttons\\WHITE8X8"),style.." access window follows native theme")
    click(V.panels.join.join);check(not state.calls.Join and V.status:GetText()~="",style.." empty join shows a real validation error")
    V.panels.join.code:SetText("GL1/4/1:x/1:y/1:z/1:q");click(V.panels.join.join)
    check(not state.calls.Join and V.status:GetText():find(ns.L["This old public profile code cannot grant access."],1,true),style.." public legacy profile never reaches join API")
    local master=string.rep("a",64)
    V.panels.join.code:SetText(master);click(V.panels.join.join)
    check(not state.calls.Join and V.status:GetText():find("GL4.",1,true) and not V.status:GetText():find(master,1,true)
        and V.panels.join.code:GetText()=="",style.." a pasted master is cleared and explained without echoing or redeeming it")
    V.panels.join.code:SetText(state.marker);click(V.panels.join.join)
    check(not state.calls.Join and V.status:GetText():find(ns.L["Join via guild"],1,true) and V.panels.join.code:GetText()=="",
        style.." the public marker points to the guild route and cannot act as a private invitation")
    V.panels.join.code:SetText("private");click(V.panels.join.guild)
    check(#state.calls.GuildRetry==1 and not state.calls.Join and V.panels.join.code:GetText()=="" and V.status:GetText()=="No guild marker.",
        style.." explicit guild retry handles its own status without sending a typed key")
    ns.Access.pending={member=true};V:Refresh()
    check(not V.panels.join.guild:IsEnabled() and V.status:GetText()==ns.L["Waiting for WoW to load your guild. Keep this window open."],
        style.." a pending guild check does not ask for online issuer confirmation")
    ns.Access.pending=nil;V:Refresh()
    V.panels.join.code:SetText("invalid");click(V.panels.join.join)
    check(V.status:GetText()=="Invalid key." and V.panels.join.code:GetText()=="",style.." rejected join clears key and shows API error")
    state.pending=true;local longKey="TEST-PERSONAL-"..string.rep("x",7000)
    V.panels.join.code:SetText(longKey);click(V.panels.join.join)
    check(state.calls.Join[2][1]==longKey and V.panels.join.code.maxLetters>#longKey and V.panels.join.code.maxBytes>=8192,style.." long personal key reaches API in full")
    check(V.page=="join" and V.status:GetText():find("issuer",1,true),style.." asynchronous join keeps visible waiting state")
    state.active=true;state.role="twink";V:Refresh()
    check(V.page=="members" and not V.nav.invite:IsShown() and V.panels.members.rows[2].cells[2]:GetText()=="Captain-TestRealm",style.." confirmed twink sees member and main without officer controls")
    V:Close();state.active=false;state.role=nil;state.pending=false;V:Open();click(V.nav.create)
    local creator=V.panels.create
    check(creator.name:GetText()=="" and creator.guilds:GetText()=="Night Watch" and creator.auto:IsShown()
        and not creator.master:IsShown() and not creator.generate:IsShown(),style.." creation asks for a name and prefills only the current guild")
    creator.name:SetText("Night Network")
    click(creator.advanced)
    local key=string.rep("0123456789ABCDEF",3).."fedcba9876543210"
    creator.master:SetText(key);creator.master:SetFocus();click(creator.showKey)
    local preview=creator.preview
    check(preview.focused and preview.displayed==key and preview.highlighted and not preview.passwordConfigured,
        style.." Show key selects the visible 64 digits instead of stars")
    check(creator.master.password and not creator.master:IsShown() and creator.master.displayed==string.rep("*",64)
        and not creator.generate:IsShown() and preview.parent:GetWidth()==665,style.." the source stays masked and the copy has extra width")
    click(creator.showKey)
    check(creator.master:IsShown() and creator.generate:IsShown() and preview.parent:GetWidth()==476
        and not preview:IsShown() and preview:GetText()=="" and not preview.focused,style.." Hide clears the plain copy and restores the original controls")
    creator.master:SetText("  "..key.."  ");click(creator.showKey)
    check(preview.displayed==key,style.." copying ignores surrounding spaces")
    preview.scripts.OnEscapePressed(preview)
    check(not preview:IsShown() and preview:GetText()=="" and V.status:GetText()=="",style.." Escape clears the preview and copy instructions")
    click(creator.showKey);preview:SetText("changed");preview.scripts.OnTextChanged(preview,true)
    check(creator.master:GetText()=="  "..key.."  " and not preview:IsShown() and preview:GetText()=="",
        style.." typing into the copy never changes the original")
    click(creator.showKey);preview:Hide()
    check(not creator.revealed and preview:GetText()=="" and creator.master:IsShown(),style.." hidden preview retains no plaintext")
    env.issecretvalue=function(value) return value==key end
    creator.master:SetText(key);creator.showKey.scripts.OnClick(creator.showKey);click(creator.create)
    check(not creator.showKey:IsEnabled() and not preview:IsShown() and not state.calls.Create,style.." restricted master text cannot be shown or submitted")
    env.issecretvalue=nil
    creator.master:SetText(key);click(creator.showKey)
    V:Close()
    check(preview:GetText()=="" and not preview:IsShown() and creator.master:GetText()=="" and not V.closing,
        style.." closing while revealed clears both fields without recursion")
    V:Open();click(V.nav.create)
    check(not creator.manual and creator.name:GetText()=="" and creator.guilds:GetText()=="Night Watch",
        style.." starting over clears previous choices")
    creator.name:SetText("Night Network");click(creator.advanced);creator.master:SetText(key);click(creator.showKey)
    V.panels.create.master:SetText(string.rep("a",63));click(V.panels.create.create)
    check(not preview:IsShown() and preview:GetText()=="",style.." a changed source clears the open preview")
    check(not state.calls.Create and V.status:GetText():find("64",1,true),style.." master length is validated")
    V.panels.create.master:SetText(string.rep("a",64));V.panels.create.guilds:SetText("stories\nSTORIES");click(V.panels.create.create)
    check(not state.calls.Create,style.." duplicate guilds rejected before creation")
    V.panels.create.guilds:SetText("stories\nZDF Fernsehgarten");click(V.panels.create.create)
    check(state.calls.Create[1][3]==string.rep("a",64) and V.page=="members" and V.panels.create.master:GetText()=="",style.." create submits complete master and clears it on activation")
    click(V.panels.members.rows[1])
    check(not V.panels.members.block:IsEnabled() and not V.panels.members.officer:IsEnabled(),style.." owner actions disabled")
    click(V.panels.members.rows[2]);click(V.panels.members.block)
    check(state.members[2].blocked and V.panels.members.block.label:GetText()==ns.L["Unblock"],style.." selected member can be blocked")
    click(V.panels.members.block);check(not state.members[2].blocked,style.." selected member can be unblocked")
    check(not V.panels.members.officer:IsEnabled(),style.." an alt cannot be promoted")
    state.members[2].role="member";state.members[2].main=state.members[2].name;V:Refresh()
    click(V.panels.members.officer);check(state.members[2].role=="officer",style.." administrator can appoint officer")
    click(V.panels.members.officer);check(state.members[2].role=="member",style.." administrator can remove officer role")
    click(V.panels.members.inviteGuild);local p=V.panels.invite
    check(V.page=="invite" and V.kind=="member" and p.kinds.member.label:GetText()==ns.L["Reusable guild key"]
        and p.issue.label:GetText()==ns.L["Create reusable key"] and not p.input:IsShown(),style.." the member shortcut opens reusable guild invitations without a target")
    local public=state.marker
    click(p.selectMarker)
    check(p.guildInfo:IsShown() and p.marker:GetText()==public and p.marker.focused and p.marker.highlighted and not state.calls.Invite,
        style.." public marker selection reveals no private invitation")
    p.marker:SetText("private");p.marker.scripts.OnTextChanged(p.marker,true)
    check(p.marker:GetText()==public,style.." the public marker field cannot be edited")
    state.marker=nil;V:Refresh()
    check(not p.markerBox:IsShown() and not p.selectMarker:IsShown() and p.marker:GetText()=="" and not p.marker.focused,
        style.." a stale public marker is cleared when unavailable")
    state.marker=public;V:Refresh()
    click(p.issue)
    check(state.calls.Invite[1][1]=="member" and state.calls.Invite[1][2]=="" and p.reveal.label:GetText()==ns.L["Show and copy"],
        style.." reusable invitations need no character and have a dedicated copy action")
    check(V.pendingCode and not V.copy and not V.status:GetText():find("TEST-PRIVATE",1,true),style.." issued invitation is hidden until explicit reveal")
    click(p.reveal)
    check(V.copy:IsShown() and V.copy.heading:GetText()==ns.L["Reusable guild key"] and #V.pendingCode>4096 and V.copy.edit.displayed==V.pendingCode
        and V.copy.edit.maxBytes>=8192 and p.marker:GetText()==public
        and not V.copy.edit.passwordConfigured and V.copy.edit.focused and V.copy.edit.highlighted,
        style.." explicit invitation reveal selects the full long code in a plain box")
    V.copy.edit.scripts.OnEscapePressed(V.copy.edit)
    check(not V.copy:IsShown() and V.copy.edit:GetText()=="" and not V.copy.edit.focused,style.." Escape dismisses the invitation copy")
    click(p.reveal);V.copy.edit:ClearFocus()
    check(not V.copy:IsShown() and V.copy.edit:GetText()=="" and V.pendingCode,style.." focus loss clears the invitation preview and allows a new reveal")
    click(p.reveal)
    click(p.kinds.personal);check(V.kind=="personal" and not V.copy:IsShown() and V.copy.edit:GetText()=="",style.." changing invitation parameters clears shown secret")
    check(not p.guildInfo:IsShown() and p.marker:GetText()=="",style.." personal invitations and auto-join markers stay separate")
    p.target:SetText("BareName");click(p.issue);check(#state.calls.Invite==1,style.." personal invitation requires complete target realm")
    p.target:SetText("Personal Target-TestRealm");click(p.issue)
    check(state.calls.Invite[2][1]=="personal" and state.calls.Invite[2][2]=="Personal Target-TestRealm",style.." personal invitation preserves full character identity")
    click(p.kinds.guest);p.target:SetText("Guest Target-OtherRealm");click(p.roster);click(p.days);click(p.days);click(p.issue)
    local guest=state.calls.Invite[3]
    check(guest[1]=="guest" and guest[2]=="Guest Target-OtherRealm" and guest[3]==1 and guest[4]==true and guest[5]==false,style.." guest target duration roster and event options reach API exactly")
    click(p.reveal);state.role="member";V:Refresh()
    check(not V.copy:IsShown() and V.copy.edit:GetText()=="" and V.pendingCode==nil and not V.nav.invite:IsShown(),style.." permission loss clears all displayed invitation secrets")
    check(not V.panels.members.inviteGuild:IsShown() and V.panels.members.searchBox:GetWidth()==810,
        style.." unauthorized characters have no invite shortcut")
    local previous=#state.calls.Invite;p.issue.scripts.OnClick(p.issue)
    check(#state.calls.Invite==previous,style.." stale invite callback rechecks permission")
    state.role="officer";V:Refresh()
    check(V.nav.invite:IsShown() and V.panels.members.block:IsShown() and not V.panels.members.officer:IsShown() and not V.nav.rotate:IsShown(),style.." officer gets invitation management without administrator escalation")
    click(V.panels.members.rows[2]);click(V.panels.members.block)
    check(state.members[2].blocked,style.." an officer can use the permitted block action")
    V.panels.members.search:SetText("Captain")
    check(not V.selected and not V.panels.members.block:IsEnabled(),style.." filtering clears hidden action targets")
    state.role="admin";V:Refresh();click(V.nav.rotate)
    local rotation=V.panels.rotate;rotation.master:SetText(string.rep("b",64));click(rotation.showKey)
    check(rotation.preview.focused and rotation.preview.displayed==string.rep("b",64) and rotation.preview.highlighted
        and not rotation.preview.passwordConfigured and rotation.master.password,style.." rotate uses a separate plain copy")
    click(rotation.apply)
    check(not rotation.preview:IsShown() and rotation.preview:GetText()=="" and rotation.master:IsShown(),style.." preparing rotation clears the preview")
    check(not state.calls.Rotate and V.rotateKey,style.." rotation first click only prepares confirmation")
    rotation.master:SetText(string.rep("c",64));click(rotation.apply);check(not state.calls.Rotate,style.." editing new master invalidates earlier confirmation")
    click(rotation.apply);check(#state.calls.Rotate==1 and state.calls.Rotate[1][1]==string.rep("c",64) and rotation.master:GetText()=="",style.." confirmed rotation submits exact master once and clears input")
    click(V.nav.leave);click(V.panels.leave.apply);check(not state.calls.Leave,style.." leave requires confirmation")
    click(V.panels.leave.apply);check(#state.calls.Leave==1 and not V.window:IsShown(),style.." confirmed leave closes access panels")
    for _,edit in ipairs(V.inputs) do check(edit:GetText()=="",style.." close clears input") end
    for _,panel in pairs(V.panels) do check(not panel:IsShown(),style.." close hides every access panel") end
    check(state.chat==0,style.." access actions never send keys to native chat")
end
do
    local ns,env,state,objects=fixture("modern");local V=ns.AccessUI
    local editing={}
    env.EventRegistry={RegisterCallback=function(_,event,callback) editing[event]=callback end}
    ns.UI:Create();ns.UI:Toggle()
    check(V.window:IsShown() and not ns.UI.window:IsShown(),"locked main roster redirects to access wizard")
    state.active=true;state.role="guest";ns.UI:Refresh();ns.UI:ShowHover()
    check(not ns.UI.hud:IsShown() and (not ns.UI.hover or not ns.UI.hover:IsShown()),"guest without list permission cannot open cached roster hover")
    editing["EditMode.Enter"]();ns.UI:Refresh()
    check(not ns.UI.hud:IsShown(),"the editor cannot expose a roster HUD to a chat-only guest")
    editing["EditMode.Exit"]()
    ns.UI:OpenSettings();local settings=ns.UI.settings
    for _,key in ipairs({"network","channel","guilds"}) do check(not settings.fields[key],"membership fields must not be editable in display settings") end
    check(settings.fields.contacts.container:IsShown(),"fallback contacts are editable in the closed network")
    settings.fields.contacts:SetText("Friend Name-TestRealm")
    local network,channel=ns.db.network,ns.db.channel
    local save
    for _,o in ipairs(objects) do if o.label and o.label:GetText()==ns.L["Save"] then save=o end end
    click(save)
    check(ns.applied.contacts[1]=="Friend Name-TestRealm","fallback contacts preserve Forever surnames")
    check(ns.applied.network==network and ns.applied.channel==channel and ns.applied.guilds[1]=="stories","saving local display cannot change derived connection profile")
    state.role="admin";V:Open()
    for i=3,17 do state.members[i]={name=string.format("Player%02d-TestRealm",i),main="Captain-TestRealm",role="member",expires=0,blocked=i==4} end
    V:Refresh();local reads=state.reads;click(V.panels.members.next)
    check(V.offset==7 and V.panels.members.rows[10].item.name=="Player17-TestRealm","member pagination reaches last member")
    V.panels.members.search:SetText("Player04")
    check(state.reads==reads,"paging and filtering reuse the sorted membership snapshot")
    check(V.offset==0 and V.panels.members.rows[1].item.name=="Player04-TestRealm" and not V.panels.members.rows[2]:IsShown(),"member search resets paging and narrows actual records")
    check(V.panels.members.rows[1].cells[5]:GetText()==ns.L["Blocked"] and V.panels.members.rows[1].cells[4]:GetText()==ns.L["Never"],"member list displays blocked state and permanent lifetime")
    ns.db.style="classic";V:Refresh()
    check(V.window.backdrop.edgeFile=="Interface\\Tooltips\\UI-Tooltip-Border" and V.title.font=="Fonts\\FRIZQT__.TTF","open access window updates both border and typography after style change")
    ns.Network={recipes={}};loadIn("NetworkUI",env,ns)
    ns.NetworkUI:Open("privacy")
    check(ns.NetworkUI.tabs.profile.label:GetText()==ns.L["Access"] and not ns.NetworkUI.panels.profile,"production profile tab exposes access instead of public profile editor")
    ns.NetworkUI:Open("profile")
    check(V.window:IsShown() and not ns.NetworkUI.window:IsShown(),"profile navigation redirects directly to access management")
    V.panels.members.search:SetText("")
    V.panels.members.rows[1].hovered=true
    state.role="member";state.members={state.members[2]};V:Refresh()
    check(V.panels.members.rows[1].item.name=="Friend-TestRealm","role changes invalidate even hovered management rows")
    V:Close();V:Refresh()
    check(not V.members and not V.panels.members.rows[1].item,"closing access drops the member snapshot")
    for _,panel in pairs(V.panels) do check(not panel:IsShown(),"closed access UI remains closed during background refresh") end
    state.active=false;state.role=nil;V:Open();check(V.page=="join","reopening after loss of access returns to join wizard")
    V:Close()
end
print("Access UI: "..checks.." checks passed (mock; real-client rendering required)")
