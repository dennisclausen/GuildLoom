local _,ns=...
local Archive={}
ns.ChatArchive=Archive

-- Only read messages already downloaded for the character's own guild.
-- Never subscribe, request more pages, focus a stream or advance its marker.
local LIMIT=100
local function plain(x)
    return not (issecretvalue and issecretvalue(x))
end
local function readable(t)
    return plain(t) and type(t)=="table" and (not canaccesstable or canaccesstable(t))
end
local function number(n)
    return plain(n) and type(n)=="number" and n>=0 and n<math.huge
end
local function validID(id)
    return readable(id) and number(id.epoch) and id.epoch>0 and number(id.position)
end
local function earlier(a,b)
    if a.epoch==b.epoch then return a.position<b.position end
    return a.epoch<b.epoch
end
local function guildStream(api,club)
    local streams=api.GetStreams(club)
    if not readable(streams) then return end
    for i=1,math.min(#streams,64) do
        local stream=streams[i]
        if readable(stream) and plain(stream.streamType) and stream.streamType==Enum.ClubStreamType.Guild
            and plain(stream.leadersAndModeratorsOnly) and stream.leadersAndModeratorsOnly==false
            and number(stream.streamId) then return stream.streamId end
    end
end
local function row(m)
    if not readable(m) or not plain(m.destroyed) or m.destroyed~=false or not validID(m.messageId)
        or not readable(m.author) or not plain(m.author.name) or not plain(m.content)
        or type(m.content)~="string" or m.content=="" or #m.content>1000 then return end
    local name=ns:CanonicalName(m.author.name)
    if not name then return end
    return {name=name,text=m.content,epoch=m.messageId.epoch,position=m.messageId.position}
end
local function read()
    local api=C_Club
    if not api or not api.GetGuildClubId or not api.GetClubInfo or not api.GetStreams
        or not api.GetMessageRanges or not api.GetMessagesBefore or not Enum
        or not Enum.ClubStreamType or not Enum.ClubStreamType.Guild or not Enum.ClubType or not Enum.ClubType.Guild
        or not ns.Access:Active() or ns.ChatGuard:IsLocked() then return end
    local guild=GetGuildInfo and GetGuildInfo("player")
    if not plain(guild) or type(guild)~="string" or guild=="" then return end
    local club=api.GetGuildClubId()
    if not number(club) then return end
    local info=api.GetClubInfo(club)
    if not readable(info) or not plain(info.clubType) or info.clubType~=Enum.ClubType.Guild
        or not plain(info.name) or info.name~=guild then return end
    local stream=guildStream(api,club)
    if not stream then return end
    local ranges=api.GetMessageRanges(club,stream)
    if not readable(ranges) or #ranges==0 then return end
    local range=ranges[#ranges]
    if not readable(range) or not validID(range.newestMessageId) or not validID(range.oldestMessageId)
        or earlier(range.newestMessageId,range.oldestMessageId) then return end
    local messages=api.GetMessagesBefore(club,stream,range.newestMessageId,LIMIT)
    if not readable(messages) then return end
    local rows={}
    for i=1,math.min(#messages,LIMIT) do
        local entry=row(messages[i])
        if entry then rows[#rows+1]=entry end
    end
    table.sort(rows,earlier)
    for _,entry in ipairs(rows) do
        entry.time=math.floor(entry.epoch/1000000)
        entry.epoch,entry.position=nil,nil
    end
    return rows
end
function Archive:Load()
    -- Clubs can be unavailable or become restricted during world changes.
    local ok,rows=pcall(read)
    if ok and rows then return rows end
    return {}
end
