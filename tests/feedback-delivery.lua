-- Three real Access sessions. Only hold the recipient's permission packet
-- when testing a change of destination during a transfer.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local world,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
local owner,writer,code=setup(1,"feedback routing")
local contact=login("Mira North","stories")
assert(contact.ns.Access:Join(code))
world:Advance(15)
local admin=owner.ns.Access
local host,out,desk=owner.ns.NetworkReports,writer.ns.NetworkReports,contact.ns.NetworkReports
local function idea(sender,title)
    return assert(sender:Compose(title,"A short suggestion for the next raid.",nil,"suggestion"))
end
local function sentTo(id,target)
    local found=false
    for _,m in ipairs(world.sent) do
        if m.prefix==out.PREFIX and m.data:find(id,1,true) and m.data:sub(1,2)=="D|" then
            if m.target~=target then return false end
            found=true
        end
    end
    if not target then return not found end
    return found
end
local function replay(client,packet)
    client:event("CHAT_MSG_ADDON",out.PREFIX,packet,"WHISPER",writer.full)
end
local function unanswered(after,id)
    for i=after+1,#world.sent do
        local m=world.sent[i]
        if m.prefix==out.PREFIX and m.data:find(id,1,true) then return false end
    end
    return true
end

local previous=idea(out,"Before delegation")
check(previous.target==owner.full and host:CanInbox() and not desk:CanInbox(),"owner is the default recipient")
assert(host:Submit(idea(host,"Existing owner notes")))
assert(admin:SetFeedbackRecipient(contact.full))
world:Advance(4)
check(out:Recipient("suggestion")==contact.full and desk:CanInbox() and not out:CanInbox(),
    "only the designated member gains an inbox")
check(not out:Submit(previous) and #out:Sent()==0,"a changed recipient requires a new review")
check(#desk:Inbox()==0 and #host:Inbox()==1,"existing notes stay in the original inbox")
local draft=idea(out,"Larger clock")
check(draft.target==contact.full,"review pins the exact character")
contact.ns.db.sharing[writer.guild:lower()]={receive={other=false}}
assert(out:Submit(draft))
local queued=out:Sent()[1]
world:Advance(4)
check(queued.target==draft.target and not queued.delivered and sentTo(queued.id,nil),
    "a recipient's sharing preferences prevent disclosing the text")
assert(out:Remove(queued))
contact.ns.db.sharing[writer.guild:lower()]=nil

assert(out:Submit(draft))
world:Advance(7)
local received=desk:Inbox()[1]
local sent=out:Sent()[1]
check(sent.delivered and sentTo(sent.id,contact.full) and #host:Inbox()==1 and #desk:Inbox()==1,
    "only the reviewed recipient receives the content")
check(received.author==writer.full and received.id==sent.id and desk:Copy(received)==out:Copy(draft),
    "the recipient can copy exactly the reviewed suggestion")
check(not host:Resolve(received) and desk:Resolve(received) and received.resolved,
    "the designated recipient handles their own inbox")
-- Replay an already received ID. The role and the assignment revision
-- must be checked before even acknowledging a duplicate.
local offer
for _,m in ipairs(world.sent) do
    if m.prefix==out.PREFIX and m.data:find(sent.id,1,true) and m.data:sub(1,2)=="I|" then offer=m.data end
end
local revision=assert(tonumber(offer:match("|(%d+)$")))
local mark=#world.sent
replay(contact,(offer:gsub("|%d+$","|"..(revision-1))))
replay(owner,offer)
world:Advance(1)
check(unanswered(mark,sent.id),"stale and misaddressed offers cannot obtain permission or a duplicate receipt")
local bug=assert(out:Compose("Window issue","The list vanished.","GuildLoom/UI.lua:583"))
check(bug.target==owner.full and desk:Recipient("bug")==owner.full,"bug reports still name the owner")
assert(out:Submit(bug))
world:Advance(5)
local issue=host:Inbox()[1]
check(issue.attachment==bug.attachment and sentTo(issue.id,owner.full) and #desk:Inbox()==1,
    "diagnostics never travel to a suggestions-only inbox")
local request,parts=nil,{}
for _,m in ipairs(world.sent) do
    if m.prefix==out.PREFIX and m.data:find(issue.id,1,true) then
        if m.data:sub(1,2)=="Q|" then request=m.data end
        if m.data:sub(1,2)=="D|" then parts[#parts+1]=m.data end
    end
end
mark=#world.sent
replay(contact,assert(request))
world:Advance(1)
check(unanswered(mark,issue.id),"the feedback role cannot accept an owner-only offer")
replay(contact,"I"..request:sub(2).."|"..revision)
world:Advance(1)
check(not unanswered(mark,issue.id),"the current revision can start a delegated transfer")
mark=#world.sent
for _,chunk in ipairs(parts) do replay(contact,chunk) end
world:Advance(1)
check(#desk:Inbox()==1 and unanswered(mark,issue.id),"the payload category must match the delegated permission")
check(host:Remove(issue),"remove the verified owner report")
assert(host:Submit(idea(host,"From the owner")))
world:Advance(6)
check(host:Sent()[1].delivered and desk:Inbox()[1].author==owner.full and #host:Inbox()==1,
    "the owner's outgoing idea also follows the chosen route")
mark=#world.sent
assert(desk:Submit(idea(desk,"Local idea")))
check(#world.sent==mark and desk:Inbox()[1].author==contact.full,"a self-addressed idea stays local")

-- A guildless alt shares the account's outbox, but isn't the assigned main.
-- The approved target must survive a writer reload while the owner is away.
local saved=owner:logout()
local alt=login("June West",nil,contact:logout())
world:Advance(12)
check(not alt.ns.NetworkReports:CanInbox() and #alt.ns.NetworkReports:Inbox()==0,
    "an alt does not open its main's feedback inbox")
assert(out:Submit(idea(out,"Wait for Mira")))
local pending=out:Sent()[1].id
-- Version 1.13 saved unaddressed suggestions in a single owner outbox.
-- Rebuild the old wire ID so normal validation can accept this fixture.
local store=writer.ns.Plugins.byID.reports.db
local old={serial=1,created=writer.e.GetServerTime(),version="1.13.0",author=writer.full,category="suggestion",
    title="Old queue",details="Approved for the owner only",attachment=""}
local bytes=table.concat({old.serial,old.created,old.version,"[Suggestion] "..old.title,old.details,old.attachment},"\t")
old.id=writer.ns.Crypto.SHA256(writer.full.."\t"..bytes):sub(1,16)
store.sent={old}
writer=login(writer.name,writer.guild,writer:logout())
out=writer.ns.NetworkReports
world:Advance(12)
local function lookup(id)
    for _,r in ipairs(out:Sent()) do if r.id==id then return r end end
end
check(lookup(old.id).target==owner.full and not out:IsCurrent(lookup(old.id)),
    "an old owner-only entry cannot inherit a newly assigned recipient")
check(lookup(pending).target==contact.full and not lookup(pending).delivered and sentTo(pending,nil),
    "the writer cannot deliver to the contact's alt")
contact=login(contact.name,contact.guild,alt:logout())
desk=contact.ns.NetworkReports
world:Advance(20)
check(desk:CanInbox() and desk:Inbox()[1].id==pending and lookup(pending).delivered and sentTo(pending,contact.full),
    "the designated main receives queued feedback without the owner online")
owner=login(owner.name,owner.guild,saved)
admin,host=owner.ns.Access,owner.ns.NetworkReports
world:Advance(14)
check(#host:Inbox()==1 and host:Sent()[1].delivered,"owner reload never imports delegated sent records")

-- Capture a genuine permission to send. Even the authenticated owner cannot
-- redirect that job, accept it or acknowledge it for a different recipient.
local api=contact.e.C_ChatInfo
local transmit,permission=api.SendAddonMessage
api.SendAddonMessage=function(prefix,data,...)
    if prefix==out.PREFIX and data:sub(1,2)=="Y|" then permission=data;return 0 end
    return transmit(prefix,data,...)
end
local stale=idea(out,"Permission pending")
assert(out:Submit(stale))
queued=out:Sent()[1]
world:Advance(3)
api.SendAddonMessage=transmit
check(permission and permission:find(queued.id,1,true) and sentTo(queued.id,nil),"recipient grants before text is sent")
local function respond(as)
    writer:event("CHAT_MSG_ADDON",out.PREFIX,permission,"WHISPER",as.full)
    world:Advance(.5)
    writer:event("CHAT_MSG_ADDON",out.PREFIX,"A"..permission:sub(2),"WHISPER",as.full)
end
respond(owner)
check(not queued.delivered and sentTo(queued.id,nil),"the owner cannot accept or confirm another recipient's job")
received=desk:Inbox()[1]
assert(admin:SetFeedbackRecipient(nil))
world:Advance(3)
respond(contact)
check(not queued.delivered and sentTo(queued.id,nil) and queued.target==contact.full,
    "a stale permission and receipt after revocation cannot release data or mark it delivered")
check(not desk:CanInbox() and #desk:Inbox()==0 and not desk:Resolve(received) and not desk:Remove(received),
    "former recipients lose inbox actions immediately")
check(not out:Submit(stale) and out:Recipient("suggestion")==owner.full,
    "a revoked role cannot receive an old preview")
check(not out:Submit(previous) and not out:IsCurrent(lookup(old.id)),
    "returning to the owner cannot reactivate a stale draft or historical pending entry")
assert(out:Submit(idea(out,"Reviewed again")))
world:Advance(7)
check(host:Inbox()[1].title=="Reviewed again" and out:Sent()[1].delivered and not queued.delivered
    and sentTo(queued.id,nil) and sentTo(old.id,nil),"a paused entry does not block a new explicit review or silently follow it")
-- A member can offer a message before learning about the appointment.
-- Hold the owner update behind other access traffic to force this order.
do
    local w,pair,connect=assert(loadfile("tests/access.lua"))("benchmark")
    local lead,author,invite=pair(1,"feedback reconnect race")
    local nextContact=connect("June West","stories")
    assert(nextContact.ns.Access:Join(invite))
    w:Advance(15)
    local a,n=lead.ns.Access,author.ns.NetworkReports
    for i=1,36 do assert(a:Queue(author.full,{"V",a.account.id})) end
    assert(a:SetFeedbackRecipient(nextContact.full))
    assert(n:Submit(idea(n,"Waiting for a route update")))
    local item=n:Sent()[1]
    w:Advance(12)
    local offered,updated
    for i,m in ipairs(w.sent) do
        if m.prefix=="GLA4" and m.data:sub(1,2)=="H|" and m.target==author.full then updated=i end
        if m.prefix==n.PREFIX and m.data:find(item.id,1,true) then
            if m.data:sub(1,2)=="Q|" then offered=i end
            assert(m.data:sub(1,2)~="D|","owner received content before the sender learned about a change")
        end
    end
    check(offered and updated and offered<updated and not item.delivered and not n:IsCurrent(item),
        "update overtakes an old owner-bound offer before acceptance")
    check(#lead.ns.NetworkReports:Inbox()==0 and #nextContact.ns.NetworkReports:Inbox()==0,
        "no silent rerouting during reconnect")
end
print("Feedback delivery: "..checks.." checks passed (offline)")
