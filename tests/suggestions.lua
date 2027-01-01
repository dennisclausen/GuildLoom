-- Use the real membership, queue and addon whisper handlers for feedback.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local world,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
local owner,member=setup(1,"suggestions")
local inbox,out=owner.ns.NetworkReports,member.ns.NetworkReports
local title="Größere Schrift im HUD"
local details="Bitte eine eigene Schriftgröße für das HUD anbieten.\nSo bleibt die Karte unverändert."
local tag="[Suggestion] "
local draft=assert(out:Compose(title,details,nil,"suggestion"))
check(draft.category=="suggestion" and draft.attachment=="","ideas are text only")
local preview=out:Copy(draft)
check(preview:find(tag..title,1,true) and preview:find(details,1,true)
    and not preview:find(member.full,1,true),"review labels the idea and omits sender metadata")
local limit=string.rep("ü",41).."!"
check(out:Compose(limit,details,nil,"suggestion") and not out:Compose(limit.."!",details,nil,"suggestion"),
    "83 UTF-8 bytes plus the tag fit the 96-byte wire title")
local bug=assert(out:Compose(string.rep("x",96),details))
check(bug.category=="bug" and not out:Copy(bug):find(tag,1,true),"default bugs retain full title space")
check(not out:Compose(tag..title,details) and not out:Compose("  "..tag..title,details),
    "a bug title cannot impersonate a suggestion after trimming")
check(not out:Compose(title,details,nil,"unknown"),"unknown feedback category rejected")
for _,invalid in ipairs({"  \n","|Hitem:123|h","GL4.abc.xyz",string.rep("ab",32)}) do
    check(not out:Compose(title,invalid,nil,"suggestion"),"ideas use the same content checks as issues")
end
local file=member.ns.Reports:Export()
check(not out:Compose(title,details,file,"suggestion"),"ideas reject diagnostic attachments")
local edited=member.ns.Copy(draft)
edited.attachment=file
check(not out:Submit(edited) and #out:Sent()==0,"submission rechecks the reviewed idea")

world:Advance(14)
member.ns.db.sharing.stories={send={other=false}}
check(not out:Submit(draft),"sharing restrictions also apply to suggestions")
member.ns.db.sharing.stories=nil
assert(out:Submit(assert(out:Compose("Cancel this",details,nil,"suggestion"))))
local canceled=out:Sent()[1]
check(out:Remove(canceled) and #out:Sent()==0,"cancel a queued idea")
assert(out:Submit(draft))
local id=out:Sent()[1].id
member=login(member.name,member.guild,member:logout())
out=member.ns.NetworkReports
check(out:Sent()[1].category=="suggestion" and out:Sent()[1].id==id,"pending category survives reload")
world:Advance(24)
local phases={}
for _,packet in ipairs(world.sent) do
    if packet.prefix==out.PREFIX then
        local cmd=packet.data:sub(1,1)
        phases[cmd]=true
        assert(packet.data:find(id,1,true) and not packet.data:find(canceled.id,1,true),"unexpected report sent")
        assert(packet.target==((cmd=="Q" or cmd=="D") and owner.full or member.full),"private recipient")
    end
end
check(phases.Q and phases.Y and phases.D and phases.A and out:Sent()[1].delivered,"offer, permission, data and receipt")
local idea=inbox:Inbox()[1]
check(#inbox:Inbox()==1 and idea.category=="suggestion" and idea.title==title and idea.author==member.full,
    "the inbox stores the original title and the verified sender")
check(inbox:Copy(idea)==preview and out:Copy(out:Sent()[1])==preview,"both copies match the reviewed proposal")
check(not out:Resolve(idea) and inbox:Resolve(idea),"only the owner can resolve an idea")
owner=login(owner.name,owner.guild,owner:logout())
inbox=owner.ns.NetworkReports
idea=inbox:Inbox()[1]
check(idea.resolved and idea.category=="suggestion" and inbox:Copy(idea)==preview,"resolved idea survives reload")
check(inbox:Resolve(idea) and not idea.resolved,"owner can reopen a suggestion")

-- A genuine 1.12.0 bug could already contain the new marker. Its title
-- and serialized bytes must survive an upgrade or the old ID won't verify.
local old={serial=2,created=member.e.GetServerTime(),version="1.12.0",author=member.full,
    title=tag.."Old bug title",details="Previous version",attachment=""}
local bytes=table.concat({old.serial,old.created,old.version,old.title,old.details,old.attachment},"\t")
old.id=member.ns.Crypto.SHA256(member.full.."\t"..bytes):sub(1,16)
table.insert(out:Sent(),1,old)
member=login(member.name,member.guild,member:logout())
world:Advance(28)
local received=inbox:Inbox()[1]
check(received.id==old.id and received.category=="bug" and received.title==old.title,
    "queued 1.12.0 bugs retain identity and literal prefixes")
print("Improvement suggestions: "..checks.." checks passed (offline)")
