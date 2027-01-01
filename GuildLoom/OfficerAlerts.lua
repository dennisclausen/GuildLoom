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
    -- One notice per batch. Reuse the validated roster indexes and prefer
    -- an officer if both types of login are present in the same update.
    local selfKey, first, count = player:lower(), nil, 0
    for key, row in pairs(current.byName) do
        if key ~= selfKey and not previous.byName[key] then
            count = count + 1
            if not first or (row.officer and not first.officer) then first = row end
        end
    end
    if not first then return end
    if sound and first.officer then
        self.nextSound = stamp + 2
        self:Preview()
    end
    if visual then ns.HUDArrival:Show(first, count, stamp) end
end
