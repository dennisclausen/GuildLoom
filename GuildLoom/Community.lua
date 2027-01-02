local ADDON,ns=...
local L = ns.L
local C={};ns.Community=C
local F=ns.Features
local function now() return GetServerTime and GetServerTime() or math.floor(GetTime and GetTime() or 0) end
local function same(a,b) return type(a)=="string" and type(b)=="string" and a:lower()==b:lower() end
local function txt(s,n,empty) return type(s)=="string" and #s<=(n or 256) and (empty or #ns.Trim(s)>0) and not s:find("[%c|]") end
local function num(s,lo,hi) local n=type(s)=="string" and s:match("^%d+$") and tonumber(s);return n and n>=lo and n<=hi and n==math.floor(n) and n or nil end
local function whole(n) return string.format("%.0f",n) end
local function id(s,empty) return txt(s,64,empty) and (s=="" and empty or s:match("^[%w_:-]+$")~=nil) end
local labels={pending=L["open"],accepted=L["confirmed"],declined=L["declined"],withdrawn=L["withdrawn"],expired=L["expired"],yes=L["Going"],no=L["Not going"],maybe=L["Maybe"]}
function C.Validate(r)
    local f=r.fields
    if r.kind=="EVENT" then
        if #f~=5 or not txt(f[1],256) or not txt(f[2],256) or not txt(f[3],256,true)
            or not num(f[4],1,4102444800) or not num(f[5],1,1440) then return false end
        if f[2]:match("^Invite ") then
            local _,invite=C.EventTimes(r)
            return invite~=nil
        end
        return true
    end
    if r.kind=="GROUP" then return (f[1]=="looking" or f[1]=="need") and txt(f[2],128) and txt(f[3],64,true) and num(f[4],1,40) and num(f[5],r.created+1,r.created+86400) and txt(f[6],256,true) end
    if r.kind=="REQUEST" then return id(f[1]) and (f[2]=="pending" or f[2]=="accepted" or f[2]=="declined" or f[2]=="withdrawn") and txt(f[3],64,true) and txt(f[4],256,true) and id(f[5],f[2]=="pending") and (f[2]~="pending" or f[5]=="") end
    if r.kind=="RSVP" then return id(f[1]) and (f[2]=="yes" or f[2]=="no" or f[2]=="maybe") and txt(f[3],64,true) and txt(f[4],256,true) end
    if r.kind=="POLL" then
        if #f<4 or #f>10 or not txt(f[1],200) or not num(f[2],r.created+1,r.created+2592000) then return false end
        local seen={};for i=3,#f do local key=ns.Trim(f[i]):lower();if not txt(f[i],128) or seen[key] then return false end;seen[key]=true end
        return true
    end
    if r.kind=="VOTE" then return id(f[1]) and num(f[2],1,8)~=nil end
    return false
end
function F:CanLeadGroup()
    if not ns.Access:Active() then return false end
    if not IsInGroup or not IsInGroup() then return true end
    return (UnitIsGroupLeader and UnitIsGroupLeader("player")==true) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player")==true) or false
end
function C:Allowed(kind,fields)
    local me=F:Self()
    if kind=="GROUP" then
        if fields[1]=="need" and not F:CanLeadGroup() then return nil,L["Only the group leader or an assistant can list a group."] end
    elseif kind=="REQUEST" then
        local g=F:Find(fields[1]);local state=fields[2]
        if not g or g.kind~="GROUP" or g.deleted then return nil,L["This group listing is no longer available."] end
        if state=="pending" then
            if same(g.owner,me) or tonumber(g.fields[5])<=now() then return nil,L["This listing is yours or has expired."] end
            if F:GroupState(g.id).free<1 then return nil,L["This listing has no open spots."] end
        else
            local request=F:Find(fields[5])
            if not request or request.kind~="REQUEST" or request.deleted or request.fields[1]~=g.id or request.fields[2]~="pending" then return nil,L["Missing original request."] end
            if state=="withdrawn" then
                if not same(request.owner,me) then return nil,L["You can only withdraw your own request."] end
            elseif not F:CanPublish("GROUP") then return nil,L["Your network rank does not allow this action."]
            elseif not same(g.owner,me) then return nil,L["Only the listing author can accept or decline requests."]
            elseif F:RequestState(request.id)=="withdrawn" then return nil,L["This request has been withdrawn."]
            elseif state=="accepted" and (tonumber(g.fields[5])<=now() or (F:GroupState(g.id).free<1 and F:RequestState(request.id)~="accepted")) then return nil,L["The group is full or the listing has expired."] end
        end
    elseif kind=="RSVP" then
        local event=F:Find(fields[1]);if not event or event.kind~="EVENT" or event.deleted then return nil,L["This event is no longer available."] end
        if event.fields[4] and tonumber(event.fields[4])+tonumber(event.fields[5])*60<=now() then return nil,L["This event has already ended."] end
    elseif kind=="POLL" then
        if not num(fields[2],now()+1,now()+2592000) then return nil,L["Choose a future closing time for the poll."] end
    elseif kind=="VOTE" then
        local poll=F:Find(fields[1]);local option=tonumber(fields[2])
        if not poll or poll.kind~="POLL" or poll.deleted or tonumber(poll.fields[2])<=now() or not option or option<1 or option>#poll.fields-2 then return nil,L["The poll is closed or the option is invalid."] end
    end
    return true
end
local function owned(kind,predicate)
    local me,best=F:Self(),nil
    for _,r in ipairs(F:List(kind)) do if same(r.owner,me) and predicate(r) then
        local seq,old=tonumber(r.id:match(":(%d+)$")) or 0,best and (tonumber(best.id:match(":(%d+)$")) or 0) or 0
        if not best or r.updated>best.updated or (r.updated==best.updated and seq>old) then best=r end
    end end
    return best
end
local function upsert(kind,fields,predicate)
    local previous=owned(kind,predicate)
    if previous then return F:Update(previous.id,fields) end
    return F:Create(kind,fields)
end
function F:PostGroup(mode,activity,role,slots,minutes,note)
    local count,ttl=tonumber(slots),tonumber(minutes)
    if not count or count~=math.floor(count) or count<1 or count>40 or not ttl or ttl~=math.floor(ttl) or ttl<1 or ttl>1440 then return nil,L["Enter 1–40 spots and a duration of 1–1440 minutes."] end
    return self:Create("GROUP",{mode,ns.Trim(activity),ns.Trim(role),whole(count),whole(now()+ttl*60),ns.Trim(note)})
end
function F:Groups(search,includeExpired)
    local rows={};for _,r in ipairs(self:List("GROUP",search)) do if includeExpired or tonumber(r.fields[5])>now() then rows[#rows+1]=r end end;return rows
end
function F:RequestGroup(groupID,role,note)
    local old=owned("REQUEST",function(r) return r.fields[1]==groupID and r.fields[2]=="pending" end)
    local fields={groupID,"pending",ns.Trim(role),ns.Trim(note),""}
    if old and self:RequestState(old.id)=="pending" then return self:Update(old.id,fields) end
    if old and self:RequestState(old.id)=="accepted" then return nil,L["Your request has already been accepted."] end
    return self:Create("REQUEST",fields)
end
function F:RespondGroup(requestID,accept,note)
    local r=self:Find(requestID)
    if not r or r.kind~="REQUEST" or r.fields[2]~="pending" then return nil,L["Select an original request."] end
    return upsert("REQUEST",{r.fields[1],accept and "accepted" or "declined",r.fields[3],ns.Trim(note),r.id},function(item) return item.fields[5]==r.id and item.fields[2]~="pending" end)
end
function F:WithdrawGroup(requestID)
    local r=self:Find(requestID)
    if not r or r.kind~="REQUEST" or r.fields[2]~="pending" then return nil,L["Original request not found."] end
    return upsert("REQUEST",{r.fields[1],"withdrawn",r.fields[3],"",r.id},function(item) return item.fields[5]==r.id and item.fields[2]~="pending" end)
end
local function later(a,b)
    if not b then return true end
    if a.updated~=b.updated then return a.updated>b.updated end
    if a.revision~=b.revision then return a.revision>b.revision end
    local ai,bi=tonumber(a.id:match(":(%d+)$")),tonumber(b.id:match(":(%d+)$"))
    if ai and bi and ai~=bi then return ai>bi end
    return a.id>b.id
end
function C:RequestIndex()
    -- Access expiry/revocation changes visibility without changing the store.
    local index={originals={},responses={}}
    for _,r in ipairs(F:List("REQUEST")) do
        if r.fields[2]=="pending" then index.originals[#index.originals+1]=r
        else
            local key=r.fields[5]
            index.responses[key]=index.responses[key] or {}
            index.responses[key][#index.responses[key]+1]=r
        end
    end
    return index
end
local function requestState(r,g,index)
    if tonumber(g.fields[5])<=now() then return "expired" end
    local response
    for _,item in ipairs(index.responses[r.id] or {}) do
        if item.fields[5]==r.id and item.fields[1]==g.id then
            if item.fields[2]=="withdrawn" and same(item.owner,r.owner) then return "withdrawn",item end
            if (item.fields[2]=="accepted" or item.fields[2]=="declined") and same(item.owner,g.owner) and later(item,response) then response=item end
        end
    end
    return response and response.fields[2] or "pending",response
end
function F:RequestState(requestID)
    local r=self:Find(requestID);if not r or r.kind~="REQUEST" or r.deleted or r.fields[2]~="pending" then return "missing" end
    local g=self:Find(r.fields[1]);if not g or g.kind~="GROUP" or g.deleted then return "missing" end
    return requestState(r,g,C:RequestIndex())
end
function F:GroupRequests(groupID,search)
    local rows,latest={},{};local me=self:Self()
    local query=ns.Trim(search):lower()
    local index,groups=C:RequestIndex(),{}
    for _,r in ipairs(index.originals) do
        local id=r.fields[1]
        if (not groupID or id==groupID) and groups[id]==nil then groups[id]=self:Find(id) or false end
        local g=groups[id]
        local matches=query=="" or (r.owner.." "..r.guild.." "..table.concat(r.fields," ")):lower():find(query,1,true)
        if matches and (not groupID or r.fields[1]==groupID) and g and g.kind=="GROUP" and not g.deleted and (groupID or same(g.owner,me) or same(r.owner,me)) then
            local key=r.fields[1]..":"..r.owner:lower()
            if later(r,latest[key]) then latest[key]=ns.Copy(r) end
        end
    end
    for _,r in pairs(latest) do r.state=requestState(r,groups[r.fields[1]],index);rows[#rows+1]=r end
    table.sort(rows,function(a,b) return a.owner:lower()<b.owner:lower() end)
    return rows
end
function F:GroupState(groupID)
    local g=self:Find(groupID);local result={free=0,pending=0,accepted=0,expired=true}
    if not g or g.kind~="GROUP" or g.deleted then return result end
    result.expired=tonumber(g.fields[5])<=now()
    for _,r in ipairs(self:GroupRequests(g.id)) do if r.state=="accepted" then result.accepted=result.accepted+1 elseif r.state=="pending" then result.pending=result.pending+1 end end
    result.free=result.expired and 0 or math.max(0,tonumber(g.fields[4])-result.accepted)
    return result
end
function F:InviteParty(name,category)
    name=ns:CanonicalName(name)
    if not self:CanPublish(category=="events" and "EVENT" or "GROUP") or not ns.Access:Can(category or "groups")
        or not ns.Access:PeerCan(name,category or "groups") then return nil,L["You do not have permission to send this group invitation."] end
    local me=self:Self();if same(name,me) then return nil,L["You cannot invite yourself."] end
    if not name or not self:CanLeadGroup() or (InCombatLockdown and InCombatLockdown()) then return nil,L["To invite someone, leave combat and check your group permissions and the character name."] end
    local invite=C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
    if not invite then return nil,L["WoW group invitations are unavailable."] end
    local ok,result=pcall(invite,name)
    if not ok or result==false then return nil,L["WoW rejected the group invitation."] end
    return true
end
function F:InviteGroup(requestID)
    local request=self:Find(requestID);local me=self:Self()
    local group=request and self:Find(request.fields[1])
    if not request or request.kind~="REQUEST" or not group or group.kind~="GROUP" or self:RequestState(request.id)~="accepted" then return nil,L["Accept the request before inviting this player."] end
    if group.fields[1]=="need" and same(group.owner,me) then return self:InviteParty(request.owner) end
    if group.fields[1]=="looking" and same(request.owner,me) then return self:InviteParty(group.owner) end
    return nil,L["Only the group organizer can send this invitation."]
end
function F:RespondEvent(eventID,status,role,note)
    return upsert("RSVP",{eventID,status,ns.Trim(role),ns.Trim(note)},function(r) return r.fields[1]==eventID end)
end
C.DEFAULT_INVITE_MINUTES=15
-- UTC arithmetic is independent of the client's time zone and DST. Avoid
-- os.time and date conversions that rely on a signed 32-bit timestamp.
local function leap(year) return year%4==0 and (year%100~=0 or year%400==0) end
local monthDays={31,28,31,30,31,30,31,31,30,31,30,31}
local yearStart={[1970]=0.0}
for y=1970,2099 do yearStart[y+1]=yearStart[y]+(leap(y) and 366 or 365) end
function C.DaysInMonth(year,month)
    if month==2 and leap(year) then return 29 end
    return monthDays[month]
end
function C.ParseUTC(value)
    local y,m,d,h,minute=ns.Trim(value):match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)%s*UTC$")
    if not y then y,m,d,h,minute=ns.Trim(value):match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$") end
    y,m,d,h,minute=tonumber(y),tonumber(m),tonumber(d),tonumber(h),tonumber(minute)
    if not y or y<1970 or y>2099 or m<1 or m>12 or d<1 or h>23 or minute>59 then return nil end
    if d>C.DaysInMonth(y,m) then return nil end
    local days=yearStart[y]
    for month=1,m-1 do days=days+C.DaysInMonth(y,month) end
    return (days+d-1)*86400+h*3600+minute*60
end
function C.FormatUTC(stamp)
    stamp=tonumber(stamp)
    if not stamp or stamp~=stamp or stamp<0 or stamp>=4102444800 then return nil end
    local days=math.floor(stamp/86400)
    local y,upper=1970,2100
    while upper-y>1 do
        local mid=math.floor((upper+y)/2)
        if days<yearStart[mid] then upper=mid else y=mid end
    end
    local m=1
    days=days-yearStart[y]
    while days>=C.DaysInMonth(y,m) do days=days-C.DaysInMonth(y,m);m=m+1 end
    return string.format("%04d-%02d-%02d %02d:%02d",y,m,days+1,math.floor(stamp/3600)%24,math.floor(stamp/60)%60)
end

-- Keep the five GL4 fields. Older clients display the English schedule in
-- field 2 and use the pull timestamp in field 4 for sorting and expiry.
local function validInvite(pull,invite)
    return invite and invite>=0 and pull-invite>=60 and pull-invite<=86400
end
function C.EventTimes(record)
    local f=record and record.fields
    if not f or not f[4] then return nil end
    local stamp=tonumber(f[4])
    local pull=C.FormatUTC(stamp)
    if not pull then return nil end
    local invite,shown=f[2]:match("^Invite (.-) · Pull (.-) UTC$")
    if shown==pull and stamp%60==0 and #invite==16 and validInvite(stamp,C.ParseUTC(invite)) then
        return pull,invite
    end
    return pull
end
function C.EventSummary(record)
    local pull,invite=C.EventTimes(record)
    if not invite then return record.fields[2] end
    if invite:sub(1,10)==pull:sub(1,10) then
        return string.format(L["%s · Invite %s · Pull %s UTC"],pull:sub(1,10),invite:sub(12),pull:sub(12))
    end
    return string.format(L["Invite %s · Pull %s UTC"],invite,pull)
end
local function schedule(stamp,inviteUTC,event)
    local invite
    if inviteUTC~=nil then
        invite=C.ParseUTC(inviteUTC)
    elseif event and event.fields[4] then
        local _,previous=C.EventTimes(event)
        if not previous then return C.FormatUTC(stamp).." UTC" end
        invite=stamp-(tonumber(event.fields[4])-C.ParseUTC(previous))
    else
        invite=stamp-C.DEFAULT_INVITE_MINUTES*60
    end
    if not validInvite(stamp,invite) then
        return nil,L["Choose an invite time between 1 minute and 24 hours before the pull."]
    end
    return "Invite "..C.FormatUTC(invite).." · Pull "..C.FormatUTC(stamp).." UTC"
end
function F:AddRaidEvent(title,utcText,place,minutes,inviteUTC)
    local stamp,duration=C.ParseUTC(utcText),tonumber(minutes or 180)
    if not stamp or stamp<=now() or not duration or duration~=math.floor(duration) or duration<1 or duration>1440 then return nil,L["Enter a future raid time in YYYY-MM-DD HH:MM UTC format and a duration of 1–1440 minutes."] end
    local shown,err=schedule(stamp,inviteUTC)
    if not shown then return nil,err end
    return self:Create("EVENT",{ns.Trim(title),shown,ns.Trim(place),whole(stamp),whole(duration)})
end
function F:Events(search,includePast)
    local rows={}
    for _,r in ipairs(self:List("EVENT",search)) do if not r.fields[4] or includePast or tonumber(r.fields[4])+tonumber(r.fields[5])*60>now() then rows[#rows+1]=r end end
    table.sort(rows,function(a,b)
        local at,bt=tonumber(a.fields[4]),tonumber(b.fields[4])
        if at and bt and at~=bt then return at<bt end
        if at~=nil and bt==nil then return true elseif at==nil and bt~=nil then return false end
        if a.fields[2]~=b.fields[2] then return a.fields[2]<b.fields[2] end
        return a.id<b.id
    end)
    return rows
end
function F:UpdateEvent(eventID,title,whenText,place,inviteUTC)
    local event=self:Find(eventID)
    if not event or event.kind~="EVENT" or event.deleted then return nil,L["Event not found."] end
    if whenText==event.fields[2] and inviteUTC==nil then
        local fields=event.fields
        fields[1],fields[3]=ns.Trim(title),ns.Trim(place)
        return self:Update(eventID,fields)
    end
    local stamp=C.ParseUTC(whenText)
    if stamp then
        if stamp<=now() and whole(stamp)~=event.fields[4] then return nil,L["New event times must be in the future."] end
        local shown,err=schedule(stamp,inviteUTC,event)
        if not shown then return nil,err end
        return self:Update(eventID,{ns.Trim(title),shown,ns.Trim(place),whole(stamp),event.fields[5] or "180"})
    end
    if event.fields[4] or inviteUTC~=nil then return nil,L["Use YYYY-MM-DD HH:MM UTC to edit this event."] end
    return self:Update(eventID,{ns.Trim(title),ns.Trim(whenText),ns.Trim(place)})
end
function F:EventRoster(eventID)
    local result={yes=0,no=0,maybe=0,roles={},players={}}
    local event=self:Find(eventID);if not event or event.kind~="EVENT" or event.deleted then return result end
    local byOwner={}
    for _,r in ipairs(self:List("RSVP")) do if r.fields[1]==eventID and later(r,byOwner[r.owner:lower()]) then byOwner[r.owner:lower()]=r end end
    for _,r in pairs(byOwner) do
        result[r.fields[2]]=result[r.fields[2]]+1;result.players[#result.players+1]=r
        if r.fields[2]=="yes" then local role=r.fields[3]~="" and r.fields[3] or L["Open"];result.roles[role]=(result.roles[role] or 0)+1 end
    end
    table.sort(result.players,function(a,b) return a.owner:lower()<b.owner:lower() end)
    return result
end
function F:InviteEvent(eventID,name)
    local event=self:Find(eventID);local me=self:Self()
    if not event or event.kind~="EVENT" or event.deleted or not same(event.owner,me) then return nil,L["Only the event organizer can invite players who signed up."] end
    for _,r in ipairs(self:EventRoster(eventID).players) do if same(r.owner,ns:CanonicalName(name)) and r.fields[2]=="yes" then return self:InviteParty(r.owner,"events") end end
    return nil,L["This character has no confirmed sign-up."]
end
function F:CreatePoll(question,options,minutes)
    local ttl=tonumber(minutes)
    if not ttl or ttl~=math.floor(ttl) or ttl<1 or ttl>43200 or type(options)~="table" then return nil,L["Enter a poll duration of 1–43200 minutes and 2–8 options."] end
    local fields={ns.Trim(question),whole(now()+ttl*60)}
    for _,option in ipairs(options) do fields[#fields+1]=ns.Trim(option) end
    return self:Create("POLL",fields)
end
function F:CastVote(pollID,option)
    local n=tonumber(option);if not n or n~=math.floor(n) then return nil,L["Enter a whole number for the option."] end
    return upsert("VOTE",{pollID,whole(n)},function(r) return r.fields[1]==pollID end)
end
function F:PollResults(pollID)
    local poll=self:Find(pollID);local result={total=0,options={},closed=true,voters={}}
    if not poll or poll.kind~="POLL" or poll.deleted then return result end
    result.closed=tonumber(poll.fields[2])<=now()
    for i=3,#poll.fields do result.options[i-2]={label=poll.fields[i],count=0} end
    for _,vote in ipairs(self:List("VOTE")) do
        local index=tonumber(vote.fields[2]);local previous=result.voters[vote.owner:lower()]
        if vote.fields[1]==pollID and result.options[index] and vote.created>=poll.created and vote.updated<=tonumber(poll.fields[2]) and later(vote,previous) then result.voters[vote.owner:lower()]=vote end
    end
    for _,vote in pairs(result.voters) do result.options[tonumber(vote.fields[2])].count=result.options[tonumber(vote.fields[2])].count+1;result.total=result.total+1 end
    return result
end
function F:ApplicationState(applicationID)
    local result
    for _,r in ipairs(self:List("DECISION")) do if r.fields[1]==applicationID and later(r,result) then result=r end end
    return result and result.fields[2] or "pending",result
end
function F:Applications(search,state)
    local rows,decisions={},{}
    for _,r in ipairs(self:List("DECISION")) do
        if later(r,decisions[r.fields[1]]) then decisions[r.fields[1]]=r end
    end
    for _,r in ipairs(self:List("APPLICATION",search)) do
        r.state=decisions[r.id] and decisions[r.id].fields[2] or "pending"
        if not state or state=="all" or state==r.state then rows[#rows+1]=r end
    end
    return rows
end
function C:FormatRecord(r)
    local f=r.fields
    if r.kind=="GROUP" then
        local state=F:GroupState(r.id)
        local title=string.format(f[1]=="looking" and L["Looking for: %s"] or L["We need: %s"],f[2])
        local remaining=state.expired and L["expired"] or string.format(L["%d min left"],math.max(1,math.ceil((tonumber(f[5])-now())/60)))
        return title,(f[3]~="" and f[3].." · " or "")..string.format(L["Open spots: %d · %s"],state.free,remaining)..(f[6]~="" and " · "..f[6] or "")
    end
    if r.kind=="REQUEST" then local group=F:Find(f[1]);return r.owner.." · "..(labels[F:RequestState(r.id)] or f[2]),(group and group.fields[2] or L["Unknown group listing"]).." · "..f[3].." · "..f[4] end
    if r.kind=="RSVP" then return r.owner.." · "..(labels[f[2]] or f[2]),f[3]..(f[4]~="" and " · "..f[4] or "") end
    if r.kind=="POLL" then local result=F:PollResults(r.id);return f[1],string.format(L["Votes reported: %d · %s"],result.total,result.closed and L["closed"] or L["open"]) end
    if r.kind=="VOTE" then local poll=F:Find(f[1]);return string.format(L["%s · Vote"],r.owner),poll and poll.fields[tonumber(f[2])+2] or f[2] end
end
