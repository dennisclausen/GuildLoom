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
    check(not d.resolve:IsVisible() and d.delete.label:GetText()==L["Cancel delivery"],"only owner resolves")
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
for _,style in ipairs({"modern","classic"}) do
    for _,locale in ipairs({"enUS","deDE"}) do exercise(locale,style) end
end
print("Report inbox UI: "..checks.." checks passed (offline)")
