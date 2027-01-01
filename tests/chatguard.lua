-- Native chat simulation. Login, ownership, password errors, delayed events
-- and account switches run against the same guard used by the live client.
local checks=0
local function check(x,message)
    checks=checks+1
    assert(x,message)
end
local function module(name,env,ns)
    local f,err
    local path="GuildLoom/"..name..".lua"
    if setfenv then f,err=loadfile(path);if f then setfenv(f,env) end
    else f,err=loadfile(path,"t",env) end
    assert(f,err)("GuildLoom",ns)
end
local function client()
    local c={time=100,active=true,guild="stories",owner=true,joins={},leaves={},drafts={},channels={},passwords={},rights={},id=4}
    local env=setmetatable({},{__index=_G})
    env._G=env
    env.GuildLoomAccess={legacyChannels={}}
    env.GetTime=function() return c.time end
    env.GetServerTime=function() return c.time+100000 end
    env.GetNormalizedRealmName=function() return "TestRealm" end
    env.UnitFullName=function() return "Tester Test","TestRealm" end
    env.GetGuildInfo=function() return c.guild end
    env.issecretvalue=function(x) return type(x)=="table" and x.secret end
    env.C_ChatInfo={
        InChatMessagingLockdown=function() return c.lockdown end,
        GetChannelRosterInfo=function(display,index)
            return "Tester Test",c.owner
        end
    }
    env.DEFAULT_CHAT_FRAME={GetID=function() return 2 end,AddChannel=function() end}
    env.JoinPermanentChannel=function() c.unsafe=true;error("unexpected permanent subscription") end
    env.JoinTemporaryChannel=function(name,key,frame,voice)
        c.joins[#c.joins+1]={key=key,name=name,frame=frame,voice=voice}
        if c.rejectJoin then error("API rejected "..key) end
        c.id=c.id+1
        if not c.pending then c.channels[name]=c.id end
        return 0
    end
    env.GetNumDisplayChannels=function() return 1 end
    env.GetChannelDisplayInfo=function(i)
        local current=c.joins[#c.joins]
        return current.name,false,false,c.id,2,true
    end
    env.SetChannelPassword=function(name,key)
        c.passwords[#c.passwords+1]={name=name,key=key}
        if c.rejectSet then error("API rejected "..key) end
    end
    env.GetChannelName=function(name) return c.channels[name] or 0 end
    env.LeaveChannelByName=function(name)
        c.leaves[#c.leaves+1]=name
        for key in pairs(c.channels) do if key:lower()==name:lower() then c.channels[key]=nil end end
    end
    env.ChatFrameUtil={OpenChat=function(text)c.drafts[#c.drafts+1]=text end}
    local ns={}
    module("Locale",env,ns); module("Core",env,ns)
    ns.db=dofile("tests/network-fixture.lua")(ns.Copy(ns.DEFAULTS))
    ns.db.channel="NetworkPrivateC"
    ns.Access={
        Active=function() return c.active end,
        Can=function(_,category) return c.rights[category]~=false end,
        Password=function(_,room) return c.active and not c.missing and "ABCDEFGHIJKLMNO12345"..room or nil end
    }
    ns.Features={Self=function()return "Tester Test-TestRealm","stories" end}
    module("ChatGuard",env,ns)
    module("Emoji",env,ns)
    module("Activities",env,ns)
    c.env,c.ns=env,ns
    return c,ns.ChatGuard,ns.Activities
end
do
    local c,g,a=client()
    check(a:OpenRoom("group","Ready 👍") and c.drafts[1]=="/5 Ready :thumbs_up:","group chat uses readable codes")
    check(a:OpenRoom("trade","🍻") and c.drafts[2]=="/6 :cheers:","trade chat uses readable codes")
    check(a:OpenRoom("officer","Hi 👍") and c.drafts[3]=="/o Hi 👍","officer chat always keeps original text")
    a:OnEvent("CHAT_MSG_CHANNEL","Raid :fire:","Tester",nil,nil,nil,nil,nil,5,a:Channel("group"))
    check(a:History("group","fire")[1].text=="Raid :fire:","searchable and copyable history is never expanded")
end
local function notice(g,kind,name)
    g:OnEvent("CHAT_MSG_CHANNEL_NOTICE",kind,nil,nil,"3. "..name,nil,nil,nil,3,name)
end
do
    local c,g,a=client()
    c.active=false
    check(not g:Join("all") and not a:OpenRoom("group","private") and #c.joins==0,"locked clients never join")
    c.active=true;c.missing=true
    check(not g:Join("all") and #c.joins==0,"without a password there is no fallback")
    c.missing=nil;c.lockdown=true
    check(not g:Join("all") and not a:OpenRoom("trade") and #c.joins==0,"respect lockdown")
    c.lockdown=false
    check(g:Join("all",c.env.DEFAULT_CHAT_FRAME) and g:Ready("all"),"keyed temporary join")
    check(c.joins[1].frame==2 and c.joins[1].voice==false and c.joins[1].key==c.ns.Access:Password("all"),"chat window and key")
    check(#c.passwords==1 and c.passwords[1].key==c.ns.Access:Password("all"),"owner sets password")
    notice(g,"YOU_CHANGED",c.ns.db.channel)
    check(#c.passwords==1 and g:Join("all") and #c.joins==1,"repeated joins are idempotent")
    check(a:OpenRoom("group","Test") and a:OpenRoom("trade","Test") and #c.drafts==2,"both protected topics open editors")
    check(c.drafts[1]=="/6 Test" and c.drafts[2]=="/7 Test","correct native channel numbers")
    check(c.joins[2].key~=c.joins[3].key and c.joins[2].name~=c.joins[3].name,"topic credentials are separate")
    c.rights.craft=false
    check(not a:OpenRoom("trade","secret") and #c.drafts==2 and not c.channels[a:Channel("trade")],"revoked topic immediately closes")
    c.guild=nil
    check(not a:OpenRoom("officer","staff only") and #c.drafts==2,"logical guest home never grants /o")
    c.guild="stories"
    check(a:OpenRoom("officer","staff only") and c.drafts[3]=="/o staff only","officer editor uses native /o")
    c.active=false;g:Leave()
    check(not next(c.channels) and not c.unsafe and not g:Ready("all"),"leave removes every room")
end
do
    local c,g=client()
    c.owner=false
    check(g:Join("all") and #c.passwords==0,"non-owners never attempt password changes")
    c.owner=true
    g:OnEvent("CHAT_MSG_CHANNEL_NOTICE_USER","OWNER_CHANGED","Tester Test",nil,nil,nil,nil,nil,c.id,c.ns.db.channel)
    check(#c.passwords==1,"new owner restores channel password")
    g:OnEvent("CHAT_MSG_CHANNEL_NOTICE_USER","BANNED","Other Player",nil,nil,nil,nil,nil,c.id,c.ns.db.channel)
    check(g:Ready("all"),"banning another player does not disconnect everyone")
    g:OnEvent("CHAT_MSG_CHANNEL_NOTICE",{secret=true})
    check(g:Ready("all"),"secret notices are not examined")
end
do
    local c,g=client()
    c.pending=true
    check(g:Join("all") and not g:Ready("all"),"no input before join")
    check(not g:Join("all") and #c.joins==1,"pending joins use backoff")
    c.time=c.time+16
    check(g:Status() and not g:Ready("all"),"delayed joins have a diagnosis")
    notice(g,"WRONG_PASSWORD",c.ns.db.channel)
    c.time=c.time+100
    check(not g:Join("all") and #c.joins==1 and g:Status():find(c.ns.L["rejected"],1,true),"wrong password never retries without a reset")
    g:Leave()
    c.channels[c.ns.db.channel]=5
    notice(g,"YOU_CHANGED",c.ns.db.channel)
    check(not next(c.channels),"late native join is cancelled on logout")
end
do
    local c,g=client()
    c.rejectSet=true
    check(not g:Join("all") and not g:Ready("all") and not next(c.channels),"a failed password update closes the room")
    check(not g:Status():find(c.ns.Access:Password("all"),1,true),"password setter exception redacted")
    g:Leave();c.rejectJoin=true
    check(not g:Join("all") and not g:Status():find(c.ns.Access:Password("all"),1,true),"join exception redacted")
    g:Leave();c.env.JoinTemporaryChannel=false
    check(not g:Join("all") and not c.unsafe,"no permanent fallback")
end
do
    local c,g=client()
    c.active=false
    c.ns.db=c.ns.Copy(c.ns.DEFAULTS)
    c.channels[c.ns.db.channel]=2
    g:Migrate()
    check(not next(c.env.GuildLoomAccess.legacyChannels) and c.channels[c.ns.db.channel]==2,
        "a fresh install leaves unrelated chat subscriptions alone")
    c.ns.db.network="1234567890abcdef"
    c.ns.db.channel="GL1234567890abcdef12"
    c.channels[c.ns.db.channel]=3
    g:Migrate()
    check(not next(c.env.GuildLoomAccess.legacyChannels) and c.channels[c.ns.db.channel]==3,
        "a relog before GL4 access restore does not retire the current private channel")
end
do
    local c,g=client()
    c.active=false
    c.ns.db.channel="GuildLoomStoriesZDF"
    c.channels[c.ns.db.channel]=2;c.channels.General=3
    g:Migrate()
    local prior=c.env.GuildLoomAccess.legacyChannels
    check(#prior==3 and c.channels.General==3 and not c.channels[prior[1]],"old subscriptions cleaned selectively")
    c.active=true;c.ns.db.channel="NetworkPrivateD"
    c.channels[prior[2]]=6;c.channels[prior[3]]=7
    g:Migrate()
    check(not c.channels[prior[2]] and not c.channels[prior[3]] and #c.leaves==3,"later characters drop both former topics")
    check(g:Join("all") and g:Ready("all") and c.channels.General==3,"new channel unaffected by migration")
    c.ns.db.channel=prior[1]
    check(not g:Join("all"),"legacy channel cannot be rejoined")
end
do
    local c,g,a=client()
    c.channels[c.ns.db.channel]=8
    check(not g:Ready("all"),"an existing native subscription is not an authenticated join")
    check(g:Join("all") and #c.leaves==1 and #c.joins==1,"rejoin stale native sessions with credentials")
    g:OnEvent("CHANNEL_PASSWORD_REQUEST","other")
    check(g:Ready("all"),"unrelated password requests do not disrupt the network")
    g:OnEvent("CHANNEL_PASSWORD_REQUEST",c.ns.db.channel)
    check(not g:Ready("all") and not next(c.channels) and #c.drafts==0,"WoW password request is not an invitation to join publicly")
    g:Leave()
    check(g:Join("all"),"reset allows a fresh authenticated join")
    a:OnEvent("CHAT_MSG_CHANNEL","Private line","Sender",nil,nil,nil,nil,nil,c.id)
    check(#a:History("all")==1,"history is available to an authorized character")
    c.active=false
    check(not g:Join("all") and not next(c.channels),"expired access closes an active channel")
    check(#a:History("all")==0,"expired access hides history")
    g:Leave()
    check(not next(a.history),"ending a session removes all prior chat history")
    check(not a:OpenRoom("trade") and not c.unsafe,"inactive access never falls back to public channels")
end
do
    local c,g=client()
    c.owner=nil
    check(g:Join("all") and not g:Ready("all"),"unknown channel owner blocks the editor")
    c.time=c.time+3;c.owner=true
    check(g:Ready("all") and #c.passwords==1,"owner metadata restored after login")
end
do
    local c,g,a=client()
    c.rejectJoin=true
    check(not g:Join("all"),"join failure remains guarded")
    c.rejectJoin=false
    check(not g:Join("all") and #c.joins==1,"no automatic retry after rejection")
    g:Retry()
    check(g:Join("all") and #c.joins==2 and #c.passwords==1,"manual retry uses a protected join")
    g:Retry()
    check(g:Ready("all") and #c.leaves==0,"reconnect keeps healthy rooms")
    a:OnEvent("CHAT_MSG_CHANNEL","Other channel","Player",nil,nil,nil,nil,nil,c.id,"Trade")
    check(#a:History("all")==0,"a reused channel number never attributes trade messages to network history")
    module("Network",c.env,c.ns)
    local primary,secondary={},{}
    local function tab(id,channels)
        return {GetID=function() return id end, AddChannel=function(_,name) channels[name]=true end,
            RemoveChannel=function(_,name) channels[name]=nil end}
    end
    c.env.ChatFrame1=tab(1,primary);c.env.ChatFrame2=tab(2,secondary)
    c.ns.db.chatTab=2
    c.ns.Network:AttachChat()
    check(a:OpenRoom("group","Test") and c.joins[3].frame==2 and secondary[a:Channel("group")],"topic respects chosen tab")
    local old=c.ns.Copy(c.ns.db);c.ns.db.chatTab=1;c.ns.Network:SwitchTab(old)
    check(primary[a:Channel("all")] and primary[a:Channel("group")] and not next(secondary),"all joined rooms move together")
    c.env.ChatFrameUtil.OpenChat=function() error("editor unavailable") end
    check(not a:OpenRoom("group","Test"),"unavailable native editor cannot cause a Lua error")
    c.rights.roster=false
    local summary,joined=c.ns.Network:Diagnostics()
    check(joined and #summary.guilds==0,"chat-only guest sees real connection status without roster access")
end
do
    local c,g=client()
    local selected,requests,visible=0,0,true
    c.env.GetSelectedDisplayChannel=function() return selected end
    c.env.ChannelFrame={IsShown=function() return visible end}
    c.env.SetSelectedDisplayChannel=function(i) selected=i;requests=requests+1 end
    c.env.UnitGUID=function() return "Player-self" end
    c.env.C_ChatInfo.GetChannelRosterInfo=function() end
    check(g:Join("all") and not g:Ready("all") and requests==0,"never change channels while the user is browsing")
    visible=false;c.time=c.time+3
    check(not g:Ready("all") and selected==1 and requests==1,"request unresolved roster by display index, even with zero selected")
    c.time=c.time+3
    check(not g:Ready("all") and requests==1 and #c.passwords==0,"throttle owner lookups and wait for confirmation")
    c.env.C_ChatInfo.GetChannelRosterInfo=function(_,row)
        if row==1 then return "Tester Test",false,false,"Player-other" end
        return "Tester",true,false,"Player-self"
    end
    c.time=c.time+3
    check(g:Ready("all") and #c.passwords==1,"identify the local channel owner by GUID when the display name is shortened")
end
print("Chat guard: "..checks.." checks passed")
