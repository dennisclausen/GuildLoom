local ADDON, ns = ...
local M = { TTL=180, snapshots={} }
ns.Model = M
local classes = { WARRIOR=true, PALADIN=true, HUNTER=true, ROGUE=true, PRIEST=true,
    SHAMAN=true, MAGE=true, WARLOCK=true, DRUID=true, DEATHKNIGHT=true, MONK=true,
    DEMONHUNTER=true, EVOKER=true, UNKNOWN=true }
local states = { ONLINE=true, AFK=true, DND=true }
local function nowValue(now) return now or (GetTime and GetTime()) or 0 end
function M:Reset() self.snapshots = {} end
function M:Replace(guild, rows, reporter, now, source, generated)
    guild = ns:GuildName(guild)
    if not guild or type(rows) ~= "table" or #rows > 1000
        or (source ~= "local" and source ~= "remote") then return nil, "snapshot" end
    local previous = self.snapshots[guild:lower()]
    -- Different reporters cannot order their observations within a server
    -- second. Keep the first committed observation in that case.
    if generated and previous and previous.generated then
        if generated < previous.generated or
            (generated == previous.generated and reporter ~= previous.reporter) then
            return nil, "older"
        end
    end
    local clean, seen = {}, {}
    for _, row in ipairs(rows) do
        if type(row) ~= "table" then return nil, "row" end
        local name, level = ns:CanonicalName(row.name), tonumber(row.level)
        if not name or not level or level ~= math.floor(level) or level < 1 or level > 255
            or not classes[row.class] or not states[row.status]
            or type(row.zone) ~= "string" or #row.zone > 160 or row.zone:find("[%c|]") then
            return nil, "row"
        end
        if not seen[name:lower()] then
            seen[name:lower()] = true
            clean[#clean+1] = { name=name,level=level,class=row.class,zone=row.zone,status=row.status,
                guild=guild,officer=row.officer==true }
        end
    end
    local current = { guild=guild, rows=clean, reporter=tostring(reporter or ""),
        time=nowValue(now), source=source, generated=generated }
    self.snapshots[guild:lower()] = current
    ns:Changed()
    return true, previous, current
end
function M:Expire(now)
    now = nowValue(now)
    local changed = false
    for _, snapshot in pairs(self.snapshots) do
        if not snapshot.expired and now-snapshot.time >= self.TTL then snapshot.expired,changed = true,true end
    end
    if changed then ns:Changed() end
end
function M:Rows(search, guildFilter, now)
    now, search = nowValue(now), tostring(search or ""):lower()
    local rows, seen = {}, {}
    for _, snapshot in pairs(self.snapshots) do
        if now-snapshot.time < self.TTL and (not guildFilter or guildFilter=="" or guildFilter==snapshot.guild) then
            for _, row in ipairs(snapshot.rows) do
                local key = row.name:lower()
                if not seen[key] and (search == "" or (row.name .. " " .. row.guild .. " " .. row.zone):lower():find(search,1,true)) then
                    seen[key] = true
                    local c = ns.Copy(row)
                    c.source, c.reporter, c.age = snapshot.source,snapshot.reporter,math.max(0,now-snapshot.time)
                    rows[#rows+1] = c
                end
            end
        end
    end
    table.sort(rows, function(a,b)
        if a.guild:lower() ~= b.guild:lower() then return a.guild:lower() < b.guild:lower() end
        return a.name:lower() < b.name:lower()
    end)
    return rows
end
function M:Summary(now)
    now = nowValue(now)
    local result = { online=#self:Rows(nil,nil,now), guilds={}, fresh=0, total=#ns.db.guilds, oldestAge=0 }
    for _, guild in ipairs(ns.db.guilds) do
        local s = self.snapshots[guild:lower()]
        local age = s and math.max(0,now-s.time) or nil
        local fresh = s ~= nil and age < self.TTL
        result.guilds[#result.guilds+1] = { name=guild,count=s and #s.rows or 0,
            fresh=fresh,age=age,source=s and s.source or nil }
        if fresh then result.fresh = result.fresh+1; result.oldestAge = math.max(result.oldestAge,age) end
    end
    return result
end
