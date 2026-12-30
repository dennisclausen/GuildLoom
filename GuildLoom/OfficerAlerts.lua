local ADDON, ns = ...
local L = ns.L
local Alerts = {}
ns.OfficerAlerts = Alerts

local file = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Achtung.ogg"
local officerTitles = {
    offi=true, offis=true, offizier=true, offiziere=true, offizierin=true,
    offizierinnen=true, officer=true, officers=true,
}

-- A sound hint only. Guild permissions must always come from native APIs.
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
    if not ns.db.officerSound or stamp < (self.nextSound or 0) or not player then return end
    if not previous or previous.expired or stamp-previous.time>=ns.Model.TTL
        or previous.source~=current.source or previous.guild~=current.guild then return end
    if ns.Access and (not ns.Access:Can("roster") or ns.Access:Role()=="guest") then return end
    local old = {}
    for _, row in ipairs(previous.rows) do old[row.name:lower()] = true end
    local selfKey = player:lower()
    for _, row in ipairs(current.rows) do
        if row.officer then
            local key = row.name:lower()
            if not old[key] and key ~= selfKey then
                self.nextSound = stamp + 2
                self:Preview()
                return
            end
        end
    end
end
