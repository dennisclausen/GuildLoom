-- Real addon instances with individual saved data. Capture only the report
-- transport so the normal GL4 discovery and access checks stay in effect.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local world,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
local owner,member,invite=setup(1,"reports")
local officer=login("Mira North","stories")
local a,b,c=owner.ns,member.ns,officer.ns
local x,y,z=a.NetworkReports,b.NetworkReports,c.NetworkReports
local function waitFor(condition,seconds)
    for i=1,seconds*4 do
        if condition() then return true end
        world:Advance(.25)
    end
    return condition()
end
local title="Chatfenster verschwindet"
local details="Öffne Privat und wechsle den Charakter.\nDas Kürzel fehlt im zweiten Fenster."
local draft=assert(y:Compose(title,details))
check(draft.attachment=="" and draft.version==b.VERSION,"manual reports have no implicit attachment")
check(not z:Submit(draft) and #z:Inbox()==0 and #z:Sent()==0,"no report access before joining")
assert(c.Access:Join(invite))
world:Advance(14)
assert(a.Access:Officer(officer.full,true))
world:Advance(4)
check(a.Access:Can("manage") and c.Access:Can("invite") and not c.Access:Can("manage"),"owner and delegated officer")
check(b.Access:PeerCan(owner.full,"manage") and b.Access:Peer(officer.full),"authenticated peers")
local maxTitle,maxDetails,maxAttachment=string.rep("ö",48),string.rep("x",1200),string.rep("y",3500)
check(y:Compose(maxTitle,maxDetails,maxAttachment),"byte limits accept a full UTF-8 draft")
for i,fields in ipairs({
    {"  ",details},{title,"\n "},{maxTitle.."a",details},{title,maxDetails.."x"},{title,details,maxAttachment.."!"},
    {"|Hitem:123|h",details},{title,"|cffff0000test|r"},{title,"key GL4.abc.xyz"},{title,details,string.rep("ab",32)},
    {title,string.char(237,160,128)},{title,string.char(244,144,128,128)},{title,string.char(195)},
    {title,string.char(226,195,169,128,128)},{title,string.char(226,10,128,128)},
}) do
    local bad,err=y:Compose(fields[1],fields[2],fields[3])
    check(not bad and err,"invalid draft rejected "..i)
end
local errorRow=assert(b.Reports:Capture("GuildLoom/UI.lua:583: bad argument #2 to 'SetText' (private text)"))
local attachment=b.Reports:Export(errorRow)
draft=assert(y:Compose(title,details,attachment))
check(#x:Inbox()==0 and #y:Sent()==0,"recording a local error and composing a draft do not submit it")
local edited=assert(y:Compose("Valid",details))
edited.details="GL4.accidental.paste"
check(not y:Submit(edited),"submit revalidates the preview")
b.db.sharing.stories={receive={other=false}}
check(not y:Submit(draft),"disabled sender receipt route prevents submission")
b.db.sharing.stories=nil

-- Hold the four types of real whispers for controlled delivery. Unknown
-- transfers, blocked peers and disabled receivers must not accept a report.
local wire={Q={},Y={},D={},A={}}
local function hold(client,recipient)
    local api=client.e.C_ChatInfo
    local send=api.SendAddonMessage
    api.SendAddonMessage=function(prefix,data,distribution,target)
        if prefix~=y.PREFIX then return send(prefix,data,distribution,target) end
        assert(distribution=="WHISPER" and target==recipient.full and #data<=240,"private bounded report packet")
        local frames=assert(wire[data:sub(1,1)],"unexpected report packet")
        frames[#frames+1]=data
        return 0
    end
    return function() api.SendAddonMessage=send end
end
local function deliver(to,from,data,distribution)
    to:event("CHAT_MSG_ADDON",y.PREFIX,data,distribution or "WHISPER",from.full)
end
local restoreOwner,restoreMember=hold(owner,member),hold(member,owner)
assert(y:Submit(draft))
check(waitFor(function() return wire.Q[1] end,10) and #wire.D==0,"wait for receiver permission before sending content")
local q=wire.Q[1]
local n=assert(tonumber(q:match("(%d+)$")))
check(n>1 and not y:Sent()[1].delivered,"multi-part report waits for confirmation")
deliver(owner,member,q,"GUILD")
deliver(owner,{full="Unknown-TestRealm"},q)
deliver(officer,member,q)
deliver(owner,member,(q:gsub(a.db.network,"0",1)))
deliver(owner,member,"Q")
owner.locked=true
deliver(owner,member,q)
owner.locked=false
a.db.sharing[member.guild:lower()]={receive={other=false}}
deliver(owner,member,q)
a.db.sharing[member.guild:lower()]=nil
world:Advance(1)
check(#wire.Y==0,"reject unverified, cross-network, public, restricted and disallowed offers")
assert(a.Plugins:SetEnabled("reports",false))
deliver(owner,member,q)
world:Advance(1)
check(#wire.Y==0 and #x:Inbox()==0 and #z:Inbox()==0,"disabled owner does not grant permission")
assert(a.Plugins:SetEnabled("reports",true))
deliver(owner,member,q)
check(waitFor(function() return wire.Y[1] end,5),"owner grants permission")
deliver(member,officer,wire.Y[1])
deliver(member,owner,wire.Y[1],"PARTY")
world:Advance(1)
check(#wire.D==0,"a different officer or a public response cannot solicit data")
deliver(member,owner,wire.Y[1])
check(waitFor(function() return #wire.D>=n end,15),"complete set of chunks")
local dataPart=assert(wire.D[1]:match("^(D|%x+|%x+|%d+|)"))
deliver(owner,member,dataPart..a.Crypto.Encode(string.rep("x",144)))
for i=2,n do deliver(owner,member,wire.D[i]) end
check(#x:Inbox()==0 and #wire.A==0,"a transfer with altered content cannot be committed")
deliver(owner,member,q)
for i=n,2,-1 do deliver(owner,member,wire.D[i]) end
deliver(owner,member,wire.D[2])
deliver(owner,officer,wire.D[1])
deliver(owner,member,wire.D[1],"GUILD")
check(#x:Inbox()==0 and #wire.A==0,"out-of-order, duplicate and foreign data cannot commit a partial report")
deliver(owner,member,wire.D[1])
check(waitFor(function() return wire.A[1] end,5) and #x:Inbox()==1,"only complete reports are confirmed")
local r=x:Inbox()[1]
check(r.author==member.full and r.title==title and r.details==details and r.attachment==attachment,
    "sender comes from WoW and UTF-8 text and selected attachment round-trip")
local copy=x:Copy(r)
check(copy:find(b.VERSION,1,true) and copy:find(title,1,true) and copy:find(details,1,true)
    and copy:find("GuildLoom/UI.lua:583",1,true) and not copy:find(member.full,1,true)
    and not copy:find("private text",1,true),"copy contains useful diagnostics without automatic identity or raw error data")
deliver(member,officer,wire.A[1])
deliver(member,owner,wire.A[1],"GUILD")
deliver(member,owner,(wire.A[1]:gsub(b.db.network,"0",1)))
check(not y:Sent()[1].delivered,"forged and public acknowledgements ignored")
deliver(member,owner,wire.A[1])
check(y:Sent()[1].delivered and #y:Inbox()==0 and #z:Inbox()==0,"owner receipt marks delivery only for the sender")
deliver(owner,member,q)
for i=1,n do deliver(owner,member,wire.D[i]) end
check(#x:Inbox()==1,"replaying an already delivered report keeps one copy")
restoreOwner();restoreMember()
check(not z:Resolve(r) and not z:Remove(r) and not r.resolved,"delegated officers cannot manage the owner's inbox")
x:Resolve(r)
check(x:Inbox()[1].resolved,"owner can resolve a report")
x:Resolve(r)
check(not x:Inbox()[1].resolved,"owner can reopen a report")
world:Advance(1)
local sent=#world.sent
assert(x:Submit(assert(x:Compose("Owner report",details))))
check(#x:Inbox()==2 and x:Inbox()[1].author==owner.full and #world.sent==sent,"owner self-report is local and newest first")
x:Remove(x:Inbox()[1])
check(#x:Inbox()==1 and x:Inbox()[1].author==member.full,"remove only the selected entry")

-- No external server. Deliver when both clients return, including after a
-- reload of the sender. Sender permission still applies at transmission.
local account=owner:logout()
member.ns.Access:Drop(owner.full)
local pending=assert(y:Compose("Retry after login",details))
assert(y:Submit(pending))
world:Advance(3)
check(not y:Sent()[1].delivered,"pending while the owner is offline")
member=login(member.name,member.guild,member:logout())
b,y=member.ns,member.ns.NetworkReports
check(y:Sent()[1].title==pending.title and not y:Sent()[1].delivered,"pending report survives sender reload")
b.db.sharing.stories={send={other=false}}
owner=login(owner.name,owner.guild,account)
a,x=owner.ns,owner.ns.NetworkReports
world:Advance(16)
check(a.Access:Peer(member.full) and #x:Inbox()==1 and not y:Sent()[1].delivered,"sender sharing blocks delivery even after reconnection")
member.locked=true
b.db.sharing.stories=nil
world:Advance(4)
check(#x:Inbox()==1,"chat restrictions pause transfers")
member.locked=false
check(waitFor(function() return y:Sent()[1].delivered end,90) and #x:Inbox()==2
    and x:Inbox()[1].title==pending.title and x:Inbox()[1].attachment=="","automatic retry when both are available")
x:Remove(x:Inbox()[2])
deliver(owner,member,q)
for i=1,n do deliver(owner,member,wire.D[i]) end
check(#x:Inbox()==1,"retransmission cannot restore a deleted report")
assert(a.Access:Block(member.full,true))
local responded=hold(owner,member)
local offers,receipts=#wire.Y,#wire.A
deliver(owner,member,q)
for i=1,n do deliver(owner,member,wire.D[i]) end
world:Advance(1)
check(not a.Access:Peer(member.full) and #x:Inbox()==1 and #wire.Y==offers and #wire.A==receipts,
    "blocked peer receives no offer response or duplicate receipt")
responded()
account=owner:logout()
c.Access:Drop(owner.full)
assert(z:Submit(assert(z:Compose("Cancel",details))))
z:Remove(z:Sent()[1])
check(#z:Sent()==0,"cancel a pending report")
assert(z:Submit(assert(z:Compose("Expires",details))))
world.time=world.time+7*86400+1
local before=#world.sent
officer=login(officer.name,officer.guild,officer:logout())
owner=login(owner.name,owner.guild,account)
c,z=officer.ns,officer.ns.NetworkReports
world:Advance(16)
local expired=z:Sent()[1]
check(expired and not expired.delivered and expired.created+7*86400<officer.e.GetServerTime(),"expired reports remain visible")
check(c.Access:Peer(owner.full),"owner is available after expiry")
for i=before+1,#world.sent do assert(world.sent[i].prefix~=z.PREFIX,"expired report was sent") end
assert(c.Access:Leave())
check(#z:Sent()==0 and #z:Inbox()==0 and not z:Submit(draft),"leaving hides network data and prevents submission")

-- A lost receipt should trigger a new offer but never a second full transfer.
-- Reconnecting as a guildless alt also exercises the stable membership ID.
do
    local w,pair,connect=assert(loadfile("tests/access.lua"))("benchmark")
    local host,writer=pair(1,"reports lost receipt")
    local h,s=host.ns.NetworkReports,writer.ns.NetworkReports
    local api=host.e.C_ChatInfo
    local transmit=api.SendAddonMessage
    local receipts=0
    api.SendAddonMessage=function(prefix,payload,...)
        if prefix==h.PREFIX and payload:sub(1,1)=="A" then
            receipts=receipts+1
            if receipts==1 then return 0 end
        end
        return transmit(prefix,payload,...)
    end
    local full=assert(s:Compose(maxTitle,string.rep("ö",600),maxAttachment))
    assert(s:Submit(full))
    w:Advance(22)
    check(receipts==1 and #h:Inbox()==1 and not s:Sent()[1].delivered,"loss after a maximum size transfer")
    local delivered=h:Inbox()[1]
    check(delivered.title==maxTitle and delivered.details==full.details and delivered.attachment==maxAttachment,
        "maximum size and UTF-8 round trip")
    local alt=connect("June West",nil,writer:logout())
    local mark=#w.sent
    w:Advance(25)
    check(receipts==2 and #h:Inbox()==1 and alt.ns.NetworkReports:Sent()[1].delivered,
        "rejoin under another character recovers the receipt")
    for i=mark+1,#w.sent do
        local m=w.sent[i]
        assert(m.prefix~=h.PREFIX or m.data:sub(1,1)~="D","content sent again after a lost receipt")
    end
    local nextReport=assert(alt.ns.NetworkReports:Compose("Another","A different issue."))
    assert(alt.ns.NetworkReports:Submit(nextReport))
    w:Advance(8)
    check(#h:Inbox()==2 and h:Inbox()[1].author==alt.full,"guildless alt can submit as the current sender")
    assert(alt.ns.Plugins:SetEnabled("reports",false))
    local back=connect(writer.name,writer.guild,alt:logout())
    check(not back.ns.Plugins:IsEnabled("reports") and #back.ns.NetworkReports:Sent()==0,"account opt-out blocks network actions")
    assert(back.ns.Plugins:SetEnabled("reports",true))
    check(#back.ns.NetworkReports:Sent()==2,"re-enable preserves network history")
end
print("Network reports: "..checks.." checks passed (offline)")
