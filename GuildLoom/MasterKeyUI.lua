local _,ns=...
local L=ns.L
local M={}
ns.MasterKeyUI=M

-- Only a deliberate, local fallback. Movement counts measure interaction,
-- never entropy. SHA-256 cannot make predictable input unpredictable.
local TARGET=256
-- Keep input and the unfinished digest out of the frame's public fields.
-- Only finalize it when the user explicitly accepts the replacement.
local session,finish
local function allowed(panel)
    local v=ns.AccessUI
    if not panel or not panel.master.SetPassword or not v.window or not v.window:IsShown() or not panel:IsShown() then return false end
    if panel==v.panels.create then return v.page=="create" and not ns.Access:Active() and not ns.Access.pending end
    return panel==v.panels.rotate and v.page=="rotate" and ns.Access:Active() and ns.Access:Role()=="admin"
end

local function stop(d)
    d:SetScript("OnUpdate",nil)
    session=nil
end

local function discard(d)
    stop(d)
    finish,d.target=nil,nil
    d.apply:SetEnabled(false)
end

function M:Cancel()
    local d=self.dialog
    if not d then return end
    discard(d)
    d:Hide()
end

local function progress(d,n)
    local pct=math.floor(100*n/TARGET)
    if d.percent==pct then return end
    d.percent=pct
    d.fill:SetWidth(math.max(1,694*n/TARGET))
    d.counter:SetText(string.format(L["Movement collected · %d%%"],pct))
end

local function unavailable(d)
    stop(d)
    d.hint:SetText(L["Mouse input is unavailable. Use KeyGenerator.html or a password manager."])
    d.start:SetEnabled(false)
end

local function number(n)
    return not (issecretvalue and issecretvalue(n)) and type(n)=="number" and n==n and math.abs(n)<math.huge
end

local function sample(d,dt)
    local s=session
    if not s then return end
    s.elapsed=s.elapsed+dt
    if not allowed(d.target) then M:Cancel();return end
    if s.elapsed>=90 then
        M:Cancel()
        ns.AccessUI:Message(false,L["Mouse input timed out. Your previous entry is unchanged."])
        return
    end
    s.wait=s.wait+dt
    if s.wait<.025 or not d.pad:IsMouseOver() then return end
    s.wait=0
    local ok,x,y=pcall(GetCursorPosition)
    local timed,t=pcall(GetTimePreciseSec)
    if not ok or not timed or not number(x) or not number(y) or not number(t) then unavailable(d);return end
    if s.last and t<=s.last then return end
    local px,py=math.floor(x),math.floor(y)
    local point=px.."/"..py
    if s.seen[point] then return end
    if s.x then
        local dx,dy=px-s.x,py-s.y
        if dx*dx+dy*dy<9 then return end
        if dx*s.dx<0 then s.turnX=s.turnX+1 end
        if dy*s.dy<0 then s.turnY=s.turnY+1 end
        if dx~=0 then s.dx=dx end
        if dy~=0 then s.dy=dy end
    end
    s.last,s.x,s.y=t,px,py
    s.digest(string.format("%.6f/%.6f/%.9f/%.9f;",x,y,t,dt))
    -- Reject a held cursor, repeated points and simple straight sweeps.
    -- Bound the set even if a player keeps moving in only one direction.
    if s.count<TARGET-1 or (s.turnX>=8 and s.turnY>=8) then
        s.seen[point]=true
        s.count=s.count+1
        progress(d,s.count)
    elseif not s.prompted then
        s.prompted=true
        d.hint:SetText(L["Vary your movement up, down, left and right."])
    end
    if s.count<TARGET then return end
    finish=s.digest
    stop(d)
    d.hint:SetText(L["Key ready. Use it to replace the current input, or cancel to discard it."])
    d.apply:SetEnabled(true)
end

local function start(d)
    if not allowed(d.target) or session or finish then return end
    if type(GetCursorPosition)~="function" or type(GetTimePreciseSec)~="function" then unavailable(d);return end
    local digest=ns.Crypto.SHA256()
    digest("GuildLoom/master/input/v1/"..tostring(GetServerTime()).."/")
    session={digest=digest,count=0,elapsed=0,wait=0,seen={},turnX=0,turnY=0,dx=0,dy=0}
    d.start:SetEnabled(false)
    d.hint:SetText(L["Move your mouse here in irregular loops. Vary direction and speed."])
    d:SetScript("OnUpdate",sample)
end

local function build(v,surface,label,button)
    -- Block the full window, including the Modern navigation rail.
    local d=surface("Frame",nil,v.window,"window")
    d:Hide()
    d:SetAllPoints(v.window)
    d:EnableMouse(true)
    if d.SetFrameLevel then d:SetFrameLevel(v.window:GetFrameLevel()+20) end
    local body=surface("Frame",nil,d)
    body:SetPoint("CENTER");body:SetSize(800,556)
    label(body,L["Generate a private master key"],28,26,744,21)
    label(body,L["For stronger security, use KeyGenerator.html or a password manager. WoW has no documented secure random generator. Mouse movement can be predictable."],28,69,744,14,60)
    label(body,L["Start only when ready. GuildLoom uses movement and timing inside the box for this key only. Nothing is sent or saved. Avoid streaming or recording this step."],28,133,744,13,56,"muted")
    d.pad=surface("Frame",nil,body,"input")
    d.pad:SetSize(744,230);d.pad:SetPoint("TOPLEFT",28,-211)
    d.hint=label(d.pad,"",25,60,694,15,54)
    d.hint:SetJustifyH("CENTER")
    d.track=d.pad:CreateTexture(nil,"BACKGROUND")
    d.track:SetPoint("TOPLEFT",25,-137);d.track:SetSize(694,5)
    d.fill=d.pad:CreateTexture(nil,"ARTWORK")
    d.fill:SetPoint("TOPLEFT",25,-137);d.fill:SetHeight(5)
    d.counter=label(d.pad,"",25,165,694,13,nil,"accent")
    d.counter:SetJustifyH("CENTER")
    d.cancel=button(body,L["Cancel"],28,482,170,function() M:Cancel() end)
    d.start=button(body,L["Start mouse input"],216,482,260,function() start(d) end,"primary")
    d.apply=button(body,L["Use this key"],494,482,278,function()
        if not finish or not allowed(d.target) then M:Cancel();return end
        local panel,key=d.target,finish()
        M:Cancel()
        panel.master:SetText(key)
        v:Message(true,L["Key inserted. Save it privately before continuing. Only share invitations."])
    end,"primary")
    d:SetScript("OnHide",discard)
    return d
end

function M:Open(panel,surface,label,button)
    if not allowed(panel) then return end
    local v=ns.AccessUI
    self:Cancel()
    for _,edit in ipairs(v.inputs) do edit:ClearFocus() end
    if not self.dialog then self.dialog=build(v,surface,label,button) end
    local d=self.dialog
    d.target=panel
    d.start:SetEnabled(true)
    d.apply:SetEnabled(false)
    d.hint:SetText(L["Press Start mouse input to begin."])
    local style=ns.Welcome and ns.Welcome.step and ns.Welcome.style or ns.db.style
    local palette=ns.UI.Widgets.theme(style)
    local accent=palette.accent
    d.track:SetColorTexture(palette.border[1],palette.border[2],palette.border[3],1)
    d.fill:SetColorTexture(accent[1],accent[2],accent[3],1)
    d.percent=nil
    progress(d,0)
    d:Show()
    d:Raise()
    v:Refresh(true)
end
