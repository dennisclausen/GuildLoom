-- Local loot belongs to the current network. History keys come from RCLC,
-- never from a display name. Shared snapshots are kept separately.
local _,ns=...
local L,A=ns.L,ns.Access
local M={}
ns.Loot=M
-- Network invitations and publication of loot snapshots are independent.
-- An alt inheriting its main's rank cannot publish as that main.
function M:Publisher(name,kind)
    if not ns.Plugins:Active() then return false end
    local account=A.account
    local me=not name or name==A.name
    if me then
        if A.name~=account.main or account.guest or not A:Can("local") then return false end
    else
        local known=account.known[name:lower()]
        if not known or known.main~=name or known.role=="guest" or known.role=="twink"
            or account.blocked[name:lower()] then return false end
    end
    if ns.Ranks and ns.Ranks.For then
        local rank=ns.Ranks:For(name)
        if not rank or not rank.permissions.lootPublish then return false end
        return not kind or rank.permissions[kind=="history" and "plugin_loot" or "plugin_bis"]==true
    end
    name=name or A.name
    return name==account.owner or account.officers[name:lower()]==true
end
function M:Can(action)
    if not ns.Plugins:Active() or not (ns.LootCouncil.enabled or ns.BiS.enabled) then return false end
    if action=="publish" then return self:Publisher() end
    if action=="import" then return true end
    return ns.LootCouncil.enabled and (action=="award" or action=="voting" or action=="council")
end
function M:Changed()
    self.previous,self.history,self.itemIndex,self.reports,self.links=nil,nil,nil,nil,nil
    if ns.BiS and ns.BiS.enabled then ns.BiS:Invalidate() end
    if ns.Rolls and ns.Rolls.enabled then ns.Rolls:HistoryChanged() end
    local v=ns.LootUI
    if v and v.window and v.window:IsShown() then ns:DataChanged() end
end
function M:Events()
    local rows={}
    if not self:Can("import") or not A:Can("events") then return rows end
    for _,event in ipairs(ns.Features:Events("",true)) do
        local f=event.fields
        rows[#rows+1]={id=event.id,title=f[1],date=ns.Community.EventTimes(event) or f[2]}
    end
    return rows
end
function M:SelectedEvent()
    local db=ns.LootCouncil.db
    if not db or not db.event or not self:Can("import") then return end
    local event=ns.Features:Find(db.event)
    if event and event.kind=="EVENT" and not event.deleted and ns.Features:Visible(event) then return event.id end
end
function M:LinkedEvent(live)
    local id=self:SelectedEvent()
    if id and not live then return id end
    local db=ns.LootCouncil.db
    local raid=db and self.CurrentRaid and self:CurrentRaid()
    if not raid or not raid.event or (raid.automatic and db.autoRaid==false) or not A:Can("events") then return id end
    local event=ns.Features:Find(raid.event)
    if event and event.kind=="EVENT" and not event.deleted and ns.Features:Visible(event) then return event.id end
    return id
end
function M:EventWindow(live)
    local id=self:LinkedEvent(live)
    if not id then return end
    local f=ns.Features:Find(id).fields
    local pull=tonumber(f[4])
    -- Legacy events only have a free-form date.
    if not pull then return nil,nil,id end
    return pull-3600,pull+(tonumber(f[5]) or 180)*60+3600,id
end
function M:SelectEvent(id)
    local db=ns.LootCouncil.db
    if not db or not self:Can("import") then return nil,L["Access restricted"] end
    if id then
        local event=ns.Features:Find(id)
        if not event or event.kind~="EVENT" or event.deleted or not ns.Features:Visible(event) then
            return nil,L["Event not found."]
        end
    end
    db.event=id
    if self.RefreshRaid then self:RefreshRaid() end
    return true,id and L["Raid linked."] or L["Raid unlinked."]
end
local function valid(r)
    if type(r)~="table" or (r.item~=nil and type(r.item)~="string")
        or (r.response~=nil and type(r.response)~="string") then return false end
    return type(r.id)=="string" and #r.id<=30 and r.id:match("^%d+%-%d+$")
        and type(r.name)=="string" and ns:CanonicalName(r.name)==r.name and type(r.itemID)=="number"
        and r.itemID>=1 and r.itemID<=100000000 and r.itemID%1==0 and type(r.time)=="number"
        and r.time==tonumber(r.id:match("^%d+")) and r.time>0 and r.time<=GetServerTime()+300
end
local function newer(a,b)
    if a.time~=b.time then return a.time>b.time end
    return a.id>b.id
end
local function historyStore()
    local db=ns.LootCouncil.db
    if not db then return end
    if type(db.awards)~="table" then db.awards={} end
    return db.awards
end
function M:Record(row,source)
    if not self:Can(source) or (source~="import" and source~="award") then return nil,"denied" end
    if not valid(row) then return nil,"invalid" end
    local awards=historyStore()
    if not awards then return nil,"denied" end
    if awards[row.id] then return nil,"duplicate" end
    local first,last,eventID=self:EventWindow(source=="award")
    if first and (row.time<first or row.time>last) then
        if source=="import" then return nil,"outside" end
        eventID=nil
    end
    local count,oldest=0,nil
    for id,entry in pairs(awards) do
        if type(entry)~="table" or type(entry.time)~="number" or id~=entry.id then awards[id]=nil
        else
            count=count+1
            if not oldest or newer(oldest,entry) then oldest=entry end
        end
    end
    if count>=1000 then
        if not newer(row,oldest) then return nil,"old" end
        awards[oldest.id]=nil
    end
    local copy=ns.Copy(row)
    copy.issuer,copy.event,copy.shared=A.name,eventID,false
    local raid=self.CurrentRaid and self:CurrentRaid()
    if raid and row.time>=raid.start and (source=="award" or (eventID and raid.event==eventID)
        or (not eventID and row.instance and row.instance==raid.instance)) then copy.raid=raid.id end
    awards[row.id]=copy
    self.previous,self.history,self.itemIndex,self.reports=nil,nil,nil,nil
    if ns.LootSync and ns.LootSync.HistoryChanged then ns.LootSync:HistoryChanged() end
    if source=="award" then self:Changed() end
    return true
end
function M:LocalHistory()
    local list={}
    if self:Can("import") then
        for _,entry in pairs(historyStore() or {}) do
            if valid(entry) then list[#list+1]=entry end
        end
        table.sort(list,newer)
    end
    return list
end
function M:History()
    if not self:Can("voting") then return {} end
    if self.history then return self.history end
    local result=self:LocalHistory()
    local seen={}
    for _,row in ipairs(result) do seen[row.id]=true end
    for _,row in ipairs(ns.LootSync:Rows("history")) do
        if not seen[row.id] and valid(row) then
            result[#result+1]=row;seen[row.id]=true
        end
    end
    table.sort(result,newer)
    self.history=result
    return result
end
function M:Grouped()
    return ns.LootCouncil.db and ns.LootCouncil.db.groupPlayers==true or false
end
function M:SetGrouped(on)
    if not self:Can("voting") then return end
    ns.LootCouncil.db.groupPlayers=on==true
    self:LinksChanged()
end
function M:LinksChanged()
    self.previous,self.links,self.reports=nil,nil,nil
end
-- Mirror the roster's explicit links, then use verified network membership.
-- Display names are not unique and are never identity keys.
function M:MainFor(name)
    self.links=self.links or {}
    if self.links[name] then return self.links[name] end
    local account=A.account
    local manual=ns.Model:Personal().mains
    local current,path,seen=name,{},{}
    for i=1,64 do
        local key=current:lower()
        if seen[key] then
            -- A user can choose a verified alt as their preferred main.
            -- Break mixed cycles at the same manual target from every entry.
            local chosen
            for j=seen[key],#path do
                local target=manual[path[j]]
                if type(target)=="string" and (not chosen or target<chosen) then chosen=target end
            end
            current=chosen or current
            break
        end
        path[i],seen[key]=key,i
        local known=account.known[key]
        local target=manual[key] or (account.profile and account.profile.characters[key] and account.main)
            or (known and known.main)
        if type(target)~="string" or target=="" then break end
        current=target
        if target:lower()==key then break end
    end
    self.links[name]=current
    return current
end
function M:Identity(name)
    return self:Grouped() and self:MainFor(name) or name
end
function M:Stats(rows)
    local stats,order={},{}
    for _,r in ipairs(rows or self:History()) do
        local name=self:Identity(r.name)
        local key=name:lower()
        local player=stats[key]
        if not player then
            player={name=name,count=0,last=0,offspec=0,main=self:MainFor(name)}
            stats[key]=player
            order[#order+1]=player
        end
        player.last=math.max(player.last,r.time)
        player.count=player.count+1
        if r.offspec then player.offspec=player.offspec+1 end
    end
    table.sort(order,function(x,y)
        if x.count==y.count then return x.name<y.name end
        return x.count>y.count
    end)
    return order
end
-- Columns render multiple times per candidate. Rebuild only on data changes.
function M:Previous(name,itemID)
    if not self:Can("voting") then return "" end
    if not self.previous then
        self.previous={}
        for _,r in ipairs(self:History()) do
            local key=self:Identity(r.name):lower()
            local row=self.previous[key] or {last=r.time}
            self.previous[key]=row
            row[r.itemID]=(row[r.itemID] or 0)+1
        end
    end
    local person=self.previous[self:Identity(name):lower()]
    if not person then return "–" end
    local days=math.max(0,math.floor((GetServerTime()-person.last)/86400))
    local age=days==0 and L["Today"] or string.format(L["%d d ago"],days)
    return person[itemID] and (person[itemID].."× · "..age) or age
end
function M:SharedRows() return ns.LootSync:Rows("bis") end
function M:Publish(kind) return ns.LootSync:Publish(kind,false) end
function M:Withdraw(kind) return ns.LootSync:Publish(kind,true) end
function M:Published(kind) return ns.LootSync:Published(kind) end
