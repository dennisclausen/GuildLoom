local addon,child=...
local ns,M=GuildLoom_BundledPlugin(addon)
if not M or not ns.UI or not ns.UI.Widgets then return end
local L,W,N,A=ns.L,ns.UI.Widgets,ns.NetworkReports,ns.Access
local unpack=unpack or table.unpack
local V={page=1}
ns.InboxUI=V

local tabs={{"inbox",L["Inbox"],"requests"},{"new",L["Report a bug"],"create"},
    {"suggestion",L["Share an idea"],"star"},
    {"sent",L["Sent reports"],"ledger"},{"local",L["Local Lua errors"],"settings"}}
local filters={{"all",L["All"],68},{"bug",L["Bugs"],80},{"suggestion",L["Suggestions"],112}}
local shortcut=L["Press Ctrl+C to copy (Cmd+C on Mac)."]
local function allowed()
    return ns.Plugins:IsEnabled("reports") and V.network==ns.db.network
        and V.owner==A.account.owner and V.main==A.account.main
end
local function label(parent,text,x,y,w,size,wrap)
    local t=W.text(parent,size or 13,"TOPLEFT",x,-y,w)
    if wrap then t:SetWordWrap(true);t:SetHeight(wrap) end
    t:SetText(text)
    return t
end
local function panel(parent,x,y,w,h)
    local p=W.surface("Frame",nil,parent)
    p:SetPoint("TOPLEFT",x,-y);p:SetSize(w,h)
    return p
end
local function button(parent,title,x,y,w,fn,role)
    local b=W.button(parent,title,w,x,-y,function(self)
        if not V.window:IsShown() then return end
        if not allowed() then V:Close();return end
        fn(self)
    end)
    b:SetHeight(31)
    W.skin(b,role or "button")
    return b
end
local function message(value,warn)
    local p,t=W.theme(),V.window.message
    t:SetText(ns:SafeText(value))
    t:SetTextColor(unpack(warn and p.gold or p.accent))
end
local function clearForm(a)
    a.title:ClearFocus();a.details:ClearFocus()
    a.title:SetText("");a.details:SetText("")
end
local function resetDraft(category)
    if category~="suggestion" then
        clearForm(V.window.form)
        V.attachment,V.kind="",1
    end
    if category~="bug" then clearForm(V.window.idea) end
    V.draft,V.retry=nil,nil
    V.window.review.edit:Display(nil)
end
local function switch(mode)
    V.mode,V.page,V.selected,V.confirm=mode,1,nil,nil
    V:Refresh()
end
local function navigation(b)
    if b.mode=="local" then
        -- Returning from the local viewer must preserve unsent input.
        V.toLocal=true
        ns.ReportUI:Open()
        V.toLocal=nil
    else switch(b.mode) end
end
local function selectFile(b)
    local r=ns.Reports:List()[1]
    if b.index==3 and not r then return end
    -- Freeze diagnostics at selection time, even if a different error
    -- occurs while the player is still writing or reviewing the report.
    V.kind=b.index
    V.attachment=b.index==1 and "" or ns.Reports:Export(b.index==3 and r or nil)
    V:Refresh()
end
local function review()
    local idea=V.mode=="suggestion"
    local f=idea and V.window.idea or V.window.form
    local draft,err=N:Compose(f.title:GetText(),f.details:GetText(),idea and "" or V.attachment,idea and "suggestion" or "bug")
    if not draft then message(err,true);return end
    V.draft=draft
    switch("review")
end
-- A stopped delivery can be reviewed for a new recipient without touching
-- either of the writer's unsent drafts or the selected diagnostics.
local function reviewAgain()
    local r=V.selected
    if V.mode~="sent" or not r or r.delivered or N:IsCurrent(r) then return end
    local draft,err=N:Compose(r.title,r.details,r.attachment,r.category)
    if not draft then message(err,true);return end
    V.draft,V.retry=draft,r
    switch("review")
end
local function send()
    if V.mode~="review" or not V.draft then return end
    local localCopy=N:IsLocal(V.draft.target)
    local ok,err=N:Submit(V.draft)
    if not ok then message(err,true);return end
    local category=V.draft.category
    if not V.retry then resetDraft(category) end
    V.filter="all"
    switch(localCopy and "inbox" or "sent")
    message(localCopy and L["Saved in your inbox."] or category=="suggestion" and L["Suggestion queued. Check Sent reports for delivery."]
        or L["Report queued. Check Sent reports for delivery."])
end
local function buildForm(body,idea)
    local form=panel(body,0,0,802,448)
    form.recipient=label(form,"",18,6,766,16,38)
    form.policy=label(form,"",18,43,766,13,32)
    form.title=W.input(form,L["Title"],18,-80,766,32)
    local prompt=idea and L["What would you change? Who would benefit, and how?"] or L["What did you do? What did you expect? What happened instead?"]
    form.details=W.input(form,prompt,18,-147,766,idea and 209 or 139,true)
    if form.title.SetMaxBytes then form.title:SetMaxBytes(idea and N.suggestionTitleBytes or 96);form.details:SetMaxBytes(1200) end
    form.title:SetScript("OnEnterPressed",function() form.details:SetFocus() end)
    if idea then
        form.hint=label(form,L["Only your text and the addon version and time are included. Keep keys and invitations private."],18,388,530,13,46)
        form.review=button(form,L["Review suggestion"],561,398,223,review,"primary")
        return form
    end
    form.files={}
    form.caption=label(form,L["Optional diagnostics"],18,323,766)
    for i,name in ipairs({L["No attachment"],L["System report"],L["Latest Lua error"]}) do
        local b=button(form,name,18+(i-1)*258,345,250,selectFile)
        b.index=i;form.files[i]=b
    end
    form.hint=label(form,L["Check the full report before sending. Never include keys or invitations."],18,388,530,13,46)
    form.review=button(form,L["Review report"],561,398,223,review,"primary")
    return form
end
local function buildReview(body)
    local r=panel(body,0,0,802,448)
    r.recipient=label(r,"",18,3,766,15,38)
    r.field=panel(r,17,45,768,337)
    r.edit=child.ReportText(r.field)
    r.back=button(r,L["Edit report"],18,398,180,function()
        if V.retry then
            V.mode,V.selected="sent",V.retry
            V:Refresh()
        else switch(V.draft and V.draft.category=="suggestion" and "suggestion" or "new") end
    end)
    r.copy=button(r,L["Select report"],211,398,180,function() r.edit:SelectReport();message(shortcut) end)
    r.send=button(r,L["Send report"],561,398,223,send,"primary")
    return r
end

local statusNames={resolved=L["Resolved"],open=L["Open"],delivered=L["Delivered"],expired=L["Expired"],
    queued=L["Queued"],stopped=L["Stopped"]}
local function state(r)
    if V.mode=="inbox" then return r.resolved and "resolved" or "open" end
    if r.delivered then return "delivered" end
    if r.created+604800<=GetServerTime() then return "expired" end
    if not N:IsCurrent(r) then return "stopped" end
    return "queued"
end
local function choose(row)
    if not allowed() then V:Close();return end
    V.selected,V.confirm=row.entry,nil
    V:Refresh()
end
local function page(step)
    V.page,V.selected,V.confirm=V.page+step,nil,nil
    V:Refresh()
end
local function remove()
    local r=V.selected
    if not r then return end
    if not V.confirm or V.confirm~=state(r) then
        V.confirm=state(r)
        V:Refresh()
        return
    end
    V.selected,V.confirm=nil,nil
    N:Remove(r)
end
local function buildList(body)
    local list=panel(body,0,0,284,448)
    list.filters={}
    local x=8
    for _,spec in ipairs(filters) do
        local b=button(list,spec[2],x,6,spec[3],function(row)
            V.filter=row.category
            switch(V.mode)
        end,"tab")
        b.category=spec[1]
        list.filters[b.category]=b
        x=x+spec[3]+4
    end
    list.rows={}
    for i=1,6 do
        local b=CreateFrame("Button",nil,list)
        b:SetSize(274,59);b:SetPoint("TOPLEFT",5,-41-(i-1)*60)
        b.title=label(b,"",10,8,254,14)
        b.categoryLabel=label(b,"",10,33,45,12)
        b.when=label(b,"",57,33,132,12)
        b.status=label(b,"",190,33,74,12)
        b.status:SetJustifyH("RIGHT")
        local hover=b:CreateTexture(nil,"HIGHLIGHT")
        hover:SetAllPoints();hover:SetColorTexture(1,1,1,.08)
        b:SetScript("OnClick",choose)
        list.rows[i]=b
    end
    list.prev=button(list,"<",12,405,36,function() page(-1) end)
    list.next=button(list,">",236,405,36,function() page(1) end)
    list.page=label(list,"",52,412,180)
    list.page:SetJustifyH("CENTER")
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel",function(_,d)
        if allowed() and (d>0 and V.page>1 or d<0 and V.page<V.pages) then page(d>0 and -1 or 1) end
    end)
    local d=panel(body,296,0,506,448)
    d.empty=label(d,"",42,161,422,15,62)
    d.empty:SetJustifyH("CENTER")
    d.create=button(d,L["Report a bug"],145,237,216,function()
        switch(V.filter=="suggestion" and "suggestion" or "new")
    end,"primary")
    d.contents=CreateFrame("Frame",nil,d);d.contents:SetAllPoints()
    local c=d.contents
    d.author=label(c,"",14,14,341,15)
    d.status=label(c,"",359,14,133,14)
    d.status:SetJustifyH("RIGHT")
    d.field=panel(c,14,45,478,337)
    d.edit=child.ReportText(d.field)
    d.copy=button(c,L["Select report"],14,398,159,function()
        V.confirm=nil;V:Refresh();d.edit:SelectReport();message(shortcut)
    end,"primary")
    d.resolve=button(c,L["Resolve"],183,398,142,function()
        V.confirm=nil
        if V.selected then N:Resolve(V.selected) end
    end)
    d.retry=button(c,L["Review again"],183,398,142,reviewAgain)
    d.delete=button(c,"",335,398,157,remove,"danger")
    return list,d
end

local function clearRow(row)
    if not row.entry then return end
    row.entry=nil
    row.title:SetText("");row.categoryLabel:SetText("");row.when:SetText("");row.status:SetText("")
end
local function clearList(f)
    V.selected,V.confirm=nil,nil
    f.detail.edit:Display(nil);f.detail.author:SetText("");f.detail.status:SetText("")
    for _,row in ipairs(f.list.rows) do clearRow(row) end
end
local function renderList(f,p)
    local list,d=f.list,f.detail
    local inbox=V.mode=="inbox"
    local rows={}
    for _,r in ipairs(inbox and N:Inbox() or N:Sent()) do
        if V.filter=="all" or V.filter==r.category then rows[#rows+1]=r end
    end
    for id,b in pairs(list.filters) do
        W.skin(b,"tab",V.filter==id)
        if ns.db.style=="classic" then b.label:SetTextColor(unpack(V.filter==id and p.accent or p.muted)) end
    end
    local selected
    for i,r in ipairs(rows) do if r==V.selected then selected=r;V.page=math.ceil(i/#list.rows);break end end
    V.pages=math.max(1,math.ceil(#rows/#list.rows))
    V.page=math.max(1,math.min(V.page,V.pages))
    local offset=(V.page-1)*#list.rows
    if not selected then selected=rows[offset+1];V.confirm=nil end
    V.selected=selected
    f.title:SetText((inbox and L["Inbox"] or L["Sent reports"]).."  ·  "..#rows)
    for i,b in ipairs(list.rows) do
        local r=rows[offset+i]
        b:SetShown(r~=nil)
        if r then
            b.entry=r
            W.stripe(b,i,selected==r)
            local kind=r.category=="suggestion" and L["Idea"] or L["Bug"]
            b.categoryLabel:SetText(kind)
            b.categoryLabel:SetTextColor(unpack(r.category=="suggestion" and p.accent or p.muted))
            b.title:SetText(ns:SafeText(r.title))
            b.title:SetTextColor(unpack(selected==r and p.accent or p.text))
            b.status:SetText(statusNames[state(r)]);b.status:SetTextColor(unpack(p.gold))
            b.when:SetText((ns.Community.FormatUTC(r.created) or "—").." UTC")
            b.when:SetTextColor(unpack(p.muted))
        else clearRow(b) end
    end
    list.page:SetText(V.page.." / "..V.pages)
    list.prev:SetEnabled(V.page>1);list.next:SetEnabled(V.page<V.pages)
    for _,obj in ipairs({list.prev,list.page,list.next}) do obj:SetShown(V.pages>1) end
    d.empty:SetShown(not selected);d.create:SetShown(not selected);d.contents:SetShown(selected~=nil)
    d.empty:SetText(V.filter=="suggestion" and L["No suggestions yet."] or V.filter=="bug" and L["No bug reports yet."]
        or inbox and L["No reports received yet."] or L["No reports sent yet."])
    d.create.label:SetText(V.filter=="suggestion" and L["Share an idea"] or L["Report a bug"])
    if not selected then clearList(f);message("");return end
    d.edit:Display(N:Copy(selected))
    local status=state(selected)
    if V.confirm~=status then V.confirm=nil end
    local pending=status=="queued"
    d.author:SetText(ns:SafeText(inbox and selected.author or selected.target or V.owner))
    d.status:SetText(statusNames[status]);d.status:SetTextColor(unpack(p.accent))
    d.resolve:SetShown(inbox)
    d.retry:SetShown(status=="stopped")
    d.resolve.label:SetText(selected.resolved and L["Reopen"] or L["Resolve"])
    d.delete.label:SetText(V.confirm and L["Confirm"] or pending and L["Cancel delivery"] or L["Delete report"])
    if V.confirm then
        message(pending and L["Stop retrying and remove this report? Copies already received will remain."]
            or L["Delete this local copy? Other copies will remain."],true)
    elseif pending then
        message(L["Waiting for the recipient. Both players need the plugin and sharing enabled. Delivery expires after 7 days."])
    elseif status=="stopped" then
        message(L["The recipient changed. Delivery stopped. Choose Review again to check the new recipient before resending."],true)
    else message(shortcut) end
end

local function reset(f)
    resetDraft()
    clearList(f)
    f.form.recipient:SetText("");f.review.recipient:SetText("");f.subtitle:SetText("")
    f.idea.recipient:SetText("")
    V.network,V.main,V.owner=nil,nil,nil
end
local function build()
    local f=W.surface("Frame","GuildLoomInboxWindow",UIParent)
    f:Hide();f:SetFrameStrata("HIGH");f:SetPoint("CENTER");W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomInboxWindow" end
    ns.UI:AddBackButton(f,694)
    local c=CreateFrame("Frame",nil,f)
    f.content=c
    f.close=W.button(c,"×",28,794,-13,function() V:Close() end)
    f.title=label(c,"",18,9,626,23)
    f.subtitle=label(c,"",19,43,621,13)
    f.tabs={}
    for _,t in ipairs(tabs) do
        local b=button(f,t[2],0,0,190,navigation)
        b.mode=t[1];f.tabs[t[1]]=b
    end
    local body=CreateFrame("Frame",nil,c)
    body:SetSize(802,448)
    f.body=body
    f.form=buildForm(body)
    f.idea=buildForm(body,true)
    f.review=buildReview(body)
    f.list,f.detail=buildList(body)
    f.message=label(c,"",18,565,802,13,34)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",function() V:Refresh() end)
    f:SetScript("OnShow",function() V:Refresh() end)
    f:SetScript("OnHide",function()
        f.form.title:ClearFocus();f.form.details:ClearFocus()
        f.idea.title:ClearFocus();f.idea.details:ClearFocus()
        f.review.edit:ClearFocus();f.detail.edit:ClearFocus()
        if V.toLocal then clearList(f) else reset(f) end
    end)
    V.window=f
end

function V:Refresh()
    local f=self.window
    if not f or not f:IsShown() then return end
    if not allowed() then self:Close();return end
    local p,modern=W.theme(),ns.db.style=="modern"
    local inbox=N:CanInbox()
    local sent=not inbox or A.FeedbackRecipient and A:FeedbackRecipient()~=nil or #N:Sent()>0
    if self.mode=="inbox" and not inbox then self.mode="new" end
    if self.mode=="sent" and not sent then self.mode="inbox" end
    local writing,reviewing=self.mode=="new" or self.mode=="suggestion",self.mode=="review"
    local idea=self.mode=="suggestion" or reviewing and self.draft.category=="suggestion"
    W.shell(f,f.content,838,604,"requests",L["Bugs & suggestions"],ns.db.style)
    f.title:SetFont(p.heading,23,"")
    f.title:SetText(reviewing and (idea and L["Review suggestion"] or L["Review report"])
        or writing and (idea and L["Share an idea"] or L["Report a bug"])
        or self.mode=="inbox" and L["Inbox"] or L["Sent reports"])
    f.subtitle:SetText(ns:SafeText(ns.db.label));f.subtitle:SetTextColor(unpack(p.muted))
    f.body:ClearAllPoints();f.body:SetPoint("TOPLEFT",18,modern and -92 or -110)
    f.message:ClearAllPoints();f.message:SetPoint("TOPLEFT",18,modern and -549 or -564)
    local index,step=0,inbox and sent and 161 or 202
    for _,t in ipairs(tabs) do
        local id=t[1]
        local b=f.tabs[id]
        local visible=(id~="inbox" or inbox) and (id~="sent" or sent)
        b:SetShown(visible)
        if visible then
            index=index+1
            local selected=id==self.mode or reviewing and id==(idea and "suggestion" or "new")
            if modern then W.rail(b,f,index,t[3],selected)
            else
                b:ClearAllPoints();b:SetPoint("TOPLEFT",18+(index-1)*step,-68);b:SetSize(step-6,30)
                W.skin(b,"tab",selected)
                b.label:SetWidth(b:GetWidth()-10)
                b.label:SetTextColor(unpack(selected and p.accent or p.muted))
            end
        end
    end
    local a,r=idea and f.idea or f.form,f.review
    for _,form in ipairs({f.form,f.idea}) do
        form:SetShown(writing and form==a)
        if not form:IsShown() then form.title:ClearFocus();form.details:ClearFocus() end
    end
    r:SetShown(reviewing)
    f.list:SetShown(not writing and not reviewing);f.detail:SetShown(f.list:IsShown())
    if not reviewing then r.edit:Display(nil);self.draft,self.retry=nil,nil end
    if writing or reviewing then
        clearList(f)
        local card=writing and a or r
        local target=reviewing and self.draft.target or N:Recipient(idea and "suggestion" or "bug")
        local localCopy=N:IsLocal(target)
        card.recipient:SetText(localCopy and ns:SafeText(target).."  ·  "..L["This report stays in your inbox."] or
            string.format(L["Private report to %s. The recipient will see your character name."],ns:SafeText(target)))
        card.recipient:SetTextColor(unpack(p.accent))
        if writing then
            a.policy:SetText(localCopy and L["Write down a problem to review later or copy it for support."]
                or L["GuildLoom retries delivery for up to 7 days when both players are online."])
            a.policy:SetTextColor(unpack(p.muted));a.hint:SetTextColor(unpack(p.muted))
            for _,e in ipairs({a.title,a.details}) do
                e:SetFont(p.font,13,"");e:SetTextColor(unpack(p.text))
                W.skin(e.container,"input");e.caption:SetTextColor(unpack(p.accent))
            end
            if a.files then a.files[3]:SetEnabled(ns.Reports:List()[1]~=nil or self.kind==3) end
            for i,b in ipairs(a.files or {}) do
                W.skin(b,"tab",i==self.kind)
                if not modern then b.label:SetTextColor(unpack(i==self.kind and p.accent or p.muted)) end
            end
            message("")
        else
            W.skin(r.field,"input")
            r.edit:SetFont(p.font,13,"");r.edit:SetTextColor(unpack(p.text))
            r.edit:Display(N:Copy(self.draft))
            r.back.label:SetText(self.retry and L["Back"] or idea and L["Edit suggestion"] or L["Edit report"])
            r.send.label:SetText(idea and (localCopy and L["Save suggestion"] or L["Send suggestion"])
                or localCopy and L["Save report"] or L["Send report"])
            local current=N:IsCurrent(self.draft)
            r.send:SetEnabled(current)
            if current then message(L["Review the report before sharing."])
            else
                message(self.retry and L["The recipient changed. Go back and review your message again."]
                    or L["The recipient changed. Edit and review your message again."],true)
            end
        end
    else
        W.skin(f.detail.field,"input")
        f.detail.edit:SetFont(p.font,13,"");f.detail.edit:SetTextColor(unpack(p.text))
        renderList(f,p)
    end
    for _,card in ipairs({a,r,f.list,f.detail}) do W.skin(card,"card") end
end
function V:Changed()
    self:Refresh()
end
function V:Close()
    if not self.window then return end
    if self.window:IsShown() then self.window:Hide() else reset(self.window) end
end
function V:Open(mode)
    if not ns.Plugins:IsEnabled("reports") then self:Close();return end
    if not self.window then build() end
    local f=self.window
    if not allowed() then reset(f) end
    self.main,self.owner,self.network=A.account.main,A.account.owner,ns.db.network
    self.mode=mode=="suggestion" and "suggestion" or mode=="new" and "new" or N:CanInbox() and "inbox" or "new"
    self.filter="all"
    self.selected,self.confirm,self.page=nil,nil,1
    local shown=f:IsShown()
    ns.UI:Present(f)
    if shown then self:Refresh() end
end
