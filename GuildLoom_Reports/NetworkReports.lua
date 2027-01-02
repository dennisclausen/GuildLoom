-- Send only after explicit submission and acceptance by the reviewed
-- recipient. Never relay through other network members.
local addon=...
local ns,M=GuildLoom_BundledPlugin(addon)
if not M then return end
local A,L=ns.Access,ns.L
local N={PREFIX="GLMR1"}
ns.NetworkReports=N

local TTL,CHUNK,PARTS=7*86400,144,34
-- Keep the five GLMR1 fields and the original 96-byte wire limit. Older
-- receivers can read this tag even though their inbox has no categories.
local SUGGESTION="[Suggestion] "
N.suggestionTitleBytes=96-#SUGGESTION
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
local function valid(value,limit,multi)
    if not plain(value) or type(value)~="string" or #value>limit then return false end
    local s=multi and value:gsub("\n","") or value
    if s:find("[|%c]") or s:find("GL4%.") or s:find("\226\128[\170-\174]") or s:find("\226\129[\166-\169]") then return false end
    for token in s:gmatch("%x+") do if #token>=64 then return false end end
    -- Reject truncated UTF-8, surrogate code points and overlong forms.
    s=value:gsub("[\194-\223][\128-\191]"," "):gsub("\224[\160-\191][\128-\191]"," ")
        :gsub("[\225-\236\238\239][\128-\191][\128-\191]"," "):gsub("\237[\128-\159][\128-\191]"," ")
        :gsub("\240[\144-\191][\128-\191][\128-\191]"," "):gsub("[\241-\243][\128-\191][\128-\191][\128-\191]"," ")
        :gsub("\244[\128-\143][\128-\191][\128-\191]"," ")
    return not s:find("[\128-\255]")
end
local function supportsIdeas(version)
    if type(version)~="string" or #version>24 then return false end
    local major,minor=version:match("^(%d+)%.(%d+)%.%d+$")
    return major and (tonumber(major)>1 or tonumber(major)==1 and tonumber(minor)>=13)
end
local function tagged(r)
    return type(r.title)=="string" and r.title:sub(1,#SUGGESTION)==SUGGESTION and supportsIdeas(r.version)
end
local function classify(r)
    if r.category~=nil then return end
    -- This also upgrades entries that a 1.12.0 owner received from a newer
    -- sender. Literal prefixes written before suggestions existed stay bugs.
    if tagged(r) then
        r.category,r.title="suggestion",r.title:sub(#SUGGESTION+1)
    else r.category="bug" end
end
local function subject(r)
    return r.category=="suggestion" and SUGGESTION..r.title or r.title
end
local function content(r)
    return type(r)=="table" and valid(r.title,96) and r.title:find("%S")
        and ((r.category=="bug" and not tagged(r)) or (r.category=="suggestion" and
            supportsIdeas(r.version) and #r.title<=N.suggestionTitleBytes and r.attachment==""))
        and valid(r.details,1200,true) and r.details:find("%S") and valid(r.attachment,3500,true)
        and valid(r.version,24) and r.version:match("^%d+%.%d+%.%d+$")
        and type(r.created)=="number" and r.created>=1 and r.created<=GetServerTime()+300 and r.created==math.floor(r.created)
end
local function recent(r) return r.created+TTL>GetServerTime() end
local function active()
    return M.enabled and M.db and ns.Plugins:Active() and M.db.main==A.account.main and M.db.owner==A.account.owner
end
local function owned() return active() and A:Can("manage") end
local function allowed(p)
    return p and A:PeerCan(p.name,"other") and (not ns.Plugins.Permitted or ns.Plugins:Permitted("reports",p.name))
        and ns:Allows(p.home,"other","send") and ns:Allows(p.home,"other","receive")
end
-- Access identifies a specific character. Neither a profile nickname nor
-- a display main is proof of permission to read a private message.
function N:CanInbox()
    return owned() or (active() and A.FeedbackRecipient and A:Can("local") and A.name==A:FeedbackRecipient()) or false
end
function N:IsLocal(target)
    return self:CanInbox() and A.name==target
end
function N:Recipient(category)
    if not active() then return end
    if category=="suggestion" and A.FeedbackRecipient then
        local name=A:FeedbackRecipient()
        return name or M.db.owner,A.account.feedback and A.account.feedback.revision
    end
    return M.db.owner
end
function N:IsCurrent(r)
    local name,revision=self:Recipient(r.category)
    return name~=nil and r.target==name and r.revision==revision
end
local function recipientPeer(r)
    if not N:IsCurrent(r) then return end
    local p=A:Peer(r.target)
    if not allowed(p) or p.name~=r.target or p.main~=p.name or not p.native then return end
    if r.target==M.db.owner then
        if A:PeerCan(p.name,"manage") then return p end
    elseif p.role=="member" or p.role=="officer" then return p end
end
local function pack(r)
    return table.concat({r.created,r.version,subject(r),r.details,r.attachment},"\t")
end
local function unpackReport(data)
    local stamp,version,title,details,file=data:match("^(%d+)\t([%d%.]+)\t([^\t]+)\t([^\t]+)\t([^\t]*)$")
    local r={created=tonumber(stamp),version=version,title=title,details=details,attachment=file}
    classify(r)
    if content(r) and recent(r) and pack(r)==data then return r end
end
local function notify()
    if ns.InboxUI then ns.InboxUI:Changed() end
end
local function indexOf(list,r)
    for i,entry in ipairs(list) do if entry==r then return i end end
end

function N:Compose(title,details,attachment,category)
    if not plain(title) or not valid(title,96) then return nil,L["Check the title length and remove any links or keys."] end
    local r={version=ns.VERSION,created=GetServerTime(),title=ns.Trim(title),details=details,
        attachment=attachment or "",category=category or "bug"}
    if tagged(r) then return nil,L["Leave out the [Suggestion] prefix. Choose Share an idea to add it automatically."] end
    if not content(r) then return nil,L["Enter a title and description. Remove links, keys and invitations or shorten the text."] end
    r.details=ns.Trim(details)
    r.target,r.revision=self:Recipient(r.category)
    return r
end
function N:Inbox() return self:CanInbox() and M.db.inbox or {} end
function N:Sent() return active() and M.db.outbox or {} end

-- Do not put player identities, network labels or any transport fields in the
-- export. The recipient can identify the sender separately inside the addon.
function N:Copy(r)
    if not content(r) then return "" end
    local stamp=ns.Community.FormatUTC(r.created) or tostring(r.created)
    local report="GuildLoom "..r.version.." · "..stamp.." UTC\n"..subject(r).."\n\n"..r.details
    return report..(r.attachment~="" and "\n\n--- Diagnostics ---\n"..r.attachment or "")
end
function N:Resolve(r)
    if not indexOf(self:Inbox(),r) then return false end
    r.resolved=not r.resolved
    notify()
    return true
end
local function remember(id)
    local seen=M.db.seen
    if count(seen)>=160 then
        local oldest
        for key,t in pairs(seen) do if not oldest or t<seen[oldest] then oldest=key end end
        if oldest then seen[oldest]=nil end
    end
    seen[id]=GetServerTime()
end
function N:Remove(r)
    for _,list in ipairs({self:Sent(),self:Inbox()}) do
        local i=indexOf(list,r)
        if i then
            if list==M.db.inbox then remember(r.id) end
            if self.job and self.job.report==r then self.job=nil end
            self.retry[r.id]=nil
            table.remove(list,i)
            notify()
            return true
        end
    end
    return false
end

local function received(id)
    if M.db.seen[id] then return true end
    for _,r in ipairs(M.db.inbox) do if r.id==id then return true end end
end
local function accept(r,id,author)
    if received(id) then return true end
    local list=M.db.inbox
    if #list>=80 then return false end
    local copy={id=id,author=author,target=A.name,created=r.created,title=r.title,details=r.details,attachment=r.attachment,
        category=r.category,version=r.version,received=GetServerTime(),resolved=false}
    table.insert(list,1,copy)
    if author~=A.name and GetTime()>=(N.nextNotice or 0) then
        N.nextNotice=GetTime()+30
        ns:Print(r.category=="suggestion" and L["New suggestion. Open /guildloom reports to read it."]
            or L["New bug report. Open /guildloom reports to read it."])
    end
    notify()
    return true
end
function N:Submit(draft)
    if not active() then return nil,L["Access restricted"] end
    if not content(draft) or draft.version~=ns.VERSION or not recent(draft) then return nil,L["Review your report again."] end
    if not self:IsCurrent(draft) then return nil,L["The recipient changed. Edit and review your message again."] end
    local r=unpackReport(pack(draft))
    if not r then return nil,L["Review your report again."] end
    r.target,r.revision=draft.target,draft.revision
    local data=M.db
    local here=self:IsLocal(r.target)
    if not here and not self.running then return nil,L["Report delivery is unavailable. Try /reload."] end
    local peer=A:Peer(r.target)
    if not here and (not ns.db.shareRoster or peer and not allowed(peer)) then
        return nil,L["Allow feedback in both directions in Sharing."]
    end
    data.serial=(data.serial or 0)+1
    r.serial=data.serial
    r.id=ns.Crypto.SHA256(table.concat({data.main,r.serial,pack(r)},"\t")):sub(1,16)
    if here then
        if not accept(r,r.id,A.name) then return nil,L["Inbox full. Delete an old report first."] end
        return true
    end
    local list=data.outbox
    if #list>=20 then
        local slot
        for i=#list,1,-1 do
            if list[i].delivered or not recent(list[i]) or not self:IsCurrent(list[i]) then slot=i;break end
        end
        if not slot then return nil,L["Outbox full. Remove a queued report first."] end
        self.retry[list[slot].id]=nil
        table.remove(list,slot)
    end
    r.author=A.name
    table.insert(list,1,r)
    self.pending,self.nextCheck=true,0
    notify()
    return true
end

local function cleanList(list,limit)
    local rows={}
    if type(list)=="table" then
        for i=1,math.min(#list,limit) do
            local r=list[i]
            if type(r)=="table" then classify(r) end
            if content(r) and type(r.id)=="string" and #r.id==16 and r.id:match("^%x+$")
                and valid(r.author,96) and (not r.delivered or type(r.delivered)=="number") then rows[#rows+1]=r end
        end
    end
    return rows
end
function N:Stop()
    self.job,self.running,self.nextCheck,self.nextClean,self.nextSend=nil,false,0,0,0
    self.pending,self.nextNotice=false,nil
    self.incoming,self.responses,self.rate,self.retry={},{},{},{}
end
function N:Start()
    self:Stop()
    local d=M.db
    if d.main~=A.account.main or d.owner~=A.account.owner then
        d.main,d.owner=A.account.main,A.account.owner
        d.inbox,d.sent,d.outbox,d.seen=nil,nil,nil,nil
    end
    d.inbox,d.outbox=cleanList(d.inbox,80),cleanList(d.outbox,20)
    -- Older versions address every d.sent entry to the owner. Keep new
    -- messages out of that field even if the player downgrades the addon.
    for _,r in ipairs(cleanList(d.sent,20)) do
        r.target,r.revision=d.owner,nil
        if #d.outbox<20 then d.outbox[#d.outbox+1]=r end
    end
    d.sent=nil
    for i=#d.outbox,1,-1 do
        local r=d.outbox[i]
        if r.target==nil and r.version:match("^1%.1[23]%.") then r.target=d.owner end
        if type(r.serial)~="number" or r.serial<1 or r.serial>1e10 or r.serial~=math.floor(r.serial)
            or not valid(r.target,96) or ns:CanonicalName(r.target)~=r.target
            or (r.revision~=nil and type(r.revision)~="number") or (r.target~=d.owner and not r.revision) then
            table.remove(d.outbox,i)
        end
    end
    if type(d.serial)~="number" or d.serial<0 or d.serial>1e10 then d.serial=0 end
    if type(d.seen)~="table" or count(d.seen)>160 then d.seen={} end
    for id,t in pairs(d.seen) do
        if type(t)~="number" or t+TTL<GetServerTime() then d.seen[id]=nil end
    end
    -- A recipient's alt can submit, but cannot open the main's inbox.
    for _,r in ipairs(d.outbox) do
        if not r.delivered and recent(r) and self:IsCurrent(r) then
            if self:IsLocal(r.target) and accept(r,r.id,r.author) then r.delivered=GetServerTime()
            else self.pending=true end
        end
    end
    if not self.registered and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
        local ok,result=pcall(C_ChatInfo.RegisterAddonMessagePrefix,self.PREFIX)
        self.registered=ok and (result==0 or result==true)
    end
    self.running=self.registered==true
end

-- The offer is an opaque ID plus length in chunks. No title, notes or
-- diagnostics go to an offline, disabled or older receiver.
local function send(name,cmd,id,i,data)
    local msg=table.concat({cmd,ns.db.network,id,i},"|")..(data and "|"..data or "")
    if #msg>240 then return false end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,N.PREFIX,msg,"WHISPER",name)
    return ok and (result==0 or result==true)
end
-- Q is the original owner-only offer. I is a delegated suggestion. Both
-- endpoints must have learned the same appointment from the owner.
local function authorized(revision)
    if not revision then return owned() end
    local name,current=N:Recipient("suggestion")
    return current==revision and name~=M.db.owner and N:IsLocal(name)
end
local function reply(p,cmd,id,revision)
    local key=p.name:lower()
    if N.responses[key] or count(N.responses)<40 then
        N.responses[key]={name=p.name,main=p.main,cmd=cmd,id=id,revision=revision,untilTime=GetTime()+15}
    end
end
local function receivePart(p,cmd,id,i,body,revision)
    local key,t=p.name:lower(),GetTime()
    local job=N.incoming[key]
    if cmd~="D" then
        if not authorized(revision) then return end
        if received(id) then reply(p,"A",id,revision);return end
        if #M.db.inbox>=80 or (not job and count(N.incoming)>=32) then return end
        if job and t-job.at<8 and job.id~=id then return end
        N.incoming[key]={id=id,main=p.main,parts={},n=0,total=i,at=t,revision=revision}
        reply(p,"Y",id,revision)
    elseif job and job.id==id and job.main==p.main and t-job.at<=20 and i<=job.total and not job.parts[i] then
        if not authorized(job.revision) then N.incoming[key]=nil;return end
        local ok,part=pcall(ns.Crypto.Decode,body)
        if not ok or not part or #part==0 or #part>CHUNK or (i<job.total and #part~=CHUNK)
            or ns.Crypto.Encode(part)~=body then return end
        job.parts[i]=part
        job.n,job.at=job.n+1,t
        if job.n==job.total then
            N.incoming[key]=nil
            local raw=table.concat(job.parts)
            local serial,data=raw:match("^(%d+)\t(.+)$")
            if not serial or #serial>11 or ns.Crypto.SHA256(p.main.."\t"..raw):sub(1,16)~=id then return end
            local r=unpackReport(data)
            if r and (not job.revision or r.category=="suggestion") and accept(r,id,p.name) then
                reply(p,"A",id,job.revision)
            end
        end
    end
end
function N:Receive(msg,distribution,sender)
    if not self.running or not plain(msg) or not plain(distribution) or not plain(sender)
        or distribution~="WHISPER" or type(msg)~="string" or #msg>240 or not active() or ns.ChatGuard:IsLocked() then return end
    local p=A:Peer(ns:CanonicalName(sender))
    if not allowed(p) then return end
    local cmd,network,id,num,suffix=msg:match("^([QIYDA])|(%x+)|(%x+)|(%d+)(.*)$")
    if network~=ns.db.network or #id~=16 or #num>2 then return end
    local i=tonumber(num)
    if cmd=="Y" or cmd=="A" then
        local job=self.job
        if not job or job.report.id~=id or i~=0 or suffix~="" or recipientPeer(job.report)~=p then return end
        if cmd=="Y" then
            if not job.index then job.index=1 end
        else
            job.report.delivered=GetServerTime()
            self.retry[id],self.job=nil,nil
            notify()
        end
        return
    end
    if not self:CanInbox() or i<1 or i>PARTS then return end
    local body,revision
    if cmd=="D" then
        body=suffix:match("^|([%w+/=]+)$")
        if not body or #body>CHUNK/3*4 or #body%4~=0 then return end
    elseif cmd=="I" then
        if #suffix>11 or not suffix:match("^|[1-9]%d*$") then return end
        revision=tonumber(suffix:sub(2))
    elseif suffix~="" then return end
    local key,t=p.main:lower(),GetTime()
    local rate=self.rate[key]
    if not rate or t>=rate.untilTime then
        if not rate and count(self.rate)>=128 then return end
        rate={n=0,offers=0,untilTime=t+60}
        self.rate[key]=rate
    end
    rate.n=rate.n+1
    if cmd~="D" then rate.offers=rate.offers+1 end
    if rate.n<=160 and rate.offers<=6 then receivePart(p,cmd,id,i,body,revision) end
end

-- One in-flight report and at most one packet per transport tick. Retry
-- only while the reviewed recipient and sender are mutually verified.
function N:Tick(t)
    if not self.running or t<self.nextSend then return end
    if t>=self.nextClean then
        self.nextClean=t+5
        for key,r in pairs(self.rate) do if t>=r.untilTime then self.rate[key]=nil end end
        for key,j in pairs(self.incoming) do if t-j.at>20 then self.incoming[key]=nil end end
    end
    if not self.job and not next(self.responses) and (t<self.nextCheck or not self.pending) then return end
    if not active() or ns.ChatGuard:IsLocked() then return end
    for key,resp in pairs(self.responses) do
        local p=A:Peer(resp.name)
        local route=A.account.feedback
        -- A reconnecting sender may offer an old owner-bound message
        -- before Access has sent the new route. Announce it first so
        -- updated senders can stop the job before sending any text.
        if not authorized(resp.revision) or not allowed(p) or p.main~=resp.main or resp.untilTime<t then
            self.responses[key]=nil
        elseif resp.cmd~="Y" or resp.revision or not route or p.feedbackSent==route.revision then
            self.responses[key]=nil
            send(p.name,resp.cmd,resp.id,0)
            self.nextSend=t+.2
            return
        end
    end
    local j=self.job
    if j and (t>j.untilTime or not recent(j.report) or not recipientPeer(j.report)) then
        self.retry[j.report.id]=t+45
        self.job,j=nil,nil
    end
    local queued,p
    if not j then
        self.nextCheck=t+3
        self.pending=false
        for i=#M.db.outbox,1,-1 do
            local r=M.db.outbox[i]
            if not r.delivered and recent(r) and self:IsCurrent(r) then
                if self:IsLocal(r.target) and accept(r,r.id,r.author) then
                    r.delivered=GetServerTime()
                    notify()
                else
                    self.pending=true
                    if t>=(self.retry[r.id] or 0) then
                        p=recipientPeer(r)
                        if p then queued=r;break end
                    end
                end
            end
        end
        if not queued then return end
        local raw=queued.serial.."\t"..pack(queued)
        self.job={report=queued,raw=raw,total=math.ceil(#raw/CHUNK),untilTime=t+15}
        local delegated=p.name~=M.db.owner
        send(p.name,delegated and "I" or "Q",queued.id,self.job.total,delegated and queued.revision or nil)
        self.nextSend=t+.2
    elseif j.index and j.index<=j.total then
        local chunk=j.raw:sub((j.index-1)*CHUNK+1,j.index*CHUNK)
        if send(j.report.target,"D",j.report.id,j.index,ns.Crypto.Encode(chunk)) then
            j.index,j.untilTime=j.index+1,t+15
        end
        self.nextSend=t+.2
    end
end
