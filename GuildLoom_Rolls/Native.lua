-- Forever 1.60.1 (71619). The only roll action is a player's explicit choice.
local _,private=...
local ns,R=private.ns,private.R
if not R then return end
local frame,state
local function safe(value)
    if not issecretvalue or not issecretvalue(value) then return value end
    return nil
end
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok then return safe(value) end
end
local function integer(n,lo,hi)
    return type(safe(n))=="number" and n>=lo and n<=hi and n%1==0
end
local function text(s)
    return type(safe(s))=="string" and #s>0 and #s<=1024 and not s:find("%c") and s or nil
end
local function player(s)
    if not text(s) then return end
    s=s:match("|Hplayer:([^:|]+)") or s
    if not s:find("|",1,true) then return ns:CanonicalName(s) end
end
local function me()
    return player(read(ns.PlayerName,ns))
end
local function unit(token)
    local name=player(read(GetUnitName,token))
    if name and name:find(" ",1,true) then return name end
    local ok,first,last=pcall(UnitFullName or UnitName,token)
    if ok and text(first) and text(last) and not first:find(" ",1,true) then
        return player(first..(ns:RegionalNames() and " " or "-")..last)
    end
    return name or ok and player(first) or nil
end
local function raidMember(i)
    return player(read(GetRaidRosterInfo,i)) or unit("raid"..i)
end
function R:Members()
    local list,seen={},{}
    local function add(name)
        if name and not seen[name:lower()] and #list<40 then
            list[#list+1],seen[name:lower()]=name,true
        end
    end
    add(me())
    if read(IsInRaid) then
        -- Sparse raid slots can extend beyond GetNumGroupMembers().
        for i=1,40 do add(raidMember(i)) end
    elseif read(IsInGroup) then
        for i=1,4 do add(unit("party"..i)) end
    end
    return list
end
local function masterName()
    local ok,method,party,raid=pcall(C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod)
    if not ok or (safe(method)~=2 and safe(method)~="master")
        or issecretvalue and (issecretvalue(raid) or issecretvalue(party)) then return end
    if read(IsInRaid) and integer(raid,1,40) then return raidMember(raid)
    elseif party==0 then return me()
    elseif integer(party,1,4) then return unit("party"..party) end
end
function R:IsMaster(name)
    name=player(name)
    local master=masterName()
    return master and name and master:lower()==name:lower() or false
end

local function itemID(link)
    local id=text(link) and tonumber(link:match("|Hitem:(%d+)") or link:match("^item:(%d+)"))
    if integer(id,1,100000000) then return id end
end
local function itemInfo(link,icon,name,quality,count)
    local id=itemID(link)
    if not id then return end
    if not text(name) then name=link:match("%[([^%[%]]+)%]") end
    if not text(name) or name:find("|",1,true) then return end
    return {link=link,itemID=id,item=name,icon=integer(icon,1,2147483647) and icon or text(icon),
        quality=integer(quality,0,8) and quality or 1,amount=integer(count,1,999999) and count or 1}
end
local function rollInfo(id)
    local ok,icon,name,count,quality,bop,need,greed,de,_,_,_,_,transmog=pcall(GetLootRollItemInfo,id)
    if not ok or not integer(quality,0,8) then return end
    local info=itemInfo(read(GetLootRollItemLink,id),icon,name,quality,count)
    if info then
        info.canNeed,info.canGreed,info.canDE=safe(need)==true,safe(greed)==true,safe(de)==true
        info.keepBlizzard=safe(transmog)==true or (issecretvalue and
            (issecretvalue(transmog) or issecretvalue(need) or issecretvalue(greed) or issecretvalue(de)))
        info.bop,info.rollID,info.master=safe(bop)==true,id,false
        return info
    end
end
local function resolve(key)
    return R.live[key] or R.recent and R.recent[key]
end
local function openRoll(rec,now)
    local info=rollInfo(rec.id)
    if not info then return end
    local left=read(GetLootRollTimeLeft,rec.id)
    if left==0 then return end
    if integer(left,1,3600000) then rec.ends=now+left/1000 end
    info.ends,info.key=rec.ends,rec.key
    rec.ready=R:Drop(info)~=nil
end
local function start(id,duration,handle)
    if not integer(id,0,4294967295) or not integer(duration,1,3600000) then return end
    if not integer(handle,0,4294967295) then handle=nil end
    local now=GetTime()
    local old=state.rolls[id]
    if old and old.handle==handle and R.live[old.key] then return end
    local rec={id=id,handle=handle,key=table.concat({"g",GetServerTime(),id,handle or 0},":"),
        ends=now+duration/1000,retryUntil=now+5}
    state.rolls[id]=rec
    openRoll(rec,now)
end
local choices={pass=0,need=1,greed=2,de=3}
-- The native window is the fallback whenever the HUD cannot submit a vote.
function R:CanReplaceRoll(d)
    if not state or not d or d.demo or d.master or d.reason or d.keepBlizzard
        or type(RollOnLoot)~="function" or type(GetLootRollItemInfo)~="function"
        or self.live[d.key]~=d then return false end
    local rec=state.rolls[d.rollID]
    return rec and rec.key==d.key and not rec.cancelled and rec.ends>GetTime()
        and integer(read(GetLootRollTimeLeft,d.rollID),1,3600000)
        and itemID(read(GetLootRollItemLink,d.rollID))==d.itemID
end
local function roll(drop,choice)
    if not state or not R:Active() or not drop or R.live[drop.key]~=drop or not choices[choice] then return end
    if drop.master or drop.demo or drop.picked or drop.reason or drop.pending and drop.pending>GetTime() then return end
    local rec=state.rolls[drop.rollID]
    if not rec or rec.key~=drop.key or rec.ends<=GetTime() then return end
    local id=rec.id
    local info=rollInfo(id)
    local left=read(GetLootRollTimeLeft,id)
    if not info or info.itemID~=drop.itemID or not integer(left,1,3600000)
        or (choice=="need" and not info.canNeed) or (choice=="greed" and not info.canGreed)
        or (choice=="de" and not info.canDE) then return end
    -- Bind-on-pickup and disenchant confirmation remain entirely native.
    -- No speculative self-vote. The player can still cancel confirmation.
    local ok,result=pcall(RollOnLoot,id,choices[choice])
    return ok and not (issecretvalue and issecretvalue(result)) and result~=false
end
function R:NativeRoll(drop,choice)
    local ok,sent=pcall(roll,drop,choice)
    if ok and sent then return true end
    if self.SyncRollFrames and drop and self.live and self.live[drop.key]==drop then
        drop.keepBlizzard=true
        self:SyncRollFrames()
    end
    return nil,ns.L["Use the Blizzard loot window for this roll."]
end

-- A loot handle identifies a history entry, not a RollOnLoot ID. Trash
-- encounters use encounterID 0. Never guess between two identical drops.
local function match(handle,id)
    local found
    if handle then
        for _,rec in pairs(state.rolls) do
            if rec.handle==handle then
                local drop=resolve(rec.key)
                if drop and (not id or drop.itemID==id) then return drop end
            end
        end
    end
    if not id then return end
    for _,d in pairs(R.live) do
        if d.itemID==id and not d.master and not d.demo then
            if found then return end
            found=d
        end
    end
    if found and not handle then
        for _,d in pairs(R.recent or {}) do
            if d.itemID==id and not d.master and not d.demo then return end
        end
    end
    if found and handle then
        local rec=state.rolls[found.rollID]
        if rec and rec.handle and rec.handle~=handle then return end
    end
    return found
end
local function vote(drop,name,choice,n)
    if name and choice then R:Vote(drop,name,choice,integer(n,1,100) and n or nil) end
end
-- Enum.EncounterLootDropRollState is distinct from RollOnLoot.
local historyChoices={[0]="need",[1]="need",[2]="unknown",[3]="greed",[5]="pass"}
local function history(encounter,key,info)
    if not integer(encounter,0,4294967295) or not integer(key,0,4294967295) then return end
    if not info then info=read(C_LootHistory and C_LootHistory.GetSortedInfoForDrop,encounter,key) end
    if type(safe(info))~="table" then return end
    local id=itemID(info.itemHyperlink)
    local drop=match(key,id)
    if not drop or (id and id~=drop.itemID) then return end
    local rec=state.rolls[drop.rollID]
    if rec then rec.encounter,rec.handle=encounter,key end
    local winner,own
    local function update(row,won)
        if type(safe(row))~="table" then return end
        local name=safe(row.isSelf) and me() or player(row.playerName)
        if safe(row.isSelf) then own=true end
        local choice=historyChoices[safe(row.state)]
        vote(drop,name,choice,row.roll)
        if name and (won or safe(row.isWinner)) then winner=name end
    end
    local rows=safe(info.rollInfos)
    if type(rows)=="table" then
        for i=1,math.min(40,#rows) do update(rows[i]) end
    end
    if not own and safe(info.playerRollState) then vote(drop,me(),historyChoices[info.playerRollState]) end
    update(info.winner,true)
    if drop.winner then return end
    if winner then R:Finish(drop,winner,"won")
    elseif safe(info.allPassed) then R:Finish(drop,nil,"passed") end
end

local function member(name)
    for _,who in ipairs(R:Members()) do if who:lower()==name:lower() then return true end end
end
local function place()
    local ok,name,_,_,_,_,_,_,map=pcall(GetInstanceInfo)
    if ok and text(name) then return name.."/"..(integer(map,0,10000000) and map or "") end
    return text(read(GetRealZoneText))
end
-- Loot council decisions can take longer than the HUD countdown. Keep a
-- bounded watch in memory only, scoped to this group, instance and master.
local function watch(d,master)
    if not d or d.demo or not d.master or state.watch[d.key] then return end
    local count,oldest=0
    for k,w in pairs(state.watch) do
        count=count+1
        if not oldest or w.untilTime<state.watch[oldest].untilTime then oldest=k end
    end
    if count>=80 then state.watch[oldest]=nil end
    state.watch[d.key]={drop=d,owner=d.source or master or masterName(),place=place(),untilTime=GetTime()+900}
end
local function receipt(id,name)
    local master=masterName()
    if not master then return end
    local where,now=place(),GetTime()
    for _,d in pairs(R.live) do
        if d.itemID==id and not d.demo then
            if not d.master then return end
            watch(d,master)
        end
    end
    local found
    for key,w in pairs(state.watch) do
        local d=w.drop
        if d.key==key and not d.winner and d.itemID==id and w.owner==master and w.place==where
            and w.untilTime>now and (R.live[key] or where and d.reason=="expired") then
            -- Identical active slots from one corpse are interchangeable.
            -- Different sources or competing late awards are ambiguous.
            if found and (found.reason or d.reason or found.key:match("^(.+):")~=key:match("^(.+):")) then return end
            if not found or key<found.key then found=d end
        end
    end
    if not found or not member(name) then return end
    if not R.live[found.key] then R.recent[found.key]=found end
    return found
end
local function leave()
    state.watch,state.open,state.scanUntil={},nil,nil
    for _,d in pairs(R.live) do if d.master and not d.demo then R:Finish(d,nil,"cancelled") end end
end
local function masterKey(slot,id)
    local guid=text(read(GetLootSourceInfo,slot))
    local suffix=":"..id..":"..slot
    if guid and guid:match("^[%w%-]+$") then return "m:"..guid:sub(-24)..suffix end
    -- If no source GUID is available, reuse an outstanding identical slot
    -- instead of announcing the same offer every time the window opens.
    for key in pairs(state.watch) do
        if R.live[key] and key:match("^m:t%d+"..suffix.."$") then return key end
    end
    return "m:"..state.open..suffix
end
-- Only the actual master looter can originate an offer. A loot slot
-- disappearing is not proof of an award. Wait for LOOT_ITEM instead.
local function scanLoot(now)
    if not state.open then return end
    local master=masterName()
    if not master then return end
    local count,threshold=read(GetNumLootItems),read(GetLootThreshold)
    if not integer(count,1,100) or not integer(threshold,0,8) then return end
    local incomplete=false
    for slot=1,count do
        if read(GetLootSlotType,slot)==1 then
            local ok,icon,name,amount,_,quality,_,quest=pcall(GetLootSlotInfo,slot)
            if not ok or not integer(quality,0,8) then incomplete=true
            elseif quality>=threshold and not (issecretvalue and issecretvalue(quest)) and not quest then
                local link=read(GetLootSlotLink,slot)
                local info=itemInfo(link,icon,name,quality,amount)
                if not info then incomplete=true
                else
                    -- A corpse GUID survives re-opening the loot window.
                    -- Keep the slot to distinguish two copies on one corpse.
                    info.key=masterKey(slot,info.itemID)
                    if not resolve(info.key) and not state.watch[info.key] then
                        info.master,info.ends=true,now+180
                        local drop=R:Drop(info)
                        watch(drop,master)
                        if drop and R.SendDrop and master==me() then R:SendDrop(drop) end
                    end
                end
            end
        end
    end
    if not incomplete then state.scanUntil=nil end
end

-- Parse Blizzard's localized message templates. Forever prefixes roll
-- lines with a lootHistory link whose argument shifts positional fields.
local function clean(s)
    local stripped=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|cn[%w_]+:",""):gsub("|r","")
    return (stripped:gsub("^|HlootHistory:[^|]+|h.-|h[:%s]*",""))
end
local function literal(s)
    return (s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1"))
end
local function formats()
    local list,manual={}
    -- Fields are player, item, roll number, quantity and roll bounds.
    local function add(key,fields,choice,result)
        local template=text(_G[key])
        if not template then return end
        local offset=template:find("|HlootHistory:",1,true) and 1 or 0
        template=clean(template)
        local order,pattern,pos={},"^",1
        while true do
            local start,stop,index,kind=template:find("%%(%d*%$?)([sd])",pos)
            if not start then break end
            local slot=index=="" and #order+1 or (tonumber(index:match("%d+")) or 0)-offset
            if slot<1 or slot>#fields or #order>=#fields then return end
            order[#order+1]=fields:sub(slot,slot)
            pattern=pattern..literal(template:sub(pos,start-1))..(kind=="d" and "(%d+)" or "(.-)")
            pos=stop+1
        end
        if #order==#fields then
            local fmt={pattern=pattern..literal(template:sub(pos)).."$",order=order,choice=choice,result=result}
            if key=="RANDOM_ROLL_RESULT" then manual=fmt else list[#list+1]=fmt end
        end
    end
    -- "Everyone passed" and "You won" can also match generic player
    -- templates in some locales. Prefer specific templates first.
    add("LOOT_ROLL_ALL_PASSED","i",nil,"passed")
    for key,choice in pairs({NEED="need",GREED="greed",DE="de",DISENCHANT="de",PASSED="pass"}) do
        add("LOOT_ROLL_"..key.."_SELF","i",choice)
        add("LOOT_ROLL_"..key,"pi",choice)
        if choice~="pass" then
            add("LOOT_ROLL_ROLLED_"..key,"nip",choice)
            add("LOOT_ROLL_YOU_WON_NO_SPAM_"..key,"ni",choice,"won")
            add("LOOT_ROLL_WON_NO_SPAM_"..key,"pni",choice,"won")
        end
    end
    add("LOOT_ROLL_YOU_WON","i",nil,"won")
    add("LOOT_ROLL_WON","pi",nil,"won")
    add("LOOT_ITEM_SELF_MULTIPLE","iq","master","won")
    add("LOOT_ITEM_SELF","i","master","won")
    add("LOOT_ITEM_MULTIPLE","piq","master","won")
    add("LOOT_ITEM","pi","master","won")
    add("RANDOM_ROLL_RESULT","pnlh")
    return list,manual
end
local function parse(line,fmt)
    local fields={line:match(fmt.pattern)}
    if fields[1] then
        local values={}
        for i,role in ipairs(fmt.order) do values[role]=fields[i] end
        return values
    end
end
local function randomRoll(line)
    if not R.ManualRoll or not state.manual or not text(line) then return end
    local values=parse(clean(line),state.manual)
    if not values then return end
    local name=player(values.p)
    local n,low,high=tonumber(values.n),tonumber(values.l),tonumber(values.h)
    if name and integer(low,0,1000000) and integer(high,low,1000000) and integer(n,low,high) and member(name) then
        R:ManualRoll(name,n,low,high)
    end
end
local function lootLine(line)
    if not next(state.rolls) and not next(state.watch) and not next(R.live) then return end
    if not text(line) or not line:find("|Hitem:",1,true) then return end
    local handle=tonumber(line:match("|HlootHistory:(%d+)"))
    line=clean(line)
    for _,fmt in ipairs(state.formats) do
        local values=parse(line,fmt)
        if values then
            local id=itemID(values.i)
            local name=player(values.p or me())
            if not id or not name then return end
            local drop
            if fmt.choice=="master" then drop=receipt(id,name) else drop=match(handle,id) end
            if not drop then return end
            if fmt.result=="passed" then R:Finish(drop,nil,"passed");return end
            vote(drop,name,fmt.choice,tonumber(values.n))
            if fmt.result=="won" then R:Finish(drop,name,"won") end
            return
        end
    end
end

local function cancel(id)
    if not integer(id,0,4294967295) then return end
    local rec=state.rolls[id]
    if rec then
        rec.cancelled=true
        local drop=R.live[rec.key]
        if drop then R:Finish(drop,nil,"cancelled") end
    end
end
local events={
    START_LOOT_ROLL=start,
    CANCEL_LOOT_ROLL=cancel,
    CANCEL_ALL_LOOT_ROLLS=function() for id in pairs(state.rolls) do cancel(id) end end,
    CHAT_MSG_LOOT=lootLine,
    CHAT_MSG_SYSTEM=randomRoll,
    LOOT_HISTORY_UPDATE_DROP=history,
    LOOT_HISTORY_UPDATE_ENCOUNTER=function(encounter)
        if not integer(encounter,0,4294967295) or not next(state.rolls) then return end
        local rows=read(C_LootHistory and C_LootHistory.GetSortedDropsForEncounter,encounter)
        if type(rows)=="table" then
            for i=1,math.min(64,#rows) do
                local row=safe(rows[i])
                if type(row)=="table" then history(encounter,row.lootListKey,row) end
            end
        end
    end,
    MAIN_SPEC_NEED_ROLL=function(id,n)
        local rec=state.rolls[safe(id)]
        local drop=rec and resolve(rec.key)
        if drop then vote(drop,me(),"need",n) end
    end,
    LOOT_ROLLS_COMPLETE=function(handle)
        if not integer(handle,0,4294967295) then return end
        local drop=match(handle,nil)
        if not drop or drop.winner then return end
        history(state.rolls[drop.rollID].encounter or 0,handle)
        if R.live[drop.key] then R:Finish(drop,nil,"expired") end
    end,
    LOOT_ITEM_ROLL_WON=function(link,_,kind,n)
        local id=itemID(link)
        local drop=id and match(nil,id)
        if drop then
            local name=me()
            if name then
                vote(drop,name,({[1]="need",[2]="greed",[3]="de"})[safe(kind)],n)
                R:Finish(drop,name,"won")
            end
        end
    end,
    LOOT_OPENED=function()
        state.open,state.scanUntil="t"..GetServerTime(),GetTime()+3
        scanLoot(GetTime())
    end,
    LOOT_SLOT_CHANGED=function() scanLoot(GetTime()) end,
    LOOT_CLOSED=function() state.open,state.scanUntil=nil,nil end,
    GROUP_LEFT=leave,
    PLAYER_LEAVING_WORLD=leave,
    PARTY_LOOT_METHOD_CHANGED=leave,
}
local function dispatch(_,event,...)
    if state and R:Active() and events[event] then pcall(events[event],...) end
end
function R:NativeTick(now)
    if not state or not self:Active() then return end
    if state.scanUntil and now<=state.scanUntil then pcall(scanLoot,now) end
    for _,d in pairs(self.live) do if d.master then watch(d) end end
    for key,w in pairs(state.watch) do
        if now>=w.untilTime or w.drop.key~=key then state.watch[key]=nil end
    end
    for id,rec in pairs(state.rolls) do
        if rec.ready or rec.cancelled then
            if not resolve(rec.key) then state.rolls[id]=nil end
        elseif now>rec.retryUntil or now>=rec.ends then state.rolls[id]=nil
        else pcall(openRoll,rec,now) end
    end
end
function R:StartNative()
    if state or not self:Active() then return end
    frame=frame or CreateFrame("Frame")
    state={rolls={},watch={}}
    state.formats,state.manual=formats()
    frame:SetScript("OnEvent",dispatch)
    for event in pairs(events) do pcall(frame.RegisterEvent,frame,event) end
end
function R:StopNative()
    state=nil
    if frame then
        pcall(frame.SetScript,frame,"OnEvent",nil)
        if not pcall(frame.UnregisterAllEvents,frame) and frame.UnregisterEvent then
            for event in pairs(events) do pcall(frame.UnregisterEvent,frame,event) end
        end
    end
end
