local _,ns=...
local L,C,W=ns.L,ns.Community,ns.UI.Widgets
local unpack=unpack or table.unpack
local P={}
ns.EventPicker=P

-- A pull instant and a lead in minutes form one draft. Only Apply writes
-- back to the event form. The calendar deliberately uses UTC throughout.
local DAY=86400.0
local months={L["January"],L["February"],L["March"],L["April"],L["May"],L["June"],
    L["July"],L["August"],L["September"],L["October"],L["November"],L["December"]}
local weekdays={L["Mon"],L["Tue"],L["Wed"],L["Thu"],L["Fri"],L["Sat"],L["Sun"]}
local function now() return GetServerTime and GetServerTime() or 0 end
local function dayStart(stamp) return stamp-stamp%DAY end
local function canEdit()
    local s=ns.SuiteUI
    return s.window and s.window:IsShown() and s.tab=="events" and s:AllowedTab("events")
end
local function dateParts(stamp)
    local date=C.FormatUTC(stamp)
    return tonumber(date:sub(1,4)),tonumber(date:sub(6,7))
end
local function adjacentMonth(y,m,delta)
    local index=m-1+delta
    return y+math.floor(index/12),index%12+1
end
local function enable(b,allowed)
    b:SetEnabled(allowed)
    if b.SetAlpha then b:SetAlpha(not allowed and ns.db.style=="classic" and .42 or 1) end
end
local function mark(button,selected,today)
    W.skin(button,selected and "primary" or "button",today)
    -- Classic buttons share the same background in all states. A separate
    -- underline keeps the selection visible after the pointer moves away.
    local underline=ns.db.style=="classic" and (selected or today)
    if underline and not button.indicator then
        local line=button:CreateTexture(nil,"ARTWORK")
        line:SetPoint("BOTTOM",0,5)
        line:SetColorTexture(unpack(W.theme().accent))
        button.indicator=line
    end
    if button.indicator then
        button.indicator:SetSize(selected and 20 or 5,2)
        button.indicator:SetShown(underline or false)
    end
end

local function drawMonth(year,month)
    local today=dayStart(now())
    local firstText=string.format("%04d-%02d-",year,month)
    local first=C.ParseUTC(firstText.."01 00:00")
    if not first then return end
    local n=C.DaysInMonth(year,month)
    P.year,P.month=year,month
    P.monthTitle:SetText(months[month].." "..year)
    enable(P.previous,first>today)
    enable(P.next,year<2099 or month<12)
    -- 1970-01-01 was a Thursday. Week columns begin on Monday.
    local offset=(first/DAY+3)%7
    local selected=dayStart(P.stamp)
    for i,b in ipairs(P.days) do
        local day=i-offset
        if day<1 or day>n then
            b.date,b.stamp=nil,nil
            b:Hide()
        else
            local stamp=first+(day-1)*DAY
            b.date,b.stamp=firstText..string.format("%02d",day),stamp
            b.label:SetText(string.format("%d",day))
            enable(b,stamp>=today)
            mark(b,stamp==selected,stamp==today)
            b:Show()
        end
    end
end

local function showTime(clock,stamp)
    local value=C.FormatUTC(stamp)
    clock.date:SetText(value:sub(1,10))
    clock.hour:SetText(value:sub(12,13))
    clock.minute:SetText(value:sub(15,16))
end
local function update()
    showTime(P.invite,P.stamp-P.lead*60)
    showTime(P.pull,P.stamp)
    P.leadText:SetText(L["Time before pull"].."  ·  "..string.format("%d min",P.lead))
    for n,b in pairs(P.presets) do mark(b,n==P.lead) end
    enable(P.invite.hourUp,P.lead>60)
    enable(P.invite.hourDown,P.lead<=1380)
    enable(P.invite.minuteUp,P.lead>5)
    enable(P.invite.minuteDown,P.lead<=1435)
    enable(P.apply,P.stamp>now())
    P.warning:SetShown(not P.apply:IsEnabled())
end
local function setPull(stamp,adjustingTime)
    if stamp<dayStart(now()) or stamp>=4102444800.0 then return end
    local redraw=not adjustingTime or dayStart(stamp)~=dayStart(P.stamp)
    P.stamp=stamp
    if redraw then drawMonth(dateParts(stamp)) end
    update()
end
local function chooseDay(button)
    if button.stamp then setPull(button.stamp+P.stamp%DAY) end
end
local function adjust(clock,minutes)
    if clock==P.pull then
        setPull(P.stamp+minutes*60,true)
    else
        local lead=P.lead-minutes
        if lead<1 or lead>1440 then return end
        P.lead=lead
        update()
    end
end

function P:Close()
    if self.dialog then self.dialog:Hide() end
    self.callback,self.network,self.stamp,self.lead,self.year,self.month=nil,nil,nil,nil,nil,nil
end
local function cancel() P:Close() end
local function apply()
    if not P.callback or not canEdit() or P.network~=ns.db.network then cancel();return end
    if P.stamp<=now() then update();return end
    local callback,stamp,lead=P.callback,P.stamp,P.lead
    P:Close()
    callback(C.FormatUTC(stamp),lead)
end

local function build(owner)
    local dialog=CreateFrame("Button",nil,owner)
    P.dialog=dialog
    dialog:Hide()
    dialog:SetAllPoints(owner)
    dialog:SetFrameStrata("DIALOG")
    dialog:EnableMouse(true)
    dialog:SetScript("OnClick",cancel)
    dialog:EnableMouseWheel(true)
    dialog:SetScript("OnMouseWheel",function() end)
    local shade=dialog:CreateTexture(nil,"BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0,0,0,.62)
    if dialog.SetPropagateKeyboardInput then
        dialog:SetScript("OnKeyDown",function(self,key)
            if InCombatLockdown and InCombatLockdown() then return end
            self:SetPropagateKeyboardInput(key~="ESCAPE")
            if key=="ESCAPE" then cancel() end
        end)
    end
    local f=W.surface("Frame",nil,dialog)
    P.panel=f
    f:EnableMouse(true)
    f:SetPoint("CENTER")
    f:SetSize(722,408)
    local function card(x)
        local frame=W.surface("Frame",nil,f)
        frame:SetPoint("TOPLEFT",x,-56)
        frame:SetSize(336,286)
        return frame
    end
    local cal,times=card(18),card(368)
    P.buttons,P.labels={},{}
    local function label(parent,text,x,y,w,size,tone,align)
        local t=parent:CreateFontString(nil,"OVERLAY")
        t:SetFont(size>=15 and W.theme().heading or W.theme().font,size,"")
        t:SetPoint("TOPLEFT",x,-y);t:SetWidth(w);t:SetJustifyH(align or "CENTER")
        t:SetWordWrap(false)
        t:SetText(text)
        P.labels[#P.labels+1]={text=t,size=size,tone=tone or "text"}
        return t
    end
    local function button(parent,text,x,y,w,h,callback,role)
        local b=W.button(parent,text,w,x,-y,callback)
        b:SetHeight(h)
        P.buttons[b]=role or "button"
        return b
    end
    P.icon=W.icon(f,"events",21,"TOPLEFT",18,-18,W.theme().gold)
    label(f,L["Event schedule"].."  ·  UTC",48,17,570,19,"text","LEFT")
    P.close=button(f,"×",676,14,28,28,cancel,"close")
    P.monthTitle=label(cal,"",15,19,161,15,"text","LEFT")
    P.today=button(cal,L["Today"],180,12,72,28,function() setPull(dayStart(now())+P.stamp%DAY) end)
    P.previous=button(cal,"<",260,12,28,28,function() drawMonth(adjacentMonth(P.year,P.month,-1)) end)
    P.next=button(cal,">",293,12,28,28,function() drawMonth(adjacentMonth(P.year,P.month,1)) end)
    for i,name in ipairs(weekdays) do label(cal,name,13+(i-1)*45,52,40,11,"muted") end
    P.days={}
    for i=1,42 do
        P.days[i]=button(cal,"",13+(i-1)%7*45,74+math.floor((i-1)/7)*33,40,29,chooseDay)
    end
    local function clock(title,x)
        local t={}
        label(times,title,x,18,142,15,"accent")
        t.date=label(times,"",x,42,142,12,"muted")
        local function stepper(id,offset,step)
            local left=x+offset
            local amount=step==60 and 1 or step
            local up=button(times,"+"..amount,left,66,60,24,function() adjust(t,step) end)
            local down=button(times,"-"..amount,left,134,60,24,function() adjust(t,-step) end)
            local face=CreateFrame("Frame",nil,times)
            face:SetPoint("TOPLEFT",left,-90)
            face:SetSize(60,44)
            local function wheel(_,delta) adjust(t,delta*(step==5 and 1 or 60)) end
            for _,control in ipairs({up,face,down}) do
                control:EnableMouseWheel(true)
                control:SetScript("OnMouseWheel",wheel)
            end
            t[id.."Up"],t[id.."Down"]=up,down
            t[id]=label(face,"",0,6,60,26)
        end
        stepper("hour",2,60)
        stepper("minute",80,5)
        label(times,":",x+62,96,18,24,"muted")
        return t
    end
    P.invite=clock(L["Invite time"],16)
    P.pull=clock(L["Pull time"],178)
    label(times,L["Scroll over the minutes for 1-minute steps."],10,170,316,11,"muted")
    P.leadText=label(times,"",18,210,302,13,"text","LEFT")
    P.presets={}
    for i,n in ipairs({15,30,45,60}) do
        P.presets[n]=button(times,n.." min",17+(i-1)*77,236,71,30,function() P.lead=n;update() end)
    end
    P.warning=label(f,L["Choose a future pull time."],18,367,390,13,"gold","LEFT")
    P.cancel=button(f,L["Cancel"],428,358,120,32,cancel)
    P.apply=button(f,L["Use schedule"],558,358,146,32,apply,"primary")
    function P:Restyle()
        local theme=W.theme()
        W.skin(f,"window");W.skin(cal,"card");W.skin(times,"card")
        if self.icon then self.icon:SetVertexColor(unpack(theme.gold)) end
        for b,role in pairs(self.buttons) do W.skin(b,role) end
        for _,info in ipairs(self.labels) do
            info.text:SetFont(info.size>=15 and theme.heading or theme.font,info.size,"")
            info.text:SetTextColor(unpack(theme[info.tone]))
        end
    end
end

function P:Open(pullUTC,lead,callback)
    if not canEdit() or type(callback)~="function" then return end
    ns.UI:DismissPopups()
    local owner=ns.SuiteUI.window
    if not self.dialog then build(owner) end
    owner.search:ClearFocus()
    for _,field in ipairs(ns.SuiteUI.controls) do field.edit:ClearFocus() end
    self.network,self.callback=ns.db.network,callback
    self.lead=type(lead)=="number" and lead>=1 and lead<=1440 and lead%1==0 and lead or C.DEFAULT_INVITE_MINUTES
    self:Restyle()
    local stamp=C.ParseUTC(pullUTC)
    if not stamp or stamp<dayStart(now()) then
        local minimum=math.max(self.lead,C.DEFAULT_INVITE_MINUTES)
        stamp=math.ceil((now()+minimum*60)/1800)*1800.0
    end
    setPull(stamp)
    if self.dialog.SetPropagateKeyboardInput then
        local capture=not (InCombatLockdown and InCombatLockdown())
        if self.dialog.EnableKeyboard then self.dialog:EnableKeyboard(capture) end
        if capture then self.dialog:SetPropagateKeyboardInput(true) end
    end
    W.showDialog(self.dialog,owner)
end
