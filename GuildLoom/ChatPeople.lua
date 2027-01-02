local _,ns=...
local People={}
ns.ChatPeople=People

local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function text(x)
    if plain(x) and type(x)=="string" and #x<=160 and not x:find("[%c|]") then return x end
end
local function level(x)
    if plain(x) and type(x)=="number" and x>0 and x<=255 and x==math.floor(x) then return x end
end

-- Recheck permissions before displaying or searching a cached snapshot.
-- A guildless alt reported under a home guild is not on its native roster.
local function network(add,localGuild)
    if not ns.db.shareRoster or not ns.Access:Can("roster") then return end
    local zone=ns.Access:Can("zone")
    local rights={}
    for _,r in ipairs(ns.Model:Rows(nil,localGuild,nil,true)) do
        local guild=r.guild
        local allow=rights[guild]
        if not allow then
            allow={roster=ns:Allows(guild,"roster","receive"),zone=zone and ns:Allows(guild,"zone","receive")}
            rights[guild]=allow
        end
        if allow.roster and (not localGuild or (r.source=="local" and guild==localGuild)) then
            if not allow.zone then r.zone="" end
            add(r)
        end
    end
end

local function guildRoster(add)
    local guild=text(GetGuildInfo and GetGuildInfo("player"))
    if not guild or guild=="" then return end
    if not GetNumGuildMembers or not GetGuildRosterInfo then return network(add,guild) end
    local n=GetNumGuildMembers()
    if not plain(n) or type(n)~="number" or n<1 or n>1000 or n~=math.floor(n) then return end
    -- Read only what WoW makes available. Do not change the global offline
    -- filter or infer officer chat access from a title, rank or level.
    for i=1,n do
        local name,title,index,lvl,_,zone,_,_,online,_,class=GetGuildRosterInfo(i)
        if plain(online) and type(online)=="boolean" and text(name) then
            add({name=name,guild=guild,zone=online and text(zone) or "",level=level(lvl),class=text(class),
                offline=not online,age=0,officer=ns.OfficerAlerts and plain(title) and plain(index)
                    and ns.OfficerAlerts:IsOfficer(title,index) or false})
        end
    end
end

local function unitName(unit)
    local regional=ns:RegionalNames()
    if regional and GetUnitName then
        local name=text(GetUnitName(unit))
        if name and name:find(" ",1,true) then return name end
    end
    local getter=UnitFullName or UnitName
    if not getter then return end
    local first,last=getter(unit)
    if not text(first) or first=="" or not plain(last) then return end
    if text(last) and last~="" then
        if not regional then return first.."-"..last end
        if not first:find(" ",1,true) then return first.." "..last end
    end
    return first
end

local function groupRoster(add,raid)
    local check=raid and IsInRaid or (not raid and IsInGroup)
    if not check then return end
    local active=check()
    if not plain(active) or not active then return end
    -- Raid token slots can contain gaps even when the group is small.
    for i=raid and 1 or 0,raid and 40 or 4 do
        local unit=i==0 and "player" or (raid and "raid" or "party")..i
        local exists=true
        if UnitExists then exists=UnitExists(unit) end
        if plain(exists) and exists then
            local name=unitName(unit)
            if name then
                local zone,online
                if raid and GetRaidRosterInfo then
                    local _,_,_,_,_,_,area,connected=GetRaidRosterInfo(i)
                    zone,online=text(area),connected
                end
                if UnitIsConnected then online=UnitIsConnected(unit) end
                if plain(online) then
                    local class
                    if UnitClass then class=select(2,UnitClass(unit)) end
                    if i==0 and GetRealZoneText then zone=text(GetRealZoneText()) end
                    add({name=name,guild=text(GetGuildInfo and GetGuildInfo(unit)),zone=online and zone or "",
                        class=text(class),level=level(UnitLevel and UnitLevel(unit)),offline=online==false,age=0})
                end
            end
        end
    end
end

local function contacts(add)
    local recent={}
    for _,message in ipairs(ns.ChatInbox:Rows("whisper")) do
        local name=ns:CanonicalName(message.name)
        if name then recent[name:lower()]=name end
    end
    if not next(recent) then return end
    network(function(r)
        local key=r.name:lower()
        if recent[key] then add(r);recent[key]=nil end
    end)
    -- A whisper establishes contact but does not prove current presence.
    for _,name in pairs(recent) do add({name=name,unknown=true,obsolete=true}) end
end

local channels={all="chat",group="groups",trade="craft"}
local function collect(room,query,includeOffline)
    local rows,keys={},{}
    local online,total=0,0
    if not ns.Access:Active() or ns.ChatGuard:IsLocked() or not plain(query) then return rows,0,0 end
    query=ns.Trim(query):lower()
    local function add(r)
        local name=ns:CanonicalName(r.name)
        if not name then return end
        local key=name:lower()
        if keys[key] then return end
        keys[key]=true
        total=total+1
        r.name,r.offline=name,r.offline==true
        if not r.offline and not r.unknown then online=online+1 end
        if r.offline and not includeOffline then return end
        r.zone,r.guild,r.class=r.zone or "",r.guild or "",r.class or "UNKNOWN"
        r.nickname,r.displayMain=ns.Access:Profile(name)
        if query~="" and not table.concat({name,r.nickname or "",r.displayMain or "",r.guild,r.zone,r.class}," "):lower():find(query,1,true) then return end
        keys[r]=(r.offline and "2" or r.unknown and "1" or "0")..key
        rows[#rows+1]=r
    end
    if channels[room] and ns.Access:Can(channels[room]) then network(add)
    elseif room=="guild" or room=="officer" then guildRoster(add)
    elseif room=="party" or room=="raid" then groupRoster(add,room=="raid")
    elseif room=="whisper" then contacts(add) end
    table.sort(rows,function(a,b) return keys[a]<keys[b] end)
    return rows,online,total
end

function People:Rows(room,query,includeOffline)
    local ok,rows,online,total=pcall(collect,room,query,includeOffline)
    if ok then return rows,online,total end
    return {},0,0
end
