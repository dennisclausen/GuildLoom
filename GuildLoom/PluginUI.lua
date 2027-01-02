local _,ns=...
local L,W,P=ns.L,ns.UI.Widgets,ns.Plugins
local V={page=1,group=1,pages=1}
ns.PluginUI=V
local unpack=unpack or table.unpack
local WIDTH,HEIGHT,PER_PAGE=914,704,8
local groups={
    {L["All plugins"],"community"}, {L["Raid loot"],"ledger"}, {L["Community"],"members"},
    {L["World"],"map"}, {L["Games"],"games"}, {L["Other plugins"],"settings"},
}
local categories={}
for i=2,#groups-1 do categories[groups[i][1]]=i end
-- Recognize familiar addon names and slash aliases even on localized clients.
local aliases={
    rolls="roll rolls dice loot würfeln wuerfeln masterloot need greed",
    reports="bugs bug fehler melden reports lua feedback suggest ideas idee vorschlag verbesserung",loot="rclc rclootcouncil",bis="tmb thatsmybis",games="chess schach elo leaderboard",
}

local function installed(m)
    return not P.IsInstalled or P:IsInstalled(m.id)
end

local function label(f,x,y,width,size,caption,align)
    local text=W.text(f,size,"TOPLEFT",x,-y,width)
    text:SetJustifyH(align or "LEFT");text:SetText(caption or "")
    return text
end

local function place(obj,x,y,width,height)
    obj:ClearAllPoints();obj:SetPoint("TOPLEFT",x,-y)
    if width then obj:SetSize(width,height) end
end

local function changeGroup(b)
    V.group,V.page,V.error=b.group,1,nil
    V:Refresh()
end

local function turn(step)
    V.page,V.error=V.page+step,nil
    V:Refresh()
end

local function toggle(b)
    local m=b.card.plugin
    if not m or not installed(m) then return end
    V.error=nil
    local ok,err=P:SetEnabled(m.id,not m.enabled)
    if not ok then
        V.error=err or L["Stopped after an error"]
        V:Refresh()
    end
end

local function open(b)
    local m=b.card.plugin
    if b:IsEnabled() and m and m.enabled and installed(m) then P:Open(m.id) end
end

local function card(parent,i)
    local c=W.surface("Frame",nil,parent)
    c:SetSize(433,124);c:SetPoint("TOPLEFT",18+((i-1)%2)*445,-125-math.floor((i-1)/2)*134)
    c.title=label(c,15,12,255,16)
    c.group=label(c,275,14,143,12,"","RIGHT")
    c.info=label(c,15,40,403,13)
    c.info:SetWordWrap(true);c.info:SetHeight(36)
    if c.info.SetJustifyV then c.info:SetJustifyV("TOP") end
    c.toggle=W.button(c,"",128,14,-84,toggle)
    c.state=label(c,152,80,164,11,"","CENTER")
    c.state:SetWordWrap(true);c.state:SetHeight(34)
    c.open=W.button(c,L["Open plugin"],94,325,-84,open)
    c.native=label(c,15,78,403,12,L["Enable it under GuildLoom in WoW AddOns, then type /reload."])
    c.native:SetWordWrap(true);c.native:SetHeight(34)
    c.toggle.card,c.open.card=c,c
    return c
end

local function build()
    local f=W.surface("Frame","GuildLoomPlugins",UIParent)
    f:Hide();f:SetFrameStrata("HIGH");f:SetPoint("CENTER");W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomPlugins" end
    ns.UI:AddBackButton(f,768)
    local c=CreateFrame("Frame",nil,f)
    f.content=c
    f.close=W.button(c,"×",28,868,-13,function() f:Hide() end)
    f.title=label(c,20,10,394,24,L["Plugins"])
    f.subtitle=label(c,21,45,470,12)
    f.count=label(c,558,89,335,13,"","RIGHT")

    local box=W.surface("Frame",nil,c)
    box:SetSize(336,30)
    f.box=box
    f.icon=W.icon(box,"search",16,"LEFT",10,0,W.theme().muted)
    f.searchHint=label(box,34,7,256,13,L["Search plugins"])
    local edit=CreateFrame("EditBox",nil,box)
    edit:SetPoint("TOPLEFT",34,-3);edit:SetSize(259,24)
    edit:SetFont(W.theme().font,13,"");edit:SetAutoFocus(false);edit:SetMaxLetters(80)
    f.search=edit
    edit:SetScript("OnEnterPressed",function(e) e:ClearFocus() end)
    edit:SetScript("OnEscapePressed",function(e) e:SetText("");e:ClearFocus() end)
    edit:SetScript("OnTextChanged",function()
        if V.resetting then return end
        V.page,V.error=1,nil
        V:Refresh()
    end)
    f.clearSearch=W.button(box,"×",26,306,-2,function() edit:SetText("");edit:SetFocus() end)
    f.filters={}
    for i,group in ipairs(groups) do
        local b=W.button(f,group[1],139,0,0,changeGroup)
        b.group=i
        f.filters[i]=b
    end
    f.cards={}
    for i=1,PER_PAGE do f.cards[i]=card(c,i) end
    f.empty=label(c,57,310,800,16,L["No matching plugins."],"CENTER")
    f.clearFilters=W.button(c,L["Reset filters"],148,383,-350,function()
        V.group,V.page,V.error=1,1,nil
        if edit:GetText()=="" then V:Refresh() else edit:SetText("") end
    end)
    f.hint=label(c,21,665,681,12)
    f.hint:SetWordWrap(true);f.hint:SetHeight(29)
    f.prev=W.button(c,"<",32,746,-663,function() turn(-1) end)
    f.page=label(c,782,669,78,12,"","CENTER")
    f.next=W.button(c,">",32,864,-663,function() turn(1) end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,d) if V.pages>1 then turn(d>0 and -1 or 1) end end)
    f:SetScript("OnShow",function() V:Refresh() end)
    f:SetScript("OnHide",function() edit:ClearFocus() end)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",function() V:Refresh() end)
    V.window=f
end

local function renderCard(c,m,p,modern)
    c.plugin=m
    c:SetShown(m~=nil)
    if not m then return end
    local loaded=installed(m)
    local denied=loaded and P.Permitted and not P:Permitted(m.id)
    local active=loaded and m.enabled and not denied
    local missing=active and m==ns.LootCouncil and (not m.Available or not m:Available())
    local restricted=denied or (active and m.id=="management" and not ns.Access:Can("local"))
    local warning=not loaded or m.failed or missing or restricted
    W.skin(c,"card")
    c.title:SetFont(p.heading,16,"")
    c.title:SetText(ns:SafeText(m.title))
    c.title:SetTextColor(unpack(active and p.text or p.muted))
    c.group:SetText(m.category==m.title and "" or ns:SafeText(m.category or groups[#groups][1]))
    c.group:SetTextColor(unpack(p.muted))
    c.group:SetShown(loaded)
    c.info:SetText(ns:SafeText(m.description))
    c.info:SetTextColor(unpack(p.muted))
    c.native:SetShown(not loaded);c.native:SetTextColor(unpack(p.gold))
    c.toggle:SetShown(loaded);c.open:SetShown(loaded)
    if loaded then
        place(c.state,152,80,164,34)
        c.state:SetJustifyH("CENTER")
    else
        place(c.state,268,5,150,34)
        c.state:SetJustifyH("RIGHT")
    end
    local status=active and L["Enabled"] or L["Disabled"]
    c.state:SetText(not loaded and L["Disabled in AddOns"] or m.failed and L["Stopped after an error"]
        or missing and L["RCLootCouncil not loaded"] or restricted and L["Access restricted"]
        or modern and "" or status)
    c.state:SetTextColor(unpack(warning and p.gold or active and p.accent or p.muted))
    c.toggle:SetEnabled(loaded and not denied)
    c.toggle.label:SetText(modern and status or active and L["Disable"] or L["Enable"])
    W.skin(c.toggle,modern and loaded and "toggle" or "button",active)
    c.open:SetEnabled(active and not restricted and type(m.Open)=="function" or false)
    W.skin(c.open,"tab",c.open:IsEnabled())
    c.open:SetAlpha((modern or c.open:IsEnabled()) and 1 or .5)
end

local function contains(value,query)
    return type(value)=="string" and value:lower():find(query,1,true)
end

local function ordered(a,b)
    local x,y=tonumber(a.order) or math.huge,tonumber(b.order) or math.huge
    if x~=y then return x<y end
    if a.title~=b.title then return a.title<b.title end
    return a.id<b.id
end

function V:Refresh()
    local f=self.window
    if not f or not f:IsShown() then return end
    if not P:Active() then f:Hide();return end
    local p,modern=W.theme(),ns.db.style=="modern"
    W.shell(f,f.content,WIDTH,HEIGHT,"settings",L["Plugins"],ns.db.style)
    W.skin(f.close,"close");W.skin(f.box,"input");W.skin(f.clearSearch,"quiet")
    f.title:SetFont(p.heading,24,"")
    f.title:SetText(modern and groups[self.group][1] or "GuildLoom  /  "..L["Plugins"])
    f.subtitle:SetText(ns:SafeText(ns.db.label));f.subtitle:SetTextColor(unpack(p.muted))
    place(f.box,modern and 18 or 410,modern and 82 or 12)
    place(f.count,558,modern and 89 or 48)
    f.search:SetFont(p.font,13,"");f.search:SetTextColor(unpack(p.text))
    if f.icon then f.icon:SetVertexColor(unpack(p.muted)) end
    local q=ns.Trim(f.search:GetText()):lower()
    f.searchHint:SetShown(f.search:GetText()=="");f.searchHint:SetTextColor(unpack(p.muted))
    f.clearSearch:SetShown(f.search:GetText()~="")
    local rows,available,enabled={},{},0
    for _,m in ipairs(P.list) do
        local g=categories[m.category] or #groups
        available[g]=true
        if self.group==1 or self.group==g then
            if q=="" or contains(m.title,q) or contains(m.id,q) or contains(m.description,q)
                or contains(m.category,q) or contains(m.addon,q) or contains(aliases[m.id],q) then
                rows[#rows+1]=m
                if m.enabled and installed(m) then enabled=enabled+1 end
            end
        end
    end
    table.sort(rows,ordered)
    local n=1
    for i=2,#groups do if available[i] then n=n+1 end end
    local index,width=0,math.floor(882/n)
    for i,b in ipairs(f.filters) do
        local visible=i==1 or available[i]==true
        b:SetShown(visible)
        if visible then
            index=index+1
            if modern then W.rail(b,f,index,groups[i][2],i==self.group,ns.db.style)
            else
                place(b,18+(index-1)*width,77,width-4,30)
                W.skin(b,"tab",i==self.group)
                b.label:SetWidth(width-14)
                b.label:SetTextColor(unpack(i==self.group and p.accent or p.muted))
            end
        end
    end
    f.count:SetText(string.format(L["%d of %d enabled"],enabled,#rows))
    f.count:SetTextColor(unpack(p.accent))
    self.pages=math.max(1,math.ceil(#rows/PER_PAGE))
    self.page=math.max(1,math.min(self.page,self.pages))
    if self.target then
        for i,m in ipairs(rows) do if m.id==self.target then self.page=math.ceil(i/PER_PAGE);break end end
        self.target=nil
    end
    local first=(self.page-1)*PER_PAGE
    for i,c in ipairs(f.cards) do renderCard(c,rows[first+i],p,modern) end
    f.empty:SetShown(#rows==0);f.clearFilters:SetShown(#rows==0)
    f.prev:SetShown(self.pages>1);f.next:SetShown(self.pages>1);f.page:SetShown(self.pages>1)
    f.page:SetText(self.page.." / "..self.pages);f.prev:SetEnabled(self.page>1);f.next:SetEnabled(self.page<self.pages)
    f.hint:SetText(self.error and ns:SafeText(self.error) or L["Disabling a plugin keeps its saved data."])
    f.hint:SetTextColor(unpack(self.error and p.gold or p.muted))
end

function V:Open(id)
    if not P:Active() then return end
    if not self.window then build() end
    self.group,self.page,self.error,self.target=1,1,nil,id
    self.resetting=true
    self.window.search:SetText("")
    self.resetting=nil
    local shown=self.window:IsShown()
    ns.UI:Present(self.window)
    if shown then self:Refresh() end
end
