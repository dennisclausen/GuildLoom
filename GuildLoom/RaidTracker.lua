-- Local observations only. This module never reads or mutates RCLC's tables,
-- registers callbacks, or sends the roster to other clients.
local _,ns=...
local M=ns.Loot
local MAX_SESSIONS,MAX_MEMBERS=32,80
local RESUME_SECONDS,EXIT_SECONDS=600,180
local state={}

local function store()
    local plugin=ns.LootCouncil
    if plugin and plugin.enabled and type(plugin.db)=="table" and ns.Plugins:IsEnabled("loot") then
        return plugin.db
    end
end

-- Check saved rows once per load. An incomplete save must not break the
-- group's next roster event or the reports page.
local function sessions(db)
    if state.checked and state.checked==db.raidSessions then return db.raidSessions end
    local rows={}
    if type(db.raidSessions)=="table" then
        for i=1,MAX_SESSIONS do
            local r=db.raidSessions[i]
            if type(r)=="table" and type(r.id)=="string" and type(r.instance)=="string"
                and type(r.title)=="string" and type(r.start)=="number" and type(r.last)=="number"
                and r.start<=r.last and (r.finish==nil or type(r.finish)=="number")
                and type(r.members)=="table" then
                local members,n={},0
                for key,name in pairs(r.members) do
                    if type(name)=="string" and key==name:lower() then
                        members[key],n=name,n+1
                        if n>=MAX_MEMBERS then break end
                    end
                end
                r.members=members
                rows[#rows+1]=r
            end
        end
    end
    state.checked,db.raidSessions=rows,rows
    return rows
end
local function secret(value)
    return issecretvalue and issecretvalue(value)
end
local function words(s)
    return " "..s:lower():gsub("’",""):gsub("'",""):gsub("[%s%p]+"," "):gsub("^ ",""):gsub(" $","").." "
end
-- Whole words only. In particular "MC" in a player's name is not a match.
-- Unknown raids work too, using the full instance name in the client's locale.
local zones={}
for _,group in ipairs({
    {"MC","Molten Core","Geschmolzener Kern"},
    {"BWL","Blackwing Lair","Pechschwingenhort"},
    {"Ony","Onyxia","Onyxia's Lair","Onyxias Hort"},
    {"ZG","Zul'Gurub"},
    {"Naxx","Naxxramas"},
    {"AQ20","AQ 20","Ruins of Ahn'Qiraj","Ruinen von Ahn'Qiraj"},
    {"AQ40","AQ 40","Temple of Ahn'Qiraj","Tempel von Ahn'Qiraj"},
    {"Hyjal","Hyjal Summit","Hyjalgipfel"},
    {"UBRS","Upper Blackrock Spire","Blackrock Spire","Obere Schwarzfelsspitze","Schwarzfelsspitze"},
}) do
    for i,name in ipairs(group) do group[i]=words(name);zones[group[i]]=group end
end
local function aliases(instance)
    local key=words(instance)
    return zones[key] or zones[key:gsub("^ der "," "):gsub("^ die "," ")] or {key}
end
-- Awards may arrive from a master looter using another client language.
function M:InstanceKey(instance)
    return type(instance)=="string" and instance~="" and aliases(instance)[1] or nil
end
local function matches(text,keys)
    local value=words(text or "")
    for _,key in ipairs(keys) do
        if value:find(key,1,true) then return true end
    end
end
local function inWindow(event,stamp,manual)
    local f=event.fields
    local pull=tonumber(f[4])
    if not pull then return manual end -- Only the user can link a free-form event.
    return stamp>=pull-3600 and stamp<=pull+(tonumber(f[5]) or 180)*60+3600
end
local function calendar(db,stamp)
    local F=ns.Features
    if not F or not F.started or not ns.Access:Can("events") then return end
    local id=M:SelectedEvent()
    -- An old selection can still be useful for imports after a raid.
    -- Do not let it block the next live session.
    local selected=id and F:Find(id)
    if selected and inWindow(selected,stamp,true) then return selected,false end
    if db.autoRaid==false then return end
    local choice
    for _,event in ipairs(F:Events("",true)) do
        local f=event.fields
        if inWindow(event,stamp)
            and (matches(f[1],state.keys) or matches(f[3],state.keys)) then
            if choice then return end -- Never guess between overlapping events.
            choice=event
        end
    end
    return choice,choice~=nil
end

-- Some clients restrict individual roster fields in combat. Never infer
-- attendance from a signup, an offline character or a member outside the zone.
local function addMember(raid,name)
    if state.count>=MAX_MEMBERS or secret(name) or type(name)~="string" then return end
    local full=ns:CanonicalName(name)
    if not full or raid.members[full:lower()] then return end
    raid.members[full:lower()]=full
    state.count=state.count+1
end
local function sample(raid)
    local before=state.count
    addMember(raid,ns.Access.name)
    if GetRaidRosterInfo and state.count<MAX_MEMBERS then
        -- A sparse roster can have occupied slots beyond GetNumGroupMembers().
        for slot=1,40 do
            local ok,name,_,_,_,_,_,zone,online=pcall(GetRaidRosterInfo,slot)
            if ok and not secret(online) and (online==true or online==1) and not secret(zone) and zone==raid.instance then
                addMember(raid,name)
            end
        end
    end
    return before~=state.count
end
local function location()
    if not IsInRaid then return end
    local ok,grouped=pcall(IsInRaid)
    if not ok or secret(grouped) then return end
    if not grouped then return nil,false end
    if not GetInstanceInfo then return end
    local success,name,kind,_,_,capacity=pcall(GetInstanceInfo)
    if not success or secret(name) or secret(kind) then return end
    if kind=="raid" or (kind=="party" and not secret(capacity) and type(capacity)=="number" and capacity>5) then
        if type(name)=="string" and name~="" then return name,true end
        return
    end
    return nil,true
end

function M:RaidSessions()
    local db=store()
    return db and sessions(db) or {}
end
function M:CurrentRaid()
    local db=store()
    if db and db==state.db and db.trackRaids~=false and not state.away then return state.raid end
end
local function changed()
    if M.RaidUpdated then M:RaidUpdated() end
end
local function finish(notify)
    local raid=state.raid
    state={}
    if not raid then return end
    raid.finish=raid.last
    changed()
    if notify and M.OnRaidFinished then M:OnRaidFinished(raid) end
end
function M:StopRaidTracking()
    finish(false)
end
local function enter(db,instance,stamp)
    local rows=sessions(db)
    local raid=rows[1]
    if raid and not raid.finish and (raid.instance~=instance or stamp-raid.last>RESUME_SECONDS) then
        raid.finish=raid.last
    end
    if not raid or raid.finish then
        db.raidSerial=(tonumber(db.raidSerial) or 0)+1
        raid={id="r"..stamp.."-"..db.raidSerial,instance=instance,title=instance,start=stamp,last=stamp,members={}}
        table.insert(rows,1,raid)
        rows[MAX_SESSIONS+1]=nil
    end
    state={db=db,raid=raid,checked=rows,keys=aliases(instance),count=0}
    for _ in pairs(raid.members) do state.count=state.count+1 end
end
function M:RefreshRaid(event)
    -- Preserve an unfinished session across /reload or a short reconnect.
    -- StopRaidTracking may run immediately afterwards as plugins shut down.
    if event=="PLAYER_LOGOUT" then state={};return end
    local db=store()
    if not db or db.trackRaids==false or (state.db and state.db~=db) then
        self:StopRaidTracking()
        if not db or db.trackRaids==false then return end
    end
    local stamp=GetServerTime()
    if not stamp or stamp<=0 then return end
    if event=="GROUP_ROSTER_UPDATE" and state.sampled==stamp then return self:CurrentRaid() end
    local instance,grouped=location()
    if not instance then
        if state.raid then
            -- A wipe or loading screen need not end a raid. A confirmed
            -- departure, on the other hand, can produce the recap immediately.
            local paused=state.away
            state.away=grouped==nil and stamp or paused or stamp
            if (grouped==false and event=="GROUP_LEFT") or stamp-state.away>=(grouped==false and 10 or EXIT_SECONDS) then
                finish(true)
            elseif not paused then
                changed()
            end
        else
            local pending=db.raidSessions and sessions(db)[1]
            if pending and not pending.finish and stamp-pending.last>RESUME_SECONDS then
                pending.finish=pending.last
                changed()
            end
        end
        return
    end
    if state.raid and state.raid.instance~=instance then finish(true) end
    local update=not state.raid or state.away~=nil
    if not state.raid then enter(db,instance,stamp) end
    local raid=state.raid
    raid.last,state.away=stamp,nil
    if update or not event or not state.matchAt or stamp>=state.matchAt then
        local choice,automatic=calendar(db,stamp)
        local id,title=choice and choice.id,choice and choice.fields[1] or instance
        if raid.event~=id or raid.title~=title or raid.automatic~=(automatic==true) then update=true end
        raid.event,raid.title,raid.automatic=id,title,automatic==true
        state.matchAt=stamp+30
    end
    if update or state.sampled~=stamp then
        state.sampled=stamp
        if sample(raid) then update=true end
    end
    if update then changed() end
    return raid
end
function M:RaidTick(stamp)
    if state.nextTick and stamp<state.nextTick then return end
    self:RefreshRaid("TICK")
    state.nextTick=stamp+10
end
