local _,ns=...
local R,A,L,C=ns.Ranks,ns.Access,ns.L,ns.Crypto
-- Z is an optional GLA4 extension. Only a direct whisper from the verified
-- owner can replace the policy. No member forwards somebody else's claims.
local CHUNK,LIMIT=168,1800
local function number(s,max)
    if type(s)=="string" and #s<=10 and s:match("^%d+$") and tonumber(s)<=max then return tonumber(s) end
end
local function same(a,b) return a and b and a:lower()==b:lower() end
local function encode(p)
    local rows={table.concat({p.serial,p.default,#p.list},",")}
    for _,r in ipairs(p.list) do
        local bits=0
        for i,k in ipairs(R.permissions) do if r.permissions[k.key] then bits=bits+2^(i-1) end end
        rows[#rows+1]=table.concat({r.id,r.color,r.icon,r.animation,r.sound,math.floor(bits),r.name},",")
    end
    for name,id in pairs(p.assigned) do rows[#rows+1]=id..","..name end
    return C.Encode(table.concat(rows,"\031"))
end
local function decode(data,rev)
    if #data%4~=0 or data:find("[^%w%+/%=]") then return end
    local ok,raw=pcall(C.Decode,data)
    if not ok or not raw or C.Encode(raw)~=data then return end
    local lines=(raw.."\031"):gmatch("([^\031]*)\031")
    local serial,default,n=lines():match("^(%d+),(%w+),(%d+)$")
    n=number(n,R.limit)
    if not n then return end
    local p={rev=rev,serial=tonumber(serial),default=default,list={},assigned={}}
    for i=1,n do
        local id,color,icon,animation,sound,mask,name=(lines() or ""):match("^(%w+),(%x+),(%w+),(%w+),(%w+),(%d+),(.+)$")
        mask=number(mask,2^#R.permissions-1)
        if not mask then return end
        local rights={}
        for j,k in ipairs(R.permissions) do rights[k.key]=math.floor(mask/2^(j-1))%2==1 end
        p.list[i]={id=id,name=name,color=color,icon=icon,animation=animation,sound=sound,permissions=rights}
    end
    local count=0
    for line in lines do
        local id,key=line:match("^(%w+),(.+)$")
        count=count+1
        if not key or count>2000 or p.assigned[key] then return end
        p.assigned[key]=id
    end
    return R:Validate(p)
end
local function eligible(p)
    return p and p.ready and not p.retired and p.role~="guest" and p.session and A:Peer(p.name)==p
end
local function queue(p,op,rev,...)
    if not eligible(p) or not A.session then return end
    if not A:Queue(p.name,{"Z",A.account.id,op,rev,A.session,...}) then return end
    local b=A.outbox[#A.outbox]
    b.rankOp,b.rankRev,b.peerSession=op,rev,p.session
    return true
end
function R:AllowQueued(b)
    local p=A:Peer(b.target)
    if not eligible(p) or p.session~=b.peerSession or not ns.db.shareRoster then return false end
    if b.rankOp=="S" then return A:Can("manage") and self.policy.rev==b.rankRev end
    if b.rankOp=="A" then return self:Can("assign") and b.rankRev==self.policy.rev and same(p.name,A.account.owner) end
    return true
end
function R:ResetSync()
    self.transfers,self.pending,self.sources={},{},{}
    self.incoming,self.encoded,self.checkAt,self.priority=nil,nil,nil,nil
end
function R:Connected(p)
    if self.policy.rev>0 and A:Can("manage") and eligible(p) then
        self.transfers[p.name]={index=1,session=p.session,tries=0,ready=GetTime()+.5}
    end
end
function R:Publish(actor)
    self.encoded=nil
    for _,p in pairs(A.online) do self:Connected(p) end
    self.priority=actor
end
function R:IsPending(name)
    return self.pending and self.pending[name]~=nil or false
end
local failed=L["Rank assignment could not be confirmed. Refresh and try again."]
function R:Request(name,id)
    local p=A:Peer(A.account.owner)
    if not eligible(p) or p.role~="admin" then return nil,L["The owner must be online to confirm this assignment."] end
    if self:IsPending(name) or not queue(p,"A",self.policy.rev,id,name) then return nil,failed end
    self.pending[name]={id=id,at=GetTime()}
    return true,L["Assignment requested. Waiting for the owner."]
end
local function result(name,ok)
    if not R.pending[name] then return end
    R.pending[name]=nil
    ns:Print(ok and L["Role saved."] or failed)
    if ns.RankUI and ns.RankUI.window then ns.RankUI:Refresh() end
end
function R:Receive(p,f)
    if not eligible(p) or A.account.guest or f[5]~=p.session then return end
    local op,rev=f[3],number(f[4],2147483647)
    if not rev then return end
    if A:Can("manage") then
        local t=GetTime()
        if op=="A" and #f==7 and (self.sources[p.name] or 0)<=t then
            self.sources[p.name]=t+.5
            -- A delegate requests a single assignment, never a new policy.
            -- Check both ranks, delegated rights and revision at commit time.
            if rev~=self.policy.rev or not self:Assign(f[7],f[6],p.name) then
                queue(p,"N",self.policy.rev,f[7])
                if rev<self.policy.rev then self:Connected(p) end
            end
        elseif op=="K" and #f==5 and rev==self.policy.rev then
            self.transfers[p.name]=nil
        elseif op=="Q" and #f==5 and rev<self.policy.rev and not self.transfers[p.name] then
            self:Connected(p)
        end
        return
    end
    if p.role~="admin" or not same(p.name,A.account.owner) then return end
    if op=="N" and #f==6 then result(f[6],false);return end
    if op~="S" or #f~=8 or rev<self.policy.rev or rev==0 then return end
    local i,count=number(f[6],LIMIT),number(f[7],LIMIT)
    local part=f[8]
    if not i or not count or i==0 or i>count or #part==0 or #part>CHUNK or (i<count and #part~=CHUNK) then return end
    if rev==self.policy.rev then
        if i==count then queue(p,"K",rev) end
        return
    end
    local b=self.incoming
    if b and b.session==p.session and b.rev>rev then return end
    if not b or b.session~=p.session or b.rev~=rev then
        b={rev=rev,session=p.session,total=count,received=0,parts={}}
        self.incoming=b
    end
    if b.total~=count or b.parts[i] then return end
    b.parts[i],b.received,b.at=part,b.received+1,GetTime()
    if b.received<count then return end
    self.incoming=nil
    local policy=decode(table.concat(b.parts),rev)
    if not policy then return end
    local before=self:For()
    self:Use(policy)
    local after=self:For()
    self:Log(p.name,before.id~=after.id and string.format(L["Your network rank is now %s."],after.name)
        or L["Rank settings received from the owner."])
    queue(p,"K",rev)
    for name,request in pairs(self.pending) do
        local r=self:For(name)
        result(name,r and r.id==request.id)
    end
    self:Refresh()
end
function R:Tick(t)
    if not ns.db.shareRoster or not self.policy or A.account.guest then return end
    if not self.checkAt or t>=self.checkAt then
        -- Repair even complete loss of the first snapshot. Use the existing
        -- authenticated session and stagger checks across nearby clients.
        if self.checkAt and not same(A.name,A.account.owner) then
            local p=A:Peer(A.account.owner)
            if eligible(p) and p.role=="admin" then queue(p,"Q",self.policy.rev) end
        end
        self.checkAt=t+65+(A.name:byte(1) or 0)%23
    end
    if self.incoming and t-self.incoming.at>15 then
        self.incoming=nil
        queue(A:Peer(A.account.owner),"Q",self.policy.rev)
    end
    for name,q in pairs(self.pending) do
        if self.incoming then q.at=t
        elseif t-q.at>35 then result(name,false) end
    end
    if not next(self.transfers) or #A.outbox>0 then return end
    if not A:Can("manage") then self.transfers={};return end
    -- Generate at most one frame per tick. Yield to handshakes and chat.
    local first=self.priority and self.transfers[self.priority]
    if not first or first.retry then self.priority=nil end
    for key,transfer in pairs(self.transfers) do
        local name,item=self.priority or key,self.priority and first or transfer
        local p=A:Peer(name)
        if not eligible(p) or p.session~=item.session then self.transfers[name]=nil;self.priority=nil
        elseif t>=item.ready and (not item.retry or t>=item.retry) then
            if item.tries>=3 then self.transfers[name]=nil
            else
                self.encoded=self.encoded or encode(self.policy)
                local i,count=item.index,math.ceil(#self.encoded/CHUNK)
                if queue(p,"S",self.policy.rev,i,count,self.encoded:sub(1+(i-1)*CHUNK,i*CHUNK)) then
                    if i==count then
                        item.index,item.retry,item.tries=1,t+12,item.tries+1
                        self.priority=nil
                    else item.index,item.retry=i+1,nil end
                end
                return
            end
        end
    end
end
