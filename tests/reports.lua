-- Local capture only. Supply the two external callback shapes and a native
-- handler whose return values and arguments we can observe.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function fixture(api,saved)
    local env=setmetatable({
        GetBuildInfo=function() return "1.60.1","71619","Dec 21 2026",16001 end,
        GetServerTime=function() return 1700000000 end,
        GetLocale=function() return "deDE" end,
        GetTime=function() return 100 end,
        GuildLoomReports=saved,
        BugGrabber=false,EventRegistry=false,geterrorhandler=false,seterrorhandler=false,
    },{__index=_G})
    for k,v in pairs(api or {}) do env[k]=v end
    env._G=env
    local ns={VERSION="1.12.0",db={style="modern",label="PrivateName",channel="PrivateChannel"}}
    env.GuildLoom_BundledPlugin=function(addon)
        assert(addon=="GuildLoom_Reports")
        return ns,{}
    end
    local path="GuildLoom_Reports/Reports.lua"
    local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
    chunk("GuildLoom_Reports",{})
    ns.Reports:Init()
    return ns.Reports,env,ns
end
local secret=string.rep("abcde321",8)
local personal="GL4."..secret..".PrivateName"
local function private(v)
    if type(v)=="string" then
        return v:find(secret,1,true) or v:find("Private",1,true) or v:find("[|\t\r]")
    elseif type(v)=="table" then
        for k,value in pairs(v) do if private(k) or private(value) then return true end end
    end
end
local first="Interface/AddOns/GuildLoom/UI.lua:583: bad argument #2 to 'SetText' (Usage: self:SetText(text))"
local second="GuildLoom\\AccessUI.lua:92: bad argument #1 to 'ipairs' (table expected, got nil)"
local stack="[GuildLoom/UI.lua]:583: in function 'PlayerTooltip'\n[GuildLoom/UI.lua]:740: in function <GuildLoom/UI.lua:737>"
do
    local r,e,n=fixture()
    check(r:Enabled() and not r:Listening() and #r:List()==0,"no error APIs still allows viewing reports")
    local text=r:Export()
    check(text:find(n.VERSION,1,true) and text:find("71619") and text:find("16001") and text:find("deDE")
        and text:find("modern") and not private(text),"compact system report with no names or network configuration")
    check(not r:Capture("Other/GuildLoom/UIBad.lua:58: test") and not r:Capture("NotGuildLoom/UI.lua:5: test")
        and not r:Capture("GuildLoom_Unknown/UI.lua:5: test") and #r:List()==0,"reject unrelated frames and lookalikes")
    local a=r:Capture(first,stack)
    check(a and a.source=="UI.lua:583" and a.summary=="bad argument #2 to 'SetText'" and a.id==1 and a.count==1,
        "original SetText fault matches actual client paths")
    check(a.frames[2]=="GuildLoom/UI.lua:740" and a.frames[3]=="GuildLoom/UI.lua:737","preserve allowed caller locations")
    local b=r:Capture(second)
    check(b and b.source=="AccessUI.lua:92" and b.summary=="bad argument #1 to 'ipairs' (table expected, got nil)",
        "normalize backslashes and preserve only safe expected/received types")
    e.GetServerTime=function() return 1700000010 end
    r:Capture(first)
    check(r:List()[1]==a and a.first==1700000000 and a.last==1700000010 and a.count==2 and #a.frames==3,
        "repeat moves to front, keeps better stack and both timestamps")
    local c=r:Capture("OtherModule:22: attempt to index local '"..personal.."' (a nil value)",
        '[string "@GuildLoom_Games/Chess.lua"]:148: in function "'..personal..'"')
    check(c.source=="Games/Chess.lua:148" and c.summary=="attempt to index a nil value",
        "recognize a suite caller without copying a dynamic identifier")
    local d=r:Capture("GuildLoom/ChatStyle.lua:42: "..personal.."\nLocals:\n|Hplayer:PrivateName|h",
        string.rep("[GuildLoom/Loot.lua]:20\n[GuildLoom_BiS/BiS.lua]:3\n",100))
    check(#d.frames==12 and d.summary=="Lua error" and not private(e.GuildLoomReports),"unknown text excluded from storage")
    check(#r:Export(d)<1500 and not private(r:Export(d)),"bounded plain text even with a long stack")
    check(not r:Capture({},stack) and not r:Capture(nil) and not r:Capture("No path",{}),"malformed inputs ignored")
    e.issecretvalue=function(x) return x==first end
    e.canaccessvalue=function(x) return x~=second end
    check(not r:Capture(first) and not r:Capture(second) and not r:Capture("unrelated",first) and #r:List()==4,
        "secret or inaccessible values never become keys or stack paths")
    e.issecretvalue=nil;e.canaccessvalue=nil
    n.VERSION="1.12.1"
    check(r:Capture(first).count==1 and #r:List()==5,"the same fault in a new version starts a fresh report")
    check(r:Export(a):find("1.12.0",1,true),"historical reports retain original version")
    for i=1,35 do r:Capture("GuildLoom/Plugins.lua:"..i..": stack overflow") end
    check(#r:List()==30 and r:List()[30].source=="Plugins.lua:6" and r:List()[1].source=="Plugins.lua:35","bounded history")
    r:SetEnabled(false)
    check(not r:Enabled() and not r:Capture(first) and not e.GuildLoomReports.enabled,"disabled rejects direct capture")
    local saved=e.GuildLoomReports
    local row=saved.reports[1]
    row.locals=personal;row.summary=personal;row.source=personal;row.system.style=personal
    row.frames[2]=personal
    saved.reports[2]=row
    saved.reports[3]={summary=personal,count=0}
    check(not private(r:Export(row)),"invalid fields cannot be copied from stale data")
    local restored,env=fixture({},saved)
    check(not restored:Enabled() and #restored:List()==28 and not private(env.GuildLoomReports),
        "reload deduplicates IDs and removes corrupt and unexpected fields")
    restored:Clear()
    check(#restored:List()==0 and #env.GuildLoomReports.reports==0,"clear persisted records")
end
do
    local calls,sets,args=0,0
    local function previous(...)
        calls=calls+1;args={...}
        return "prior",nil,42
    end
    local active=previous
    local r,e=fixture({
        geterrorhandler=function() return active end,
        seterrorhandler=function(f) sets=sets+1;active=f end,
        debugstack=function(level)
            assert(level==6)
            return "[GuildLoom_Reports/Reports.lua]:45: in function 'receive'"
        end,
    })
    r:Init();r:SetEnabled(true)
    check(sets==1 and r:Listening() and active~=previous,"one observer after repeated initialization")
    local a,b,c=active(first,"extra")
    check(a=="prior" and b==nil and c==42 and args[1]==first and args[2]=="extra" and calls==1 and #r:List()==1,
        "preserve handler arguments and all return values")
    active("unrelated addon")
    check(calls==2 and #r:List()==1,"collector frames never implicate unrelated addons")
    e.GetErrorCallstackHeight=function() return 3 end
    e.GetCallstackHeight=function() return 9 end
    e.debugstack=function(level) assert(level==8);return "[GuildLoom/ChatGuard.lua]:66" end
    active("secret value")
    check(r:List()[1].source=="ChatGuard.lua:66","derive original error level from client stack heights")
    e.debugstack=function() error("unavailable") end
    active(first)
    check(calls==4 and r:List()[1].count==2,"failed stack reads preserve the message and never interrupt the original handler")
    r:SetEnabled(false)
    check(not r:Listening() and active==previous,"restore original handler on disable")
    r:SetEnabled(true)
    local ours=active
    local function later(...) return ours(...) end
    active=later
    check(not r:Listening(),"disclose uncertain capture when another handler takes over")
    r:SetEnabled(false)
    active(second)
    check(active==later and calls==5 and #r:List()==2,"a later addon retains ownership while disabled")
    e.debugstack=nil
    r:SetEnabled(true);active(second)
    check(active==later and #r:List()==3 and calls==6 and r:Listening(),"reuse chained observer without recursion")
    for i=1,60 do active(second) end
    check(r:List()[1].count<=32 and calls==66,"throttle only our listener during floods")
    e.GetTime=function() return 101 end
    active(first)
    check(r:List()[1].source=="UI.lua:583","automatic capture resumes after a flood")
    local blocked=fixture({geterrorhandler=function() return previous end,seterrorhandler=function() end})
    check(not blocked:Listening(),"detect a blocked native handler change")
end
do
    local callback,owner,registered,native=nil,nil,0,0
    local registry={}
    function registry:RegisterCallback(event,fn,who)
        if event=="BugGrabber.BugGrabbed" then
            callback,owner=fn,who
            registered=registered+1
        end
    end
    function registry:UnregisterCallback(event,who)
        assert(event=="BugGrabber.BugGrabbed" and owner==who)
        callback=nil
    end
    local object={message=first,stack=stack,locals=personal,counter=47}
    local api={EventRegistry=registry,BugGrabber={GetErrorByID=function(_,id)
        if id=="table: 123" then return object end
    end},seterrorhandler=function() native=native+1 end}
    local r,e=fixture(api)
    r:SetEnabled(true)
    check(registered==1 and callback and r:Listening() and native==0,"subscribe to modern BugGrabber once without native changes")
    callback(owner,"missing")
    callback(owner,"table: 123");callback(owner,"table: 123")
    check(#r:List()==1 and r:List()[1].count==2 and not private(e.GuildLoomReports),
        "use callbacks only, ignore foreign cumulative counters and locals")
    object.source="another player"
    callback(owner,"table: 123")
    check(r:List()[1].count==2,"ignore imported errors")
    r:SetEnabled(false)
    check(not callback and not r:Listening(),"remove only our callback")
    local legacy=fixture({BugGrabber={RegisterCallback=function(_,event,fn)
        assert(event=="BugGrabber_BugGrabbed");callback=fn
    end}})
    callback("BugGrabber_BugGrabbed",{message=second})
    check(legacy:Listening() and legacy:List()[1].source=="AccessUI.lua:92","legacy CallbackHandler payload")
end
do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function prior() end
    local handler=prior
    local function accountLogin(name,guild,account)
        handler=prior
        return login(name,guild,account,nil,true,"enUS",nil,nil,nil,nil,{
            geterrorhandler=function() return handler end,
            seterrorhandler=function(f) handler=f end,
        })
    end
    local c=accountLogin("Mira North","stories")
    local ns=c.ns
    check(ns.Reports:Listening() and not ns.Access:Active(),"monitor starts before joining a network")
    handler(first)
    c.e.SlashCmdList.GUILDLOOM("errors")
    check(ns.ReportUI.window.edit:GetText()==ns.Reports:Export(ns.Reports:List()[1]) and #world.sent==0,
        "local error preview available during setup without sending anything")
    local alt=accountLogin("Mira South",nil,c:logout())
    check(alt.ns.Reports:List()[1].count==1 and alt.ns.Reports:Listening(),"account history on guildless alts")
    alt.ns.Reports:SetEnabled(false)
    local back=accountLogin("Mira North","stories",alt:logout())
    check(not back.ns.Reports:Enabled() and handler==prior,"account opt-out survives another login")
    local nextNS=back.ns
    assert(nextNS.Access:Create(nextNS.db.label,nextNS.db.guilds,nextNS.Crypto.SHA256("offline bug viewer")))
    check(not nextNS.Plugins:IsEnabled("reports"),"joining a network keeps the account opt-out")
    assert(nextNS.Plugins:SetEnabled("reports",true))
    check(nextNS.Reports:Listening() and handler~=prior,"plugin switch restores the observer")
    local polls=nextNS.Plugins.byID.polls
    polls.Open=function() error("GuildLoom_Polls/Plugin.lua:17: "..personal,0) end
    nextNS.Plugins:Open("polls")
    check(polls.failed and nextNS.Reports:List()[1].source=="Polls/Plugin.lua:17" and not private(back.e.GuildLoomReports),
        "plugin lifecycle failures recorded without echoing private text")
    assert(nextNS.Plugins:SetEnabled("reports",false))
    check(not nextNS.Reports:Listening() and handler==prior,"plugin switch releases the observer")
end
print("Local bug reports: "..checks.." checks passed (offline)")
