local ADDON, ns = ...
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
    return nil, "Ton nicht verfügbar. Prüfe die Soundeffekte und die Addon-Installation."
end

-- Called only after committing a complete roster. The previous roster tracks
-- *everyone* online, even with alerts muted or when using a legacy relay.
-- Return whether the reporter should expedite this login or logout.
function Alerts:Observe(previous, current, player, stamp)
    if not previous or previous.expired or stamp - previous.time >= ns.Model.TTL
        or previous.source ~= current.source or not player then return false end
    local old = {}
    for _, row in ipairs(previous.rows) do old[row.name:lower()] = row end
    local selfKey, joined = player:lower(), false
    for _, row in ipairs(current.rows) do
        local key = row.name:lower()
        if row.officer and not old[key] and key ~= selfKey then joined = true end
        old[key] = nil
    end
    if joined then
        if ns.db.officerSound and stamp >= (self.nextSound or 0) then
            self.nextSound = stamp + 2
            self:Preview()
        end
        return true
    end
    for _, row in pairs(old) do if row.officer then return true end end
    return false
end
