local ADDON, ns = ...
local L = ns.L
local A, W = ns.Network, ns.UI.Widgets
local unpack = unpack or table.unpack
local V = { active="privacy", offset=0, controls={} }
ns.NetworkUI=V
local tabs={{"privacy",L["Sharing"]},{"diagnose",L["Chat & status"]},{"profile",L["Invitation"]},
    {"craft",L["Recipes"]},{"pvp",L["PvP & map"]},{"stats",L["Activity"]}}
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
    V.controls[field]="input"
    field:SetSize(w,28)
    field:SetPoint("TOPLEFT",x,-y)
    field:SetFont(W.theme().font,13,"")
    if field.SetTextInsets then field:SetTextInsets(7,7,0,0) end
    field:SetAutoFocus(false)
    field:SetMaxLetters(max)
    field:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    field:SetScript("OnEnterPressed",function(b) b:ClearFocus() end)
    field:SetScript("OnEditFocusGained",function(b) b.focused=true; W.skin(b,"input",true) end)
    field:SetScript("OnEditFocusLost",function(b) b.focused=nil; W.skin(b,"input",false) end)
    return field
end
local function message(ok,value)
    V.status:SetText(ns:SafeText(value or ""))
    V.status:SetTextColor(unpack(ok and W.theme().accent or {1,.42,.3}))
end
local function btn(parent,caption,x,y,w,action,role)
    local b=W.button(parent,caption,w,x,-y,action)
    V.controls[b]=role or "button"
    return b
end
local function panel()
    local frame=CreateFrame("Frame",nil,V.content)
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
    p.sendLabel=note(p,L["Send"],488,5,108)
    p.receiveLabel=note(p,L["Receive"],623,5,108)
    p.sendLabel:SetJustifyH("CENTER")
    p.receiveLabel:SetJustifyH("CENTER")
    p.options,p.rows={},{}
    for i,item in ipairs(ns.Categories) do
        local y=36+(i-1)*31
        local row=CreateFrame("Frame",nil,p)
        row:SetPoint("TOPLEFT",22,-y); row:SetSize(713,30)
        note(row,item[2],10,6,440)
        p.rows[i]=row
        p.options[item[1]]={}
        for _,direction in ipairs({"send","receive"}) do
            local category,dir=item[1],direction
            local b=btn(row,"",dir=="send" and 466 or 601,2,108,function()
                local entry=V.draft[ns.db.guilds[V.index]:lower()][dir]
                entry[category]=entry[category]==false
                V:Refresh()
                message(true,L["Change pending. Click Save to apply changes for all guilds."])
            end,"toggle")
            p.options[category][dir]=b
        end
    end
    p.hint=note(p,"",24,321,710,12)
    wrap(p.hint,38)
    p.save=btn(p,L["Save"],22,365,136,function()
        local c=ns.Copy(ns.db); c.sharing=ns.Copy(V.draft)
        local ok,err=ns:ApplyConfig(c)
        message(ok,ok and L["Sharing settings saved."] or err)
    end,"primary")
    btn(p,L["Reset"],168,365,138,function()
        V:LoadRules()
        V:Refresh()
        message(true,L["Unsaved changes discarded."])
    end)
    btn(p,L["General settings"],544,365,188,function() ns.UI:OpenSettings() end)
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
    note(p,L["Chat tab for /loom"],24,6,155)
    p.tab=btn(p,"",184,0,316,function()
        local options=A:ChatTabs()
        local nextID=0
        for i,t in ipairs(options) do
            if ns.db.chatTab==t.id then nextID=options[i%#options+1].id end
        end
        local c=ns.Copy(ns.db); c.chatTab=nextID
        local ok,err=ns:ApplyConfig(c)
        message(ok,ok and L["Chat tab saved. Click again to select the next tab."] or err)
    end)
    p.repair=btn(p,L["Check connection"],533,0,198,function() message(A:Repair()); V:Refresh() end,"primary")
    p.state=note(p,"",24,32,710,12); wrap(p.state,38)
    return p
end
local function profile()
    local p=panel()
    if ns.Access then
        p.accessText=note(p,L["Manage memberships and private keys under Access. Public GL1 profile codes no longer grant access."],24,6,710,13)
        wrap(p.accessText,65)
        btn(p,L["Open access"],24,94,260,function() if ns.AccessUI then ns.AccessUI:Open() end end,"primary")
        return p
    end
    p.code=input(p,22,0,437,2400)
    p.code:SetScript("OnTextChanged",function()
        V.pending=nil
        V.offset=0
        p.apply.label:SetText(L["Preview"])
        V:Refresh()
    end)
    p.copy=btn(p,L["My code"],472,1,128,function()
        p.code:SetText(A:Profile())
        if p.code.SetFocus then p.code:SetFocus() end
        if p.code.HighlightText then p.code:HighlightText() end
        message(true,L["Press Ctrl+C to copy the code. Your private settings are excluded."])
    end)
    p.apply=btn(p,L["Preview"],612,1,119,function()
        local code=p.code:GetText()
        local candidate,err=A:ReadProfile(code)
        if not candidate then return message(false,err) end
        if V.pending~=code then
            V.pending=code; V.offset=0; p.apply.label:SetText(L["Apply"])
            V:Refresh()
            return message(true,L["Review all guilds. Applying replaces the profile. Changing the network or chat channel clears your contacts."])
        end
        local ok,why=ns:ApplyConfig(candidate)
        if ok then V.pending=nil; V:LoadRules(); p.apply.label:SetText(L["Preview"]); V:Refresh() end
        message(ok,ok and L["Profile applied. The code does not verify membership."] or why)
    end,"primary")
    p.details=note(p,"",24,33,710,12); wrap(p.details,38)
    return p
end
local function craft()
    local p=panel()
    p.search=input(p,22,0,255,90)
    p.searchIcon=W.icon(p.search,"search",15,"LEFT",10,0,W.theme("modern").muted)
    p.scan=btn(p,L["Scan"],288,1,105,function() message(A:Scan()); V:Refresh() end,"primary")
    p.prof=btn(p,L["Profession"],404,1,161,function()
        local names={}
        for name in pairs(A.recipes) do names[#names+1]=name end
        table.sort(names)
        for i,name in ipairs(names) do if name==A.lastProfession then A.lastProfession=names[i%#names+1]; break end end
        V.confirm=nil; V:Refresh()
    end)
    p.send=btn(p,L["Share list"],576,1,155,function()
        local name=A.lastProfession
        if not name or not A.recipes[name] then return message(false,L["Open your profession window first."]) end
        if V.confirm~=A.recipes[name] then
            V.confirm=A.recipes[name]
            p.send.label:SetText(L["Confirm"])
            return message(true,string.format(L["%d visible recipes will replace your shared list for %s."],#A.recipes[name],name).." "..ns:SharingLabel("CRAFT"))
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
            return message(true,L["Confirm to share your current location for 2 minutes."].." "..ns:SharingLabel("HELP"))
        end
        V.confirm=nil
        message(A:SendPoint(action=="help"))
        V:Refresh()
    end
    p.help=btn(p,L["Call for PvP help"],22,0,178,function() confirm("help") end,"danger")
    p.point=btn(p,L["Share location"],214,0,178,function() confirm("point") end)
    btn(p,L["Cancel"],411,0,125,function() V.confirm=nil; message(true,""); V:Refresh() end)
    p.hint=note(p,L["Shares your location once with approved guilds. There is no tracking. Click a row to replace your current waypoint."],24,30,706,12)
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
    local frame=W.surface("Frame","GuildLoomNetworkWindow",UIParent)
    self.window=frame
    frame:SetSize(770,566); frame:SetPoint("CENTER"); frame:SetFrameStrata("FULLSCREEN_DIALOG")
    W.fit(frame)
    W.movable(frame)
    ns.UI:AddBackButton(frame,618)
    frame:Hide()
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomNetworkWindow" end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel",function(_,d) if V.table:IsShown() then move(-d*PAGE) end end)
    frame:SetScript("OnHide",function() V.pending=nil; V.confirm=nil;ns.UI:DismissPopups() end)
    local c=CreateFrame("Frame",nil,frame)
    self.content=c
    self.title=note(c,"",23,16,683,17)
    self.caption=note(c,"",22,44,660,12)
    btn(c,"×",715,10,32,function() frame:Hide() end,"close")
    self.tabs={}
    for i,t in ipairs(tabs) do
        local id=t[1]
        self.tabs[id]=btn(c,id=="profile" and ns.Access and L["Access"] or t[2],22+(i-1)*122,53,113,function() V:Open(id) end)
    end
    self.panels={privacy=privacy(),diagnose=makeChat(),profile=profile(),pvp=pvp(),craft=craft(),stats=panel()}
    self.panels.stats.summary=note(self.panels.stats,"",23,0,700,14)
    self.panels.stats.hint=note(self.panels.stats,L["Showing the latest complete rosters. A question mark indicates missing data."],23,32,710,12)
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
        local index=i
        row:SetScript("OnEnter",function(b)
            b.hovered=true
            W.stripe(b,index,true,ns.db.style)
            if GameTooltip and b.item then
                GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
                GameTooltip:SetText(ns:SafeText(b.item.tip or table.concat(b.item," · ")))
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave",function(b)
            b.hovered=nil
            W.stripe(b,index,false,ns.db.style)
            if GameTooltip then GameTooltip:Hide() end
            if V.deferred then V:Refresh() end
        end)
        row:SetScript("OnClick",function(b) if b.item and b.item.action then b.item.action() end end)
    end
    self.previous=btn(self.table,L["Back"],22,365,108,function() move(-PAGE) end)
    self.range=note(self.table,"",147,370,411)
    self.next=btn(self.table,L["Next"],622,365,108,function() move(PAGE) end)
    self.status=note(c,"",24,505,715,12); wrap(self.status,46)
end
local function whisper(owner)
    local f=ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
    if f then f(owner)
    else message(false,L["Whispering is unavailable."]) end
end
function V:Data(p)
    local rows={}
    if self.active=="diagnose" then
        local summary,joined=A:Diagnostics()
        local label=L["Default chat tab (fallback)"]
        for _,t in ipairs(A:ChatTabs()) do if t.id==ns.db.chatTab then label=t.name end end
        p.tab.label:SetText(ns:SafeText(label))
        p.state:SetText(ns:SafeText((joined and L["Joined channel"] or L["Channel unavailable"]).." · "..ns.db.channel.." · "..ns:Status()))
        for _,r in ipairs(summary.guilds) do
            local age=r.age and string.format(L["%d s ago"],math.floor(r.age)) or L["No roster yet"]
            rows[#rows+1]={r.name,r.link,r.fresh and age or "? · "..age, r.reporter~="" and r.reporter or "–"}
        end
        return {L["Guild"],L["Connection"],L["Last valid roster"],L["Reported by"]},rows
    elseif self.active=="profile" then
        if ns.Access then
            p.accessText:SetText(ns:SafeText(ns.Access:Status().." · "..L["Manage private keys and members under Access."]))
            return {"","","",""},{}
        end
        local c=self.pending and A:ReadProfile(self.pending) or ns.db
        p.code:SetFont(W.theme().font,13,"")
        p.details:SetText(ns:SafeText((self.pending and L["Preview"] or L["Current profile"]).." · "..c.label.." · "..c.network.." · "..c.channel.."\n"..L["Paste and review the code. New guilds start with the default sharing settings."]))
        for i,g in ipairs(c.guilds) do rows[#rows+1]={g,string.format(L["Guild %d"],i),ns:IsMemberGuild(g) and L["Already in profile"] or L["New guild"],""} end
        return {L["Guild name"],L["Order"],"Status",""},rows
    elseif self.active=="craft" then
        p.search:SetFont(W.theme().font,13,"")
        p.prof.label:SetText(ns:SafeText(A.lastProfession or L["No profession"]))
        local pending=self.confirm and self.confirm==A.recipes[A.lastProfession]
        p.send.label:SetText(pending and L["Confirm"] or L["Share list"])
        p.hint:SetText(ns:SafeText(L["Search by recipe, profession or player. Open a profession to scan visible recipes locally. Click a crafter to whisper."].." "..ns:SharingLabel("CRAFT")))
        for _,r in ipairs(A:RecipeRows(p.search:GetText())) do
            local owner=r.owner
            rows[#rows+1]={r.text,r.profession,owner,r.isLocal and L["Private"] or L["Whisper"],
                action=not r.isLocal and function() whisper(owner) end or nil}
        end
        return {L["Recipe / offer"],L["Profession"],L["Crafter"],L["Action"]},rows
    elseif self.active=="pvp" then
        p.help.label:SetText(self.confirm=="help" and L["Confirm call"] or L["Call for PvP help"])
        p.point.label:SetText(self.confirm=="point" and L["Confirm location"] or L["Share location"])
        for _,r in ipairs(A:Points()) do
            local point=r
            local zone=C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(r.map)
            local pos=string.format("%.1f / %.1f",r.x/10,r.y/10)
            rows[#rows+1]={r.owner,r.help and L["Needs help"] or L["Location"],zone and zone.name or string.format(L["Map %d"],r.map),pos,
                tip=r.owner.." · "..r.guild.." · "..pos.." · "..string.format(L["%d s left"],math.max(0,r.time+120-GetServerTime())),
                action=function() message(A:Waypoint(point)) end}
        end
        return {L["Player"],L["Report"],L["Zone"],L["Coordinates"]},rows
    else
        local summary=ns.Model:Summary()
        p.summary:SetText(string.format(L["%d online · %d of %d guilds up to date"],summary.online,summary.fresh,summary.total))
        for _,r in ipairs(A:Statistics()) do
            rows[#rows+1]={r.guild,r.count and string.format("%d   /   %.1f",r.count,r.average) or "?",
                r.count and string.format("%d   /   %d   /   %d",r.active,r.afk,r.dnd) or "?",
                r.count and activity(r.zone)..(r.players>0 and " ("..r.players..")" or "") or "?"}
        end
        return {L["Guild"],L["Online / Avg. level"],L["Active / AFK / DND"],L["Most common zone"]},rows
    end
end

function V:Layout()
    local theme,modern=W.theme(),ns.db.style=="modern"
    W.shell(self.window,self.content,770,566,"settings",L["Network options"],ns.db.style)
    local scale=self.window:GetEffectiveScale()
    local changed=self.theme~=theme or self.scale~=scale or self.hudScale~=ns.db.scale
    if changed then
        self.theme,self.scale,self.hudScale=theme,scale,ns.db.scale
        self.title:ClearAllPoints()
        self.title:SetPoint("TOPLEFT",modern and 20 or 23,modern and -9 or -16)
        self.title:SetFont(theme.heading,modern and 25 or 17,"")
        self.title:SetWidth(modern and 683 or 582)
        self.title:SetTextColor(unpack(modern and theme.text or theme.accent))
        self.caption:SetShown(modern)
        self.caption:SetTextColor(unpack(theme.muted))
        self.range:SetJustifyH(modern and "CENTER" or "LEFT")
        self.range:SetTextColor(unpack(modern and theme.muted or theme.text))
        for b,role in pairs(self.controls) do
            W.skin(b,role,b.focused)
        end
        local privacy=self.panels.privacy
        privacy.guild:SetFont(theme.heading,15,"")
        privacy.sendLabel:SetTextColor(unpack(modern and theme.accent or theme.text))
        privacy.receiveLabel:SetTextColor(unpack(modern and theme.accent or theme.text))
        for i,row in ipairs(privacy.rows) do W.stripe(row,i,false,ns.db.style) end
        local craft=self.panels.craft
        if craft.searchIcon then craft.searchIcon:SetShown(modern) end
        if craft.search.SetTextInsets then craft.search:SetTextInsets(modern and 34 or 7,7,0,0) end
        for _,panel in pairs(self.panels) do
            if panel.hint then panel.hint:SetTextColor(unpack(modern and theme.muted or theme.text)) end
        end
        for _,row in ipairs(self.rows) do W.skin(row,"quiet") end
    end
    if changed or self.previousTab~=self.active then
        for i,tab in ipairs(tabs) do
            local id=tab[1]
            local b,selected=self.tabs[id],id==self.active
            self.panels[id]:SetShown(selected)
            if modern then
                W.rail(b,self.window,i,id,selected,ns.db.style)
            else
                b:ClearAllPoints(); b:SetPoint("TOPLEFT",22+(i-1)*122,-53)
                b:SetSize(113,26); b.label:SetWidth(103)
                b.label:SetTextColor(unpack(selected and theme.accent or theme.text))
            end
        end
        self.previousTab=self.active
    end
    self.title:SetText(modern and self.tabs[self.active].label:GetText() or ns:SafeText(ns.db.label.."  ·  "..L["Network options"]))
    self.caption:SetText(ns:SafeText(ns.db.label))
end

function V:Refresh(timer)
    if not self.window or not self.window:IsShown() then return end
    if timer and self.active~="diagnose" and self.active~="pvp" and self.active~="stats" then return end
    if self.configKey~=ns.db.network.."\031"..table.concat(ns.db.guilds,"\031") then
        self:LoadRules(); self.confirm=nil; self.pending=nil; self.offset=0
        for _,row in ipairs(self.rows) do row.hovered=nil end
        message(true,"")
    end
    self:Layout()
    local p=self.panels[self.active]
    self.table:SetShown(self.active~="privacy" and not (self.active=="profile" and ns.Access))
    if self.active=="privacy" then
        local guild=ns.db.guilds[self.index]
        p.guild:SetText(ns:SafeText(guild.."  ·  "..self.index.."/"..#ns.db.guilds))
        for category,directions in pairs(p.options) do
            for dir,b in pairs(directions) do
                local rule=self.draft[guild:lower()][dir]
                local on=rule[category]~=false
                b.label:SetText(on and L["On"] or L["Off"])
                W.skin(b,"toggle",on)
                b.label:SetTextColor(unpack(on and W.theme().accent or W.theme().muted))
            end
        end
        p.hint:SetText((ns.db.shareRoster and L["Set sending and receiving separately for each guild."] or L["All sharing is off."])..
            " "..L["Applications, decisions, ledger and notes stay local. Map pins require zone sharing. Confirm before sharing your location."])
        return
    end
    for _,row in ipairs(self.rows) do if row.hovered then self.deferred=true;return end end
    self.deferred=nil
    local headers,items=self:Data(p)
    for i,f in ipairs(self.columns) do f:SetText(headers[i]); f:SetTextColor(unpack(W.theme().accent)) end
    self.maxOffset=math.max(0,math.floor((#items-1)/PAGE)*PAGE)
    self.offset=math.min(self.offset,self.maxOffset)
    for i,row in ipairs(self.rows) do
        row.item=items[i+self.offset]
        row:SetShown(row.item~=nil)
        if row.item then
            W.stripe(row,i,false,ns.db.style)
            for j,f in ipairs(row.cells) do f:SetText(ns:SafeText(row.item[j])) end
            row.cells[4]:SetTextColor(unpack(ns.db.style=="modern" and row.item.action and W.theme().accent or W.theme().text))
        end
    end
    if self.previous.SetEnabled then
        self.previous:SetEnabled(self.offset>0)
        self.next:SetEnabled(self.offset<self.maxOffset)
    end
    W.skin(self.previous,"button")
    W.skin(self.next,"button")
    self.range:SetText(#items==0 and L["No entries"] or string.format(L["%d–%d of %d"],self.offset+1,math.min(#items,self.offset+PAGE),#items))
end
function V:Open(id)
    if ns.Access and (id=="profile" or not ns.Access:Active()) then
        if ns.AccessUI then ns.AccessUI:Open() end
        return
    end
    if not self.window then self:Create() end
    if not self.window:IsShown() then self:LoadRules() end
    self.active=self.panels[id] and id or "privacy"
    self.offset,self.confirm,self.pending=0,nil,nil
    if self.panels.profile.apply then self.panels.profile.apply.label:SetText(L["Preview"]) end
    for _,row in ipairs(self.rows) do row.hovered=nil end
    W.fit(self.window)
    ns.UI:Present(self.window)
    message(true,"")
    self:Refresh()
end
function V:Toggle(id)
    if self.window and self.window:IsShown() and self.active==(id or "privacy") then self.window:Hide()
    else self:Open(id) end
end
