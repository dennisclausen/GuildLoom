-- Owner changes propagate over the real Access whispers, never guild chat.
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local owner=login("Owner","Alpha")
local A,P=owner.ns.Access,owner.ns.GuildPolicy
assert(A:Create("My network",{"Alpha","Beta","Gamma"},owner.ns.Crypto.SHA256("fixture")))
local a=A.account
local key,id,channel,revision=A.key,a.id,a.channel,a.policyRevision
assert(a.discovery and not a.revokeOnLeave and revision==1)
for _,bad in ipairs({{},{"Beta","Gamma"},{"Alpha"," alpha "},{"Alpha","a|b"},{"Alpha",false},
    {"Alpha",extra="gamma"},{"Alpha",string.rep("g",65)}}) do
    assert(not P:Set(bad,true,true))
end
assert(not P:Set({"Alpha"},"yes",false))
assert(a.policyRevision==revision and #a.guilds==3 and A:Active(),"invalid edits are atomic")
assert(P:Set({"Gamma","Beta","Alpha"},true,false))
assert(a.policyRevision==revision,"cosmetic reordering does not publish an update")

local member=login("Member","Gamma")
local B,Q=member.ns.Access,member.ns.GuildPolicy
assert(B:Join(assert(A:Invite("member"))))
local away=login("Away","Beta")
assert(away.ns.Access:Join(assert(A:Invite("member"))))
local offline=away:logout()
local b=B.account
local c=member.ns.Copy(member.ns.db)
c.sharing.alpha={send={zone=false},receive={}}
c.sharing.beta={send={},receive={roster=false}}
c.chatLabel="Team"
assert(member.ns:ApplyConfig(c))
world:Advance(15)
assert(A:Peer(member.full) and B:Peer(owner.full))
assert(not Q:Set({"Gamma"},false,true))
assert(P:Set({"New","Gamma","Alpha"},false,false))
assert(table.concat(a.guilds,",")=="Alpha,Gamma,New" and table.concat(a.guildSlots,",")=="1,3,0")
assert(a.policyRevision==revision+1 and a.id==id and a.channel==channel and A.key==key)
world:Advance(20)
assert(b.policyRevision==a.policyRevision and not b.discovery)
assert(table.concat(b.guildSlots,",")=="1,3,0" and table.concat(member.ns.db.guilds,",")=="Alpha,Gamma,New")
assert(b==B.account and b.home=="Gamma" and B.key==key and not member.ns:Allows("Alpha","zone","send"))
assert(member.ns.db.chatLabel=="Team" and A:Peer(member.full) and B:Peer(owner.full))
away=login("Away","Beta",offline)
world:Advance(20)
local returning=away.ns.Access
assert(returning:Active() and returning.key==key and returning.account.policyRevision==a.policyRevision)
assert(returning.account.home=="Alpha" and not away.ns:GuildName("Beta"),"offline removal preserves access with a valid home")
away:logout()

-- A genuine peer with another role, another session, malformed slot metadata
-- and incomplete snapshots all leave the current revision unchanged.
local peer=B:Peer(owner.full)
local nextRevision=b.policyRevision+1
local function receive(raw,session)
    Q:Receive(peer,{"I",b.id,tostring(nextRevision),session or peer.session,"1","1",
        member.ns.Crypto.Encode(raw:sub(1,2).."My network\031"..raw:sub(3))})
end
local snapshot="1101Alpha\03103Gamma"
receive(snapshot,"stale")
peer.role="officer"
receive(snapshot)
peer.role="admin"
for _,raw in ipairs({"1101Alpha\03101Gamma","1101Alpha\03133Gamma","1100Alpha\03103Gamma","1101Other\03103Gamma",
    "1101Alpha\03103alpha","1101Alpha\03103A|B","1101"}) do receive(raw) end
assert(b.policyRevision==nextRevision-1 and #b.guilds==3 and not b.revokeOnLeave)

-- Exercise the largest list, spanning many 240-byte whispers, out of order.
local names={"Alpha","Gamma"}
for i=3,32 do names[i]=string.format("%02d",i)..string.rep("y",62) end
assert(P:Set(names,true,false))
local i=#world.sent
world:Advance(22)
local parts={}
for n=i+1,#world.sent do
    local m=world.sent[n]
    if m.sender==owner.full and m.target==member.full and m.prefix=="GLA4" and m.data:match("^I|") then
        assert(#m.data<=240)
        local part=assert(tonumber(m.data:match("^I|%x+|%d+|%x+|(%d+)|")))
        parts[part]=m.data
    end
end
assert(#parts>=15 and #b.guilds==32 and b.guilds[32]==names[32] and b.discovery)
peer=assert(B:Peer(owner.full))
local function replay(n)
    local f={}
    for field in parts[n]:gmatch("[^|]+") do f[#f+1]=field end
    f[3],f[4]=tostring(b.policyRevision+1),peer.session
    Q:Receive(peer,f)
end
local before=b.policyRevision
local liveSession,db=B.session,member.ns.db
local refresh=member.ns.AccessUI.Refresh
member.ns.AccessUI.Refresh=function() error("duplicate settings must not disturb ongoing UI edits") end
for n=#parts,2,-1 do replay(n) end
replay(2)
assert(b.policyRevision==before,"no partial commit")
replay(1)
assert(b.policyRevision==before+1)
nextRevision=b.policyRevision
receive(snapshot)
nextRevision=before
receive(snapshot)
assert(b.policyRevision==before+1 and #b.guilds==32,"old revision ignored")
assert(B.session==liveSession and member.ns.db==db,"no reconnect on a revision-only update")
member.ns.AccessUI.Refresh=refresh

-- Fall back to the remaining current guild when the old home is removed.
member.guild="New"
assert(P:Set({"Alpha","New","Beta"},false,false))
assert(P:Set({"Alpha","New","Beta"},true,false))
assert(table.concat(a.guildSlots,",")=="1,0,0","removed slots stay retired")
world:Advance(25)
assert(b.home=="New" and B:Active() and b.policyRevision==a.policyRevision)
assert(not member.ns:Allows("Beta","roster","receive"),"re-adding a guild preserves opt-outs")

-- A listed main is protected against zoning, nil APIs, guild transfers and
-- short absences. Guildless alts never make departure decisions.
assert(P:Set(a.guilds,true,true))
world:Advance(12)
assert(b.mustBelong and b.revokeOnLeave and B:Active())
local personal,guest=login("Personal",nil),login("Guest",nil)
personal.e.IsInGuild=function() return false end
guest.e.IsInGuild=personal.e.IsInGuild
assert(personal.ns.Access:Join(assert(A:Invite("personal",personal.full))))
assert(guest.ns.Access:Join(assert(A:Invite("guest",guest.full,0,false,false))))
member.guild=nil
world:Advance(37)
assert(B:Active(),"unknown guild API is not evidence")
assert(personal.ns.Access:Active() and not personal.ns.Access.account.mustBelong and guest.ns.Access:Active(),
    "personal guildless invitations and guests are never treated as departures")
personal:logout()
guest:logout()
member.e.IsInGuild=function() return member.guild~=nil end
world:Advance(15)
member.guild="Beta"
world:Advance(3)
assert(B:Active(),"switch between listed guilds")
local alt=login("Alt",nil,member:logout())
alt.e.IsInGuild=function() return false end
world:Advance(34)
assert(alt.ns.Access:Active() and not b.suspended)
member=login("Member",nil,alt:logout())
member.e.IsInGuild=function() return false end
world:Advance(34)
assert(not member.ns.Access:Active() and b.suspended,"stable departure suspends without erasing keys")
alt=login("Alt","Beta",member:logout())
assert(not alt.ns.Access:Active() and not alt.ns.GuildPolicy:CanRestore(b))
member=login("Member","Beta",alt:logout())
world:Advance(4)
assert(member.ns.Access:Active() and member.ns.Access.key==key and not b.suspended,"main can restore the same account")
print("Guild policy: owner updates, stable slots, bounded sync and main-only suspension passed")
