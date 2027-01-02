-- UI behavior under a deliberately small frame model. This checks Lua callbacks,
-- layout data and configuration flow, not rendering or the real client API.
local checks = 0
local unpack = unpack or table.unpack
local function check(value, label) checks=checks+1; assert(value, label) end
local globals = { "CreateFrame", "UIParent", "Minimap", "UISpecialFrames", "Settings", "C_Timer",
    "EventRegistry", "EditModeManagerFrame", "EllesmereUI",
    "ChatFrameUtil", "ChatFrame_SendTell", "ChatFrame_OpenChat", "GameTooltip", "RAID_CLASS_COLORS",
    "C_PartyInfo", "InviteUnit", "InCombatLockdown",
    "GuildLoomDB", "GuildLoomAccess", "GetServerTime", "GetGuildInfo", "GuildLoomPersonal", "GetTime", "GetNormalizedRealmName", "GetRealZoneText", "GetZoneText", "UnitFactionGroup", "LOCALIZED_CLASS_NAMES_MALE", "C_GuildInfo" }
local original = {}
for _, key in ipairs(globals) do original[key] = _G[key] end
local objects, Methods = {}, {}
local function object(kind, parent)
    local value = setmetatable({ kind=kind, parent=parent, scripts={}, shown=true, scale=1, value=0, width=0, height=0 }, {__index=Methods})
    objects[#objects+1] = value
    return value
end
function Methods:GetObjectType() return self.kind end
function Methods:SetFont(path,size,flags)
    assert(type(path)=="string" and size>0,"font")
    if self.kind=="EditBox" then assert(type(flags)=="string","EditBox:SetFont requires flags") end
    self.font,self.fontSize=path,size
    return true
end
function Methods:SetText(value)
    self.valueText=tostring(value or "")
    if self.kind=="EditBox" and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end
end
function Methods:GetText() return self.valueText or "" end
function Methods:SetTextColor(...) self.color={...} end
function Methods:SetJustifyH(value) self.justify=value end
function Methods:SetWordWrap(value) self.wrap=value end
function Methods:SetNonSpaceWrap(value) self.nonSpaceWrap=value end
function Methods:SetWidth(value) self.width=value end
function Methods:SetHeight(value) self.height=value end
function Methods:GetWidth() return self.width end
function Methods:GetHeight() return self.height end
function Methods:SetSize(w,h) self.width,self.height=w,h end
function Methods:SetPoint(point,a,b,c,d)
    if type(a)=="number" then self.point={point,self.parent,point,a,b}
    else self.point={point,a,b,c,d} end
end
function Methods:GetPoint() return unpack(self.point or {"CENTER",self.parent,"CENTER",0,0}) end
function Methods:ClearAllPoints() self.point=nil end
function Methods:SetAllPoints() end
function Methods:SetBackdrop(value) self.backdrop=value end
function Methods:SetBackdropColor(...) self.bg={...} end
function Methods:SetBackdropBorderColor(...) self.border={...} end
function Methods:SetFrameStrata(value) self.strata=value end
function Methods:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function Methods:SetScale(value) self.scale=value end
function Methods:SetAlpha(value) self.alpha=value end
function Methods:SetMovable(value) self.movable=value end
function Methods:SetUserPlaced(value) self.userPlaced=value end
function Methods:EnableMouse() end
function Methods:EnableMouseWheel() end
function Methods:RegisterForDrag() end
function Methods:RegisterForClicks() end
function Methods:RegisterEvent(event) self.events=self.events or {}; self.events[event]=true end
function Methods:SetClampedToScreen() end
function Methods:SetScript(event,callback) self.scripts[event]=callback end
function Methods:StartMoving() self.started=true end
function Methods:StopMovingOrSizing() self.started=false end
function Methods:IsMouseOver() return self.mouseOver or false end
function Methods:SetShown(value) if value then self:Show() else self:Hide() end end
function Methods:Show()
    local changed=not self.shown; self.shown=true
    if changed and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Methods:Hide()
    local changed=self.shown; self.shown=false
    if changed and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Methods:IsShown() return self.shown end
function Methods:Raise() end
function Methods:SetAutoFocus() end
function Methods:SetMaxLetters() end
function Methods:SetMultiLine(value) self.multiline=value end
function Methods:ClearFocus() self.focused=false end
function Methods:SetOrientation() end
function Methods:SetMinMaxValues(min,max) self.minimum,self.maximum=min,max end
function Methods:SetValueStep() end
function Methods:SetObeyStepOnDrag() end
function Methods:SetValue(value)
    local changed=self.value~=value; self.value=value
    if changed and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value) end
end
function Methods:SetThumbTexture() self.thumb=object("Texture",self) end
function Methods:GetThumbTexture() return self.thumb end
function Methods:SetColorTexture(...) self.color={...} end
function Methods:SetVertexColor(...) self.color={...} end
function Methods:SetTexture(path) self.texture=path end
function Methods:SetTexCoord(...) self.coords={...} end
function Methods:SetCheckedTexture() end
function Methods:SetChecked(value) self.checked=value end
function Methods:GetChecked() return self.checked end
function Methods:SetScrollChild(child) self.scrollChild=child end
function Methods:GetVerticalScrollRange() return math.max(0,(self.scrollChild and self.scrollChild.height or 0)-self.height) end
function Methods:GetVerticalScroll() return self.vertical or 0 end
function Methods:SetVerticalScroll(value) self.vertical=math.max(0,value) end
function Methods:SetParent(parent) self.parent=parent end
function Methods:CreateFontString() return object("FontString",self) end
function Methods:CreateTexture() return object("Texture",self) end
function Methods:GetUnboundedStringWidth()
    assert(self.kind=="FontString","GetUnboundedStringWidth is a FontString API")
    local width=0
    for line in (self.valueText or ""):gmatch("[^\n]+") do
        local _,continuations=line:gsub("[\128-\191]","")
        local factor=self.font=="Fonts\\FRIZQT__.TTF" and .65 or .55
        width=math.max(width,(#line-continuations)*(self.fontSize or 12)*factor)
    end
    return width
end
function Methods:GetStringWidth()
    local width=Methods.GetUnboundedStringWidth(self)
    return self.width>0 and math.min(width,self.width) or width
end
function Methods:GetStringHeight()
    assert(self.kind=="FontString","GetStringHeight is a FontString API")
    local count=0
    for line in ((self.valueText or "").."\n"):gmatch("([^\n]*)\n") do
        local _,continuations=line:gsub("[\128-\191]","")
        local factor=self.font=="Fonts\\FRIZQT__.TTF" and .65 or .55
        local width=(#line-continuations)*(self.fontSize or 12)*factor
        count=count+((self.wrap and self.width>0) and math.max(1,math.ceil(width/self.width)) or 1)
    end
    return count*(self.fontSize or 12)*1.25
end
UIParent=object("Frame"); UIParent.scale=0.8; UIParent:SetSize(1920,1080)
CreateFrame=function(kind,_,parent) return object(kind,parent) end
UISpecialFrames={}
GameTooltip=nil
RAID_CLASS_COLORS={MAGE={r=0.4,g=0.8,b=1}}
C_Timer={After=function(_,callback) callback() end}
local currentTime=100
GetTime=function() return currentTime end
GetNormalizedRealmName=function() return "ForeverPvE" end
GuildLoomDB=dofile("tests/network-fixture.lua")()
GuildLoomPersonal=nil
GetRealZoneText=function() return "Westfall" end
UnitFactionGroup=function() return "Horde" end
LOCALIZED_CLASS_NAMES_MALE={MAGE="Magier",WARRIOR="Krieger"}
local settingsOpened, whispered, connects, chats=0,nil,0,0
Settings={
    RegisterCanvasLayoutCategory=function(panel,name) return {GetID=function() return 7 end,panel=panel,name=name} end,
    RegisterAddOnCategory=function(category) check(category.name=="GuildLoom","native settings category") end,
    OpenToCategory=function(id) settingsOpened=id end,
}
ChatFrameUtil={SendTell=function(name) whispered=name end}
local ns={}
assert(loadfile("GuildLoom/Locale.lua"))("GuildLoom",ns); assert(loadfile("GuildLoom/Core.lua"))("GuildLoom",ns)
assert(loadfile("GuildLoom/Model.lua"))("GuildLoom",ns)
assert(ns:Initialize())
local addPeer=dofile("tests/access-fixture.lua")(ns,{role="admin"})
ns.Transport={Status=function() return "Network ready" end,
    Connect=function() connects=connects+1 end,
    OpenChat=function() chats=chats+1 end,
    Reconfigure=function(self) self:Connect() end,RequestRefresh=function() end}
assert(loadfile("GuildLoom/UI.lua"))("GuildLoom",ns)
assert(loadfile("GuildLoom/Emoji.lua"))("GuildLoom",ns)
assert(loadfile("GuildLoom/EmojiUI.lua"))("GuildLoom",ns)
local welcomeOpened = false
ns.Welcome = { Open=function() welcomeOpened=true end }
local callbacks, unlock, resume = {}
EventRegistry={RegisterCallback=function(_,event,fn,owner)
    assert(not callbacks[event] and owner==ns.UI.hud)
    callbacks[event]=function() fn(owner) end
end}
EditModeManagerFrame={IsEditModeActive=function() return true end}
EllesmereUI={RegisterUnlockModeListener=function(_,owner,listener,visibility)
    assert(owner=="GuildLoom")
    unlock,resume=listener,visibility
end}
ns.UI:Create()
local ui=ns.UI
check(ui.hud.editing and ui.hud.alpha==1,"creation during an active WoW edit session picks up its state")
callbacks["EditMode.Exit"]()
check(ui.hud:IsShown() and not ui.window:IsShown(),"default HUD visible and roster closed")
Minimap=object("Frame",UIParent)
ui:Refresh()
check(ui.hud.point[2]==Minimap and ui.hud.point[1]=="BOTTOMRIGHT","HUD docks next to the native minimap")
check(ui.hud.backdrop.edgeSize==1/ui.hud:GetEffectiveScale(),"modern border is one physical pixel")
local window=ui.window
local art=window.loomArt
check(art and art.mark.texture:find("Icons.tga",1,true) and #art.mark.coords==4,"modern header uses a cropped icon")
check(window.content.point[4]==202 and window.content.point[5]==-24,"modern content clears the sidebar and breadcrumb")
check(window.roster.loomLine:IsShown() and window.hub.loomIcon:IsShown() and not window.hub.loomLine:IsShown(),"sidebar marks the active section")
check(-window.connect.point[5]+window.connect.height+6<=-window.chat.point[5],"connection and chat controls do not overlap")
check(ui.hud.symbol:IsShown() and window.rows[1].height==30 and window.rows[1].loomStripe:IsShown(),"modern HUD and roster styling")
local totalObjects=#objects
for _=1,5 do ui:Refresh() end
check(#objects==totalObjects,"no new controls or textures on periodic refresh")
local initialLabel=ns.db.label
local networkName="G‘schichten aus dem Fernsehgarten"
check(ns.db.compactHUD and ns.db.fadeHUD,"new profiles default to a minimal, translucent HUD")
for _,style in ipairs({"modern","classic"}) do
    ns.db.style=style;ns.db.label=networkName;ns.db.compactHUD=true;ui:Refresh()
    local wide=style=="modern"
    check(art==window.loomArt and art.mark:IsShown()==wide and window.hub.loomIcon:IsShown()==wide,style.." switches decorations in place")
    check(window.width==(wide and 962 or 760) and window.content.point[4]==(wide and 202 or 0),style.." restores the matching layout")
    check(window.roster:IsShown()==wide and ui.settings.fields.hud.thumb:IsShown()==wide,style.." toggles navigation and switches")
    local hud=ui.hud
    local width=hud.width
    check(hud.symbol:IsShown() and not hud.label:IsShown() and not hud.rule:IsShown() and hud.pending:IsShown() and hud.count:GetText()=="0",
        style.." minimal HUD keeps the icon and missing report warning without the title or divider")
    check(hud.pending.point[4]==hud.count.point[4] and hud.pending.width<=hud.count.width and hud.pending.point[5]>=2,
        style.." coverage underline fits under the number without crossing the border")
    check(hud.height==24 and width<=64 and hud.alpha==.60,style.." minimal HUD is small and translucent at rest")
    hud.mouseOver=true;hud.scripts.OnEnter(hud);ui:Refresh()
    check(hud.alpha==1 and hud.width==width and hud.height==24 and ui.hover:IsShown()
        and ui.hover.title:GetText():find(networkName,1,true),style.." hover reveals the name at full opacity without resizing the button")
    check(hud.wash:IsShown()==(style=="modern") and not hud.live:IsShown() and ui.hover.art:IsShown()==(style=="modern")
        and ui.hover.count:IsShown()==(style=="modern"),style.." no fresh indicator when incomplete and no modern art in Classic")
    hud.mouseOver=false;hud.scripts.OnLeave(hud)
    check(hud.alpha==.60 and not ui.hover:IsShown(),style.." leaving the HUD returns it to idle")
    ns.db.label=string.rep("W",48);ui:Refresh()
    check(hud.width==width and hud.height==24,style.." long network names do not change the minimal HUD footprint")
    ns.db.label=networkName;ns.db.compactHUD=false;ui:Refresh()
    check(hud.label:IsShown() and hud.rule:IsShown()==wide and hud.symbol:IsShown()==wide,style.." restores the full HUD in place")
    check(ui.hud.label:GetText()==networkName and ui.hud.label.width>=ui.hud.label:GetUnboundedStringWidth(),style.." HUD displays full network name")
    check(12+ui.hud.label.width<=ui.hud.width-12-ui.hud.count.width-8,style.." name and count have a visible gap")
    check(ui.hud.width>202 and ui.hud.height==36,style.." full name uses a single line")
    ns.db.label="Bund";ui:Refresh()
    check(ui.hud.width==202 and ui.hud.height==36,style.." short names keep previous full HUD size")
    UIParent:SetWidth(280);ns.db.scale=2;ns.db.label=string.rep("W",48);ui:Refresh()
    check(ui.hud.width*ns.db.scale<=UIParent:GetWidth()-24,style.." long maximum-length name respects viewport")
    check(ui.hud.label:GetText()==string.rep("W",48) and ui.hud.label.nonSpaceWrap and ui.hud.height>=ui.hud.label.height+16,style.." narrow viewport wraps full name without clipping")
    check(12+ui.hud.label.width<=ui.hud.width-12-ui.hud.count.width-8,style.." narrow HUD retains counter separation")
    UIParent:SetWidth(1920);ns.db.scale=1
end
ns.db.style="modern";ns.db.label=networkName
local realWidthMethod=ui.hud.measure.GetUnboundedStringWidth
ui.hud.measure.GetUnboundedStringWidth=false
ui.hud.measure:SetWidth(1)
ui:Refresh()
check(ui.hud.label.width>=ui.hud.label:GetUnboundedStringWidth(),"fallback measures text without the preceding wrapped width")
ui.hud.measure.GetUnboundedStringWidth=realWidthMethod
ns.db.label=initialLabel;ui:Refresh()
check(ui.hud.count:GetText()=="0" and ui.hud.pending:IsShown(),"incomplete reports add a line instead of changing the full counter")
ui:ShowHover()
check(ui.hover.pending:IsShown() and ui.hover.coverage:IsShown() and ui.hover.coverage:GetText()==ns.L["Some guilds have not sent a recent update."]
    and ui.hover.footer.point[5]>=ui.hover.coverage.point[5]+15,"the HUD explains missing data without obscuring player actions")
check(ui.hover.subtitle:GetText():find("stories: "..ns.L["waiting"],1,true)
    and not ui.hover.subtitle:GetText():find("?",1,true),"the hover names guilds without recent reports")
ui.hover:Hide()
ui.window.rows[1].mouseOver=true
ui:Toggle()
check(ui.window.guildSummary:GetText():find(ns.L["waiting"],1,true),"unknown coverage visible")
check(ui.window.empty:IsShown() and ui.window.empty:GetText()==ns.L["No roster data yet. Connect to a GuildLoom user in each partner guild."],
    "opening above the pointer still loads a useful first-connection message")
ui.window.rows[1].mouseOver=false
ui:Toggle()
do
    local prior,passes=ns.Model.Summary,0
    ns.Model.Summary=function(...) passes=passes+1;return prior(...) end
    ns.db.hud=false;ui:Refresh()
    check(passes==0,"hidden HUD and closed roster do not scan members")
    ns.db.hud=true;ui:Refresh()
    check(passes==1,"showing the HUD computes current coverage")
    ns.Model.Summary=prior
end
ui:OpenSettings()
check(settingsOpened==7,"native settings opens category id")
ui.settings:Show()
check(ui.settings.fields.label:GetText()==ns.db.label and ui.settings.fields.displayNameOnly,"settings loads saved config")
check(ui.settings.fields.chatEmoji:GetChecked() and ui.window.emoji:IsShown(),"emoji enabled on first use")
assert(loadfile("tests/emoji-ui.lua"))(ns,check,object)
local roster={}
for i=1,31 do roster[i]={name=string.format("Player%02d",i),level=40,class="MAGE",zone="Westfall",status="ONLINE"} end
assert(ns.Model:Replace("stories",roster,"Reporter-ForeverPvE",currentTime,"local"))
local realSummary=ns.Model.Summary
ns.Model.Summary=function(self,...)
    local summary=realSummary(self,...);summary.online=32000;return summary
end
ui:Refresh()
check(ui.hud.count.width>=ui.hud.count:GetUnboundedStringWidth(),"wide online counter is measured independently")
check(12+ui.hud.label.width<=ui.hud.width-12-ui.hud.count.width-8,"large count does not overlap network name")
ns.db.compactHUD=true;ui:Refresh()
check(ui.hud.count:GetText():find("32000",1,true) and ui.hud.count.width>=ui.hud.count:GetUnboundedStringWidth()
    and ui.hud.symbol.point[4]+ui.hud.symbol.width<ui.hud.width+ui.hud.count.point[4]-ui.hud.count.width,
    "minimal HUD fits a five-digit count and warning without overlapping the icon")
ns.Model.Summary=realSummary;ui:Refresh()
local verified=addPeer("Player01","stories")
verified.version="1.3.8"
ui:Toggle()
check(ui.window:IsShown() and ui.maxOffset==19,"virtual roster bounds")
do
    local row,other=ui.window.rows[1],ui.window.rows[2]
    local badge=row.addonBadge
    check(badge:IsShown() and badge.texture:find("GuildLoom.tga",1,true)
        and row.name.point[4]+row.name.width<badge.point[4] and badge.point[4]+badge.width<row.level.point[4],
        "confirmed character logo has its own space between the name and level")
    check(not other.addonBadge:IsShown() and other.name.width==233,"ordinary guild roster names retain the full column")
    local hint={SetOwner=function(self) self.lines={} end,SetText=function() end,
        AddLine=function(self,line) self.lines[line]=true end,Show=function() end,Hide=function() end}
    GameTooltip=hint
    row.scripts.OnEnter(row)
    local version=string.format(ns.L["GuildLoom · Version %s"],verified.version)
    local unknown=ns.L["GuildLoom · Version unknown"]
    check(hint.lines[version],"remote tooltip uses the reported version")
    row.scripts.OnLeave(row)
    verified.version=nil
    ui:RefreshRows()
    row.scripts.OnEnter(row)
    check(badge:IsShown() and hint.lines[unknown] and not hint.lines[version],"older clients keep a badge without a guessed version")
    row.scripts.OnLeave(row)
    other.scripts.OnEnter(other)
    check(not hint.lines[unknown] and not hint.lines[version],"unconfirmed characters have no installation claim")
    other.scripts.OnLeave(other)
    GameTooltip=nil
end
ui.window.scripts.OnMouseWheel(ui.window,-100)
check(ui.offset==19 and ui.window.rows[12].item.name=="Player31-ForeverPvE","wheel clamps at final row")
check(not ui.window.rows[1].addonBadge:IsShown() and ui.window.rows[1].name.width==233,"scrolling clears the recycled badge and restores the name width")
ui.window.search:SetText("Player01")
check(ui.offset==0 and ui.window.rows[1].item.name=="Player01-ForeverPvE" and not ui.window.rows[2]:IsShown(),"search refreshes virtual rows")
check(ui.window.rows[1].addonBadge:IsShown(),"search restores the correct character badge")
ui.window.rows[1].scripts.OnClick(ui.window.rows[1])
check(whispered=="Player01-ForeverPvE","roster click uses native whisper")
ns.Access.online[verified.name:lower()]=nil
ui:RefreshRows()
check(not ui.window.rows[1].addonBadge:IsShown(),"losing confirmation removes the logo while the guild row remains")
ui.window.search:SetText("no such player")
check(ui.window.empty:IsShown() and ui.window.empty:GetText():find(ns.L["No players match. Check your filters and network connection."],1,true),"empty search state")
ui.window.search:SetText("")
do
    local prior,passes=ns.Model.RosterRows,0
    ns.Model.RosterRows=function(...) passes=passes+1;return prior(...) end
    ui:ShowHover()
    check(passes==1,"a fresh hover builds the roster only once")
    ns.Model.RosterRows=prior
end
check(ui.window.title:GetText()==networkName.."  ·  31 online" and
    (ns.db.style=="modern" and ui.hover.title:GetText()==networkName and ui.hover.count:GetText()=="31 online"
    or ns.db.style=="classic" and ui.hover.title:GetText()==ui.window.title:GetText()),
    "hover and roster share the full network name and current count")
check(#ui.hover.rows==14 and ui.hover.footer:GetText():find(string.format(ns.L["%d more · Scroll for more players · Right-click for actions"],17),1,true),"hover preview is bounded")
check(ui.hover.headers[2].point[4]==199 and ui.hover.rows[1].level.point[4]==185,"hover headers use explicit column anchors")
ui.hud.scripts.OnDragStart(ui.hud)
check(not ui.hud.started,"locked HUD does not drag")
do
    local hud, events = ui.hud,ui.hud.scripts
    local previous = ns.db.position
    settingsOpened=0
    check(not events.OnUpdate,"HUD editing and dimming use no polling")
    callbacks["EditMode.Enter"]()
    check(hud.editing and hud.alpha==1 and not ui.hover:IsShown(),"edit mode clears a prior hover and reveals the HUD")
    local hint={SetOwner=function(self,owner) self.owner=owner end,SetText=function(self,text) self.title=text end,
        AddLine=function(self,text) self.line=text end,Show=function(self) self.visible=true end,
        IsOwned=function(self,owner) return self.owner==owner end,Hide=function(self) self.visible=false end}
    GameTooltip=hint
    events.OnEnter(hud)
    events.OnClick(hud,"LeftButton");events.OnClick(hud,"RightButton")
    check(hint.visible and hint.line and hint.title=="GuildLoom" and not ui.hover:IsShown() and ui.window:IsShown() and settingsOpened==0,
        "only the move hint is interactive while editing")
    events.OnDragStart(hud)
    hud:SetPoint("TOPLEFT",UIParent,"TOPLEFT",55,-21)
    events.OnLeave(hud);ui:Refresh()
    check(hud.started and not hint.visible and hud.alpha==1 and hud.point[4]==55,"refresh while dragging keeps position and hides move hint")
    callbacks["EditMode.Exit"]()
    events.OnDragStop(hud)
    check(not hud.started and hud.point[2]==Minimap and ns.db.position==previous and ns.db.hudAnchor=="minimap",
        "exit before drop restores the original dock and ignores a late mouse release")
    GameTooltip=nil
    callbacks["EditMode.Enter"]()
    events.OnDragStart(hud);hud:SetPoint("BOTTOM",UIParent,"BOTTOM",101,20)
    events.OnDragStop(hud);callbacks["EditMode.Exit"]()
    check(ns.db.locked and ns.db.hudAnchor=="free" and not ui.settings.fields.hudDock:GetChecked()
        and ns.db.position.x==101 and ns.db.position.y==20 and hud.userPlaced==false,"edit mode saves a locked move without stale docking")
    assert(ns:Initialize());ui:Refresh()
    events.OnDragStart(hud)
    check(hud.point[2]==UIParent and hud.point[4]==101 and hud.point[5]==20 and not hud.started and hud.alpha==.60,
        "position survives reload, idle dimming and normal lock resume")
    unlock(true);events.OnDragStart(hud)
    check(hud.started and hud.alpha==1,"EllesmereUI unlock permits dragging")
    resume(false)
    check(not hud.started and not hud.editing and hud.alpha==.60,"EllesmereUI combat pause suspends movement")
    resume(true);events.OnDragStart(hud)
    hud:SetPoint("TOP",UIParent,"TOP",-13,-25);events.OnDragStop(hud)
    callbacks["EditMode.Enter"]();unlock(false,"exit")
    check(hud.editing and ns.db.position.x==-13 and ns.db.locked,"the two editors have independent lifetimes")
    callbacks["EditMode.Exit"]()
    check(not hud.editing and hud.strata=="MEDIUM" and hud.alpha==.60,"last editor restores normal HUD")
    ns.db.hud=false;ui:Refresh();callbacks["EditMode.Enter"]()
    check(not hud:IsShown(),"editing never exposes a disabled HUD")
    callbacks["EditMode.Exit"]()
    ns.db.hud=true;ui:Refresh()
    events.OnClick(hud,"RightButton")
    check(settingsOpened==7,"normal clicks return after editing")
    events.OnEnter(hud);hud:Hide();hud:Show()
    check(hud.alpha==.60 and not ui.hover:IsShown(),"hiding the UI while hovered restores idle opacity")
end
ns.db.locked=false
ui.hud.scripts.OnDragStart(ui.hud)
ui.hud:SetPoint("TOPLEFT",UIParent,"TOPLEFT",23,-44)
ui.hud.scripts.OnDragStop(ui.hud)
check(ns.db.position.x==23 and ns.db.position.y==-44,"HUD position persists after drag")
check(ns.db.hudAnchor=="free","dragging explicitly leaves minimap docking")
local save
for _,obj in ipairs(objects) do
    if obj.label and obj.label:GetText()==ns.L["Save"] then save=obj end
end
check(save~=nil,"settings save action exists")
ui.settings:Hide();ui.settings:Show()
do
    local panel,fields=ui.settings,ui.settings.fields
    local sound,preview=fields.officerSound,fields.officerPreview
    local calls,before=0,connects
    local function click(button) button.scripts.OnClick(button) end
    local function reopen() panel:Hide();panel:Show() end
    local minimal,fade=fields.compactHUD,fields.fadeHUD
    check(minimal:GetChecked() and fade:GetChecked(),"settings reflect both HUD defaults")
    fade:SetChecked(false);click(fade)
    check(ns.db.fadeHUD and ui.hud.alpha==.60,"unsaved opacity does not change the HUD")
    click(save);reopen()
    check(minimal:GetChecked() and not fade:GetChecked() and ui.hud.alpha==1 and not ui.hud.label:IsShown(),
        "minimal HUD can stay fully visible")
    minimal:SetChecked(false);click(save)
    assert(ns:Initialize());ui:Refresh();reopen()
    check(not minimal:GetChecked() and not fade:GetChecked() and ui.hud.label:IsShown() and ui.hud.alpha==1,
        "full HUD and disabled fading survive a saved profile reload")
    fade:SetChecked(true);click(save);reopen()
    check(ui.hud.label:IsShown() and ui.hud.alpha==.60 and connects==before and ns.db.hudAnchor=="free",
        "fading also works on the full HUD without reconnecting or moving it")
    minimal:SetChecked(true);click(save);reopen()
    local compact,label=fields.compactChat,fields.chatLabel
    check(compact:GetChecked() and label:GetText()=="" and panel.chatPreview:GetText()~="",
        "compact labels default to automatic in clients without a chat renderer")
    check(compact.point[5]==fields.chatEmoji.point[5] and compact.point[4]>fields.chatEmoji.point[4]+fields.chatEmoji.label.point[4]+fields.chatEmoji.label.width,
        "compact names and emoji have separate controls in the same row")
    local originalChannel=ns.db.channel
    label:SetText("Gärtner")
    compact:SetChecked(false);click(compact)
    check(panel.chatPreview:GetText():find(ns.L["Using WoW channel names"],1,true) and ns.db.compactChat and ns.db.chatLabel=="",
        "disabling the preview does not apply the changes")
    click(save);reopen()
    check(not compact:GetChecked() and label:GetText()=="Gärtner" and ns.db.chatLabel=="Gärtner" and ns.db.chatEmoji,
        "saved custom labels survive a disabled compact display and stay independent of emoji")
    compact:SetChecked(true);click(compact)
    label:SetText("bad|label");click(save)
    check(not ns.db.compactChat and ns.db.chatLabel=="Gärtner" and panel.error:GetText()~="",
        "invalid label keeps all saved appearance options")
    label:SetText("");click(save);reopen()
    check(compact:GetChecked() and label:GetText()=="" and ns.db.chatLabel=="" and ns.db.channel==originalChannel and connects==before,
        "clearing the label restores automatic mode without changing channels or reconnecting")
    ns.OfficerAlerts={Preview=function() calls=calls+1;return true end}
    check(sound:GetChecked() and calls==0,"officer alerts are enabled by default without automatic previews")
    local arrival,visuals=ns.HUDArrival,0
    ns.HUDArrival={Preview=function() visuals=visuals+1;return true end}
    check(fields.loginAnimations:GetChecked() and fields.animationPreview.label:GetText()==ns.L["Preview animation"],
        "login animations have a separate preview and default to on")
    fields.loginAnimations:SetChecked(false);click(save);reopen()
    click(fields.animationPreview)
    check(visuals==1 and calls==0 and not ns.db.loginAnimations and not fields.loginAnimations:GetChecked()
        and ns.db.officerSound and connects==before,"silent manual preview preserves the saved switch, sound and session")
    ns.HUDArrival=nil
    click(fields.animationPreview)
    check(panel.error:GetText()==ns.L["Show the HUD and exit Edit Mode to preview the animation."],"unavailable preview has an explanation")
    ns.HUDArrival=arrival
    fields.loginAnimations:SetChecked(true);click(save);reopen()
    check(sound.label:GetText()==ns.L["Play “Achtung!” on officer login"] and preview.label:GetText()==ns.L["Preview sound"],
        "officer sound controls identify the spoken cue and preview")
    check(sound.point[4]+sound.label.point[4]+sound.label.width<=preview.point[4]-8 and
        sound.point[5]-sound.height/2==preview.point[5]-preview.height/2,"alert checkbox and preview fit side by side")
    check(fields.chatEmoji.point[5]-fields.chatEmoji.height>preview.point[5],"emoji and officer controls occupy separate rows")
    check(-save.point[5]+save.height<=panel.height and panel.error.point[5]-panel.error.height>save.point[5],
        "preview messages and Save fit in the initial settings viewport")
    local welcome,options
    for _,obj in ipairs(objects) do
        if obj.parent==save.parent and obj.label then
            if obj.label:GetText()==ns.L["Welcome guide"] then welcome=obj end
            if obj.label:GetText()==ns.L["Network options"] then options=obj end
        end
    end
    check(welcome and options and -welcome.point[5]+welcome.height<save.parent.height and
        save.point[5]-save.height>welcome.point[5] and options.point[4]+options.width<welcome.point[4],
        "settings scroll area keeps the welcome guide and network options below Save")
    click(welcome)
    check(welcomeOpened,"welcome guide remains accessible")
    for _,style in ipairs({"classic","modern"}) do
        ns.db.style=style;ui:Refresh();reopen()
        check(preview.label.font==(style=="classic" and "Fonts\\FRIZQT__.TTF" or "Interface\\AddOns\\GuildLoom\\Media\\Outfit.ttf"),
            style.." alert preview uses the active font")
        local saved,priorCalls=ns.db.officerSound,calls
        sound:SetChecked(false);click(preview)
        check(calls==priorCalls+1 and not sound:GetChecked() and ns.db.officerSound==saved,
            style.." preview works without committing pending changes")
        check(panel.error:GetText()==ns.L["Playing “Achtung!”"],style.." preview confirms playback")
    end
    click(save);reopen()
    check(ns.db.officerSound==false and not sound:GetChecked() and fields.chatEmoji:GetChecked(),
        "muting officer alerts preserves chat emoji on reopen")
    local mutedCalls=calls
    click(preview)
    check(calls==mutedCalls+1 and not ns.db.officerSound,"manual preview works while muted and stays muted")
    local unavailable=ns.L["Sound unavailable. Check your sound effects and addon installation."]
    ns.OfficerAlerts.Preview=function() return nil,unavailable end
    click(preview)
    check(panel.error:GetText()==unavailable and panel.error.color[1]==1,"sound failure has visible recovery instructions")
    ns.OfficerAlerts=nil
    reopen();click(preview)
    check(panel.error:GetText()==unavailable and not sound:GetChecked(),"missing audio module fails safely without unmuting")
    fields.chatEmoji:SetChecked(false);click(save);reopen()
    check(not ns.db.officerSound and not fields.chatEmoji:GetChecked(),"changing emoji keeps officer alerts muted")
    sound:SetChecked(true);click(save);reopen()
    check(ns.db.officerSound and not ns.db.chatEmoji and ns.db.hud and ns.db.shareRoster and
        ns.db.hudAnchor=="free" and connects==before,"re-enabling alerts preserves other settings and does not reconnect")
    fields.chatEmoji:SetChecked(true);click(save)
end
local labelCaption,localHint=false,false
for _,obj in ipairs(objects) do
    if obj.kind=="FontString" and obj:GetText()==ns.L["Network name"] then labelCaption=true end
    if obj.kind=="FontString" and obj:GetText()==ns.L["Your invitation sets up guilds and channels. The network name and appearance apply only to you. Manage membership and keys under Access."] then localHint=true end
end
check(labelCaption and localHint,"network name field explains independent local display name")
local priorNetwork,priorChannel,priorGuilds=ns.db.network,ns.db.channel,table.concat(ns.db.guilds,";")
local priorRows=#ns.Model:Rows(nil,nil,currentTime)
local beforeRenameConnects=connects
ui.settings.fields.chatEmoji:SetChecked(false)
save.scripts.OnClick(save)
check(not ns.db.chatEmoji and not ui.window.emoji:IsShown() and connects==beforeRenameConnects,"disable emoji locally without reconnect")
ui.settings:Hide();ui.settings:Show()
check(not ui.settings.fields.chatEmoji:GetChecked(),"emoji setting preserved")
ui.settings.fields.chatEmoji:SetChecked(true)
ns.db.label="Bisheriger Name"
ui.settings.fields.label:SetText(networkName)
save.scripts.OnClick(save)
check(ns.db.label==networkName and ui.hud.label:GetText()==networkName,"network rename updates saved name and HUD")
check(connects==beforeRenameConnects and #ns.Model:Rows(nil,nil,currentTime)==priorRows,"local rename neither connects nor discards roster")
check(ns.db.network==priorNetwork and ns.db.channel==priorChannel and table.concat(ns.db.guilds,";")==priorGuilds,"local rename preserves network channel and guilds")
ui.settings.fields.label:SetText(string.rep("W",49))
save.scripts.OnClick(save)
check(ns.db.label==networkName and connects==beforeRenameConnects,"oversized display name rejected without connecting")
ui.settings.fields.label:SetText(networkName)
do
    local choices=ui.settings.themes
    local function pick(id) choices[id].scripts.OnClick(choices[id]) end
    check(ns.db.theme=="horizon" and choices.horizon.check:IsShown(),"existing Modern settings default to Horizon")
    local old=ns.Copy(ns.db)
    old.theme=nil
    check(ns:ValidateConfig(old).theme=="horizon","older settings without a theme load normally")
    old.theme="invalid"
    check(ns:ValidateConfig(old).theme=="horizon","unknown themes cannot invalidate network settings")
    local count=#objects
    for _,id in ipairs({"obsidian","ember","horizon"}) do
        local previous=ns.db.theme
        pick(id)
        check(ns.db.theme==previous and choices[id].check:IsShown() and not choices[previous].check:IsShown(),
            "selecting "..id.." previews the swatch without saving")
        save.scripts.OnClick(save)
        local p=ui.Widgets.theme()
        check(ns.db.theme==id and GuildLoomDB.theme==id and ns.db.style=="modern"
            and connects==beforeRenameConnects and #ns.Model:Rows(nil,nil,currentTime)==priorRows,
            id.." saves locally without reconnecting or clearing the roster")
        check(window.loomArt==art and art.palette==p and art.line.color[1]==p.accent[1]
            and art.sidebar.color[1]==p.tones.sidebar[1] and ui.hud.symbol.color[1]==p.accent[1]
            and ui.hud.pending.color[2]==p.gold[2]
            and window.roster.loomLine.color[1]==p.accent[1] and ui.settings.fields.hud.track.color[1]==p.tones.edge[1],
            id.." recolors existing window, navigation, HUD and switches")
        check(art.banner.color[2]==(p.banner and p.banner[2] or 1),id.." updates the banner tint")
        check(window.close.label.fontSize==19 and choices.classic.label.font=="Fonts\\FRIZQT__.TTF"
            and choices.obsidian.label.font==p.font,id.." keeps close and swatch fonts through a live switch")
        if id=="obsidian" then
            check(p.bg[1]<.05 and math.abs(p.bg[1]-p.bg[3])<.01 and p.tones.sidebar[1]<p.bg[1],
                "Obsidian keeps the background and rail near black")
        end
        ui.settings:Hide();ui.settings:Show()
        check(choices[id].check:IsShown() and ui.settings.pendingTheme==id,id.." selection survives reopening Settings")
    end
    check(#objects==count,"changing palettes reuses existing frames and textures")
    pick("classic")
end
ui.settings.fields.scale:SetText("1,25")
ui.settings.fields.hud:SetChecked(false)
ui.settings.fields.locked:SetChecked(true)
ui.settings.fields.shareRoster:SetChecked(false)
save.scripts.OnClick(save)
check(ns.db.style=="classic" and ns.db.scale==1.25 and not ns.db.shareRoster,"settings applies style scale and privacy options")
check(not ui.hud:IsShown() and not ui.hover:IsShown(),"HUD hide closes hover")
check(ui.window.backdrop.edgeFile=="Interface\\Tooltips\\UI-Tooltip-Border","classic theme uses native border")
check(ui.settings.fields.scale.caption:GetUnboundedStringWidth()<=ui.settings.fields.scale.caption.width
    and ui.settings.themes.obsidian.label.font~=ui.settings.themes.classic.label.font,
    "Classic fits the HUD scale caption and preserves the Modern swatch face")
check(connects==1,"valid settings connect once")
ui.settings.fields.scale:SetText("invalid scale")
save.scripts.OnClick(save)
check(connects==1 and ns.db.network==priorNetwork and ns.db.scale==1.25 and ui.settings.error:GetText()~="","invalid settings stay unapplied")
currentTime=281
ns.Model:Expire(currentTime)
check(ui.window.guildSummary:GetText():find(ns.L["Some guilds have not sent a recent update."],1,true) and not ui.window.rows[1]:IsShown(),"stale roster excluded with visible coverage warning")
-- The standalone fallback must also create and populate its settings panel.
local model=ns.Model
local savedGuilds=ns.Copy(ns.db.guilds)
ns.db.hud=true;ns.db.scale=1;ns.db.style="modern"
local function fixture(prefix,count)
    local rows={};for i=1,count do rows[i]={name=string.format("%s Player %02d",prefix,i),level=10+i,class=i%2==0 and "MAGE" or "WARRIOR",zone=i%3==0 and "Westfall" or "Durotar",status="ONLINE"} end;return rows
end
local function populate(a,b)
    if ui.hover then ui.hover:Hide() end
    model:Reset();assert(model:Replace("stories",fixture("S",a),"Reporter",currentTime,"local"))
    assert(model:Replace("ZDF Fernsehgarten",fixture("Z",b),"Partner",currentTime,"remote"));ui:Refresh()
end
local function shownGuilds()
    local counts={};for _,row in ipairs(ui.hover.rows) do if row:IsShown() then counts[row.item.guild]=(counts[row.item.guild] or 0)+1 end end;return counts
end
local function click(b,mouse) assert(b and b.scripts.OnClick);b.scripts.OnClick(b,mouse) end
local function findButton(parent,caption)
    for _,obj in ipairs(objects) do if obj.parent==parent and obj.label and obj.label:GetText()==caption then return obj end end
    error("Button not found: "..caption)
end
do
    ui.settings:Hide();ui.settings:Show()
    click(findButton(save.parent,ns.L["Reset HUD"]))
    check(ns.db.hudAnchor=="minimap" and ui.settings.fields.hudDock:GetChecked() and
        ui.settings.fields.scale:GetText()=="1.00" and ui.settings.fields.hud:GetChecked(),"reset synchronizes unsaved HUD controls")
    click(save)
    check(ns.db.hudAnchor=="minimap" and ns.db.hud and ns.db.scale==1,"save after reset cannot restore the old HUD position")
    ui.settings:Hide()
end
for _,style in ipairs({"modern","classic"}) do
    ns.db.style=style
    populate(3,0);ui:ShowHover()
    local width=ui.hud.width
    check(not ui.hud.pending:IsShown() and ui.hover.subtitle:GetText():find("ZDF Fernsehgarten: 0",1,true),
        style.." a fresh zero-player report is distinct from a missing report")
    assert(model:Replace("ZDF Fernsehgarten",{},"Partner",currentTime-model.TTL,"remote"));ui:Refresh()
    check(ui.hud.width==width and ui.hud.count:GetText()=="3" and ui.hud.pending:IsShown()
        and ui.hover.pending:IsShown() and ui.hover.subtitle:GetText():find("ZDF Fernsehgarten: "..ns.L["waiting"],1,true),
        style.." losing an empty report changes only coverage, not the player count or HUD width")
    populate(20,20);ui:ShowHover();local counts=shownGuilds()
    check(not ui.hud.pending:IsShown() and ui.hud.count:GetText()=="40",style.." complete reports clear the HUD warning")
    check(ui.hud.live:IsShown()==(style=="modern"),style.." complete coverage enables the modern live dot")
    check(not ui.hover.coverage:IsShown() and not ui.hover.pending:IsShown(),style.." complete reports remove the extra explanation")
    UIParent:SetSize(480,380);ui.hud.scripts.OnEvent(ui.hud,"DISPLAY_SIZE_CHANGED")
    for _,frame in ipairs({ui.window,ui.hover}) do
        check(frame.width*frame.scale<=456.01 and frame.height*frame.scale<=356.01,style.." visible window fits after resizing")
    end
    UIParent:SetSize(1920,1080);ui.hud.scripts.OnEvent(ui.hud,"UI_SCALE_CHANGED")
    check(ui.window.scale==1 and ui.hover.scale==1,style.." original size restored on a large display")
    for _,button in ipairs({ui.window.classFilter,ui.window.zoneFilter,ui.window.favoriteFilter,
        ui.window.altFilter,findButton(ui.window,ns.L["Reset filters"])}) do
        check(button.label:GetUnboundedStringWidth()<=button.label.width,style.." complete filter caption "..button.label:GetText())
    end
    check(counts.stories==7 and counts["ZDF Fernsehgarten"]==7,style.." hover gives both full guilds seven slots")
    ui.hover:Hide();populate(2,20);ui:ShowHover();counts=shownGuilds()
    check(counts.stories==2 and counts["ZDF Fernsehgarten"]==12,style.." spare hover slots go to remaining guild")
    populate(20,20);assert(model:SetFavorite("S Player 20",true));ui.hover:Hide();ui:ShowHover()
    check(ui.hover.rows[1].item.name=="S Player 20-ForeverPvE" and ui.hover.rows[3].item.name=="S Player 03-ForeverPvE",style.." favorite precedes same-zone players within guild")
    check(ui.hover.rows[1].star:IsShown()==(style=="modern") and not ui.hover.rows[3].star:IsShown(),
        style.." star artwork follows the favorite only in the modern roster")
    if style=="modern" then check(ui.hover.rows[1].name:GetText():find("ForeverPvE",1,true)==nil and ui.hover.rows[1].guild:GetText()=="S","modern hover uses short guild tag and hides own realm") end
    local oldName=ui.hover.rows[1].playerName
    ui.hover.rows[1].mouseOver=true
    assert(model:Replace("stories",fixture("Replacement",1),"Reporter",currentTime,"local"))
    check(ui.hover.rows[1].playerName==oldName and ui.hover.rows[1].item.obsolete,style.." refresh never retargets a visible hover slot")
    click(ui.hover.rows[1],"LeftButton");check(whispered==oldName,style.." hover action retains full captured character")
    ui.hover.rows[1].mouseOver=false
end
ns.db.style="modern";populate(20,0);ui:ShowHover()
assert(model:Replace("ZDF Fernsehgarten",fixture("Z",20),"Partner",currentTime,"remote"))
check(shownGuilds().stories==7 and shownGuilds()["ZDF Fernsehgarten"]==7,"newly arriving partner gains fair hover slots when pointer is outside list")
populate(20,20);ui.hover:Hide();ui:ShowHover()
ui.hover.scripts.OnMouseWheel(ui.hover,-100)
check(ui.hoverOffset==26 and shownGuilds().stories==7,"hover wheel reaches remaining balanced rows")
local target=ui.hover.rows[1].playerName
click(ui.hover.rows[1],"RightButton");check(ui.playerMenu.target==target,"right-click menu captures full identity")
assert(model:Replace("stories",fixture("Changed",3),"Reporter",currentTime,"local"))
click(ui.playerMenu.actions[1]);check(whispered==target,"open menu action keeps target across incoming roster change")
local invitationDraft,guildInvites,partyInvites=nil,0,{}
ChatFrameUtil.OpenChat=function(text) invitationDraft=text end
C_GuildInfo={Invite=function() guildInvites=guildInvites+1 end}
C_PartyInfo={InviteUnit=function(full) partyInvites[#partyInvites+1]=full end}
InviteUnit=function(full) partyInvites[#partyInvites+1]=full end
ui:OpenPlayerMenu(target,ui.hud);click(ui.playerMenu.actions[2])
check(#partyInvites==1 and partyInvites[1]==target and not invitationDraft and guildInvites==0,"one click directly invites the captured character without a draft")
C_PartyInfo.InviteUnit=function() error("blocked") end
check(not ns:InviteToParty(target) and #partyInvites==1,"a rejected invitation never triggers a second API call")
C_PartyInfo=nil
check(ns:InviteToParty(target) and partyInvites[2]==target,"older clients can invite directly")
InCombatLockdown=function() return true end
check(not ns:InviteToParty(target) and #partyInvites==2 and not invitationDraft,"combat protection never queues or opens a draft")
InCombatLockdown=nil;InviteUnit=nil
ui:OpenPlayerMenu(target,ui.hud);local previousFavorite=model:IsFavorite(target);click(ui.playerMenu.actions[3])
check(model:IsFavorite(target)~=previousFavorite,"favorite menu action persists local preference")
ui:OpenPlayerMenu(target,ui.hud);click(ui.playerMenu.actions[4]);ui.personalEditor.edit:SetText("Privat: kann tanken")
click(findButton(ui.personalEditor,ns.L["Save"]));check(model:Note(target)=="Privat: kann tanken","note editor stores actual local annotation")
ui:OpenPlayerMenu(target,ui.hud);click(ui.playerMenu.actions[5]);ui.personalEditor.edit:SetText("Lokaler Main-OtherRealm")
click(findButton(ui.personalEditor,ns.L["Save"]));check(model:Main(target)=="Lokaler Main-OtherRealm","main editor preserves full cross-realm identity")
check(not model:SetMain("Lokaler Main-OtherRealm",target),"cyclic main mapping is rejected")
local network=ns.db.network;ns.db.network="another-network"
check(model:Note(target)=="" and not model:IsFavorite(target),"private annotations are isolated by network network")
ns.db.network=network
check(model:Note(target)=="Privat: kann tanken","private annotations survive returning to original scope")
UnitFactionGroup=function() return "Alliance" end
check(model:Note(target)=="" and model:Main(target)==target,"personal annotations do not cross faction scope")
UnitFactionGroup=function() return "Horde" end
local previousRealm=GetNormalizedRealmName
GetNormalizedRealmName=function() return "AnotherRealm" end
check(model:Note(target)=="","personal annotations do not cross realm scope")
GetNormalizedRealmName=previousRealm
check(not model:SetNote(target,string.rep("x",257)) and model:Note(target)=="Privat: kann tanken","invalid note cannot overwrite prior personal annotation")
check(model:DisplayName("First Surname-ForeverPvE")=="First Surname" and model:DisplayName("First Surname-OtherRealm")=="First Surname-OtherRealm","short display preserves surnames and foreign realm")
-- Additional roster filtering and navigation checks follow.
populate(20,20)
check(model.snapshots.stories.rows[1].note==nil and model.snapshots.stories.rows[1].favorite==nil,"personal data never enters shared snapshot rows")
assert(model:SetNote("S Player 04","Privater Suchbegriff"));assert(model:SetMain("S Player 02","S Player 01"))
ui.window.search:SetText("Suchbegriff")
check(ui.window.rows[1].item.name=="S Player 04-ForeverPvE" and not ui.window.rows[2]:IsShown(),"roster search includes private notes")
click(ui.window.filter)
do
    local prior,passes=model.RosterRows,0
    model.RosterRows=function(...) passes=passes+1;return prior(...) end
    click(findButton(ui.window,ns.L["Reset filters"]))
    check(ui.filterIndex==0 and ui.window.filter.label:GetText()==ns.L["All guilds"] and ui.maxOffset==28,
        "reset clears the guild filter as well as search and level fields")
    check(passes==1,"reset batches multiple edit callbacks into one roster refresh")
    model.RosterRows=prior
end
click(findButton(ui.window,ns.L["Reset filters"]))
for _=1,14 do if ui.classToken=="MAGE" then break end;click(ui.window.classFilter) end
click(ui.window.zoneFilter);ui.window.minLevel:SetText("15");ui.window.maxLevel:SetText("18")
local filtered=0
for _,row in ipairs(ui.window.rows) do if row:IsShown() then filtered=filtered+1;check(row.item.class=="MAGE" and row.item.zone=="Westfall" and row.item.level>=15 and row.item.level<=18,"class level zone filters combine") end end
check(filtered>0,"combined roster filters leave expected matching players")
ui.window.minLevel:SetText("40");check(ui.window.empty:IsShown() and ui.window.empty:GetText():find(ns.L["Check the level range. Use 1–255 and keep the minimum at or below the maximum."],1,true),"inverted level range gives clear feedback")
click(findButton(ui.window,ns.L["Reset filters"]));click(ui.window.favoriteFilter)
for _,row in ipairs(ui.window.rows) do if row:IsShown() then check(model:IsFavorite(row.item.name),"favorites filter includes only personal favorites") end end
click(findButton(ui.window,ns.L["Reset filters"]));click(ui.window.headers.level);check(ui.window.rows[1].item.level==11,"level column sorts ascending")
click(ui.window.headers.level);check(ui.window.rows[1].item.level==30,"repeated column click reverses sorting")
click(ui.window.altFilter);check(#model:RosterRows({collapseAlts=true},currentTime)==39,"local main/twink mapping collapses only requested display")
click(findButton(ui.window,ns.L["Reset filters"]))
local hovered=ui.window.rows[1];hovered.mouseOver=true;local fixedName=hovered.item.name
assert(model:Replace("stories",fixture("AAA",1),"Reporter",currentTime,"local"))
check(hovered.item.name==fixedName and ui.pendingRosterRefresh,"roster row under pointer remains stable during refresh")
hovered.mouseOver=false;hovered.scripts.OnLeave(hovered);check(not ui.pendingRosterRefresh,"deferred roster refresh applies after leaving row")
if ui.hover then ui.hover:Hide() end
ns.db.guilds={};for i=1,17 do ns.db.guilds[i]=string.format("Guild %02d",i) end
model:Reset();for i,guild in ipairs(ns.db.guilds) do assert(model:Replace(guild,fixture("G"..i,1),"Reporter",currentTime,"remote")) end
ui:ShowHover();local seen={};for guild in pairs(shownGuilds()) do seen[guild]=true end
ui.hover.scripts.OnMouseWheel(ui.hover,-100);for guild in pairs(shownGuilds()) do seen[guild]=true end
local total=0;for _ in pairs(seen) do total=total+1 end
check(total==17,"more than fourteen active guilds are all reachable by hover scrolling")
local tags={};for _,guild in ipairs(ns.db.guilds) do local tag=model:GuildTag(guild);check(not tags[tag],"generic guild tags stay distinct");tags[tag]=true end
ui.hover:Hide();ns.db.guilds=savedGuilds;model:Reset()
do
    ui:ShowHover()
    check(ui.hover.footer:GetText()==ns.L["Data sharing is off. Enable it in Settings to see other guilds in the roster."] and
        ui.hover.footer:GetStringHeight()<=ui.hover.footer.height,"empty hover explains disabled sharing in the available space")
    ui:EditPersonal("Player01","note");ui.window.search:SetText("previous network")
    ui.settings:Show();ui.settings.fields.contacts:SetText("Previous Contact-Test")
    ns.db.network="new-network";ui:Refresh()
    check(not ui.hover:IsShown() and not ui.personalEditor:IsShown() and ui.window.search:GetText()=="" and
        ui.settings.fields.contacts:GetText()=="","network switch discards hover targets, personal editors, filters and stale contact drafts")
    ui.settings:Hide();ns.db.network=network;ui:Refresh()
end
local optionOpens=0;ns.NetworkUI={Toggle=function() optionOpens=optionOpens+1 end}
click(findButton(ui.window,ns.L["Network options"]))
local settingsOptions
for _,obj in ipairs(objects) do if obj.label and obj.label:GetText()==ns.L["Network options"] and obj.parent~=ui.window then settingsOptions=obj end end
click(settingsOptions);check(optionOpens==2,"network options reachable from roster and settings")
ns.NetworkUI=nil
Settings=nil
EventRegistry,EditModeManagerFrame=nil,nil
EllesmereUI={RegisterUnlockModeListener=function() error("unavailable optional integration") end}
ns.UI=nil
assert(loadfile("GuildLoom/UI.lua"))("GuildLoom",ns)
ns.UI:Create(); ns.UI:OpenSettings()
check(ns.UI.hud:IsShown() and not ns.UI.hud.editing,"missing editor APIs and an unavailable listener do not break startup")
check(ns.UI.settingsFallback:IsShown() and ns.UI.settings.fields.label:GetText()==ns.db.label,"standalone settings fallback")
UIParent:SetSize(720,550);ns.UI.hud.scripts.OnEvent(ns.UI.hud,"DISPLAY_SIZE_CHANGED")
check(ns.UI.settingsFallback.height*ns.UI.settingsFallback.scale<=526.01,"fallback settings keep Save reachable on small screens")
UIParent:SetSize(1920,1080);ns.UI.hud.scripts.OnEvent(ns.UI.hud,"DISPLAY_SIZE_CHANGED")
assert(loadfile("tests/network-ui.lua"))(ns,check)
for _,key in ipairs(globals) do _G[key]=original[key] end

-- A permissive SetText(value) mock silently discards extra Lua results.
-- Forever's native tooltip takes either plain text or a complete color.
do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local player=login("Mira North","stories",nil,nil,true,nil,"Horde",nil,{region=3,pvp=true})
    local client=player.ns
    local tooltip={}
    function tooltip:SetOwner(owner,anchor)
        assert(anchor=="ANCHOR_RIGHT")
        self.owner,self.lines,self.visible,self.title=owner,{},false,nil
    end
    function tooltip:SetText(...)
        assert(select("#",...)==1 and type((...))=="string","GameTooltip:SetText expected one plain title without partial RGB")
        self.title=(...)
    end
    function tooltip:AddLine(...)
        local n=select("#",...)
        local text,r,g,b,wrap=...
        assert(type(text)=="string" and type(r)=="number" and type(g)=="number" and type(b)=="number"
            and (n==4 or n==5 and type(wrap)=="boolean"),"expected AddLine(text, r, g, b[, wrap])")
        self.lines[#self.lines+1]={text=text,wrap=wrap}
    end
    function tooltip:Show() self.visible=true end
    function tooltip:Hide() self.visible=false end
    player.e.GameTooltip=tooltip
    client.AccessUI:Close()
    assert(client.Access:Create(client.db.label,client.db.guilds,client.Crypto.SHA256("offline tooltip fixture")))
    world:Advance(5)
    assert(client.Model:SetNote(player.full,"Tank |cffff0000ready|r"))
    local roster=client.UI
    roster:OpenSettings()
    local settings=roster.settings
    local preview,fields=settings.chatPreview,settings.fields
    local function previewHas(label,style)
        local color=client.ChatStyle:Color("all",style or settings.pendingStyle)
        return preview:GetText():find("|cff"..color.."[1. "..label.."]|r",1,true)
    end
    check(fields.chatLabel.maxLetters==16 and fields.chatLabel.container:IsShown() and not fields.channel,
        "local chat label replaces the hidden channel address in settings")
    check(previewHas("G‘schichten") and not preview:GetText():find(client.db.channel,1,true),
        "automatic preview shows the local label and keeps the channel address private")
    fields.label:SetText("Garden")
    check(previewHas("Garden"),"network name edits refresh automatic labels")
    fields.chatLabel:SetText("Blue")
    fields.label:SetText("Raid")
    check(previewHas("Blue") and client.db.chatLabel=="","programmatic SetText previews a label without overwriting the saved value")
    local frame=player.e.DEFAULT_CHAT_FRAME
    player.e.EllesmereUI={_ModuleNS={EllesmereUIChat={_chatWins={[frame]={smf={}}}}}}
    player.e._ECHAT_DB={profile={chat={abbreviateChannels=true}}}
    player.e.ChatTypeInfo={GUILD={r=.2,g=.6,b=1}}
    fields.chatLabel:SetText("Green")
    check(preview:GetText():find("|cff3399ff[Green]|r",1,true) and preview:GetText():find("|cff3399ff: ",1,true),
        "Ellesmere preview shows label and message in configured guild RGB without the number")
    player.e._ECHAT_DB.profile.chat.abbreviateChannels=false
    fields.chatLabel:SetText("Blue")
    check(previewHas("Blue"),"preview keeps the number when Ellesmere shortening is disabled")
    player.click(settings.themes.classic)
    check(settings.pendingStyle=="classic" and previewHas("Blue","classic")
        and client.db.style=="modern","chat preview follows the pending style without changing the saved theme")
    fields.chatLabel:SetText("")
    check(previewHas("Raid"),"clearing the draft label previews the current network name")
    local rank=client.Copy(client.Ranks:For(player.full))
    rank.name,rank.icon,rank.color="Storm lead","star","40ccee"
    local tag="|cff40cceeStorm lead|r"
    assert(client.Ranks:Save(rank.id,rank))
    check(not fields.showChatRanks:GetChecked() and not client.db.showChatRanks,"chat rank visibility is opt-in")
    fields.showChatRanks:SetChecked(true);player.click(fields.showChatRanks)
    check(client.db.showChatRanks and preview:GetText():find(tag,1,true),"enabling rank tags updates preview and saved settings")
    roster.settingsFallback:Hide()
    assert(client.Access:SetProfile("Miri",player.full))
    roster:OpenProfile()
    check(roster.profile.rank:GetText():find(tag,1,true) and roster.profile.preview:GetText():find(tag,1,true),
        "the profile lists the current network rank and previews the selected chat style")
    roster.profile:Hide()
    roster:OpenSettings()
    check(fields.showChatRanks:GetChecked(),"chat rank visibility survives reopening settings")
    fields.showChatRanks:SetChecked(false);player.click(fields.showChatRanks)
    roster.settingsFallback:Hide()
    roster:Toggle()
    for _,style in ipairs({"modern","classic"}) do
        client.db.style=style
        roster:Refresh()
        check(roster.window.rows[1].addonBadge:IsShown(),style.." own character has a badge without peers")
        local member=roster.window.rows[1]
        check(member.rankIcon:IsShown() and member.rank:GetText()==rank.name
            and member.rank.point[4]+member.rank.width<member.zone.point[4],style.." rank icon and label fit beside the zone")
        roster.hud.scripts.OnEnter(roster.hud)
        for _,row in ipairs({roster.window.rows[1],roster.hover.rows[1]}) do
            assert(row:IsShown() and row.item.name=="Mira North")
            row.scripts.OnEnter(row)
            check(tooltip.visible and tooltip.owner==row and tooltip.title==player.full,
                style.." roster and HUD tooltips preserve the full regional name")
            check(tooltip.lines[2].text==string.format(client.L["GuildLoom · Version %s"],client.VERSION),
                style.." roster and HUD tooltips show the local version for the current character")
            check(tooltip.lines[3].text==string.format(client.L["Network rank · %s"],tag),
                style.." roster and HUD tooltips show the colored network rank")
            local escaped,displayName,main=false,false,false
            for _,line in ipairs(tooltip.lines) do
                if line.wrap and line.text:find("Tank ||cffff0000ready||r",1,true) then escaped=true end
                if line.text==string.format(client.L["Display name · %s"],"Miri") then displayName=true end
                if line.text==string.format(client.L["Chosen main · %s"],player.full) then main=true end
            end
            check(displayName and main,style.." player tooltips include both public profile fields")
            check(tooltip.lines[1].text=="stories" and escaped,style.." tooltip shows guild and escaped local note")
            row.scripts.OnLeave(row)
            check(not tooltip.visible,style.." leaving a player row hides the tooltip")
        end
    end
    check(select("#",client:SafeText("Mira North"))==1 and select("#",client:SafeText("|c\n|r"))==1
        and client:SafeText("|c\n|r")=="||c ||r","sanitized text is exactly one result with or without substitutions")
    client.AccessUI:Open()
    local member=client.AccessUI.panels.members.rows[1]
    member.scripts.OnEnter(member)
    check(tooltip.visible and tooltip.owner==member and tooltip.title==player.full and #tooltip.lines==3,
        "access member hover uses the same single title and three detail lines")
    member.scripts.OnLeave(member)
    client.AccessUI:Close()
    client.NetworkUI:Open("stats")
    local stats=client.NetworkUI.rows[1]
    stats.scripts.OnEnter(stats)
    check(tooltip.visible and tooltip.owner==stats and tooltip.title:find(stats.item[1],1,true),
        "network statistics hover passes a single sanitized title")
    stats.scripts.OnLeave(stats)
    player:logout()
end
print("UI behavior: "..checks.." checks passed (mock; real-client rendering still required)")
