local _,ns=...
local A,G=ns.Access,ns.ChatGuard
local I={rooms={},serial=0,revisions={},joined={}}
ns.ChatInbox=I
local LIMIT=200
local network={all=true,group=true,trade=true}
local native={guild=true,officer=true,party=true,raid=true,whisper=true}
local events={
    CHAT_MSG_GUILD="guild",CHAT_MSG_OFFICER="officer",
    CHAT_MSG_PARTY="party",CHAT_MSG_PARTY_LEADER="party",
    CHAT_MSG_RAID="raid",CHAT_MSG_RAID_LEADER="raid",CHAT_MSG_RAID_WARNING="raid",
    CHAT_MSG_WHISPER="whisper",CHAT_MSG_WHISPER_INFORM="whisper",
}
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function changed(id)
    if ns.ChatUI and ns.ChatUI.Changed then ns.ChatUI:Changed(id) end
end
-- A draft belongs to a specific audience. Changing native groups or
-- guilds invalidates it even if the room was empty when the change occurred.
function I:Revision(id) return self.revisions[id] or 0 end
local function invalidate(id)
    I.rooms[id]=nil
    I.revisions[id]=I:Revision(id)+1
end
local function checkGroup(id,fn)
    if not fn then return end
    local ok,joined=pcall(fn)
    if not ok or not plain(joined) or type(joined)~="boolean" then return end
    local previous=I.joined[id]
    I.joined[id]=joined
    if not joined and (previous~=false or I.rooms[id]) then
        invalidate(id)
        return true
    end
end
local function clock()
    return GetServerTime and GetServerTime() or time and time() or math.floor(GetTime())
end
local function guildInfo()
    if not GetGuildInfo then return end
    local ok,guild,rank,index,realm=pcall(GetGuildInfo,"player")
    if not ok or not plain(guild) or type(guild)~="string" or guild=="" or not plain(realm) then return end
    local key=guild.."\031"..(type(realm)=="string" and realm or "")
    if plain(index) and type(index)=="number" then return key,index end
    return key,plain(rank) and type(rank)=="string" and rank or nil
end
local function checkGuild()
    local guild,rank=guildInfo()
    local different=guild~=I.guild
    local newRank=different or rank~=I.guildRank
    I.guild,I.guildRank=guild,rank
    if different then invalidate("guild");I.clearedGuild=nil end
    if newRank then
        invalidate("officer")
        if ns.Activities then ns.Activities.history.officer=nil end
    end
    return different,newRank
end
local function buffer(id)
    local b=I.rooms[id]
    if not b then b={rows={},unread=0,lines={}};I.rooms[id]=b end
    return b
end
local function trim(b)
    while #b.rows>LIMIT do
        local row=table.remove(b.rows,1)
        if row.line then b.lines[row.line]=nil end
        if row.unread then b.unread=b.unread-1 end
    end
end
local function entry(name,text,stamp)
    if not plain(name) or not plain(text) or not plain(stamp) or type(name)~="string" or #name>96
        or type(text)~="string" or #text==0 or #text>1000 or text:find("[%z\1-\31\127]")
        or type(stamp)~="number" or not (stamp>0 and stamp<=4294967295) then return end
    name=ns:CanonicalName(name)
    if not name or #name>96 then return end
    I.serial=I.serial+1
    return {name=name,text=text,time=math.floor(stamp),serial=I.serial,outgoing=name:lower()==I.character}
end

-- Only new messages from the main network channel can be kept, after
-- an explicit opt-in. The log lives inside the current GL4 membership
-- and is keyed by the actual character, independently of display names.
local function saveable(text)
    if text:find("GL4.",1,true) then return false end
    for token in text:gmatch("%x+") do if #token>=64 then return false end end
    return true
end
local function archive(row)
    if not I.saved or not saveable(row.text) then return end
    local log=I.saved
    log[#log+1]={name=row.name,text=row.text,time=row.time}
    if #log>LIMIT then table.remove(log,1) end
end
local function active()
    return A:Active() and I.account==A.account and I.id==A.account.id and I.character==A.name:lower()
end
function I:Keep()
    return active() and not A.account.guest and self.saved~=nil
end
function I:SetKeep(enabled)
    if not active() or A.account.guest or type(enabled)~="boolean" then return false end
    if self:Keep()==enabled then return true end
    local a=A.account
    if enabled then
        a.reader=a.reader or {network=self.id,logs={}}
        self.saved={}
        a.reader.logs[self.character]=self.saved
    else
        a.reader.logs[self.character],self.saved=nil,nil
        if not next(a.reader.logs) then a.reader=nil end
        local b=self.rooms.all
        if b then
            for j=#b.rows,1,-1 do
                if b.rows[j].restored then table.remove(b.rows,j) end
            end
        end
    end
    changed("all")
    return true
end
function I:Reset()
    local had=self.account
    self.rooms,self.saved,self.id,self.account,self.character={},nil,nil,nil,nil
    self.guild,self.guildRank,self.clearedGuild=nil,nil,nil
    self.joined={}
    if had then
        for id in pairs(native) do invalidate(id) end
        for id in pairs(network) do invalidate(id) end
        changed()
    end
end
function I:Start()
    if active() then return end
    self:Reset()
    if not A:Active() then return end
    local a=A.account
    self.account,self.id,self.character=a,a.id,A.name:lower()
    self.guild,self.guildRank=guildInfo()
    local r=a.reader
    if a.guest or type(r)~="table" or r.network~=a.id or type(r.logs)~="table" then
        a.reader=nil
        return
    end
    local prior=r.logs[self.character]
    if type(prior)~="table" then r.logs[self.character]=nil;return end
    self.saved={}
    r.logs[self.character]=self.saved
    local b=buffer("all")
    for i=math.max(1,#prior-LIMIT+1),#prior do
        local item=prior[i]
        local row=type(item)=="table" and entry(item.name,item.text,item.time)
        if row and saveable(row.text) then
            row.event,row.restored="CHAT_MSG_CHANNEL",true
            b.rows[#b.rows+1]=row
            archive(row)
        end
    end
end
local function connected(id)
    if ns.ChatActions and ns.ChatActions.Status then
        local _,_,joined=ns.ChatActions:Status(id)
        return joined
    end
    -- Standalone readers (without the composer) still check the actual
    -- name of the WoW channel currently occupying this number.
    local base=G:Channel(id)
    if not base or not GetChannelName then return false end
    local number,actual=GetChannelName(base)
    if not plain(number) or not plain(actual) or type(number)~="number" or number<=0 then return false end
    if actual~=nil and actual~="" and (type(actual)~="string" or actual:lower()~=base:lower()) then return false end
    return G:JoinedRoom(number,base)==id
end
local function available(id)
    if network[id] then
        local ok,joined=pcall(connected,id)
        return ok and joined==true
    end
    if id=="guild" or id=="officer" then checkGuild();return I.guild~=nil end
    return native[id]
end
local function readable(id)
    return active() and not G:IsLocked() and available(id)
end
function I:Clear(id)
    if not network[id] and not native[id] then return end
    self.rooms[id]=nil
    if ns.Activities then ns.Activities.history[id]=nil end
    if id=="guild" then self.clearedGuild=true end
    if id=="all" and self.saved then
        for i=#self.saved,1,-1 do self.saved[i]=nil end
    end
    changed(id)
end
local function conversation(id,target)
    if id=="whisper" and target then
        local name=ns:CanonicalName(target)
        return name and name:lower() or ""
    end
end
function I:Unread(id,target)
    if not self.rooms[id] or not readable(id) then return 0 end
    local b=self.rooms[id]
    if not b or b.unread==0 then return 0 end
    local contact=conversation(id,target)
    if not contact then return b.unread end
    local count=0
    for _,row in ipairs(b.rows) do
        if row.unread and row.name:lower()==contact then count=count+1 end
    end
    return count
end
function I:TotalUnread()
    if not active() or G:IsLocked() then return 0 end
    local count=0
    for id,b in pairs(self.rooms) do
        if b.unread>0 and available(id) and self.rooms[id]==b then count=count+b.unread end
    end
    return count
end
function I:MarkRead(id,target)
    if not self.rooms[id] or not readable(id) then return end
    local b=self.rooms[id]
    if not b or b.unread==0 then return end
    local contact=conversation(id,target)
    for _,row in ipairs(b.rows) do
        if row.unread and (not contact or row.name:lower()==contact) then
            row.unread=nil
            b.unread=b.unread-1
        end
    end
end
-- Match German search spelling without changing the displayed text.
local function fold(s)
    if not s:find("[\128-\255]") then return s:lower() end
    return (s:gsub("[A-Z]",string.lower):gsub("Ä","ae"):gsub("ä","ae")
        :gsub("Ö","oe"):gsub("ö","oe"):gsub("Ü","ue"):gsub("ü","ue")
        :gsub("ß","ss"):gsub("ẞ","ss"))
end
function I:Rows(id,query)
    local out={}
    if not readable(id) or not self.rooms[id] or not plain(query) then return out end
    local q=fold(ns.Trim(query))
    local aliases={}
    for _,row in ipairs(self.rooms[id].rows) do
        local hit=q=="" or fold(row.text):find(q,1,true) or fold(row.name):find(q,1,true)
        if not hit then
            if not aliases[row.name] then
                local alias,main=A:Profile(row.name)
                aliases[row.name]=fold((alias or "").." "..(main or ""))
            end
            hit=aliases[row.name]:find(q,1,true)
        end
        if hit then out[#out+1]=ns.Copy(row) end
    end
    return out
end

-- Each cached message can match only one live event. Repeated identical
-- messages remain distinct, even if sent within one second.
function I:LoadGuild()
    if not readable("guild") or self.clearedGuild or not ns.ChatArchive then return 0 end
    local rows=ns.ChatArchive:Load()
    if #rows==0 then return 0 end
    local b=buffer("guild")
    local matches={}
    for _,row in ipairs(b.rows) do
        local key=row.name:lower().."\031"..row.text
        matches[key]=matches[key] or {}
        table.insert(matches[key],row.time)
    end
    local count=0
    for _,item in ipairs(rows) do
        local row=entry(item.name,item.text,item.time)
        if row then
            local times=matches[row.name:lower().."\031"..row.text]
            local found
            if times then
                for i,t in ipairs(times) do
                    if math.abs(t-row.time)<=2 then table.remove(times,i);found=true;break end
                end
            end
            if not found then
                row.event,row.cached="CHAT_MSG_GUILD",true
                b.rows[#b.rows+1]=row
                count=count+1
            end
        end
    end
    if count>0 then
        table.sort(b.rows,function(a,b)
            if a.time~=b.time then return a.time<b.time end
            return a.serial<b.serial
        end)
        trim(b)
        changed("guild")
    end
    return count
end
function I:Push(id,name,text,outgoing,stamp,event,line)
    if not readable(id) or not plain(outgoing) or not plain(stamp) or not plain(line) then return end
    local b=buffer(id)
    if type(line)~="number" or not (line>0) then line=nil end
    if line and b.lines[line] then return end
    local row=entry(name,text,stamp or clock())
    if not row or network[id] and ns.Ranks and ns.Ranks:Muted(row.name) then return end
    row.outgoing=outgoing==true or row.outgoing
    row.event,row.line=event,line
    if id=="guild" and event then
        for i=#b.rows,1,-1 do
            local cached=b.rows[i]
            if row.time-cached.time>2 then break end
            if cached.cached and math.abs(row.time-cached.time)<=2 and cached.name==row.name and cached.text==text then
                cached.cached,cached.line=nil,line
                if line then b.lines[line]=true end
                return
            end
        end
    end
    if line then b.lines[line]=true end
    if not row.outgoing then row.unread=true;b.unread=b.unread+1 end
    b.rows[#b.rows+1]=row
    trim(b)
    if id=="all" then archive(row) end
    changed(id)
    return true
end
function I:OnEvent(event,...)
    if event=="PLAYER_LOGOUT" then self:Reset();return end
    if event=="GROUP_JOINED" or event=="GROUP_LEFT" then
        invalidate("party");invalidate("raid")
        self.joined=event=="GROUP_LEFT" and {party=false,raid=false} or {}
        changed()
        return
    end
    if event=="GROUP_ROSTER_UPDATE" then
        local party=checkGroup("party",IsInGroup)
        local raid=checkGroup("raid",IsInRaid)
        if party or raid then changed() end
        return
    end
    if event=="PLAYER_GUILD_UPDATE" or event=="GUILD_ROSTER_UPDATE" then
        if active() then
            local guild,rank=checkGuild()
            if guild or rank then changed() end
        end
        return
    end
    local id=events[event]
    if not id and event~="CHAT_MSG_CHANNEL" then return end
    local text,name,_,_,_,_,_,channel,base,_,line=...
    if not id then
        local ok,room=pcall(G.JoinedRoom,G,channel,base)
        if ok then id=room end
    end
    if id then self:Push(id,name,text,event=="CHAT_MSG_WHISPER_INFORM",nil,event,line) end
end
