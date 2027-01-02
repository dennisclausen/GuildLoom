-- Exercise the reader through production buttons and Blizzard event dispatch.
local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local function scenario(locale,style)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local other="Aria West"
    local c=login("Mira North","Moonwatch",nil,{"Mira North",other},true,locale,"Horde",nil,{region=3,pvp=true})
    local ns,e,click=c.ns,c.e,c.click
    local V,I=ns.ChatUI,ns.ChatInbox
    local calls,invites={},{}
    e.C_PartyInfo={InviteUnit=function(name) invites[#invites+1]=name end}
    e.C_ChatInfo.SendChatMessage=function(text,kind,_,recipient)
        calls[#calls+1]={text=text,kind=kind,to=recipient}
    end
    c.ns.AccessUI:Close()
    assert(ns.Access:Create("Northern Lights",{c.guild},ns.Crypto.SHA256("offline chat reader")))
    ns.db.style,ns.db.theme=style,"obsidian"
    world:Advance(5)
    check(not V.window,"reader is lazy")
    c:event("CHAT_MSG_GUILD","Good morning",other)
    c:event("CHAT_MSG_WHISPER","Are you free?",other)
    check(I:Unread("guild")==1 and I:Unread("whisper")==1,"collect without viewing")
    e.SlashCmdList.GUILDLOOM("chat")
    local f=V.window
    local function step() f.scripts.OnUpdate(f,1.1) end
    local function enter(text)
        f.input:SetText(text)
        f.input.scripts.OnEnterPressed(f.input)
    end
    check(f and f:IsVisible() and V.room=="all","slash opens network reader")
    check(V.nav.guild.count:GetText()=="1" and V.nav.whisper.count:GetText()=="1","separate badges")
    check(not I:Keep() and f.keep:IsVisible(),"saving disabled initially")
    click(f.keep);check(I:Keep(),"explicit opt-in")
    f.input:SetText("My network draft")
    click(V.nav.guild)
    check(f.title:GetText()==c.guild and f.input:GetText()=="" and I:Unread("guild")==0
        and I:Unread("whisper")==1,"individual draft and read state")
    check(f.send:IsEnabled()==false and #calls==0,"opening has no chat side effect")
    local secret={}
    e.issecretvalue=function(x) return x==secret end
    f.input.GetText=function() return secret end
    f.search.GetText=f.input.GetText
    c:event("CHAT_MSG_GUILD","Hidden while filtering",other)
    step()
    check(not f.send:IsEnabled() and V.last==0 and I:Unread("guild")==1,"restricted edit values cannot trigger sending or mark a room read")
    f.input.GetText=nil;f.search.GetText=nil;f.search:SetText("")
    enter("Guild only")
    check(#calls==1 and calls[1].kind=="GUILD" and f.input:GetText()=="","Enter sends once to the current native room")
    check(#I:Rows("guild")==2,"no invented echo")
    f.input:SetText("Private draft")
    click(V.nav.all)
    check(f.input:GetText()=="My network draft","network draft restored independently")
    click(f.send)
    check(#calls==2 and calls[2].kind=="CHANNEL" and tostring(calls[2].to)=="7","network channel resolved on demand")
    for n=1,36 do assert(I:Push("all",other,"Message "..n,false,e.GetServerTime()+n*111)) end
    step()
    check(V.last==36 and V.first>1 and f.up:IsEnabled(),"viewport scrolls to latest")
    click(f.up)
    local anchor=V.anchor
    check(anchor and V.last<36 and not f.empty:IsVisible(),"scroll to history")
    assert(I:Push("all",other,"New arrival"))
    step()
    check(V.anchor==anchor and I:Unread("all")==1 and f.newest:IsVisible(),"new messages do not move a reader in history")
    click(f.newest)
    check(V.last==37 and I:Unread("all")==0,"jump to new messages")
    f.search:SetText("Arrival")
    check(V.last==1 and V.lines[1].body:GetText()=="New arrival","search rendered messages")
    click(f.copy)
    check(f.export:IsVisible() and f.export.edit:GetText():find("New arrival",1,true)
        and not f.export.edit:GetText():find("Message 35",1,true),"copy contains just matching rows")
    f.export.edit.scripts.OnEscapePressed()
    check(f.export.edit:GetText()=="" and not f.export:IsVisible(),"copy clears on dismissal")
    f.search:SetText("Not found")
    check(f.empty:IsShown() and not f.copy:IsEnabled(),"no search matches")
    f.search:SetText("")
    I:Push("all",other,"|cff00ff00|Hitem:123:0:0|h[Blue item]|h|r :heart:")
    step()
    check(V.lines[1].body:GetText():find("|Hitem:123",1,true) and V.lines[1].body:GetText():find("|T",1,true),"item link and rendered emoji")
    I:Push("all",other,"|Haddon:wrong|h[unsafe]|h")
    step()
    check(not V.lines[1].body:GetText():find("|Haddon",1,true),"untrusted link actions discarded")
    click(f.clear)
    check(#I:Rows("all")==39,"clear requires confirmation")
    click(f.clear)
    check(#I:Rows("all")==0 and #I:Rows("guild")==2,"clear is room-local")
    click(V.nav.guild)
    check(f.input:GetText()=="Private draft","guild draft preserved")
    f.find:SetText("Aria")
    check(V.people[1].item.name==other and V.people[1].invite:IsVisible(),"guild list search uses native characters")
    local invite=V.people[1].invite
    invite.scripts.OnMouseDown(invite)
    local current=V.people[1].item
    V.people[1].item={name="Someone Else"}
    click(invite)
    V.people[1].item=current
    check(#invites==1 and invites[1]==other and #calls==2 and f.input:GetText()=="Private draft","one click invites directly and leaves draft alone")
    click(V.people[1])
    check(V.room=="whisper" and V.target==other and I:Unread("whisper")==0,"select exact whisper partner")
    f.input:SetText("First whisper")
    c:event("CHAT_MSG_WHISPER","Private question","Zara East")
    step()
    check(V.last==1 and I:Unread("whisper")==1,"different conversation stays unread")
    V:Select("whisper","Zara East")
    check(f.input:GetText()=="","no other recipient draft")
    V:Select("whisper",other)
    click(f.send)
    check(#calls==3 and calls[3].kind=="WHISPER" and calls[3].to==other and calls[3].text=="First whisper","explicit recipient")
    click(V.nav.guild)
    e.C_ChatInfo.SendChatMessage=function() return false end
    enter("Keep on failure")
    check(f.input:GetText()=="Keep on failure" and V.issue,"failed sends retain the draft")
    c.guild="Wild Hearth"
    c:event("PLAYER_GUILD_UPDATE","player");step()
    check(f.input:GetText()=="" and V.last==0 and f.title:GetText()==c.guild,"guild change clears stale data")
    click(V.nav.officer)
    c:event("CHAT_MSG_OFFICER","Restricted text",other)
    step();click(f.copy)
    check(f.export:IsVisible() and f.export.edit:GetText():find("Restricted text",1,true),"officer copy opened with no draft")
    c:event("CHAT_MSG_OFFICER","New while copying",other)
    step()
    check(I:Unread("officer")==1,"covered messages stay unread while copying")
    f.export:Hide();step()
    check(I:Unread("officer")==0,"returning to the latest messages updates read state")
    click(f.copy)
    c.guild="Moonwatch";c:event("PLAYER_GUILD_UPDATE","player")
    check(not f.export:IsShown() and f.export.edit:GetText()=="" and V.last==0,"guild switch immediately scrubs the copy even without a draft")
    e.IsInGroup=function() return true end
    c:event("GROUP_JOINED")
    click(V.nav.party);f.input:SetText("Party draft")
    c:event("GROUP_ROSTER_UPDATE")
    check(f.input:GetText()=="Party draft","normal group update preserves input")
    e.IsInGroup=function() return false end
    c:event("GROUP_ROSTER_UPDATE")
    check(f.input:GetText()=="","lost group-left signal still clears draft")
    e.IsInGroup=function() return true end
    c:event("GROUP_JOINED")
    c:event("CHAT_MSG_PARTY","Only for this party",other)
    step();click(f.copy)
    c:event("GROUP_LEFT")
    check(not f.export:IsShown() and f.export.edit:GetText()=="" and V.last==0,"leaving a group closes an open history copy")
    e.GuildLoom_ToggleReader()
    check(not f:IsShown(),"binding closes reader")
    e.SlashCmdList.GUILDLOOM("gilde")
    check(V.room=="guild" and f:IsVisible(),"direct guild shortcut")
    ns.UI:Toggle()
    click(ns.UI.window.chat)
    check(f:IsVisible() and not ns.UI.window:IsVisible(),"roster opens chat")
    click(f.loomBack)
    check(ns.UI.window:IsVisible() and not f:IsVisible(),"back returns to roster")
    ns.SuiteUI:Toggle("office");click(ns.SuiteUI.window.tabs.rooms)
    check(f:IsVisible() and not ns.SuiteUI.window:IsVisible(),"hub links to reader")
    f.input:SetText("Old network")
    assert(ns.Access:Leave())
    check(not f:IsShown() and not next(V.drafts) and f.input:GetText()=="" and I:TotalUnread()==0,"leave scrubs local reader")
end
scenario("enUS","modern")
scenario("deDE","classic")
print("Chat reader UI: "..checks.." checks passed (offline)")
