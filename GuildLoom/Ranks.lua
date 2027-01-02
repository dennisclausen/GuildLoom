local _,ns=...
local A,L=ns.Access,ns.L
local R={icons={"crown","star","invite","events","craft","members","roster","profile","access","chat","games","pvp"},
    permissions={},limit=16}
ns.Ranks=R

-- Order is part of the versioned snapshot format. Append new permissions
-- in a future schema instead of reusing an existing position.
local function add(group,key,label)
    R.permissions[#R.permissions+1]={group=group,key=key,label=label}
end
local group=L["Rank administration"]
add(group,"assign",L["Assign lower ranks"])
add(group,"invite",L["Issue invitations"])
add(group,"block",L["Block members"])
add(group,"offices",L["Assign titles"])
add(group,"lootPublish",L["Publish loot and BiS lists"])
group=L["Network access"]
add(group,"chat",L["Write in network chat"])
add(group,"roster",L["View roster"])
add(group,"zone",L["View zones"])
group=L["Network actions"]
add(group,"ledger",L["Post ledger entries"])
add(group,"notices",L["Publish notices"])
add(group,"events",L["Create events"])
add(group,"groups",L["Create groups"])
add(group,"polls",L["Create polls"])
add(group,"craft",L["Publish recipes and offers"])
add(group,"pvp",L["Share map pins"])
group=L["Plugins"]
add(group,"plugin_management",L["Guild management"])
add(group,"plugin_games",L["Games"])
add(group,"plugin_loot",L["Loot"])
add(group,"plugin_bis",L["That's My BiS"])
add(group,"plugin_reports",L["Bugs & suggestions"])
add(group,"plugin_pvp",L["PvP assistance"])
add(group,"plugin_polls",L["Polls"])
add(group,"plugin_craft",L["Crafting"])

local sensitive={assign=true,invite=true,block=true,offices=true,lootPublish=true}
function R:IsAdministrative(key) return sensitive[key]==true end
local function administrative(rank)
    for k in pairs(sensitive) do if rank.permissions[k] then return true end end
    return false
end
local function same(a,b) return a and b and a:lower()==b:lower() end
local function rank(id,name,color,icon)
    local r={id=id,name=name,color=color,icon=icon,animation="auto",sound="auto",permissions={}}
    for _,p in ipairs(R.permissions) do
        local k=p.key
        r.permissions[k]=id=="owner" or id=="officer" and (k=="invite" or k=="block" or k=="lootPublish") or (id=="guest" and k=="chat")
            or (id~="guest" and not sensitive[k] and (id~="trial" or k=="chat" or k=="roster" or k=="plugin_reports"))
    end
    return r
end
local defaults={
    rank("owner",L["Network owner"],"ffc857","crown"),
    rank("officer",L["Officer"],"ff6767","star"),
    rank("lead",L["Raid lead"],"bb8afa","events"),
    rank("veteran",L["Veteran"],"64b5ff","roster"),
    rank("member",L["Member"],"66d59c","members"),
    rank("trial",L["Trial"],"b4b8c2","profile"),
    rank("guest",L["Guest"],"90949f","access")
}
-- Four IDs are compatibility anchors for GL4 accounts. The other
-- three presets are fully removable, just like newly created ranks.
local builtin={owner=true,officer=true,member=true,guest=true}
local presets,icons={},{}
for _,v in ipairs(defaults) do presets[v.id]=true;v.builtin=builtin[v.id]==true end
for _,v in ipairs(R.icons) do icons[v]=true end
local animations={auto=true,normal=true,officer=true,off=true}
local sounds={auto=true,on=true,off=true}
local function fresh()
    return {rev=0,serial=0,list=ns.Copy(defaults),default="member",assigned={}}
end
local function positive(n,max)
    return type(n)=="number" and n>=0 and n<=max and n==math.floor(n)
end
local function normalize(id,src)
    if type(src)~="table" or type(src.permissions)~="table" then return end
    local name=A:RankName(src.name)
    if not name or name=="" or type(src.color)~="string" or not src.color:match("^%x%x%x%x%x%x$")
        or not icons[src.icon] or not animations[src.animation] or not sounds[src.sound] then return end
    local r=rank(id,name,src.color:lower(),src.icon)
    r.builtin=builtin[id]==true
    r.animation,r.sound=src.animation,src.sound
    for _,p in ipairs(R.permissions) do
        if type(src.permissions[p.key])~="boolean" then return end
        if id~="owner" and id~="guest" then r.permissions[p.key]=src.permissions[p.key] end
    end
    return r
end
-- Treat saved input and received snapshots alike. Validate and rebuild
-- just the allowed fields, then swap the whole policy in one operation.
function R:Validate(src)
    if type(src)~="table" or not positive(src.rev,2147483647) or not positive(src.serial,999999)
        or type(src.list)~="table" or #src.list<4 or #src.list>self.limit or type(src.assigned)~="table" then return end
    local p={rev=src.rev,serial=src.serial,list={},default=src.default,assigned={}}
    local seen,names={},{}
    for i,raw in ipairs(src.list) do
        local id=type(raw)=="table" and raw.id
        if type(id)~="string" or seen[id] or (not presets[id] and
            (not id:match("^r[1-9]%d*$") or tonumber(id:sub(2))>src.serial)) then return end
        local r=normalize(id,raw)
        if not r or names[r.name:lower()] then return end
        p.list[i],seen[id],names[r.name:lower()]=r,r,true
    end
    for id in pairs(builtin) do if not seen[id] then return end end
    if p.list[1].id~="owner" or p.list[#p.list].id~="guest" or not seen[p.default]
        or administrative(seen[p.default]) or p.default=="guest" or p.default=="officer" then return end
    local count=0
    for key,id in pairs(src.assigned) do
        count=count+1
        if count>2000 or type(key)~="string" or #key==0 or #key>96 or key:find("[%c|]") or key:lower()~=key
            or not seen[id] or id=="owner" or id=="guest" or same(key,A.account.owner) then return end
        p.assigned[key]=id
    end
    return p
end
function R:Use(p)
    self.policy,self.byID,self.order=p,{},{}
    for i,r in ipairs(p.list) do self.byID[r.id],self.order[r.id]=r,i end
    A.account.ranks=p.rev>0 and p or nil
end
function R:Start()
    self:ResetSync()
    local a=A.account
    local p=self:Validate(a.ranks)
    if not p then
        p=fresh()
        -- Existing networks keep their previous officer capabilities.
        if a.newRankSetup and same(a.owner,A.name) then
            p.rev=1
            p.list[2].permissions.assign,p.list[2].permissions.offices=true,true
        end
    end
    a.newRankSetup=nil
    self:Use(p)
    local history={}
    if type(a.rankHistory)=="table" then
        for i=1,math.min(#a.rankHistory,100) do
            local item=a.rankHistory[i]
            if type(item)=="table" and positive(item.time,4294967295) and type(item.actor)=="string"
                and #item.actor<=96 and type(item.text)=="string" and #item.text<=480
                and not (item.actor..item.text):find("[%c|]") then history[#history+1]=item end
        end
    end
    a.rankHistory=history
end
function R:List() return ns.Copy(self.policy and self.policy.list or defaults) end
function R:Default() return self.policy and self.policy.default or "member" end
function R:History()
    return A:Active() and not A.account.guest and ns.Copy(A.account.rankHistory) or {}
end
local function identity(name,live)
    local a=A.account
    if not name or same(name,A.name) then return a.main,A:Role() end
    local k=name:lower()
    local m=live and A:Peer(name) or (not live and a.known[k])
    if not m or a.blocked[k] or a.blocked[m.main:lower()] then return end
    return m.main,m.role
end
local function get(main,role)
    if not main or not R.policy then return end
    local a=A.account
    if role=="guest" then return R.byID.guest end
    if same(main,a.owner) then return R.byID.owner end
    local k=main:lower()
    return R.byID[R.policy.assigned[k] or (a.officers[k] and "officer") or R.policy.default]
end
function R:For(name)
    if not A:Active() or A.account.guest and name and not same(name,A.name) then return end
    return get(identity(name))
end
function R:Label(name)
    local r=self:For(name)
    if r then return "|cff"..r.color..r.name.."|r" end
end
-- A native numbered-channel send can bypass a slash command. Only apply
-- the local filter to our own character or a confirmed network contact.
function R:Muted(sender)
    if type(sender)~="string" or not A:Active() then return false end
    local name=ns:CanonicalName(sender)
    return name and (same(name,A.name) or A:Peer(name)) and not self:Can("chat",name) or false
end
function R:Can(key,name)
    if not A:Active() then return false end
    local main,role=identity(name,true)
    local r=get(main,role)
    if not r then return false end
    -- A reported main never grants administrative powers to an alt.
    -- Only the actual verified character may exercise these permissions.
    if role=="twink" and (sensitive[key] or key=="ledger") then return false end
    return r.permissions[key]==true
end
function R:Members()
    if not A:Active() or A.account.guest then return {} end
    local out={}
    local showAll=self:Can("roster") or self:Can("assign")
    for k,m in pairs(A.account.known) do
        if (showAll or same(m.name,A.account.main)) and m.role~="twink" and same(m.name,m.main) then
            local r=get(m.main,m.role)
            if r then out[#out+1]={name=m.name,rank=r.id,role=m.role,blocked=A.account.blocked[k]==true} end
        end
    end
    table.sort(out,function(a,b)
        if a.rank==b.rank then return a.name:lower()<b.name:lower() end
        return self.order[a.rank]<self.order[b.rank]
    end)
    return out
end
function R:Log(actor,text)
    local log=A.account.rankHistory
    table.insert(log,1,{time=GetServerTime(),actor=actor,text=text})
    log[101]=nil
end
function R:Refresh()
    if ns.ChatUI then ns.ChatUI.peopleDirty,ns.ChatUI.dirty=true,true end
    if ns.Plugins and ns.Plugins.RanksChanged then ns.Plugins:RanksChanged() end
    local t=ns.Transport
    if t then
        t.nextPublish=0
        for i=#(t.queue or {}),1,-1 do
            local b=t.queue[i]
            if b.target and b.key=="snapshot:"..b.target then
                local peer=A:Peer(b.target)
                if not A:Can("roster") or not A:PeerCan(b.target,"roster")
                    or (peer and peer.role~="guest" and not A:PeerCan(b.target,"zone")) then
                    t:DropBatch(i)
                end
            end
        end
    end
    ns:Changed()
    if ns.AccessUI then ns.AccessUI:Refresh() end
end
local function commit(p,text,actor)
    p.rev=R.policy.rev+1
    local checked=R:Validate(p)
    if not checked then return nil,L["Select a valid rank."] end
    R:Use(checked)
    R:Log(actor or A.name,text)
    R:Publish(actor)
    R:Refresh()
    return true,text
end
local denied=L["Only the network owner can edit ranks."]
local invalid=L["Select a valid rank."]
local badName=L["Use a unique rank name of up to 24 letters, numbers, spaces, apostrophes or hyphens."]
local noDefault=L["The default rank cannot have administrative permissions."]
local function unique(name,except)
    if not name or name=="" then return false end
    for _,r in ipairs(R.policy.list) do if r.id~=except and same(name,r.name) then return false end end
    return true
end
function R:Create(name)
    if not A:Can("manage") then return nil,denied end
    name=A:RankName(name)
    if not unique(name) then return nil,badName end
    local p=ns.Copy(self.policy)
    if #p.list>=self.limit then return nil,L["A network can have up to 16 ranks."] end
    p.serial=p.serial+1
    local id="r"..p.serial
    local r=ns.Copy(self.byID[p.default])
    r.name,r.id,r.builtin=name,id,false
    table.insert(p.list,#p.list,r)
    local ok,msg=commit(p,string.format(L["Rank created · %s"],name))
    return ok,msg,ok and id
end
function R:Save(id,draft)
    if not A:Can("manage") then return nil,denied end
    if not self.byID[id] or type(draft)~="table" then return nil,invalid end
    if not unique(A:RankName(draft.name),id) then return nil,badName end
    local r=normalize(id,draft)
    if not r then return nil,invalid end
    local p=ns.Copy(self.policy)
    if p.default==id and administrative(r) then return nil,noDefault end
    p.list[self.order[id]]=r
    return commit(p,string.format(L["Rank updated · %s"],r.name))
end
function R:Move(id,delta)
    if not A:Can("manage") then return nil,denied end
    local i=self.order[id]
    if not i or (delta~=1 and delta~=-1) or id=="owner" or id=="guest" then return nil,invalid end
    local p=ns.Copy(self.policy)
    if i+delta<=1 or i+delta>=#p.list then return nil,invalid end
    p.list[i],p.list[i+delta]=p.list[i+delta],p.list[i]
    return commit(p,string.format(L["Rank moved · %s"],self.byID[id].name))
end
function R:SetDefault(id)
    if not A:Can("manage") then return nil,denied end
    local r=self.byID[id]
    if not r or id=="guest" or id=="officer" or administrative(r) then return nil,noDefault end
    local p=ns.Copy(self.policy)
    -- Changing the starting rank never demotes existing known mains.
    for k,m in pairs(A.account.known) do
        if same(m.name,m.main) and m.role~="guest" and not same(m.name,A.account.owner) and not p.assigned[k] then
            p.assigned[k]=get(m.main,m.role).id
        end
    end
    p.default=id
    return commit(p,string.format(L["Default rank · %s"],r.name))
end
function R:Delete(id)
    if not A:Can("manage") then return nil,denied end
    if not self.order[id] or builtin[id] then return nil,invalid end
    if id==self.policy.default then return nil,L["Choose another default before deleting this rank."] end
    local p=ns.Copy(self.policy)
    local r=table.remove(p.list,self.order[id])
    for key,assigned in pairs(p.assigned) do if assigned==id then p.assigned[key]=p.default end end
    return commit(p,string.format(L["Rank deleted · %s"],r.name))
end
local cannot=L["You cannot assign this rank to this member."]
local function mayAssign(actor,name,id)
    local r=R.byID[id]
    if not r or id=="owner" or id=="guest" or type(name)~="string" then return false end
    local m=A.account.known[name:lower()]
    if not m or not same(m.main,m.name) or m.role=="guest" or same(name,A.account.owner)
        or A.account.blocked[name:lower()] or same(actor or A.name,name) then return false end
    local current=get(m.main,m.role)
    if not current or current.id==id then return false end
    if not actor and A:Can("manage") then return true end
    if not R:Can("assign",actor) then return false end
    local manager=R:For(actor)
    if not manager or R.order[manager.id]>=R.order[current.id] or R.order[manager.id]>=R.order[id] then return false end
    -- Rank order alone cannot grant rights the assigning member lacks.
    for _,p in ipairs(R.permissions) do
        if (r.permissions[p.key] or current.permissions[p.key]) and not manager.permissions[p.key] then return false end
    end
    return true
end
function R:CanAssign(name,id)
    return A:Active() and mayAssign(nil,name,id) or false
end
function R:Assign(name,id,actor)
    if not A:Active() or actor and not A:Can("manage") or not mayAssign(actor,name,id) then return nil,cannot end
    local m=A.account.known[name:lower()]
    if not A:Can("manage") then return self:Request(m.name,id) end
    local p=ns.Copy(self.policy)
    p.assigned[name:lower()]=id
    local old=get(m.main,m.role)
    -- Older clients still consume the original officer rule. Revoke a
    -- historical grant before replacing it with a lower network rank.
    if id~="officer" and A.account.officers[name:lower()] then
        local ok,msg=A:RemoveOfficerGrant(m.name)
        if not ok then return nil,msg end
    end
    return commit(p,string.format(L["%s · %s → %s"],m.name,old.name,self.byID[id].name),actor)
end
function R:CanBlock(name,actor)
    if not self:Can("block",actor) or type(name)~="string" then return false end
    local a=A.account
    local m=a.known[name:lower()]
    local main=m and m.main or name
    if same(main,a.owner) or same(main,actor or A.name) then return false end
    if not actor and A:Can("manage") then return true end
    local manager=self:For(actor)
    local target=get(main,m and m.role)
    return manager and target and self.order[manager.id]<self.order[target.id] or false
end
