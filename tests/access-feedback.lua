-- Routing changes belong to the network owner. They must not confer any
-- other permissions on the receiving character, even across a reload.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function clients() return assert(loadfile("tests/access.lua"))("benchmark") end
do
    local world,setup,login=clients()
    local owner,member,code=setup(1,"feedback")
    local officer=login("Mira North","stories")
    local guest=login("June Lake",nil)
    local a,b,c,g=owner.ns.Access,member.ns.Access,officer.ns.Access,guest.ns.Access
    assert(c:Join(code))
    assert(g:Join(assert(a:Invite("guest",guest.full,1,true,true))))
    check(not a:SetFeedbackRecipient(member.full),"wait for a verified member")
    world:Advance(16)
    assert(a:Officer(officer.full,true))
    world:Advance(3)
    check(c:Can("invite") and not c:SetFeedbackRecipient(officer.full)
        and not b:SetFeedbackRecipient(member.full),"neither officers nor members can self-assign")
    check(not a:SetFeedbackRecipient(owner.full) and not a:SetFeedbackRecipient(guest.full)
        and not a:SetFeedbackRecipient(false) and not a:FeedbackRecipient(),"reject invalid targets")
    assert(a:SetFeedbackRecipient(member.full))
    world:Advance(3)
    check(a:FeedbackRecipient()==member.full and b:FeedbackRecipient()==member.full
        and c:FeedbackRecipient()==member.full,"direct assignment sync")
    check(not b:Can("invite") and not b:Can("manage") and not b:SetFeedbackRecipient(nil),
        "no administrative capabilities for a recipient")
    check(g:Active() and not g.account.feedback,"guests stay outside feedback routing")
    local state=b.account.feedback
    local function route(sender,revision,target,distribution,id)
        b:Receive(table.concat({"H",id or b.account.id,revision,target},"|"),distribution or "WHISPER",sender)
    end
    local nextRev=state.revision+1
    route(officer.full,nextRev,officer.full)
    route(owner.full,nextRev,officer.full,"GUILD")
    route(owner.full,nextRev,officer.full,nil,"other")
    route(owner.full,nextRev,"|extra")
    route(owner.full,nextRev,owner.full)
    route(owner.full,nextRev,"not a canonical name")
    route(owner.full,state.revision,"")
    route(owner.full,"1e4","")
    route(owner.full,nextRev+1000,officer.full)
    check(b.account.feedback==state and b:FeedbackRecipient()==member.full,
        "reject forged, misrouted, stale and malformed updates")
    assert(a:SetFeedbackRecipient(officer.full))
    local first=a.account.feedback.revision
    assert(a:SetFeedbackRecipient(nil))
    check(a.account.feedback.revision>first,"strict ordering even in one second")
    world:Advance(3)
    route(owner.full,first,officer.full)
    check(not b:FeedbackRecipient() and not c:FeedbackRecipient()
        and b.account.feedback.revision==a.account.feedback.revision,"clear survives a delayed assignment")
    local saved=member:logout()
    assert(a:SetFeedbackRecipient(officer.full))
    world:Advance(4)
    local alt=login("Guild Alt","stories",saved)
    world:Advance(16)
    check(c:FeedbackRecipient()==officer.full and alt.ns.Access:FeedbackRecipient()==officer.full
        and not a:SetFeedbackRecipient(alt.full),"guilded alts learn the route on reconnect but cannot receive")
    local previous=c.account.feedback.revision
    officer=login(officer.name,officer.guild,officer:logout())
    c=officer.ns.Access
    check(c:FeedbackRecipient()==officer.full and c.account.feedback.revision==previous,
        "assignment persists across reload")
    world:Advance(14)
    assert(a:Block(officer.full,true))
    world:Advance(4)
    check(not a:FeedbackRecipient() and not alt.ns.Access:FeedbackRecipient()
        and not a:SetFeedbackRecipient(officer.full),"blocking the recipient resets the route")
    assert(a:Block(officer.full,false))
    world:Advance(4)
    check(not a:FeedbackRecipient() and not alt.ns.Access:FeedbackRecipient(),"unblocking does not restore access")
    local account=alt:logout()
    account.GuildLoomAccess.accounts[a.scope].feedback={name=member.full,revision="invalid"}
    local main=login(member.name,member.guild,account)
    check(main.ns.Access:Active() and not main.ns.Access:FeedbackRecipient(),
        "malformed optional routing data does not lock a member out")
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLA4" and m.data:sub(1,2)=="H|" then
            assert(m.sender==owner.full and m.target~=guest.full,"never relay a delegation or send it to a guest")
        end
    end
end

do
    local world,setup,login=clients()
    local owner,member,code=setup(1,"owner alt")
    local officer=login("Mira North","stories")
    local a,c=owner.ns.Access,officer.ns.Access
    assert(c:Join(code))
    world:Advance(14)
    assert(a:Officer(officer.full,true))
    assert(a:SetFeedbackRecipient(member.full))
    world:Advance(4)
    local previous=c.account.feedback.revision
    local alt=login("Owner Alt",nil,owner:logout())
    world:Advance(14)
    check(not alt.ns.Access:SetFeedbackRecipient(nil),"an owner alt cannot change the route")
    assert(c:Block(member.full,true))
    world:Advance(4)
    check(not alt.ns.Access:FeedbackRecipient() and alt.ns.Access.account.feedback.revision>previous,
        "the owner's alt records the officer's block for the main")
    owner=login(owner.name,owner.guild,alt:logout())
    world:Advance(14)
    check(not c:FeedbackRecipient() and c.account.feedback.revision==owner.ns.Access.account.feedback.revision,
        "the owner main publishes the clear after relogging")
end

do
    local world,setup=clients()
    local owner,member=setup(1,"feedback retry")
    local a,b=owner.ns.Access,member.ns.Access
    world:Advance(12)
    -- Reserve the normal queue for authentication. A later change may
    -- supersede the assignment before it is allowed onto the wire.
    assert(a:SetFeedbackRecipient(member.full))
    for i=1,36 do assert(a:Queue(member.full,{"V",a.account.id})) end
    a.nextCheck=0
    a:Tick()
    check(a:Peer(member.full).feedbackPending,"retain a pending update behind access traffic")
    world:Advance(1.25)
    owner.locked=true
    assert(a:SetFeedbackRecipient(nil))
    world:Advance(37)
    owner.locked=false
    world:Advance(6)
    check(not b:FeedbackRecipient() and b.account.feedback.revision==a.account.feedback.revision,
        "send only the latest clear after chat lockdown")
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLA4" and m.data:sub(1,2)=="H|" then
            assert(not m.data:find(member.full,1,true),"superseded assignment sent")
        end
    end
    local send,failures=owner.e.C_ChatInfo.SendAddonMessage,0
    owner.e.C_ChatInfo.SendAddonMessage=function(prefix,data,...)
        if prefix=="GLA4" and data:sub(1,2)=="H|" and failures<4 then failures=failures+1;return 1 end
        return send(prefix,data,...)
    end
    assert(a:SetFeedbackRecipient(member.full))
    world:Advance(4)
    check(failures==4 and not b:FeedbackRecipient(),"bound immediate retries")
    world:Advance(125)
    check(b:FeedbackRecipient()==member.full,"retry after fresh peer verification")
end

for _,style in ipairs({"modern","classic"}) do
    local world,_,login=clients()
    local function player(name)
        return login(name,"stories",{GuildLoomDB={style=style}},nil,true,"enUS",nil,nil,{})
    end
    local owner,member=player("Mira North"),player("June Lake")
    local a,b=owner.ns.Access,member.ns.Access
    assert(a:Create(owner.ns.db.label,owner.ns.db.guilds,owner.ns.Crypto.SHA256("offline feedback UI")))
    assert(b:Join(assert(a:Invite("member"))))
    world:Advance(14)
    owner.ns.AccessUI:Open()
    member.ns.AccessUI:Open()
    local p,q=owner.ns.AccessUI.panels.members,member.ns.AccessUI.panels.members
    check(p.feedback:IsVisible() and not p.feedback:IsEnabled() and not p.resetFeedback:IsEnabled()
        and not q.feedback:IsVisible() and not q.resetFeedback:IsVisible(),"owner-only controls")
    p.search:SetText(member.full)
    owner.click(p.rows[1])
    owner.click(p.feedback)
    world:Advance(3)
    check(a:FeedbackRecipient()==member.full and b:FeedbackRecipient()==member.full and not p.feedback:IsEnabled()
        and q.recipient:GetText():find(member.full,1,true),"visible full Forever character name")
    p.search:SetText("no match")
    owner.click(p.resetFeedback)
    world:Advance(3)
    check(not a:FeedbackRecipient() and not b:FeedbackRecipient() and p.recipient:GetText():find(owner.full,1,true)
        and q.recipient:GetText():find(owner.full,1,true),"clear independently of the current search")
end
print("Feedback access: "..checks.." checks passed (offline)")
