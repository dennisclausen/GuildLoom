-- A roll is local to this client. Only the player's own confirmed results
-- can leave the journal through the separate consent gate in Sync.lua.
local addon,private=...
if not GuildLoom_BundledPlugin then return end
local ns,R=GuildLoom_BundledPlugin(addon)
if not R then return end
private.ns,private.R=ns,R
local L=ns.L
local choices={need=L["Need"],greed=L["Greed"],pass=L["Pass"],de=L["Disenchant"],
    unknown=L["Unknown"],master=L["Master loot"]}
local function me() return ns.Access.name end
function R:ChoiceLabel(key) return choices[key] or choices.unknown end
function R:Active() return self.enabled and self.db and ns.Plugins:IsEnabled("rolls") end
function R:LocalRows() return self.db and self.db.history or {} end
function R:HistoryChanged()
    self.dirty,self.awards=true,nil
    if self.window and self.window:IsShown() then self.refreshJournal=true end
end
local function record(d)
    if d.demo or (not d.winner and d.reason~="passed") then return end
    local db=R.db
    if not d.uid then
        db.serial=(db.serial or 0)%999999999+1
        d.uid=GetServerTime().."-"..db.serial
    end
    -- Replace a whole result when WoW supplies delayed rolls or a correction.
    local rows,own={},false
    for _,v in pairs(d.votes) do
        if v.name==me() then own=true end
        rows[#rows+1]={uid=d.uid,time=d.time,name=v.name,choice=v.choice,roll=v.roll,
            won=d.winner and v.name:lower()==d.winner:lower() or false,master=d.master==true,
            itemID=d.itemID,item=d.item,instance=d.instance,quality=d.quality,run=d.run}
    end
    if #rows==0 then return end
    table.sort(rows,function(a,b)
        if a.won~=b.won then return a.won end
        return a.name<b.name
    end)
    for _,row in ipairs(db.history) do
        if row.uid~=d.uid then rows[#rows+1]=row end
    end
    -- Keep/drop complete batches even at the storage limit.
    while #rows>2000 do
        local id=rows[#rows].uid
        repeat rows[#rows]=nil until #rows==0 or rows[#rows].uid~=id
    end
    db.history=rows
    if own and ns.RollSync then ns.RollSync:Changed() end
    R:HistoryChanged()
end
function R:Refresh()
    if not self:Active() then return end
    self.dirty=nil
    local now=GetTime()
    if not next(self.live) or now>=(self.awardExpiry or 0) then self.awards=nil end
    for _,d in pairs(self.live) do
        if self.Insight and not d.demo then
            if not self.awards then self.awards,self.awardExpiry=self:AwardIndex(),now+4 end
            d.insight=self:Insight(d,self.awards)
        end
    end
    for _,d in pairs(self.recent) do d.insight=nil end
    if self.DrawHUD then self:DrawHUD() end
end
local function zone()
    local name=(GetInstanceInfo and GetInstanceInfo()) or (GetRealZoneText and GetRealZoneText())
    if type(name)=="string" and name~="" then return name end
end
-- Free /roll results cannot be reliably associated with an item. Keep
-- them local, with their original range and no inferred winner.
function R:ManualRoll(name,n,low,high)
    if not self:Active() or not name or not n or not low or not high or n<low or n>high then return end
    local ok,place=pcall(zone)
    local t=self.db.manual
    table.insert(t,1,{name=name,roll=n,low=low,high=high,time=GetServerTime(),instance=ok and place or L["Unknown"]})
    t[501]=nil
    if self.window and self.window:IsShown() then self.refreshJournal=true end
end
local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
function R:Drop(info)
    if not self:Active() or not info or not info.key or not info.itemID then return end
    local now=GetTime()
    local d=self.live[info.key] or self.recent[info.key]
    if d then return d end
    if not info.demo then
        for _,list in ipairs({self.live,self.recent}) do
            for key,entry in pairs(list) do if entry.demo then list[key]=nil end end
        end
    end
    -- If a party member also opens the corpse, pair copies one-to-one.
    if info.master and not info.demo then
        for _,v in pairs(self.live) do
            if v.master and v.itemID==info.itemID and not v.paired and v.remote~=info.remote
                and math.abs(now-v.started)<30 then
                v.paired=true
                if not info.remote then
                    self.live[v.key]=nil
                    v.key,v.link,v.icon=info.key,info.link,info.icon
                    self.live[v.key]=v
                end
                return v
            end
        end
    end
    if count(self.live)>=80 then return end
    d=info
    d.time,d.started,d.votes=GetServerTime(),now,{}
    local ok,place=pcall(zone)
    d.instance=ok and place or L["Unknown"]
    if not d.demo and (not self.run or self.zone~=d.instance or now-self.lastDrop>1800) then
        self.run,self.zone=d.time.."-"..(self.db.serial or 0),d.instance
    end
    if not d.demo then d.run,self.lastDrop=self.run,now end
    d.ends=d.ends or now+(d.master and 120 or 60)
    self.live[d.key]=d
    self:Refresh()
    if not d.demo and d.insight and d.insight.bis and self.db.alerts~=false then
        local label="BiS · "..ns:SafeText(d.item)
        if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(label,1,.8,.29)
        else ns:Print(label) end
    end
    return d
end
function R:RemoteDrop(info,sender)
    if not self:Active() or not self:IsMaster(sender) or not info.master then return end
    info.remote,info.source=true,sender
    local lookup=C_Item and C_Item.GetItemInfo or GetItemInfo
    if lookup then
        local name,link,quality,_,_,_,_,_,_,icon=lookup(info.itemID)
        if name then info.item,info.link,info.icon,info.quality=name,link,icon,quality end
    end
    return self:Drop(info)
end
local function known(d)
    return R:Active() and d and (R.live[d.key]==d or R.recent[d.key]==d)
end
function R:Vote(d,name,choice,n)
    if not known(d) or not choices[choice] then return end
    name=ns:CanonicalName(name)
    if not name then return end
    local key=name:lower()
    local v=d.votes[key]
    if not v then
        if count(d.votes)>=40 then return end
        v={name=name};d.votes[key]=v
    end
    if type(n)~="number" or n%1~=0 or n<1 or n>100 then n=nil end
    if choice=="unknown" and v.choice then choice=v.choice end
    if v.choice==choice and (not n or v.roll==n) then return end
    if v.choice~=choice then v.roll=nil end
    v.choice,v.roll=choice,n or v.roll
    if key==me():lower() and choice~="unknown" then d.picked,d.pending=choice,nil end
    if d.reason then record(d) end
    self.dirty=true
end
function R:Finish(d,winner,reason)
    if not known(d) or d.winner then return end
    if winner then
        winner=ns:CanonicalName(winner)
        if not winner then return end
        if not d.votes[winner:lower()] then self:Vote(d,winner,d.master and "master" or "unknown") end
        reason="won"
    elseif d.reason and (reason~="passed" or d.reason=="passed") then return end
    d.winner,d.reason,d.untilTime=winner,reason or "expired",GetTime()+7
    self.live[d.key],self.recent[d.key]=nil,d
    record(d)
    self.dirty=true
end
local function order(d) return d.reason and 4 or d.master and 3 or d.picked and 2 or 1 end
function R:VisibleDrops()
    local a={}
    for _,list in ipairs({self.live,self.recent}) do
        for _,v in pairs(list) do a[#a+1]=v end
    end
    table.sort(a,function(x,y)
        if order(x)~=order(y) then return order(x)<order(y) end
        if x.ends~=y.ends then return x.ends<y.ends end
        return x.key<y.key
    end)
    return a
end
function R:Choose(d,choice)
    if not known(d) or d.master or d.reason or d.picked or not d.rollID or d.ends<=GetTime()
        or d.pending and d.pending>GetTime() then return end
    if choice~="pass" and not (choice=="need" and d.canNeed or choice=="greed" and d.canGreed
        or choice=="de" and d.canDE) then return end
    if d.demo then
        self:Vote(d,me(),choice,choice~="pass" and 92 or nil)
        self:Finish(d,choice=="pass" and "Nora" or me(),"won")
        self:Refresh()
        return true
    end
    local ok,err=self:NativeRoll(d,choice)
    if ok then d.pending=GetTime()+2 end
    return ok,err
end
function R:Demo()
    if not self:Active() then return end
    for _,d in pairs(self.live) do
        if not d.demo then ns:Print(L["Finish your active rolls first."]);return end
    end
    for _,t in ipairs({self.live,self.recent}) do for k,d in pairs(t) do if d.demo then t[k]=nil end end end
    for i,x in ipairs({{18832,"Brutality Blade",135340,4,9},{12935,"Warmaster Legguards",134584,3,44},
        {17063,"Band of Accuria",133345,4,60}}) do
        local d=self:Drop({demo=true,key="preview"..i,itemID=x[1],item=x[2],quality=x[4],icon=x[3],
            master=i==3,rollID=-i,ends=GetTime()+x[5],canNeed=true,canGreed=true,canDE=i==2,bop=true,
            insight={bis=i~=2,summary=i==3 and L["Master loot"] or L["Need"].." · 1/2 ~ 50%",lines={L["Preview"]}}})
        if d and i<3 then
            self:Vote(d,"Nora","need");self:Vote(d,"Fenn","greed");self:Vote(d,"Lio","pass")
        end
    end
    self:Refresh()
end
