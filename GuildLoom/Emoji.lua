local _,ns=...
local E={entries={}}
ns.Emoji=E
local names,faces,unicode={},{},{}
local function plain(x) return not (issecretvalue and issecretvalue(x)) end

-- Row-major order matches scripts/emoji-atlas.mjs. A sender supplies only
-- text. All texture paths and coordinates come from this fixed catalog.
local function add(name,chars,aliases,smileys)
    local i=#E.entries
    local x,y=(i%8)*32,math.floor(i/8)*32
    local entry={code=":"..name..":",x=x,y=y}
    entry.icon=string.format("|TInterface\\AddOns\\GuildLoom\\Media\\Emoji:0:0:0:0:256:128:%d:%d:%d:%d|t",x,x+32,y,y+32)
    E.entries[i+1]=entry
    names[name]=entry
    for char in chars:gmatch("%S+") do unicode[char]=entry end
    for alias in (aliases or ""):gmatch("%S+") do names[alias]=entry end
    for face in (smileys or ""):gmatch("%S+") do faces[face]=entry end
end
add("smile","🙂 😊 ☺ 😄","smiley blush slightly_smiling_face",":) :-)")
add("grin","😁 😀 😃","grinning",":D :-D")
add("joy","😂","tears_of_joy")
add("wink","😉",nil,";) ;-)")
add("tongue","😛 😜 😝","stuck_out_tongue",":P :-P :p :-p ;P ;p")
add("heart_eyes","😍 🥰","love")
add("sunglasses","😎","cool","8-)")
add("thinking","🤔","think")
add("cry","😢 😞 😔",nil,":( :-(")
add("sob","😭","crying",":'( :'-(")
add("angry","😠 😡","rage",">:( >:-(")
add("surprised","😮 😯 😲 😱","open_mouth scream",":O :-O :o :-o")
add("sweat_smile","😅")
add("rofl","🤣 😆","laughing","xD XD")
add("upside_down","🙃","upside_down_face")
add("skull","💀 ☠")
add("heart","❤ ♥ 💖 💕","red_heart","<3")
add("broken_heart","💔",nil,"</3")
add("thumbs_up","👍","+1 thumbsup")
add("thumbs_down","👎","-1 thumbsdown")
add("clap","👏","applause")
add("pray","🙏","thanks")
add("muscle","💪","flex")
add("wave","👋","hello")
add("fire","🔥","flame")
add("star","⭐ 🌟")
add("sparkles","✨")
add("tada","🎉 🥳","party")
add("beer","🍺")
add("cheers","🍻","beers")
add("eyes","👀")
add("check","✅ ✔","white_check_mark heavy_check_mark")

-- WoW's Lua 5.1 has no utf8 library. Consume an entire joined sequence
-- even when only one component has artwork, e.g. a heart joined to fire.
local function component(s,i)
    local _,last=s:find("^[\192-\244][\128-\191]*",i)
    if not last then return nil,i+1 end
    local char=s:sub(i,last)
    local after=last+1
    local suffix=s:sub(after,after+2)
    if suffix=="\239\184\143" then after=after+3 -- VS16
    elseif suffix=="\239\184\142" then return nil,after+3 end -- text presentation
    local _,tone=s:find("^\240\159\143[\187-\191]",after)
    if tone then after=tone+1 end
    return unicode[char],after
end
local function symbol(s,i)
    local entry,after=component(s,i)
    while s:sub(after,after+2)=="\226\128\141" do
        entry=nil
        local _,nextPos=component(s,after+3)
        after=nextPos
    end
    return entry,after
end

local ends={H="|h",T="|t",A="|a",K="|k"}
local function afterEscape(s,i)
    local key=s:sub(i+1,i+1)
    local closing=ends[key]
    if closing then
        local _,last=s:find(closing,i+2,true)
        if key=="H" and last then _,last=s:find(closing,last+1,true) end
        return (last or #s)+1
    end
    if key=="c" then
        if s:sub(i+2,i+2)=="n" then return (s:find(":",i+3,true) or #s)+1 end
        return i+10
    end
    return i+2
end

local function ascii(s,i)
    local _,last,key=s:find("^:([%w_+%-]+):",i)
    if key then
        local entry=names[key:lower()]
        if entry then return entry,last+1 end
    end
    -- Keep regular words, timestamps, ratios and distances like <30 intact.
    if i>1 and s:sub(i-1,i-1):find("[%w_]") then return nil,i+1 end
    for size=4,2,-1 do
        local face=s:sub(i,i+size-1)
        if #face==size and faces[face] and not s:sub(i+size,i+size):find("[%w_]") then
            return faces[face],i+size
        end
    end
    return nil,i+1
end

local function transform(s,encode)
    if not ns.db or ns.db.chatEmoji==false or not plain(s) or type(s)~="string" or #s>4096 then return s end
    local parts,start,i,count=nil,1,1,0
    while i<=#s do
        local ch=s:sub(i,i)
        local entry,after
        if ch=="|" then
            after=afterEscape(s,i)
        elseif ch:find("[hHwWfF]") and (s:find("^[Hh][Tt][Tt][Pp][Ss]?://",i)
            or s:find("^[Ww][Ww][Ww]%.",i) or s:find("^[Ff][Tt][Pp]://",i)) then
            after=s:find("[%s|]",i+1) or #s+1
        elseif s:byte(i)>=192 then
            entry,after=symbol(s,i)
        elseif not encode and ch:find("[:;<>8xX]") then
            entry,after=ascii(s,i)
        end
        if entry then
            parts=parts or {}
            parts[#parts+1]=s:sub(start,i-1)
            parts[#parts+1]=encode and entry.code or entry.icon
            start=after
            count=count+1
            if not encode and count==16 then break end
        end
        i=after or i+1
    end
    if not parts then return s end
    parts[#parts+1]=s:sub(start)
    return table.concat(parts)
end

function E:Encode(text,limit)
    if not plain(text) or type(text)~="string" or not text:find("[\226\240]") then return text end
    local result=transform(text,true)
    if #result>(limit or 255) then return text end
    return result
end
function E:Render(text)
    return transform(text,false)
end

local function filter(_,event,message,...)
    if event~="CHAT_MSG_CHANNEL" or not ns.db or not ns.db.chatEmoji or not plain(message)
        or type(message)~="string" then return false end
    local id,base=select(7,...)
    if not ns.ChatGuard:JoinedRoom(id,base) or not message:find("[:;<8xX\226\240]") then return false end
    local display=E:Render(message)
    if display~=message then return false,display,... end
    return false
end

function E:Start()
    if self.registered then return end
    local register=ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
    if register then self.registered=pcall(register,"CHAT_MSG_CHANNEL",filter) end
end
