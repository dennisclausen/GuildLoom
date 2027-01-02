-- History views never feed the outbox. Pair a witnessed result with at most
-- one copy from its author, even when the same item drops twice.
local _,private=...
local ns,R=private.ns,private.R
if not R then return end
local L=ns.L
local function key(r)
    return r.name:lower().."|"..r.itemID.."|"..tostring(r.master).."|"..tostring(r.won)
end
function R:History()
    if not self:Active() then return {} end
    local rows,seen={},{}
    for _,r in ipairs(self:LocalRows()) do
        rows[#rows+1]=r
        local k=key(r)
        seen[k]=seen[k] or {}
        table.insert(seen[k],#rows)
    end
    for _,r in ipairs(ns.RollSync:Rows()) do
        local candidates=seen[key(r)]
        local best,dt=nil,16
        for i,index in ipairs(candidates or {}) do
            local v=rows[index]
            local delta=math.abs(r.time-v.time)
            if delta<dt and (v.choice==r.choice or v.choice=="unknown" or r.choice=="unknown")
                and (not v.roll or not r.roll or v.roll==r.roll) then best,dt=i,delta end
        end
        if best then
            local index=table.remove(candidates,best)
            local original=rows[index]
            if original.choice=="unknown" or (not original.roll and r.roll) then
                local copy={}
                for field,value in pairs(original) do copy[field]=value end
                if copy.choice=="unknown" then copy.choice=r.choice end
                copy.roll,copy.enriched=copy.roll or r.roll,true
                rows[index]=copy
            end
        else rows[#rows+1]=r end
    end
    table.sort(rows,function(a,b)
        if a.time~=b.time then return a.time>b.time end
        if a.uid~=b.uid then return a.uid>b.uid end
        if a.won~=b.won then return a.won end
        return a.name<b.name
    end)
    return rows
end

function R:Stats(rows)
    local list,members={},{}
    for _,r in ipairs(rows or self:History()) do
        local name=self.db.grouped and ns.Loot:MainFor(r.name) or r.name
        local k=name:lower()
        local s=members[k]
        if not s then
            s={name=name,wins=0,losses=0,master=0,need=0,greed=0,de=0,pass=0,unknown=0,
                n=0,total=0,dry=0,rows={}}
            members[k]=s;list[#list+1]=s
        end
        s.rows[#s.rows+1]=r
        if r.master then
            if r.won then s.master=s.master+1 end
        else
            s[r.choice]=s[r.choice]+1
            if r.won then s.wins=s.wins+1
            elseif r.choice~="pass" and r.choice~="unknown" then
                s.losses=s.losses+1
                if s.wins==0 then s.dry=s.dry+1 end
            end
            if r.roll then
                s.n=s.n+1;s.total=s.total+r.roll
                s.high=math.max(s.high or 0,r.roll);s.low=math.min(s.low or 101,r.roll)
                s.avg=s.total/s.n
            end
        end
    end
    table.sort(list,function(a,b)
        if a.wins~=b.wins then return a.wins>b.wins end
        return a.name:lower()<b.name:lower()
    end)
    return list
end
function R:Runs()
    local list,map={},{}
    for _,r in ipairs(self:LocalRows()) do
        local run=map[r.run]
        if not run then
            run={instance=r.instance,time=r.time,count=0,awards=0,rows={},seen={}}
            list[#list+1]=run;map[r.run]=run
        end
        run.rows[#run.rows+1]=r
        if not run.seen[r.uid] then run.count=run.count+1;run.seen[r.uid]=true end
        if r.won then run.awards=run.awards+1 end
    end
    return list
end
function R:Recap(run)
    local lines={run.instance.." · "..string.format(L["%d drops · %d awarded"],run.count,run.awards)}
    for _,r in ipairs(run.rows) do
        if r.won then lines[#lines+1]=r.item.." — "..r.name.." · "..self:ChoiceLabel(r.choice)..
            (r.roll and " "..r.roll or "") end
    end
    return table.concat(lines,"\n")
end

local function itemName(id)
    local get=C_Item and C_Item.GetItemInfo or GetItemInfo
    if get then return (get(id)) end
end
function R:Wish(value,remove)
    if not self:Active() then return end
    local raw=tostring(value or "")
    local id=tonumber(raw:match("^%s*(%d+)%s*$") or raw:match("item:(%d+)"))
    if not id or id<1 or id>100000000 then return nil,L["Enter an item ID or link."] end
    if remove then self.db.wishes[id]=nil
    else
        local n=0
        for _ in pairs(self.db.wishes) do n=n+1 end
        if n>=200 and not self.db.wishes[id] then return nil,L["Wishlist full (200 items)."] end
        self.db.wishes[id]=itemName(id) or raw:match("%[([^%[%]|%c]+)%]") or "#"..id
    end
    self:HistoryChanged()
    return true
end
local function matchName(name)
    local full=ns:CanonicalName(name)
    return full and full:lower()
end
function R:Wishes()
    local list,index={},{}
    local function add(id,title,imported)
        local entry=index[id]
        if not entry then
            entry={itemID=id,item=itemName(id) or (title~="" and title) or "#"..id,tries=0,wins=0}
            index[id]=entry;list[#list+1]=entry
        end
        if imported then entry.imported=true end
    end
    for id,title in pairs(self.db.wishes) do add(id,title) end
    local me=ns.Access.name:lower()
    if ns.Plugins:IsEnabled("bis") then
        for _,r in ipairs(ns.BiS:Rows()) do
            if (r.kind=="prio" or r.kind=="wishlist") and not r.received and matchName(r.name)==me then
                add(r.itemID,r.item,true)
            end
        end
    end
    for _,r in ipairs(self:LocalRows()) do
        local wish=index[r.itemID]
        if wish and r.name:lower()==me then
            if not r.master and r.choice~="pass" and r.choice~="unknown" then wish.tries=wish.tries+1 end
            if r.won and r.choice~="de" then wish.wins=wish.wins+1 end
        end
    end
    table.sort(list,function(a,b) return a.item<b.item end)
    return list
end

-- Only presence matters here. Avoid sorting or merging the journal for
-- every roll update. Multiple sources can report the same award.
function R:AwardIndex()
    local index={}
    local function add(r,field)
        local k=matchName(r.name)
        if not k then return end
        local id=r.itemID
        index[id]=index[id] or {}
        local row=index[id][k] or {}
        row[field]=(row[field] or 0)+1
        index[id][k]=row
    end
    for _,source in ipairs({self:LocalRows(),ns.RollSync:Rows()}) do
        for _,row in ipairs(source) do if row.won and row.choice~="de" then add(row,"rolls") end end
    end
    if ns.Plugins:IsEnabled("loot") then
        for _,row in ipairs(ns.Loot:History()) do add(row,"loot") end
    end
    return index
end
function R:Insight(d,awards)
    local me=ns.Access.name:lower()
    local data={bis=self.db.wishes[d.itemID]~=nil,lines={},wanted=0,received=0}
    local people={}
    for _,name in ipairs(self:Members()) do people[name:lower()]={name=name} end
    local own=people[me] or {name=ns.Access.name}
    people[me]=own
    own.wish=data.bis
    if ns.Plugins:IsEnabled("bis") then
        for _,r in ipairs(ns.BiS:Rows(d.itemID)) do
            local p=people[matchName(r.name)]
            if p then
                if r.kind=="received" or r.received then p.received=true
                elseif r.kind=="prio" or r.kind=="wishlist" then
                    p.wish=true
                    if r.kind=="prio" and r.rank then p.rank=math.min(p.rank or r.rank,r.rank) end
                end
            end
        end
    end
    local lines,ahead,tied,interested={},0,0,0
    local winners=(awards or self:AwardIndex())[d.itemID] or {}
    for k,p in pairs(people) do
        if winners[k] then p.received=true end
        if p.wish or p.received then
            if p.received then data.received=data.received+1 end
            if p.wish and not p.received then
                data.wanted=data.wanted+1
                if k~=me then
                    interested=interested+1
                    if own.rank and p.rank then
                        if p.rank<own.rank then ahead=ahead+1
                        elseif p.rank==own.rank then tied=tied+1 end
                    end
                end
            end
            local tags=p.rank and (L["Prio"].." #"..p.rank) or p.wish and "BiS" or ""
            if p.received then tags=tags.." · "..L["Received"] end
            lines[#lines+1]=p.name.."  "..tags
        end
    end
    data.bis=own.wish==true
    if own.rank then data.label=L["Prio"].." #"..own.rank end
    local context=string.format(L["%d wanted · %d received"],data.wanted,data.received)
    data.summary=context
    data.lines[1]=L["Known group lists and previous awards"].." · "..context
    if own.wish then
        data.ahead,data.tied,data.interested=ahead,tied,interested
        local competition=string.format(L["%d other open wishes"],interested)
        if own.rank then competition=competition.." · "..string.format(L["%d higher · %d tied"],ahead,tied) end
        data.lines[#data.lines+1]=competition
        if d.master then data.summary=competition end
    end
    table.sort(lines)
    for i=1,math.min(8,#lines) do data.lines[#data.lines+1]=lines[i] end
    if #lines>8 then data.lines[#data.lines+1]="+"..(#lines-8) end
    if d.master then
        data.lines[#data.lines+1]=L["The master looter decides. No roll odds apply."]
        return data
    end
    local pick=d.picked or (d.canNeed and "need" or d.canGreed and "greed" or d.canDE and "de")
    if not pick or pick=="pass" then return data end
    local n,blocked=1,false
    for key,v in pairs(d.votes) do
        if key~=me then
            if v.choice=="need" then
                if pick=="need" then n=n+1 else blocked=true end
            elseif pick~="need" and (v.choice=="greed" or v.choice=="de") then n=n+1 end
        end
    end
    data.contenders=n
    data.odds=blocked and 0 or 1/n
    if blocked then data.summary=L["Need takes priority"]
    elseif n>1 then
        data.summary=string.format("%s · 1/%d ~ %.0f%%",self:ChoiceLabel(pick),n,100/n)
    else data.summary=L["No competing roll yet"] end
    data.lines[#data.lines+1]=data.summary
    data.lines[#data.lines+1]=L["Assumes equal rolls for the choices seen so far. Lists and past wins do not change the dice."]
    return data
end
