local ADDON,ns=...
local unpack=unpack or table.unpack
local V={page="join",offset=0,kind="member",days=7}
ns.AccessUI=V
local roles={admin="Administrator",officer="Offizier",member="Mitglied",twink="Twink",guest="Gast"}
local function safe(value) return ns:SafeText(tostring(value or "")) end
local function api() return ns.Access end
local function active() return api() and api():Active()==true end
local function role() return api() and api():Role() end
local function can(permission) return active() and api():Can(permission)==true end
local function widgets() return ns.UI.Widgets end
local function surface(kind,name,parent)
    local f=widgets().surface(kind,name,parent);V.frames=V.frames or {};V.frames[#V.frames+1]=f;return f
end
local function label(parent,value,x,y,width,size,wrap)
    local f=widgets().text(parent,size or 12,"TOPLEFT",x,-y,width);f:SetText(value)
    if wrap then f:SetWordWrap(true);f:SetHeight(wrap) end
    V.fonts=V.fonts or {};V.fonts[#V.fonts+1]={object=f,size=size or 12}
    return f
end
local function button(parent,value,x,y,width,callback)
    local b=widgets().button(parent,value,width,x,-y,callback)
    V.frames=V.frames or {};V.frames[#V.frames+1]=b
    V.fonts=V.fonts or {};V.fonts[#V.fonts+1]={object=b.label,size=12};return b
end
local function field(parent,title,x,y,width,secret,multiline)
    label(parent,title,x,y,width,12)
    local bg=surface("Frame",nil,parent);bg:SetSize(width,multiline and 82 or 30);bg:SetPoint("TOPLEFT",x,-y-21)
    local clip
    if multiline then
        clip=CreateFrame("ScrollFrame",nil,bg);clip:SetPoint("TOPLEFT",7,-5);clip:SetPoint("BOTTOMRIGHT",-7,5)
        clip:EnableMouseWheel(true);clip:SetScript("OnMouseWheel",function(self,delta) self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*24))) end)
    end
    local edit=CreateFrame("EditBox",nil,clip or bg)
    if multiline then
        edit:SetSize(width-20,72);clip:SetScrollChild(edit)
        local measure=bg:CreateFontString(nil,"BACKGROUND");measure:SetFont(widgets().theme().font,13);measure:SetWidth(width-20);measure:SetWordWrap(true);measure:Hide()
        edit:SetScript("OnTextChanged",function(self) measure:SetText(self:GetText() or "");self:SetHeight(math.max(72,measure:GetStringHeight()+8)) end)
        edit:SetScript("OnCursorChanged",function(_,_,y,_,height)
            local top=-y;local scroll=clip:GetVerticalScroll()
            if top<scroll then clip:SetVerticalScroll(top) elseif top+height>scroll+clip:GetHeight() then clip:SetVerticalScroll(top+height-clip:GetHeight()) end
        end)
    else edit:SetPoint("TOPLEFT",8,-5);edit:SetPoint("BOTTOMRIGHT",-8,5) end
    edit:SetFont(widgets().theme().font,13);edit:SetAutoFocus(false);edit:SetMultiLine(multiline or false)
    edit:SetMaxLetters(secret and 65535 or (multiline and 2400 or 120))
    if edit.SetPassword then edit:SetPassword(secret or false) end
    edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    if not multiline then edit:SetScript("OnEnterPressed",function(self) self:ClearFocus() end) end
    V.inputs=V.inputs or {};V.inputs[#V.inputs+1]=edit
    if secret then V.secrets=V.secrets or {};V.secrets[#V.secrets+1]=edit end
    return edit
end
local function guilds(value)
    local result={};for part in (value or ""):gmatch("[^\r\n;,]+") do local name=ns.Trim(part);if name~="" then result[#result+1]=name end end;return result
end
local function master(value) return type(value)=="string" and #value==64 and value:match("^[a-fA-F0-9]+$")~=nil end
local function namedTarget(value)
    return type(value)=="string" and value:match("^.+%-.+$") and ns:CanonicalName(value)
end
function V:Message(ok,value)
    if not self.status then return end
    self.status:SetText(safe(value or ""));self.status:SetTextColor(unpack((ok and widgets().theme().accent) or {1,.4,.32,1}))
end
function V:ClearSecrets()
    self.pendingCode=nil;self.rotateKey=nil;self.leaveConfirmed=nil
    for _,edit in ipairs(self.secrets or {}) do edit:SetText("");edit:ClearFocus() end
end
function V:InvalidateCode()
    self.pendingCode=nil
    if self.copy then self.copy.edit:SetText("");self.copy:Hide() end
end
function V:Close()
    if self.closing then return end;self.closing=true
    self:ClearSecrets()
    for _,edit in ipairs(self.inputs or {}) do edit:SetText("");edit:ClearFocus() end
    for _,panel in pairs(self.panels or {}) do panel:Hide() end
    if self.copy then self.copy:Hide();self.copy.edit:SetText("") end
    if self.window then self.window:Hide() end
    self.lastActive=nil;self.selected=nil;self.offset=0;self.closing=nil
end
function V:Call(method,...)
    if not api() or type(api()[method])~="function" then self:Message(false,"Zugangsverwaltung ist noch nicht verfügbar.");return end
    local ok,message=api()[method](api(),...)
    self:Refresh();self:Message(ok,message or (ok and "Gespeichert." or "Aktion fehlgeschlagen."));return ok,message
end
function V:ShowCode()
    if not self.pendingCode then self:Message(false,"Erst einen Einladungsschlüssel ausstellen.");return end
    if not self.copy then
        local f=surface("Frame","GuildLoomAccessCopy",self.window);self.copy=f
        f:SetSize(710,230);f:SetPoint("CENTER");f:SetFrameStrata("FULLSCREEN_DIALOG");f:EnableMouse(true)
        label(f,"Vertraulicher Einladungsschlüssel",18,16,670,18)
        label(f,"Nur persönlich an die berechtigte Person weitergeben. Niemals in WoW-Chat, Screenshots, öffentliche Profile oder Fehlerberichte kopieren.",18,48,670,12,42)
        f.edit=field(f,"Vollständiger Schlüssel · Strg+A / Strg+C",18,102,670,true)
        button(f,"Alles markieren",18,187,190,function() f.edit:SetFocus();f.edit:HighlightText() end)
        button(f,"Verbergen",502,187,186,function() f.edit:SetText("");f:Hide() end)
        f:SetScript("OnHide",function() f.edit:SetText("") end);f:Hide()
    end
    if self.copy.edit.SetPassword then self.copy.edit:SetPassword(false) end
    self.copy.edit:SetText(self.pendingCode);self.copy:Show();self.copy:Raise()
end
function V:Go(page)
    self:ClearSecrets();self.selected=nil;self.offset=0;self.page=page
    if self.copy then self.copy:Hide() end
    self:Message(true,"");self:Refresh()
end
function V:Create()
    if self.window then return end
    local W=widgets();local f=surface("Frame","GuildLoomAccessWindow",UIParent);self.window=f
    f:SetSize(860,650);f:SetPoint("CENTER");f:SetFrameStrata("FULLSCREEN_DIALOG");W.movable(f);f:EnableMouse(true)
    self.title=label(f,"GuildLoom · Zugang",20,17,770,21)
    self.summary=label(f,"",20,48,815,12)
    button(f,"×",807,13,30,function() V:Close() end)
    self.nav={}
    for i,item in ipairs({{"join","Beitreten"},{"create","Allianz erstellen"},{"members","Mitglieder"},{"invite","Einladen"},{"rotate","Schlüsselwechsel"},{"leave","Verlassen"}}) do
        local id=item[1];self.nav[id]=button(f,item[2],20+(i-1)*136,78,128,function() V:Go(id) end)
    end
    self.panels={}
    for _,id in ipairs({"join","create","members","invite","rotate","leave"}) do
        local p=CreateFrame("Frame",nil,f);p:SetPoint("TOPLEFT",0,-120);p:SetSize(860,470);self.panels[id]=p
    end
    local p=self.panels.join
    label(p,"Mit einem vollständigen Einladungsschlüssel beitreten",20,6,810,17)
    label(p,"Füge den langen Schlüssel vollständig ein. Er wird verdeckt angezeigt. Schlüssel gehören niemals in einen Chat. Persönliche Einladungen können auf die Bestätigung des online befindlichen Ausstellers warten.",20,42,810,12,45)
    p.code=field(p,"Einladungsschlüssel",20,106,810,true)
    local joinPanel=p
    p.join=button(p,"Beitreten",20,176,190,function()
        local code=ns.Trim(joinPanel.code:GetText())
        if code=="" then V:Message(false,"Bitte den vollständigen Einladungsschlüssel einfügen.");return end
        if code:sub(1,4)=="GL1/" then V:Message(false,"Dieser alte öffentliche Profilcode ist kein Zugangsschlüssel.");return end
        V:Call("Join",code);joinPanel.code:SetText("")
    end)
    label(p,"Noch kein Zugang? Bitte einen Administrator oder ein einladungsberechtigtes Mitglied um einen persönlichen Schlüssel bitten.",20,230,810,12,42)
    p=self.panels.create
    label(p,"Eine eigene Allianz erstellen",20,3,810,17)
    p.name=field(p,"Name der Gildenallianz",20,39,810,false)
    p.guilds=field(p,"Gilden · ein vollständiger Name pro Zeile",20,105,810,false,true)
    label(p,"Erzeuge außerhalb des Spiels einen zufälligen privaten 64-stelligen Hex-Masterschlüssel: Interface/AddOns/GuildLoom/Schluessel.html oder Passwortmanager. Sichere ihn privat. GuildLoom zeigt ihn später nicht erneut an.",20,215,810,12,47)
    p.master=field(p,"Privater Masterschlüssel · 64 Hex-Zeichen",20,281,810,true)
    local createPanel=p
    p.create=button(p,"Allianz erstellen",20,352,206,function()
        local name=ns.Trim(createPanel.name:GetText());local list=guilds(createPanel.guilds:GetText());local key=ns.Trim(createPanel.master:GetText())
        if name=="" or #name>48 or name:find("[%c|]") then V:Message(false,"Allianzname: 1–48 Bytes ohne Steuerzeichen oder |.");return end
        if #list<1 or #list>32 then V:Message(false,"Bitte 1–32 Gilden angeben.");return end
        local seen={};for _,g in ipairs(list) do if #g>64 or g:find("[%c|]") or seen[g:lower()] then V:Message(false,"Gildennamen prüfen: maximal 64 Bytes, keine Duplikate.");return end;seen[g:lower()]=true end
        if not master(key) then V:Message(false,"Masterschlüssel: genau 64 Hex-Zeichen (0–9, a–f).");return end
        V:Call("Create",name,list,key);createPanel.master:SetText("")
    end)
    p=self.panels.members
    p.search=field(p,"Mitglieder suchen",20,0,810,false)
    p.search:SetScript("OnTextChanged",function() V.offset=0;V:Refresh() end)
    local columns={{"Name",20,210},{"Main",235,185},{"Rolle",435,100},{"Ablauf",545,130},{"Status",690,140}}
    for _,col in ipairs(columns) do label(p,col[1],col[2],71,col[3],11) end
    p.rows={};for i=1,10 do
        local row=CreateFrame("Button",nil,p);row:SetPoint("TOPLEFT",20,-93-(i-1)*30);row:SetSize(810,29);row.cells={}
        for j,col in ipairs(columns) do row.cells[j]=label(row,"",col[2]-20,5,col[3],12) end
        row:SetScript("OnClick",function(self) if self.item then V.selected=self.item.name;V:Refresh() end end);p.rows[i]=row
        row:SetScript("OnEnter",function(self)
            if not self.item or not GameTooltip then return end
            local member=self.item;GameTooltip:SetOwner(self,"ANCHOR_RIGHT");GameTooltip:SetText(safe(member.name))
            GameTooltip:AddLine("Main: "..safe(member.main or "–"),.8,.85,.9,true)
            GameTooltip:AddLine("Rolle: "..safe(roles[member.role] or member.role),.8,.85,.9,true)
            GameTooltip:AddLine(member.blocked and "Gesperrt" or "Aktiv",.8,.85,.9);GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end;V:Refresh() end)
    end
    p.prev=button(p,"Zurück",20,399,100,function() V.offset=math.max(0,V.offset-10);V:Refresh() end)
    p.next=button(p,"Weiter",130,399,100,function() V.offset=math.min(V.maxOffset or 0,V.offset+10);V:Refresh() end)
    p.selection=label(p,"",248,407,582,11)
    p.block=button(p,"Sperren",20,438,180,function() local member=V:Selected();if member and can("manage") then V:Call("Block",member.name,not member.blocked) end end)
    p.officer=button(p,"Offizier ernennen",213,438,220,function() local member=V:Selected();if member and role()=="admin" then V:Call("Officer",member.name,member.role~="officer") end end)
    p=self.panels.invite
    local invitePanel=p
    label(p,"Zugang persönlich und vertraulich weitergeben",20,2,810,17)
    p.kind=button(p,"Mitgliederschlüssel",20,40,260,function()
        local kinds={"member","personal","guest"};local index=V.kind=="member" and 1 or V.kind=="personal" and 2 or 3
        V.kind=kinds[index%3+1];V:InvalidateCode();V:Refresh()
    end)
    p.days=button(p,"Laufzeit: 7 Tage",296,40,245,function() V.days=V.days==1 and 7 or V.days==7 and 0 or 1;V:InvalidateCode();V:Refresh() end)
    p.target=field(p,"Zielcharakter · Name-Realm (persönlich / Gast)",20,98,810,false)
    p.target:SetScript("OnTextChanged",function() V:InvalidateCode();V:Refresh() end)
    p.roster=button(p,"Gast: Liste aus",20,173,260,function() V.allowRoster=not V.allowRoster;V:InvalidateCode();V:Refresh() end)
    p.events=button(p,"Gast: Raids aus",296,173,245,function() V.allowEvents=not V.allowEvents;V:InvalidateCode();V:Refresh() end)
    label(p,"Mitgliederschlüssel sind weitergebbare Zugangsdaten. Persönliche und Gast-Einladungen gelten für den Zielcharakter. Gäste erhalten nur die ausdrücklich gewählten Listen-/Raidrechte.",20,220,810,12,43)
    p.issue=button(p,"Schlüssel ausstellen",20,287,245,function()
        if not can("invite") then V:Message(false,"Keine Berechtigung zum Einladen.");return end
        local target=ns.Trim(invitePanel.target:GetText())
        if V.kind~="member" then target=namedTarget(target);if not target then V:Message(false,"Bitte den vollständigen Zielcharakter als Name-Realm angeben.");return end else target="" end
        V:InvalidateCode()
        local code,err=api():Invite(V.kind,target,V.days,V.kind=="guest" and V.allowRoster==true,V.kind=="guest" and V.allowEvents==true)
        V.pendingCode=type(code)=="string" and code or nil;V:Refresh()
        V:Message(V.pendingCode~=nil,V.pendingCode and "Schlüssel ausgestellt. Erst „Vertraulich anzeigen“ macht ihn sichtbar. Persönlich weitergeben." or err)
    end)
    p.reveal=button(p,"Vertraulich anzeigen",280,287,260,function() V:ShowCode() end)
    label(p,"Nicht in WoW-Chat senden. Keine Schlüssel in Screenshots, öffentliche Profile oder Diagnosen übernehmen. Zum Kopieren anschließend Strg+A / Strg+C verwenden.",20,339,810,12,45)
    p=self.panels.rotate
    local rotatePanel=p
    label(p,"Privaten Masterschlüssel wechseln",20,4,810,17)
    label(p,"Nur Administratoren. Erzeuge außerhalb des Spiels einen neuen zufälligen 64-stelligen Hex-Schlüssel mit Schluessel.html oder einem Passwortmanager. Der bestehende Zugang wird ersetzt. Sichere den neuen Schlüssel und plane die Weitergabe neuer Einladungen.",20,45,810,12,56)
    p.master=field(p,"Neuer privater Masterschlüssel",20,130,810,true)
    p.master:SetScript("OnTextChanged",function() V.rotateKey=nil;if rotatePanel.apply then rotatePanel.apply.label:SetText("Schlüsselwechsel vorbereiten") end end)
    p.apply=button(p,"Schlüsselwechsel vorbereiten",20,204,330,function()
        if role()~="admin" then V:Message(false,"Nur Administratoren dürfen den Masterschlüssel wechseln.");return end
        local key=ns.Trim(rotatePanel.master:GetText())
        if not master(key) then V:Message(false,"Neuer Masterschlüssel: genau 64 Hex-Zeichen.");return end
        if V.rotateKey~=key then V.rotateKey=key;rotatePanel.apply.label:SetText("Schlüsselwechsel bestätigen");V:Message(true,"Erneut klicken, um den bisherigen Zugang durch den neuen Masterschlüssel zu ersetzen.");return end
        V:Call("Rotate",key);rotatePanel.master:SetText("");V.rotateKey=nil
    end)
    p=self.panels.leave
    local leavePanel=p
    label(p,"Diesen Zugang verlassen",20,4,810,17)
    label(p,"Für einen erneuten Beitritt benötigst du einen gültigen Schlüssel. Erst der zweite Klick bestätigt das Verlassen. Es wird keine Nachricht mit einem Schlüssel an andere Spieler gesendet.",20,45,810,12,50)
    p.apply=button(p,"Verlassen vorbereiten",20,130,300,function()
        if not V.leaveConfirmed then V.leaveConfirmed=true;leavePanel.apply.label:SetText("Verlassen bestätigen");V:Message(true,"Erneut klicken, um diesen Zugang zu verlassen.");return end
        local ok=V:Call("Leave");if ok then V:Close() end
    end)
    self.status=label(f,"",20,605,815,12,32)
    f:SetScript("OnHide",function() V:Close() end)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomAccessWindow" end
    f:Hide()
end
function V:Selected()
    for _,member in ipairs(self.members or {}) do if member.name==self.selected then return member end end
end
function V:Refresh()
    if not self.window or not self.window:IsShown() or self.refreshing or self.closing then return end;self.refreshing=true
    local enabled=active()
    if self.lastRole~=role() then self:ClearSecrets();self:InvalidateCode();self.lastRole=role() end
    local colors=widgets().theme();local classic=ns.db.style=="classic"
    for _,f in ipairs(self.frames or {}) do
        f:SetBackdrop({bgFile=classic and "Interface\\Tooltips\\UI-Tooltip-Background" or "Interface\\Buttons\\WHITE8X8",
            edgeFile=classic and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\Buttons\\WHITE8X8",
            tile=classic,tileSize=16,edgeSize=classic and 12 or 1/math.max(.1,f:GetEffectiveScale()),insets={left=3,right=3,top=3,bottom=3}})
        f:SetBackdropColor(unpack(colors.bg));f:SetBackdropBorderColor(unpack(colors.border))
    end
    for _,font in ipairs(self.fonts or {}) do font.object:SetFont(colors.font,font.size);font.object:SetTextColor(unpack(colors.text)) end
    for _,edit in ipairs(self.inputs or {}) do edit:SetFont(colors.font,13) end
    if self.lastActive~=enabled then self:ClearSecrets();self:InvalidateCode();self.page=enabled and "members" or "join";self.lastActive=enabled end
    if enabled and (self.page=="join" or self.page=="create") then self.page="members" end
    if not enabled and self.page~="join" and self.page~="create" then self.page="join" end
    if self.page=="rotate" and role()~="admin" then self.page="members" end
    if self.page=="invite" and not can("invite") then self.page="members" end
    local index=0
    for _,id in ipairs({"join","create","members","invite","rotate","leave"}) do
        local visible=(not enabled and (id=="join" or id=="create")) or (enabled and (id=="members" or id=="leave" or id=="invite" and can("invite") or id=="rotate" and role()=="admin"))
        local b=self.nav[id];b:SetShown(visible)
        if visible then b:ClearAllPoints();b:SetPoint("TOPLEFT",20+index*202,-78);b:SetWidth(194);b.label:SetWidth(184);index=index+1 end
        b.label:SetTextColor(unpack(self.page==id and widgets().theme().accent or widgets().theme().text))
        self.panels[id]:SetShown(self.page==id)
    end
    self.summary:SetText(safe(api() and api():Status() or "Zugangsverwaltung nicht verfügbar").." · "..(roles[role()] or "Kein aktiver Zugang"))
    self.title:SetText(safe((ns.db.label or "GuildLoom").." · Zugang"))
    self.title:SetTextColor(unpack(widgets().theme().accent))
    self.members=enabled and api():Members() or {}
    local panel=self.panels.members;local query=(panel.search:GetText() or ""):lower();local rows={}
    for _,member in ipairs(self.members) do
        if query=="" or (member.name.." "..tostring(member.main or "").." "..tostring(member.role or "")):lower():find(query,1,true) then rows[#rows+1]=member end
    end
    self.maxOffset=math.max(0,#rows-10);self.offset=math.min(self.offset,self.maxOffset)
    panel.prev:SetEnabled(self.offset>0);panel.next:SetEnabled(self.offset<self.maxOffset)
    for i,row in ipairs(panel.rows) do
        if not row:IsMouseOver() then row.item=rows[i+self.offset] end
        row:SetShown(row.item~=nil)
        local member=row.item
        if member then
            local expires=tonumber(member.expires) or 0
            local expiry=expires==0 and "Unbefristet" or ((GetServerTime and expires<=GetServerTime()) and "Abgelaufen" or (date and date("%d.%m.%Y %H:%M",expires) or tostring(expires)))
            local values={member.name,member.main or "–",roles[member.role] or member.role,expiry,member.blocked and "Gesperrt" or "Aktiv"}
            for j,text in ipairs(row.cells) do text:SetText(safe(values[j]));text:SetTextColor(unpack(self.selected==member.name and widgets().theme().accent or widgets().theme().text)) end
        end
    end
    local selected=self:Selected()
    panel.selection:SetText(selected and ("Auswahl: "..safe(selected.name)) or "Mitglied anklicken, um Aktionen auszuwählen.")
    panel.block:SetShown(can("manage"));panel.block:SetEnabled(selected~=nil and can("manage"))
    panel.block.label:SetText(selected and selected.blocked and "Entsperren" or "Sperren")
    panel.officer:SetShown(role()=="admin");panel.officer:SetEnabled(selected~=nil and role()=="admin")
    panel.officer.label:SetText(selected and selected.role=="officer" and "Offizier entziehen" or "Offizier ernennen")
    local invite=self.panels.invite
    invite.kind.label:SetText(({member="Mitgliederschlüssel",personal="Persönliche Einladung",guest="Gast-Einladung"})[self.kind])
    invite.days.label:SetText(self.days==0 and "Laufzeit: unbefristet" or ("Laufzeit: "..self.days..(self.days==1 and " Tag" or " Tage")))
    invite.roster:SetShown(self.kind=="guest");invite.events:SetShown(self.kind=="guest")
    invite.roster.label:SetText("Gast: Liste "..(self.allowRoster and "ein" or "aus"));invite.events.label:SetText("Gast: Raids "..(self.allowEvents and "ein" or "aus"))
    invite.issue:SetEnabled(can("invite"));invite.reveal:SetEnabled(self.pendingCode~=nil)
    if not self.leaveConfirmed then self.panels.leave.apply.label:SetText("Verlassen vorbereiten") end
    self.refreshing=nil
end
function V:Open()
    if not self.window then self:Create() end
    local f=self.window
    if not f:IsShown() then
        self.lastActive=nil;self:ClearSecrets()
        self.panels.create.name:SetText(ns.db.label or "")
        self.panels.create.guilds:SetText(table.concat(ns.db.guilds or {},"\n"))
    end
    f:SetScale(math.min(1,(UIParent:GetWidth()-24)/860,(UIParent:GetHeight()-24)/650))
    f:Show();f:Raise();self:Refresh()
end
