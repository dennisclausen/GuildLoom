-- Isolated domain checks: real modules, mocked client boundaries, no live claims.
local setup=dofile("tests/access-fixture.lua")
local checks=0
local function check(value,message) checks=checks+1;assert(value,message) end
local function loadIn(name,env,ns)
    local chunk,err
    if setfenv then chunk,err=loadfile("GuildLoom/"..name..".lua");if chunk then setfenv(chunk,env) end
    else chunk,err=loadfile("GuildLoom/"..name..".lua","t",env) end
    assert(chunk,err);chunk("GuildLoom",ns)
end
local function client(newName,guild)
    local c={time=100,joined=false,logs={},published={},timers={},chatMessages=0,waypoints=0,joinFrames={},name=newName or "Captain Tester",guild=guild or "stories"}
    local env=setmetatable({},{__index=_G});env._G=env;c.env=env
    env.GuildLoomDB=dofile("tests/network-fixture.lua")();env.GuildLoomData=false;env.GuildLoomPersonal=false;env.GuildLoomAccess=false
    env.GetTime=function() return c.time end;env.GetServerTime=function() return math.floor(1000000+c.time) end
    env.GetNormalizedRealmName=function() return "TestRealm" end;env.GetRealmName=env.GetNormalizedRealmName
    env.UnitFullName=function() return c.name,"TestRealm" end;env.UnitName=env.UnitFullName
    env.UnitFactionGroup=function() return "Horde" end
    env.GetGuildInfo=function() return c.guild,"Guild Master",0 end
    env.GetNumGuildMembers=function() return 0 end;env.GetGuildRosterInfo=function() end
    env.issecretvalue=function(x) return type(x)=="table" and x.secret==true end
    env.C_GuildInfo={GuildRoster=function() end}
    env.C_Timer={After=function(_,f) c.delayed=f end,NewTicker=function(_,f) c.timers[#c.timers+1]=f;return {} end}
    env.CreateFrame=function() return {SetScript=function() end} end
    local function frame(id)
        return {channels={General=true,Guild=true},GetID=function() return id end,
            AddMessage=function(_,text) c.logs[#c.logs+1]=text end,
            AddChannel=function(self,name) self.channels[name]=true end,
            RemoveChannel=function(self,name) self.channels[name]=nil end}
    end
    env.ChatFrame1=frame(1);env.ChatFrame2=frame(2);env.ChatFrame2.channels.Trade=true
    env.DEFAULT_CHAT_FRAME=env.ChatFrame1;env.NUM_CHAT_WINDOWS=3
    c.titles={[1]="Allgemein",[2]="Gilde rechts",[3]=""}
    env.GetChatWindowInfo=function(id) return c.titles[id] end
    env.GetChannelName=function(name) return c.joined and name==c.channel and 7 or 0 end
    env.GetNumDisplayChannels=function() return c.joined and 1 or 0 end
    env.GetChannelDisplayInfo=function() return c.channel,false,nil,7,1,true end
    env.JoinTemporaryChannel=function(name,key,id)
        c.channel,c.joinKey=name,key
        c.joinFrames[#c.joinFrames+1]=id
        c.joined=not c.delayJoin
    end
    env.SetChannelPassword=function(name,key) c.secured=name==c.channel and key==c.joinKey;return c.secured end
    env.LeaveChannelByName=function() c.joined=false end
    env.ChatFrameUtil={OpenChat=function(text,target) c.draft,c.draftFrame=text,target end}
    env.SendChatMessage=function() c.chatMessages=c.chatMessages+1 end
    env.C_ChatInfo={InChatMessagingLockdown=function() return c.lockdown==true end,
        RegisterAddonMessagePrefix=function() return 0 end,SendAddonMessage=function() return 0 end}
    env.C_Map={GetBestMapForUnit=function() return c.map or 1413 end,
        GetPlayerMapPosition=function() return {GetXY=function() return c.x or .5,c.y or .6 end} end,
        CanSetUserWaypointOnMap=function() return not c.blockWaypoint end,
        SetUserWaypoint=function(point) c.waypoints=c.waypoints+1;c.waypoint=point;return true end}
    env.UiMapPoint={CreateFromCoordinates=function(map,x,y) return {map=map,x=x,y=y} end}
    for _,key in ipairs({"GetNumCrafts","GetCraftInfo","GetCraftDisplaySkillLine","GetNumTradeSkills","GetTradeSkillInfo","GetTradeSkillLine","IsTradeSkillLinked","C_TradeSkillUI"}) do env[key]=false end
    local ns={};c.ns=ns
    for _,name in ipairs({"Locale","Core","Crypto","Access","ChatGuard","Protocol","Model","RosterSync","Transport","Features","Community","Network"}) do loadIn(name,env,ns) end
    dofile("tests/craft-fixture.lua")(ns)
    assert(ns:Initialize())
    if newName then
        ns.Access:Start()
        assert(not ns.Access:Active() and ns.Access:EnsureSession())
        return c
    end
    c.peer=setup(ns,{env=env,name=c.name.."-TestRealm",home=c.guild})
    assert(ns.Access:Active() and ns.Features:Start())
    ns.Services={started=true,Publish=function(_,record) c.published[#c.published+1]=ns.Copy(record);return true end,Reconfigure=function() end}
    return c
end

do
    -- Check invitation boundaries through the same Access API as the setup guide.
    local guilds={}
    for i=1,32 do guilds[i]=string.format("%02d",i)..string.rep("g",62) end
    local issuer=client("Captain Tester",guilds[1]).ns
    local recipient=client("New Member",guilds[32]).ns
    local master=issuer.Crypto.SHA256("offline network test")
    check(not issuer.Access:Create("Bad|Label",guilds,master),"invalid markup cannot enter an invitation")
    local label="Äther / Gildenbund"
    label=label..string.rep("x",48-#label)
    assert(issuer.Access:Create(label,guilds,master))
    issuer.db.contacts={"Hidden Contact-TestRealm"}
    assert(issuer.Model:SetNote("Captain Tester","Private Notiz geheim"))
    local code=assert(issuer.Access:Invite("member"))
    local raw=issuer.Crypto.Decode(assert(code:match("^GL4%.([^.]+)%.")))
    check(not raw:find("Hidden Contact",1,true) and not raw:find("Private Notiz",1,true),"invitation omits contacts and personal annotations")
    recipient.db.contacts={"Stale Contact-TestRealm"};recipient.db.chatTab=2
    for _,bad in ipairs({"","GL1/4/4:Name/3:net/7:Channel/7:stories","GL2/4/1:x/1:y/1:z/1:q",
        code.."extra",code:sub(1,-2),code:sub(1,120),string.rep("x",4097),string.rep("x",8193)}) do
        check(not recipient.Access:Join(bad) and not recipient.Access:Active() and not recipient.Access.pending,
            "legacy profiles and malformed invitations cannot grant access")
    end
    assert(recipient.Access:Join(code))
    local parsed=recipient.db
    check(#parsed.guilds==32 and #parsed.guilds[32]==64 and parsed.guilds[32]==guilds[32],"invitation accommodates 32 maximum-length guild entries")
    check(parsed.label==label and recipient.Access:Home()==guilds[32],"maximum UTF-8 label, slash and member home survive joining")
    check(parsed.network==issuer.db.network and parsed.channel==issuer.db.channel,"invitation preserves connection identity")
    check(#parsed.contacts==0 and parsed.chatTab==2,"joining clears stale contacts and keeps local chat window")
    check(not recipient.Access:Invite("member"),"an ordinary member cannot export an invitation")
end

do
    local c=client();local ns=c.ns
    local rules=ns.Copy(ns.db)
    rules.sharing.stories={send={craft=false,zone=false},receive={pvp=false}}
    assert(ns:ApplyConfig(rules));check(not ns:Allows("stories","craft","send") and not ns:Allows("stories","pvp","receive"),"direction-specific denies take effect")
    check(ns:Initialize() and not ns:Allows("stories","craft","send") and not ns:Allows("stories","zone","send"),"privacy denies survive SavedVariables reinitialization")
    check(not ns:Allows("stories","unknown","send") and not ns:Allows("stories","craft","unknown"),"unknown category and direction fail closed")
    local broken=ns.Copy(ns.db);broken.sharing.stories.send.craft="yes"
    check(not ns:ApplyConfig(broken) and not ns:Allows("stories","craft","send"),"invalid permission update cannot reopen denied category")
    c.env.GuildLoomDB=broken;assert(ns:Initialize())
    check(ns.db.shareRoster==false and not ns:Allows("stories","roster","send"),"corrupt saved permissions repair with exchange closed")
end

do
    local c=client();local ns=c.ns;local A,T=ns.Network,ns.Transport
    check(#A:ChatTabs()==3 and A:ChatTabs()[3].name:find("Gilde rechts",1,true),"only existing named chat windows are offered")
    local channel=ns.db.channel
    A:AttachChat()
    check(not c.env.ChatFrame1.channels[channel],"an unconfirmed channel cannot be attached")
    check(T:JoinChannel() and c.secured and c.joinKey==ns.Access:Password("all"),"chat enters a password-protected temporary channel")
    check(c.env.ChatFrame1.channels[channel],"default tab receives network channel")
    local nextConfig=ns.Copy(ns.db);nextConfig.chatTab=2
    local applied,connectionChanged=ns:ApplyConfig(nextConfig)
    check(applied and not connectionChanged and A:ChatFrame()==c.env.ChatFrame2,"chat tab change stays a local operation")
    check(not c.env.ChatFrame1.channels[channel] and c.env.ChatFrame2.channels[channel],"only network channel moves to selected existing tab")
    check(c.env.ChatFrame1.channels.General and c.env.ChatFrame1.channels.Guild and c.env.ChatFrame2.channels.Trade,"tab change leaves normal guild general and trade subscriptions intact")
    check(T:OpenChat("Text mit Itemlink") and c.draft=="/7 Text mit Itemlink" and c.draftFrame==c.env.ChatFrame2,"bund opens native draft in chosen tab")
    check(c.chatMessages==0,"opening draft never submits a visible chat message")
    c.joined=false;c.delayJoin=true;c.time=c.time+31
    check(not T:OpenChat("Wartender Entwurf") and T.pendingChat.text=="Wartender Entwurf","asynchronous rejoin retains draft")
    check(c.joinFrames[#c.joinFrames]==2,"rejoin requests selected chat frame id")
    c.joined=true;T:Tick()
    check(c.draft=="/7 Wartender Entwurf" and c.draftFrame==c.env.ChatFrame2 and not T.pendingChat,"rejoin opens retained draft in chosen tab without delivery claim")
    check(c.chatMessages==0,"rejoin recovery does not submit user draft")
    c.titles[2]="";c.env.ChatFrame2=false;A:OnEvent("UPDATE_CHAT_WINDOWS")
    check(A:ChatFrame()==c.env.DEFAULT_CHAT_FRAME and c.env.ChatFrame1.channels[channel],"vanished tab falls back to native default")
    local partner="Partner-TestRealm"
    local peer=c.peer(partner,"ZDF Fernsehgarten")
    peer.ready=false
    ns.Access:Confirm(partner)
    local diagnostic,joined=A:Diagnostics()
    check(joined and diagnostic.guilds[1].link==ns.L["Home guild"] and diagnostic.guilds[2].link==ns.L["Peer responding"],"diagnostics distinguish home guild and verified partner")
    check(A:Statistics()[2].count==nil,"unknown guild is not reported as zero online")
    local rows={{name="Anna",level=20,class="MAGE",zone="Westfall",status="ONLINE"},
        {name="Bert",level=40,class="WARRIOR",zone="Westfall",status="AFK"},
        {name="Clara",level=60,class="PRIEST",zone="Durotar",status="DND"}}
    assert(ns.Model:Replace("stories",rows,"Captain Tester",c.time,"local"))
    local s=A:Statistics()[1]
    check(s.count==3 and s.average==40 and s.active==1 and s.afk==1 and s.dnd==1 and s.zone=="Westfall" and s.players==2,"statistics reflect real fresh roster state")
    assert(ns.Model:Replace("ZDF Fernsehgarten",{},"Partner",c.time,"remote"))
    check(A:Statistics()[2].count==0,"fresh empty roster is distinct from unknown")
    c.time=c.time+181;ns.Model:Expire(c.time)
    check(A:Statistics()[1].count==nil and A:Statistics()[2].count==nil,"expired statistics become unknown again")
    c.lockdown=true;check(not A:Repair(),"repair respects client communication lockdown")
end

do
    local c=client();local ns,e=c.ns,c.env;local A,F=ns.Network,ns.Features
    e.GetNumTradeSkills=function() return 3 end
    e.GetTradeSkillLine=function() return "Alchemie" end
    e.GetTradeSkillInfo=function(i)
        if i==1 then return "Tränke","header" end
        return i==2 and "Großer Heiltrank" or "Manatrank",i==2 and "optimal" or "trivial"
    end
    check(A:Scan() and #A.recipes.Alchemie==2,"legacy own profession scan reads trained recipes and skips headers")
    check(#c.published==0 and #F:List("CRAFT")==0,"profession scan never publishes automatically")
    check(A:PublishRecipes("Alchemie") and #F:List("CRAFT")==1,"explicit publication creates actual craft record")
    local published=#c.published;local first=F:List("CRAFT")[1]
    check(A:PublishRecipes("Alchemie") and #c.published==published and F:Find(first.id).revision==first.revision,"unchanged recipe publication is idempotent")
    e.IsTradeSkillLinked=function() return true end
    check(not A:Scan() and #A.recipes.Alchemie==2,"linked foreign legacy profession cannot overwrite local recipes")
    e.IsTradeSkillLinked=false
    e.GetNumTradeSkills=false;e.GetTradeSkillLine=false;e.GetTradeSkillInfo=false
    e.C_TradeSkillUI={IsTradeSkillLinked=function() return false end,IsTradeSkillGuild=function() return false end,
        GetBaseProfessionInfo=function() return {professionName="Schmiedekunst"} end,
        GetAllRecipeIDs=function() return {1,2,3,4} end,
        GetRecipeInfo=function(id) return {name=id==2 and "Eisendolch" or id==3 and "Kupferschwert" or "Kupferdolch",learned=id~=2} end}
    check(A:Scan() and #A.recipes.Schmiedekunst==2,"modern scan includes learned recipes only and deduplicates names")
    check(#A:RecipeRows("Kupfer")==2 and #A:RecipeRows("Eisendolch")==0,"recipe search finds learned local names without unlearned recipe")
    check(#A:RecipeRows("Captain Tester")>=2,"recipe search includes published owner and split item names")
    e.C_TradeSkillUI.IsTradeSkillLinked=function() return true end
    check(not A:Scan(),"linked modern profession is rejected")
    e.C_TradeSkillUI.IsTradeSkillLinked=function() return false end
    e.C_TradeSkillUI.IsTradeSkillGuild=function() return true end
    check(not A:Scan(),"guild profession view is rejected")
    e.C_TradeSkillUI=false
    e.GetNumCrafts=function() return 3 end;e.GetCraftDisplaySkillLine=function() return "Verzauberung" end
    e.GetCraftInfo=function(i) return i==1 and "Waffen" or "Verzauberung "..i,"",i==1 and "header" or "optimal" end
    check(A:Scan(true) and #A.recipes.Verzauberung==2,"legacy craft API scans personal learned enchantments")
    local reads=0
    e.GetNumTradeSkills=function() return 2500 end;e.GetTradeSkillLine=function() return "Alchemie" end
    e.GetTradeSkillInfo=function(i) reads=reads+1;return "Rezept "..i,"trivial" end
    check(A:Scan(false) and reads==2000 and #A.recipes.Alchemie==2000,"legacy recipe traversal has hard two-thousand entry bound")
    A.recipes.Alchemie={string.rep("a",200),string.rep("b",200),string.rep("c",200)}
    assert(A:PublishRecipes("Alchemie"));check(#F:List("CRAFT")==3,"long recipes split into bounded actual records")
    for _,record in ipairs(F:List("CRAFT")) do check(#record.fields[2]<=250,"published recipe field respects packet-independent field bound") end
    A.recipes.Alchemie={"Ein verbleibendes Rezept"};assert(A:PublishRecipes("Alchemie"))
    check(#F:List("CRAFT")==1,"removed recipe groups are tombstoned instead of left published")
    published=#c.published;assert(A:PublishRecipes("Alchemie"))
    check(#c.published==published,"publication remains idempotent after recipe replacement")
    local limited=client();limited.ns.Features.MAX_CRAFT=2
    limited.ns.Network.recipes.Grenze={string.rep("a",200),string.rep("b",200),string.rep("c",200)}
    local ok,message=limited.ns.Network:PublishRecipes("Grenze")
    check(not ok and message==limited.ns.L["Profession storage is full. Your previous list is intact."] and #limited.ns.Features:List("CRAFT")==0,"reject oversized lists before publishing fragments")
    A.recipes.Test={}
    for i=1,14 do A.recipes.Test[i]=string.rep("x",180)..i end
    assert(A:PublishRecipes("Test"));published=#c.published;assert(A:PublishRecipes("Test"))
    check(published==#c.published,"numeric order of same-second fragments remains stable beyond nine records")
end

do
    local c=client();local e,A=c.env,c.ns.Network
    local function link(id,color)
        return "|cff"..color.."|Hitem:"..id.."::::::::|h[Output]|h|r"
    end
    e.GetTradeSkillLine=function() return "Alchemy" end
    e.GetNumTradeSkills=function() return 7 end
    e.GetTradeSkillInfo=function(i) return "Potion "..i,i==7 and "header" or "optimal" end
    local reads=0
    e.GetTradeSkillItemLink=function(i)
        reads=reads+1
        if i==6 then error("item data unavailable") end
        return link(i,({"0070DD","a335ee","1eff00","ff8000","ffffff"})[i])
    end
    assert(A:Scan())
    local known=A.recipeQualities.Alchemy
    check(known["Potion 1"]==3 and known["Potion 2"]==4 and not known["Potion 3"]
        and not known["Potion 4"] and not known["Potion 5"],"only rare and epic item output colors qualify")
    check(reads==6 and #A.recipes.Alchemy==6 and not known["Potion 6"],"headers and unavailable item data never break a scan")
    e.GetItemInfo=function(id) return "Output",nil,id==2 and 2 or 4 end
    assert(A:Scan())
    check(A.recipeQualities.Alchemy["Potion 1"]==4 and not A.recipeQualities.Alchemy["Potion 2"],
        "WoW item quality overrides link colors and a rescan clears previous highlights")
    e.GetNumCrafts=function() return 3 end
    e.GetCraftDisplaySkillLine=function() return "Enchanting" end
    e.GetCraftInfo=function(i) return "Enchant "..i,"","optimal" end
    e.GetCraftItemLink=function(i)
        return ({"|cffa335ee|Henchant:123|h[Enchant]|h|r","|cff0070dd|Hspell:123|h[Spell]|h|r","item:123"})[i]
    end
    assert(A:Scan(true))
    known=A.recipeQualities.Enchanting
    check(not known["Enchant 1"] and not known["Enchant 2"] and known["Enchant 3"]==4,
        "enchant and spell links stay unclassified even when colored like a rare item")
end

do
    local c=client();local e,A=c.env,c.ns.Network
    local calls,cache={},{}
    e.C_TradeSkillUI={
        GetBaseProfessionInfo=function() return {professionName="Tailoring"} end,
        GetAllRecipeIDs=function() return {1,2,3,4,5,6,7} end,
        GetRecipeInfo=function(id) return {name="Robe "..id,learned=id~=5,quality=4,relativeDifficulty=3} end,
        GetRecipeItemLink=function(id)
            calls[id]=true
            if id==1 then return "|Hitem:101|h[Output]|h" end
            if id==6 then return "|cffa335ee|Henchant:106|h[Enchant]|h|r" end
        end,
        GetRecipeOutputItemData=function(id)
            if id==2 then return {itemID=102} end
            if id==7 then return {hyperlink="item:107"} end
        end,
        GetRecipeSchematic=function(id) if id==3 then return {outputItemID=103} end end,
    }
    e.C_Item={GetItemQualityByID=function(id) if id==101 then return 3 end end,
        GetItemInfo=function(id) return "Item",nil,cache[id] end}
    cache[102],cache[103]=4,2
    assert(A:Scan())
    local q=A.recipeQualities.Tailoring
    check(q["Robe 1"]==3 and q["Robe 2"]==4 and not q["Robe 3"] and not q["Robe 4"]
        and not calls[5] and not q["Robe 6"] and not q["Robe 7"],
        "modern item links and output IDs use the learned output only, never recipe metadata")
    check(#A:RecipeRows("",{mode="special"})==2,"an unresolved item stays out of the special directory")
    local delayed=assert(c.delayed)
    cache[107]=4
    delayed()
    check(A.recipeQualities.Tailoring["Robe 7"]==4 and not q["Robe 7"] and #c.published==0,
        "late item data refreshes local highlights without publication")
    check(#A:RecipeRows("",{mode="special"})==3,"the same search includes late quality data after cache hydration")
    cache[107]=nil
    assert(A:Scan())
    delayed=assert(c.delayed)
    e.C_TradeSkillUI.GetAllRecipeIDs=function() return {1} end
    assert(A:Scan())
    cache[107]=4;delayed()
    check(not A.recipeQualities.Tailoring["Robe 7"],"a delayed cache result cannot overwrite a newer scan")
    e.C_TradeSkillUI.GetAllRecipeIDs=function() return {7} end
    cache[107]=nil
    assert(A:Scan())
    delayed=assert(c.delayed)
    A:OnPluginChanged("craft",false)
    cache[107]=4;delayed()
    check(not A.recipeQualities.Tailoring["Robe 7"],"disabling the profession plugin invalidates delayed callbacks")
    A:Reset()
    check(not next(A.recipeQualities) and not next(A.recipes),"network reset clears quality and recipe data together")
end

do
    local c=client();local ns,e=c.ns,c.env;local A=ns.Network
    c.x=0;c.y=0
    check(not A:SendPoint(false) and #c.published==0,"missing zero position cannot be published")
    c.x=-.1;c.y=.5
    check(not A:SendPoint(true),"negative client position is rejected")
    c.x=.5;c.y=1.1
    check(not A:SendPoint(true),"out-of-map client position is rejected")
    c.x=.5;c.y=.6;c.map=0
    check(not A:SendPoint(true),"invalid native map id cannot be published")
    c.map=1413
    check(A:SendPoint(false) and #c.published==1,"valid own position requires explicit publication")
    local point=A:Points()[1]
    check(point.map==1413 and point.x==500 and point.y==600 and c.waypoints==0,"map point stores bounded coordinates without setting waypoint automatically")
    check(#ns.Features:AllRecords()==0,"ephemeral points are not persisted in shared record store")
    check(not A:SendPoint(true),"point publication respects fifteen-second rate limit")
    check(A:Waypoint(point) and c.waypoints==1 and c.waypoint.x==.5,"only explicit waypoint action invokes native map API")
    c.blockWaypoint=true
    check(not A:Waypoint(point) and c.waypoints==1,"native waypoint refusal is reported without fake success")
    c.blockWaypoint=false
    local function record(owner)
        local stamp=e.GetServerTime()
        return {kind="HELP",id="help-1",owner=owner or "Partner-TestRealm",guild="ZDF Fernsehgarten",created=stamp,updated=stamp,revision=1,deleted=false,fields={"1413","300","400","help"}}
    end
    local remote=record()
    check(not A:ReceivePoint(remote,remote.owner),"unverified senders cannot share map pins")
    local peer=c.peer(remote.owner,remote.guild)
    check(not A:ReceivePoint(remote) and not A:ReceivePoint(record("Spoofed-TestRealm"),remote.owner),"remote pins require the verified owner as sender")
    check(not A:ReceivePoint(record(ns.Access.name),remote.owner),"a remote sender cannot post a local pin")
    check(A:ReceivePoint(remote,remote.owner) and #A:Points()==2 and c.waypoints==1,"received help point is visible without automatic waypoint")
    check(not A:ReceivePoint(remote,remote.owner),"duplicate point cannot extend freshness")
    local received=A.points[remote.owner:lower()]
    peer.role="guest"
    check(#A:Points()==1 and not A:Waypoint(received) and c.waypoints==1,"revoking a sender's permission also invalidates cached waypoint actions")
    peer.role="member"
    c.peer("Invalid-TestRealm",remote.guild)
    for _,change in ipairs({function(r) r.fields[1]="0" end,function(r) r.fields[2]="-1" end,
        function(r) r.fields[3]="1001" end,function(r) r.fields[2]="0.5" end,
        function(r) r.fields[4]="unknown" end,function(r) r.revision=2 end,
        function(r) r.created=r.created+3;r.updated=r.created end,function(r) r.created=r.created-120;r.updated=r.created end,
        function(r) r.guild="Unknown Guild" end,function(r) r.deleted=true end}) do
        local invalid=record("Invalid-TestRealm");change(invalid)
        check(not A:ReceivePoint(invalid,invalid.owner),"malformed expired future or unapproved point is rejected")
    end
    c.time=c.time+119
    check(#A:Points()==2,"map points remain live immediately before their two-minute expiry")
    c.time=c.time+1
    check(#A:Points()==0 and not A:Waypoint(point),"at two minutes points disappear and stale waypoint references are rejected")
    local rules=ns.Copy(ns.db);rules.sharing["zdf fernsehgarten"]={receive={pvp=false}}
    assert(ns:ApplyConfig(rules))
    local denied=record("Denied-TestRealm")
    c.peer(denied.owner,denied.guild)
    check(ns.Access:PeerCan(denied.owner,"pvp") and not A:ReceivePoint(denied,denied.owner),"point receive privacy deny is enforced for verified peers")
    c.lockdown=true
    check(not A:SendPoint(true),"client lockdown prevents new point publication")
    local bounded=client();local B=bounded.ns.Network
    local function submit(owner)
        local r=record(owner.."-TestRealm")
        r.created=bounded.env.GetServerTime();r.updated=r.created
        bounded.peer(r.owner,r.guild)
        return B:ReceivePoint(r,r.owner)
    end
    for i=1,100 do check(submit("Player"..i),"verified point capacity fixture admitted") end
    check(not submit("OneTooMany") and #B:Points()==100,"point memory is bounded at one hundred live senders")
    bounded.ns.Access:Leave()
    check(#B:Points()==0 and not B:SendPoint(true),"inactive access hides cached points and blocks publication")
    check(not B:Repair() and #B:Statistics()==0 and #B:Diagnostics().guilds==0,"inactive access blocks repairs and roster diagnostics")
end

print("Network logic/chat integration: "..checks.." assertions passed")
