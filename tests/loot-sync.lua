-- Two real GL4 clients and a third observer. No network APIs outside the
-- game's simulated whisper channel. Exercise the production plugin loader.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local function join(name,guild,account,locale)
    local c=login(name,guild,account,nil,true,locale or "enUS","Horde",nil,{region=3,pvp=true})
    c.ns.AccessUI:Close()
    return c
end
local officer=join("Mira North","stories")
local peer=join("Mira South","ZDF Fernsehgarten",nil,"deDE")
local a,b=officer.ns,peer.ns
assert(a.Access:Create(a.db.label,a.db.guilds,a.Crypto.SHA256("offline loot")))
local invite=assert(a.Access:Invite("member"))
assert(b.Access:Join(invite))
assert(a.Plugins:SetEnabled("loot",true))
assert(b.Plugins:SetEnabled("loot",true))
world:Advance(14)
check(a.Loot:Can("publish") and not b.Loot:Can("publish"),"network publishing is officer only")
check(a.LootCouncil.enabled and a.BiS.enabled and not a.LootCouncil:Available(),"optional native dependency")
local function received(c)
    local count=0
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLML1" and m.target==c.full then
            assert(#m.data<=240 and not m.data:find("private",1,true))
            count=count+1
        end
    end
    return count
end
local function import(ns,n,rank)
    local lines={"type;character_name;item_id;item_name;spec;sort_order;note"}
    for i=1,n do
        lines[#lines+1]="wishlist;Mira South;"..(10000+i)..";Schwert der Gärten;Fire;"..rank..";private"
    end
    local draft=assert(ns.BiS:Preview(table.concat(lines,"\n")))
    assert(ns.BiS:Apply(draft))
end
import(a,25,2)
world:Advance(3)
check(received(peer)==0 and #b.BiS:Rows()==0,"no data transfer on local import")
local raid=assert(a.Features:AddRaidEvent("Raid","2023-11-14 22:30","OG",120))
check(a.Loot:Events()[1].title=="Raid" and a.Loot:SelectEvent(raid.id),"link a real UTC raid")
local row={id="1700000000-1",name=peer.full,itemID=10001,item="|Hitem:10001|h[Blade]|h",
    time=1700000000,boss="Onyxia",class="MAGE",response="private",note="private"}
check(a.Loot:Record(row,"award") and not a.Loot:Record(row,"import"),"live award and later import deduplicated")
check(a.Loot:History()[1].event==raid.id and a.Loot:Previous(peer.full,10001):find("1×",1,true),"linked award and previous count")
check(not b.Loot:Publish("history"),"member cannot publish even to local guild")
check(a.Loot:Publish("history") and a.Loot:Publish("bis"),"explicit independent publications")
world:Advance(15)
check(received(peer)>0 and #b.BiS:Rows()==25 and #b.Loot:History()==1,"both complete snapshots arrive")
local shared=b.Loot:History()[1]
check(shared.shared and shared.issuer==officer.full and shared.response=="" and shared.item=="Blade"
    and not shared.note and shared.event==raid.id,"sanitized shared record, origin and event")
check(b.Loot:Stats(b.Loot:History())[1].name==peer.full and b.Loot:Stats(b.Loot:History())[1].count==1,"stats")
check(b.BiS:Priority(peer.full,10001) and b.BiS:Rows()[1].note=="" and b.BiS:Rows()[1].rank==2,"shared priority without private notes")
check(not a.LootCouncil.db.publication.data:find("private",1,true) and not a.BiS.db.publication.data:find("private",1,true),"private fields absent on wire")
local count=received(peer)
world:Advance(65)
check(received(peer)<=count+4,"completed transfers use only revision announcements")
check(not b.BiS:Export(b.Loot:LocalHistory()),"received loot is not exported")
local csv,_,total=a.BiS:Export(a.Loot:LocalHistory())
check(total==1 and csv:find(peer.full,1,true) and csv:find(row.id,1,true),"TMB export keeps real character and assignment ID")
-- Drop part two, deliver later parts, and recover the gap on a retry.
local send=officer.e.C_ChatInfo.SendAddonMessage
local lost,packets=false,0
officer.e.C_ChatInfo.SendAddonMessage=function(prefix,data,...)
    if prefix=="GLML1" and data:match("^D|%x+|b|") then packets=packets+1 end
    if prefix=="GLML1" and data:match("^D|%x+|b|%d+|2|") and not lost then lost=true;return 0 end
    return send(prefix,data,...)
end
import(a,27,3);assert(a.Loot:Publish("bis"))
world:Advance(5)
check(lost and #b.BiS:Rows()==25 and b.BiS:Rows()[1].rank==2,"incomplete replacement preserves last complete list")
-- An unrelated toggle or cycling Loot must not discard partial BiS transfers.
assert(b.Plugins:SetEnabled("polls",false))
assert(b.Plugins:SetEnabled("loot",false))
assert(b.Plugins:SetEnabled("loot",true))
world:Advance(15)
check(#b.BiS:Rows()==27 and b.BiS:Rows()[1].rank==3,"missing part retried")
check(packets==math.ceil(#a.BiS.db.publication.data/144)+1,"only the missing packet is sent twice")
officer.e.C_ChatInfo.SendAddonMessage=send
peer.locked=true
assert(a.Loot:Withdraw("bis"))
world:Advance(4)
check(#b.BiS:Rows()==27,"locked client does not receive messages")
peer.locked=false
world:Advance(70)
check(#b.BiS:Rows()==0 and #b.Loot:History()==1,"withdrawn list clears independently after recovery")
check(not next(b.BiS.db.inbox) and b.BiS.db.withdrawn[officer.full:lower()],"withdrawal releases the publisher slot")
for i=1,8 do
    local n="Former "..i
    b.BiS.db.inbox[n:lower()]={owner=n,home="stories",version=1,rows={{}}}
end
local publisher=b.Loot.Publisher
function b.Loot:Publisher(name,kind)
    if name and name:match("^Former ") then return kind~="bis" end
    return publisher(self,name,kind)
end
local guest=join("Mira Guest",nil)
assert(guest.ns.Access:Join(assert(a.Access:Invite("guest",guest.full,1,true,true))))
world:Advance(18)
check(not guest.ns.Plugins:Active() and received(guest)==0,"even roster-enabled guests cannot receive loot")
local cfg=b.Copy(b.db)
cfg.sharing.stories={send={},receive={loot=false}}
assert(b:ApplyConfig(cfg))
check(#b.Loot:History()==0 and b.Loot:Previous(peer.full,10001)=="–","receive permission hides cached loot and clears lookup")
cfg.sharing.stories.receive.loot=true
assert(b:ApplyConfig(cfg))
world:Advance(14)
check(#b.Loot:History()==1,"receive restored")
local late=join("Late Recruit","stories")
assert(late.ns.Access:Join(invite))
world:Advance(18)
-- The publisher cannot know the recipient's plugin choice. An offer
-- contains only a revision and length. No history should be requested.
local offered,requested,delivered=false,false,false
for _,m in ipairs(world.sent) do
    if m.prefix=="GLML1" and m.data:match("^%u|%x+|h|") then
        local cmd=m.data:sub(1,1)
        if m.target==late.full and cmd=="O" then offered=true end
        if m.sender==late.full and cmd:match("[QPR]") then requested=true end
        if m.target==late.full and cmd:match("[DU]") then delivered=true end
    end
end
check(offered and not requested and not delivered and not late.ns.LootCouncil.enabled
    and not late.ns.LootCouncil.db and #late.ns.Loot:History()==0,"default-off Loot ignores offers without transferring or storing awards")
assert(late.ns.Plugins:SetEnabled("loot",true))
world:Advance(67)
check(#late.ns.Loot:History()==1 and #late.ns.BiS:Rows()==0,"late arrivals get the last publication only")
local fake="O|"..b.db.network.."|h|1700000200|0|"
peer:event("CHAT_MSG_ADDON","GLML1",fake,"WHISPER",late.full)
peer:event("CHAT_MSG_ADDON","GLML1",fake,"GUILD",officer.full)
check(#b.Loot:History()==1,"no forged or public withdrawal")
assert(a.Access:Officer(peer.full,true))
world:Advance(5)
check(b.Loot:Can("publish") and not b.Loot:Publish("history"),"no relay of another officer's records")
assert(b.Plugins:SetEnabled("bis",false))
import(a,10,1);assert(a.Loot:Publish("bis"))
world:Advance(8)
check(not b.BiS.enabled and not b.BiS.db and #b.BiS:Rows()==0,"independent disable")
assert(b.Plugins:SetEnabled("bis",true))
world:Advance(67)
check(#b.BiS:Rows()==10,"re-enable sync frees publisher slots after category access is lost")
b.Loot.Publisher=publisher
peer.e.SlashCmdList.GUILDLOOM("loot")
check(b.LootUI.window:IsShown() and b.LootUI.tab=="history","command opens real history")
peer.e.SlashCmdList.GUILDLOOM("tmb")
check(b.LootUI.window:IsShown() and b.LootUI.tab=="bis","command opens real import data")
local alt=join("Mira Wing",nil,peer:logout())
check(#alt.ns.Loot:History()==1 and #alt.ns.BiS:Rows()==10 and not alt.ns.Loot:Can("publish"),"alt inherits records but not officer abilities")
local routes=a.Copy(a.db)
routes.sharing["zdf fernsehgarten"]={send={loot=false},receive={}}
assert(a:ApplyConfig(routes))
local ok,warning=a.Loot:Withdraw("bis")
check(ok and warning:find("Disabled routes",1,true) and not a.Loot:Published("bis"),"withdrawal warns when a route is disabled")
local old=alt.ns.Access.account.id
assert(alt.ns.Access:Leave())
check(#alt.ns.Loot:History()==0 and not alt.ns.Plugins:Active(),"leave closes access to separate databases")
local nextHost=join("Mira Center","stories")
assert(nextHost.ns.Access:Create("Other network",a.db.guilds,a.Crypto.SHA256("different network")))
assert(alt.ns.Access:Join(assert(nextHost.ns.Access:Invite("personal",alt.full))))
world:Advance(10)
assert(alt.ns.Plugins:SetEnabled("loot",true))
check(alt.ns.Access.account.id~=old and #alt.ns.Loot:History()==0 and #alt.ns.BiS:Rows()==0,"no cross-network leakage")

-- A fresh network for the opt-in workflow. The other guild is deliberately
-- excluded at confirmation, then re-enabled in Sharing during the raid.
world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local host=join("Paula North","stories")
local raider=join("Paula East","stories")
local outside=join("Paula West","ZDF Fernsehgarten")
local h,r=host.ns,raider.ns
assert(h.Access:Create(h.db.label,h.db.guilds,h.Crypto.SHA256("automatic loot")))
local key=assert(h.Access:Invite("member"))
assert(r.Access:Join(key))
assert(outside.ns.Access:Join(key))
assert(h.Plugins:SetEnabled("loot",true))
assert(r.Plugins:SetEnabled("loot",true))
assert(outside.ns.Plugins:SetEnabled("loot",true))
world:Advance(15)
local function award(i,source)
    local record=h.Copy(row)
    record.name,record.time=raider.full,1699990000+i
    record.id,record.instance=tostring(record.time).."-1","Blackrock Spire"
    record.votes,record.gear="private","private"
    assert(h.Loot:Record(record,source or "award"))
end
local function share(home,enabled)
    local config=h.Copy(h.db)
    config.sharing[home]={send={loot=enabled},receive={}}
    assert(h:ApplyConfig(config))
end
local function traffic(cmd)
    local n=0
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLML1" and m.data:match("^"..cmd.."|%x+|h|") and m.target==raider.full then n=n+1 end
    end
    return n
end
local function size() return #r.Loot:History() end
local function published() return h.LootCouncil.db.publication end
check(not h.LootSync:AutoHistory() and not r.LootSync:SetAutoHistory(true),"consent defaults off and requires publishing permission")
share("zdf fernsehgarten",false)
share("stories",false)
check(not h.LootSync:SetAutoHistory(true),"cannot arm without a loot destination")
share("stories",true)
assert(h.LootSync:SetAutoHistory(true))
world:Advance(4)
check(h.LootSync:AutoHistory() and not published() and received(raider)==0,"armed before the first drop without publishing an empty list")
for i=1,36 do award(i,"import") end
world:Advance(1)
check(not published() and size()==0,"bulk import waits for the batch")
world:Advance(10)
check(size()==36 and traffic("O")==1 and traffic("D")==math.ceil(#published().data/144),"one complete initial snapshot")
check(not published().data:find("private",1,true) and not h.BiS.db.publication,"no raw votes, responses, notes or automatic BiS")
share("zdf fernsehgarten",true)
local firstVersion=published().version
assert(h.LootSync:SetAutoHistory(true))
world:Advance(5)
check(published().version==firstVersion and not published().audience["zdf fernsehgarten"],"restart and idempotent enable cannot widen consent or republish unchanged data")
local full=traffic("D")
local original=host.e.C_ChatInfo.SendAddonMessage
local throttled=false
host.e.C_ChatInfo.SendAddonMessage=function(prefix,data,...)
    if prefix=="GLML1" and data:match("^U|") and not throttled then throttled=true;return 3 end
    return original(prefix,data,...)
end
award(37)
world:Advance(6)
check(throttled and traffic("U")==1 and traffic("D")==full and size()==37,"a live award needs just one delta after throttling")
check(r.Loot:History()[1].time==1699990037 and r.Loot:History()[37].time==1699990001,"delta preserves the entire baseline in newest-first order")
local dropped=false
host.e.C_ChatInfo.SendAddonMessage=function(prefix,data,...)
    if prefix=="GLML1" and data:match("^U|%x+|h|%d+|2|") and not dropped then dropped=true;return 0 end
    return original(prefix,data,...)
end
for i=38,44 do award(i) end
world:Advance(5)
check(dropped and size()==37,"a partial delta does not replace complete history")
world:Advance(12)
check(size()==44 and traffic("D")==full,"lost delta chunk recovers without a full history")
host.e.C_ChatInfo.SendAddonMessage=original
check(received(outside)==0 and #outside.ns.Loot:History()==0,"a newly enabled route never receives opted-in history")
local legacy=raider.e.C_ChatInfo.SendAddonMessage
raider.e.C_ChatInfo.SendAddonMessage=function(prefix,data,...)
    if prefix=="GLML1" and data:match("^P|") then return 0 end -- simulate a pre-1.21 sender ignoring P
    return legacy(prefix,data,...)
end
award(45)
world:Advance(20)
raider.e.C_ChatInfo.SendAddonMessage=legacy
check(size()==45 and traffic("D")>full,"fallback to a full snapshot from an older sender")
local frozen=published().version
assert(h.LootSync:SetAutoHistory(false))
award(46)
world:Advance(7)
check(size()==45 and published().version==frozen,"turning off freezes the last publication")
assert(h.LootSync:SetAutoHistory(true))
world:Advance(13)
check(size()==46 and #outside.ns.Loot:History()==46,"confirming again includes newly chosen routes and catches up")
local newcomer=join("Paula Late","stories")
assert(newcomer.ns.Access:Join(key))
assert(newcomer.ns.Plugins:SetEnabled("loot",true))
world:Advance(15)
check(#newcomer.ns.Loot:History()==46,"late joiner receives a complete current history")
award(47)
assert(h.Plugins:SetEnabled("loot",false))
local before=received(raider)
world:Advance(65)
check(not h.LootSync:AutoHistory() and not h.LootSync:SetAutoHistory(true) and size()==46
    and received(raider)==before,"disabling cancels pending updates, periodic offers and controls")
assert(h.Plugins:SetEnabled("loot",true))
world:Advance(10)
check(h.LootSync:AutoHistory() and size()==47,"re-enable catches up after interrupted publishing")
share("stories",false)
share("zdf fernsehgarten",false)
award(48)
world:Advance(8)
check(size()==47 and h.LootSync:AutoStatus()==h.L["Sync paused"],"sharing is rechecked at publication time")
share("stories",true)
world:Advance(8)
check(size()==48 and #outside.ns.Loot:History()==47,"only restored destinations catch up")
local paused=join("Paula Alt",nil,host:logout())
world:Advance(8)
check(paused.ns.LootSync:AutoConfigured(),"alt import UI can warn about its main's sharing configuration")
paused.ns.LootUI:Open("rclc")
check(paused.ns.LootUI.window.raid.warning:GetText()==paused.ns.L["Your main will sync this character’s awards and imports when eligible."],
    "alt sees warning before importing")
paused.ns.LootUI:Close()
check(not paused.ns.LootSync:AutoHistory() and not paused.ns.LootSync:SetAutoHistory(true)
    and not paused.ns.LootSync:SetAutoHistory(false) and received(paused)==0,"alt cannot publish or change the main's consent")
host=join("Paula North","stories",paused:logout())
h=host.ns
world:Advance(16)
check(h.LootSync:AutoHistory() and size()==48,"the original main retains consent across login")
award(49)
assert(h.Loot:Withdraw("history"))
award(50)
world:Advance(9)
check(size()==0 and not h.LootSync:AutoHistory() and published().data=="","withdrawal cancels pending and future automatic publications")
-- Rank policy may change without toggling the plugin or reconnecting.
assert(h.Access:Officer(raider.full,true))
world:Advance(8)
local issued=h.Copy(row)
issued.name=raider.full
assert(r.Loot:Record(issued,"award"))
assert(r.LootSync:SetAutoHistory(true))
world:Advance(8)
local revision=r.LootCouncil.db.publication.version
check(#h.LootSync:Rows("history")==1,"promoted main can opt in")
assert(h.Access:Officer(raider.full,false))
world:Advance(8)
issued.id="1700000000-2"
assert(r.Loot:Record(issued,"award"))
world:Advance(5)
check(r.LootSync:AutoStatus()==r.L["Sync paused"] and r.LootCouncil.db.publication.version==revision
    and #h.LootSync:Rows("history")==0,"demotion hides cached rows and blocks publication without disabling the plugin")
assert(h.Access:Officer(raider.full,true))
world:Advance(12)
check(#h.LootSync:Rows("history")==2,"only a restored permission resumes pending drops")
assert(r.Access:Leave())
check(not r.LootSync:AutoHistory() and not r.LootSync.running,"leaving the network stops the worker")
local separate=join("Paula Third","stories")
assert(separate.ns.Access:Create("Unrelated",h.db.guilds,h.Crypto.SHA256("unrelated network")))
assert(r.Access:Join(assert(separate.ns.Access:Invite("member"))))
check(not r.LootCouncil.enabled,"opting into Loot in one network never opts in elsewhere")
assert(r.Plugins:SetEnabled("loot",true))
world:Advance(8)
check(not r.LootSync:AutoConfigured() and not r.LootSync:AutoHistory() and not r.LootCouncil.db.autoHistory and not r.LootCouncil.db.publication,
    "consent and publications never follow the account to a different network")
-- Seed the full saved history, then award while the initial transfer is
-- still in flight. The receiver must finish it and apply one small update.
for i=51,1000 do
    local record=h.Copy(row)
    record.name,record.time=host.full,1699990000+i
    record.id=tostring(record.time).."-1"
    h.LootCouncil.db.awards[record.id]=record
end
assert(h.LootSync:SetAutoHistory(true))
world:Advance(5)
local target=newcomer.ns.LootCouncil.db
check(not target.inbox[host.full:lower()],"large history stays invisible while incomplete")
award(1001)
world:Advance(3)
check(h.LootSync.delta and #h.LootSync.delta.data<=144,"evicting the oldest award at the cap still needs only one chunk")
world:Advance(70)
local latest=target.inbox[host.full:lower()]
check(latest and latest.version==published().version and #latest.rows==1000
    and latest.rows[1].time==1699991001 and latest.rows[1000].time==1699990002,
    "last drop arrives after the in-flight full transfer without stale or duplicated rows")
-- Long labels can hit the packet cap before the 1,000-row local cap.
-- Manual publication must stay all-or-nothing. Auto publishes a rolling
-- window of whole, newest rows, reports the count and keeps taking drops.
assert(h.LootSync:SetAutoHistory(false))
local awards=h.LootCouncil.db.awards
for _,item in pairs(awards) do
    item.instance,item.boss=string.rep("i",32),string.rep("b",30)
    item.item="["..string.rep("x",50).."]"
end
local oldVersion=published().version
check(not h.Loot:Publish("history") and published().version==oldVersion,"manual oversize publication remains atomic")
assert(h.LootSync:SetAutoHistory(true))
world:Advance(3)
local _,breaks=published().data:gsub("\n","")
local retained=breaks+1
check(retained>0 and retained<1000 and #published().data<=144*1024 and #h.Loot:LocalHistory()==1000
    and h.LootSync:AutoStatus()==string.format(h.L["Auto-sync · newest %d of %d"],retained,1000),
    "automatic oversize publication reports the exact retained count and preserves the local history")
world:Advance(145)
latest=target.inbox[host.full:lower()]
check(latest.version==published().version and #latest.rows==retained and latest.rows[1].time==1699991001,
    "complete newest rows reach the peer within the packet limit")
local nextDrop=h.Copy(awards["1699991001-1"])
nextDrop.time,nextDrop.id=1699991002,"1699991002-1"
assert(h.Loot:Record(nextDrop,"award"))
world:Advance(7)
latest=target.inbox[host.full:lower()]
check(h.LootSync.delta and #h.LootSync.delta.data<=288 and latest.version==published().version
    and #latest.rows==retained and latest.rows[1].time==1699991002 and latest.rows[retained].time==1699991003-retained,
    "further long drops still sync incrementally after hitting the byte cap")
print("Loot synchronization: "..checks.." checks passed (offline)")
