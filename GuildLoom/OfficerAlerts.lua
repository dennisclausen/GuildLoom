local ADDON, ns = ...
local L = ns.L
local Alerts = {}
ns.OfficerAlerts = Alerts

local file = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Achtung.ogg"
local officerTitles = {
    offi=true, offis=true, offizier=true, offiziere=true, offizierin=true,
    offizierinnen=true, officer=true, officers=true,
}

-- A presentation hint only. Guild permissions must always come from native APIs.
function Alerts:IsOfficer(rankName, rankIndex)
    if rankIndex == 0 or rankIndex == 1 then return true end
    return officerTitles[ns.Trim(rankName):lower()] == true
end

function Alerts:Preview()
    if type(PlaySoundFile) == "function" then
        local ok, willPlay = pcall(PlaySoundFile, file, "SFX")
        if ok and willPlay == true then return true end
    end
    return nil, L["Sound unavailable. Check your sound effects and addon installation."]
end

-- Called only after committing a complete roster. The previous roster tracks
-- everyone online, even while muted or receiving rows from an older client.
function Alerts:Observe(previous, current, player, stamp)
    local sound = ns.db.officerSound and stamp >= (self.nextSound or 0)
    local visual = ns.HUDArrival and ns.db.loginAnimations and ns.db.hud
    if not player or not (sound or visual) then return end
    if not previous or previous.expired or stamp-previous.time>=ns.Model.TTL
        or stamp-current.time>=ns.Model.TTL or previous.source~=current.source
        or previous.guild~=current.guild then return end
    if not ns.Access:Can("roster") or ns.Access:Role()=="guest" then return end
    -- Sound and animation are independent presentation preferences. Never
    -- mutate the native officer flag or the original roster during selection.
    local selfKey, first, count = player:lower(), nil, 0
    local audible
    for key, row in pairs(current.byName) do
        if key ~= selfKey and not previous.byName[key] then
            local rank=ns.Ranks and ns.Ranks:For(row.name)
            local cue=rank and rank.sound or "auto"
            local animation=rank and rank.animation or "auto"
            if sound and (cue=="on" or (cue=="auto" and row.officer)) then audible=true end
            if visual and animation~="off" then
                count=count+1
                local special=animation=="officer" or (animation=="auto" and row.officer)
                if not first or (special and not first.officer) then
                    first={name=row.name,class=row.class,officer=special,rank=animation~="auto" and rank or nil}
                end
            end
        end
    end
    if audible then
        self.nextSound = stamp + 2
        self:Preview()
    end
    if first then ns.HUDArrival:Show(first, count, stamp) end
end
