local ADDON,ns=...
local L = ns.L
local unpack=unpack or table.unpack
local V={page="join",offset=0,kind="member",days=7}
ns.AccessUI=V
local roles={admin=L["Administrator"],officer=L["Officer"],member=L["Member"],twink=L["Alt"],guest=L["Guest"]}
local function safe(value) return ns:SafeText(tostring(value or "")) end
local access=ns.Access
local function active() return access:Active()==true end
local function role() return access:Role() end
local function can(permission) return active() and access:Can(permission)==true end
local function widgets() return ns.UI.Widgets end
local function surface(kind,name,parent,role)
    local f=widgets().surface(kind,name,parent)
    f.accessRole=role or "card"
    V.frames=V.frames or {};V.frames[#V.frames+1]=f;return f
end
local function label(parent,value,x,y,width,size,wrap,tone)
    local f=widgets().text(parent,size or 12,"TOPLEFT",x,-y,width);f:SetText(value)
    if wrap then f:SetWordWrap(true);f:SetHeight(wrap) end
    V.fonts=V.fonts or {};V.fonts[#V.fonts+1]={object=f,size=size or 12,tone=tone}
    return f
end
local function button(parent,value,x,y,width,callback,role)
    local b=widgets().button(parent,value,width,x,-y,callback)
    b.accessRole=role or "button"
    V.frames=V.frames or {};V.frames[#V.frames+1]=b
    return b
end
local function anchor(item,x,y)
    item:ClearAllPoints()
    item:SetPoint("TOPLEFT",x,-y)
end
-- Paint the grouping behind the controls themselves. A separate child frame
-- here would cover the edit boxes or intercept clicks in the welcome guide.
local function band(parent,top,height)
    local fill=parent:CreateTexture(nil,"BACKGROUND")
    fill:SetPoint("TOPLEFT",10,-top);fill:SetSize(830,height)
    fill.loomFill=true
    local rule=parent:CreateTexture(nil,"ARTWORK")
    rule:SetPoint("TOPLEFT",10,-top);rule:SetSize(830,1)
    V.bands[#V.bands+1]=fill
    V.bands[#V.bands+1]=rule
end
local function field(parent,title,x,y,width,secret,multiline)
    local caption=label(parent,title,x,y,width,12,nil,"accent")
    local bg=surface("Frame",nil,parent,"input");bg:SetSize(width,multiline and 82 or 30);bg:SetPoint("TOPLEFT",x,-y-21)
    local clip
    if multiline then
        clip=CreateFrame("ScrollFrame",nil,bg);clip:SetPoint("TOPLEFT",7,-5);clip:SetPoint("BOTTOMRIGHT",-7,5)
        clip:EnableMouseWheel(true);clip:SetScript("OnMouseWheel",function(self,delta) self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*24))) end)
    end
    local edit=CreateFrame("EditBox",nil,clip or bg)
    if multiline then
        edit:SetSize(width-20,72);clip:SetScrollChild(edit)
        local measure=bg:CreateFontString(nil,"BACKGROUND");measure:SetFont(widgets().theme().font,13,"");measure:SetWidth(width-20);measure:SetWordWrap(true);measure:Hide()
        V.fonts[#V.fonts+1]={object=measure,size=13}
        edit:SetScript("OnTextChanged",function(self) measure:SetText(self:GetText() or "");self:SetHeight(math.max(72,measure:GetStringHeight()+8)) end)
        edit:SetScript("OnCursorChanged",function(_,_,y,_,height)
            local top=-y;local scroll=clip:GetVerticalScroll()
            if top<scroll then clip:SetVerticalScroll(top) elseif top+height>scroll+clip:GetHeight() then clip:SetVerticalScroll(top+height-clip:GetHeight()) end
        end)
    else edit:SetPoint("TOPLEFT",8,-5);edit:SetPoint("BOTTOMRIGHT",-8,5) end
    edit:SetFont(widgets().theme().font,13,"");edit:SetAutoFocus(false);edit:SetMultiLine(multiline or false)
    edit:SetMaxLetters(secret and 65535 or (multiline and 2400 or 120))
    if secret and edit.SetMaxBytes then edit:SetMaxBytes(8192) end
    if secret and edit.SetPassword then edit:SetPassword(true) end
    edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    if not multiline then edit:SetScript("OnEnterPressed",function(self) self:ClearFocus() end) end
    V.inputs=V.inputs or {};V.inputs[#V.inputs+1]=edit
    if secret then V.secrets=V.secrets or {};V.secrets[#V.secrets+1]=edit end
    return edit,caption,bg
end
local function guilds(value)
    local result={};for part in (value or ""):gmatch("[^\r\n]+") do local name=ns.Trim(part);if name~="" then result[#result+1]=name end end;return result
end
local function master(value) return type(value)=="string" and #value==64 and value:match("^[a-fA-F0-9]+$")~=nil end
local function keyText(edit)
    local value=edit:GetText()
    if issecretvalue and issecretvalue(value) then return "" end
    return ns.Trim(value)
end
local function masterField(panel,title,y)
    local edit,caption,bg=field(panel,title,20,y,476,true)
    panel.master=edit
    -- Forever can keep displaying asterisks after changing the password flag.
    -- Never unmask the original input. Use a temporary, plain copy instead.
    local preview=CreateFrame("EditBox",nil,bg)
    preview:SetAutoFocus(false);preview:Hide()
    preview:SetPoint("TOPLEFT",8,-5);preview:SetPoint("BOTTOMRIGHT",-8,5)
    preview:SetFont(widgets().theme().font,13,"");preview:SetMaxLetters(64)
    V.inputs[#V.inputs+1]=preview
    panel.preview=preview
    local function mask()
        if not panel.revealed then return end
        -- Both ClearFocus and Hide may call this handler again.
        panel.revealed=nil
        preview:SetText("");preview:ClearFocus();preview:Hide()
        bg:SetWidth(476);edit:Show();panel.generate:Show()
        panel.showKey.label:SetText(L["Show key"])
        V:Message(true,"")
    end
    panel.mask=mask
    preview:SetScript("OnEditFocusLost",mask)
    preview:SetScript("OnEscapePressed",mask)
    preview:SetScript("OnEnterPressed",mask)
    preview:SetScript("OnHide",mask)
    preview:SetScript("OnTextChanged",function(_,userInput) if userInput then mask() end end)
    panel.generate=button(panel,L["Generate in WoW"],508,y+23,177,function()
        mask()
        if panel.apply then V.rotateKey=nil;panel.apply.label:SetText(L["Prepare key rotation"]) end
        ns.MasterKeyUI:Open(panel,surface,label,button)
    end)
    panel.generate:SetEnabled(type(edit.SetPassword)=="function")
    panel.showKey=button(panel,L["Show key"],697,y+23,133,function()
        if panel.revealed then mask();return end
        local value=keyText(edit)
        if not edit.SetPassword or not master(value) then return end
        edit:ClearFocus();edit:Hide();panel.generate:Hide();bg:SetWidth(665)
        panel.revealed=true
        preview:SetText(value);preview:Show();preview:SetFocus();preview:HighlightText()
        panel.showKey.label:SetText(L["Hide"])
        V:Message(true,L["Press Ctrl+C to copy. Save the key privately, then hide it. Clipboard history may retain a copy."])
    end)
    local function changed()
        mask()
        local value=keyText(edit)
        caption:SetText(string.format(L["%s · %d/64"],title,#value))
        panel.showKey:SetEnabled(type(edit.SetPassword)=="function" and master(value))
        if panel==V.panels.rotate then
            V.rotateKey=nil
            if panel.apply then panel.apply.label:SetText(L["Prepare key rotation"]) end
        end
    end
    edit:SetScript("OnTextChanged",changed)
    changed()
    return caption,bg
end
local function homeGuild()
    local name=GetGuildInfo and GetGuildInfo("player")
    if (issecretvalue and issecretvalue(name)) or type(name)~="string" then return "" end
    return name
end
local function creationKey(p)
    local explanation=label(p,"",20,218,588,12,48)
    local caption,box=masterField(p,L["Private master key"],281)
    local a=CreateFrame("Frame",nil,p)
    p.auto=a
    a.target,a.pad=p,p
    a:SetSize(810,74);a:SetPoint("TOPLEFT",20,-269)
    a.counter=label(a,"",8,8,794,12,nil,"accent")
    a.track=a:CreateTexture(nil,"BACKGROUND")
    a.track:SetPoint("TOPLEFT",8,-30);a.track:SetSize(794,4)
    a.fill=a:CreateTexture(nil,"ARTWORK")
    a.fill:SetPoint("TOPLEFT",8,-30);a.fill:SetHeight(4)
    a.hint=label(a,"",8,41,794,12,32)
    local function mode(manual)
        p.mask()
        p.master:ClearFocus();p.master:SetText("")
        p.manual=manual
        caption:SetShown(manual);box:SetShown(manual);p.master:SetShown(manual)
        p.showKey:SetShown(manual);p.generate:SetShown(manual)
        a:SetShown(not manual)
        p.advanced.label:SetText(manual and L["Use automatic key"] or L["Use my own key"])
        explanation:SetText(manual and L["Paste 64 random hex digits from KeyGenerator.html or a password manager. Keep a private copy and share only invitations."]
            or L["Mouse movement and timing in this form help create a private key. The input stays local. A password manager makes a stronger key."])
        if manual then ns.MasterKeyUI:Cancel() else ns.MasterKeyUI:Prepare(p) end
    end
    p.advanced=button(p,L["Use my own key"],620,226,210,function()
        V:Message(true,"")
        mode(not p.manual)
    end)
    p.advanced:SetEnabled(type(p.master.SetPassword)=="function")
    p:Hide()
    p:SetScript("OnShow",function()
        if p.guilds:GetText()=="" then p.guilds:SetText(homeGuild()) end
        mode(false)
    end)
    p:SetScript("OnHide",function() ns.MasterKeyUI:Cancel() end)
end
local function namedTarget(value)
    if ns:RegionalNames() then
        local full=ns:CanonicalName(value)
        if full and full:match("^%S+ %S+$") then return full end
        return
    end
    return type(value)=="string" and value:match("^.+%-.+$") and ns:CanonicalName(value)
end
function V:Message(ok,value)
    if not self.status then return end
    self.error=not ok
    self.status:SetText(safe(value or ""));self.status:SetTextColor(unpack(self.error and {1,.49,.42,1} or widgets().theme(self.style).accent))
end
function V:ClearSecrets()
    ns.MasterKeyUI:Cancel()
    self:InvalidateCode()
    self.rotateKey=nil;self.leaveConfirmed=nil
    for _,panel in pairs(self.panels or {}) do if panel.preview then panel.mask() end end
    for _,edit in ipairs(self.secrets or {}) do edit:SetText("");edit:ClearFocus() end
end
function V:InvalidateCode()
    self.pendingCode=nil
    if self.copy then self.copy:Hide();self.copy.edit:SetText("") end
end
function V:SelectKind(kind)
    if kind==self.kind then return end
    self.kind=kind
    self:InvalidateCode()
    self.panels.invite.target:ClearFocus()
    self:Message(true,"")
    self:Refresh()
end
function V:Close()
    if self.closing then return end;self.closing=true
    if ns.Welcome and ns.Welcome.step then ns.Welcome:Exit() end
    local join=ns.GuildJoin
    if self.offer and self.offer:IsShown() and join and join.Later then join:Later() end
    if access.pending or (join and (join.explicit or join.request)) then access:CancelClaim() end
    self.waiting=nil
    self:ClearSecrets()
    if self.panels and self.panels.invite then self.panels.invite.markerText=nil end
    for _,edit in ipairs(self.inputs or {}) do edit:SetText("");edit:ClearFocus() end
    for _,panel in pairs(self.panels or {}) do panel:Hide() end
    self.members=nil
    local members=self.panels and self.panels.members
    for _,row in ipairs(members and members.rows or {}) do row.item=nil;row:Hide() end
    if self.window then self.window:Hide() end
    self.lastActive=nil;self.selected=nil;self.offset=0;self.closing=nil
end
function V:Call(method,...)
    if type(access[method])~="function" then self:Message(false,L["Access management is not available yet."]);return end
    local ok,message=access[method](access,...)
    self:Refresh()
    if not (ok and (access.pending or ns.Welcome and ns.Welcome.step and active())) then
        self:Message(ok,message or (ok and L["Saved."] or L["Action failed."]))
    end
    return ok,message
end
function V:ShowCode()
    if not can("invite") or self.page~="invite" then self:InvalidateCode();return end
    if (issecretvalue and issecretvalue(self.pendingCode)) or not self.pendingCode then self:Message(false,L["Issue an invitation key first."]);return end
    ns.UI:DismissPopups()
    if not self.copy then
        local f=surface("Frame","GuildLoomAccessCopy",self.window);self.copy=f
        f:SetSize(710,230);f:SetPoint("CENTER");f:SetFrameStrata("FULLSCREEN_DIALOG");f:EnableMouse(true)
        f.heading=label(f,L["Private invitation key"],18,16,670,18)
        label(f,L["Share this key privately with the intended recipient. Keep it out of WoW chat, screenshots, public profiles and bug reports."],18,48,670,12,42)
        f.edit=field(f,L["Full key · Ctrl+A / Ctrl+C"],18,102,670,false)
        f.edit:SetMaxLetters(65535)
        if f.edit.SetMaxBytes then f.edit:SetMaxBytes(8192) end
        f.edit:SetScript("OnEscapePressed",function() f:Hide() end)
        f.edit:SetScript("OnEditFocusLost",function() if f:IsShown() then f:Hide() end end)
        f.edit:SetScript("OnTextChanged",function(_,userInput) if userInput then f:Hide() end end)
        button(f,L["Select all"],18,187,190,function() f.edit:SetFocus();f.edit:HighlightText() end,"primary")
        button(f,L["Hide"],502,187,186,function() f:Hide() end)
        f:SetScript("OnHide",function() f.edit:SetText("");f.edit:ClearFocus() end);f:Hide()
    end
    self:Refresh(true)
    if not self.pendingCode then return end
    self.copy.heading:SetText(self.kind=="member" and L["Reusable guild key"] or L["Private invitation key"])
    self.copy.edit:SetText(self.pendingCode)
    widgets().showDialog(self.copy,self.window)
    self.copy.edit:SetFocus();self.copy.edit:HighlightText()
end
function V:Go(page)
    if access.pending then return end
    if page=="invite" and self.page~="invite" then self.kind="member" end
    self:ClearSecrets();self.selected=nil;self.offset=0;self.page=page
    self:Message(true,"");self:Refresh()
end

local function buildGuildSettings(p)
    p.heading=label(p,L["Participating guilds"],20,4,810,18)
    label(p,L["Invite one trusted member from each partner guild. Choose who can offer access to guildmates. Players review the offer before they join."],20,34,810,13,44,"muted")
    band(p,84,126)
    p.names=field(p,L["Guilds · one full name per line"],20,94,810,false,true)
    local function toggle(k)
        p[k]=not p[k];p.confirm=nil
        V:Message(true,"");V:Refresh(true)
    end
    p.find=button(p,"",20,226,258,function() toggle("discover") end)
    p.assist=button(p,"",296,226,258,function() if p.discover then toggle("helpers") end end)
    p.pause=button(p,"",572,226,258,function() toggle("revoke") end)
    local function hint(x,text)
        local f=label(p,text,x,268,258,12,94,"muted")
        if f.SetJustifyV then f:SetJustifyV("TOP") end
        return f
    end
    hint(20,L["Let guildmates find this network without a key. A guild marker still takes priority."])
    p.assistHint=hint(296,"")
    hint(572,L["Pause access after the membership main leaves all listed guilds. Guildless alts keep access while their main belongs."])
    p.save=button(p,L["Save changes"],20,382,258,function()
        if not can("manage") or V.page~="guilds" or not ns.GuildPolicy or p.network~=access.account.id then return end
        local names=guilds(p.names:GetText())
        local has,removes={},false
        for _,name in ipairs(names) do has[name:lower()]=true end
        for _,name in ipairs(access.account.guilds) do if not has[name:lower()] then removes=true end end
        local draft=p.names:GetText()
        if (removes or p.revoke and not access.account.revokeOnLeave) and p.confirm~=draft then
            p.confirm=draft
            V:Message(false,L["This can affect member access. Click Save changes again to confirm."])
            return
        end
        p.confirm=nil
        local ok,msg=ns.GuildPolicy:Set(names,p.discover,p.revoke,p.discover and p.helpers)
        if ok then p.network=nil;V:InvalidateCode();V:Refresh() end
        V:Message(ok,msg)
    end,"primary")
    label(p,L["Changes reach members when they connect to the owner. Removing a guild does not invalidate old keys."],296,366,534,12,60,"muted")
end
local function guildSettings(p,visible,style)
    if not visible then p.network,p.confirm=nil,nil;return end
    local a=access.account
    if p.network~=a.id then
        p.network,p.discover,p.revoke=a.id,a.discovery==true,a.revokeOnLeave==true
        p.helpers=a.memberDiscovery==true
        p.names:SetText(table.concat(a.guilds,"\n"))
        p.names:ClearFocus()
    end
    p.find.label:SetText(p.discover and L["Guild discovery on"] or L["Guild discovery off"])
    p.assist:SetEnabled(p.discover)
    p.assist.label:SetText(not p.discover and L["Member help off"] or p.helpers and L["All members can help"] or L["Invite permission"])
    p.assistHint:SetText(not p.discover and L["Enable guild discovery to choose who can offer access."]
        or p.helpers and L["One online member of the same guild is enough. Guests cannot help. Issuing keys requires invitation rights."]
        or L["Only ranks with invitation rights can offer access. Enable this to let any member help their own guild."])
    p.pause.label:SetText(p.revoke and L["Pause on departure on"] or L["Pause on departure off"])
    if style~="classic" then
        widgets().skin(p.find,"toggle",p.discover,style)
        widgets().skin(p.assist,"toggle",p.discover and p.helpers,style)
        widgets().skin(p.pause,"toggle",p.revoke,style)
    end
end

-- A discovery offer is only a guildmate's recommendation. Present the
-- actual sender and owner before asking for a personal invitation.
local function buildOffer(parent)
    local p=surface("Frame",nil,parent)
    p:SetSize(812,386);p:SetPoint("TOPLEFT",24,-133);p:Hide()
    p.guild=label(p,"",24,20,590,14,nil,"accent")
    p.count=label(p,"",632,20,156,13,nil,"muted");p.count:SetJustifyH("RIGHT")
    p.name=label(p,"",24,56,764,24,58)
    p.details=label(p,"",24,120,764,14,nil,"accent")
    p.owner=label(p,"",24,149,764,13)
    p.issuer=label(p,"",24,174,764,13)
    p.hint=label(p,"",24,205,764,13,63,"muted")
    local function move(delta)
        local items=p.items
        if not items or #items<2 then return end
        p.selected=items[(p.index-1+delta)%#items+1].id
        V:Refresh(true)
    end
    p.prev=button(p,"<",24,279,45,function() move(-1) end)
    p.next=button(p,">",79,279,45,function() move(1) end)
    p.more=button(p,L["Other setup options"],144,279,265,function()
        ns.GuildJoin:Later();V:Message(true,"");V:Refresh()
    end)
    p.join=button(p,L["Join network"],502,279,286,function()
        if not p.selected or not p:IsShown() or active() or access.pending then return end
        local ok,msg=ns.GuildJoin:Choose(p.selected)
        V:Refresh();V:Message(ok,msg)
    end,"primary")
    p.later=button(p,L["Set up later"],24,335,220,function() V:Close() end)
    p.preferences=button(p,L["Appearance and sharing"],502,335,286,function()
        ns.Welcome.path="join";ns.Welcome:Go("options")
    end)
    return p
end
local function refreshOffer(v,guide)
    local p,g=v.offer,ns.GuildJoin
    if not g or not g.Options or active() or (guide and guide.topic) or (v.page~="intro" and v.page~="join") then
        p:Hide();p.items,p.selected=nil,nil
        return
    end
    local waiting=g.request or access.pending and access.pending.auto
    if not (waiting and waiting.discovery) then waiting=nil end
    local items=g:Options()
    local index=1
    for i,item in ipairs(items) do if item.id==p.selected then index=i end end
    local item=waiting or items[index]
    if not item then p:Hide();p.items,p.selected=nil,nil;return end
    if guide then
        guide.pages.intro:Hide()
        guide.back:SetEnabled(not waiting)
        guide.explore:SetShown(not waiting and guide.step=="intro")
        guide.later.label:SetText(waiting and L["Cancel request"] or L["Set up later"])
    else v.nav.create:SetEnabled(not waiting) end
    v.panels.join:Hide()
    p.selected,p.items,p.index=item.id,items,index
    p.guild:SetText(string.format(L["Your guild · %s"],safe(item.guild)))
    p.count:SetText(#items>1 and string.format(L["%d of %d"],index,#items) or "")
    p.name:SetText(safe(item.label))
    p.details:SetText(string.format(L["Guilds · %d   /   Network ID · %s"],item.guildCount,safe(item.id)))
    p.owner:SetText(string.format(L["Network owner · %s"],safe(item.owner)))
    p.issuer:SetText(string.format(L["Offered by · %s"],safe(item.issuer)))
    local sharing=guide and guide.share or not guide and ns.db.shareRoster
    p.hint:SetText(sharing and L["Join only if you trust this offer. Your network can see your addon version and guild roster, including levels and zones. Your alts join on this account."]
        or L["Join only if you trust this offer. Data sharing is off. Your alts join on this account."])
    p.prev:SetShown(#items>1);p.next:SetShown(#items>1)
    anchor(p.more,#items>1 and 144 or 24,279)
    p.more:SetEnabled(not waiting)
    p.later:SetShown(not guide)
    p.later.label:SetText(waiting and L["Cancel request"] or L["Set up later"])
    p.preferences:SetShown(guide and guide.step=="intro" and not waiting or false)
    p.join:SetEnabled(not waiting)
    p.join.label:SetText(waiting and L["Waiting for confirmation"] or L["Join network"])
    p:Show()
end
function V:DiscoveryChanged()
    if self.closing or not self.window or not self.window:IsShown() then return end
    self:Refresh(true)
end
function V:Create()
    if self.window then return end
    -- Keep the named window hidden until every input and member row exists.
    -- On retry, leave the unfinished controls hidden under their own parent.
    local W=widgets()
    local window=self.pendingWindow or W.surface("Frame","GuildLoomAccessWindow",UIParent)
    self.pendingWindow=window
    window:Hide()
    window:SetSize(860,650);window:SetPoint("CENTER");window:SetFrameStrata("FULLSCREEN_DIALOG");W.movable(window)
    if not window.loomBack then ns.UI:AddBackButton(window,528) end
    self.frames,self.fonts,self.inputs,self.secrets,self.bands={},{},{},{},{}
    local f=CreateFrame("Frame",nil,window)
    self.content=f
    f:Hide();f:SetAllPoints(window)
    self.title=label(f,string.format(L["%s · Access"],"GuildLoom"),20,17,770,21)
    self.summary=label(f,"",20,48,815,12)
    if ns.Welcome then
        self.guideButton=button(f,L["Welcome guide"],630,13,163,function() ns.Welcome:Open() end)
        self.title:SetWidth(600)
    end
    button(f,"×",807,13,30,function() V:Close() end,"close")
    self.nav={}
    for i,item in ipairs({{"join",L["Join"]},{"create",L["Create network"]},{"members",L["Members"]},{"invite",L["Invite"]},{"guilds",L["Guilds"]},{"rotate",L["Rotate key"]},{"leave",L["Leave"]}}) do
        local id=item[1];self.nav[id]=button(f,item[2],20+(i-1)*136,78,128,function() V:Go(id) end)
    end
    self.panels={}
    for _,id in ipairs({"join","create","members","invite","guilds","rotate","leave"}) do
        local p=CreateFrame("Frame",nil,f);p:SetPoint("TOPLEFT",0,-120);p:SetSize(860,470);self.panels[id]=p
    end
    buildGuildSettings(self.panels.guilds)
    self.offer=buildOffer(f)
    local p=self.panels.join
    p.heading=label(p,L["Join with an invitation key"],20,6,810,17)
    band(p,90,130)
    label(p,L["Paste the entire key below. GuildLoom hides it as you type. Never post keys in chat. For personal invitations, the issuer must be online to confirm your request."],20,42,810,12,45)
    p.code=field(p,L["Invitation key"],20,106,810,true)
    local joinPanel=p
    p.join=button(p,L["Join"],20,176,190,function()
        local code=keyText(joinPanel.code)
        joinPanel.code:SetText("");joinPanel.code:ClearFocus()
        if code=="" then V:Message(false,L["Paste the entire invitation key."]);return end
        if ns.GuildJoin then ns.GuildJoin:Pause() end
        if code:sub(1,4)=="GL1/" then V:Message(false,L["This old public profile code cannot grant access."]);return end
        if master((code:gsub("%s",""))) then
            V:Message(false,L["Use a GL4. invitation from Access → Invite. Keep the 64-digit master key private."])
            return
        end
        if ns.GuildJoin and code:match("^%[GuildLoom:") then
            V:Message(false,L["Your guild can enable automatic access in its guild information. Use “Join via guild” to try again."])
            return
        end
        V:Call("Join",code)
    end,"primary")
    p.guild=button(p,L["Join via guild"],594,176,236,function()
        if not ns.GuildJoin or active() or access.pending or V.page~="join" then return end
        joinPanel.code:SetText("");joinPanel.code:ClearFocus()
        local ok,err=ns.GuildJoin:Retry()
        V:Refresh()
        if not active() and not access.pending then V:Message(ok,err) end
    end)
    label(p,L["Ask someone with invitation rights for the reusable guild key or a personal invitation."],20,230,810,12,42,"muted")
    p.guildHint=label(p,L["Choose Join via guild to look for an offer from a guildmate. If nobody is online, you can still use a reusable key."],20,377,810,12,38,"muted")
    p.help=CreateFrame("Frame",nil,p);p.help:SetAllPoints(p)
    label(p.help,L["Which character should I use?"],20,285,804,15,nil,"accent")
    label(p.help,L["Use a character in a listed guild for a member key. A personal invitation also works for a guildless main. Start with your main so other players can recognize your alts. Guests only have access on the invited character."],20,306,808,13,68)
    p=self.panels.create
    p.heading=label(p,L["Create your own network"],20,3,810,17)
    band(p,28,187)
    band(p,268,78)
    p.name=field(p,L["Network name"],20,39,810,false)
    p.guilds=field(p,L["Guilds · one full name per line"],20,105,810,false,true)
    creationKey(p)
    local createPanel=p
    p.create=button(p,L["Create network"],20,352,206,function()
        createPanel.mask();createPanel.master:ClearFocus()
        local name=ns.Trim(createPanel.name:GetText());local list=guilds(createPanel.guilds:GetText())
        if name=="" or #name>48 or name:find("[%c|]") then V:Message(false,L["Use 1–48 bytes for the network name. Control characters and | are not allowed."]);return end
        if #list<1 or #list>32 then V:Message(false,L["Enter 1–32 guilds."]);return end
        local seen={};for _,g in ipairs(list) do if #g>64 or g:find("[%c|]") or seen[g:lower()] then V:Message(false,L["Use unique guild names of up to 64 bytes each."]);return end;seen[g:lower()]=true end
        if not createPanel.manual then
            local home=homeGuild()
            if home=="" then V:Message(false,L["Guild information is not available yet."]);return end
            if not seen[home:lower()] then V:Message(false,L["To create this network, you must belong to one of the listed guilds."]);return end
            V:Message(true,"")
            ns.MasterKeyUI:Open(createPanel,surface,label,button,function(key) V:Call("Create",name,list,key) end)
            return
        end
        local key=keyText(createPanel.master)
        if not master(key) then V:Message(false,L["The master key must contain exactly 64 hex digits (0–9, a–f)."]);return end
        if V:Call("Create",name,list,key) then createPanel.master:SetText("") end
    end,"primary")
    p.discoveryHint=label(p,L["All members can help their own guild join. Change this under Access → Guilds."],240,346,580,12,42,"muted")
    p=self.panels.members
    p.search,p.searchTitle,p.searchBox=field(p,L["Search members"],20,0,810,false)
    if ns.RankUI then p.ranks=button(p,L["Ranks"],407,23,126,function() ns.RankUI:Open("members") end) end
    p.inviteGuild=button(p,L["Invite guild members"],546,23,284,function()
        if can("invite") then V:Go("invite") end
    end,"primary")
    p.search:SetScript("OnTextChanged",function() V.offset=0;V.selected=nil;V:Refresh(true) end)
    local columns={{L["Name"],20,210},{L["Main"],235,185},{L["Role"],435,100},{L["Expires"],545,130},{L["Status"],690,140}}
    for _,col in ipairs(columns) do label(p,col[1],col[2],71,col[3],11,nil,"accent") end
    p.rows={};for i=1,10 do
        local row=CreateFrame("Button",nil,p);row:SetPoint("TOPLEFT",20,-93-(i-1)*30);row:SetSize(810,29);row.cells={}
        for j,col in ipairs(columns) do row.cells[j]=label(row,"",col[2]-20,5,col[3],12) end
        row:SetScript("OnClick",function(self) if self.item then V.selected=self.item.name;V:Refresh(true) end end);p.rows[i]=row
        row:SetScript("OnEnter",function(self)
            if not self.item or not GameTooltip then return end
            local member=self.item;GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(safe(member.name))
            GameTooltip:AddLine(string.format(L["Main: %s"],safe(member.main or "–")),.8,.85,.9,true)
            GameTooltip:AddLine(string.format(L["Role: %s"],safe(roles[member.role] or member.role)),.8,.85,.9,true)
            GameTooltip:AddLine(member.blocked and L["Blocked"] or L["Active"],.8,.85,.9);GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end;V:Refresh(true) end)
    end
    p.prev=button(p,L["Previous"],20,399,100,function() V.selected=nil;V.offset=math.max(0,V.offset-10);V:Refresh(true) end)
    p.next=button(p,L["Next"],130,399,100,function() V.selected=nil;V.offset=math.min(V.maxOffset or 0,V.offset+10);V:Refresh(true) end)
    p.selection=label(p,"",248,407,582,11)
    p.block=button(p,L["Block"],20,438,180,function() local member=V:Selected();if member and can("block") then V:Call("Block",member.name,not member.blocked) end end,"danger")
    p.officer=button(p,L["Promote to officer"],213,438,220,function() local member=V:Selected();if member and role()=="admin" then V:Call("Officer",member.name,member.role~="officer") end end)
    p.recipient=label(p,"",230,0,600,12,nil,"accent")
    p.feedback=button(p,L["Assign feedback recipient"],446,438,225,function()
        local member=V:Selected()
        if member and can("manage") then V:Call("SetFeedbackRecipient",member.name) end
    end)
    p.resetFeedback=button(p,L["Reset to owner"],684,438,146,function()
        if can("manage") then V:Call("SetFeedbackRecipient",nil) end
    end)
    p=self.panels.invite
    local invitePanel=p
    p.heading=label(p,L["Share access privately"],20,2,810,17)
    band(p,81,193)
    p.kinds={}
    for i,item in ipairs({{"member",L["Reusable guild key"]},{"personal",L["Personal invitation"]},{"guest",L["Guest invitation"]}}) do
        local id=item[1]
        p.kinds[id]=button(p,item[2],20+271*(i-1),40,260,function() V:SelectKind(id) end)
    end
    p.days=button(p,L["Duration: 7 days"],562,173,245,function() V.days=V.days==1 and 7 or V.days==7 and 0 or 1;V:InvalidateCode();V:Refresh() end)
    local targetLabel=ns:RegionalNames() and L["Character · First name and surname (personal or guest)"] or L["Character · Name-Realm (personal or guest)"]
    p.target,p.caption,p.input=field(p,targetLabel,20,98,810,false)
    p.target:SetScript("OnTextChanged",function() V:InvalidateCode();V:Refresh() end)
    p.roster=button(p,L["Guest roster access: off"],20,173,260,function() V.allowRoster=not V.allowRoster;V:InvalidateCode();V:Refresh() end)
    p.events=button(p,L["Guest raid access: off"],296,173,245,function() V.allowEvents=not V.allowEvents;V:InvalidateCode();V:Refresh() end)
    p.tip=label(p,"",20,220,810,13,51)
    p.issue=button(p,L["Issue key"],20,287,245,function()
        if not can("invite") then V:Message(false,L["You do not have permission to invite players."]);return end
        local target=""
        if V.kind~="member" then
            target=namedTarget(ns.Trim(invitePanel.target:GetText()))
            if not target then
                V:Message(false,ns:RegionalNames() and L["Enter the first name and surname separated by a space."] or L["Enter the full character name as Name-Realm."])
                return
            end
        end
        V:InvalidateCode()
        local code,err=access:Invite(V.kind,target,V.days,V.kind=="guest" and V.allowRoster==true,V.kind=="guest" and V.allowEvents==true)
        V.pendingCode=type(code)=="string" and code or nil;V:Refresh()
        local tip=V.kind=="member" and L["Choose “Show and copy” and press Ctrl+C. Send the entire GL4. invitation privately. Anyone with a copy can forward it."]
            or L["Key issued. Click “Reveal key” to view it. Share it privately."]
        V:Message(V.pendingCode~=nil,V.pendingCode and tip or err)
    end,"primary")
    p.reveal=button(p,L["Reveal key"],280,287,260,function() V:ShowCode() end)
    p.note=label(p,"",20,339,810,12,45,"muted")
    -- Public opt-in marker and private invitations deliberately use separate
    -- fields. Only the marker belongs in the guild information.
    p.guildInfo=CreateFrame("Frame",nil,p);p.guildInfo:SetAllPoints(p)
    label(p.guildInfo,L["Automatic guild access"],20,281,810,16,nil,"accent")
    p.markerHint=label(p.guildInfo,"",20,307,810,12,44)
    p.marker,p.markerTitle,p.markerBox=field(p.guildInfo,L["Guild access marker"].." · "..(CTRL_KEY_TEXT or "Ctrl").."+C",20,357,565,false)
    p.marker:SetMaxLetters(255)
    p.marker:SetScript("OnTextChanged",function(edit,user)
        if user then edit:SetText(invitePanel.markerText or "");edit:HighlightText() end
    end)
    p.selectMarker=button(p.guildInfo,L["Select marker"],599,380,231,function()
        if not can("invite") or V.kind~="member" or V.page~="invite" then return end
        V:InvalidateCode()
        V:Message(true,"")
        V:Refresh(true)
        if not invitePanel.markerText then return end
        invitePanel.marker:SetFocus();invitePanel.marker:HighlightText()
    end)
    p=self.panels.rotate
    local rotatePanel=p
    p.heading=label(p,L["Rotate your private master key"],20,4,810,17)
    band(p,112,83)
    label(p,L["For best security, use KeyGenerator.html or a password manager. You can also generate a new key in WoW. Save it first. Confirming rotation replaces current access and requires new invitations."],20,45,810,12,56)
    masterField(p,L["New private master key"],130)
    p.apply=button(p,L["Prepare key rotation"],20,204,330,function()
        rotatePanel.mask();rotatePanel.master:ClearFocus()
        if role()~="admin" then V:Message(false,L["Only administrators can rotate the master key."]);return end
        local key=keyText(rotatePanel.master)
        if not master(key) then V:Message(false,L["The new master key must contain exactly 64 hex digits."]);return end
        if V.rotateKey~=key then V.rotateKey=key;rotatePanel.apply.label:SetText(L["Confirm key rotation"]);V:Message(true,L["Click again to replace the current credentials with the new master key."]);return end
        if V:Call("Rotate",key) then rotatePanel.master:SetText("") end
        V.rotateKey=nil;rotatePanel.apply.label:SetText(L["Prepare key rotation"])
    end,"danger")
    p=self.panels.leave
    local leavePanel=p
    p.heading=label(p,L["Leave this network"],20,4,810,17)
    band(p,32,76)
    p.instructions=label(p,"",20,45,810,12,50)
    p.apply=button(p,L["Leave network"],20,130,300,function()
        if not V.leaveConfirmed then V.leaveConfirmed=true;leavePanel.apply.label:SetText(L["Confirm departure"]);V:Message(true,L["Click again to leave this network."]);return end
        local ok=V:Call("Leave");if ok then V:Close() end
    end,"danger")
    self.status=label(f,"",20,605,815,12,32)
    self.divider=f:CreateTexture(nil,"ARTWORK")
    self.divider:SetSize(810,1);self.divider:SetPoint("TOPLEFT",20,-592)
    window:SetScript("OnHide",function() ns.UI:DismissPopups();V:Close() end)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomAccessWindow" end
    f:Show()
    self.window,self.pendingWindow=window,nil
end
-- The guide and the regular access window share the actual credential forms.
function V:BuildGuide()
    ns.Welcome:Build(self,surface,label,button)
end
function V:Selected()
    for _,member in ipairs(self.members or {}) do if member.name==self.selected then return member end end
end
-- The guide can preview any palette without changing the saved UI style.
-- Keep the credential widgets in place and move only their containing panel.
function V:Style(style,guide)
    local W=widgets()
    local c,modern=W.theme(style),style~="classic"
    self.style=style
    W.shell(self.window,self.content,860,650,"access",guide and L["Welcome guide"] or L["Access"],style)
    for _,font in ipairs(self.fonts) do
        local face=modern and font.size>=15 and c.heading or c.font
        font.object:SetFont(face,font.size,"")
        font.object:SetTextColor(unpack(modern and font.tone and c[font.tone] or c.text))
    end
    for _,edit in ipairs(self.inputs) do edit:SetFont(c.font,13,"") end
    for _,f in ipairs(self.frames) do W.skin(f,f.accessRole,false,style) end
    for _,strip in ipairs(self.bands) do
        strip:SetShown(modern)
        if modern then strip:SetColorTexture(unpack(strip.loomFill and c.tones.card or c.border)) end
    end
    self.divider:SetShown(modern and not guide)
    self.divider:SetColorTexture(unpack(c.border))
    self.status:SetTextColor(unpack(self.error and {1,.49,.42,1} or c.accent))
    for _,p in pairs(self.panels) do
        anchor(p,0,modern and 96 or 120)
        if p.heading then p.heading:SetShown(not (modern and guide)) end
    end
    if guide then
        anchor(self.panels.join.join,646,modern and 502 or 478)
        anchor(self.panels.create.create,630,modern and 502 or 478)
    end
end
function V:Refresh(localNavigation)
    if not self.window or not self.window:IsShown() or self.refreshing or self.closing then return end;self.refreshing=true
    local enabled=active()
    local paused=access.Paused and access:Paused()
    local roleChanged=self.lastRole~=role()
    if roleChanged then
        self:ClearSecrets();self.lastRole=role()
        self.selected,localNavigation=nil,false
    end
    local guide=ns.Welcome and ns.Welcome.step and ns.Welcome
    if self.guideButton then self.guideButton:SetShown(not guide) end
    local style=guide and guide:Palette() or ns.db.style
    local colors=widgets().theme(style);local classic=style=="classic"
    self:Style(style,guide)
    if self.lastActive~=enabled then self:ClearSecrets();self.page=enabled and "members" or "join";self.lastActive=enabled end
    if enabled and (self.page=="join" or self.page=="create") then self.page="members" end
    if paused and not guide then self.page="leave"
    elseif not enabled and self.page~="join" and self.page~="create" then self.page="join" end
    if self.page=="rotate" and role()~="admin" then self.page="members" end
    local departure=self.panels.leave
    departure.heading:SetText(paused and L["Access paused"] or L["Leave this network"])
    departure.instructions:SetText(paused and L["Your access is saved. Rejoin a listed guild on your main to resume. Only leave if you want to remove this membership and set up another network."]
        or L["You will need a valid key to rejoin. Click twice to confirm that you want to leave. GuildLoom will not send your key to other players."])
    local mayManage=ns.GuildPolicy and can("manage") or false
    if self.page=="guilds" and not mayManage then self.page="members" end
    self.panels.create.discoveryHint:SetShown(not guide)
    local mayInvite=can("invite")
    if self.page=="invite" and not mayInvite then self.page="members" end
    self.panels.join.guild:SetShown(ns.GuildJoin~=nil)
    self.panels.join.guildHint:SetShown(ns.GuildJoin~=nil)
    self.panels.join.guild:SetEnabled(not enabled and not access.pending)
    if guide then guide:Refresh(colors);self.page=guide.step
    else
        local pending=access.pending
        local panel=self.panels.join
        panel.join.label:SetText(pending and L["Waiting for confirmation"] or L["Join"])
        panel.join:SetEnabled(not pending)
        if panel.code.SetEnabled then panel.code:SetEnabled(not pending) end
        self.nav.create:SetEnabled(not pending)
        self.nav.join:SetEnabled(not pending)
        if pending then
            self.waiting=true
            self:Message(true,pending.member and L["Waiting for WoW to load your guild. Keep this window open."]
                or L["Waiting for the issuer to confirm. Keep this window open for up to one minute. Closing cancels the request."])
        elseif self.waiting then
            self.waiting=nil
            self:Message(enabled,access:Status())
        end
    end
    local index=0
    for _,id in ipairs({"join","create","members","invite","guilds","rotate","leave"}) do
        local visible=(not enabled and (id=="join" or id=="create")) or (enabled and (id=="members" or id=="leave" or id=="invite" and mayInvite or id=="rotate" and role()=="admin" or id=="guilds" and mayManage))
        if paused then visible=id=="leave" end
        if guide then visible=false end
        local b=self.nav[id];b:SetShown(visible)
        if visible then
            if classic then
                local stride=mayManage and 163 or 202
                anchor(b,20+index*stride,78);b:SetSize(stride-8,26);b.label:SetWidth(stride-18)
                b.label:SetTextColor(unpack(self.page==id and colors.accent or colors.text))
            else
                widgets().rail(b,self.window,index+1,id=="guilds" and "roster" or id,self.page==id,style)
            end
            index=index+1
        end
        self.panels[id]:SetShown(self.page==id)
    end
    guildSettings(self.panels.guilds,mayManage and self.page=="guilds",style)
    refreshOffer(self,guide)
    if self.guideButton and not guide then
        local b=self.guideButton
        if classic then
            anchor(b,630,13);b:SetSize(163,26);b.label:SetWidth(153)
        else
            widgets().rail(b,self.window,12,"help",false,style)
            b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",self.window,"BOTTOMLEFT",9,53)
        end
    end
    local summary=safe(access:Status())
    if enabled then summary=summary.." · "..(roles[role()] or L["No active access"]) end
    self.summary:SetText(summary)
    local name=safe(enabled and ns.db.label or "GuildLoom")
    self.title:SetText(classic and string.format(L["%s · Access"],name) or enabled and name or L["Manage access"])
    self.title:SetWidth(classic and self.window.loomBack:IsShown() and 496 or 600)
    self.title:SetTextColor(unpack(classic and colors.accent or colors.text))
    self.summary:SetTextColor(unpack(classic and colors.text or colors.muted))
    -- Search, selection and paging operate on the last sorted snapshot. Access
    -- changes and incoming peer updates always request a fresh list.
    if not localNavigation or not self.members then
        self.members=enabled and self.page=="members" and access:Members() or {}
    end
    local panel=self.panels.members;local query=(panel.search:GetText() or ""):lower();local rows={}
    panel.inviteGuild:SetShown(mayInvite)
    local showRanks=panel.ranks and enabled and role()~="guest"
    if panel.ranks then panel.ranks:SetShown(showRanks) end
    local searchWidth=showRanks and 374 or mayInvite and 512 or 810
    panel.searchBox:SetWidth(searchWidth)
    local feedback=enabled and access.FeedbackRecipient and can("other")
    local recipient=feedback and access:FeedbackRecipient()
    panel.searchTitle:SetWidth(feedback and 190 or searchWidth)
    panel.recipient:SetShown(feedback or false)
    panel.recipient:SetText(feedback and string.format(L["Suggestions go to %s. Bugs go to the owner."],safe(recipient or access.account.owner)) or "")
    for _,member in ipairs(self.members) do
        local searchable=table.concat({member.name,member.main or "",roles[member.role] or "",member.role or ""}," ")
        if query=="" or searchable:lower():find(query,1,true) then rows[#rows+1]=member end
    end
    self.maxOffset=math.max(0,#rows-10);self.offset=math.min(self.offset,self.maxOffset)
    panel.prev:SetEnabled(self.offset>0);panel.next:SetEnabled(self.offset<self.maxOffset)
    for i,row in ipairs(panel.rows) do
        if roleChanged or not row:IsMouseOver() then row.item=rows[i+self.offset] end
        row:SetShown(row.item~=nil)
        local member=row.item
        if member then
            local expires=tonumber(member.expires) or 0
            local expiry=expires==0 and L["Never"] or ((GetServerTime and expires<=GetServerTime()) and L["Expired"] or (date and date(L["%Y-%m-%d %H:%M"],expires) or tostring(expires)))
            local values={member.name,member.main or "–",roles[member.role] or member.role,expiry,member.blocked and L["Blocked"] or L["Active"]}
            local chosen=self.selected==member.name
            widgets().stripe(row,i,chosen,style)
            for j,text in ipairs(row.cells) do
                local tone=chosen and colors.accent or colors.text
                if not classic and not chosen then
                    if j==2 or j==4 then tone=colors.muted
                    elseif j==5 then tone=member.blocked and {1,.49,.42,1} or colors.accent end
                end
                text:SetText(safe(values[j]));text:SetTextColor(unpack(tone))
            end
        end
    end
    local selected=self:Selected()
    panel.selection:SetText(selected and string.format(L["Selected: %s"],safe(selected.name)) or L["Select a member to see available actions."])
    local other=selected and selected.name~=access.name and selected.role~="admin"
    local officer=selected and selected.role=="officer"
    local mayBlock=can("block")
    panel.block:SetShown(mayBlock)
    panel.block:SetEnabled(other and mayBlock and (not ns.Ranks or ns.Ranks:CanBlock(selected.name)) or false)
    panel.block.label:SetText(selected and selected.blocked and L["Unblock"] or L["Block"])
    panel.officer:SetShown(role()=="admin")
    panel.officer:SetEnabled(other and role()=="admin" and not selected.blocked and (officer or selected.role=="member") or false)
    panel.officer.label:SetText(selected and selected.role=="officer" and L["Remove officer role"] or L["Promote to officer"])
    local manageFeedback=feedback and can("manage") or false
    panel.feedback:SetShown(manageFeedback)
    panel.feedback:SetEnabled(manageFeedback and other and (officer or selected.role=="member")
        and not selected.blocked and selected.name==selected.main and selected.name~=recipient or false)
    panel.resetFeedback:SetShown(manageFeedback)
    panel.resetFeedback:SetEnabled(manageFeedback and recipient~=nil)
    local invite=self.panels.invite
    if not classic then
        for id,b in pairs(invite.kinds) do widgets().skin(b,"tab",self.kind==id,style) end
        widgets().skin(invite.roster,"toggle",self.allowRoster,style)
        widgets().skin(invite.events,"toggle",self.allowEvents,style)
    elseif not guide then
        for id,b in pairs(invite.kinds) do
            b.label:SetTextColor(unpack(self.kind==id and colors.accent or colors.text))
            b:SetBackdropBorderColor(unpack(self.kind==id and colors.accent or colors.border))
        end
    end
    invite.days:SetShown(self.kind=="guest")
    invite.caption:SetShown(self.kind~="member")
    invite.input:SetShown(self.kind~="member")
    invite.target:SetShown(self.kind~="member")
    local reusable=self.kind=="member"
    anchor(invite.tip,20,reusable and 92 or 220)
    anchor(invite.issue,20,reusable and 154 or 287)
    anchor(invite.reveal,280,reusable and 154 or 287)
    anchor(invite.note,20,reusable and 206 or 339)
    invite.issue.label:SetText(reusable and L["Create reusable key"] or L["Issue key"])
    invite.reveal.label:SetText(reusable and L["Show and copy"] or L["Reveal key"])
    invite.note:SetText(reusable and L["Choose “Show and copy” and press Ctrl+C. Send the entire GL4. invitation privately. Anyone with a copy can forward it."]
        or L["Keep keys out of WoW chat, screenshots, public profiles and diagnostics. To copy the key, press Ctrl+A, then Ctrl+C."])
    local showGuild=reusable and self.page=="invite" and ns.GuildJoin~=nil and mayInvite
    invite.guildInfo:SetShown(showGuild)
    local marker=showGuild and ns.GuildJoin:Marker() or nil
    if marker~=invite.markerText then
        invite.markerText=marker
        invite.marker:SetText(marker or "")
        invite.marker:ClearFocus()
    end
    invite.markerHint:SetText(not marker and L["Log in with an authorized character in a listed guild to get its marker."]
        or access.account and access.account.discovery and L["Your guild already gets a join offer while you are online. Only add the marker to guild information for automatic entry through this character. Never post keys."]
        or L["Paste only this public marker into your guild information. New members with GuildLoom join automatically while this character is online. Never post an invitation or master key."])
    invite.markerBox:SetShown(marker~=nil)
    invite.markerTitle:SetShown(marker~=nil)
    invite.selectMarker:SetShown(marker~=nil)
    if reusable then
        invite.tip:SetText(access.account and access.account.discovery and access.account.memberDiscovery
            and L["Invite one member from each partner guild. Once connected, any online network member in that guild can help others join. The reusable key also works offline."]
            or can("manage") and access.account and access.account.discovery
            and L["Ranks with invitation rights can offer access. To let all members help, open Access → Guilds. The reusable key also works offline."]
            or L["One key for all listed guilds. Redeem it once on a guild character to include your alts. The issuer can be offline."])
    elseif self.kind=="personal" then
        invite.tip:SetText(L["For one named character, even without a guild. Redeem once to include their alts. Stay online together for the first sign-in."])
    else
        invite.tip:SetText(L["For this character only. Set the duration and optional permissions above. Time starts when you issue the key. Stay online together for the first sign-in."])
    end
    invite.days.label:SetText(self.days==0 and L["Duration: unlimited"] or (self.days==1 and L["Duration: 1 day"] or L["Duration: 7 days"]))
    invite.roster:SetShown(self.kind=="guest");invite.events:SetShown(self.kind=="guest")
    invite.roster.label:SetText(self.allowRoster and L["Guest roster access: on"] or L["Guest roster access: off"])
    invite.events.label:SetText(self.allowEvents and L["Guest raid access: on"] or L["Guest raid access: off"])
    invite.issue:SetEnabled(mayInvite);invite.reveal:SetEnabled(self.pendingCode~=nil)
    if not self.leaveConfirmed then self.panels.leave.apply.label:SetText(L["Leave network"]) end
    self.refreshing=nil
end
function V:Open(guided)
    if not guided and ns.Welcome and ns.Welcome.step then self:Close() end
    if not self.window then self:Create() end
    local f=self.window
    if not f:IsShown() then
        self.lastActive=nil;self:ClearSecrets()
        self:Message(true,"")
        self.panels.create.name:SetText("")
        self.panels.create.guilds:SetText("")
    end
    ns.UI:Present(f);self:Refresh()
end
