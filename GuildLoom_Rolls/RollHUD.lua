-- Presentation only. The model owns all choices, confirmations and expiry.
local _,private=...
local ns,R=private.ns,private.R
if not R or not ns.UI or not ns.UI.Widgets then return end
local L,W=ns.L,ns.UI.Widgets
local unpack=unpack or table.unpack
local WIDTH,HEADER,STEP,MAX=386,34,81,3
local choices={"need","greed","de","pass"}
local glyphs={need="dice",greed="coins",de="disenchant",pass="close"}
local outcomes={passed=L["All passed"],cancelled=L["Cancelled"],expired=L["Expired"]}
local urgent={1,.40,.30,1}
local fallback={[0]={.66,.66,.66},[1]={1,1,1},[2]={.12,1,0},[3]={.22,.60,1},[4]={.78,.42,1},[5]={1,.55,.12}}
local function quality(d)
    local c=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality]
    if c and c.r then return c.r,c.g,c.b end
    return unpack(fallback[d.quality] or W.theme().text)
end
local function safe(value) return ns:SafeText(value) end
local function done(d) return d.winner or d.reason end
local function settled(d,now)
    return done(d) or d.master or not d.rollID or not d.ends or d.ends<=now
end
local function result(d)
    if d.winner then
        local vote=d.votes and d.votes[d.winner:lower()]
        local value=vote and vote.roll
        return string.format(L["Won by %s"],safe(d.winner))..(value and (" · "..value) or "")
    end
    return outcomes[d.reason] or (d.master and L["Master loot"] or L["Waiting for result"])
end
local function unanswered(d,now)
    return not done(d) and not d.master and not d.picked and d.rollID and d.ends and d.ends>now
        and (not d.pending or d.pending<=now)
end
local function allowed(d,choice)
    return choice=="pass" or (choice=="need" and d.canNeed) or (choice=="greed" and d.canGreed)
        or (choice=="de" and d.canDE)
end
local function bar(parent,layer,x,y,width,height)
    local t=parent:CreateTexture(nil,layer)
    t:SetPoint("TOPLEFT",x,-y);t:SetSize(width,height)
    return t
end
local function text(parent,x,y,w,size)
    return W.text(parent,size,"TOPLEFT",x,-y,w)
end
local function style(t,value,color,size,heading)
    t:SetText(value)
    t:SetFont(heading and W.theme().heading or W.theme().font,size,"")
    t:SetTextColor(unpack(color))
end

-- Keep the target under the pointer stable even if a more urgent roll arrives.
-- Never consume a different tooltip that a different addon has since opened.
local hover
local function leave(owner)
    if not hover or (owner and hover~=owner) then return end
    local old=hover
    hover=nil
    if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(old)) then GameTooltip:Hide() end
end
local function tips(owner)
    local tip=GameTooltip
    if not tip or not R:Active() then return end
    local row=owner.row
    local d=row and row.drop
    if row and not d then return end
    tip:SetOwner(owner,"ANCHOR_RIGHT")
    if not row then
        tip:SetText(owner.hint)
        tip:AddLine(L["Drag the header to move. Scroll to see more drops."],.8,.82,.86,true)
    else
        local linked=owner==row.item and type(d.link)=="string" and d.link:find("item:%d+") and tip.SetHyperlink
            and pcall(tip.SetHyperlink,tip,d.link)
        if not linked then tip:SetText(safe(d.item)) end
        if d.bop and not linked then tip:AddLine(L["Binds when picked up"],1,.76,.35) end
        if d.source then tip:AddLine(safe(d.source),.78,.8,.85,true) end
        if d.insight then
            for _,line in ipairs(d.insight.lines or {}) do tip:AddLine(safe(line),.82,.88,.95,true) end
        end
        if owner.choice then
            local action=R:ChoiceLabel(owner.choice)
            if not allowed(d,owner.choice) then action=action.." · "..L["Cannot roll"] end
            tip:AddLine(action,1,.8,.38)
        end
        if d.picked then tip:AddLine(L["Your choice"].." · "..R:ChoiceLabel(d.picked),.48,.95,.72) end
        if done(d) or d.master then tip:AddLine(result(d),1,.8,.38) end
        local groups={}
        for _,vote in pairs(d.votes or {}) do
            local key=vote.choice or "unknown"
            local list=groups[key] or {}
            groups[key]=list
            list[#list+1]=safe(vote.name)..(vote.roll and (" ("..vote.roll..")") or "")
        end
        for _,key in ipairs({"need","greed","de","pass","master","unknown"}) do
            local list=groups[key]
            if list then
                table.sort(list)
                tip:AddLine(R:ChoiceLabel(key).." · "..#list,1,.81,.41)
                tip:AddLine(table.concat(list,", "),.92,.93,.95,true)
            end
        end
    end
    tip:Show()
end
local function tooltip(owner,row)
    owner.row=row
    local function enter(self) hover=self;tips(self) end
    if owner.HookScript then
        owner:HookScript("OnEnter",enter);owner:HookScript("OnLeave",leave);owner:HookScript("OnHide",leave)
    else
        owner:SetScript("OnEnter",enter);owner:SetScript("OnLeave",leave)
    end
end

local function position(f)
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local scale=math.min(math.max(.8,math.min(1.2,tonumber(R.db.scale) or 1)),(w-12)/WIDTH,(h-12)/(HEADER+STEP*MAX+3))
    scale=math.max(.1,scale)
    if f.scaleHUD~=scale then f:SetScale(scale);f.scaleHUD=scale end
    w,h=w/scale,h/scale
    local pos=type(R.db.position)=="table" and R.db.position or {}
    local x,y=(tonumber(pos.x) or .65)*w,(tonumber(pos.y) or .22)*h
    -- Reserve room for all rows, even when only one item is visible.
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",math.max(0,math.min(x,w-WIDTH-6)),
        -math.max(0,math.min(y,h-HEADER-STEP*MAX-6)))
end
local function stop(f)
    if not f.dragging then return end
    f:StopMovingOrSizing();f.dragging=nil
    if R:Active() and f:GetLeft() and f:GetTop() then
        R.db.position={x=f:GetLeft()*f.scaleHUD/UIParent:GetWidth(),y=1-f:GetTop()*f.scaleHUD/UIParent:GetHeight()}
        position(f)
    end
end
function R:ResetHUD()
    if not self:Active() then return end
    if self.hud then stop(self.hud) end
    self.db.position=nil
    self:DrawHUD()
end
local function scroll(_,delta)
    local f=R.hud
    if not R:Active() or not f:IsVisible() then return end
    local first=math.min(f.limit,math.max(1,f.first+(delta>0 and -1 or 1)))
    if first==f.first then return end
    leave()
    f.first,f.force=first,true
    R:DrawHUD()
end
local function control(f,index,glyph,hint,fn)
    local b=W.button(f,"",25,WIDTH-6-index*28,-5,function()
        if R:Active() then fn() end
    end)
    b:SetHeight(24)
    b.hint=hint
    b.symbol=W.icon(b,glyph,15,"CENTER",0,0)
    tooltip(b)
    return b
end
local function click(b)
    local row=b.row
    local d=row.drop
    local down=b.down
    b.down=nil
    if not R:Active() or not b:IsVisible() or not b:IsEnabled() or not d or (down and down~=d)
        or not unanswered(d,GetTime()) or not allowed(d,b.choice) then return end
    -- R:Choose also revalidates the live roll ID, including after a /reload.
    local ok,err=R:Choose(d,b.choice)
    if not ok then ns:Print(err or L["Action unavailable."]) end
    R:DrawHUD()
end
local function rowFrame(f,i)
    local r=W.surface("Frame",nil,f)
    r:SetPoint("TOPLEFT",6,-HEADER-(i-1)*STEP);r:SetSize(WIDTH-12,STEP-4)
    r:EnableMouse(true);tooltip(r,r)
    r.item=CreateFrame("Button",nil,r)
    r.item:SetPoint("TOPLEFT",9,-9);r.item:SetSize(40,40)
    r.edge=bar(r.item,"BACKGROUND",0,0,40,40)
    r.texture=bar(r.item,"ARTWORK",1,1,38,38)
    if r.texture.SetTexCoord then r.texture:SetTexCoord(.07,.93,.07,.93) end
    r.amount=text(r.item,1,22,36,13);r.amount:SetJustifyH("RIGHT")
    if r.amount.SetShadowOffset then r.amount:SetShadowOffset(1,-1);r.amount:SetShadowColor(0,0,0,1) end
    tooltip(r.item,r)
    r.tag=text(r,4,53,50,11);r.tag:SetJustifyH("CENTER")
    r.title=text(r,58,6,249,14)
    r.time=text(r,311,7,53,13);r.time:SetJustifyH("RIGHT")
    r.context=text(r,58,24,306,11)
    r.track=bar(r,"BACKGROUND",58,40,306,2)
    r.fill=bar(r,"ARTWORK",58,40,306,2)
    r.spark=W.icon(r,"glow",16,"LEFT",0,0)
    r.spark:ClearAllPoints()
    r.spark:SetPoint("CENTER",r.fill,"RIGHT",0,0)
    r.spark:SetSize(22,10)
    r.tip=bar(r,"OVERLAY",0,0,2,4)
    r.tip:ClearAllPoints()
    r.tip:SetPoint("CENTER",r.fill,"RIGHT",-1,0)
    r.tip:SetColorTexture(1,1,1,.95)
    r.result=text(r,58,48,306,13)
    r.mark=W.icon(r,"crown",13,"TOPLEFT",58,-39)
    r.buttons={}
    for _,choice in ipairs(choices) do
        local b=W.button(r,"",98,58,-46,click)
        b.choice=choice
        b.choiceIcon=W.icon(b,glyphs[choice],13,"LEFT",6,0)
        b:SetScript("OnMouseDown",function(self) self.down=self.row.drop end)
        b:SetHeight(25)
        tooltip(b,r)
        r.buttons[choice]=b
    end
    return r
end
local function build()
    local f=W.surface("Frame","GuildLoomRollHUD",UIParent)
    f:Hide();f:SetSize(WIDTH,HEADER+STEP+3)
    f:SetFrameStrata("HIGH");f:SetClampedToScreen(true)
    f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function()
        if R:Active() and not R.db.locked then f:StartMoving();f.dragging=true end
    end)
    f:SetScript("OnDragStop",stop)
    f:SetScript("OnHide",function()
        if R.RestoreRollFrames then R:RestoreRollFrames() end
        stop(f);leave()
    end)
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",scroll)
    f.wash=W.icon(f,"wash",32,"TOPLEFT",1,-1)
    f.wash:SetSize(118,32);f.wash:SetAlpha(.12)
    f.symbol=W.icon(f,"ledger",17,"TOPLEFT",11,-8)
    f.title=text(f,35,8,131,13)
    f.count=text(f,162,9,68,12);f.count:SetJustifyH("RIGHT")
    f.prev=control(f,5,"up",L["Previous"],function() scroll(f,1) end)
    f.next=control(f,4,"down",L["Next"],function() scroll(f,-1) end)
    f.lock=control(f,3,"access",L["Lock position"],function()
        R.db.locked=not R.db.locked;R:DrawHUD()
    end)
    f.reset=control(f,2,"refresh",L["Reset position"],function() R:ResetHUD() end)
    f.report=control(f,1,"stats",L["Roll history"],function() R:Open() end)
    f.rows={}
    for i=1,MAX do f.rows[i]=rowFrame(f,i) end
    f.first=1
    return f
end
local function clock(r,now,p)
    local d=r.drop
    if not d or done(d) or not d.ends or d.master then
        r.time:SetText("");r.fill:Hide();r.spark:Hide();r.tip:Hide()
        return
    end
    local remaining=math.max(0,d.ends-now)
    local total=math.max(1,d.ends-(d.started or now))
    local low=unanswered(d,now) and remaining<=(tonumber(R.db.warning) or 10)
    r.time:SetText(string.format("%d:%02d",math.floor(math.ceil(remaining)/60),math.ceil(remaining)%60))
    r.time:SetTextColor(unpack(low and urgent or p.text))
    r.fill:SetWidth(math.max(1,306*math.min(1,remaining/total)))
    r.fill:SetColorTexture(unpack(low and urgent or p.accent))
    r.fill:SetAlpha(low and (.68+.32*math.sin(7*now)) or 1)
    r.fill:SetShown(remaining>0)
    local shine=p.tones~=nil and remaining>0
    r.tip:SetShown(shine);r.spark:SetShown(shine)
    if shine then
        r.spark:SetVertexColor(unpack(low and urgent or p.accent))
        r.spark:SetAlpha(low and .95 or .65)
    end
end
local function place(obj,anchor,x,y)
    obj:ClearAllPoints();obj:SetPoint(anchor,x,y)
end
local function styleChoice(b,p,width,name,n,selected)
    local modern=p.tones~=nil
    b.label:SetText(name..(modern and not n and "" or "  "..(n or 0)))
    W.skin(b,modern and "rollChoice" or b.choice=="need" and "primary" or "button",selected)
    -- Keep the name and vote count legible even with four actions and a wide fallback font.
    local space=width-6
    local label=b.label
    local length=modern and label.GetUnboundedStringWidth and label:GetUnboundedStringWidth() or space
    local showIcon=modern and length+17<=space
    b.choiceIcon:SetShown(showIcon)
    if showIcon then place(b.choiceIcon,"LEFT",math.floor((width-length-17)/2),0) end
    place(label,"CENTER",showIcon and 8 or 0,0)
    label:SetWidth(space-(showIcon and 17 or 0))
    if not modern and selected then
        label:SetTextColor(unpack(p.accent));b:SetBackdropBorderColor(unpack(p.accent))
    end
end
local function row(r,d,p,now)
    r.drop=d
    r:SetShown(d~=nil)
    if not d then return end
    local modern=p.tones~=nil
    W.skin(r,modern and "rollCard" or "card")
    local compact=r.step<STEP
    place(r.item,"TOPLEFT",9,compact and -6 or -9)
    place(r.tag,"TOPLEFT",4,compact and -47 or -53)
    r.edge:SetColorTexture(quality(d))
    r.texture:SetTexture(d.icon or 134400)
    style(r.amount,(d.amount or 1)>1 and tostring(d.amount) or "",p.text,13,true)
    style(r.title,safe(d.item),p.text,14,true)
    r.title:SetTextColor(quality(d))
    r.time:SetFont(p.heading,13,"")
    local insight=d.insight or {}
    style(r.tag,insight.bis and "BiS" or d.bop and "BoP" or "",insight.bis and p.gold or p.muted,11,true)
    local info=insight.summary or d.source or ""
    if d.master and info==L["Master loot"] then info=d.source or d.instance or "" end
    if insight.label and insight.label~="" then info=insight.label..(info~="" and " · "..info or "") end
    style(r.context,safe(info),insight.bis and p.gold or p.muted,11)
    r.track:SetColorTexture(unpack(p.border))
    clock(r,now,p)
    local stats={}
    for _,vote in pairs(d.votes or {}) do
        local key=vote.choice or "unknown"
        stats[key]=(stats[key] or 0)+1
    end
    local finished=settled(d,now)
    r.pending=d.pending and d.pending>now and d.pending or nil
    r.track:SetShown(not modern or not finished)
    r.result:SetShown(not not finished)
    r.mark:SetShown(modern and not not (d.winner or d.master))
    if finished then
        local mark=r.mark:IsShown()
        local y=compact and -39 or -48
        if mark then
            W.glyph(r.mark,d.winner and "crown" or "gem",d.winner and p.gold or p.muted)
            place(r.mark,"TOPLEFT",58,y)
        end
        place(r.result,"TOPLEFT",mark and 76 or 58,y)
        r.result:SetWidth(mark and 288 or 306)
        style(r.result,result(d),d.winner and p.gold or p.muted,modern and 12 or 13,true)
    end
    local offset,width=58,d.canDE and 73 or 99
    for _,choice in ipairs(choices) do
        local b=r.buttons[choice]
        local visible=not finished and (choice~="de" or d.canDE)
        b:SetShown(not not visible)
        if visible then
            b:ClearAllPoints();b:SetPoint("TOPLEFT",offset,-46);b:SetWidth(width)
            offset=offset+width+4
            local selected=d.picked==choice
            local name=choice=="de" and "DE" or R:ChoiceLabel(choice)
            b:SetEnabled(not r.pending and not d.picked and not not allowed(d,choice))
            styleChoice(b,p,width,name,stats[choice],selected)
        end
    end
end

local function pinned(f)
    return not f.force and f:IsShown() and (f.dragging or f:IsMouseOver() or (hover and hover.row))
end
function R:HideHUD()
    local f=self.hud
    if not f then return end
    f:Hide()
    f.first,f.force,f.pending,f.drops,f.warned=1,nil,nil,nil,nil
    for _,r in ipairs(f.rows) do
        r.drop,r.slot=nil,nil
        for _,b in pairs(r.buttons) do b.down=nil end
    end
end
function R:DrawHUD()
    if not self:Active() then self:HideHUD();return end
    local drops=self:VisibleDrops()
    if #drops==0 then self:HideHUD();return end
    local f=self.hud or build()
    self.hud=f
    local p,now=W.theme(),GetTime()
    local visible=math.min(MAX,#drops)
    -- Never conceal a real drop behind the preview. A mouse press on a
    -- sample button still cannot submit for a different object on release.
    local fixed=pinned(f) and not (f.drops and f.drops[1].demo and not drops[1].demo)
    f.limit=math.max(1,#drops-MAX+1)
    f.first=math.min(f.limit,f.first)
    f.drops,f.force,f.pending,f.palette=drops,nil,nil,p
    local byID,warned={},{}
    for _,d in ipairs(drops) do
        byID[d.key]=d
        warned[d.key]=f.warned and f.warned[d.key]
    end
    f.warned=warned
    local reserved={}
    if fixed then
        visible=math.max(visible,f.slots)
        for _,r in ipairs(f.rows) do if r.slot then reserved[r.slot]=true end end
    end
    f.slots=visible
    if not f.dragging then position(f) end
    W.skin(f,"window")
    f.wash:SetShown(p.tones~=nil)
    f.wash:SetVertexColor(unpack(p.accent))
    W.glyph(f.symbol,p.tones and "dice" or "ledger",p.accent)
    W.glyph(f.lock.symbol,p.tones and (self.db.locked and "privacy" or "unlock") or "access")
    W.glyph(f.report.symbol,p.tones and "history" or "stats")
    style(f.title,drops[1].demo and L["Preview"] or L["Loot rolls"],p.text,13,true)
    style(f.count,#drops>MAX and (f.first.."–"..(f.first+MAX-1).." / "..#drops) or tostring(#drops),p.accent,12,true)
    if p.tones then
        local titleWidth=math.min(123,math.ceil(f.title:GetStringWidth()))
        place(f.count,"TOPLEFT",44+titleWidth,-9)
        f.count:SetJustifyH("LEFT")
    else
        place(f.count,"TOPLEFT",162,-9)
        f.count:SetJustifyH("RIGHT")
    end
    f.lock.hint=self.db.locked and L["Unlock position"] or L["Lock position"]
    f.prev:SetShown(#drops>MAX);f.next:SetShown(#drops>MAX)
    f.prev:SetEnabled(f.first>1);f.next:SetEnabled(f.first<f.limit)
    for _,b in ipairs({f.prev,f.next,f.lock,f.reset,f.report}) do
        local on=b==f.lock and self.db.locked
        W.skin(b,on and not p.tones and "tab" or "quiet",on)
        b.symbol:SetVertexColor(unpack(on and p.accent or b:IsEnabled() and (p.tones and p.muted or p.text) or p.border))
    end
    local y=HEADER
    for i,r in ipairs(f.rows) do
        local d=drops[f.first+i-1]
        local occupied=r.slot~=nil
        if fixed and r.slot and (not d or d.key~=r.slot) then
            -- A removed item leaves a non-clickable gap until the cursor exits.
            d=byID[r.slot]
            f.pending=true
        elseif fixed and not r.slot and d then
            for _,candidate in ipairs(drops) do
                if not reserved[candidate.key] then d=candidate;break end
            end
            reserved[d.key],r.slot=true,d.key
        elseif not fixed then
            r.slot=d and d.key
        end
        if i<=visible then
            local step=p.tones and d and settled(d,now) and 66 or STEP
            -- When an earlier roll finishes, the button under the mouse must
            -- stay put. Compact result rows only after the pointer has left.
            if fixed and occupied and r.step and r.step~=step and (not d or settled(d,now)) then
                step,f.pending=r.step,true
            end
            r.step=step
            place(r,"TOPLEFT",6,-y);r:SetHeight(step-4)
            y=y+step
        end
        row(r,d,p,now)
    end
    f:SetHeight(y+3)
    f:Show()
    if self.SyncRollFrames then self:SyncRollFrames() end
    if hover then
        if hover:IsVisible() and (not GameTooltip or not GameTooltip.IsOwned or GameTooltip:IsOwned(hover)) then
            tips(hover)
        else leave() end
    end
end
function R:TickHUD(now)
    local f=self.hud
    if not f or not f:IsShown() then return end
    if not self:Active() then self:HideHUD();return end
    if f.palette~=W.theme() or (f.pending and not pinned(f)) then self:DrawHUD() end
    if not f.drops then return end
    local warning=tonumber(self.db.warning) or 10
    local alert=false
    -- Include offscreen rolls. A batch that enters the warning window together
    -- produces one notification, even if the player scrolls between rows.
    for _,d in ipairs(f.drops) do
        if not d.demo and not f.warned[d.key] and unanswered(d,now) and d.ends-now<=warning then
            f.warned[d.key],alert=true,true
        end
    end
    if alert and self.db.sound~=false and PlaySound then
        pcall(PlaySound,SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959,"SFX")
    end
    for _,r in ipairs(f.rows) do
        local d=r.drop
        if d and d.ends and d.ends<=now and not r.result:IsShown() then
            self:DrawHUD();break
        elseif d and r.pending and now>=r.pending then row(r,d,f.palette,now)
        else clock(r,now,f.palette) end
    end
end
