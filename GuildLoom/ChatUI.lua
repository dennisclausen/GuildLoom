local _,ns=...
local W,L,I,A=ns.UI.Widgets,ns.L,ns.ChatInbox,ns.ChatActions
local unpack=unpack or table.unpack
local V={room="all",drafts={},revisions={},nav={},fonts={},controls={},people={},lines={},offset=0}
ns.ChatUI=V

-- The native guild, party and whisper routes never share a draft with a
-- network room. The name used to send a whisper is always the real target.
local rooms={
    {"all",L["Network chat"],"chat",113},{"group",L["Group finder"],"groups",151},
    {"trade",L["Trade"],"craft",189},{"guild",L["Guild chat"],"community",264},
    {"officer",L["Officer chat"],"crown",302},{"party",L["Party"],"members",377},
    {"raid",L["Raid"],"pvp",415},{"whisper",L["Whispers"],"rooms",453},
}
local tabs={}
for _,t in ipairs(rooms) do tabs[t[1]]=t end
local network={all=true,group=true,trade=true}
local function nativeGuild(id) return id=="guild" or id=="officer" end
local function safe(value) return ns:SafeText(value) end
local function visible() return V.window and V.window:IsVisible() and ns.Access:Active() end
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function who()
    local ok,name=pcall(GetGuildInfo,"player")
    if ok and plain(name) and type(name)=="string" then return name end
end
local function tone(color) return type(color)=="table" and color or W.theme()[color or "text"] end
local function pos(o,parent,x,y)
    o:ClearAllPoints();o:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
end
local function box(parent,x,y,w,h,kind)
    local f=CreateFrame(kind or "Frame",nil,parent)
    f:SetSize(w,h);pos(f,parent,x,y);return f
end
local function label(f,s,x,y,w,size,color,bold)
    local t=W.text(f,size or 12,"TOPLEFT",x,-y,w)
    t:SetText(s);V.fonts[t]={size or 12,color or "text",bold}
    return t
end
local function fill(f,x,y,w,h,color)
    local t=f:CreateTexture(nil,"BACKGROUND")
    t:SetSize(w,h);pos(t,f,x,y);t:SetColorTexture(unpack(tone(color)))
    return t
end
local function button(f,s,x,y,w,fn,role)
    local b=W.button(f,s,w,x,-y,fn)
    V.controls[b]=role or "button"
    return b
end
local function hideTip() if GameTooltip then GameTooltip:Hide() end end
local function tip(o,s)
    o:SetScript("OnEnter",function(b)
        if GameTooltip then
            GameTooltip:SetOwner(b,"ANCHOR_TOP");GameTooltip:SetText(b.label:GetText())
            GameTooltip:AddLine(s,.82,.87,.94,true);GameTooltip:Show()
        end
    end)
    o:SetScript("OnLeave",hideTip)
end
local function edit(f,x,y,w,h,hint,max,update,search)
    local bg=W.surface("Frame",nil,f);bg:SetSize(w,h);pos(bg,f,x,y)
    V.controls[bg]="input"
    local left=search and 31 or 12
    if search then bg.icon=W.icon(bg,"search",15,"LEFT",9,0,W.theme().muted) end
    local e=box(bg,left,2,w-left-9,h-4,"EditBox")
    e:SetAutoFocus(false);e:SetFont(W.theme().font,13,"")
    if e.SetMaxBytes then e:SetMaxBytes(max) else e:SetMaxLetters(max) end
    V.fonts[e]={13,"text"}
    e.panel=bg
    e.hint=label(bg,hint,left,(h-15)/2,w-left-8,12,"muted")
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    e:SetScript("OnEnterPressed",function() e:ClearFocus() end)
    e:SetScript("OnTextChanged",function()
        local value=e:GetText()
        if not plain(value) then return end
        e.hint:SetShown(value=="")
        if not V.loading and update then update(value) end
    end)
    bg:EnableMouse(true)
    bg:SetScript("OnMouseDown",function() e:SetFocus() end)
    return e
end
local function ink(class)
    local v=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if v and v.r and v.g and v.b then return {v.r,v.g,v.b,1} end
    return W.theme().accent
end
local function clock(stamp,day)
    if date then return date(day and "%Y-%m-%d" or "%H:%M",stamp) end
    if day then return tostring(math.floor(stamp/86400)) end
    return string.format("%02d:%02d",math.floor(stamp/3600)%24,math.floor(stamp/60)%60)
end
local function badge(n) return n>99 and "99+" or n>0 and tostring(n) or "" end
local function draftID()
    if V.room=="whisper" then return "whisper:"..(V.target or "") end
    return V.room
end
local function stillValid(id)
    local rev=V.revisions[id]
    return not rev or rev==I:Revision(id)
end
local function feed()
    local f=V.window
    local list=I:Rows(V.room,f.search:GetText())
    if V.room~="whisper" or not V.target then return list end
    local out={}
    for _,r in ipairs(list) do
        if r.name:lower()==V.target:lower() then out[#out+1]=r end
    end
    return out
end

-- Preserve only known game links and their item quality colors. Do not
-- render user textures, custom hyperlink actions or arbitrary markup.
local allowed={item=true,spell=true,quest=true,enchant=true,recipe=true}
local function linkOK(s)
    local kind=s:match("^(%a+):%d+[%d:%-]*$")
    return kind and allowed[kind]
end
local function escape(s) return (s:gsub("[%z\1-\31\127]"," "):gsub("|","||")) end
local function body(s,asText)
    local out,start={},1
    while true do
        local first,last,link,title=s:find("|H([^|]+)|h([^|]*)|h",start)
        if not first then break end
        local part=s:sub(start,first-1)
        local color=part:match("(|c%x%x%x%x%x%x%x%x)$")
        if color then part=part:sub(1,-11) end
        out[#out+1]=escape(part)
        if not asText and linkOK(link) then
            out[#out+1]=(color or "|cff70c7fc").."|H"..link.."|h"..title.."|h|r"
        else out[#out+1]=safe(title) end
        start=last+1
        if s:sub(start,start+1)=="|r" then start=start+2 end
    end
    out[#out+1]=escape(s:sub(start))
    local value=table.concat(out)
    if not asText and ns.db.chatEmoji and ns.Emoji then value=ns.Emoji:Render(value) end
    return value
end
local function reply(name)
    if name and name:lower()~=ns.Access.name:lower() then
        V:Select("whisper",name)
        V.window.input:SetFocus()
    end
end
local function itemLink(b,link,text,key)
    if plain(link) and type(link)=="string" and linkOK(link) and SetItemRef then
        pcall(SetItemRef,link,text,key,DEFAULT_CHAT_FRAME)
    end
end
local function wheel(f,fn)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,d) fn(d) end)
end
local function scroll(delta)
    local list=feed()
    if not V.last or #list==0 then return end
    local n=delta>0 and math.max(1,V.last-math.min(3,math.max(1,V.first-1))) or math.min(#list,V.last+3)
    if delta>0 and V.first<=1 then return end
    V.anchor=n<#list and list[n].serial or nil
    V:Messages(list)
end
local function makeLine(parent)
    local b=box(parent,0,0,594,44,"Button")
    b.time=W.text(b,11,"TOPLEFT",2,-3,44)
    b.marker=fill(b,48,3,2,16,"muted")
    b.author=W.text(b,13,"TOPLEFT",60,-1,524)
    b.body=W.text(b,14,"TOPLEFT",60,-21,524)
    b.body:SetWordWrap(true)
    if b.body.SetNonSpaceWrap then b.body:SetNonSpaceWrap(true) end
    b.day=W.text(b,11,"TOPLEFT",196,0,200);b.day:SetJustifyH("CENTER")
    b.left=fill(b,1,7,212,1,"border");b.right=fill(b,381,7,207,1,"border")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(self,key)
        if not self.name then return end
        if key=="RightButton" then ns.UI:OpenPlayerMenu(self.name,self) else reply(self.name) end
    end)
    if b.SetHyperlinksEnabled then
        b:SetHyperlinksEnabled(true)
        b:SetScript("OnHyperlinkClick",itemLink)
    end
    wheel(b,scroll)
    return b
end
local function line(b,r,prev,day,today)
    local p=W.theme()
    local compact=prev and not day and prev.name==r.name and prev.outgoing==r.outgoing
        and r.time-prev.time<=90 and r.event==prev.event
    local at=day and 24 or 0
    b.day:SetShown(day~=nil);b.left:SetShown(day~=nil);b.right:SetShown(day~=nil)
    if day then
        b.day:SetFont(p.heading,11,"");b.day:SetText(day==today and L["Today"] or day)
        b.day:SetTextColor(unpack(p.muted))
        b.left:SetColorTexture(unpack(p.border));b.right:SetColorTexture(unpack(p.border))
    end
    local name=V.room=="whisper" and r.outgoing and ns.Access.name or r.name
    local level,class=ns.Model:ChatLevel(name)
    local person=V.lookup[name:lower()]
    local color=ink(class or person and person.class)
    b.name=r.name
    b.author:SetShown(not compact)
    b.marker:SetShown(not compact)
    if not compact then
        local prefix=ns.ChatStyle:RankTag(name)
        local display=ns.Model:DisplayName(name)
        local nick,main=ns.Access:Profile(name)
        if nick and ns.db.displayNameOnly then display=nick
        else
            local alias=ns.Model:ProfileLabel(name,nick,main)
            if alias then display=alias.." · "..display end
        end
        if V.room=="whisper" and r.outgoing and not V.target then display=display.."  >  "..ns.Model:DisplayName(r.name) end
        b.author:SetFont(p.heading,13,"")
        b.author:SetText(prefix..safe(display).."  "..ns.ChatStyle:LevelText(level or person and person.level))
        b.author:SetTextColor(unpack(color))
        pos(b.author,b,60,at)
        pos(b.marker,b,48,at+1)
        b.marker:SetColorTexture(unpack(color))
    end
    b.time:SetFont(p.font,11,"");b.time:SetTextColor(unpack(p.muted))
    b.time:SetText(clock(r.time));pos(b.time,b,1,at+2)
    if not compact then at=at+18 end
    pos(b.body,b,60,at)
    b.body:SetFont(p.font,14,"")
    b.body:SetTextColor(unpack(r.event=="CHAT_MSG_RAID_WARNING" and p.gold or p.text))
    b.body:SetText(body(r.text))
    return at+math.max(17,math.ceil(b.body:GetStringHeight()))+(compact and 5 or 11)
end

local function latest()
    V.anchor,V.divider=nil,nil
    V:Messages()
end
local function badges()
    for id,b in pairs(V.nav) do b.count:SetText(badge(I:Unread(id))) end
    local f=ns.UI.window
    if f and f.chat and f.chat.label then
        local n=I:TotalUnread()
        f.chat.label:SetText(L["Network chat"]..(n>0 and "  "..badge(n) or ""))
    end
end
function V:Messages(list)
    if not visible() then return end
    self.dirty=nil
    local f=self.window
    list=list or feed()
    local total=#list
    local last=total
    if self.anchor then
        last=1
        for i,r in ipairs(list) do if r.serial==self.anchor then last=i;break end end
    end
    local raw=f.search:GetText()
    local query=plain(raw) and ns.Trim(raw) or ""
    local atEnd=plain(raw) and last==total and query==""
    if atEnd and total>0 and not f.export:IsShown() then I:MarkRead(self.room,self.target) end
    local today=clock(GetServerTime(),true)
    local used,n=0,0
    local function fit(i)
        local r,prev=list[i],list[i-1]
        local day=clock(r.time,true)
        local b=self.lines[n+1]
        if not b then b=makeLine(f.feed);self.lines[n+1]=b end
        local h=line(b,r,prev,(not prev or day~=clock(prev.time,true)) and day or nil,today)
        if used+h>f.feed:GetHeight() and n>0 then return end
        n=n+1
        b:SetHeight(h);b:Show();b.index=i
        used=used+h
        return true
    end
    for i=last,1,-1 do if not fit(i) then break end end
    local first=last-n+1
    -- Fill the first page even when the last upward wheel step overshot.
    while first==1 and last<total and fit(last+1) do last=last+1 end
    local ordered={}
    for i,b in ipairs(self.lines) do
        if i<=n then ordered[b.index]=b else b:Hide();b.name=nil end
    end
    local y=0
    for i=first,last do
        local b=ordered[i]
        -- A repeated author's name on a previous page is no longer visible.
        if i==first and not b.author:IsShown() then
            local r=list[i]
            local h=line(b,r,nil,nil,today)
            if used+h-b:GetHeight()<=f.feed:GetHeight() then b:SetHeight(h)
            else line(b,r,list[i-1],nil,today) end
        end
        pos(b,f.feed,0,y);y=y+b:GetHeight()
    end
    self.first,self.last=first,last
    self.anchor=last<total and list[last].serial or nil
    f.empty:SetShown(total==0)
    f.empty:SetText(query~="" and L["No matching messages."] or L["No messages yet. New messages will appear here."])
    f.emptyIcon:SetShown(total==0)
    f.progress:SetText(total==0 and "" or string.format(L["%d–%d of %d messages"],first,last,total))
    f.newest:SetShown(not atEnd and total>0)
    local unread=I:Unread(self.room,self.target)
    f.newest.label:SetText(query~="" and L["Clear search"] or unread>0 and string.format(L["%d new"],unread) or L["Latest"])
    f.up:SetEnabled(first>1);f.down:SetEnabled(last<total)
    f.copy:SetEnabled(total>0)
    f.scroll:SetShown(total>n)
    f.scroll:SetHeight(math.max(10,math.floor(n/math.max(1,total)*f.feed:GetHeight())))
    pos(f.scroll,f.feed,601,math.floor((first-1)/math.max(1,total-n)*(f.feed:GetHeight()-f.scroll:GetHeight())))
    badges()
end
local function personRow(parent,i)
    local b=box(parent,0,(i-1)*41,212,40,"Button")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b.dot=W.icon(b,"online",9,"LEFT",5,0)
    b.title=W.text(b,13,"TOPLEFT",21,-4,150)
    b.meta=W.text(b,11,"TOPLEFT",21,-21,156)
    b.invite=button(b,"",181,7,26,function(self)
        local name=self.pressed or b.item and b.item.name
        self.pressed=nil
        if name then ns.UI:InvitePlayer(name) end
    end)
    -- Roster updates between mouse-down and mouse-up must never retarget
    -- a direct invitation. A new click always captures the visible player.
    b.invite:SetScript("OnMouseDown",function(self) self.pressed=b.item and b.item.name end)
    b.invite.icon=W.icon(b.invite,"invite",14,"CENTER",0,0)
    b.invite:SetScript("OnEnter",function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(L["Invite to group"])
            GameTooltip:AddLine(safe(b.item.name));GameTooltip:Show()
        end
    end)
    b.invite:SetScript("OnLeave",hideTip)
    b:SetScript("OnEnter",function()
        if b.item then ns.UI:PlayerTooltip(b,b.item) end
    end)
    b:SetScript("OnLeave",hideTip)
    b:SetScript("OnClick",function(self,key)
        if not self.item then return end
        if key=="RightButton" then ns.UI:OpenPlayerMenu(self.item.name,self)
        else reply(self.item.name) end
    end)
    return b
end
function V:People()
    if not visible() then return end
    local f,p=self.window,W.theme()
    self.peopleDirty=nil
    local rows,online,total=ns.ChatPeople:Rows(self.room,f.find:GetText(),self.offline)
    self.lookup={}
    for _,r in ipairs(rows) do self.lookup[r.name:lower()]=r end
    local whisper=self.room=="whisper"
    f.count:SetText(whisper and L["Recent contacts"] or nativeGuild(self.room) and
        string.format(L["%d/%d online"],online,total) or string.format(L["%d online"],online))
    self.limit=math.max(0,#rows-#self.people)
    self.offset=math.max(0,math.min(self.offset,self.limit))
    f.noPeople:SetShown(#rows==0)
    f.peopleUp:SetEnabled(self.offset>0)
    f.peopleDown:SetEnabled(self.offset<self.limit)
    f.peopleCount:SetText(#rows==0 and "" or string.format("%d–%d  /  %d",self.offset+1,math.min(#rows,self.offset+#self.people),#rows))
    for i,b in ipairs(self.people) do
        local r=rows[i+self.offset]
        b:SetShown(r~=nil)
        b.item=r
        if r then
            local full=ns.Model:DisplayName(r.name)
            local alias=ns.Model:ProfileLabel(r.name,r.nickname,r.displayMain)
            local lvl=r.level and r.level>0 and r.level.."  ·  " or ""
            local info=r.offline and L["Offline"] or r.unknown and L["Whispers"] or network[self.room] and r.guild or r.zone
            b.title:SetFont(p.heading,13,"")
            b.title:SetText(safe(alias or full))
            b.meta:SetFont(p.font,11,"")
            b.meta:SetText(safe(lvl..(info and info~="" and info or alias and full or r.guild or "")))
            b.meta:SetTextColor(unpack(p.muted))
            b.title:SetTextColor(unpack(r.offline and p.muted or ink(r.class)))
            b.dot:SetVertexColor(unpack((r.offline or r.unknown) and p.muted or {.36,.85,.58,1}))
            b.invite:SetShown(not r.offline and r.name:lower()~=ns.Access.name:lower())
            b.invite.icon:SetVertexColor(unpack(p.muted))
            W.stripe(b,i,self.target==r.name)
        end
    end
end
local function movePeople(d)
    V.offset=math.max(0,math.min(V.limit or 0,V.offset-d*3))
    V:People()
end
local function hint()
    local f=V.window
    local id,target=V.room,V.target
    local can,why,connected=A:Status(id,target)
    local join=network[id] and not connected and not ns.ChatGuard:IsLocked()
    local writable=can and not V.confirm
    f.send.label:SetText(join and L["Join"] or L["Send"])
    local draft=f.input:GetText()
    f.send:SetEnabled((writable and plain(draft) and ns.Trim(draft)~="") or join or false)
    f.emoji:SetEnabled(writable and ns.db.chatEmoji or false)
    local message=V.message or why or L["Enter to send · Click a name to whisper"]
    f.status:SetText(safe(message))
    f.status:SetTextColor(unpack(V.issue and {1,.47,.36,1} or W.theme().muted))
    f.indicator:SetVertexColor(unpack(connected and {.36,.85,.58,1} or W.theme().gold))
    f.input.hint:SetText(string.format(L["Message to %s"],safe(target or tabs[id][2])))
    f.send.join=join
end
local function status(message,error)
    V.message,V.issue=message,error
    if visible() then hint() end
end
local function cancel()
    V.confirm=nil
    if V.window then V.window.clear.label:SetText(L["Clear"]) end
    status()
end
local function send()
    if not visible() or V.loading or V.confirm then return end
    local f=V.window
    -- Destination changes invalidate a draft even if the group event
    -- or the guild roster update has not been dispatched to this frame.
    if not stillValid(V.room) or nativeGuild(V.room) and V.guild~=who() then
        V:Select(V.room,V.target);return
    end
    if f.send.join then
        local ok,reason=A:Join(V.room)
        status(reason,not ok);V.dirty=true;return
    end
    local text=f.input:GetText()
    if not plain(text) or ns.Trim(text)=="" then return end
    local ok,reason,mode=A:Send(V.room,text,V.target)
    if ok then
        f.input:SetText("")
        if mode=="draft" then f.input:ClearFocus() end
        f.search:SetText("");latest()
    end
    status(reason,not ok)
end
local function showCopy()
    local f=V.window
    local out={}
    for _,r in ipairs(feed()) do
        local name=r.name
        if V.room=="whisper" and r.outgoing then name=ns.Access.name.." > "..name end
        out[#out+1]=clock(r.time,true).." "..clock(r.time).."  "..safe(name).."  "..body(r.text,true)
    end
    if #out==0 then return end
    f.export:Show()
    local edit=f.export.edit
    edit:SetText(table.concat(out,"\n"))
    edit:SetHeight(math.max(300,f.export.measure:GetStringHeight()+30))
    f.export.scroll:SetVerticalScroll(0)
    edit:SetFocus();edit:HighlightText()
end
local function copyView(f)
    local x=W.surface("Frame",nil,f);f.export=x;V.controls[x]="card"
    x:SetSize(610,442);pos(x,f,218,148)
    x:SetFrameLevel(f:GetFrameLevel()+20);x:EnableMouse(true)
    label(x,L["Copy history"],16,15,450,16,"text",true)
    button(x,"×",566,10,28,function() x:Hide() end,"close")
    local scroll=box(x,18,52,572,343,"ScrollFrame");x.scroll=scroll
    local e=CreateFrame("EditBox",nil,scroll);x.edit=e
    e:SetAutoFocus(false);e:SetMultiLine(true);e:SetWidth(552)
    e:SetFont(W.theme().font,13,"");V.fonts[e]={13,"text"}
    scroll:SetScrollChild(e)
    local measure=label(x,"",0,0,550,13);measure:SetWordWrap(true);measure:Hide()
    x.measure=measure
    e:SetScript("OnTextChanged",function()
        local text=e:GetText()
        measure:SetText(plain(text) and text or "")
    end)
    e:SetScript("OnEscapePressed",function() x:Hide() end)
    x:SetScript("OnHide",function() e:ClearFocus();e:SetText("");V.dirty=true end)
    wheel(scroll,function(d)
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScrollRange(),scroll:GetVerticalScroll()-d*40)))
    end)
    label(x,L["Click the text and press Ctrl+A, then Ctrl+C to copy. Edits here are temporary."],17,410,580,11,"muted")
    x:Hide()
end

local function closeComposer()
    local f=V.window
    f.input:ClearFocus();f.search:ClearFocus();f.find:ClearFocus()
    f.export:Hide();ns.UI:DismissPopups()
end
local function layout(f)
    local p=W.theme()
    V.palette=p
    local modern=ns.db.style=="modern"
    W.shell(f,nil,modern and 898 or 1100,modern and 642 or 666,"rooms",L["Chat rooms"],ns.db.style)
    f.classic:SetShown(not modern)
    for o,style in pairs(V.fonts) do
        o:SetFont(style[3] and p.heading or p.font,style[1],"")
        o:SetTextColor(unpack(tone(style[2])))
    end
    for b,role in pairs(V.controls) do W.skin(b,role) end
    for _,bar in ipairs(f.rules) do bar:SetColorTexture(unpack(p.border)) end
    f.scroll:SetColorTexture(unpack(p.accent))
    f.emptyIcon:SetVertexColor(unpack(p.muted))
    f.search.panel.icon:SetVertexColor(unpack(p.muted))
    f.find.panel.icon:SetVertexColor(unpack(p.muted))
    for _,t in ipairs(rooms) do
        local b=V.nav[t[1]]
        if modern then W.rail(b,f,1,t[3],t[1]==V.room)
        else W.skin(b,"tab",t[1]==V.room) end
        b:SetSize(184,34);pos(b,f,9,t[4])
        b.label:SetWidth(modern and 115 or 145)
        if not modern then pos(b.label,b,7,10);b.label:SetJustifyH("LEFT") end
        b.count:SetTextColor(unpack(p.accent))
    end
end
local function header(f)
    local id=V.room
    local t=tabs[id]
    local guild=nativeGuild(id) and who()
    local title=id=="all" and ns.db.label or id=="guild" and guild or V.target or t[2]
    f.title:SetText(safe(title))
    local sub=network[id] and (id=="all" and L["Network chat"] or ns.db.label)
        or guild and (id=="guild" and L["Guild chat"] or guild)
        or id=="whisper" and (V.target and L["Private conversation"] or L["Recent whispers"])
        or t[2]
    f.description:SetText(safe(sub))
    f.allWhispers:SetShown(V.target~=nil)
    f.reload:SetShown(id=="guild")
    f.offline:SetShown(nativeGuild(id))
    W.skin(f.offline,"toggle",V.offline)
    f.keep:SetShown(id=="all" and not ns.Access.account.guest)
    W.skin(f.keep,"toggle",I:Keep())
    f.storage:SetShown(id=="all" and not ns.Access.account.guest)
    f.storage:SetText(I:Keep() and L["Up to 200 new messages on this character."] or L["This session only"])
    f.clear:SetEnabled(id~="whisper" or not V.target)
end
function V:Select(id,target)
    if not tabs[id] or not visible() then return end
    if id~="whisper" then target=nil end
    local f=self.window
    self.loading=true
    closeComposer()
    self.room,self.target,self.offset,self.anchor=id,target,0,nil
    if not stillValid(id) or nativeGuild(id) and self.guild~=who() then self.drafts[id]=nil end
    self.guild,self.context=who(),I:Revision(id)
    self.message,self.issue,self.confirm=nil,nil,nil
    f.clear.label:SetText(L["Clear"])
    f.search:SetText("");f.find:SetText("")
    f.input:SetText(self.drafts[draftID()] or "")
    if id=="guild" then I:LoadGuild() end
    self.loading=nil
    layout(f);header(f)
    self:People();self:Messages();hint()
end
function V:Changed(id)
    if not self.loading then
        if not id or self.room==id then self.dirty=true end
        if not id or id=="whisper" and self.room=="whisper" then self.peopleDirty=true end
        self.badgesDirty=true
        if not visible() and ns.UI.window and ns.UI.window:IsVisible() then badges() end
    end
end
local function dropDraft(id)
    V.drafts[id],V.revisions[id]=nil,nil
    if V.room==id and V.window then
        V.window.input:SetText("")
        V.window.export:Hide()
        V.anchor=nil
    end
end
function V:OnEvent(event)
    if event~="GROUP_JOINED" and event~="GROUP_LEFT" and event~="GUILD_ROSTER_UPDATE"
        and event~="PLAYER_GUILD_UPDATE" and event~="GROUP_ROSTER_UPDATE"
        and event~="CHAT_MSG_CHANNEL_NOTICE" and event~="CHANNEL_UI_UPDATE" then return end
    for _,id in ipairs({"guild","officer","party","raid"}) do
        if not stillValid(id) then dropDraft(id) end
    end
    -- Exports and filters belong to an audience even without a draft.
    -- Clear them before drawing any part of the next conversation.
    if visible() and self.context~=I:Revision(self.room) then
        self:Select(self.room,self.target)
        return
    end
    if nativeGuild(self.room) then self.guild=who() end
    self.peopleDirty,self.dirty=true,true
end
function V:Reset()
    if self.window then
        self.window:Hide()
        self.loading=true
        self.window.input:SetText("");self.window.search:SetText("");self.window.find:SetText("")
        for _,b in ipairs(self.lines) do
            b.name=nil;b.body:SetText("");b.author:SetText("");b:Hide()
        end
        for _,b in ipairs(self.people) do b.item=nil;b.invite.pressed=nil;b:Hide() end
        self.loading=nil
    end
    self.room,self.target,self.anchor,self.offset="all",nil,nil,0
    self.drafts,self.revisions,self.lookup,self.offline={},{},{},false
    self.guild,self.context,self.confirm=nil,nil,nil
end
local function update(f,elapsed)
    V.tick=(V.tick or 0)+elapsed
    if V.tick<.12 then return end
    V.cycle=(V.cycle or 0)+V.tick;V.tick=0
    if not ns.Access:Active() then V:Reset();return end
    if V.context~=I:Revision(V.room) then V:Select(V.room,V.target);return end
    if V.palette~=W.theme() then layout(f);V.dirty,V.peopleDirty=true,true end
    if V.cycle>=1 then
        V.cycle=0
        if V.confirm and GetTime()>V.confirm then cancel() end
        local _,_,connected=A:Status(V.room,V.target)
        if not connected and f.export:IsShown() then f.export:Hide() end
        if V.connected~=connected or V.locked~=ns.ChatGuard:IsLocked() then
            V.connected,V.locked=connected,ns.ChatGuard:IsLocked()
            V.peopleDirty,V.dirty=true,true
            if V.locked then closeComposer() end
        end
        if f.send.join and connected then status() end
        hint()
    end
    if V.peopleDirty then V:People() end
    if V.dirty then header(f);V:Messages();hint() end
    if V.badgesDirty then V.badgesDirty=nil;badges() end
end
function V:Create()
    if self.window then return end
    local f=W.surface("Frame","GuildLoomChatWindow",UIParent)
    self.window=f
    f:SetSize(1100,666);f:SetPoint("CENTER");f:SetFrameStrata("HIGH");W.movable(f)
    f:Hide()
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomChatWindow" end
    ns.UI:AddBackButton(f,945)
    f.classic=label(f,"GuildLoom",18,26,168,22,"gold",true)
    f.title=label(f,"",222,31,644,23,"text",true)
    f.indicator=W.icon(f,"online",10,"TOPLEFT",223,-65)
    f.description=label(f,"",240,63,640,12,"muted")
    button(f,"×",1055,32,28,function() f:Hide() end,"close")
    f.rules={fill(f,202,94,1,570,"border"),fill(f,846,94,1,570,"border"),fill(f,222,548,604,1,"border")}
    label(f,L["Network"],20,89,164,12,"gold",true)
    label(f,L["Guild"],20,240,164,12,"gold",true)
    label(f,L["Social"],20,353,164,12,"gold",true)
    for _,t in ipairs(rooms) do
        local id=t[1]
        local b=button(f,t[2],9,t[4],184,function() V:Select(id) end)
        self.nav[id]=b
        b.count=label(b,"",154,10,26,11,"accent",true);b.count:SetJustifyH("RIGHT")
    end
    f.keep=button(f,L["Save history"],13,535,176,function()
        I:SetKeep(not I:Keep());header(f);V:Messages()
    end)
    tip(f.keep,L["Only new network messages are saved locally for this character. Turning this off erases the saved copy."])
    f.storage=label(f,"",20,569,163,11,"muted");f.storage:SetHeight(38);f.storage:SetWordWrap(true)
    f.reload=button(f,L["Refresh"],13,535,176,function() I:LoadGuild();V:People();V:Messages() end)
    f.allWhispers=button(f,L["All whispers"],13,535,176,function() V:Select("whisper") end)
    f.search=edit(f,222,110,394,29,L["Search messages or names"],96,function()
        cancel();V.anchor=nil;V:Messages();hint()
    end,true)
    f.copy=button(f,L["Copy history"],625,111,118,showCopy)
    f.clear=button(f,L["Clear"],750,111,76,function()
        if not V.confirm or V.confirm<GetTime() then
            V.confirm=GetTime()+6;f.clear.label:SetText(L["Confirm"])
            status(L["Clear this channel’s local history? Click again to confirm."],true)
        else
            f.export:Hide();I:Clear(V.room);cancel();latest()
        end
    end)
    f.feed=box(f,222,156,604,378)
    wheel(f.feed,scroll)
    f.emptyIcon=W.icon(f.feed,"rooms",32,"TOP",0,-131)
    f.empty=label(f.feed,"",47,179,510,14,"muted");f.empty:SetJustifyH("CENTER")
    f.scroll=fill(f.feed,601,0,3,36,"accent")
    f.progress=label(f,"",222,562,275,11,"muted")
    f.newest=button(f,L["Latest"],514,555,236,function() f.search:SetText("");latest() end)
    f.up=button(f,"",761,555,29,function() scroll(1) end)
    f.down=button(f,"",797,555,29,function() scroll(-1) end)
    W.icon(f.up,"up",17,"CENTER",0,0);W.icon(f.down,"down",17,"CENTER",0,0)
    f.input=edit(f,222,589,461,39,"",255,function(text)
        V.revisions[V.room]=text~="" and I:Revision(V.room) or nil
        V.drafts[draftID()]=text~="" and text or nil;cancel()
    end)
    f.input:SetScript("OnEnterPressed",send)
    f.emoji=button(f,ns.Emoji.entries[1].icon:gsub(":0:0:",":21:21:",1),690,589,39,function(b)
        local key=draftID()
        ns.Emoji:Toggle(b,function(code)
            if not visible() or key~=draftID() then return end
            local e=f.input
            local text=e:GetText()
            if not plain(text) then return end
            if #text+#code>255 then status(L["There is not enough room in this chat draft."],true);return end
            e:SetFocus()
            if e.Insert then e:Insert(code) else e:SetText(text..code) end
        end)
    end)
    f.emoji:SetHeight(39)
    f.send=button(f,L["Send"],736,589,90,send,"primary")
    f.send:SetHeight(39)
    f.status=label(f,"",222,636,606,11,"muted")
    f.count=label(f,"",864,118,212,14,"text",true)
    f.find=edit(f,864,150,216,29,L["Find a player"],80,function() V.offset=0;V:People() end,true)
    f.roster=box(f,864,190,216,410)
    for i=1,10 do self.people[i]=personRow(f.roster,i);wheel(self.people[i],movePeople) end
    wheel(f.roster,movePeople)
    f.noPeople=label(f.roster,L["No players to show."],8,145,192,12,"muted");f.noPeople:SetJustifyH("CENTER")
    f.peopleUp=button(f,"",864,602,29,function() movePeople(1) end)
    f.peopleDown=button(f,"",1050,602,29,function() movePeople(-1) end)
    W.icon(f.peopleUp,"up",17,"CENTER",0,0);W.icon(f.peopleDown,"down",17,"CENTER",0,0)
    f.peopleCount=label(f,"",899,609,145,11,"muted");f.peopleCount:SetJustifyH("CENTER")
    f.offline=button(f,L["Show offline"],864,632,215,function()
        V.offline=not V.offline;V.offset=0;header(f);V:People()
    end)
    copyView(f)
    f:SetScript("OnShow",function() V:Select(V.room,V.target) end)
    f:SetScript("OnHide",closeComposer)
    f:SetScript("OnUpdate",update)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",function() W.fit(f) end)
end
function V:Open(id,target)
    if not ns.Access:Active() then return end
    self:Create()
    id=id or self.room
    if not tabs[id] then return end
    if self.window:IsShown() then self:Select(id,target);return end
    self.room,self.target=id,target
    ns.UI:Present(self.window)
end
function V:Toggle()
    if visible() then self.window:Hide() else self:Open() end
end
