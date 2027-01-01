-- Reproduce the channelList length check and the numbered link on build 71619.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local unpack=unpack or table.unpack
local function pack(...) return {n=select("#",...),...} end
local function visible(s) return (s:gsub("|T.-|t ",""):gsub("|cff%x%x%x%x%x%x",""):gsub("|r","")) end
local function editor(e,key)
    local header={}
    function header:GetWidth() return self.width end
    function header:SetWidth(w) self.width=w end
    function header:SetText(s) self.text=s;self.width=#visible(s)*6+14 end
    local suffix={IsShown=function(self) return self.shown end,
        Hide=function(self) self.shown=false end,GetWidth=function() return 10 end}
    e[key.."Header"],e[key.."HeaderSuffix"]=header,suffix
    local box={kind="CHANNEL",target=7,width=480,text="Testing",cursor=3,header=header,suffix=suffix}
    function box:GetName() return key end
    function box:GetChatType() return self.kind end
    function box:GetChannelTarget() return self.target end
    function box:GetWidth() return self.width end
    function box:GetTextInsets() return unpack(self.insets) end
    function box:SetTextInsets(...) self.insets={...} end
    function box:SetTextColor(...) self.rgb={...} end
    function box:UpdateHeader()
        header.text=self.kind=="CHANNEL" and "Native channel" or self.kind
        header.width=190;suffix.shown=true
        self:SetTextInsets(227,13,1,2) -- 15 pixels padding, 12 language, 190 header, 10 suffix
    end
    return box
end
local function client(locale)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",nil,nil,true,locale,"Horde",nil,{region=3,pvp=true})
    local ns,e=c.ns,c.e
    local filters,registrations,hookCount,callbacks={},0,0,0
    local function register(event,fn)
        filters[event]=filters[event] or {}
        table.insert(filters[event],fn)
        registrations=registrations+1
    end
    if locale=="deDE" then e.ChatFrame_AddMessageEventFilter=register
    else e.ChatFrameUtil.AddMessageEventFilter=register end
    local function dispatch(event,args)
        for _,fn in ipairs(filters[event] or {}) do
            local function apply(discard,...)
                if discard then return true end
                if (...) then args=pack(...) end
            end
            if apply(fn(e.DEFAULT_CHAT_FRAME,event,unpack(args,1,args.n))) then return end
        end
        return args
    end
    local box=editor(e,"MainEdit")
    e.ChatFrameUtil.GetActiveWindow=function() return box end
    e.DEFAULT_CHAT_FRAME.editBox=box;e.ChatFrame1=e.DEFAULT_CHAT_FRAME
    e.hooksecurefunc=function(b,key,cb)
        hookCount=hookCount+1
        local old=b[key]
        b[key]=function(...) old(...);cb(...) end
    end
    local onShow
    e.EventRegistry={RegisterCallback=function(_,name,fn,owner)
        if name=="EditMode.Enter" or name=="EditMode.Exit" then
            assert(owner==ns.UI.hud)
            return
        end
        assert(name=="ChatFrame.OnEditBoxShow")
        onShow=function(b) fn(owner,b) end
        callbacks=callbacks+1
    end}
    local S,G=ns.ChatStyle,ns.ChatGuard
    ns.Emoji:Start(); S:Start(); S:Start(); c:event("UPDATE_CHAT_WINDOWS")
    check(registrations==6 and hookCount==1 and callbacks==1,"idempotent hooks and filters")
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline style fixture")))
    local channel=c.channel
    local ids={[channel]=7,[G:Channel("group")]=9,[G:Channel("trade")]=10,General=2}
    for _,room in ipairs({"group","trade"}) do
        G.rooms[room]={name=G:Channel(room),knownOwner=true}
    end
    e.GetChannelName=function(v)
        if type(v)=="number" then
            for key,id in pairs(ids) do if v==id then return id,key end end
        end
        return ids[v] or 0,v
    end
    local function args(text,name,author)
        name=name or channel
        local id=ids[name]
        return pack(text,author or c.full,"",id..". "..name,"","",0,id,name,0,52,"Player-1",nil,false,nil)
    end
    local function receive(a) return dispatch("CHAT_MSG_CHANNEL",a) end
    local de=locale=="deDE"
    check(S:LevelText(1)=="|cff999999(1)|r " and visible(S:LevelText(59))=="(59) ",
        "level text and spacing match the preview for leveling players")
    check(S:LevelText(60)=="" and S:LevelText(61)=="" and S:LevelText(nil)=="" and S:LevelText(0)==""
        and S:LevelText(1.5)=="" and S:LevelText("19")=="","no max, invalid or unknown level in chat")
    e.GetMaxLevelForPlayerExpansion=function() return 40 end
    check(S:LevelText(40)=="" and S:LevelText(39)~="","honor a lower client cap")
    e.GetMaxLevelForPlayerExpansion=function() return 90 end
    check(S:LevelText(60)=="","a retail expansion cannot raise the Forever cap")
    e.GetMaxLevelForPlayerExpansion=function() error("unavailable") end
    check(S:LevelText(5)~="","unavailable expansion API keeps the Forever fallback")
    e.GetMaxLevelForPlayerExpansion=nil
    check(ns.db.compactChat and ns.db.chatLabel=="" and S:Label("all")=="G‘schichten","automatic preset")
    check(S:Label("all","","Our Network")=="Our Network" and S:Label("all","","A very long network name")==
        (de and "Bund" or "Loom"),"short names and localized fallback")
    local native=args("100% |cff0070dd|Hitem:1|h[Blue item]|h|r")
    local result=receive(native)
    check(result.n==native.n and visible(result[4])=="7. G‘schichten" and #result[4]>#channel,"clickable compact link")
    for i=1,native.n do
        if i~=4 then check(result[i]==native[i],"preserve event argument "..i) end
    end
    check(result[4]:find("|cff40ff40",1,true),"default guild green without chat color settings")
    check(receive(args("Hi :smile:"))[1]:find("|T",1,true),"emoji and labels coexist")
    ns.db.chatEmoji=false
    check(receive(args("Hi :smile:"))[1]=="Hi :smile:" and visible(receive(native)[4])=="7. G‘schichten","independent emoji option")
    for _,id in ipairs({"group","trade"}) do
        local name=G:Channel(id)
        local expected=id=="group" and (de and "Suche" or "LFG") or (de and "Handel" or "Trade")
        local output=receive(args("Hello",name))
        check(visible(output[4])==ids[name]..". G‘schichten · "..expected and #output[4]>#name,
            "localized "..id.." label with original channel number")
    end
    local notice="CHAT_MSG_CHANNEL_NOTICE_USER"
    check(not dispatch(notice,args("PASSWORD_CHANGED")),"quiet acknowledgement of own automatic setup")
    check(dispatch(notice,args("PASSWORD_CHANGED",channel,"Other Player"))~=nil,"show another player's change")
    check(dispatch(notice,args("PASSWORD_CHANGED","General"))~=nil,"show unrelated password notice")
    local pending=G.rooms.all
    pending.secured=nil
    check(receive(native)==native and visible(dispatch("CHAT_MSG_CHANNEL_NOTICE",args("YOU_CHANGED"))[4])=="7. G‘schichten",
        "early join notice can use the label without labeling unconfirmed messages")
    pending.secured=true
    check(receive(args("PASSWORD_CHANGED"))[1]=="PASSWORD_CHANGED","ordinary messages cannot be filtered as notices")
    for _,kind in ipairs({"WRONG_PASSWORD","KICKED","YOU_LEFT","NOT_OWNER","YOU_CHANGED","THROTTLED"}) do
        local line=dispatch("CHAT_MSG_CHANNEL_NOTICE",args(kind))
        check(line and line[1]==kind and line[9]==channel and visible(line[4])=="7. G‘schichten","keep "..kind)
    end
    world.time=world.time+6
    check(dispatch(notice,args("PASSWORD_CHANGED"))~=nil,"later manual change remains visible")
    check(receive(args("Hello","General"))[4]=="2. General","other channel unchanged")
    local unrelated=args("Hello","General");unrelated[8]=7
    check(receive(unrelated)==unrelated,"reused channel number cannot claim another name")
    local secret={}
    e.issecretvalue=function(x) return x==secret end
    check(S:LevelText(secret)=="","a restricted level is never formatted")
    do
        local name,main="Mira North","Mira South"
        local colored="|cff3fc7ebMira North|r"
        check(not ns.db.displayNameOnly and S:SenderLabel(name,"Hansi",main,colored,false,"MAGE")=="Hansi · "..colored,
            "default preserves the clickable name and its color")
        check(S:SenderLabel(name,nil,main,colored,true)=="Mira South · "..colored
            and S:SenderLabel(name,"",name,colored,true)==colored,"only an explicit nickname can replace a character")
        check(S:SenderLabel(name,"Hansi",main,colored,true)=="|cff3fc7ebHansi|r"
            and S:SenderLabel(name,"Hansi",main,"|cnMAGE_BLUE:Mira North|r",true)=="|cnMAGE_BLUE:Hansi|r",
            "native hex and named colors survive a missing roster entry")
        check(S:SenderLabel(name,"Hansi",main,name,true)=="|cffffffffHansi|r","readable fallback with no class or color")
        check(S:SenderLabel(name,"bad|r",main,name,true)==name and S:SenderLabel(name,secret,main,name,true)==name,
            "unsafe or restricted names never replace a player")
        e.RAID_CLASS_COLORS={MAGE={r=.25,g=.5,b=1},WARRIOR={r=secret,g=.5,b=1}}
        check(S:SenderLabel(name,"Hansi",main,name,true,"MAGE")=="|cff4080ffHansi|r",
            "plain preview gets the speaker's class color")
        check(S:SenderLabel(name,"Hansi",main,colored,true,secret)=="|cff3fc7ebHansi|r"
            and S:SenderLabel(name,"Hansi",main,colored,true,"WARRIOR")=="|cff3fc7ebHansi|r",
            "restricted class and color components never reach formatting")
        local who=ns.Access.name
        local lvl,class=ns.Model:ChatLevel(who)
        check(lvl==42 and class=="MAGE","local level and class come from the speaking character")
        local unitClass=e.UnitClass
        e.UnitClass=function() return "Restricted",secret end
        lvl,class=ns.Model:ChatLevel(who)
        check(lvl==42 and class==nil and ns.Model:ChatLevel(secret)==nil,"restricted player data is ignored independently")
        e.UnitClass=unitClass
    end
    for _,k in ipairs({1,2,4,8,9}) do
        local a=args("Safe");a[k]=secret
        check(receive(a)==a,"secret stays untouched at "..k)
    end
    box:UpdateHeader()
    check(visible(box.header.text)=="[G‘schichten] " and not box.suffix.shown and box.header.text:find("GuildLoom:14",1,true),
        "header replaces the native truncation suffix with a crest and label")
    check(box.insets[1]==27+box.header.width and box.insets[2]==13 and box.insets[3]==1 and box.insets[4]==2,
        "caret tracks the new width while language and vertical offsets survive")
    for i=1,3 do box:UpdateHeader() end
    check(box.insets[1]==27+box.header.width and box.target==7 and box.text=="Testing" and box.cursor==3,"no drift or draft changes")
    box.width=130;box:UpdateHeader()
    check(visible(box.header.text)=="["..(de and "Bund" or "Loom").."] ","short fallback on narrow editors")
    box.width=480
    for _,kind in ipairs({"GUILD","WHISPER","OFFICER","SAY"}) do
        box.kind=kind;box:UpdateHeader()
        check(box.header.text==kind and box.insets[1]==227,"native "..kind.." header")
    end
    box.kind="CHANNEL";box.target=2;box:UpdateHeader()
    check(box.header.text=="Native channel","native header on another channel")
    box.target=7
    local late=editor(e,"NewChatTabEditBox")
    onShow(late);onShow(late);late:UpdateHeader()
    check(hookCount==2 and visible(late.header.text)=="[G‘schichten] ","late edit box watched once")
    e.ChatTypeInfo={GUILD={r=.8,g=.6,b=.4}}
    local changed=ns.Copy(ns.db);changed.style="classic";changed.chatLabel="  GF  "
    local ok,reconnected=ns:ApplyConfig(changed)
    check(ok and not reconnected and ns.db.chatLabel=="GF" and c.joins==1,"label is local")
    check(visible(box.header.text)=="[GF] " and box.header.text:find("|cff"..S:Color("all"),1,true),"refresh active editor on settings change")
    local short=receive(native)
    check(visible(short[4])=="7. GF" and #short[4]>#channel and short[4]:find("cc9966",1,true),"short Classic label follows guild RGB")
    check(box.rgb[1]==.8 and box.rgb[2]==.6 and box.rgb[3]==.4,"draft uses the same guild color")
    for _,bad in ipairs({"A|r","[Fake]","%s","12:34","Line\nBreak",string.rep("A",17)}) do
        changed.chatLabel=bad
        check(not ns:ApplyConfig(changed) and ns.db.chatLabel=="GF","reject unsafe or oversized labels")
    end
    check(ns:ChatLabel(string.rep("Ü",16)) and not ns:ChatLabel(string.rep("Ü",17)),"multibyte character limit")
    changed.chatLabel="GF";changed.compactChat=false
    check(ns:ApplyConfig(changed) and receive(native)==native and box.header.text=="Native channel","disable styling and restore the active header")
    changed.compactChat=true;assert(ns:ApplyConfig(changed))
    e.C_ChatInfo.InChatMessagingLockdown=function() return true end
    box:UpdateHeader()
    check(receive(native)==native and box.header.text=="Native channel","chat restrictions respected")
    e.C_ChatInfo.InChatMessagingLockdown=function() return false end
    local ui=ns.UI
    ui:OpenSettings()
    local panel=ui.settings
    local field=panel.fields.chatLabel
    local function typeLabel(value)
        field:SetText(value)
        field.scripts.OnTextChanged(field,true)
    end
    local before=c.joins
    local preferences=ns.Access.account.preferences
    panel.fields.scale:SetText("unfinished")
    typeLabel("  Gärten  ")
    check(ns.db.chatLabel=="Gärten" and e.GuildLoomDB.chatLabel=="Gärten" and preferences.chatLabel=="Gärten",
        "typing updates the live label and membership without Save")
    check(visible(box.header.text)=="[Gärten] " and visible(receive(native)[4])=="7. Gärten"
        and box.target==7 and box.text=="Testing" and box.cursor==3,"refresh the header and next line without changing the route or draft")
    check(panel.fields.scale:GetText()=="unfinished" and ns.db.scale==1 and c.joins==before,
        "an unrelated invalid draft does not block the label or trigger a reconnect")
    local hint=panel.chatHint:GetText()
    typeLabel("[Fake]")
    check(panel.chatHint:GetText()~=hint and ns.db.chatLabel=="Gärten" and preferences.chatLabel=="Gärten"
        and visible(panel.chatPreview:GetText()):find("Gärten",1,true),"invalid input leaves the last valid label in the preview and chat")
    field:SetFocus()
    typeLabel("Team")
    field.scripts.OnEnterPressed(field)
    ui.settingsFallback:Hide()
    ui:OpenSettings()
    check(field:GetText()=="Team" and panel.chatHint:GetText()==hint,"Enter and reopen keep the label and clear warnings")
    local network=panel.labelNetwork
    panel.labelNetwork="previous-network"
    typeLabel("Wrong")
    check(ns.db.chatLabel=="Team" and preferences.chatLabel=="Team","stale panels cannot change another membership")
    panel.labelNetwork=network
    typeLabel("GF")
    ui.settingsFallback:Hide()
    check(ns.db.chatLabel=="GF" and c.joins==before,"no Enter or Save required")
    local invitation=assert(ns.Access:Invite("member"))
    local account=c:logout()
    local alt=login("Mira South",nil,account,nil,true,locale,"Horde",nil,{region=3,pvp=true})
    check(alt.ns.Access:Active() and alt.ns.ChatStyle:Label("all")=="GF","label restored on a guildless alt")
    alt.ns.UI:OpenSettings()
    local other=alt.ns.UI.settings.fields.chatLabel
    check(other:GetText()=="GF","the edit box itself restores the label on an alt")
    other:SetText("")
    other.scripts.OnTextChanged(other,true)
    local reloaded=login("Mira South",nil,alt:logout(),nil,true,locale,"Horde",nil,{region=3,pvp=true})
    check(reloaded.ns.db.chatLabel=="" and reloaded.ns.Access.account.preferences.chatLabel==""
        and reloaded.ns.ChatStyle:Label("all")=="G‘schichten","clearing before reload restores automatic mode")
    local guest=login("Lina Oak","stories",nil,nil,true,locale,"Horde",nil,{region=3,pvp=true})
    assert(guest.ns.Access:Join(invitation))
    check(guest.ns.ChatStyle:Label("all")=="G‘schichten","personal alias is not sent in an invitation")
    ns.Access:Leave()
    check(receive(native)==native and box.header.text=="Native channel","leave stops styling")
end
client("enUS")
client("deDE")
print("Chat style: "..checks.." checks passed")
