-- Production membership, verified addon whispers, roster and action gates.
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local checks=0
local function check(x,msg) checks=checks+1;assert(x,msg) end
local function player(name,guild,saved)
    local c=login(name,guild,saved,nil,true,nil,"Horde",nil,{region=3,pvp=true})
    c.e.GetGuildInfo=function() return guild,"Recruit",8 end
    return c
end
local host=player("Mira North","Moonwatch")
local sender=player("Zara East","Wild Hearth")
local member=player("Aria West","Moonwatch")
local ns=host.ns
local a,r=ns.Access,ns.Ranks
assert(a:Create("Northern Lights",{host.guild,sender.guild},ns.Crypto.SHA256("offline network rank integration")))
local invitation=assert(a:Invite("member"))
assert(sender.ns.Access:Join(invitation))
assert(member.ns.Access:Join(invitation))
world:Advance(16)
local s,m=sender.ns.Ranks,member.ns.Ranks
check(a:Peer(sender.full) and a:Peer(member.full),"both guilds online")
check(#r:List()==7 and #r.permissions==23 and #r:Members()==3,"all ranks and verified mains")
check(not r:For("Stranger Moon") and r:For().id=="owner" and r:For(member.full).id=="member","only confirmed members")
check(not m:Create("Imposter") and not m:Assign(sender.full,"officer"),"member cannot grant permissions")
check(not r:Create("  "..r.byID.member.name.." ") and not r:Create("a|b") and not r:Create(string.rep("x",25)),"validate custom names")
local ok,_,id=r:Create("Raidteam")
check(ok and id=="r1","create reusable rank")
local d=ns.Copy(r.byID[id])
d.name="Räuber";d.color="EEC032";d.icon="events";d.animation="officer";d.sound="on"
d.permissions.plugin_games=false;d.permissions.craft=false;d.permissions.chat=false
d.permissions.zone=false;d.permissions.events=false;d.permissions.invite=true
assert(r:Save(id,d))
check(not r:SetDefault(id),"a privileged rank cannot be given to new arrivals automatically")
check(not r:Move("owner",1) and not r:Move("guest",-1) and not r:Delete("member"),"built-in roles remain")
assert(r:Move(id,-1))
assert(r:Assign(sender.full,"officer"))
assert(r:Assign(member.full,id))
check(m:For().id=="member","assignment is not a local guess")
world:Advance(14)
check(m.policy.rev==r.policy.rev and s.policy.rev==r.policy.rev,"direct owner snapshots arrive")
check(m:For().id==id and m:For().name=="Räuber" and m:For().color=="eec032"
    and m:For().sound=="on" and m:For().animation=="officer","UTF-8 and appearance preserved")
check(m:For(sender.full).id=="officer" and s:For(member.full).id==id,"same view across guilds")
check(not member.ns.Plugins:IsEnabled("games") and member.ns.Plugins:IsEnabled("craft"),"plugin state follows policy")
check(member.ns.Access:Invite("member") and not member.ns.Access:Can("manage")
    and not member.ns.Access:Block(sender.full,true),"invite and block are separate")
check(not m:Can("chat") and not member.ns.Transport:OpenChat("test"),"rank gates new chat drafts")
check(r:Muted(member.full) and not r:Muted("Random Visitor"),"numbered-channel filtering is scoped to verified contacts")
check(not member.ns.Access:Can("zone") and not a:PeerCan(member.full,"zone"),"both ends check zone permission")
check(not member.ns.Features:OfferCraft("Alchemy","Potions"),"publishing gated while browsing remains available")
check(not m:Can("assign") and s:Can("assign"),"new networks start with delegated officer assignments")
local officer=ns.Copy(r.byID.officer)
officer.permissions.assign=true
officer.permissions.offices=true
assert(r:Save("officer",officer))
world:Advance(12)
check(s:Can("assign") and sender.ns.Features:CanManage(),"custom manager is independent of native rank")
check(not s:Assign(host.full,"trial") and not s:Assign(sender.full,"owner"),"no owner change or self-promotion")
check(not s:Assign(member.full,"officer"),"a delegate cannot create a peer")
check(s:Assign(member.full,"trial") and s:IsPending(member.full) and s:For(member.full).id==id,
    "delegated assignment waits for the actual owner")
world:Advance(14)
check(m:For().id=="trial" and not s:IsPending(member.full) and r:History()[1].actor==sender.full,
    "owner commits a delegated assignment with attribution")
local before=m.policy.rev
local fake=member.ns.Access:Peer(sender.full)
member.ns.Access:Receive(table.concat({"Z",a.account.id,"S",before+1,fake.session,1,1,"AAAA"},"|"),"WHISPER",sender.full)
check(not m.incoming and m.policy.rev==before,"no member can replace policy")
assert(r:SetDefault("trial"))
check(r:For(sender.full).id=="officer" and not r:Delete("trial"),"default change preserves existing mains")
local fresh=player("Ayra Moon","Wild Hearth")
assert(fresh.ns.Access:Join(invitation))
world:Advance(24)
check(fresh.ns.Ranks:For().id=="trial","new members inherit the network default when connected")
assert(r:Assign(member.full,id))
world:Advance(16)
local saved=member:logout()
local alt=player("Aria Moon",nil,saved)
world:Advance(22)
check(alt.ns.Ranks:For().id==id and r:For(alt.full).id==id and not alt.ns.Access:Can("invite"),
    "a guildless alt inherits presentation and feature rights without administrative rights")
check(not r:Assign(alt.full,"officer") and not alt.ns.Ranks:Can("craft"),"no separate rank on the alt")
assert(r:Delete(id))
world:Advance(22)
check(alt.ns.Ranks:For().id=="trial" and not s.byID[id],"deleting a custom rank returns members to the default")
local tr=ns.Copy(r.byID.trial)
tr.permissions.roster=false
assert(r:Save("trial",tr))
world:Advance(14)
check(#fresh.ns.Ranks:Members()==1 and #fresh.ns.Model:Rows()==0,"no second directory after roster access is removed")
local target=fresh.ns.Ranks
local receive=target.Receive
target.Receive=function() end
assert(r:Assign(fresh.full,"veteran"))
world:Advance(55)
check(target:For().id=="trial","lost transfers leave the previous complete policy in place")
target.Receive=receive
world:Advance(105)
check(target:For().id=="veteran" and target.policy.rev==r.policy.rev,"missed snapshots recover without a relog")
local fakePolicy=ns.Copy(r.policy)
fakePolicy.assigned[member.full:lower()]="owner"
check(not r:Validate(fakePolicy),"saved assignments cannot duplicate the network owner")
assert(a:Officer(sender.full,false))
check(not r:Can("assign",sender.full),"removing an officer role revokes delegation immediately")
local draft=ns.Copy(r.byID.owner)
draft.permissions.assign=false
assert(r:Save("owner",draft))
check(r:Can("assign") and a:Can("manage"),"the network owner cannot be locked out")
assert(r:Delete("veteran"))
check(r:For(fresh.full).id=="trial" and not r.byID.veteran,"optional presets can be retired")
local past=ns.Copy(a.account)
past.ranks=nil;past.rankHistory=nil;past.officers[sender.full:lower()]=true
local original=a.account
a.account=past
r:Start()
check(r:For(sender.full).id=="officer" and r:Can("invite",sender.full) and not r:Can("assign",sender.full),
    "older officer roles have no automatic grant of assignment rights")
a.account=original
r:Start()
local history=#r:History()
local back=player(host.name,host.guild,host:logout())
check(back.ns.Ranks:Default()=="trial" and #back.ns.Ranks:History()==history,"policy and owner history survive login")
for _,packet in ipairs(world.sent) do
    if packet.data:find("^Z|") then assert(#packet.data<=240 and packet.target) end
end
print("Network ranks: "..checks.." checks passed (offline)")
