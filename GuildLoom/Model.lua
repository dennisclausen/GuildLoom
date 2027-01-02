local ADDON, ns = ...
local L = ns.L
local M = { TTL=180, snapshots={}, individuals={} }
ns.Model = M
local classes = { WARRIOR=true, PALADIN=true, HUNTER=true, ROGUE=true, PRIEST=true,
    SHAMAN=true, MAGE=true, WARLOCK=true, DRUID=true, DEATHKNIGHT=true, MONK=true,
    DEMONHUNTER=true, EVOKER=true, UNKNOWN=true }
local states = { ONLINE=true, AFK=true, DND=true }
local function nowValue(now) return now or (GetTime and GetTime()) or 0 end
function M:Reset() self.snapshots,self.individuals = {},{} end
function M:PersonalRow(name,home,main,role,level,class,zone,status)
    if not name or not ns:GuildName(home) or not main or not level or level<1 or level>255 or level~=math.floor(level)
        or not classes[class] or not states[status] or type(zone)~="string" or #zone>160 or zone:find("[|%c]") then return end
    local label=role=="guest" and L["Guest"] or (name==main and L["Guildless"] or string.format(L["Alt · %s"],self:DisplayName(main)))
    self.individuals[name:lower()]={name=name,guild=home,main=main,level=level,class=class,zone=zone,status=status,
        affiliation=label,guest=role=="guest",source="individual",reporter=name,time=nowValue()}
    if ns.ChatUI then ns.ChatUI.peopleDirty=true end
    ns:Changed()
end
function M:Replace(guild, rows, reporter, now, source)
    guild = ns:GuildName(guild)
    if not guild or type(rows) ~= "table" or #rows > 1000
        or (source ~= "local" and source ~= "remote") then return nil, "snapshot" end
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
            clean[#clean+1] = { name=name,level=level,class=row.class,zone=row.zone,status=row.status,
                guild=guild,officer=row.officer==true }
            seen[name:lower()] = clean[#clean]
        end
    end
    local previous=self.snapshots[guild:lower()]
    local current={guild=guild, rows=clean, byName=seen, reporter=tostring(reporter or ""), time=nowValue(now), source=source}
    self.snapshots[guild:lower()]=current
    if ns.ChatUI then ns.ChatUI.peopleDirty=true end
    ns:Changed()
    return true, previous, current
end

-- Reuse each validated snapshot's index. Chat can visit several tabs per
-- message and must never build a roster, sort it or issue a /who request.
local function chatStats(level,class)
    if (issecretvalue and issecretvalue(level)) or type(level)~="number"
        or level<1 or level>255 or level~=math.floor(level) then level=nil end
    if (issecretvalue and issecretvalue(class)) or type(class)~="string" or not classes[class] or class=="UNKNOWN" then class=nil end
    return level,class
end
function M:ChatLevel(name)
    if (issecretvalue and issecretvalue(name)) or type(name)~="string" or not ns.db then return end
    local key = name:lower()
    local access = ns.Access
    if access.name and key==access.name:lower() then
        local class
        if UnitClass then class=select(2,UnitClass("player")) end
        return chatStats(UnitLevel and UnitLevel("player"),class)
    end
    if not ns.db.shareRoster or not access:Can("roster") then return end
    local now = nowValue()
    local individual = self.individuals[key]
    if individual and now-individual.time<110 and ns:Allows(individual.guild,"roster","receive") then
        return chatStats(individual.level,individual.class)
    end
    for _,snapshot in pairs(self.snapshots) do
        local row = snapshot.byName and snapshot.byName[key]
        if row and now-snapshot.time<self.TTL and ns:Allows(snapshot.guild,"roster","receive") then
            return chatStats(row.level,row.class)
        end
    end
end
function M:Expire(now)
    now = nowValue(now)
    local changed = false
    for k,row in pairs(self.individuals) do
        if now-row.time>=110 then self.individuals[k]=nil;changed=true end
    end
    for _, snapshot in pairs(self.snapshots) do
        if not snapshot.expired and now-snapshot.time >= self.TTL then snapshot.expired,changed = true,true end
    end
    if changed then
        if ns.ChatUI then ns.ChatUI.peopleDirty=true end
        ns:Changed()
    end
end
function M:Rows(search, guildFilter, now, unsorted)
    now, search = nowValue(now), tostring(search or ""):lower()
    local rows, seen = {}, {}
    if not ns.Access:Can("roster") then return rows end
    local showZone=ns.Access:Can("zone")
    for k,row in pairs(self.individuals) do
        if now-row.time<110 and (not guildFilter or guildFilter=="" or guildFilter==row.guild) and
            (search=="" or (row.name.." "..row.guild.." "..row.main.." "..(showZone and row.zone or "")):lower():find(search,1,true)) then
            local copy=ns.Copy(row)
            if not showZone then copy.zone="" end
            copy.age=math.max(0,now-row.time)
            rows[#rows+1]=copy;seen[k]=true
        end
    end
    for _, snapshot in pairs(self.snapshots) do
        if now-snapshot.time < self.TTL and (not guildFilter or guildFilter=="" or guildFilter==snapshot.guild) then
            for _, row in ipairs(snapshot.rows) do
                local key = row.name:lower()
                if not seen[key] and (search == "" or (row.name .. " " .. row.guild .. " " .. (showZone and row.zone or "")):lower():find(search,1,true)) then
                    seen[key] = true
                    local c = ns.Copy(row)
                    if not showZone then c.zone="" end
                    c.source, c.reporter, c.age = snapshot.source,snapshot.reporter,math.max(0,now-snapshot.time)
                    rows[#rows+1] = c
                end
            end
        end
    end
    if unsorted then return rows end
    table.sort(rows, function(a,b)
        if a.guild:lower() ~= b.guild:lower() then return a.guild:lower() < b.guild:lower() end
        return a.name:lower() < b.name:lower()
    end)
    return rows
end
function M:Summary(now)
    now = nowValue(now)
    -- The HUD needs a unique count, not a copied and sorted roster.
    local seen = {}
    local result = { online=0, guilds={}, fresh=0, total=#ns.db.guilds, oldestAge=0 }
    if not ns.Access:Can("roster") then return result end
    for key,row in pairs(self.individuals) do
        if now-row.time<110 then result.online=result.online+1;seen[key]=true end
    end
    for _, guild in ipairs(ns.db.guilds) do
        local s = self.snapshots[guild:lower()]
        local age = s and math.max(0,now-s.time) or nil
        local fresh = s ~= nil and age < self.TTL
        result.guilds[#result.guilds+1] = { name=guild,count=s and #s.rows or 0,
            fresh=fresh,age=age,source=s and s.source or nil }
        if fresh then
            result.fresh = result.fresh+1
            result.oldestAge = math.max(result.oldestAge,age)
            for _,row in ipairs(s.rows) do
                local key=row.name:lower()
                if not seen[key] then seen[key]=true; result.online=result.online+1 end
            end
        end
    end
    return result
end

-- Personal annotations are deliberately separate from shared roster snapshots.
function M:Personal()
    if type(GuildLoomPersonal)~="table" then GuildLoomPersonal={schema=1,scopes={}} end
    if type(GuildLoomPersonal.scopes)~="table" then GuildLoomPersonal.scopes={} end
    local realm=ns:RealmKey() or "Realm"
    local faction=UnitFactionGroup and UnitFactionGroup("player") or "Faction"
    local key=tostring(realm)..":"..tostring(faction)..":"..ns.db.network
    local p=GuildLoomPersonal.scopes[key]
    if type(p)~="table" then p={};GuildLoomPersonal.scopes[key]=p end
    for _,field in ipairs({"favorites","notes","mains"}) do if type(p[field])~="table" then p[field]={} end end
    return p
end
function M:IsFavorite(name) local full=ns:CanonicalName(name);return full and self:Personal().favorites[full:lower()]==true or false end
function M:SetFavorite(name,value)
    local full=ns:CanonicalName(name);if not full then return nil,L["Invalid character name."] end
    local favorites=self:Personal().favorites
    if value and not favorites[full:lower()] then local n=0;for _ in pairs(favorites) do n=n+1 end;if n>=1000 then return nil,L["Up to 1,000 favorites per network."] end end
    self:Personal().favorites[full:lower()]=value and true or nil;ns:Changed();return true
end
function M:Note(name) local full=ns:CanonicalName(name);local value=full and self:Personal().notes[full:lower()];return type(value)=="string" and value or "" end
function M:SetNote(name,value)
    local full=ns:CanonicalName(name)
    if not full or type(value)~="string" or #value>256 or value:find("[%c]") then return nil,L["Notes can contain up to 256 bytes without control characters."] end
    local notes=self:Personal().notes
    if value~="" and not notes[full:lower()] then local n=0;for _ in pairs(notes) do n=n+1 end;if n>=1000 then return nil,L["Up to 1,000 private notes per network."] end end
    notes[full:lower()]=value~="" and value or nil;ns:Changed();return true
end
function M:Main(name)
    local full=ns:CanonicalName(name);if not full then return nil end
    local mains=self:Personal().mains;local seen={}
    for _=1,32 do
        if seen[full:lower()] then return nil end;seen[full:lower()]=true
        local target=mains[full:lower()]
        if type(target)~="string" then return full end
        full=ns:CanonicalName(target);if not full then return nil end
    end
end
function M:SetMain(name,value)
    local full=ns:CanonicalName(name);if not full or type(value)~="string" then return nil,L["Invalid character name."] end
    local mains=self:Personal().mains;local target=value~="" and ns:CanonicalName(value) or nil
    if value~="" and not target then return nil,L["Enter your main character's full name."] end
    if target then
        local cursor=target;local seen={}
        for depth=1,32 do
            if cursor:lower()==full:lower() or seen[cursor:lower()] then return nil,L["This link would create a loop."] end
            seen[cursor:lower()]=true
            local nextName=mains[cursor:lower()];if not nextName then break end
            if depth==32 then return nil,L["This chain of main characters is too long."] end
            cursor=ns:CanonicalName(nextName);if not cursor then return nil,L["Invalid existing link."] end
        end
    end
    if target and not mains[full:lower()] then local n=0;for _ in pairs(mains) do n=n+1 end;if n>=1000 then return nil,L["Up to 1,000 main character links per network."] end end
    mains[full:lower()]=target
    if ns.Loot and ns.Loot.LinksChanged then ns.Loot:LinksChanged() end
    ns:Changed();return true
end
function M:DisplayName(name)
    local full=ns:CanonicalName(name);if not full then return tostring(name or "") end
    if ns:RegionalNames() then return full end
    local player,realm=full:match("^(.+)%-(.+)$")
    local ownRealm=ns:RealmKey() or ""
    return realm and realm:lower()==ownRealm:gsub("%s",""):lower() and player or full
end
function M:ProfileLabel(name,nickname,displayMain)
    local label = nickname
    if not label or label=="" then
        if not displayMain or displayMain=="" or displayMain:lower()==name:lower() then return end
        label = self:DisplayName(displayMain)
    end
    if label:lower()~=self:DisplayName(name):lower() then return label end
end
function M:GuildTag(guild)
    local used={}
    for i,name in ipairs(ns.db.guilds) do
        local tag=name:match("^([A-Z][A-Z]+)%s") or name:match("^([A-Z][A-Z]+)$") or ""
        tag=tag:sub(1,6)
        if tag=="" then for word in name:gmatch("[%w]+") do tag=tag..word:sub(1,1):upper() end;tag=tag:sub(1,6) end
        if tag=="" then tag="G"..i end
        local base,n=tag,1;while used[tag] do n=n+1;tag=base..n end;used[tag]=true
        if name==guild then return tag end
    end
    return "?"
end
local function currentZone()
    local zone
    if GetRealZoneText then zone=GetRealZoneText() end
    if issecretvalue and issecretvalue(zone) then return nil end
    if not zone and GetZoneText then zone=GetZoneText() end
    if issecretvalue and issecretvalue(zone) then return nil end
    return type(zone)=="string" and zone or nil
end
function M:RosterRows(options,now,unsorted)
    local o=options or {};local result={};local zone=currentZone();local query=tostring(o.search or ""):lower()
    local rows=self:Rows(nil,o.guild,now,true)
    if #rows==0 then return result end
    -- Snapshot names are already canonical. Resolve the saved scope just once
    -- per view and only walk a main-character chain when there is a link.
    local personal=self:Personal()
    local keys={}
    local access=ns.Access
    local me=access.name and access.name:lower()
    for _,row in ipairs(rows) do
        local identity=row.name:lower()
        row.favorite=personal.favorites[identity]==true
        local note=personal.notes[identity]
        row.note=type(note)=="string" and note or ""
        if identity==me or access.online[identity] then
            row.nickname,row.displayMain=access:Profile(row.name)
            row.alias=self:ProfileLabel(row.name,row.nickname,row.displayMain)
        end
        keys[row]=row.alias and row.alias:lower().." "..identity or identity
        if row.displayMain and row.source=="individual" and not row.guest then
            row.affiliation=identity==row.displayMain:lower() and L["Guildless"]
                or string.format(L["Alt · %s"],self:DisplayName(row.displayMain))
        end
        -- A public profile is display data. Only private links or existing
        -- membership associations can collapse another character's row.
        row.main=personal.mains[identity] and self:Main(row.name) or row.main or row.name
        row.sameZone=zone~=nil and zone~="" and row.zone==zone
        local matches=true
        if query~="" then
            local localized=LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[row.class] or row.class
            matches=table.concat({row.name,row.guild,row.zone,row.class,localized,row.note,row.main or "",
                row.nickname or "",row.displayMain or ""}," "):lower():find(query,1,true)
        end
        if matches and (not o.class or o.class==row.class)
            and (not o.minLevel or row.level>=o.minLevel) and (not o.maxLevel or row.level<=o.maxLevel)
            and (not o.myZone or row.sameZone) and (not o.favorites or row.favorite) then result[#result+1]=row end
    end
    if unsorted then return result,keys end
    local key=o.sort or "name"
    table.sort(result,function(a,b)
        if key=="name" then
            if o.descending then return keys[a]>keys[b] end
            return keys[a]<keys[b]
        end
        local av,bv=a[key],b[key];if type(av)=="string" then av,bv=av:lower(),bv:lower() end
        if av~=nil and bv~=nil and av~=bv then if o.descending then return av>bv else return av<bv end end
        return keys[a]<keys[b]
    end)
    if o.collapseAlts then
        local groups,collapsed={},{}
        for _,row in ipairs(result) do local identity=(row.main or row.name):lower()
            local group=groups[identity]
            if not group then row.alts={};groups[identity]=row;collapsed[#collapsed+1]=row
            else group.alts[#group.alts+1]=row.name end
        end;result=collapsed
    end
    return result
end
function M:HoverRows(limit,offset,now)
    limit=limit or 14;offset=math.max(0,offset or 0)
    local groups={};for _,guild in ipairs(ns.db.guilds) do groups[guild]={} end
    local rows,keys=self:RosterRows({},now,true)
    for _,row in ipairs(rows) do local group=groups[row.guild];if group then group[#group+1]=row end end
    for _,group in pairs(groups) do table.sort(group,function(a,b)
        if a.favorite~=b.favorite then return a.favorite end
        if a.sameZone~=b.sameZone then return a.sameZone end
        return keys[a]<keys[b]
    end) end
    local order,index={},1
    while true do
        local added=false
        for _,guild in ipairs(ns.db.guilds) do local row=groups[guild][index];if row then order[#order+1]=row;added=true end end
        if not added then break end;index=index+1
    end
    offset=math.min(offset,math.max(0,#order-limit));local result={}
    for i=offset+1,math.min(#order,offset+limit) do result[#result+1]=order[i] end
    return result,#order,offset
end
