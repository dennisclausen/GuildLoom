-- Use the real plugin, access rules, report queue and UI with WoW frames.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function exercise(locale,style)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function player(name,guild)
        local c=login(name,guild,{GuildLoomDB={style=style}},nil,true,locale)
        c.e.UIParent:SetSize(800,550)
        return c
    end
    local owner=player("Mira","stories")
    local a=owner.ns
    assert(a.Access:Create(a.db.label,a.db.guilds,a.Crypto.SHA256("offline inbox UI")))
    local member=player("June","ZDF Fernsehgarten")
    local b=member.ns
    assert(b.Access:Join(assert(a.Access:Invite("member"))))
    local function click(button)
        assert(button and button:IsVisible(),"hidden inbox control")
        member.click(button)
    end
    local v,n,L=b.InboxUI,b.NetworkReports,b.L
    member.e.SlashCmdList.GUILDLOOM("reports")
    local f=assert(v.window)
    local form,r,d=f.form,f.review,f.detail
    check(f:IsVisible() and form:IsVisible() and not f.tabs.inbox:IsVisible() and f.tabs.sent:IsVisible(),"members start on new report")
    check(f:GetWidth()*f.scale<=776 and f:GetHeight()*f.scale<=526,"small screen fit")
    check(form.recipient:GetText():find(owner.full,1,true) and v.kind==1 and not form.files[3]:IsEnabled(),
        "explicit recipient without diagnostics by default")
    check(form.title.maxBytes==96 and form.details.maxBytes==1200,"respect wire limits")
    click(form.review)
    check(f.message:GetText()~="" and not r:IsVisible() and #n:Sent()==0,"reject empty form")
    form.title:SetText("Broken layout")
    form.details:SetText("Open the UI.\nThe left column disappears.")
    form.details:SetFocus();v:Changed()
    check(form.details.focused and form.details:GetText():find("disappears"),"do not disrupt active typing")
    click(form.review)
    check(v.draft.attachment=="" and r.edit:GetText()==n:Copy(v.draft) and #n:Sent()==0,"mandatory exact review")
    click(r.back)
    check(form.title:GetText()=="Broken layout" and not v.draft and r.edit:GetText()=="","edit before delivery")
    click(form.files[2]);click(form.review)
    check(v.draft.attachment==b.Reports:Export() and r.edit:GetText():find("71619"),"optional system attachment")
    click(r.back)
    local error=assert(b.Reports:Capture("GuildLoom/UI.lua:583: bad argument #2 to 'SetText' (private payload)"))
    click(f.tabs["local"])
    local viewer=assert(b.ReportUI.window)
    check(viewer:IsVisible() and viewer.loomBack:IsVisible() and not f:IsVisible(),"local viewer through navigation")
    click(viewer.loomBack)
    check(f:IsVisible() and form.files[3]:IsEnabled() and form.title:GetText()=="Broken layout","return to original draft")
    click(form.files[3])
    assert(b.Reports:Capture("GuildLoom/AccessUI.lua:45: bad argument #3 to 'SetFont'"))
    click(form.review)
    check(v.draft.attachment==b.Reports:Export(error) and not r.edit:GetText():find("private payload"),"freeze selected diagnostics")
    click(r.copy)
    local body=r.edit:GetText()
    v:Changed()
    check(r.edit.highlighted and r.edit.focused and body==n:Copy(v.draft),"select reviewed text")
    b.db.shareRoster=false
    click(r.send)
    check(r:IsVisible() and #n:Sent()==0 and f.message:GetText()~="","failed submit preserves review")
    b.db.shareRoster=true
    click(r.send)
    check(v.mode=="sent" and #n:Sent()==1 and d.edit:GetText()==body and d.status:GetText()==L["Queued"],"send once after review")
    check(form.title:GetText()=="" and form.details:GetText()=="" and v.kind==1 and not v.draft,"clear submitted data")
    check(not d.resolve:IsVisible() and d.delete.label:GetText()==L["Cancel delivery"],"only inbox entries can be resolved")
    click(d.delete)
    check(d.delete.label:GetText()==L["Confirm"] and #n:Sent()==1,"confirm cancellation")
    n:Sent()[1].delivered=member.e.GetServerTime();v:Changed()
    check(d.status:GetText()==L["Delivered"] and not v.confirm,"delivery during confirmation cancels stale action")
    click(d.delete);click(d.delete)
    check(#n:Sent()==0 and d.empty:IsVisible() and d.edit:GetText()=="","delete delivered local copy")
    click(d.create)
    form.title:SetText("Second issue");form.details:SetText("Details");click(form.review);click(r.send)
    n:Sent()[1].created=member.e.GetServerTime()-604800;v:Changed()
    check(d.status:GetText()==L["Expired"] and d.delete.label:GetText()==L["Delete report"],"expiry boundary")
    click(f.tabs.new)
    form.title:SetText("Cancel this");form.details:SetText("Details");click(form.review);click(r.send)
    click(d.delete);click(d.delete)
    check(#n:Sent()==1 and n:Sent()[1].title=="Second issue" and d.status:GetText()==L["Expired"],
        "stop retrying only the selected queued report")
    click(f.tabs.new)
    form.title:SetText("Temporary content")
    click(f.close)
    check(form.title:GetText()=="" and not f:IsVisible(),"close wipes draft")

    local u,N=a.InboxUI,a.NetworkReports
    a.Plugins:Open()
    local manager=a.PluginUI.window
    a.Plugins:Open("reports")
    local g=assert(u.window)
    check(g:IsVisible() and g.tabs.inbox:IsVisible() and not g.tabs.sent:IsVisible() and g.detail.empty:IsVisible(),
        "owner starts in private inbox")
    click(g.detail.create)
    g.form.title:SetText("Owner report");g.form.details:SetText("Steps")
    click(g.form.review);click(g.review.send)
    local first=N:Inbox()[1]
    check(first and g.detail.author:GetText()==owner.full and #N:Sent()==0,"owner saves locally")
    click(g.detail.copy)
    local copied=g.detail.edit:GetText()
    check(copied==N:Copy(first) and not copied:find(owner.full,1,true),"copy omits author")
    for i=1,6 do assert(N:Submit(assert(N:Compose("Issue "..i,"Description","")))) end
    check(u.selected==first and u.page==2 and g.detail.edit.focused and g.detail.edit:GetText()==copied,
        "incoming reports retain selection and copy focus")
    click(g.list.prev);click(g.list.rows[2])
    local entry=N:Inbox()[2]
    check(u.selected==entry and g.detail.edit:GetText()==N:Copy(entry),"select inbox report")
    click(g.detail.resolve)
    check(entry.resolved and g.detail.status:GetText()==L["Resolved"],"resolve")
    click(g.detail.resolve)
    check(not entry.resolved and g.detail.status:GetText()==L["Open"],"reopen")
    click(g.detail.delete);click(g.list.rows[3])
    check(not u.confirm and #N:Inbox()==7,"selection change cancels deletion")
    click(g.detail.delete);click(g.detail.delete)
    check(#N:Inbox()==6 and not g.list.next:IsVisible(),"confirmed deletion updates paging")
    click(g.loomBack)
    check(manager:IsVisible() and not g:IsVisible() and g.detail.edit:GetText()=="","back clears recipient preview")
    owner.e.SlashCmdList.GUILDLOOM("bug")
    check(g.form:IsVisible(),"direct new report shortcut")
    g.form.title:SetText("Draft");g.form.details:SetText("Secret");g.form.details:SetFocus()
    a.Access.account.disabled=true;u:Changed()
    check(not g:IsVisible() and g.form.details:GetText()=="" and not g.form.details.focused,"lost access clears draft")
end
local function ideas(locale,style)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(name,guild)
        return login(name,guild,{GuildLoomDB={style=style}},nil,true,locale)
    end
    local admin=join("Mira","stories")
    local member=join("June","ZDF Fernsehgarten")
    local a,b=admin.ns,member.ns
    local slash=member.e.SlashCmdList.GUILDLOOM
    local function click(button)
        assert(button and button:IsVisible(),"hidden suggestion control")
        member.click(button)
    end
    slash("vorschlag")
    check(not b.InboxUI.window,"no network submission before joining")
    assert(a.Access:Create(a.db.label,a.db.guilds,a.Crypto.SHA256("offline suggestion UI")))
    assert(b.Access:Join(assert(a.Access:Invite("member"))))
    world:Advance(14)
    slash("bug")
    local v,n,L=b.InboxUI,b.NetworkReports,b.L
    local f=v.window
    local issue,idea,review=f.form,f.idea,f.review
    issue.title:SetText("Bug draft");issue.details:SetText("Steps")
    click(issue.files[2])
    click(f.tabs.suggestion)
    check(idea:IsVisible() and not issue:IsVisible() and not idea.files and idea.title.maxBytes==83,
        "distinct suggestion form without an attachment selector")
    click(idea.review)
    check(idea:IsVisible() and f.message:GetText()~="" and not v.draft,"no empty ideas")
    idea.title:SetText("Invite reminders")
    idea.details:SetText("Let me choose a reminder before the pull.")
    click(f.tabs.new)
    check(issue.title:GetText()=="Bug draft" and v.kind==2,"return to existing bug and chosen diagnostics")
    slash("vorschlag")
    check(idea:IsVisible() and idea.title:GetText()=="Invite reminders","German shortcut restores in-progress idea")
    click(idea.review)
    check(review:IsVisible() and v.draft.category=="suggestion" and review.send.label:GetText()==L["Send suggestion"]
        and not review.edit:GetText():find("Diagnostics") and #n:Sent()==0,"no hidden bug attachment in preview")
    click(review.back)
    check(idea:IsVisible() and idea.details:GetText():find("reminder"),"return to correct draft from review")
    click(idea.review);click(review.send)
    check(n:Sent()[1].category=="suggestion" and idea.title:GetText()=="" and issue.title:GetText()=="Bug draft",
        "submit only the reviewed draft")
    click(f.list.filters.bug)
    check(f.detail.empty:IsVisible() and not f.detail.contents:IsVisible() and f.detail.edit:GetText()=="",
        "empty filter clears the previous copy")
    click(f.list.filters.suggestion)
    check(f.list.rows[1].entry==n:Sent()[1] and f.list.rows[1].categoryLabel:GetText():find(L["Idea"],1,true),
        "sender can identify and filter suggestions")
    world:Advance(12)
    admin.e.SlashCmdList.GUILDLOOM("reports")
    local g=a.InboxUI.window
    check(g.detail.author:GetText()==member.full and g.detail.edit:GetText():find("[Suggestion] Invite reminders",1,true),
        "owner sees incoming idea")
    click(g.detail.copy)
    check(g.detail.edit.highlighted and not g.detail.edit:GetText():find(member.full,1,true),"copy omits automatic sender")
    click(g.detail.resolve)
    for i=1,7 do assert(a.NetworkReports:Submit(assert(a.NetworkReports:Compose("Bug "..i,"Description")))) end
    click(g.list.filters.suggestion)
    check(a.InboxUI.pages==1 and g.detail.status:GetText()==L["Resolved"] and not g.list.next:IsVisible(),
        "filter applies before pagination and preserves resolved state")
    click(g.detail.delete);click(g.list.filters.bug)
    check(not a.InboxUI.confirm and a.InboxUI.pages==2 and #a.NetworkReports:Inbox()==8,"filter switch cancels deletion")
    click(g.list.filters.all)
    check(g.list.rows[1].categoryLabel:GetText():find(L["Bug"],1,true),"combined list labels bugs")
    admin.e.SlashCmdList.GUILDLOOM("suggest")
    check(g.idea:IsVisible() and not g.tabs.sent:IsVisible(),"owner shortcut for private idea")
    g.idea.title:SetText("Improve navigation");g.idea.details:SetText("Add a shortcut.")
    click(g.idea.review);click(g.review.send)
    check(a.NetworkReports:Inbox()[1].category=="suggestion" and g.detail.author:GetText()==admin.full,
        "owner saves their own idea in the inbox")
    slash("idee");idea.title:SetText("Do not retain")
    assert(b.Plugins:SetEnabled("reports",false))
    check(not f:IsVisible() and idea.title:GetText()=="" and issue.title:GetText()=="","disable wipes both drafts")
end
local function delegation(locale,style)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(name,guild)
        local player=login(name,guild,{GuildLoomDB={style=style}},nil,true,locale)
        player.e.UIParent:SetSize(800,550)
        return player
    end
    local owner=join("Mira","stories")
    local writer=join("June","ZDF Fernsehgarten")
    local recipient=join("Max","stories")
    local a,b,c=owner.ns,writer.ns,recipient.ns
    local function click(button)
        assert(button and button:IsVisible() and button:IsEnabled(),"unavailable feedback control")
        writer.click(button)
    end
    assert(a.Access:Create(a.db.label,a.db.guilds,a.Crypto.SHA256("offline feedback UI")))
    local invite=assert(a.Access:Invite("member"))
    assert(b.Access:Join(invite))
    assert(c.Access:Join(invite))
    world:Advance(16)
    writer.e.SlashCmdList.GUILDLOOM("suggest")
    local f,L=assert(b.InboxUI.window),b.L
    f.idea.title:SetText("Calendar");f.idea.details:SetText("Show holidays.")
    click(f.idea.review)
    recipient.e.SlashCmdList.GUILDLOOM("bug")
    local g=assert(c.InboxUI.window)
    g.form.details:SetText("In progress");g.form.details:SetFocus()
    assert(a.Access:SetFeedbackRecipient(recipient.full))
    world:Advance(5)
    check(g.tabs.inbox:IsVisible() and g.tabs.sent:IsVisible() and g.form.details.focused
        and g.form.details:GetText()=="In progress","delegate gains the inbox without losing an active draft")
    local right=0
    for _,id in ipairs({"inbox","new","suggestion","sent","local"}) do
        local tab=g.tabs[id]
        check(tab:IsVisible() and tab.label:GetUnboundedStringWidth()<=tab.label:GetWidth(),"tab label fits "..id)
        if style=="classic" then
            local _,x=tab:GetPoint()
            check(x>=right and x+tab:GetWidth()<=g:GetWidth()-18,"five tabs fit in Classic")
            right=x+tab:GetWidth()
        end
    end
    check(f.review.recipient:GetText():find(owner.full,1,true) and not f.review.send:IsEnabled()
        and f.message:GetText()==L["The recipient changed. Edit and review your message again."],
        "a new assignment cannot silently redirect the preview")
    click(f.review.back)
    check(f.idea.recipient:GetText():find(recipient.full,1,true) and f.idea.title:GetText()=="Calendar",
        "edit retains the idea and shows the new recipient")
    click(f.idea.review)
    check(f.review.send:IsEnabled() and f.review.recipient:GetText():find(recipient.full,1,true),
        "new review allows sending to the delegate")
    click(f.review.send)
    check(f.detail.author:GetText()==recipient.full and not f.detail.resolve:IsVisible(),"sent item shows reviewed character")
    world:Advance(10)
    recipient.e.SlashCmdList.GUILDLOOM("reports")
    check(g.list:IsVisible() and g.detail.resolve:IsVisible() and g.detail.author:GetText()==writer.full
        and g.detail.edit:GetText():find("Calendar",1,true),"delegate opens directly in the private inbox")
    click(g.detail.resolve)
    check(g.detail.status:GetText()==L["Resolved"],"delegate manages incoming suggestions")
    click(g.tabs.suggestion)
    g.idea.title:SetText("My idea");g.idea.details:SetText("New map icons.")
    click(g.idea.review)
    check(g.review.recipient:GetText():find(recipient.full,1,true) and g.review.send.label:GetText()==L["Save suggestion"],
        "the recipient reviews their own idea as a local copy")
    click(g.review.send)
    check(c.InboxUI.mode=="inbox" and g.detail.author:GetText()==recipient.full and #c.NetworkReports:Sent()==0,
        "saving an idea locally opens the delegate inbox")
    click(g.tabs.new)
    check(g.form.recipient:GetText():find(owner.full,1,true) and g.form.details:GetText()=="In progress",
        "delegate can still send a separate bug report to the owner")
    g.form.title:SetText("UI trouble");click(g.form.review);click(g.review.send)
    check(c.InboxUI.mode=="sent" and g.detail.author:GetText()==owner.full and not g.detail.resolve:IsVisible(),
        "delegate's outgoing bug opens Sent")
    click(g.tabs.inbox)
    owner.e.SlashCmdList.GUILDLOOM("suggest")
    local h=assert(a.InboxUI.window)
    h.idea.title:SetText("Reminders");h.idea.details:SetText("Optional sounds.")
    click(h.idea.review);click(h.review.send)
    check(h.tabs.inbox:IsVisible() and h.tabs.sent:IsVisible() and h.detail.author:GetText()==recipient.full,
        "owner can send an idea to the designated character")
    world:Advance(10)
    -- Keep this delivery queued until the owner revokes the assignment.
    local api=writer.e.C_ChatInfo
    local send=api.SendAddonMessage
    api.SendAddonMessage=function(prefix,...)
        if prefix==b.NetworkReports.PREFIX then return 0 end
        return send(prefix,...)
    end
    click(f.tabs.suggestion)
    f.idea.title:SetText("Time zones");f.idea.details:SetText("Display local times.")
    click(f.idea.review);click(f.review.send)
    click(f.tabs.suggestion);f.idea.title:SetText("Unsent idea")
    click(f.tabs.new);f.form.details:SetText("Unsent bug");click(f.form.files[2])
    click(f.tabs.sent)
    assert(a.Access:SetFeedbackRecipient(nil))
    world:Advance(5)
    api.SendAddonMessage=send
    check(not g.tabs.inbox:IsVisible() and not g.detail:IsVisible() and g.detail.edit:GetText()==""
        and g.detail.author:GetText()=="" and not g.list.rows[1].entry,"revoke clears visible and hidden inbox details")
    check(h.tabs.sent:IsVisible() and h.detail.author:GetText()==recipient.full,"owner retains Sent history after revocation")
    check(f.detail.status:GetText()==L["Stopped"] and f.detail.author:GetText()==recipient.full and f.detail.retry:IsVisible(),
        "stopped delivery retains its original destination")
    click(f.detail.retry)
    check(f.review.recipient:GetText():find(owner.full,1,true) and f.review.edit:GetText():find("Time zones",1,true)
        and #b.NetworkReports:Sent()==2,"review again shows the new target without submitting")
    assert(a.Access:SetFeedbackRecipient(recipient.full))
    world:Advance(5)
    check(not f.review.send:IsEnabled() and f.review.recipient:GetText():find(owner.full,1,true)
        and f.message:GetText()==L["The recipient changed. Go back and review your message again."],
        "a second reassignment invalidates the retry preview too")
    assert(a.Access:SetFeedbackRecipient(nil))
    world:Advance(5)
    check(not f.review.send:IsEnabled(),"a later assignment back to the same person also needs a fresh review")
    click(f.review.back)
    check(f.detail.retry:IsVisible() and f.detail.author:GetText()==recipient.full,"cancel returns to the stopped message")
    click(f.detail.retry);click(f.review.send)
    check(f.detail.author:GetText()==owner.full and f.idea.title:GetText()=="Unsent idea"
        and f.form.details:GetText()=="Unsent bug" and b.InboxUI.kind==2,"resubmit preserves both drafts and diagnostics")
    world:Advance(10)
    check(f.detail.status:GetText()==L["Delivered"] and a.NetworkReports:Inbox()[1].title=="Time zones",
        "reviewed replacement reaches the owner")
end
for _,style in ipairs({"modern","classic"}) do
    for _,locale in ipairs({"enUS","deDE"}) do exercise(locale,style);ideas(locale,style);delegation(locale,style) end
end
print("Report inbox UI: "..checks.." checks passed (offline)")
