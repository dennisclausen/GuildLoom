-- Model Forever's native hit zones and the separate EllesmereUI chat display.
-- They must agree on every line without changing the route or sending twice.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local unpack=unpack or table.unpack
local function pack(...) return {n=select("#",...),...} end
local function frame()
    local f={hooks=0,lines=0}
    f.historyBuffer={GetEntryAtIndex=function(_,i) assert(i==1);return f.latest end}
    function f:AddMessage(message,r,g,b,...)
        self.lines=self.lines+1
        self.latest={message=message,r=r,g=g,b=b,extraData=pack(...)}
    end
    return f
end

local _,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local c=login("Mira North","stories",nil,nil,false,"enUS","Horde",nil,{region=3,pvp=true})
local ns,e=c.ns,c.e
assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline display fixture")))
ns.db.chatLabel="GF"
local event,filter,secret="CHAT_MSG_CHANNEL",nil,{}
e.ChatTypeInfo={GUILD={r=.25,g=1,b=.25,id=4},CHANNEL7={r=1,g=.75,b=.75,id=57}}
e.issecretvalue=function(x) return x==secret end
e.ChatFrameUtil.AddMessageEventFilter=function(kind,fn) if kind==event then filter=fn end end
e.hooksecurefunc=function(f,key,fn)
    assert(key=="AddMessage")
    f.hooks=f.hooks+1
    local prior=f[key]
    f[key]=function(...) prior(...);fn(...) end
end
local native,cf,mirror=frame(),frame(),frame()
e.DEFAULT_CHAT_FRAME=native
ns.ChatStyle:Start()
local stamp="12:34 "
local link="|Hchannel:channel:7|h"
local body="|h |Hplayer:Mira North|h[|cff3fc7ebMira North|r]|h: |cff0070dd|Hitem:1|h[Blue item]|h|r [7]"
local short=stamp..link.."[7]"..body
local function formatter() end
local lineID=40
local function deliver(f,opts)
    opts=opts or {}
    lineID=lineID+1
    local name=opts.name or c.channel
    local a=pack("Blue item","Mira North","","7. "..name,nil,"",0,7,name,0,lineID,"Player-1",nil,false)
    local result=pack(filter(f,event,unpack(a,1,a.n)))
    assert(not result[1],"native message suppressed")
    local text=stamp..link.."["..(result[5] or a[4]).."]"..body
    f:AddMessage(text,1,.75,.75,57,nil,83,event,a,formatter)
    if f==cf then
        -- EUI shortens the stored hyperlink and sends its display copy to
        -- the mirror. Both events carry the same line ID in different slots.
        local display=opts.secret and secret or text
        if not opts.secret and not opts.full then
            display=text:gsub("(|Hchannel:channel:(%d+)|h)%[.-%]|h","%1[%2]|h",1)
        end
        cf.latest.message=display
        mirror:AddMessage(display,1,.75,.75,57,opts.mismatch and lineID+1 or lineID,event)
    end
    return f.latest
end
local function numbered(line)
    return line.message:gsub("|cff%x%x%x%x%x%x",""):gsub("|r",""):find("[7. GF]",1,true)
end
local function green(line) return line.r==.25 and line.g==1 and line.b==.25 end
local other=frame()
other.channelList={"General"}
deliver(other)
check(other.hooks==0,"no hook on unsubscribed tabs")
native.channelList={c.channel}
cf.channelList={"General",c.channel:lower()}
local original=deliver(native)
check(numbered(original) and green(original),"native numbered link and guild RGB")
e.EllesmereUI={_ModuleNS={EllesmereUIChat={_chatWins={[cf]={cf=cf,smf=mirror}}}}}
local first=deliver(cf)
check(first.message==stamp..link.."|cff40ff40[GF]|r"..body,"only the abbreviated channel link changes")
check(mirror.latest.message==first.message and green(first) and green(mirror.latest),"aligned links and guild RGB")
local data=first.extraData
check(data.n==6 and data[1]==57 and not data[2] and data[3]==83 and data[4]==event and data[6]==formatter,
    "native IDs, formatter and nil holes survive")
check(data[5][9]==c.channel and data[5][11]==lineID and mirror.latest.extraData[2]==lineID,"original room and line ID")
local full=deliver(cf,{full=true})
check(numbered(full) and mirror.latest.message==full.message and green(mirror.latest),"abbreviation off keeps full label")
e.ChatTypeInfo.GUILD={r=.2,g=.6,b=1,id=4}
local custom=deliver(cf)
check(custom.message==stamp..link.."|cff3399ff[GF]|r"..body and mirror.latest.r==.2 and mirror.latest.g==.6
    and mirror.latest.b==1,"honor a changed guild color")
check(mirror.hooks==1 and mirror.lines==3 and cf.lines==3,"one mirror hook and one delivery per line")
local function unchanged(opts,why)
    local line=deliver(cf,opts)
    local expected=opts.secret and secret or short
    check(line.message==expected and mirror.latest.message==expected and mirror.latest.r==1,why)
end
unchanged({name="General"},"channel number alone is insufficient")
unchanged({mismatch=true},"mismatched line ID")
unchanged({secret=true},"secret line")
e.C_ChatInfo.IsChatLineCensored=function() return true end
unchanged({},"censored line")
e.C_ChatInfo.IsChatLineCensored=function() error("unavailable") end
unchanged({},"unavailable moderation state")
e.C_ChatInfo.IsChatLineCensored=function() return false end
local previous=mirror
mirror=frame()
e.EllesmereUI._ModuleNS.EllesmereUIChat._chatWins[cf].smf=mirror
local moved=deliver(cf)
check(mirror.hooks==1 and previous.hooks==1 and moved.message==mirror.latest.message
    and moved.message==custom.message,"replacement display picked up without duplicate hooks")
c.locked=true;unchanged({},"chat lockdown");c.locked=false
ns.db.compactChat=false;unchanged({},"native names requested");ns.db.compactChat=true
ns.ChatGuard.rooms.all.failed=true;unchanged({},"unavailable room")
check(e.ChatTypeInfo.CHANNEL7.r==1 and e.ChatTypeInfo.CHANNEL7.g==.75,"no global channel recoloring")
print("Ellesmere chat: "..checks.." checks passed")
