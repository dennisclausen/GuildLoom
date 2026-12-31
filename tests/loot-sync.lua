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
check(#b.BiS:Rows()==10,"re-enable sync")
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
check(alt.ns.Access.account.id~=old and #alt.ns.Loot:History()==0 and #alt.ns.BiS:Rows()==0,"no cross-network leakage")
print("Loot synchronization: "..checks.." checks passed (offline)")
