-- Use the production access handshake, plugin lifecycle and paced whisper
-- channels. Only WoW's group and master-looter roster are simulated below.
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function join(name,guild,saved)
    local c=login(name,guild,saved,nil,true,"enUS","Horde",nil,{region=3,pvp=true})
    c.ns.AccessUI:Close()
    return c
end
local host,peer,other=join("Mira North","Oak"),join("Jon Bright","Oak"),join("Sina South","Pine")
local a,b,c=host.ns,peer.ns,other.ns
assert(a.Access:Create("Northern Lights",{"Oak","Pine"},a.Crypto.SHA256("offline roll network")))
local key=assert(a.Access:Invite("member"))
assert(b.Access:Join(key))
assert(c.Access:Join(key))
local function enable(ns,on)
    assert(ns.Plugins:SetEnabled("rolls",on))
end
local function route(ns,guild,send,receive)
    local cfg=ns.Copy(ns.db)
    cfg.sharing[guild:lower()]={send={loot=send},receive={loot=receive}}
    assert(ns:ApplyConfig(cfg))
end
local function packets(cmd,from,to)
    local n,last=0,nil
    for _,m in ipairs(world.sent) do
        if m.prefix==a.RollSync.PREFIX then
            assert(#m.data<=240 and not m.data:find("private",1,true))
            if (not cmd or m.data:sub(1,1)==cmd) and (not from or from.full==m.sender)
                and (not to or to.full==m.target) then n,last=n+1,m end
        end
    end
    return n,last
end
local function result(ns,i)
    local r=ns.Rolls
    local d=assert(r:Drop({key="local-"..i,itemID=1100+i,item="Sword "..i,quality=4,rollID=i,
        link="private",canNeed=true,canGreed=true,master=false}))
    r:Vote(d,host.full,"need",95)
    r:Vote(d,peer.full,"greed",41)
    r:Vote(d,other.full,"pass")
    r:Finish(d,host.full,"won")
end
world:Advance(15)
check(not a.RollSync.running and not a.RollSync:SetSharing(true) and packets()==0,"plugin off means no roll traffic")
enable(a,true);enable(b,true);enable(c,true)
world:Advance(4)
check(a.RollSync.running and not a.LootCouncil.enabled and not a.RollSync:Sharing()
    and not a.RollSync:DropSharing(),"independent of Loot with both consent switches off")
result(a,1);result(b,1)
world:Advance(3)
check(packets("O")==0 and #b.RollSync:Rows()==0,"observing other players does not opt in or publish anything")
route(a,"Pine",false,true)
route(a,"Oak",false,true)
check(not a.RollSync:SetSharing(true) and not a.RollSync:SetDropSharing(true),"no consent with zero allowed guilds")
route(a,"Oak",true,true)
assert(a.RollSync:SetSharing(true))
world:Advance(16)
local rows=b.RollSync:Rows()
check(#rows==1 and rows[1].name==host.full and rows[1].won and rows[1].choice=="need" and rows[1].roll==95
    and rows[1].itemID==1101 and rows[1].shared and not rows[1].link,"only the actual sender's outcome reaches the receiver")
check(#c.RollSync:Rows()==0 and not a.RollSync:DropSharing(),"guild exclusion and separate ML consent")
route(a,"Pine",true,true)
assert(a.RollSync:SetSharing(true))
world:Advance(15)
check(#c.RollSync:Rows()==0 and packets("D",host,other)==0,"a later sharing route does not broaden prior consent")
assert(a.RollSync:SetSharing(false));assert(a.RollSync:SetSharing(true))
assert(b.RollSync:SetSharing(true))
world:Advance(7)
check(#c.RollSync:Rows()==2 and #a.RollSync:Rows()==1 and #b.RollSync:Rows()==1,"both observers send only their own rows without relaying or duplicating")
check(#a.Rolls:History()==3 and #b.Rolls:History()==3 and #c.Rolls:History()==2,
    "group observers merge matching reports once, non-observers see only the two consenting players")
local mine=a.RollSync:Rows()[1]
check(mine.name==peer.full and mine.choice=="greed" and not mine.won and mine.roll==41,"real losing roll retained")
local _,packet=packets("D",host,peer)
peer:event("CHAT_MSG_ADDON",packet.prefix,packet.data,"WHISPER",host.full)
peer:event("CHAT_MSG_ADDON",packet.prefix,packet.data,"WHISPER",other.full)
peer:event("CHAT_MSG_ADDON",packet.prefix,packet.data,"GUILD",host.full)
check(#b.RollSync:Rows()==1,"replay, forged author and public channel ignored")
world:Advance(1)
local initial=packets("D",host,peer)
local send=host.e.C_ChatInfo.SendAddonMessage
local lost,throttled=false,false
host.e.C_ChatInfo.SendAddonMessage=function(prefix,data,dist,name)
    if prefix==a.RollSync.PREFIX and name==peer.full and data:sub(1,1)=="U" then
        if not throttled then throttled=true;return 3 end
        if not lost then lost=true;return 0 end
    end
    return send(prefix,data,dist,name)
end
result(a,2);result(a,3)
world:Advance(5)
check(lost and throttled and #b.RollSync:Rows()==1,"partial batch preserves the previous snapshot")
world:Advance(15)
host.e.C_ChatInfo.SendAddonMessage=send
check(#b.RollSync:Rows()==3 and packets("D",host,peer)==initial,"missing update is recovered as an increment")
local late=join("Late Joiner","Pine")
assert(late.ns.Access:Join(key))
world:Advance(15)
check(packets(nil,late)==0 and packets("O",host,late)==0 and packets("D",host,late)==0,
    "default-off peer never subscribes and receives no result offers or rows")
enable(late.ns,true)
world:Advance(5)
check(#late.ns.RollSync:Rows()==4,"an enabled late peer catches up from the original two senders")
local guest=join("Short Visit",nil)
assert(guest.ns.Access:Join(assert(a.Access:Invite("guest",guest.full,1,true,true))))
world:Advance(12)
check(not guest.ns.Plugins:SetEnabled("rolls",true) and packets(nil,host,guest)==0,"a guest with roster access still cannot exchange rolls")

-- Only the current raid's master can send a drop. No recipient, outcome
-- or actionable native roll ID is part of the notice.
local party={host.full,peer.full}
local ml=1
for _,client in ipairs({host,peer}) do
    client.e.IsInRaid=function() return true end
    client.e.GetRaidRosterInfo=function(i) return party[i] end
    client.e.C_PartyInfo={GetLootMethod=function() return 2,nil,ml end}
end
local function drop(i)
    return {key="m:corpse:"..i,itemID=5000+i,item="Raid item",master=true,quality=4,icon=123,
        winner="private",link="private",rollID=987}
end
a.Rolls:SendDrop(drop(1))
world:Advance(2)
check(packets("M")==0,"result sharing alone never enables live ML drops")
assert(a.RollSync:SetDropSharing(true))
a.Rolls:SendDrop(drop(2))
world:Advance(2)
local transmitted,last=packets("M",host)
local live=b.Rolls.live[drop(2).key]
check(transmitted==1 and last.target==peer.full and live and live.source==host.full and live.remote
    and live.itemID==5002 and live.master and not live.winner and not live.rollID,"drop only to the same raid and network")
local original=b.Rolls.RemoteDrop
local calls=0
function b.Rolls:RemoteDrop(...) calls=calls+1;return original(self,...) end
peer:event("CHAT_MSG_ADDON",last.prefix,last.data,"WHISPER",host.full)
ml=2
peer:event("CHAT_MSG_ADDON",last.prefix,(last.data:gsub("corpse:2","corpse:3")),"WHISPER",host.full)
a.Rolls:SendDrop(drop(4))
world:Advance(2)
check(calls==0 and packets("M",host)==1,"replays and former master looters rejected")
ml=1
a.Rolls:SendDrop(drop(5));party[2]=nil
world:Advance(2)
check(packets("M",host)==1,"targets are rechecked if the roster changes while queued")
party[2]=peer.full
a.Rolls:SendDrop(drop(6));assert(a.RollSync:SetDropSharing(false))
world:Advance(2)
check(packets("M",host)==1 and a.RollSync:Sharing(),"turning off drops cancels the queued alert alone")

route(a,"Oak",true,false)
world:Advance(16)
enable(a,false);enable(a,true)
assert(a.RollSync:SetDropSharing(true))
a.Rolls:SendDrop(drop(7))
world:Advance(5)
check(packets("M",host)==2 and #a.RollSync:Rows()==0,"send-only ML discovers listeners without enabling incoming results")
assert(a.RollSync:SetDropSharing(false))
route(a,"Oak",true,true)
world:Advance(15)
route(b,"Oak",true,false)
check(#b.RollSync:Rows()==0,"receive settings immediately hide cached results")
route(b,"Oak",true,true)
world:Advance(15)
check(#b.RollSync:Rows()==3,"restoring a route brings back the authenticated history")
assert(a.Ranks:Assign(peer.full,"trial"))
world:Advance(12)
check(not b.RollSync.running and #a.RollSync:Rows()==0 and #b.RollSync:Rows()==0,
    "revoking the rank permission stops traffic and hides cached rows in both directions")
assert(a.Ranks:Assign(peer.full,"member"))
world:Advance(12)
check(b.RollSync.running and #a.RollSync:Rows()==1 and #b.RollSync:Rows()==3,"permission restoration respects the prior opt-in")
result(a,4)
local prior=packets(nil,host)
enable(a,false)
world:Advance(14)
check(not a.RollSync.running and packets(nil,host)==prior and #b.RollSync:Rows()==3,"disable stops pending history, live notices and subscription traffic")
enable(a,true)
world:Advance(6)
check(a.RollSync:Sharing() and #b.RollSync:Rows()==4,"re-enable catches up after interrupted publishing")
local alt=join("Mira Alt",nil,host:logout())
world:Advance(12)
check(not alt.ns.RollSync:Sharing() and not alt.ns.RollSync:DropSharing() and packets("D",alt)==0,
    "sharing is specific to the character, including a guildless alt")
assert(alt.ns.RollSync:SetSharing(true))
world:Advance(4)
check(packets("D",alt)==0 and packets("U",alt)==0,"an opted-in alt cannot relay the main's results")
host=join("Mira North","Oak",alt:logout());a=host.ns
world:Advance(16)
check(a.RollSync:Sharing() and #b.RollSync:Rows()==4,"reconnecting preserves consent without double-counting")
for i=5,72 do result(a,i) end
world:Advance(36)
local capped=b.RollSync:Rows()
check(#capped==64 and capped[1].itemID==1172 and capped[64].itemID==1109,
    "large sessions retain the newest 64 results in numeric order even within the same second")
local old=packets("D",host,peer)
result(a,73)
world:Advance(7)
capped=b.RollSync:Rows()
check(#capped==64 and capped[1].itemID==1173 and capped[64].itemID==1110 and packets("D",host,peer)==old,
    "eviction at capacity still uses one incremental row")
result(a,74)
assert(a.RollSync:SetSharing(false))
world:Advance(4)
check(b.RollSync:Rows()[1].itemID==1173,"stopping consent cancels unsent results")
-- Stored peer entries compete for one bounded history, without forcing a
-- new full upload on every heartbeat just because the cache is full.
local store=b.Rolls.db.rollInbox
local template=store[host.full:lower()]
for i=1,40 do
    local v=b.Copy(template)
    v.name="Former "..i
    for _,row in ipairs(v.rows) do row.name=v.name end
    store[v.name:lower()]=v
end
enable(b,false);enable(b,true)
local total=0
for _,v in pairs(store) do total=total+#v.rows end
check(total<=2048 and store[host.full:lower()].revision==template.revision,"bounded aggregate history preserves revision metadata")
assert(a.RollSync:SetSharing(true))
world:Advance(36)
old=packets("D",host,peer)
result(a,75)
world:Advance(6)
check(b.RollSync:Rows()[1].itemID==1175 and packets("D",host,peer)==old,
    "a reduced baseline still accepts incremental updates without a full refresh")
assert(b.Access:Leave())
check(not b.RollSync.running and #b.RollSync:Rows()==0,"leaving stops sync and hides cached rows")
assert(b.Access:Create("Other network",{"Oak","Pine"},b.Crypto.SHA256("fresh roll network")))
enable(b,true)
check(not b.RollSync:Sharing() and #b.RollSync:Rows()==0,"fresh network has no previous history or consent")
print("Roll synchronization: "..checks.." checks passed (offline)")
