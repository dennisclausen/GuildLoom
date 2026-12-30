-- UI behavior under a deliberately small frame model. This checks Lua callbacks,
-- layout data and configuration flow, not rendering or the real client API.
local checks = 0
local unpack = unpack or table.unpack
local function check(value, label) checks=checks+1; assert(value, label) end
local globals = { "CreateFrame", "UIParent", "Minimap", "UISpecialFrames", "Settings", "C_Timer",
    "ChatFrameUtil", "ChatFrame_SendTell", "ChatFrame_OpenChat", "GameTooltip", "RAID_CLASS_COLORS",
    "GuildLoomDB", "GetTime", "GetNormalizedRealmName" }
local original = {}
for _, key in ipairs(globals) do original[key] = _G[key] end
local objects, Methods = {}, {}
local function object(kind, parent)
    local value = setmetatable({ kind=kind, parent=parent, scripts={}, shown=true, scale=1, value=0, width=0, height=0 }, {__index=Methods})
    objects[#objects+1] = value
    return value
end
function Methods:GetObjectType() return self.kind end
function Methods:SetFont(path,size) assert(type(path)=="string" and size>0,"font"); self.font,self.fontSize=path,size end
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
function Methods:SetMovable(value) self.movable=value end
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
GuildLoomDB=nil
local settingsOpened, whispered, connects, chats=0,nil,0,0
Settings={
    RegisterCanvasLayoutCategory=function(panel,name) return {GetID=function() return 7 end,panel=panel,name=name} end,
    RegisterAddOnCategory=function(category) check(category.name=="GuildLoom","native settings category") end,
    OpenToCategory=function(id) settingsOpened=id end,
}
ChatFrameUtil={SendTell=function(name) whispered=name end}
local ns={}
assert(loadfile("GuildLoom/Core.lua"))("GuildLoom",ns)
assert(loadfile("GuildLoom/Model.lua"))("GuildLoom",ns)
assert(ns:Initialize())
ns.Transport={Status=function() return "Verbund bereit" end,
    Connect=function() connects=connects+1 end,
    OpenChat=function() chats=chats+1 end,
    Reconfigure=function(self) self:Connect() end,RequestRefresh=function() end}
local previewCalls, previewFailure = 0, nil
ns.OfficerAlerts={Preview=function()
    previewCalls=previewCalls+1
    if previewFailure then return nil,previewFailure end
    return true
end}
assert(loadfile("GuildLoom/UI.lua"))("GuildLoom",ns)
ns.UI:Create()
local ui=ns.UI
check(ui.hud:IsShown() and not ui.window:IsShown(),"default HUD visible and roster closed")
Minimap=object("Frame",UIParent)
ui:Refresh()
check(ui.hud.point[2]==Minimap and ui.hud.point[1]=="BOTTOMRIGHT","HUD docks next to the native minimap")
check(ui.hud.backdrop.edgeSize==1/ui.hud:GetEffectiveScale(),"modern border is one physical pixel")
local initialLabel=ns.db.label
local allianceName="G‘schichten aus dem Fernsehgarten"
for _,style in ipairs({"modern","classic"}) do
    ns.db.style=style;ns.db.label=allianceName;ui:Refresh()
    check(ui.hud.label:GetText()==allianceName and ui.hud.label.width>=ui.hud.label:GetUnboundedStringWidth(),style.." HUD displays full alliance name")
    check(12+ui.hud.label.width<=ui.hud.width-12-ui.hud.count.width-8,style.." name and count have a visible gap")
    check(ui.hud.width>202 and ui.hud.height==36,style.." full name uses compact one-line HUD")
    ns.db.label="Bund";ui:Refresh()
    check(ui.hud.width==202 and ui.hud.height==36,style.." short names keep previous compact size")
    UIParent:SetWidth(280);ns.db.scale=2;ns.db.label=string.rep("W",48);ui:Refresh()
    check(ui.hud.width*ns.db.scale<=UIParent:GetWidth()-24,style.." long maximum-length name respects viewport")
    check(ui.hud.label:GetText()==string.rep("W",48) and ui.hud.label.nonSpaceWrap and ui.hud.height>=ui.hud.label.height+16,style.." narrow viewport wraps full name without clipping")
    check(12+ui.hud.label.width<=ui.hud.width-12-ui.hud.count.width-8,style.." narrow HUD retains counter separation")
    UIParent:SetWidth(1920);ns.db.scale=1
end
ns.db.style="modern";ns.db.label=allianceName
local realWidthMethod=ui.hud.measure.GetUnboundedStringWidth
ui.hud.measure.GetUnboundedStringWidth=false
ui.hud.measure:SetWidth(1)
ui:Refresh()
check(ui.hud.label.width>=ui.hud.label:GetUnboundedStringWidth(),"fallback measures text without the preceding wrapped width")
ui.hud.measure.GetUnboundedStringWidth=realWidthMethod
ns.db.label=initialLabel;ui:Refresh()
check(ui.window.guildSummary:GetText():find("?",1,true),"unknown coverage visible")
ui:OpenSettings()
check(settingsOpened==7,"native settings opens category id")
ui.settings:Show()
check(ui.settings.fields.network:GetText()=="stories-zdf","settings loads saved config")
check(ui.settings.fields.officerSound:GetChecked(),"spoken officer-login hint is enabled by default")
for _,style in ipairs({"modern","classic"}) do
    ns.db.style=style;ui:Refresh();ui.settings:Hide();ui.settings:Show()
    local sound,preview=ui.settings.fields.officerSound,ui.settings.fields.officerPreview
    check(sound.label:GetText()=="„Achtung!“ bei Offiziers-Login" and preview.label:GetText()=="Anhören",style.." speech controls have clear captions")
    check(preview.label.font==(style=="classic" and "Fonts\\FRIZQT__.TTF" or "Fonts\\ARIALN.TTF"),style.." preview follows selected theme")
    check(sound.point[4]+sound.label.point[4]+sound.label.width<=preview.point[4]-8,style.." checkbox caption does not overlap preview")
    check(sound.point[5]-sound.height/2==preview.point[5]-preview.height/2,style.." preview aligns with checkbox center")
    sound:SetChecked(false)
    local calls,beforeSetting=previewCalls,ns.db.officerSound
    preview.scripts.OnClick(preview)
    check(previewCalls==calls+1 and not sound:GetChecked() and ns.db.officerSound==beforeSetting,style.." manual preview works with unchecked option without saving it")
    check(ui.settings.error:GetText()=="„Achtung!“ wird abgespielt.",style.." preview confirms playback request")
end
ns.db.style="modern";ui:Refresh();ui.settings:Hide();ui.settings:Show()
previewFailure="Kein Sprachton verfügbar."
ui.settings.fields.officerPreview.scripts.OnClick(ui.settings.fields.officerPreview)
check(ui.settings.error:GetText()==previewFailure and ui.settings.error.color[1]==1,"failed preview shows module error")
previewFailure=nil
local alerts=ns.OfficerAlerts;ns.OfficerAlerts=nil
ui.settings.fields.officerPreview.scripts.OnClick(ui.settings.fields.officerPreview)
check(ui.settings.error:GetText():find("noch nicht verfügbar",1,true),"missing alert module gives an explanatory message")
ns.OfficerAlerts=alerts
local roster={}
for i=1,31 do roster[i]={name=string.format("Player%02d",i),level=40,class="MAGE",zone="Westfall",status="ONLINE"} end
assert(ns.Model:Replace("stories",roster,"Reporter-ForeverPvE",currentTime,"local"))
local realSummary=ns.Model.Summary
ns.Model.Summary=function(self,...)
    local summary=realSummary(self,...);summary.online=32000;return summary
end
ui:Refresh()
check(ui.hud.count.width>=ui.hud.count:GetUnboundedStringWidth(),"wide online counter is measured independently")
check(12+ui.hud.label.width<=ui.hud.width-12-ui.hud.count.width-8,"large count does not overlap alliance name")
ns.Model.Summary=realSummary;ui:Refresh()
ui:Toggle()
check(ui.window:IsShown() and ui.maxOffset==19,"virtual roster bounds")
ui.window.scripts.OnMouseWheel(ui.window,-100)
check(ui.offset==19 and ui.window.rows[12].item.name=="Player31-ForeverPvE","wheel clamps at final row")
ui.window.search:SetText("Player01")
check(ui.offset==0 and ui.window.rows[1].item.name=="Player01-ForeverPvE" and not ui.window.rows[2]:IsShown(),"search refreshes virtual rows")
ui.window.rows[1].scripts.OnClick(ui.window.rows[1])
check(whispered=="Player01-ForeverPvE","roster click uses native whisper")
ui.window.search:SetText("no such player")
check(ui.window.empty:IsShown() and ui.window.empty:GetText():find("Keine",1,true),"empty search state")
ui.window.search:SetText("")
ui:ShowHover()
check(ui.window.title:GetText()==allianceName.."  ·  31 online" and ui.hover.title:GetText()==ui.window.title:GetText(),
    "hover and roster share the full alliance name and current count")
check(#ui.hover.rows==14 and ui.hover.footer:GetText():find("17 weitere",1,true),"hover preview is bounded")
check(ui.hover.headers[2].point[4]==199 and ui.hover.rows[1].level.point[4]==185,"hover headers use explicit column anchors")
ui.hud.scripts.OnDragStart(ui.hud)
check(not ui.hud.started,"locked HUD does not drag")
ns.db.locked=false
ui.hud.scripts.OnDragStart(ui.hud)
ui.hud:SetPoint("TOPLEFT",UIParent,"TOPLEFT",23,-44)
ui.hud.scripts.OnDragStop(ui.hud)
check(ns.db.position.x==23 and ns.db.position.y==-44,"HUD position persists after drag")
check(ns.db.hudAnchor=="free","dragging explicitly leaves minimap docking")
local save
for _,obj in ipairs(objects) do
    if obj.label and obj.label:GetText()=="Speichern" then save=obj end
end
check(save~=nil,"settings save action exists")
check(ui.settings.content.height>ui.settings.height and -save.point[5]+save.height<ui.settings.content.height,"settings scroll content contains new sound row and footer with margin")
ui.settings:Hide();ui.settings:Show()
local soundConnects=connects
ui.settings.fields.officerSound:SetChecked(false)
save.scripts.OnClick(save)
ui.settings:Hide();ui.settings:Show()
check(ns.db.officerSound==false and not ui.settings.fields.officerSound:GetChecked(),"disabled spoken hint persists when settings reopen")
local disabledCalls=previewCalls
ui.settings.fields.officerPreview.scripts.OnClick(ui.settings.fields.officerPreview)
check(previewCalls==disabledCalls+1 and ns.db.officerSound==false,"manual preview works while persisted sound option is disabled")
ui.settings.fields.officerSound:SetChecked(true)
save.scripts.OnClick(save)
check(ns.db.officerSound==true and connects==soundConnects,"re-enabling sound is saved locally without reconnect")
local labelCaption,localHint=false,false
for _,obj in ipairs(objects) do
    if obj.kind=="FontString" and obj:GetText()=="Name der Gildenallianz" then labelCaption=true end
    if obj.kind=="FontString" and obj:GetText():find("lokaler Anzeigename",1,true) and obj:GetText():find("unabhängig",1,true) then localHint=true end
end
check(labelCaption and localHint,"alliance name field explains independent local display name")
local priorNetwork,priorChannel,priorGuilds=ns.db.network,ns.db.channel,table.concat(ns.db.guilds,";")
local priorRows=#ns.Model:Rows(nil,nil,currentTime)
local beforeRenameConnects=connects
ns.db.label="Bisheriger Name"
ui.settings.fields.label:SetText(allianceName)
save.scripts.OnClick(save)
check(ns.db.label==allianceName and ui.hud.label:GetText()==allianceName,"alliance rename updates saved name and HUD")
check(connects==beforeRenameConnects and #ns.Model:Rows(nil,nil,currentTime)==priorRows,"local rename neither connects nor discards roster")
check(ns.db.network==priorNetwork and ns.db.channel==priorChannel and table.concat(ns.db.guilds,";")==priorGuilds,"local rename preserves network channel and guilds")
ui.settings.fields.label:SetText(string.rep("W",49))
save.scripts.OnClick(save)
check(ns.db.label==allianceName and connects==beforeRenameConnects,"oversized display name rejected without connecting")
ui.settings.fields.label:SetText(allianceName)
ui.settings.fields.style.scripts.OnClick(ui.settings.fields.style)
ui.settings.fields.scale:SetText("1,25")
ui.settings.fields.hud:SetChecked(false)
ui.settings.fields.locked:SetChecked(true)
ui.settings.fields.shareRoster:SetChecked(false)
save.scripts.OnClick(save)
check(ns.db.style=="classic" and ns.db.scale==1.25 and not ns.db.shareRoster,"settings applies style scale and privacy options")
check(not ui.hud:IsShown() and not ui.hover:IsShown(),"HUD hide closes hover")
check(ui.window.backdrop.edgeFile=="Interface\\Tooltips\\UI-Tooltip-Border","classic theme uses native border")
check(connects==1,"valid settings connect once")
ui.settings.fields.network:SetText("invalid network")
save.scripts.OnClick(save)
check(connects==1 and ns.db.network=="stories-zdf" and ui.settings.error:GetText()~="","invalid settings stay unapplied")
currentTime=281
ns.Model:Expire(currentTime)
check(ui.window.guildSummary:GetText():find("unvollständig",1,true) and not ui.window.rows[1]:IsShown(),"stale roster excluded with visible coverage warning")
-- The standalone fallback must also create and populate its settings panel.
Settings=nil
ns.UI=nil
assert(loadfile("GuildLoom/UI.lua"))("GuildLoom",ns)
ns.UI:Create(); ns.UI:OpenSettings()
check(ns.UI.settingsFallback:IsShown() and ns.UI.settings.fields.label:GetText()==ns.db.label,"standalone settings fallback")
for _,key in ipairs(globals) do _G[key]=original[key] end
print("UI behavior: "..checks.." checks passed (mock; real-client rendering still required)")
