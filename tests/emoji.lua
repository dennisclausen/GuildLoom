-- Model both WoW filter APIs. The renderer must never send, suppress or
-- change the routing of chat, even if a player's channel numbers change.
local checks=0
local function check(value,label)
    checks=checks+1
    assert(value,label)
end
local unpack=unpack or table.unpack
local function pack(...) return {n=select("#",...),...} end
local event="CHAT_MSG_CHANNEL"
local texture="|TInterface\\AddOns\\GuildLoom\\Media\\Emoji:"
local function client(legacy)
    local env=setmetatable({},{__index=_G})
    env._G=env
    local ns={}
    local c={ns=ns,active=true,rights={},ids={},registrations={},writes=0}
    local function load(name)
        local path="GuildLoom/"..name..".lua"
        local f
        if setfenv then f=assert(loadfile(path));setfenv(f,env)
        else f=assert(loadfile(path,"t",env)) end
        f("GuildLoom",ns)
    end
    local function register(name,fn)
        c.registrations[#c.registrations+1]={event=name,fn=fn}
    end
    local function write() c.writes=c.writes+1 end
    env.GetLocale=function() return legacy and "deDE" or "enUS" end
    env.GetTime=function() return 100 end
    env.GetChannelName=function(name) return c.ids[name] or 0 end
    env.issecretvalue=function(x) return c.secret~=nil and x==c.secret end
    env.C_ChatInfo={
        InChatMessagingLockdown=function() return c.lockdown end,
        SendAddonMessage=write,SendChatMessage=write
    }
    env.Enum={AddOnRestrictionType={Chat=1}}
    env.C_RestrictedActions={IsAddOnRestrictionActive=function(kind) return c.restricted and kind==1 end}
    env.JoinTemporaryChannel=write
    env.LeaveChannelByName=write
    env.SetChannelPassword=write
    env.SendChatMessage=write
    env.ChatFrameUtil={OpenChat=write}
    if not legacy then env.ChatFrameUtil.AddMessageEventFilter=register end
    env.ChatFrame_AddMessageEventFilter=legacy and register or nil
    load("Locale");load("Core")
    ns.db=ns.Copy(ns.DEFAULTS)
    ns.db.channel="AllianceTestRoom"
    ns.Access={
        Active=function() return c.active end,
        Can=function(_,category) return c.rights[category]~=false end
    }
    load("ChatGuard")
    for i,room in ipairs({"all","group","trade"}) do
        local name=ns.ChatGuard:Channel(room)
        c.ids[name]=i+4
        ns.ChatGuard.rooms[room]={name=name,secured=room~="group",knownOwner=room=="group"}
    end
    load("Emoji")
    return c,ns.Emoji
end

local function icon(value)
    if type(value)~="string" or value:sub(1,#texture)~=texture or value:sub(-2)~="|t" then return false end
    -- WoW texture arguments 5–10 are source width, height and pixel bounds.
    local fields={}
    for field in (value:sub(#texture+1,-3)..":"):gmatch("(.-):") do fields[#fields+1]=field end
    local w,h,l,r,t,b=tonumber(fields[5]),tonumber(fields[6]),tonumber(fields[7]),
        tonumber(fields[8]),tonumber(fields[9]),tonumber(fields[10])
    return w and h and l and r and t and b and 0<=l and l<r and r<=w and 0<=t and t<b and b<=h
end

do
    local c,e=client()
    local icons={}
    for _,token in ipairs({":smile:",":joy:",":heart:",":thumbs_up:",":+1:",":fire:",":)",";-)",":D","<3","❤️","👍🏽","😂","🔥"}) do
        local result=pack(e:Render(token))
        check(result.n==1 and icon(result[1]),"one local atlas icon for "..token)
        icons[token]=result[1]
    end
    local unique={}
    for _,token in ipairs({":smile:",":joy:",":heart:",":thumbs_up:",":fire:"}) do
        check(not unique[icons[token]],"distinct atlas cell for "..token)
        unique[icons[token]]=true
    end
    check(icons[":+1:"]==icons[":thumbs_up:"] and icons["👍🏽"]==icons[":thumbs_up:"],"thumb aliases and skin tone")
    check(icons["❤️"]==icons[":heart:"] and icons["<3"]==icons[":heart:"],"heart aliases and variation selector")
    local line="Grüße 😂 ❤️ 👍🏽 🔥"
    local ascii="Grüße :joy: :heart: :thumbs_up: :fire:"
    check(e:Encode(line)==ascii,"supported Unicode becomes readable ASCII shortcodes")
    check(e:Render(line)==e:Render(ascii),"native and encoded messages use the same local artwork")
    check(e:Render("Hey :) adventurer!")==("Hey "..icons[":)"].." adventurer!"),"surrounding text and whitespace survive")
    local plain=":joy: :+1: :) ;-) :D <3 :unknown_code:"
    check(e:Encode(plain)==plain,"outgoing shortcodes and ASCII faces stay readable")
    local item="|cffa335ee|Hitem:19019::::::::60|h[Blade :smile: ❤️ :)]|h|r"
    local player="|Hplayer:Someone-TestRealm:1:CHANNEL:5|h[Name :D 😂]|h"
    local art="|TInterface\\Icons\\Example:16:16:0:0|t"
    for _,text in ipairs({
        "", "Plain text", ":unknown_code:", "Meet at 19:30:00 or 20:15.",
        "https://example.test/a/:D?q=1", "http://example.test/:)", "https://example.test/:smile:",
        item,player,art,icons[":joy:"],"🜁","🧑‍🍳","👍🏽‍🚀","🦄‍🔥"
    }) do
        check(e:Render(text)==text and e:Encode(text)==text,"preserve markup, URLs, times or unsupported text: "..text)
    end
    local protected=item.." "..player.." "..art
    check(e:Render(protected.." :smile:")==protected.." "..icons[":smile:"],"resume rendering after WoW markup")
    check(e:Encode(protected.." ❤️")==protected.." :heart:","encode only outside hyperlinks and textures")
    check(e:Render(string.rep(":joy: ",18))==string.rep(icons[":joy:"].." ",16)..":joy: :joy: ",
        "only the first 16 icons render and remaining text stays intact")
    local prefix=string.rep("x",255-#" :thumbs_up:")
    check(e:Encode(prefix.." 👍")==prefix.." :thumbs_up:","255-byte expansion fits exactly")
    local overflow="x"..prefix.." 👍"
    check(e:Encode(overflow)==overflow,"oversize expansion keeps the original message")
    local mixed=string.rep("ä",121).." 😂 👍"
    check(#mixed<=255 and e:Encode(mixed)==mixed,"byte limit includes UTF-8 and rolls back every replacement")
    c.ns.db.chatEmoji=false
    check(e:Render(line)==line and e:Encode(line)==line and e:Render(plain)==plain,"one setting disables both transformations")
end

-- Preserve the event argument count, including nil holes and trailing nils.
local function args(text,id,name)
    return pack(text,"Test Player-TestRealm",nil,id..". "..name,nil,"",0,id,name,nil,123,"Player-1-ABC",nil,false,nil)
end
local function dispatch(c,kind,a)
    local result=pack(c.filter({},kind,unpack(a,1,a.n)))
    assert(not result[1],"an emoji filter must never hide a chat message")
    if result[2]~=nil and result[2]~=a[1] then
        assert(result.n==a.n+1,"the filter changed the event argument count")
        for i=2,a.n do assert(result[i+1]==a[i],"changed chat metadata at argument "..i) end
        return result[2]
    end
    return a[1]
end
for _,legacy in ipairs({false,true}) do
    local c,e=client(legacy)
    e:Start();e:Start()
    check(#c.registrations==1 and c.registrations[1].event==event and type(c.registrations[1].fn)=="function",
        "register a single channel filter with the "..(legacy and "legacy" or "modern").." API")
    c.filter=c.registrations[1].fn
    local rooms=c.ns.ChatGuard.rooms
    local text="Hello :smile: ❤️"
    local rendered=e:Render(text)
    local function deliver(room,kind)
        local name=rooms[room].name
        return dispatch(c,kind or event,args(text,c.ids[name],name))
    end
    for _,room in ipairs({"all","group","trade"}) do
        check(rendered~=text and deliver(room)==rendered,"render inside the confirmed "..room.." room")
    end
    check(deliver("all","CHAT_MSG_OFFICER")==text and deliver("all","CHAT_MSG_GUILD")==text,"never process native officer or guild chat")
    check(dispatch(c,event,args(text,2,"General"))==text,"unrelated channels pass through")
    local room=rooms.all
    local id=c.ids[room.name]
    rooms.all=nil
    check(dispatch(c,event,args(text,id,room.name))==text,"a native channel without a GuildLoom room stays untouched")
    rooms.all=room
    c.ids[room.name]=0
    check(dispatch(c,event,args(text,id,room.name))==text,"an old channel ID after a disconnect cannot match")
    c.ids[room.name]=9
    check(deliver("all")==rendered,"current channel number is resolved at display time")
    c.ns.db.chatEmoji=false
    check(deliver("all")==text,"disable the installed filter without reloading")
    c.ns.db.chatEmoji=true
    c.active=false
    check(deliver("all")==text,"expired membership cannot render a stale room")
    c.active=true
    c.rights.chat=false
    check(deliver("all")==text,"the alliance room requires chat access")
    c.rights.chat=true
    c.rights.craft=false
    check(deliver("trade")==text and deliver("all")==rendered,"check permissions separately for each channel")
    c.rights.craft=true
    c.rights.groups=false
    check(deliver("group")==text,"group room permission is required")
    c.rights.groups=true
    room.failed=true
    check(deliver("all")==text,"failed joins are not active rooms")
    room.failed=nil
    room.secured=false
    check(deliver("all")==text,"pending joins do not trigger password negotiation or rendering")
    room.secured=true
    c.lockdown=true
    check(deliver("all")==text,"chat lockdown")
    c.lockdown=false
    c.restricted=true
    check(deliver("all")==text,"restricted chat actions")
    c.restricted=false
    c.secret=text
    check(deliver("all")==text,"secret message passes through untouched")
    c.secret=c.ids[room.name]
    check(deliver("all")==text,"secret channel ID is not used for matching")
    c.secret=nil
    check(deliver("all")==rendered,"normal message rendering resumes after restrictions")
    check(c.writes==0 and rooms.all==room and rooms.group.knownOwner and rooms.trade.secured,
        "the filter never sends chat, edits subscriptions or mutates room ownership")
end
print("Chat emoji: "..checks.." checks passed")
