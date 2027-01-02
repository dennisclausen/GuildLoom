-- Callback tests with real domain modules; native rendering is not simulated.
local checks=0
local unpack=unpack or table.unpack
local function check(v,label) checks=checks+1;assert(v,label) end
local keys={"CreateFrame","UIParent","UISpecialFrames","GuildLoomDB","GuildLoomAccess","GuildLoomData","GetTime","GetServerTime","GetNormalizedRealmName","UnitFullName","UnitName","UnitFactionGroup","GetGuildInfo","CanGuildInvite","C_GuildInfo","C_PartyInfo","IsInGroup","UnitIsGroupLeader","UnitIsGroupAssistant","InCombatLockdown","issecretvalue","C_Map","WorldMapFrame","ChatFrameUtil","C_ChatInfo","GetChannelName","JoinPermanentChannel","DEFAULT_CHAT_FRAME","GetRealZoneText","GetZoneText"}
local saved={};for _,k in ipairs(keys) do saved[k]=_G[k] end
local objects,M={},{}
local function object(kind,parent)
    local o=setmetatable({kind=kind,parent=parent,scripts={},shown=true,enabled=true,scale=1,width=0,height=0,value=0},{__index=M});objects[#objects+1]=o;return o
end
for _,name in ipairs({"SetJustifyH","SetWordWrap","SetFrameStrata","SetMovable","SetClampedToScreen","EnableMouse","RegisterForDrag","StartMoving","StopMovingOrSizing","SetAllPoints","EnableMouseWheel","SetOrientation","SetValueStep","SetObeyStepOnDrag","SetAutoFocus","SetMaxLetters","SetMultiLine","Raise"}) do M[name]=function() end end
function M:SetFont(path,size,flags)
    assert(type(path)=="string" and size>0)
    if self.kind=="EditBox" then assert(type(flags)=="string","EditBox:SetFont requires flags") end
    self.font,self.fontSize=path,size
    return true
end
function M:SetText(v) self.text=tostring(v or "");if self.kind=="EditBox" and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end end
function M:GetText() return self.text or "" end
function M:SetTextColor(...) self.color={...} end
function M:SetWidth(v) self.width=v end
function M:SetHeight(v) self.height=v end
function M:SetSize(w,h) self.width,self.height=w,h end
function M:GetWidth() return self.width end
function M:GetHeight() return self.height end
function M:SetPoint(p,a,b,c,d) self.point=type(a)=="number" and {p,self.parent,p,a,b} or {p,a,b,c,d} end
function M:ClearAllPoints() self.point=nil end
function M:SetBackdrop(v) self.backdrop=v end
function M:SetBackdropColor(...) self.bg={...} end
function M:SetBackdropBorderColor(...) self.border={...} end
function M:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function M:SetScale(v) self.scale=v end
function M:SetScript(k,v) self.scripts[k]=v end
function M:RegisterEvent(k) self.events=self.events or {};self.events[k]=true end
function M:SetShown(v) if v then self:Show() else self:Hide() end end
function M:Show() local changed=not self.shown;self.shown=true;if changed and self.scripts.OnShow then self.scripts.OnShow(self) end end
function M:Hide() local changed=self.shown;self.shown=false;if changed and self.scripts.OnHide then self.scripts.OnHide(self) end end
function M:IsShown() return self.shown end
function M:SetEnabled(v) self.enabled=v==true end
function M:IsEnabled() return self.enabled end
function M:SetMinMaxValues(a,b) self.minimum,self.maximum=a,b end
function M:SetValue(v) local changed=self.value~=v;self.value=v;if changed and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end end
function M:SetThumbTexture() self.thumb=object("Texture",self) end
function M:GetThumbTexture() return self.thumb end
function M:SetColorTexture(...) self.color={...} end
function M:SetVertexColor(...) self.color={...} end
function M:SetScrollChild(child) self.scrollChild=child end
function M:GetVerticalScrollRange() return math.max(0,(self.scrollChild and self.scrollChild.height or 0)-self.height) end
function M:SetVerticalScroll(v) self.vertical=math.max(0,v) end
function M:GetVerticalScroll() return self.vertical or 0 end
function M:SetFocus() self.focused=true end
function M:ClearFocus() self.focused=false end
function M:HighlightText() self.highlighted=true end
function M:CreateFontString() return object("FontString",self) end
function M:CreateTexture() return object("Texture",self) end
function M:GetStringHeight() assert(self.kind=="FontString");local _,n=(self.text or ""):gsub("\n","");return math.max(n+1,math.ceil(#(self.text or "")/42))*14 end
UIParent=object("Frame");UIParent:SetSize(800,600)
CreateFrame=function(kind,_,parent) return object(kind,parent) end
UISpecialFrames={};GuildLoomDB=dofile("tests/network-fixture.lua")();GuildLoomData=nil
local clock,rank,inviteAllowed=1760000000,0,true
GetTime=function() return clock end;GetServerTime=GetTime
GetNormalizedRealmName=function() return "ForeverPvP" end
UnitFullName=function() return "Test Captain","ForeverPvP" end;UnitName=UnitFullName
UnitFactionGroup=function() return "Horde" end
GetGuildInfo=function() return "stories","Guild Master",rank end
CanGuildInvite=function() return inviteAllowed end
InCombatLockdown=function() return false end;issecretvalue=function() return false end
local invited,chatOpened,mapOpened,partyInvited=nil,nil,nil,nil
C_PartyInfo={InviteUnit=function(name) partyInvited=name end};IsInGroup=function() return false end
C_GuildInfo={Invite=function(name) invited=name end}
C_Map={GetBestMapForUnit=function() return 12 end,GetMapInfo=function(id) return {name="Orgrimmar",mapID=id,parentMapID=0} end,
    GetMapChildrenInfo=function() return {{name="Orgrimmar",mapID=12}} end}
WorldMapFrame={SetMapID=function(_,id) mapOpened=id end,Show=function() end,IsShown=function() return false end}
GetRealZoneText=function() return "Orgrimmar" end;GetZoneText=GetRealZoneText
GetChannelName=function(name) return 7,name end;JoinPermanentChannel=function() return true end
DEFAULT_CHAT_FRAME={GetID=function() return 1 end,AddChannel=function() end,SetChannelEnabled=function() end,AddMessage=function() end}
ChatFrameUtil={OpenChat=function(text) chatOpened=text end}
C_ChatInfo={InChatMessagingLockdown=function() return false end}
local ns={};local function load(name) assert(loadfile("GuildLoom/"..name..".lua"))("GuildLoom",ns) end
load("Locale"); load("Core");load("Model");assert(ns:Initialize())
local peer=dofile("tests/access-fixture.lua")(ns,{role="admin"})
load("Features");load("Community");assert(ns.Features:Start())
ns.Transport={OpenChat=function(_,text) chatOpened=text;return true end,Status=function() return "Verbunden" end}
load("Activities");load("UI");load("SuiteUI");load("EventPicker")
ns.Services={Status=function() return "2 Gilden · Datenaustausch aktiv" end,Publish=function() end}
local F,A,S=ns.Features,ns.Activities,ns.SuiteUI
S:Create()
check(not S.window:IsShown() and S.window:GetWidth()==900,"suite is lazy hidden workspace")
do
    local old,count=S.GetItems,0
    S.GetItems=function(...) count=count+1;return old(...) end
    ns:Changed()
    check(count==0,"a background refresh does no list work for a closed hub")
    S.GetItems=old
end
check(S.window.scale<1 and S.window:GetWidth()*S.window.scale<=UIParent:GetWidth()-24 and S.window:GetHeight()*S.window.scale<=UIParent:GetHeight()-24,"workspace fits small display")
check(S.window.bg[1]==ns.UI.Widgets.theme().bg[1] and S.window.border[1]==ns.UI.Widgets.theme().border[1],"hub uses the shared palette")
local tabCount=0;for _ in pairs(S.window.tabs) do tabCount=tabCount+1 end;check(tabCount==12,"all twelve modules reachable")
local function action(caption,allowDisabled)
    for _,b in ipairs(S.window.actions) do if b:IsShown() and b.label:GetText()==caption then
        if not allowDisabled then check(b:IsEnabled(),caption.." enabled");b.scripts.OnClick(b) end;return b
    end end;error("Missing action: "..caption)
end
local function value(i,text) S.controls[i].edit:SetText(text) end
S:Toggle("office");value(1,"Guild Friend");value(2,"Organisator");action(ns.L["Assign title"])
check(#F:List("OFFICE")==1,"office form creates real record")
check(S.window.title:GetText()==ns.L["Titles"] and S.window.status:GetText():find(ns.db.label,1,true),"section title and network in hub header")
check(S.window.content.point[4]>0 and S.window:GetWidth()*S.window.scale<=UIParent:GetWidth()-24
    and S.window:GetHeight()*S.window.scale<=UIParent:GetHeight()-24,"modern hub with sidebar fits a small display")
do
    local border,firstFont=S.window.backdrop,S.window.title.SetFont
    local calls=0
    S.window.title.SetFont=function(...) calls=calls+1;firstFont(...) end
    S:Refresh();S:Refresh()
    check(calls==0 and S.window.backdrop==border,"periodic refreshes reuse unchanged hub fonts and borders")
    S.window.title.SetFont=firstFont
    UIParent:SetSize(1680,1050);S.window.scripts.OnEvent(S.window)
    check(S.window.backdrop~=border and S.window.backdrop.edgeSize==1,"screen changes recalculate modern border widths")
end
local renamed=ns.Copy(ns.db); renamed.label="Another network"
local previousStore=F.store
check(ns:ApplyConfig(renamed) and S.window.status:GetText():find("Another network",1,true)
    and F.store==previousStore and #F:List("OFFICE")==1,"live title change leaves shared data intact")
S.window.rows[1].scripts.OnClick(S.window.rows[1]);value(2,"Raidleitung");action(ns.L["Save changes"])
check(F:List("OFFICE")[1].fields[2]=="Raidleitung","owned office update reaches domain API")
rank=5;S:Refresh();check(action(ns.L["Assign title"],true):IsEnabled(),"network owner can assign titles even at a low WoW rank");rank=0
S:ShowTab("applications");value(1,"stories");value(2,"Ich möchte dabei sein");value(3,"Heiler");action(ns.L["Apply to guild"])
check(#F:List("APPLICATION")==1 and invited==nil,"application never auto-invites")
S.window.rows[1].scripts.OnClick(S.window.rows[1]);action(ns.L["Accept"])
check(F:List("DECISION")[1].fields[2]=="accepted" and invited==nil,"decision is separate from invitation")
action(ns.L["Invite player"]);check(invited=="Test Captain-ForeverPvP","explicit invitation click reaches native API")
inviteAllowed=false;S:Refresh();check(not action(ns.L["Invite player"],true):IsEnabled(),"native invitation permission respected");inviteAllowed=true
S:ShowTab("ledger");value(1,"12,3456");value(2,"Verbundevent");value(3,"Beleg 1");action(ns.L["Add entry"])
check(F:LedgerBalance("stories")==123456,"ledger form parses exact copper")
value(1,"nonsense");action(ns.L["Add entry"]);check(#F:List("LEDGER")==1 and S.window.message:GetText()~="","invalid ledger input leaves data unchanged")
action(ns.L["Copy CSV"]);check(S.copy:IsShown() and S.copy.edit:GetText():find("LEDGER",1,true),"ledger CSV is actually copyable")
for _,tab in ipairs({"notice","events","craft"}) do
    S:ShowTab(tab);value(1,tab=="notice" and "Willkommen im Verbund" or tab=="events" and "Dungeonabend" or "Alchemie")
    value(2,tab=="events" and "Freitag 20:00 CET" or "Tränke auf Anfrage");value(3,"Orgrimmar")
    action(tab=="notice" and ns.L["Post notice"] or tab=="events" and ns.L["Create event"] or ns.L["Post offer"])
    check(#F:List(tab=="notice" and "NOTICE" or tab=="events" and "EVENT" or "CRAFT")==1,tab.." form persists")
end
value(1,"Alchemy");value(2,ns.RECIPE_PREFIX.."[Q4] Example");action(ns.L["Post offer"])
check(#F:List("CRAFT")==1,"typed offers cannot masquerade as scanned recipes")
S:ShowTab("notice");S.window.rows[1].scripts.OnClick(S.window.rows[1]);action(ns.L["Delete my entry"])
check(#F:List("NOTICE")==0,"owned notice deletion is a real tombstone")
for i=1,28 do assert(F:PostNotice(string.format("Mitteilung %02d",i))) end
S:Refresh();S.window.left.scripts.OnMouseWheel(S.window.left,-100)
check(S.offset==17 and S.window.rows[11].item~=nil,"long list virtual scrolling clamps")
S.window.search:SetText("Mitteilung 04");check(#S.items==1 and S.offset==0,"list search narrows real records")
local author=peer("Foreign Captain-OtherRealm","ZDF Fernsehgarten")
assert(F:Receive({kind="NOTICE",id="remote:1",owner="Foreign Captain-OtherRealm",guild="ZDF Fernsehgarten",created=clock,updated=clock,revision=1,fields={"NurFremd"}},"reported",author.name))
S.window.search:SetText("NurFremd");S.window.rows[1].scripts.OnClick(S.window.rows[1])
check(not action(ns.L["Save changes"],true):IsEnabled() and not action(ns.L["Delete my entry"],true):IsEnabled(),"reported foreign ownership never enables editing")
check(S.window.detailSource:GetText():find(ns.L["reported"],1,true),"reported record provenance is visible")
S:ShowTab("rooms");S.window.rows[1].scripts.OnClick(S.window.rows[1]);value(1,"Hallo Verbund");action(ns.L["Open room"])
check(chatOpened=="Hallo Verbund","room action opens native input with message")
check(S.window.sharing:GetText():find(ns.L["WoW channel with network password · WoW manages access"],1,true),"native chat message form must never be mislabeled as local-only")
local rows={{name="Test Captain",level=60,class="WARRIOR",zone="Orgrimmar",status="ONLINE"}}
assert(ns.Model:Replace("stories",rows,"Test Captain",clock,"local"))
S:ShowTab("map");S.window.rows[1].scripts.OnClick(S.window.rows[1]);action(ns.L["Player list"])
check(S.copy.edit:GetText():find("Test Captain-ForeverPvP",1,true),"map player listing uses actual fresh roster")
action(ns.L["Open map"]);check(mapOpened==12,"map action uses native catalog identifier")
S:ShowTab("games");action(ns.L["New game"]);check(S.window.gameCells[1]:IsShown() and S.window.gameCells[1]:IsEnabled(),"local game board is playable")
S.window.gameCells[1].scripts.OnClick(S.window.gameCells[1]);check(A:GameState().board[1]=="X" and not S.window.gameCells[1]:IsEnabled(),"game click mutates real game and disables occupied square")
check(S.window.detailOwner:GetText():find(ns.L["local"],1,true),"game locality is explicit")
ns.db.style="classic";S:Refresh();check(S.window.backdrop.edgeFile=="Interface\\Tooltips\\UI-Tooltip-Border","classic theme applied to suite")
check(S.window.title:GetText()==ns.L["Network hub"] and S.window.status:GetText():find(ns.db.label,1,true),
    "classic title leaves room for loot actions and displays the network on the second line")
S:ShowCopy("Test","one\ntwo");local marked=false
for _,o in ipairs(objects) do if o.label and o.label:GetText()==ns.L["Select all"] then o.scripts.OnClick(o);marked=S.copy.edit.highlighted end end
check(marked and S.copy.edit.focused,"copy dialog supports select all")
S.copy:Hide()
check(S.copy.edit:GetText()=="" and S.copy.measure:GetText()=="" and not S.copy.edit.focused,
    "closing a copy dialog clears the hidden export and keyboard focus")
S:ShowTab("requests")
check(not action(ns.L["Invite to group"],true):IsEnabled(),"no group invitation button without a request")
S:ShowTab("events");S.window.search:SetText("no match")
check(not action(ns.L["Invite attendee"],true):IsEnabled(),"no attendee invitation button without a selected raid")
-- Every new workflow is exercised through the actual themed action callbacks.
for _,style in ipairs({"modern","classic"}) do
    ns.db.style=style;S:ShowTab("applications")
    check(S.window.sharing:GetText()==ns.L["Local only"],style.." recruitment form explicitly identifies local-only data")
    S:ShowTab("ledger");check(S.window.sharing:GetText()==ns.L["Local only"],style.." ledger form explicitly identifies local-only data")
    S:ShowTab("groups");value(1,"Dungeon "..style);value(2,"Heiler");value(3,"1");value(4,"30");value(5,"Ready")
    action(ns.L["Looking for more"])
    local group
    for _,r in ipairs(F:Groups()) do if r.fields[2]=="Dungeon "..style then group=r end end
    check(group and group.fields[1]=="need",style.." group form publishes an expiring need listing")
    check(S.window.sharing:GetText():find(ns.L["Shared with the entire network"],1,true)~=nil,style.." public group form displays its recipients")
    local applicant="Candidate "..style.."-ForeverPvP"
    local request={kind="REQUEST",id="request:"..style,owner=applicant,guild="ZDF Fernsehgarten",created=clock,updated=clock,revision=1,fields={group.id,"pending","Heiler","Available",""}}
    peer(applicant,request.guild)
    assert(F:Receive(request,"reported",applicant));S:ShowTab("requests");S.selected.requests=request.id;S:Refresh()
    local beforeInvite=partyInvited;action(ns.L["Confirm"])
    check(F:RequestState(request.id)=="accepted" and partyInvited==beforeInvite,style.." confirmation must not automatically invite")
    action(ns.L["Invite to group"]);check(partyInvited==applicant,style.." confirmed request requires a separate native invite click")
    S:ShowTab("events");value(1,"Raid "..style);value(2,"2027-01-01 20:00 UTC");value(3,"Orgrimmar");action(ns.L["Create event"])
    local event
    for _,r in ipairs(F:Events()) do if r.fields[1]=="Raid "..style then event=r end end
    check(event and #event.fields==5,style.." raid form creates an explicit UTC schedule")
    S.selected.events=event.id;S:Refresh();value(4,"Heiler");value(5,"Ready");action(ns.L["Attend"])
    check(F:EventRoster(event.id).yes==1 and F:EventRoster(event.id).roles.Heiler==1,style.." RSVP callback records role and attendance")
    action(ns.L["Decline event"]);check(F:EventRoster(event.id).yes==0 and F:EventRoster(event.id).no==1,style.." RSVP can change without double counting")
    action(ns.L["Maybe"]);check(F:EventRoster(event.id).maybe==1,style.." tentative RSVP is represented")
    check(S.window.formChild:GetHeight()>=6*42 and S.controls[6].bg.parent==S.window.formChild,style.." sixth raid field belongs to its scroll child")
    check(S.window.formScroll:GetHeight()>120 and S.window.formScroll.point[5]==-190
        and S.window.formScroll:GetHeight()+190 < -S.window.actions[1].point[5],style.." scrolling form ends before the action buttons")
    action(ns.L["Copy RSVPs"]);check(S.copy.edit:GetText():find("Heiler",1,true),style.." attendance export contains the declared role")
    S:LoadFields(F:Find(event.id));value(3,"Thunder Bluff");action(ns.L["Save changes"])
    check(#F:Find(event.id).fields==5 and F:Find(event.id).fields[3]=="Thunder Bluff" and F:EventRoster(event.id).maybe==1,style.." editing raid form preserves schedule and RSVP data")
    S:ShowTab("polls");value(1,"Raid day "..style.."?");value(2,"Friday; Saturday");value(3,"30");action(ns.L["Create poll"])
    local poll
    for _,r in ipairs(F:List("POLL")) do if r.fields[1]=="Raid day "..style.."?" then poll=r end end
    check(poll~=nil,style.." poll form creates a real shared record")
    S.selected.polls=poll.id;S:Refresh();value(4,"2");action(ns.L["Vote"])
    check(F:PollResults(poll.id).options[2].count==1,style.." poll action casts a valid character vote")
    action(ns.L["Copy results"]);check(S.copy.edit:GetText():find("Saturday: 1",1,true),style.." poll result export uses actual counted votes")
    local last=S.window.tabs.polls
    if style=="classic" then
        check(last.point[5]==-109 and last.width==139 and S.window:GetWidth()==900 and
            S.window.content.point[4]==0 and not last.loomIcon:IsShown(),"Classic restores original tab rows and hides modern icons")
    else
        check(last.point[4]+last.width<=S.window.content.point[4] and -last.point[5]+last.height<S.window:GetHeight()
            and last.loomLine:IsShown() and not S.window.tabs.office.loomLine:IsShown(),"Modern sidebar highlights only the active module")
    end
end
S:ShowTab("polls");local expiring=assert(F:CreatePoll("Short vote",{"Yes","No"},1));S.selected.polls=expiring.id;S:Refresh()
clock=clock+61;S.window.scripts.OnUpdate(S.window,1)
check(not action(ns.L["Vote"],true):IsEnabled() and S.window.detailSource:GetText():find(ns.L["closed"],1,true),"visible polls expire and disable voting without receiving another network event")
do
    local counts,original=0,F.PollResults
    F.PollResults=function(...) counts=counts+1;return original(...) end
    S:Refresh()
    check(counts==1 and #S.items>=3,"only the selected poll scans votes during a refresh")
    F.PollResults=original
    S:ShowTab("groups");S.selected.groups=nil
    counts,original=0,F.GroupState
    F.GroupState=function(...) counts=counts+1;return original(...) end
    S:Refresh()
    check(counts==1 and #S.items>=2,"only the selected listing scans requests during a refresh")
    F.GroupState=original
end
S:ShowTab("rooms");value(1,"Previous network message")
S:ShowCopy("Test","Previous history")
ns.db.network="new-network"
S:Refresh()
check(S.controls[1].edit:GetText()=="" and not S.copy:IsShown() and S.copy.edit:GetText()=="",
    "changing networks clears unsent hub drafts and the previous export")
S.window:Hide();S:ShowTab("office")
ns.db.network=ns.Access.account.id
dofile("tests/access-fixture.lua")(ns,{role="guest"})
S:Toggle()
check(S.tab=="groups" and S.window.tabs.groups:IsEnabled() and not S.window.tabs.office:IsEnabled(),
    "a guest opening the hub lands on an accessible page")
for _,key in ipairs(keys) do _G[key]=saved[key] end
print("Suite UI: "..checks.." checks passed (mock; real-client rendering required)")
