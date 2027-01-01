local _,ns=...
local L=ns.L
local M={}
ns.MasterKeyUI=M

-- Local fallback only. Movement counts measure interaction,
-- never entropy. SHA-256 cannot make predictable input unpredictable.
local TARGET=256
-- Keep input and the unfinished digest out of the frame's public fields.
-- Only finalize it on explicit creation or acceptance of a replacement.
local session,finish,inline
local function allowed(panel)
    local v=ns.AccessUI
    if not panel or not v.window or not v.window:IsShown() or not panel:IsShown() then return false end
    if not panel.master.SetPassword and not (panel==v.panels.create and not panel.manual) then return false end
    if panel==v.panels.create then return v.page=="create" and not ns.Access:Active() and not ns.Access.pending end
    return panel==v.panels.rotate and v.page=="rotate" and ns.Access:Active() and ns.Access:Role()=="admin"
end

local function stop(d)
    d:SetScript("OnUpdate",nil)
    session=nil
end

local function progress(d,n)
    local pct=math.floor(100*n/TARGET)
    if d.percent==pct then return end
    d.percent=pct
    d.fill:SetWidth(math.max(1,d.track:GetWidth()*n/TARGET))
    d.counter:SetText(string.format(L["Movement collected · %d%%"],pct))
end

local function retry(d)
    progress(d,0)
    d.hint:SetText(L["Select Create network to try again, or use your own key."])
end

local function discard(d)
    stop(d)
    finish,d.target,d.submit=nil,nil,nil
    d.apply:SetEnabled(false)
end

function M:Cancel()
    if inline then
        stop(inline)
        retry(inline)
        inline,finish=nil,nil
    end
    local d=self.dialog
    if not d then return end
    discard(d)
    d:Hide()
end

local function unavailable(d)
    stop(d)
    d.hint:SetText(L["Mouse input is unavailable. Use KeyGenerator.html or a password manager."])
    if d.start then d.start:SetEnabled(false) end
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
    d.hint:SetText((d==inline or d.submit) and L["Private key ready. You can now create the network."]
        or L["Key ready. Use it to replace the current input, or cancel to discard it."])
    if d.apply then d.apply:SetEnabled(true) end
end

local function start(d,carry)
    if not allowed(d.target) or session or finish then return end
    if type(GetCursorPosition)~="function" or type(GetTimePreciseSec)~="function" then unavailable(d);return end
    if carry then
        session=carry
        session.elapsed,session.wait,session.prompted=0,0,nil
        progress(d,session.count)
    else
        local digest=ns.Crypto.SHA256()
        digest("GuildLoom/master/input/v1/"..tostring(GetServerTime()).."/")
        session={digest=digest,count=0,elapsed=0,wait=0,seen={},turnX=0,turnY=0,dx=0,dy=0}
    end
    if d.start then d.start:SetEnabled(false) end
    d.hint:SetText(L["Move your mouse here in irregular loops. Vary direction and speed."])
    d:SetScript("OnUpdate",sample)
end

local function resetBar(d)
    local palette=ns.UI.Widgets.theme(ns.AccessUI.style)
    local accent=palette.accent
    d.track:SetColorTexture(palette.border[1],palette.border[2],palette.border[3],1)
    d.fill:SetColorTexture(accent[1],accent[2],accent[3],1)
    d.percent=nil
    progress(d,0)
end

function M:Prepare(panel)
    if panel~=ns.AccessUI.panels.create or not allowed(panel) or panel.manual then return end
    self:Cancel()
    inline=panel.auto
    resetBar(inline)
    start(inline)
end

local function build(v,surface,label,button)
    -- Block the full window, including the Modern navigation rail.
    local d=surface("Frame",nil,v.window,"window")
    d:Hide()
    d:SetAllPoints(v.window)
    d:EnableMouse(true)
    local body=surface("Frame",nil,d)
    body:SetPoint("CENTER");body:SetSize(800,556)
    label(body,L["Generate a private master key"],28,26,744,21)
    label(body,L["For stronger security, use KeyGenerator.html or a password manager. WoW has no documented secure random generator. Mouse movement can be predictable."],28,69,744,14,60)
    d.note=label(body,"",28,133,744,13,56,"muted")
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
        local panel,key,submit=d.target,finish(),d.submit
        M:Cancel()
        if submit then submit(key);return end
        panel.master:SetText(key)
        v:Message(true,L["Key inserted. Save it privately before continuing. Only share invitations."])
    end,"primary")
    d:SetScript("OnHide",discard)
    return d
end

function M:Open(panel,surface,label,button,submit)
    if not allowed(panel) then return end
    ns.UI:DismissPopups()
    local v=ns.AccessUI
    -- Keep the same digest and distinct-point checks when moving from the
    -- creation form to the larger pad. Automatic keys bypass edit boxes.
    local carry
    if submit then
        if panel~=v.panels.create or panel.manual then return end
        if inline~=panel.auto or not (session or finish) then self:Prepare(panel) end
        if finish then
            local key=finish()
            self:Cancel()
            submit(key)
            return
        end
        carry=session
        if not carry then return end
    elseif not panel.master.SetPassword then
        return
    end
    self:Cancel()
    for _,edit in ipairs(v.inputs) do edit:ClearFocus() end
    if not self.dialog then self.dialog=build(v,surface,label,button) end
    local d=self.dialog
    d.target,d.submit=panel,submit
    d.start:SetShown(not submit)
    d.start:SetEnabled(true)
    d.apply.label:SetText(submit and L["Create network"] or L["Use this key"])
    d.apply:SetEnabled(false)
    d.note:SetText(submit and L["Move your mouse inside the box to finish creating the private key. Movement and timing stay local. Avoid streaming or recording this step."]
        or L["Start only when ready. GuildLoom uses movement and timing inside the box for this key only. Nothing is sent or saved. Avoid streaming or recording this step."])
    d.hint:SetText(L["Press Start mouse input to begin."])
    resetBar(d)
    ns.UI.Widgets.showDialog(d,v.window)
    v:Refresh(true)
    if submit then start(d,carry) end
end
