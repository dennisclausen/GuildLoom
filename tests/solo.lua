-- Returning Forever members must not depend on the network owner. Count
-- actual outgoing whispers, including background services and rank sync.
local checks=0
local function check(value,label)
    checks=checks+1
    assert(value,label)
end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local function enter(name,guild,saved)
    return login(name,guild,saved,nil,false,nil,"Horde",nil,{region=3,pvp=true})
end
local owner=enter("Mira North","Oak")
local access=owner.ns.Access
assert(access:Create("Northern Lights",{"Oak","Pine"},owner.ns.Crypto.SHA256("solo fixture")))
local key=assert(access:Invite("member"))
local saved=owner:logout()
local member=enter("Jon South","Pine")
assert(member.ns.Access:Join(key))
local config=member.ns.Copy(member.ns.db)
config.contacts={owner.full}
assert(member.ns:ApplyConfig(config))

local function alone(c,reason)
    world:Advance(315)
    check(c.ns.Access:Active() and c.ns.ChatGuard:Ready("all"),reason.." retains membership and chat")
    check(not c.ns.Access:Peer(owner.full),reason.." has no stale owner route")
    c.e.SlashCmdList.GUILDLOOMCHAT("Hello")
    check(c.editor=="/7 Hello",reason.." can open a network draft")
    check(#world.sent==0,reason.." does not whisper offline characters")
end
alone(member,"first login with reusable key")
member=enter(member.name,member.guild,member:logout())
check(member.ns.db.contacts[1]==owner.full,"the saved contact survives reload")
alone(member,"relogin")
member=enter("Jon Junior",nil,member:logout())
alone(member,"guildless alt")

local function reconnect()
    owner=enter(owner.name,owner.guild,saved)
    world:Advance(15)
    check(member.ns.Access:Peer(owner.full) and owner.ns.Access:Peer(member.full),
        "a returning owner and a guildless alt authenticate automatically")
    world.sent={}
end
reconnect()
-- A transient self-only read must not disconnect a working route.
local display=member.e.GetChannelDisplayInfo
local read=member.e.C_ChatInfo.GetChannelRosterInfo
member.e.GetChannelDisplayInfo=function() return member.channel,false,false,7,1,true end
member.e.C_ChatInfo.GetChannelRosterInfo=function() return member.name,true end
member.ns.Transport:Discover(true)
check(member.ns.Access:Peer(owner.full),"one incomplete view cannot drop a peer")
member.e.GetChannelDisplayInfo,member.e.C_ChatInfo.GetChannelRosterInfo=display,read
world:Advance(7)
check(member.ns.Access:Peer(owner.full),"the next complete list restores the route")

-- Simulate a crash. Neither logout packet nor WoW leave event arrives.
owner.playing=false
world.sent={}
alone(member,"unannounced disconnect")
reconnect()
saved=owner:logout()
member.e.GetChannelDisplayInfo=function() return member.channel,false,false,7,2,true end
member.e.C_ChatInfo.GetChannelRosterInfo=function(_,i)
    return i==1 and member.name or owner.name,i==1
end
world.sent={}
alone(member,"logout with a stale channel row beyond the peer timeout")
member.e.GetChannelDisplayInfo,member.e.C_ChatInfo.GetChannelRosterInfo=display,read
reconnect()
member.locked=true
world:Advance(2)
owner.playing=false
world:Advance(180)
member.locked=false
world.sent={}
alone(member,"disconnect during a long chat restriction")

-- A saved contact is never a mandatory relay for other members.
local another=enter("Ana Vale","Oak")
assert(another.ns.Access:Join(key))
world:Advance(15)
check(another.ns.Access:Peer(member.full) and member.ns.Access:Peer(another.full),
    "members of different guilds can connect directly while the owner is away")
local requests=0
for _,m in ipairs(world.sent) do if m.target==owner.full then requests=requests+1 end end
check(requests==0,"a new member does not trigger a retry to the owner")
print("Solo membership: "..checks.." checks passed")
