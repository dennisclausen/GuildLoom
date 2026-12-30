local ADDON, ns = ...
local A, W = ns.Alliance, ns.UI.Widgets
local unpack = unpack or table.unpack
local V = { active="privacy", offset=0 }
ns.AllianceUI=V
local tabs={{"privacy","Freigaben"},{"diagnose","Chat & Status"},{"profile","Einladung"},
    {"craft","Rezepte"},{"pvp","PvP & Karte"},{"stats","Aktivität"}}
local function note(parent,value,x,y,width,size)
    local f=W.text(parent,size or 13,"TOPLEFT",x,-y,width)
    f:SetText(value)
    return f
end
local function wrap(f,height)
    f:SetWordWrap(true)
    f:SetHeight(height)
end
local function input(parent,x,y,w,max)
    local field=W.surface("EditBox",nil,parent)
    field:SetSize(w,28)
    field:SetPoint("TOPLEFT",x,-y)
    field:SetFont(W.theme().font,13)
    if field.SetTextInsets then field:SetTextInsets(7,7,0,0) end
    field:SetAutoFocus(false)
    field:SetMaxLetters(max)
    field:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    field:SetScript("OnEnterPressed",function(b) b:ClearFocus() end)
    return field
end
local function message(ok,value)
    V.status:SetText(ns:SafeText(value or ""))
    V.status:SetTextColor(unpack(ok and W.theme().accent or {1,.42,.3}))
end
local function btn(parent,caption,x,y,w,action)
    return W.button(parent,caption,w,x,-y,action)
end
local function panel()
    local frame=CreateFrame("Frame",nil,V.window)
    frame:SetPoint("TOPLEFT",0,-100)
    frame:SetSize(770,390)
    return frame
end
local function activity(zone)
    if zone=="" then return "–" end
    return zone
end
local function cycleGuild(delta)
    V.index=(V.index-1+delta)%#ns.db.guilds+1
    V:Refresh()
end
local function privacy()
    local p=panel()
    p.prev=btn(p,"‹",22,0,32,function() cycleGuild(-1) end)
    p.guild=note(p,"",66,5,353,15)
    p.next=btn(p,"›",425,0,32,function() cycleGuild(1) end)
    note(p,"Senden",510,5,95)
    note(p,"Empfangen",633,5,110)
    p.options={}
    for i,item in ipairs(ns.Categories) do
        local y=36+(i-1)*31
        note(p,item[2],28,y+5,445)
        p.options[item[1]]={}
        for _,direction in ipairs({"send","receive"}) do
            local category,dir=item[1],direction
            local b=btn(p,"",dir=="send" and 488 or 623,y,108,function()
                local entry=V.draft[ns.db.guilds[V.index]:lower()][dir]
                entry[category]=entry[category]==false
                V:Refresh()
                message(true,"Änderung vorgemerkt. „Speichern“ übernimmt alle Gilden.")
            end)
            p.options[category][dir]=b
        end
    end
    p.hint=note(p,"",24,321,710,12)
    wrap(p.hint,38)
    p.save=btn(p,"Speichern",22,365,136,function()
        local c=ns.Copy(ns.db); c.sharing=ns.Copy(V.draft)
        local ok,err=ns:ApplyConfig(c)
        message(ok,ok and "Freigaben gespeichert." or err)
    end)
    btn(p,"Zurücksetzen",168,365,138,function()
        V:LoadRules()
        V:Refresh()
        message(true,"Ungespeicherte Änderungen verworfen.")
    end)
    btn(p,"Grundeinstellungen",544,365,188,function() V.window:Hide(); ns.UI:OpenSettings() end)
    return p
end
function V:LoadRules()
    self.draft=ns.Copy(ns.db.sharing)
    self.index=math.min(self.index or 1,#ns.db.guilds)
    self.configKey=ns.db.network.."\031"..table.concat(ns.db.guilds,"\031")
    for _,g in ipairs(ns.db.guilds) do
        local key=g:lower()
        self.draft[key]=self.draft[key] or {send={},receive={}}
    end
end
local function makeChat()
    local p=panel()
    note(p,"/bund im Chatfenster",24,6,155)
    p.tab=btn(p,"",184,0,316,function()
        local options=A:ChatTabs()
        local nextID=0
        for i,t in ipairs(options) do
            if ns.db.chatTab==t.id then nextID=options[i%#options+1].id end
        end
        local c=ns.Copy(ns.db); c.chatTab=nextID
        local ok,err=ns:ApplyConfig(c)
        message(ok,ok and "Chatfenster gespeichert. Klicke für das nächste Fenster erneut." or err)
    end)
    p.repair=btn(p,"Verbindung prüfen",533,0,198,function() message(A:Repair()); V:Refresh() end)
    p.state=note(p,"",24,32,710,12); wrap(p.state,38)
    return p
end
local function profile()
    local p=panel()
    if ns.Access then
        p.accessText=note(p,"Mitgliedschaften und vertrauliche Schlüssel werden unter Zugang verwaltet. Öffentliche GL1-Profilcodes sind keine Einladung mehr.",24,6,710,13)
        wrap(p.accessText,65)
        btn(p,"Zugang öffnen",24,94,260,function() if ns.AccessUI then V.window:Hide();ns.AccessUI:Open() end end)
        return p
    end
    p.code=input(p,22,0,437,2400)
    p.code:SetScript("OnTextChanged",function()
        V.pending=nil
        V.offset=0
        p.apply.label:SetText("Vorschau")
        V:Refresh()
    end)
    p.copy=btn(p,"Eigener Code",472,1,128,function()
        p.code:SetText(A:Profile())
        if p.code.SetFocus then p.code:SetFocus() end
        if p.code.HighlightText then p.code:HighlightText() end
        message(true,"Strg+C kopiert den Code. Private Einstellungen sind nicht enthalten.")
    end)
    p.apply=btn(p,"Vorschau",612,1,119,function()
        local code=p.code:GetText()
        local candidate,err=A:ReadProfile(code)
        if not candidate then return message(false,err) end
        if V.pending~=code then
            V.pending=code; V.offset=0; p.apply.label:SetText("Übernehmen")
            V:Refresh()
            return message(true,"Prüfe alle Gilden. Übernehmen ersetzt das Profil. Bei neuem Netz oder Chat werden Kontakte geleert.")
        end
        local ok,why=ns:ApplyConfig(candidate)
        if ok then V.pending=nil; V:LoadRules(); p.apply.label:SetText("Vorschau"); V:Refresh() end
        message(ok,ok and "Profil übernommen. Der Code bestätigt keine Mitgliedschaft." or why)
    end)
    p.details=note(p,"",24,33,710,12); wrap(p.details,38)
    return p
end
local function craft()
    local p=panel()
    p.search=input(p,22,0,255,90)
    p.scan=btn(p,"Einlesen",288,1,105,function() message(A:Scan()); V:Refresh() end)
    p.prof=btn(p,"Beruf",404,1,161,function()
        local names={}
        for name in pairs(A.recipes) do names[#names+1]=name end
        table.sort(names)
        for i,name in ipairs(names) do if name==A.lastProfession then A.lastProfession=names[i%#names+1]; break end end
        V.confirm=nil; V:Refresh()
    end)
    p.send=btn(p,"Liste teilen",576,1,155,function()
        local name=A.lastProfession
        if not name or not A.recipes[name] then return message(false,"Öffne erst dein Berufsfenster.") end
        if V.confirm~=A.recipes[name] then
            V.confirm=A.recipes[name]
            p.send.label:SetText("Bestätigen")
            return message(true,#A.recipes[name].." sichtbare Rezepte ersetzen die geteilte Liste für "..name..". "..ns:SharingLabel("CRAFT"))
        end
        V.confirm=nil
        message(A:PublishRecipes(name)); V:Refresh()
    end)
    p.hint=note(p,"",24,32,710,12); wrap(p.hint,38)
    p.search:SetScript("OnTextChanged",function() V.offset=0; V:Refresh() end)
    return p
end
local function pvp()
    local p=panel()
    local function confirm(action)
        if V.confirm~=action then
            V.confirm=action
            V:Refresh()
            return message(true,"Bestätigen teilt deine aktuelle Position für 2 Minuten. "..ns:SharingLabel("HELP"))
        end
        V.confirm=nil
        message(A:SendPoint(action=="help"))
        V:Refresh()
    end
    p.help=btn(p,"PvP-Hilferuf",22,0,178,function() confirm("help") end)
    p.point=btn(p,"Standort teilen",214,0,178,function() confirm("point") end)
    btn(p,"Abbrechen",411,0,125,function() V.confirm=nil; message(true,""); V:Refresh() end)
    p.hint=note(p,"Einmalige Meldung ohne Nachverfolgung. Klick auf eine Zeile setzt den Wegpunkt und ersetzt den bisherigen. Nur für freigegebene Gilden.",24,30,706,12)
    wrap(p.hint,40)
    return p
end

local PAGE=8
local function move(delta)
    for _,row in ipairs(V.rows) do row.hovered=nil end
    if GameTooltip then GameTooltip:Hide() end
    V.offset=math.max(0,math.min(V.maxOffset or 0,V.offset+delta))
    V:Refresh()
end
function V:Create()
    local frame=W.surface("Frame","GuildLoomAllianceWindow",UIParent)
    self.window=frame
    frame:SetSize(770,566); frame:SetPoint("CENTER"); frame:SetFrameStrata("FULLSCREEN_DIALOG")
    W.movable(frame)
    frame:Hide()
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomAllianceWindow" end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel",function(_,d) if V.active~="privacy" then move(-d) end end)
    frame:SetScript("OnHide",function() V.pending=nil; V.confirm=nil end)
    self.title=note(frame,"",23,16,683,17)
    btn(frame,"×",715,10,32,function() frame:Hide() end)
    self.tabs={}
    for i,t in ipairs(tabs) do
        local id=t[1]
        self.tabs[id]=btn(frame,id=="profile" and ns.Access and "Zugang" or t[2],22+(i-1)*122,53,113,function() V:Open(id) end)
    end
    self.panels={privacy=privacy(),diagnose=makeChat(),profile=profile(),pvp=pvp(),craft=craft(),stats=panel()}
    self.panels.stats.summary=note(self.panels.stats,"",23,0,700,14)
    note(self.panels.stats,"Aktueller Stand der vollständigen Listen. Fehlende Daten erscheinen als Fragezeichen.",23,32,710,12)
    self.table=panel()
    self.table:EnableMouse(false)
    self.columns={}
    local x={26,232,388,578}
    local widths={195,148,180,156}
    for i=1,4 do self.columns[i]=note(self.table,"",x[i],80,widths[i],12) end
    self.rows={}
    for i=1,PAGE do
        local row=W.surface("Button",nil,self.table)
        self.rows[i]=row
        row:SetSize(713,29); row:SetPoint("TOPLEFT",22,-98-(i-1)*32)
        row.cells={}
        for j=1,4 do row.cells[j]=note(row,"",x[j]-20,7,widths[j],12) end
        row:SetScript("OnEnter",function(b)
            b.hovered=true
            if GameTooltip and b.item then
                GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
                GameTooltip:SetText(ns:SafeText(b.item.tip or table.concat(b.item," · ")))
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave",function(b) b.hovered=nil; if GameTooltip then GameTooltip:Hide() end; V:Refresh() end)
        row:SetScript("OnClick",function(b) if b.item and b.item.action then b.item.action() end end)
    end
    btn(self.table,"Zurück",22,365,108,function() move(-PAGE) end)
    self.range=note(self.table,"",147,370,411)
    btn(self.table,"Weiter",622,365,108,function() move(PAGE) end)
    self.status=note(frame,"",24,505,715,12); wrap(self.status,46)
end
local function whisper(owner)
    local f=ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
    if f then f(owner)
    else message(false,"Flüsterfunktion nicht verfügbar.") end
end
function V:Data(p)
    local rows={}
    if self.active=="diagnose" then
        local summary,joined=A:Diagnostics()
        local label="Standardfenster (Ersatz)"
        for _,t in ipairs(A:ChatTabs()) do if t.id==ns.db.chatTab then label=t.name end end
        p.tab.label:SetText(ns:SafeText(label))
        p.state:SetText(ns:SafeText((joined and "Kanal beigetreten" or "Kanal fehlt").." · "..ns.db.channel.." · "..ns:Status()))
        for _,r in ipairs(summary.guilds) do
            local age=r.age and math.floor(r.age).." s" or "noch keine"
            rows[#rows+1]={r.name,r.link,r.fresh and ("vor "..age) or "? · "..age, r.reporter~="" and r.reporter or "–"}
        end
        return {"Gilde","Verbindung","Letzte gültige Liste","Gemeldet von"},rows
    elseif self.active=="profile" then
        if ns.Access then
            p.accessText:SetText(ns:SafeText(ns.Access:Status().." · Vertrauliche Schlüssel und Mitglieder unter Zugang verwalten."))
            return {"","","",""},{}
        end
        local c=self.pending and A:ReadProfile(self.pending) or ns.db
        p.code:SetFont(W.theme().font,13)
        p.details:SetText(ns:SafeText((self.pending and "Vorschau" or "Aktuelles Profil").." · "..c.label.." · "..c.network.." · "..c.channel.."\nCode einfügen und prüfen. Neue Gilden verwenden zunächst die Standardfreigaben."))
        for i,g in ipairs(c.guilds) do rows[#rows+1]={g,"Gilde "..i,ns:IsMemberGuild(g) and "Bereits im Profil" or "Neue Gilde",""} end
        return {"Gildenname","Reihenfolge","Status",""},rows
    elseif self.active=="craft" then
        p.search:SetFont(W.theme().font,13)
        p.prof.label:SetText(ns:SafeText(A.lastProfession or "Kein Beruf"))
        local pending=self.confirm and self.confirm==A.recipes[A.lastProfession]
        p.send.label:SetText(pending and "Bestätigen" or "Liste teilen")
        p.hint:SetText(ns:SafeText("Suche nach Rezept, Beruf oder Spieler. Berufsfenster öffnen erfasst sichtbare Rezepte lokal. Klick auf einen Anbieter flüstert. "..ns:SharingLabel("CRAFT")))
        for _,r in ipairs(A:RecipeRows(p.search:GetText())) do
            local owner=r.owner
            rows[#rows+1]={r.text,r.profession,owner,owner=="Lokal" and "Privat" or "Flüstern",
                action=owner~="Lokal" and function() whisper(owner) end or nil}
        end
        return {"Rezept / Angebot","Beruf","Anbieter","Aktion"},rows
    elseif self.active=="pvp" then
        p.help.label:SetText(self.confirm=="help" and "Ruf bestätigen" or "PvP-Hilferuf")
        p.point.label:SetText(self.confirm=="point" and "Punkt bestätigen" or "Standort teilen")
        for _,r in ipairs(A:Points()) do
            local point=r
            local zone=C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(r.map)
            local pos=string.format("%.1f / %.1f",r.x/10,r.y/10)
            rows[#rows+1]={r.owner,r.help and "Hilfe gesucht" or "Standort",zone and zone.name or "Karte "..r.map,pos,
                tip=r.owner.." · "..r.guild.." · "..pos.." · noch "..math.max(0,r.time+120-GetServerTime()).." s",
                action=function() message(A:Waypoint(point)) end}
        end
        return {"Spieler","Meldung","Gebiet","Koordinaten"},rows
    else
        local summary=ns.Model:Summary()
        p.summary:SetText(summary.online.." online · "..summary.fresh.." von "..summary.total.." Gilden aktuell")
        for _,r in ipairs(A:Statistics()) do
            rows[#rows+1]={r.guild,r.count and string.format("%d   /   %.1f",r.count,r.average) or "?",
                r.count and string.format("%d   /   %d   /   %d",r.active,r.afk,r.dnd) or "?",
                r.count and activity(r.zone)..(r.players>0 and " ("..r.players..")" or "") or "?"}
        end
        return {"Gilde","Online / Ø Stufe","Aktiv / AFK / DND","Häufigstes Gebiet"},rows
    end
end

function V:Refresh(timer)
    if not self.window or not self.window:IsShown() then return end
    if timer and self.active~="diagnose" and self.active~="pvp" and self.active~="stats" then return end
    if self.configKey~=ns.db.network.."\031"..table.concat(ns.db.guilds,"\031") then
        self:LoadRules(); self.confirm=nil; self.pending=nil
    end
    self.title:SetText(ns:SafeText(ns.db.label.."  ·  Verbundoptionen"))
    self.title:SetTextColor(unpack(W.theme().accent))
    for k,b in pairs(self.tabs) do
        self.panels[k]:SetShown(k==self.active)
        b.label:SetTextColor(unpack(k==self.active and W.theme().accent or W.theme().text))
    end
    local p=self.panels[self.active]
    self.table:SetShown(self.active~="privacy" and not (self.active=="profile" and ns.Access))
    if self.active=="privacy" then
        local guild=ns.db.guilds[self.index]
        p.guild:SetText(ns:SafeText(guild.."  ·  "..self.index.."/"..#ns.db.guilds))
        for category,directions in pairs(p.options) do
            for dir,b in pairs(directions) do
                local rule=self.draft[guild:lower()][dir]
                local on=rule[category]~=false
                b.label:SetText(on and "Ein" or "Aus")
                b.label:SetTextColor(unpack(on and W.theme().accent or W.theme().muted))
            end
        end
        p.hint:SetText((ns.db.shareRoster and "Pro Gilde und Richtung." or "Gesamter Austausch ist ausgeschaltet.")..
            " Bewerbungen, Entscheidungen, Kasse und Notizen bleiben lokal. Ohne Gebiet gibt es keine Kartenpunkte. Ein Standort wird nur nach Bestätigung gesendet.")
        return
    end
    for _,row in ipairs(self.rows) do if row.hovered then return end end
    local headers,items=self:Data(p)
    for i,f in ipairs(self.columns) do f:SetText(headers[i]); f:SetTextColor(unpack(W.theme().accent)) end
    self.maxOffset=math.max(0,math.floor((#items-1)/PAGE)*PAGE)
    self.offset=math.min(self.offset,self.maxOffset)
    for i,row in ipairs(self.rows) do
        row.item=items[i+self.offset]
        row:SetShown(row.item~=nil)
        if row.item then
            for j,f in ipairs(row.cells) do f:SetText(ns:SafeText(row.item[j])) end
        end
    end
    self.range:SetText(#items==0 and "Keine Einträge" or (self.offset+1).."–"..math.min(#items,self.offset+PAGE).." von "..#items)
end
function V:Open(id)
    if ns.Access and (id=="profile" or not ns.Access:Active()) then
        if self.window then self.window:Hide() end
        if ns.AccessUI then ns.AccessUI:Open() end
        return
    end
    if not self.window then self:Create() end
    if not self.window:IsShown() then self:LoadRules() end
    self.active=self.panels[id] and id or "privacy"
    self.offset,self.confirm,self.pending=0,nil,nil
    if self.panels.profile.apply then self.panels.profile.apply.label:SetText("Vorschau") end
    for _,row in ipairs(self.rows) do row.hovered=nil end
    self.window:SetScale(math.min(1,(UIParent:GetWidth()-20)/770,(UIParent:GetHeight()-20)/566))
    self.window:Show()
    self.window:Raise()
    message(true,"")
    self:Refresh()
end
function V:Toggle(id)
    if self.window and self.window:IsShown() and self.active==(id or "privacy") then self.window:Hide()
    else self:Open(id) end
end
