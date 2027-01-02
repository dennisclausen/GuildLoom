local _, ns = ...
local L, unpack = ns.L, unpack or table.unpack
local Arrival = {}
ns.HUDArrival = Arrival

-- A single click-through card independent of the HUD's idle opacity. Keep it
-- beside the counter so that the roster can still open above or below it.
local function create()
    local w = ns.UI.Widgets
    local f = w.surface("Frame", nil, UIParent)
    f:Hide()
    f:SetClampedToScreen(true)
    f:EnableMouse(false)
    f:SetHeight(46)
    f.title = w.text(f, 13, "LEFT", 46, 7)
    f.caption = w.text(f, 11, "LEFT", 46, -8)
    f.member = w.icon(f, "roster", 20, "LEFT", 13, 0)
    f.crown = w.icon(f, "office", 22, "LEFT", 12, 0)
    f.stars = {}
    for i=1,3 do f.stars[i]=w.icon(f, "star", 8, "LEFT", 19, 0) end
    f.line = f:CreateTexture(nil, "ARTWORK")
    f.line:SetPoint("BOTTOMLEFT", 6, 4)
    f.line:SetHeight(1)
    return f
end

local function available(hud)
    return hud and hud:IsShown() and not hud.editing and not hud.moving
        and (not hud.IsVisible or hud:IsVisible())
end

local function update(f, elapsed)
    local t, hud = f.elapsed + elapsed, ns.UI.hud
    f.elapsed = t
    if t >= f.duration or not available(hud) or ns.Access.session ~= f.session
        or (not f.preview and not ns.db.loginAnimations) then
        f:SetScript("OnUpdate", nil)
        f:Hide()
        return
    end
    local entrance = 1 - math.max(0, 1-t/.24)^3
    f:SetAlpha(math.min(entrance, (f.duration-t)/.38))
    if t-elapsed < .24 then
        f:ClearAllPoints()
        f:SetPoint(f.anchor, hud, f.relative, f.direction*(6+12*(1-entrance)), 0)
    end
    f.line:SetWidth(math.max(1,(f:GetWidth()-12) * entrance * (1-t/f.duration)))
    if f.officer and t-elapsed < .95 then
        -- Each golden spark fans out once. No repeating flash or pulse.
        local pulse = math.sin(math.pi*math.min(1,t/.5))
        f.crown:SetSize(22+4*pulse,22+4*pulse)
        f.crown:ClearAllPoints()
        f.crown:SetPoint("LEFT",12-2*pulse,2*pulse)
        for i,star in ipairs(f.stars) do
            local p = math.max(0, math.min(1, (t-.09*i)/.68))
            star:SetShown(p>0 and p<1)
            if p>0 and p<1 then
                star:ClearAllPoints()
                star:SetPoint("LEFT",19+(i-2)*(9+7*p),(i==2 and 8 or 4)+9*p)
                star:SetAlpha(math.sin(math.pi*p))
            end
        end
    end
end

local function label(f)
    f.caption:SetText((f.rankTitle or (f.officer and L["Officer online"] or L["Now online"]))
        .. (f.count > 1 and ("   +"..(f.count-1)) or ""))
end

function Arrival:Show(row, count, stamp, preview)
    local hud = ns.UI.hud
    if not available(hud) or (not preview and not ns.db.loginAnimations) then return end
    local f = self.frame or create()
    self.frame = f
    -- Coalesce rapid login bursts without queueing or prolonging the card.
    -- The first officer may replace an ordinary login, never the reverse.
    if not preview and f:IsShown() and not f.preview and ns.Access.session == f.session
        and stamp-f.started < f.duration-.38 then
        count = count + f.count
        if f.officer or not row.officer then
            f.count = count
            label(f)
            return true
        end
    end
    f.started, f.session, f.preview = stamp, ns.Access.session, preview
    f.elapsed, f.duration, f.officer, f.count = 0, row.officer and 3.2 or 2.5, row.officer, count
    -- An officer-style entrance can be selected for any network rank.
    -- Display that rank's actual title instead of implying officer status.
    f.rankTitle=row.rank and ns:SafeText(row.rank.name)
    f:SetFrameStrata(preview and "TOOLTIP" or "MEDIUM")
    local theme = ns.UI.Widgets.theme()
    local accent = row.officer and theme.gold or theme.accent
    local name = ns.Model:DisplayName(row.name)
    local alias = ns.Model:ProfileLabel(row.name,ns.Access:Profile(row.name))
    f.title:SetFont(theme.heading, 13, "")
    f.title:SetText((ns:SafeText(alias or name)))
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[row.class]
    if color then f.title:SetTextColor(color.r,color.g,color.b)
    else f.title:SetTextColor(unpack(theme.text)) end
    f.caption:SetTextColor(unpack(accent))
    label(f)
    f.member:SetShown(not row.officer)
    f.member:SetVertexColor(unpack(accent))
    f.crown:SetShown(row.officer)
    f.crown:SetVertexColor(unpack(accent))
    for _,star in ipairs(f.stars) do
        star:Hide()
        star:SetVertexColor(unpack(accent))
    end
    f.line:SetColorTexture(unpack(accent))
    f.title:SetWidth(220)
    f.caption:SetWidth(220)
    local width = math.min(220,math.max(132,f.title:GetStringWidth()+2,f.caption:GetStringWidth()+2))
    f.title:SetWidth(width)
    f.caption:SetWidth(width)
    f:SetWidth(width+60)
    local scale = hud:GetEffectiveScale()/UIParent:GetEffectiveScale()
    f:SetScale(math.min(1.25,math.max(.8,scale)))
    local right = hud.GetRight and hud:GetRight()
    local leftward = right and right*scale > UIParent:GetWidth()/2
    f.anchor, f.relative = leftward and "RIGHT" or "LEFT", leftward and "LEFT" or "RIGHT"
    f.direction = leftward and -1 or 1
    update(f, 0)
    f:SetScript("OnUpdate", update)
    f:Show()
    return true
end

function Arrival:Preview()
    local name = ns.Access.name
    if not name then return end
    return self:Show({name=name, officer=true}, 1, GetTime(), true)
end
