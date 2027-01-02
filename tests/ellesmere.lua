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
local c=login("Mira North","stories",nil,nil,true,"enUS","Horde",nil,{region=3,pvp=true})
local ns,e=c.ns,c.e
local level=60
e.UnitLevel=function() return level end
assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline display fixture")))
ns.UI:OpenSettings()
local label=ns.UI.settings.fields.chatLabel
label:SetText("GF")
label.scripts.OnTextChanged(label,true)
ns.UI.settingsFallback:Hide()
local function setDisplayOnly(enabled)
    ns.UI:OpenSettings()
    local toggle=ns.UI.settings.fields.displayNameOnly
    toggle:SetChecked(enabled);c.click(toggle)
    ns.UI.settingsFallback:Hide()
end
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
local wins={}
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
    lineID=opts.lineID or lineID+1
    local name=opts.name or c.channel
    local a=pack(opts.text or "Blue item",opts.sender or "Mira North","","7. "..name,nil,"",0,7,name,0,lineID,"Player-1",nil,false)
    local result=pack(filter(f,event,unpack(a,1,a.n)))
    assert(not result[1],"native message suppressed")
    local text=stamp..link.."["..(result[5] or a[4]).."]"..(opts.body or body)
    f:AddMessage(text,1,.75,.75,57,nil,83,event,a,formatter)
    local win=wins[f]
    if win then
        -- EUI shortens the stored hyperlink and sends its display copy to
        -- the mirror. Both events carry the same line ID in different slots.
        local display=opts.secret and secret or text
        if not opts.secret and not opts.full then
            display=text:gsub("(|Hchannel:channel:(%d+)|h)%[.-%]|h","%1[%2]|h",1)
        end
        f.latest.message=display
        win.smf:AddMessage(display,1,.75,.75,57,opts.mismatch and lineID+1 or lineID,event)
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
wins[cf]={cf=cf,smf=mirror}
e.EllesmereUI={_ModuleNS={EllesmereUIChat={_chatWins=wins}}}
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
wins[cf].smf=mirror
local moved=deliver(cf)
check(mirror.hooks==1 and previous.hooks==1 and moved.message==mirror.latest.message
    and moved.message==custom.message,"replacement display picked up without duplicate hooks")
c.locked=true;unchanged({},"chat lockdown");c.locked=false
ns.db.compactChat=false;unchanged({},"native names requested");ns.db.compactChat=true
do
    level=19
    assert(ns.Access:SetProfile("Hansi",c.full))
    local player="|Hplayer:Mira North:55:CHANNEL:7|h[|cff3fc7ebMira North|r]|h"
    local display="|Hplayer:Mira North:55:CHANNEL:7|h[Hansi · |cff3fc7ebMira North|r]|h"
    local payload="100% |cff0070dd|Hitem:1|h[Blue item]|h|r |Hplayer:Mira North|h[Mira North]|h"
    local raw="|h "..player..": "..payload
    local decorated="|h "..display..": |cff999999(19)|r "..payload
    local function ends(line,suffix) return line.message:sub(-#suffix)==suffix end
    local direct=deliver(native,{body=raw})
    check(ends(direct,decorated) and direct.extraData[5][2]==c.full and direct.extraData[5][1]=="Blue item",
        "native sender gains alias and gray level without rewriting names, links or event args")
    local line=deliver(cf,{body=raw,sender=c.full.."-Hidden"})
    check(ends(line,decorated) and line.message==mirror.latest.message and line.message:find("[GF]",1,true),
        "Ellesmere agrees with native hit zones even with a hidden realm suffix")
    check(ends(deliver(cf,{body=decorated}),decorated),"replayed decorations never duplicate")
    check(ends(deliver(cf,{body=raw,full=true}),decorated),"abbreviation off preserves the player ornaments")
    ns.db.compactChat=false
    local unstyled=deliver(cf,{body=raw})
    check(unstyled.message==stamp..link.."[7]"..decorated and unstyled.r==1 and mirror.latest.r==1,
        "player choices are independent of short channel names and guild tint")
    local late=frame()
    check(ends(deliver(late,{body=raw}),decorated) and late.hooks==1,"native observer installs even with compact labels off")
    setDisplayOnly(true)
    local aliasLink="|Hplayer:Mira North:55:CHANNEL:7|h[|cff3fc7ebHansi|r]|h"
    local aliasLine="|h "..aliasLink..": |cff999999(19)|r "..payload
    local hidden=deliver(native,{body=raw})
    check(ends(hidden,aliasLine) and hidden.extraData[5][2]==c.full and hidden.extraData[5][1]=="Blue item",
        "display name only preserves real native target, event args, level, item and second player links")
    check(ends(deliver(cf,{body=raw}),aliasLine) and ends(mirror.latest,aliasLine),
        "display name only also works without compact channel labels")
    ns.db.compactChat=true
    local shortName=deliver(cf,{body=raw,sender=c.full.."-Hidden"})
    check(ends(shortName,aliasLine) and mirror.latest.message==shortName.message and shortName.message:find("[GF]",1,true),
        "Ellesmere and native agree on alias, color, channel label and hit zones")
    local second,extra=frame(),frame()
    second.channelList={c.channel}
    wins[second]={cf=second,smf=extra}
    local mainCount=mirror.lines
    local same=deliver(second,{body=raw,sender=c.full.."-Hidden",lineID=lineID})
    check(same.message==shortName.message and extra.latest.message==same.message and extra.latest.r==.2
        and extra.latest.g==.6 and extra.latest.b==1 and mirror.latest.extraData[2]==extra.latest.extraData[2],
        "the same line keeps its label, alias, level and guild color in two subscribed windows")
    check(extra.lines==1 and second.lines==1 and mirror.lines==mainCount and extra.hooks==1,
        "each subscribed window receives its own line once")
    local replacement=frame()
    replacement.channelList={c.channel}
    wins[second]=nil
    wins[replacement]={cf=replacement,smf=extra}
    local rebound=deliver(replacement,{body=raw})
    check(rebound.message==shortName.message and rebound.message==extra.latest.message
        and rebound.r==.2 and extra.latest.g==.6 and extra.latest.b==1,
        "a reused display follows its replacement native frame")
    check(extra.hooks==1 and extra.lines==2 and replacement.lines==1 and second.latest==same,
        "reusing a mirror leaves the old frame alone without adding a second hook")
    check(ends(deliver(cf,{body=aliasLine}),aliasLine),"replayed display names keep a single color and level")
    do
        local original=ns.Ranks
        ns.Ranks=setmetatable({Label=function(_,name) if name==c.full then return "|cff40cceeRaid lead|r" end end},
            {__index=original})
        check(not ns.db.showChatRanks and ends(deliver(cf,{body=raw}),aliasLine),"rank tags default to off")
        ns.db.showChatRanks=true
        local tagged="|h [|cff40cceeRaid lead|r] "..aliasLine:sub(4)
        check(ends(deliver(native,{body=raw}),tagged) and ends(deliver(cf,{body=raw}),tagged) and ends(mirror.latest,tagged),
            "rank tags preserve native and mirrored links, level, player color and message body")
        check(ends(deliver(cf,{body=tagged}),tagged),"replayed chat shows the rank only once")
        check(ends(deliver(cf,{body=raw,sender="Someone Else"}),raw),"rank tags never claim a mismatched player link")
        ns.db.showChatRanks=false
        ns.Ranks=original
    end
    level=60
    check(ends(deliver(cf,{body=raw}),"|h "..aliasLink..": "..payload),"max level stays hidden in display name only mode")
    level=19
    check(ends(deliver(cf,{body=raw,sender="Someone Else"}),raw),"link and event sender must match")
    unchanged({name="General"},"world chat never gets a profile or level")
    unchanged({sender=secret},"protected sender")
    unchanged({text=secret},"protected body")
    unchanged({mismatch=true},"profile skipped on mismatched line IDs")
    e.C_ChatInfo.IsChatLineCensored=function() return true end
    unchanged({},"profile skipped on censored messages")
    e.C_ChatInfo.IsChatLineCensored=function() return false end
    setDisplayOnly(false)
    check(ends(deliver(native,{body=raw}),decorated) and ends(deliver(cf,{body=raw}),decorated),
        "turning off the toggle restores both names on the next native and Ellesmere lines")
    level=60
    check(ends(deliver(cf,{body=raw}),"|h "..display..": "..payload),"an alias survives reaching the cap")
    level=secret
    check(ends(deliver(cf,{body=raw}),"|h "..display..": "..payload),"a protected unit level is never compared or displayed")
    assert(ns.Access:SetProfile("",c.full))
    level=5
    local icon=" |A:friendslist-recentallies-yellow:11:11|a"
    local withIcon="|h "..player..icon..": "
    check(ends(deliver(cf,{body=withIcon..payload}),withIcon.."|cff999999(5)|r "..payload),
        "same-character main stays implicit and a recent ally icon stays before the colon")
    assert(ns.Model:Replace("ZDF Fernsehgarten",{{name="Lina Oak",class="MAGE",level=6,status="ONLINE",zone="Durotar"}},
        "Reporter",e.GetTime(),"remote"))
    local remote="|h |Hplayer:Lina Oak|h[Lina Oak]|h: "
    local originalProfile=ns.Access.Profile
    local nickname
    ns.Access.Profile=function(self,name)
        if name=="Lina Oak" then return nickname,"Mira North" end
        return originalProfile(self,name)
    end
    setDisplayOnly(true)
    check(ends(deliver(cf,{sender="Lina Oak",body=remote..payload}),
        "|h |Hplayer:Lina Oak|h[Mira North · Lina Oak]|h: |cff999999(6)|r "..payload),
        "a remote main label keeps the speaking alt's name, level and whisper target")
    nickname="Lini"
    e.UnitClass=function() return "Warrior","WARRIOR" end
    e.RAID_CLASS_COLORS={MAGE={r=.2,g=.6,b=1},WARRIOR={r=1,g=.6,b=.2}}
    local mageLine="|h |Hplayer:Lina Oak|h[|cff3399ffLini|r]|h: |cff999999(6)|r "..payload
    check(ends(deliver(cf,{sender="Lina Oak",body=remote..payload}),mageLine) and ends(mirror.latest,mageLine),
        "speaking mage alt supplies level and class instead of warrior main")
    ns.Model:PersonalRow("Lina Oak","ZDF Fernsehgarten","Mira North","member",7,"WARRIOR","Durotar","ONLINE")
    check(ends(deliver(native,{sender="Lina Oak",body=remote..payload}),
        "|h |Hplayer:Lina Oak|h[|cffff9933Lini|r]|h: |cff999999(7)|r "..payload),
        "fresh personal data overrides both guild level and class together")
    ns.db.shareRoster=false
    local nativeColor="|h |Hplayer:Lina Oak|h[|cff7dafffLina Oak|r]|h: "
    check(ends(deliver(cf,{sender="Lina Oak",body=nativeColor..payload}),
        "|h |Hplayer:Lina Oak|h[|cff7dafffLini|r]|h: "..payload),"no hidden roster lookup when sharing is off")
    ns.Access.Profile=originalProfile
    check(ends(deliver(cf,{sender="Lina Oak",body=remote..payload}),remote..payload),"no remote level with sharing off")
    setDisplayOnly(false)
    ns.db.shareRoster=true
end
ns.ChatGuard.rooms.all.failed=true;unchanged({},"unavailable room")
check(e.ChatTypeInfo.CHANNEL7.r==1 and e.ChatTypeInfo.CHANNEL7.g==.75,"no global channel recoloring")
print("Ellesmere chat: "..checks.." checks passed")
