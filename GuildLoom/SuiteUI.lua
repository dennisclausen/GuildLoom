local ADDON, ns = ...
local unpack = unpack or table.unpack
local S = { tab="office", offset=0, selected={}, controls={} }
ns.SuiteUI = S
local tabs={
    {id="office",label="Ämter",kind="OFFICE"},{id="rooms",label="Räume"},
    {id="applications",label="Bewerbungen",kind="APPLICATION"},{id="ledger",label="Kasse",kind="LEDGER"},
    {id="map",label="Karte"},{id="games",label="Spiele",kind="GAME"},
    {id="notice",label="Pinnwand",kind="NOTICE"},{id="events",label="Termine",kind="EVENT"},{id="craft",label="Handwerk",kind="CRAFT"},
    {id="groups",label="Gruppensuche",kind="GROUP"},{id="requests",label="Anfragen",kind="REQUEST"},{id="polls",label="Umfragen",kind="POLL"},
}
local byID={}; for _,t in ipairs(tabs) do byID[t.id]=t end
function S:TabCategory(id)
    id=id or self.tab
    local kind=byID[id] and byID[id].kind
    return kind and ns.Features:Category(kind) or (id=="map" and "roster" or id=="rooms" and "groups" or "other")
end
function S:AllowedTab(id)
    return not ns.Access or (ns.Access:Active() and ns.Access:Can(self:TabCategory(id)))
end
local palettes={
    modern={bg={.105,.113,.121,.96},border={.02,.025,.03,1},accent={.24,.72,.95,1},text={.93,.94,.96,1},muted={.62,.65,.69,1},font="Fonts\\ARIALN.TTF"},
    classic={bg={.09,.07,.045,.98},border={.68,.51,.24,1},accent={1,.82,.36,1},text={1,.94,.81,1},muted={.72,.66,.52,1},font="Fonts\\FRIZQT__.TTF"},
}
local function palette() return palettes[ns.db.style] or palettes.modern end
local function display(value) return tostring(value or ""):gsub("|","||"):gsub("[%z\1-\9\11-\31\127]"," ") end
local function single(value) return ns:SafeText(value) end
local function source(value) return value=="local" and "lokal" or value=="guild" and "eigene Gilde" or "gemeldet" end
local function own(record)
    local name=ns.Features:Self()
    return record and type(name)=="string" and record.owner:lower()==name:lower()
end
local function style(frame)
    local p=palette(); local classic=ns.db.style=="classic"
    frame:SetBackdrop({bgFile=classic and "Interface\\Tooltips\\UI-Tooltip-Background" or "Interface\\Buttons\\WHITE8X8",
        edgeFile=classic and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\Buttons\\WHITE8X8",
        tile=classic,tileSize=16,edgeSize=classic and 12 or 1/math.max(.1,frame:GetEffectiveScale()),
        insets={left=classic and 3 or 1,right=classic and 3 or 1,top=classic and 3 or 1,bottom=classic and 3 or 1}})
    frame:SetBackdropColor(unpack(p.bg)); frame:SetBackdropBorderColor(unpack(p.border))
end
local function surface(kind,parent)
    local f=CreateFrame(kind or "Frame",nil,parent,"BackdropTemplate")
    S.surfaces=S.surfaces or {}; S.surfaces[#S.surfaces+1]=f; style(f); return f
end
local function label(parent,size,x,y,width,wrap)
    local f=parent:CreateFontString(nil,"OVERLAY")
    f:SetFont(palette().font,size); f:SetTextColor(unpack(palette().text)); f:SetJustifyH("LEFT")
    f:SetWordWrap(wrap or false); f:SetPoint("TOPLEFT",x,y); f:SetWidth(width)
    S.fonts=S.fonts or {}; S.fonts[#S.fonts+1]={object=f,size=size}; return f
end
local function button(parent,title,width,x,y,callback)
    local b=surface("Button",parent); b:SetPoint("TOPLEFT",x,y); b:SetSize(width,26)
    b.label=label(b,12,5,-6,width-10); b.label:SetJustifyH("CENTER"); b.label:SetText(title)
    b:SetScript("OnClick",callback)
    b:SetScript("OnEnter",function(self) self:SetBackdropBorderColor(unpack(palette().accent)) end)
    b:SetScript("OnLeave",function(self) self:SetBackdropBorderColor(unpack(palette().border)) end)
    return b
end
local function field(parent,index)
    local t=label(parent,11,0,-(index-1)*42,252)
    local bg=surface("Frame",parent); bg:SetPoint("TOPLEFT",0,-15-(index-1)*42); bg:SetSize(254,24)
    local e=CreateFrame("EditBox",nil,bg); e:SetPoint("TOPLEFT",7,-3); e:SetPoint("BOTTOMRIGHT",-7,3)
    e:SetFont(palette().font,12); e:SetAutoFocus(false); e:SetMaxLetters(256)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    return {title=t,bg=bg,edit=e}
end
local function screenFit(frame)
    frame:SetScale(math.min(1,math.max(.25,(UIParent:GetWidth()-24)/900),math.max(.25,(UIParent:GetHeight()-24)/720)))
end
local function makeMovable(frame)
    frame:SetMovable(true); frame:SetClampedToScreen(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
end
function S:Message(text,isError)
    self.window.message:SetText(display(text or ""))
    self.window.message:SetTextColor(unpack(isError and {1,.4,.32,1} or palette().accent))
end
function S:Action(callback,message)
    if not self:AllowedTab() then self:Refresh();self:Message("Für diesen Bereich fehlt die Verbundberechtigung.",true);return end
    self:Message(""); local result,err=callback()
    if result==nil or result==false then self:Message(err or "Aktion nicht verfügbar.",true); return end
    self:Refresh(); self:Message(message or "Gespeichert."); return result
end
function S:ShowCopy(title,value)
    if not self:AllowedTab() then self:Message("Keine Verbundberechtigung für diesen Export.",true);return end
    if value==nil then self:Message("Keine Daten für den Export vorhanden.",true); return end
    if not self.copy then
        local f=surface("Frame",self.window); self.copy=f; f:SetSize(650,500); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        f.title=label(f,18,16,-14,580)
        f.hint=label(f,11,16,-43,600); f.hint:SetText("Text anklicken · Strg+A und Strg+C zum Kopieren. Änderungen hier werden nicht gespeichert.")
        local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",16,-74); scroll:SetPoint("BOTTOMRIGHT",-38,55)
        local edit=CreateFrame("EditBox",nil,scroll); edit:SetWidth(578); edit:SetHeight(350); edit:SetMultiLine(true)
        edit:SetFont(palette().font,12); edit:SetAutoFocus(false); scroll:SetScrollChild(edit)
        edit:SetScript("OnEscapePressed",function() f:Hide() end)
        edit:SetScript("OnCursorChanged",function(_,_,cursorY,_,cursorHeight)
            local position=-cursorY; local offset=scroll:GetVerticalScroll()
            if position<offset then scroll:SetVerticalScroll(position)
            elseif position+cursorHeight>offset+scroll:GetHeight() then scroll:SetVerticalScroll(position+cursorHeight-scroll:GetHeight()) end
        end)
        f.edit=edit; f.scroll=scroll
        f.measure=f:CreateFontString(nil,"BACKGROUND"); f.measure:SetFont(palette().font,12); f.measure:SetWidth(578); f.measure:SetWordWrap(true); f.measure:Hide()
        button(f,"Alles markieren",160,16,-459,function() edit:SetFocus(); edit:HighlightText() end)
        button(f,"Schließen",130,504,-459,function() f:Hide() end); f:Hide()
    end
    self.copy.title:SetText(display(title)); self.copy.edit:SetFont(palette().font,12)
    self.copy.measure:SetFont(palette().font,12); self.copy.measure:SetText(tostring(value))
    self.copy.edit:SetText(tostring(value)); self.copy.edit:SetHeight(math.max(350,self.copy.measure:GetStringHeight()+20))
    self.copy.scroll:SetVerticalScroll(0); self.copy:Show(); self.copy:Raise()
    self.copyCategory=self:TabCategory();self.copyRecord=self:Selection()
end
local definitions={
    office={fields={"Spieler (Name-Realm)","Amt / Titel"},hint="Ämter sind Verbundangaben. Vergeben darf sie nur der native Gildenmeister der eigenen Gilde."},
    rooms={fields={"Nachricht (optional)"},hint="Offizierschat bleibt auf die eigene Gilde begrenzt. Gruppen- und Handelsraum sind normale WoW-Channels."},
    applications={fields={"Zielgilde","Interne Notiz","Wunschrolle","Kandidat (für Erfassung)"},hint="Nur lokal: Bewerbungen und Entscheidungen werden nicht geteilt. Native Einladungsrechte bleiben erforderlich."},
    ledger={fields={"Betrag (+/- Gold oder g/s/c)","Grund","Referenz (optional)"},hint="Nur lokales Kassenbuch. Kein Bankkontostand oder Goldtransfer. Native Ränge 0/1 buchen; Korrekturen als Gegenbuchung."},
    map={fields={},hint="Gebiete aus aktuellen Online-Meldungen. Native Karte nur für verfügbare Karten; keine erfundenen Positionen oder Layer."},
    games={fields={},hint=""},notice={fields={"Mitteilung"},hint="Öffentliche Verbund-Pinnwand. Eigene Einträge lassen sich bearbeiten und löschen."},
    events={fields={"Titel","UTC: YYYY-MM-DD HH:MM","Treffpunkt","Meine Rolle (Tank/Heiler/DD/Flex)","Öffentliche Anmeldenotiz","Einzuladender Charakter"},hint="UTC-Termine werden chronologisch angezeigt. Rollen und Zusagen werden nach Freigabe geteilt. Einladung nur per Klick."},
    craft={fields={"Beruf","Angebot / Gesuch"},hint="Öffentliche Angebote und Gesuche im Verbund. Kontaktaufnahme im normalen WoW-Chat."},
    groups={fields={"Aktivität / Dungeon / Raid","Rolle (Tank/Heiler/DD/Flex)","Freie Plätze (1–40)","Ablauf in Minuten (1–1440)","Öffentliche Notiz"},hint="Gesuche und Angebote laufen automatisch ab. Anfrage und Bestätigung sind getrennt von der Gruppeneinladung."},
    requests={fields={"Öffentliche Antwortnotiz"},hint="Der Eintragsverfasser bestätigt. Danach lädt die einladende Seite bewusst per Klick ein. Kein automatischer Beitritt."},
    polls={fields={"Frage","2–8 Antworten, getrennt mit ;","Laufzeit in Minuten","Meine Antwortnummer"},hint="Eine veränderbare Stimme je Charakter. Keine anonyme Abstimmung. Ergebnisse zählen bekannte Meldungen, keine eindeutigen Personen."},
}
function S:Values()
    local values={}; for i,control in ipairs(self.controls) do values[i]=control.edit:GetText() or "" end; return values
end
function S:LoadFields(record)
    if not record or not record.fields then return end
    local fields=record.fields
    if self.tab=="applications" then fields={fields[2] or "",fields[3] or "",fields[4] or "",fields[1] or ""} end
    if self.tab=="groups" then fields={fields[2],fields[3],fields[4],tostring(math.max(1,math.ceil((tonumber(fields[5])-(GetServerTime and GetServerTime() or 0))/60))),fields[6]} end
    if self.tab=="requests" then fields={""} end
    if self.tab=="polls" then local options={};for i=3,#fields do options[#options+1]=fields[i] end;fields={fields[1],table.concat(options,"; "),"30",""} end
    if self.tab=="events" then fields={fields[1],fields[2],fields[3],"","",""} end
    for i,control in ipairs(self.controls) do control.edit:SetText(fields[i] or "") end
end
function S:ShowTab(id)
    if not byID[id] then id="office" end
    self.tab=id; self.offset=0; self.window.search:SetText("")
    local definition=definitions[id]; local _,guild=ns.Features:Self()
    for i,control in ipairs(self.controls) do
        local title=definition.fields[i]; control.title:SetShown(title~=nil); control.bg:SetShown(title~=nil)
        control.title:SetText(title or ""); control.edit:SetText("")
    end
    if id=="applications" then self.controls[1].edit:SetText(guild or ns.db.guilds[1] or "") end
    if id=="groups" then self.controls[3].edit:SetText("1");self.controls[4].edit:SetText("30") end
    if id=="polls" then self.controls[3].edit:SetText("30") end
    self.window.formChild:SetHeight(math.max(130,#definition.fields*42));self.window.formScroll:SetVerticalScroll(0)
    self.window.formScroll:SetShown(#definition.fields>0);self.window.sharing:SetShown(#definition.fields>0)
    self.window.hint:SetText(definition.hint); self:Message(""); self:Refresh()
end
function S:GetItems()
    if not self:AllowedTab() then return {} end
    local query=self.window.search:GetText() or ""
    if self.tab=="rooms" then
        local items={}; for _,room in ipairs(ns.Activities:Rooms()) do
            if query=="" or (room.label.." "..room.description):lower():find(query:lower(),1,true) then items[#items+1]=room end
        end; return items
    elseif self.tab=="map" then return ns.Activities:ZoneGroups(query)
    elseif self.tab=="games" then
        local items={}; for _,record in ipairs(ns.Activities:GameScores()) do
            local title,detail=ns.Features:FormatRecord(record)
            if query=="" or (tostring(title).." "..tostring(detail)):lower():find(query:lower(),1,true) then items[#items+1]=record end
        end; return items
    end
    if self.tab=="groups" then return ns.Features:Groups(query) end
    if self.tab=="requests" then return ns.Features:GroupRequests(nil,query) end
    if self.tab=="applications" then return ns.Features:Applications(query,self.applicationFilter or "all") end
    if self.tab=="events" then return ns.Features:Events(query) end
    return ns.Features:List(byID[self.tab].kind,query)
end
function S:Selection()
    local key=self.selected[self.tab]
    for _,item in ipairs(self.items or {}) do if (item.id or item.zone)==key then return item end end
end
function S:RecordDetails(record)
    local title,detail=ns.Features:FormatRecord(record)
    self.window.detailTitle:SetText(display(title))
    self.window.detailOwner:SetText("Von "..single(record.owner).." · "..single(record.guild))
    self.window.detailSource:SetText("Quelle: "..source(record.source)..(own(record) and " · eigener Eintrag" or " · fremder Eintrag"))
    self.window.detailText:SetText(display(detail)); self.window.detailChild:SetHeight(math.max(68,self.window.detailText:GetStringHeight()+8))
end
function S:SetActions(actions)
    local top=self.tab=="games" and 442 or 336
    for i,b in ipairs(self.window.actions) do
        local item=actions[i]; b:SetShown(item~=nil)
        if item then
            local callback=item[2];local selected=self:Selection();local tab=self.tab
            b.label:SetText(item[1]); b.callback=function()
                if ns.Access and (tab~=S.tab or not S:AllowedTab(tab) or (selected and selected.kind and not ns.Features:Visible(selected))) then
                    S:Refresh();S:Message("Berechtigung oder Datenquelle ist nicht mehr gültig.",true);return
                end
                return callback()
            end; b:SetEnabled(item[3]~=false)
            b.label:SetTextColor(unpack(item[3]==false and palette().muted or palette().text)); b:ClearAllPoints()
            b:SetPoint("TOPLEFT",self.window.right,"TOPLEFT",14+((i-1)%2)*140,-top-math.floor((i-1)/2)*29)
        end
    end
    local hintTop=top+math.ceil(#actions/2)*29+5
    self.window.hint:ClearAllPoints(); self.window.hint:SetPoint("TOPLEFT",14,-hintTop)
    self.window.hint:SetHeight(math.max(1,520-hintTop-7))
end
function S:RefreshDetails()
    local f=self.window; local selected=self:Selection(); local values=function() return self:Values() end
    local actions={}; local _,guild=ns.Features:Self()
    local function add(caption,callback,allowed) actions[#actions+1]={caption,callback,allowed} end
    f.detailTitle:SetText("Noch kein Eintrag ausgewählt"); f.detailOwner:SetText(""); f.detailSource:SetText("")
    f.detailText:SetText("Wähle links einen Eintrag oder nutze das Formular."); f.detailChild:SetHeight(68)
    local recordKind=byID[self.tab].kind
    f.sharing:SetText(ns.SharingLabel and ns:SharingLabel(recordKind) or ((recordKind=="APPLICATION" or recordKind=="LEDGER") and "Nur lokal" or "Freigabe nach deinen Verbundoptionen"))
    local detailKey=self.tab..":"..tostring(selected and (selected.id or selected.zone) or "")
    if detailKey~=self.detailKey then f.detailScroll:SetVerticalScroll(0); self.detailKey=detailKey end
    for _,b in ipairs(f.gameCells) do b:Hide() end
    if not self:AllowedTab() then
        f.detailTitle:SetText("Bereich gesperrt");f.detailText:SetText("Aktive Verbundzulassung und eine passende Berechtigung sind erforderlich.")
        f.sharing:SetText("Keine Freigabe ohne Berechtigung");f.formScroll:Hide()
        for _,control in ipairs(self.controls) do control.edit:SetText("") end
        self:SetActions({});return
    end
    f.formScroll:SetShown(#definitions[self.tab].fields>0)
    if selected and selected.kind then self:RecordDetails(selected) end
    if self.tab=="office" then
        add("Amt vergeben",function() local v=values(); S:Action(function() return ns.Features:AssignOffice(v[1],v[2]) end,"Amt vergeben.") end,ns.Features:CanManage(guild))
    elseif self.tab=="rooms" then
        local room=selected
        f.sharing:SetText(room and room.id=="officer" and "Nativer Offizierschat deiner eigenen Gilde" or (ns.Access and "WoW-Channel mit Verbundpasswort · WoW verwaltet Teilnehmer" or "Öffentlicher WoW-Channel · keine Teilnehmerbeschränkung"))
        f.detailTitle:SetText(room and display(room.label) or "Chatraum auswählen"); f.detailOwner:SetText("Normale WoW-Chatbedienung")
        f.detailSource:SetText(room and room.id=="officer" and "Offizierschat: eigene Gilde" or (ns.Access and "Verbundpasswort erforderlich · nativer WoW-Chat" or "Sichtbarer Channel, keine Vertraulichkeitsgarantie"))
        f.detailText:SetText(room and display(room.description) or "Wähle einen Raum links.")
        add("Raum öffnen",function() if not room then return end local v=values(); S:Action(function() return ns.Activities:OpenRoom(room.id,v[1]) end,"Chat geöffnet. Nachricht selbst mit Enter senden.") end,room~=nil)
        add("Verlauf kopieren",function()
            if not room then return end
            local out={}; for _,entry in ipairs(ns.Activities:History(room.id,"")) do out[#out+1]=tostring(entry.name)..": "..tostring(entry.text) end
            S:ShowCopy(room.label.." – lokaler Verlauf",table.concat(out,"\n"))
        end,room~=nil)
    elseif self.tab=="applications" then
        add("Selbst bewerben",function() local v=values(); S:Action(function() return ns.Features:Apply(v[1],v[2],v[3]) end,"Bewerbung lokal gespeichert. Sie wird nicht übertragen.") end)
        add("Kandidat erfassen",function() local v=values(); S:Action(function() return ns.Features:AddCandidate(v[4],v[1],v[2],v[3]) end,"Kandidat lokal gespeichert.") end,ns.Features:CanInvite(guild))
        local target=selected and selected.fields[2]; local mayDecide=selected~=nil and ns.Features:CanInvite(target)
        add("Annehmen",function() if selected then S:Action(function() return ns.Features:Decide(selected.id,"accepted",values()[2]) end,"Bewerbung angenommen. Einladung bleibt eine eigene Aktion.") end end,mayDecide)
        add("Ablehnen",function() if selected then S:Action(function() return ns.Features:Decide(selected.id,"rejected",values()[2]) end,"Bewerbung abgelehnt.") end end,mayDecide)
        add("Zurückziehen",function() if selected then S:Action(function() return ns.Features:Decide(selected.id,"withdrawn",values()[2]) end,"Bewerbung zurückgezogen.") end end,own(selected) or false)
        add("Spieler einladen",function() if selected then S:Action(function() return ns.Features:Invite(selected.fields[1]) end,"Gildeneinladung angefordert.") end end,mayDecide)
        add("Status: "..({all="alle",pending="offen",accepted="angenommen",rejected="abgelehnt",withdrawn="zurückgezogen"})[self.applicationFilter or "all"],function()
            local states={"all","pending","accepted","rejected","withdrawn"};local index=1;for i,state in ipairs(states) do if state==S.applicationFilter then index=i end end
            S.applicationFilter=states[index%#states+1];S.offset=0;S:Refresh()
        end)
        if selected then for _,decision in ipairs(ns.Features:List("DECISION","")) do if decision.fields[1]==selected.id then
            local state=({accepted="angenommen",rejected="abgelehnt",withdrawn="zurückgezogen"})[decision.fields[2]] or decision.fields[2]
            f.detailSource:SetText("Entscheidung: "..single(state).." · "..source(decision.source)); break
        end end end
    elseif self.tab=="ledger" then
        if not selected then f.detailTitle:SetText("Verbundbuch") end
        add("Buchung erfassen",function()
            local v=values(); local copper,err=ns.Features:ParseMoney(v[1]); if not copper then S:Message(err or "Betrag ungültig.",true); return end
            S:Action(function() return ns.Features:Book(copper,v[2],v[3]) end,"Buchung erfasst; es wurde kein Gold übertragen.")
        end,ns.Features:CanBook(guild))
        add("CSV kopieren",function() S:ShowCopy("Verbundbuch – CSV",ns.Features:ExportCSV("LEDGER")) end)
    elseif self.tab=="map" then
        if selected then
            f.detailTitle:SetText(display(selected.zone).." · "..selected.count.." online"); f.detailOwner:SetText("Aktuelle gemeldete Aufenthaltsgebiete")
            f.detailSource:SetText("Keine Positions- oder Layer-Erkennung")
            local names={}; for _,player in ipairs(selected.players) do names[#names+1]=single(player.name).." · "..single(player.guild) end
            f.detailText:SetText(table.concat(names,"\n")); f.detailChild:SetHeight(math.max(68,f.detailText:GetStringHeight()+8))
        end
        add("Native Karte",function() if selected then S:Action(function() return ns.Activities:OpenMap(selected.zone) end,"Native Karte geöffnet.") end end,selected~=nil)
        add("Spielerliste",function() if selected then local out={}; for _,p in ipairs(selected.players) do out[#out+1]=p.name.." · "..p.guild.." · Stufe "..p.level end S:ShowCopy(selected.zone,table.concat(out,"\n")) end end,selected~=nil)
    elseif self.tab=="games" then
        local state=ns.Activities:GameState(); local states={playing="Du bist am Zug (X)",won="Gewonnen",lost="Der Computer gewinnt",draw="Unentschieden"}
        f.detailTitle:SetText("Drei gewinnt"); f.detailOwner:SetText("Gegen Computer · lokal · ohne Einsatz")
        f.detailSource:SetText(state and (states[state.status] or "Neues Spiel starten") or "Neues Spiel starten")
        f.detailText:SetText(state and string.format("Bilanz: %d Siege · %d Niederlagen · %d Remis",state.wins or 0,state.losses or 0,state.draws or 0) or "Starte ein neues Spiel. Du spielst X, der Computer O.")
        for i,b in ipairs(f.gameCells) do
            b:Show(); b.label:SetText(state and state.board[i] or ""); b:SetEnabled(state~=nil and state.status=="playing" and state.board[i]=="")
            b.label:SetTextColor(unpack(state and state.board[i]=="O" and palette().muted or palette().accent))
        end
        add("Neues Spiel",function() S:Action(function() return ns.Activities:NewGame() end,"Neues lokales Spiel gestartet.") end)
        add("Bilanz kopieren",function() S:ShowCopy("Drei gewinnt – selbst gemeldeter Verlauf",ns.Features:ExportCSV("GAME")) end)
    elseif self.tab=="notice" then add("Mitteilung posten",function() S:Action(function() return ns.Features:PostNotice(values()[1]) end,"Mitteilung gespeichert; Weitergabe gemäß Formularfreigabe.") end)
    elseif self.tab=="events" then add("Termin erstellen",function() local v=values(); S:Action(function() return ns.Features:AddEvent(v[1],v[2],v[3]) end,"Termin gespeichert; Weitergabe gemäß Formularfreigabe.") end)
        add("Raid in UTC planen",function() local v=values();S:Action(function() return ns.Features:AddRaidEvent(v[1],v[2],v[3],180) end,"Raidtermin chronologisch eingeplant (UTC, 180 Minuten).") end)
        if selected then
            local attendance=ns.Features:EventRoster(selected.id);local lines={}
            for _,r in ipairs(attendance.players) do lines[#lines+1]=r.owner.." · "..r.fields[2].." · "..r.fields[3]..(r.fields[4]~="" and " · "..r.fields[4] or "") end
            f.detailSource:SetText(string.format("Bekannt: %d Zusagen · %d Absagen · %d vielleicht",attendance.yes,attendance.no,attendance.maybe))
            local _,base=ns.Features:FormatRecord(selected);f.detailText:SetText(display(base.."\n"..table.concat(lines,"\n")));f.detailChild:SetHeight(math.max(68,f.detailText:GetStringHeight()+8))
        end
        for _,entry in ipairs({{"Zusagen","yes"},{"Absagen","no"},{"Vielleicht","maybe"}}) do local status=entry[2]
            add(entry[1],function() if selected then local v=values();S:Action(function() return ns.Features:RespondEvent(selected.id,status,v[4],v[5]) end,"Anmeldung gespeichert.") end end,selected~=nil)
        end
        add("Teilnehmer einladen",function() if selected then S:Action(function() return ns.Features:InviteEvent(selected.id,values()[6]) end,"Gruppeneinladung angefordert.") end end,own(selected) and ns.Features:CanLeadGroup())
        add("Anmeldungen kopieren",function() if selected then local out={};for _,r in ipairs(ns.Features:EventRoster(selected.id).players) do out[#out+1]=r.owner..";"..r.fields[2]..";"..r.fields[3]..";"..r.fields[4] end;S:ShowCopy("Termin – bekannte Anmeldungen",table.concat(out,"\n")) end end,selected~=nil)
    elseif self.tab=="groups" then
        for _,entry in ipairs({{"Ich suche","looking"},{"Wir brauchen","need"}}) do local mode=entry[2]
            add(entry[1],function() local v=values();S:Action(function() return ns.Features:PostGroup(mode,v[1],v[2],v[3],v[4],v[5]) end,"Gruppeneintrag gespeichert.") end)
        end
        add("Anfrage senden",function() if selected then local v=values();S:Action(function() return ns.Features:RequestGroup(selected.id,v[2],v[5]) end,"Anfrage gespeichert; Freigabe wie angezeigt. Niemand wurde eingeladen.") end end,selected~=nil and not own(selected))
        add("Meine Anfragen",function() S:ShowTab("requests") end)
        add("Eintrag schließen",function() if selected then S:Action(function() return ns.Features:Delete(selected.id) end,"Gruppeneintrag geschlossen.") end end,own(selected) or false)
    elseif self.tab=="requests" then
        local group=selected and ns.Features:Find(selected.fields[1]);local mayRespond=selected~=nil and own(group)
        add("Bestätigen",function() if selected then S:Action(function() return ns.Features:RespondGroup(selected.id,true,values()[1]) end,"Anfrage bestätigt. Einladung bleibt eine eigene Aktion.") end end,mayRespond)
        add("Ablehnen",function() if selected then S:Action(function() return ns.Features:RespondGroup(selected.id,false,values()[1]) end,"Anfrage abgelehnt.") end end,mayRespond)
        add("Zurückziehen",function() if selected then S:Action(function() return ns.Features:WithdrawGroup(selected.id) end,"Eigene Anfrage zurückgezogen.") end end,own(selected) or false)
        local me=ns.Features:Self();local mayInvite=selected and group and ns.Features:RequestState(selected.id)=="accepted" and ((group.fields[1]=="need" and own(group)) or (group.fields[1]=="looking" and selected.owner==me))
        add("Gruppe einladen",function() if selected then S:Action(function() return ns.Features:InviteGroup(selected.id) end,"Native Gruppeneinladung angefordert.") end end,mayInvite and ns.Features:CanLeadGroup())
    elseif self.tab=="polls" then
        if selected then
            local result=ns.Features:PollResults(selected.id);local lines={}
            for i,option in ipairs(result.options) do lines[#lines+1]=string.format("%d. %s · %d Stimmen",i,option.label,option.count) end
            f.detailSource:SetText(result.total.." bekannte Charakterstimmen · "..(result.closed and "beendet" or "offen"));f.detailText:SetText(display(table.concat(lines,"\n")));f.detailChild:SetHeight(math.max(68,f.detailText:GetStringHeight()+8))
        end
        add("Umfrage erstellen",function() local v=values();local options={};for option in (v[2]..";"):gmatch("(.-);") do options[#options+1]=ns.Trim(option) end;S:Action(function() return ns.Features:CreatePoll(v[1],options,v[3]) end,"Umfrage erstellt.") end)
        add("Abstimmen",function() if selected then S:Action(function() return ns.Features:CastVote(selected.id,values()[4]) end,"Stimme gespeichert.") end end,selected~=nil and not ns.Features:PollResults(selected.id).closed)
        add("Ergebnis kopieren",function() if selected then local result=ns.Features:PollResults(selected.id);local out={selected.fields[1],result.total.." bekannte Stimmen"};for _,option in ipairs(result.options) do out[#out+1]=option.label..": "..option.count end;S:ShowCopy("Umfrage",table.concat(out,"\n")) end end,selected~=nil)
        add("Umfrage entfernen",function() if selected then S:Action(function() return ns.Features:Delete(selected.id) end,"Eigene Umfrage entfernt.") end end,own(selected) or false)
    elseif self.tab=="craft" then add("Angebot posten",function() local v=values(); S:Action(function() return ns.Features:OfferCraft(v[1],v[2]) end,"Handwerkseintrag gespeichert; Weitergabe gemäß Formularfreigabe.") end)
        add("Rezepte & Scan",function() if ns.AllianceUI then ns.AllianceUI:Toggle("craft") end end)
    end
    local editable=self.tab=="office" or self.tab=="notice" or self.tab=="events" or self.tab=="craft"
    if editable then
        add("Änderungen sichern",function()
            if not selected then return end local fields={}; local v=values(); for i=1,#definitions[S.tab].fields do fields[i]=v[i] end
            S:Action(function()
                if S.tab=="events" then return ns.Features:UpdateEvent(selected.id,v[1],v[2],v[3]) end
                return ns.Features:Update(selected.id,fields)
            end,"Eintrag aktualisiert.")
        end,own(selected) or false)
        add("Eigenen löschen",function() if selected then S:Action(function() return ns.Features:Delete(selected.id) end,"Eigener Eintrag gelöscht.") end end,own(selected) or false)
    end
    if selected and selected.kind and #actions<6 and self.tab~="games" then
        add("Details kopieren",function()
            local title,detail=ns.Features:FormatRecord(selected)
            S:ShowCopy(title,tostring(detail).."\n\nVon "..selected.owner.." · "..selected.guild.."\nQuelle: "..source(selected.source))
        end)
    end
    self:SetActions(actions); f.hint:SetTextColor(unpack(palette().muted))
end
function S:Refresh()
    if not self.window or self.refreshing then return end; self.refreshing=true
    for _,font in ipairs(self.fonts or {}) do font.object:SetFont(palette().font,font.size); font.object:SetTextColor(unpack(palette().text)) end
    for _,frame in ipairs(self.surfaces or {}) do style(frame) end
    self.window.search:SetFont(palette().font,12); for _,control in ipairs(self.controls) do control.edit:SetFont(palette().font,12) end
    self.window.title:SetText(single(ns.db.label).." · Verbundzentrale"); self.window.title:SetTextColor(unpack(palette().accent))
    local status=ns.Services and ns.Services.Status and ns.Services:Status() or "Datenaustausch wird gestartet"
    self.window.status:SetText(single(status)); self.window.status:SetTextColor(unpack(palette().muted))
    for id,b in pairs(self.window.tabs) do b.label:SetTextColor(unpack(id==self.tab and palette().accent or palette().text)) end
    if ns.Access then
        for id,b in pairs(self.window.tabs) do b:SetEnabled(self:AllowedTab(id)) end
        if self.copy and (not ns.Access:Active() or not ns.Access:Can(self.copyCategory)
            or (self.copyRecord and self.copyRecord.kind and not ns.Features:Visible(self.copyRecord))) then
            self.copy.edit:SetText("");self.copy:Hide()
        end
    end
    self.items=self:GetItems() or {}
    if self.selected[self.tab]==nil and self.items[1] then self.selected[self.tab]=self.items[1].id or self.items[1].zone end
    self.maxOffset=math.max(0,#self.items-11); self.offset=math.max(0,math.min(self.offset,self.maxOffset)); local f=self.window
    f.scroll:SetMinMaxValues(0,self.maxOffset); f.scroll:SetValue(self.offset); f.scroll:SetShown(self.maxOffset>0)
    f.scroll:GetThumbTexture():SetVertexColor(unpack(palette().accent))
    f.listTitle:SetText(self.tab=="rooms" and "CHATRÄUME" or self.tab=="map" and "GEBIETE · GEMELDETE SPIELER" or self.tab=="games" and "SELBST GEMELDETER SPIELVERLAUF" or byID[self.tab].label:upper())
    if self.tab=="ledger" then local _,guild=ns.Features:Self(); local balance=ns.Features:LedgerBalance(guild)
        f.listTitle:SetText("BEKANNTE BUCHUNGEN · "..single(guild or "keine Gilde")..": "..single(ns.Features:FormatMoney(balance or 0))) end
    for i,row in ipairs(f.rows) do
        local item=self.items[i+self.offset]; row.item=item; row:SetShown(item~=nil)
        if item then
            local key=item.id or item.zone; row.background:SetColorTexture(1,1,1,self.selected[self.tab]==key and .10 or i%2==0 and .035 or 0)
            if self.tab=="rooms" then row.title:SetText(display(item.label)); row.meta:SetText(display(item.description))
            elseif self.tab=="map" then row.title:SetText(display(item.zone)); row.meta:SetText(tostring(item.count).." Spieler · aktuelle Aufenthaltsmeldungen")
            else local title=ns.Features:FormatRecord(item); row.title:SetText(display(title)); row.meta:SetText(single(item.owner).." · "..single(item.guild).." · "..source(item.source)) end
            row.meta:SetTextColor(unpack(palette().muted))
        end
    end
    f.empty:SetShown(#self.items==0)
    f.count:SetText(#self.items==0 and "Keine Einträge" or string.format("%d–%d von %d · Mausrad zum Scrollen",self.offset+1,math.min(#self.items,self.offset+11),#self.items))
    f.count:SetTextColor(unpack(palette().muted)); f.searchHint:SetShown((f.search:GetText() or "")==""); f.searchHint:SetTextColor(unpack(palette().muted))
    self:RefreshDetails(); self.refreshing=false
end
function S:Create()
    if self.window or not ns.db or not ns.Features or not ns.Activities then return end
    local f=CreateFrame("Frame","GuildLoomSuiteWindow",UIParent,"BackdropTemplate")
    self.window=f; self.surfaces={f}; self.fonts={}; style(f)
    f:SetSize(900,720); f:SetPoint("CENTER"); f:SetFrameStrata("HIGH"); makeMovable(f); screenFit(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomSuiteWindow" end
    f.title=label(f,22,18,-18,805); f.status=label(f,11,20,-49,700)
    button(f,"×",26,856,-15,function() f:Hide(); if S.copy then S.copy:Hide() end end)
    f.tabs={}; for i,tab in ipairs(tabs) do local id=tab.id; f.tabs[id]=button(f,tab.label,139,18+((i-1)%6)*143,-78-math.floor((i-1)/6)*31,function() S:ShowTab(id) end) end
    f.left=surface("Frame",f); f.left:SetPoint("TOPLEFT",18,-146); f.left:SetSize(548,520)
    f.right=surface("Frame",f); f.right:SetPoint("TOPLEFT",580,-146); f.right:SetSize(302,520)
    local searchBG=surface("Frame",f.left); searchBG:SetPoint("TOPLEFT",14,-14); searchBG:SetSize(520,28)
    f.search=CreateFrame("EditBox",nil,searchBG); f.search:SetPoint("TOPLEFT",8,-5); f.search:SetPoint("BOTTOMRIGHT",-8,5)
    f.search:SetAutoFocus(false); f.search:SetMaxLetters(100); f.search:SetFont(palette().font,12)
    f.search:SetScript("OnTextChanged",function() S.offset=0; S:Refresh() end); f.search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    f.searchHint=label(searchBG,12,8,-7,490); f.searchHint:SetText("Einträge durchsuchen …"); f.listTitle=label(f.left,11,14,-58,510)
    f.rows={}; for i=1,11 do
        local row=CreateFrame("Button",nil,f.left); row:SetPoint("TOPLEFT",14,-81-(i-1)*34); row:SetSize(505,34)
        row.background=row:CreateTexture(nil,"BACKGROUND"); row.background:SetAllPoints(); row.title=label(row,13,5,-3,493); row.meta=label(row,10,5,-20,493)
        row:SetScript("OnClick",function(self)
            if not self.item then return end; S.selected[S.tab]=self.item.id or self.item.zone
            if self.item.kind then S:LoadFields(self.item) end; S:Message(""); S:Refresh()
        end); f.rows[i]=row
    end
    f.scroll=CreateFrame("Slider",nil,f.left); f.scroll:SetPoint("TOPLEFT",526,-81); f.scroll:SetSize(8,374)
    f.scroll:SetOrientation("VERTICAL"); f.scroll:SetMinMaxValues(0,0); f.scroll:SetValueStep(1)
    if f.scroll.SetObeyStepOnDrag then f.scroll:SetObeyStepOnDrag(true) end
    f.scroll:SetThumbTexture("Interface\\Buttons\\WHITE8X8"); f.scroll:GetThumbTexture():SetSize(7,28)
    f.scroll:SetScript("OnValueChanged",function(_,value) if not S.refreshing then S.offset=math.floor(value+.5); S:Refresh() end end)
    f.left:EnableMouseWheel(true); f.left:SetScript("OnMouseWheel",function(_,delta) S.offset=math.max(0,math.min(S.maxOffset or 0,S.offset-delta*3)); S:Refresh() end)
    f.empty=label(f.left,12,20,-106,490,true); f.empty:SetText("Noch keine passenden Einträge. Neue Daten können mit dem Formular rechts erstellt werden.")
    f.count=label(f.left,11,14,-502,515); f.detailTitle=label(f.right,15,14,-15,274)
    f.detailOwner=label(f.right,10,14,-38,274); f.detailSource=label(f.right,10,14,-54,274)
    f.detailScroll=CreateFrame("ScrollFrame",nil,f.right); f.detailScroll:SetPoint("TOPLEFT",14,-75); f.detailScroll:SetSize(274,68)
    f.detailChild=CreateFrame("Frame",nil,f.detailScroll); f.detailChild:SetSize(270,68); f.detailScroll:SetScrollChild(f.detailChild)
    f.detailText=label(f.detailChild,11,0,0,267,true)
    f.detailScroll:EnableMouseWheel(true); f.detailScroll:SetScript("OnMouseWheel",function(self,delta) self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*20))) end)
    f.sharing=label(f.right,11,14,-147,274,true);f.sharing:SetHeight(36)
    f.formScroll=CreateFrame("ScrollFrame",nil,f.right,"UIPanelScrollFrameTemplate");f.formScroll:SetPoint("TOPLEFT",14,-190);f.formScroll:SetSize(258,136)
    f.formChild=CreateFrame("Frame",nil,f.formScroll);f.formChild:SetSize(254,252);f.formScroll:SetScrollChild(f.formChild)
    self.controls={}; for i=1,6 do self.controls[i]=field(f.formChild,i) end
    f.actions={}; for i=1,12 do local b=button(f.right,"",134,14,-336,function(self) if self.callback then self.callback() end end); b:Hide(); f.actions[i]=b end
    f.hint=label(f.right,10,14,-456,274,true); f.hint:SetHeight(25)
    f.gameCells={}; for i=1,9 do local cell=i
        local b=button(f.right,"",82,22+((i-1)%3)*88,-170-math.floor((i-1)/3)*88,function() S:Action(function() return ns.Activities:Play(cell) end,"") end)
        b:SetHeight(82); b.label:ClearAllPoints(); b.label:SetPoint("CENTER"); self.fonts[#self.fonts].size=28; b.label:SetFont(palette().font,28); b:Hide(); f.gameCells[i]=b
    end
    f.message=label(f,12,20,-681,860,true); f.message:SetHeight(30)
    button(f,"Freigaben",90,740,-42,function() if ns.AllianceUI then ns.AllianceUI:Toggle("privacy") end end)
    f:RegisterEvent("UI_SCALE_CHANGED"); f:RegisterEvent("DISPLAY_SIZE_CHANGED"); f:SetScript("OnEvent",function() screenFit(f); S:Refresh() end)
    local elapsed=0
    f:SetScript("OnUpdate",function(_,dt)
        if ns.Access or S.tab=="groups" or S.tab=="requests" or S.tab=="polls" or S.tab=="events" then
            elapsed=elapsed+dt;if elapsed>=1 then elapsed=0;S:Refresh() end
        end
    end)
    f:SetScript("OnShow",function() screenFit(f); S:Refresh() end)
    f:SetScript("OnHide",function() if S.copy then S.copy:Hide() end end)
    f:Hide(); self:ShowTab(self.tab)
end
function S:Toggle(tab)
    self:Create(); if not self.window then return end
    if tab and byID[tab] then self:ShowTab(tab); self.window:Show() else self.window:SetShown(not self.window:IsShown()) end
end
