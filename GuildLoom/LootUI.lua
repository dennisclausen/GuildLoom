local _,ns=...
local L,W=ns.L,ns.UI.Widgets
local unpack=unpack or table.unpack
local V={page=1}
ns.LootUI=V

local sections={
    {"history",L["Loot history"]},{"stats",L["Loot statistics"]},{"rclc","RCLootCouncil"},
    {"bis","That's My BiS"},{"import",L["Import lists"]},{"export",L["Export awards"]},
}
local filters={
    history={{"all",L["All"]},{"local",L["Local"]},{"shared",L["Shared"]},{"mine",L["My loot"]},{"event",L["Selected raid"]}},
    bis={{"all",L["All"]},{"wishlist",L["Wishlist"]},{"prio",L["Priority"]},{"received",L["Received"]},{"note",L["Notes"]}},
}
local kinds={};for _,pair in ipairs(filters.bis) do kinds[pair[1]]=pair[2] end
local PER_PAGE=8
local function enabled(tab)
    local council=ns.LootCouncil and ns.LootCouncil.enabled
    local bis=ns.BiS and ns.BiS.enabled
    if tab=="history" or tab=="stats" or tab=="rclc" then return council end
    if tab=="bis" or tab=="import" then return bis end
    if tab=="export" then return council and bis end
end
local function allowed(tab)
    return ns.Access:Can("other") and V.network==ns.db.network and enabled(tab or V.tab)
end
local function safe(value) return ns:SafeText(value) end
local function awardCount(n)
    return n==1 and L["1 award"] or string.format(L["%d awards"],n)
end
local function date(value)
    if type(value)=="number" then
        local utc=ns.Community.FormatUTC(value)
        return utc and utc.." UTC" or ""
    end
    if type(value)=="string" and value:match("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d$") then return value.." UTC" end
    return safe(value)
end
local function itemName(r)
    local link=tostring(r.item or "")
    local name=link:match("|h%[(.-)%]|h")
    if name then return safe(name) end
    if link~="" then return safe(link) end
    return r.itemID and ("#"..r.itemID) or "—"
end
local function join(...)
    local pieces={}
    for i=1,select("#",...) do
        local text=select(i,...)
        if text and text~="" then pieces[#pieces+1]=text end
    end
    return table.concat(pieces,"  ·  ")
end

local function label(parent,text,x,y,w,size,color,heading,wrap)
    local t=W.text(parent,size or 13,"TOPLEFT",x,-y,w)
    if wrap then
        t:SetWordWrap(true);t:SetHeight(wrap)
        if t.SetJustifyV then t:SetJustifyV("TOP") end
    end
    t:SetText(text)
    V.labels[#V.labels+1]={t,size or 13,color or "text",heading}
    return t
end
local function box(parent,x,y,w,h,role)
    local b=W.surface("Frame",nil,parent)
    b:SetPoint("TOPLEFT",x,-y);b:SetSize(w,h)
    V.boxes[b]=role or "card"
    return b
end
local function button(parent,title,x,y,w,fn,role)
    local b=W.button(parent,title,w,x,-y,function(self)
        if not V.window:IsShown() then return end
        if not allowed() then V:Close();return end
        if self~=V.confirm then V:CancelConfirm() end
        fn(self)
    end)
    b:SetHeight(30)
    V.boxes[b]=role or "button"
    return b
end
local function enable(b,on)
    b:SetEnabled(not not on)
    W.skin(b,V.boxes[b])
end
local function edit(parent,w,h,multi)
    local e=CreateFrame("EditBox",nil,parent)
    e:SetWidth(w);e:SetHeight(h);e:SetFont(W.theme().font,13,"")
    e:SetAutoFocus(false)
    e:SetMultiLine(multi)
    if multi and e.SetNonSpaceWrap then e:SetNonSpaceWrap(true) end
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    if not multi then e:SetScript("OnEnterPressed",function() e:ClearFocus() end) end
    return e
end
local function message(value,error)
    local o,p=V.window.message,W.theme()
    o:SetText(safe(value))
    o:SetTextColor(unpack(error and {1,.56,.47,1} or p.accent))
end
function V:CancelConfirm()
    if not self.confirm then return end
    self.confirm.label:SetText(self.confirm.original)
    self.confirm=nil
    message("")
end
local function confirm(b,description)
    if V.confirm==b then V:CancelConfirm();return true end
    b.original=b.label:GetText()
    V.confirm=b
    b.label:SetText(L["Confirm"])
    message(description,true)
end
local function report(ok,result)
    V:Refresh()
    message(result or (ok and L["Saved."] or L["Action unavailable."]),not ok)
end

local function pageBy(step)
    V.page=V.page+step
    V:Refresh()
end
local function pager(parent,x,y)
    parent.prev=button(parent,"<",x,y,34,function() pageBy(-1) end)
    parent.next=button(parent,">",x+144,y,34,function() pageBy(1) end)
    parent.pages=label(parent,"",x+36,y+6,106,13)
    parent.pages:SetJustifyH("CENTER")
end
local function pageControls(parent,pages)
    enable(parent.prev,V.page>1);enable(parent.next,V.page<pages)
    parent.pages:SetText(V.page.." / "..math.max(1,pages))
end
local function findEvent(events,id)
    if id then
        for i,event in ipairs(events) do if event.id==id then return event,i end end
    end
end
local function eventLabel(event)
    return event and join(safe(event.title),date(event.date)) or L["No raid selected"]
end

local function changeFilter(b)
    V.filter,V.page,V.selected=b.filter,1,nil
    V:Refresh()
end
local function chooseRow(b)
    if not b.item or not allowed() then return end
    V:CancelConfirm()
    V.selected=b.index
    V:Refresh()
end
local function buildList(f)
    local left=box(f,18,98,536,446)
    f.list=left
    local field=box(left,14,14,464,30,"input")
    f.search=edit(field,444,24,false)
    f.search:SetPoint("TOPLEFT",10,-3)
    f.search:SetMaxLetters(96)
    f.hint=label(field,"",10,7,444,12,"muted")
    f.search:SetScript("OnTextChanged",function()
        if V.changing then return end
        V:CancelConfirm()
        V.page,V.selected,V.itemID,V.player=1,nil,nil,nil
        V:Refresh()
    end)
    f.clearSearch=button(left,"×",486,14,36,function() f.search:SetText("") end,"close")
    f.filters={}
    for i=1,5 do f.filters[i]=button(left,"",14+(i-1)*103,55,96,changeFilter,"tab") end
    f.stats=label(left,"",15,61,506,14,"accent",true)
    f.empty=label(left,"",44,202,448,14,"muted",false,58)
    f.empty:SetJustifyH("CENTER")
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel",function(_,d) pageBy(d>0 and -1 or 1) end)
    f.rows={}
    for i=1,PER_PAGE do
        local row=CreateFrame("Button",nil,left)
        row:SetSize(526,37);row:SetPoint("TOPLEFT",5,-94-(i-1)*38)
        row.title=label(row,"",12,2,317,14)
        row.detail=label(row,"",12,20,500,11,"muted")
        row.value=label(row,"",334,3,179,13,"accent")
        row.value:SetJustifyH("RIGHT")
        local hover=row:CreateTexture(nil,"HIGHLIGHT")
        hover:SetAllPoints();hover:SetColorTexture(1,1,1,.08)
        row:SetScript("OnClick",chooseRow)
        f.rows[i]=row
    end
    left.count=label(left,"",16,409,305,13,"muted")
    pager(left,344,403)
end

local function sharing(b)
    local publishing=b==V.window.publish
    local kind=V.tab=="bis" and "bis" or "history"
    if not ns.Loot:Can("publish") then V:Refresh();return end
    local prompt=publishing and (kind=="history"
        and L["Publish all local awards in this network, including other characters? Filters are ignored. Offline copies may remain."]
        or L["Publish all local wishes, priorities and received items in this network? Notes stay private. Offline copies may remain."])
        or L["Withdraw your shared copy? Local data and offline copies may remain."]
    if not confirm(b,prompt) then return end
    if publishing then report(ns.Loot:Publish(kind)) else report(ns.Loot:Withdraw(kind)) end
end
local function buildDetails(f)
    local d=box(f,568,98,350,446)
    f.details=d
    d.type=label(d,"",16,16,318,12,"gold",true)
    d.title=label(d,"",16,39,318,18,"text",true,48)
    d.player=button(d,"",16,98,318,function(b)
        if b.name then ns.UI:OpenPlayerMenu(b.name,b) end
    end,"tab")
    d.info=label(d,"",16,143,318,13,"muted",false,116)
    d.action=button(d,"",16,272,153,function()
        if d.player.name then V:Show(V.tab=="stats" and "history" or V.tab,d.player.name) end
    end)
    d.link=button(d,"",181,272,153,function(b)
        if b.itemID then V:Show(V.tab=="bis" and "history" or "bis",tostring(b.itemID),b.itemID) end
    end)
    local share=box(d,10,321,330,115,"input")
    d.policy=label(share,"",12,10,306,12,"muted",false,51)
    f.publish=button(share,L["Publish"],12,70,148,sharing,"primary")
    f.withdraw=button(share,L["Withdraw"],170,70,148,sharing,"danger")
end

local function details(f,item,events)
    local d,bis,stats=f.details,V.tab=="bis",V.tab=="stats"
    d.type:SetText(bis and L["Item preferences"] or stats and L["Loot statistics"] or L["Award details"])
    d.title:SetText(item and (stats and safe(item.name) or itemName(item)) or L["No entry selected"])
    d.player.name=item and item.name
    d.player.label:SetText(item and safe(item.name) or L["Player"])
    d.player:SetShown(d.player.name~=nil and d.player.name~="")
    d.action.label:SetText(stats and L["Loot history"] or L["Filter by player"])
    d.action:SetShown(d.player:IsShown())
    d.link.itemID=item and item.itemID
    d.link:SetShown(not stats and d.link.itemID~=nil and enabled(bis and "history" or "bis") or false)
    d.link.label:SetText(bis and L["Item history"] or L["Item priorities"])
    local lines={}
    local function add(value) if value and value~="" then lines[#lines+1]=value end end
    if item then
        if stats then
            add(awardCount(item.count))
            add(join(L["Last award"],date(item.last)))
            if item.main and item.main~=item.name then add(join(L["Main character"],safe(item.main))) end
        else
            add(join(item.itemID and "#"..item.itemID,safe(item.class),safe(item.spec),item.offspec and L["Off-spec"]))
            if bis then
                add(join(kinds[item.kind],item.rank and "#"..item.rank,date(item.date)))
                add(safe(item.note))
            else
                add(join(safe(item.boss),safe(item.instance)))
                add(join(date(item.time),safe(item.response)))
                local event=findEvent(events,item.event)
                if event then add(join(L["Events"],safe(event.title))) end
            end
            add(join(item.shared and L["Shared"] or L["Local"],safe(item.issuer)))
        end
    else
        add(bis and L["Import a wishlist or priority list under Import lists."] or L["Open RCLootCouncil to import awards or link a raid."])
    end
    d.info:SetText(table.concat(lines,"\n"))
    local can=ns.Loot:Can("publish")
    local published=ns.Loot:Published(bis and "bis" or "history")
    local policy=L["Publishing requires a main character with loot publication rights."]
    if can then
        local count=0
        for _,guild in ipairs(ns.db.guilds) do
            if ns:Allows(guild,"loot","send") then count=count+1 end
        end
        policy=string.format(L["Publication audience · %d of %d guilds"],count,#ns.db.guilds)
    end
    d.policy:SetText(policy.."\n"..(published and join(L["Published"],date(published)) or L["No active publication from this character."]))
    if not can then V:CancelConfirm() end
    enable(f.publish,can);enable(f.withdraw,can and published)
end

local function matches(r,q,selected,events)
    if V.player and (not r.name or r.name:lower()~=V.player) then return false end
    if V.itemID and r.itemID~=V.itemID then return false end
    local k=V.filter
    if V.tab=="bis" then
        if k~="all" and r.kind~=k then return false end
    elseif (k=="shared" and not r.shared) or (k=="local" and r.shared)
        or (k=="mine" and r.name~=ns:PlayerName())
        or (k=="event" and (not selected or r.event~=selected)) then return false end
    if q=="" or V.itemID or V.player then return true end
    local event=events[r.event]
    local search=table.concat({r.name or "",r.item or "",r.itemID or "",r.instance or "",r.boss or "",
        r.response or "",r.class or "",r.spec or "",event and event.title or "",r.issuer or ""}," ")
    return search:lower():find(q,1,true)~=nil
end

local function drawList(f,p)
    local bis,stats=V.tab=="bis",V.tab=="stats"
    local q=ns.Trim(f.search:GetText()):lower()
    f.hint:SetShown(q=="")
    f.hint:SetText(bis and L["Search by player, item or class"] or L["Search by player, item, boss or raid"])
    local events,byID={},{}
    local selected
    if not bis then
        events=ns.Loot:Events()
        for _,e in ipairs(events) do byID[e.id]=e end
        selected=ns.Loot:SelectedEvent()
        if V.filter=="event" and not selected then V.filter="all" end
    end
    local records=bis and ns.BiS:Rows(V.itemID) or ns.Loot:History()
    -- The BiS index is replaced after imports and sharing changes. Reuse
    -- filtered rows while paging or inspecting the same large wishlist.
    local cached=V.filtered
    local items
    if bis and cached and cached.records==records and cached.filter==V.filter and cached.q==q and cached.player==V.player then
        items=cached.items
    elseif V.filter=="all" and q=="" and not V.itemID then
        items=records
    else
        items={}
        for _,item in ipairs(records) do
            if matches(item,q,selected,byID) then items[#items+1]=item end
        end
        V.filtered=bis and {items=items,records=records,filter=V.filter,q=q,player=V.player} or nil
    end
    f.stats:SetShown(stats)
    if stats then
        local count=#items
        items=ns.Loot:Stats(items)
        f.stats:SetText(string.format(L["%d awards · %d players"],count,#items))
    end
    for i,b in ipairs(f.filters) do
        b:SetShown(not stats)
        if not stats then
            local pair=filters[V.tab][i]
            b.filter=pair[1];b.label:SetText(pair[2])
            b:SetEnabled(b.filter~="event" or selected~=nil)
            W.skin(b,"tab",V.filter==b.filter)
        end
    end
    local pages=math.ceil(#items/PER_PAGE)
    V.page=math.max(1,math.min(pages,V.page))
    local start=(V.page-1)*PER_PAGE
    if not V.selected or not items[V.selected] or V.selected<=start or V.selected>start+PER_PAGE then
        V.selected=start+1
    end
    for i,row in ipairs(f.rows) do
        local r=items[start+i]
        row.item,row.index=r,start+i
        row:SetShown(r~=nil)
        if r then
            local active=V.selected==row.index
            W.stripe(row,i,active)
            row.title:SetTextColor(unpack(active and p.accent or p.text))
            row.title:SetText(stats and safe(r.name) or itemName(r))
            row.value:SetText(stats and awardCount(r.count) or safe(r.name))
            local detail
            if stats then detail=join(L["Last award"],date(r.last))
            elseif bis then detail=join(kinds[r.kind],r.rank and "#"..r.rank,safe(r.class),safe(r.spec),r.shared and L["Shared"])
            else detail=join(date(r.time),safe(r.boss),r.shared and L["Shared"]) end
            row.detail:SetText(detail)
        end
    end
    f.empty:SetShown(#items==0)
    f.empty:SetText(#records==0 and (bis and L["No lists imported or shared yet."] or L["No awards recorded yet."]) or L["No matching entries."])
    f.list.count:SetText(string.format(L["%d entries"],#items))
    pageControls(f.list,pages)
    details(f,items[V.selected],events)
end

local function changeEvent(step)
    local events=ns.Loot:Events()
    local _,index=findEvent(events,ns.Loot:SelectedEvent())
    local target=events[((index or 0)+step)%(#events+1)]
    report(ns.Loot:SelectEvent(target and target.id or nil))
end
local native={{"settings",L["Settings"]},{"history",L["Loot history"]},{"council",L["Council"]},{"voting",L["Voting"]}}
local function launch(b)
    if not ns.LootCouncil.enabled or not ns.LootCouncil:Available() then V:Refresh();return end
    if (b.action=="council" or b.action=="voting") and not ns.Loot:Can(b.action) then V:Refresh();return end
    local ok,err=ns.LootCouncil:OpenNative(b.action)
    if ok then V:Close() else report(ok,err) end
end
local function buildCouncil(f)
    local c=box(f,18,98,440,446)
    f.council=c
    c.state=label(c,"",20,18,400,18,"text",true)
    c.description=label(c,"",20,59,400,13,"muted",false,66)
    label(c,L["Open in RCLootCouncil"],20,155,400,14,"gold",true)
    c.native={}
    for i,entry in ipairs(native) do
        local b=button(c,entry[2],20+((i-1)%2)*206,190+math.floor((i-1)/2)*44,194,launch)
        b.action=entry[1]
        c.native[entry[1]]=b
    end
    label(c,L["Voting and council management use your existing raid permissions."],20,287,400,13,"muted",false,59)
    c.refresh=button(c,L["Refresh"],20,393,130,function()
        if ns.LootCouncil.Refresh then ns.LootCouncil:Refresh() end
        V:Refresh()
    end)
    c.colors=button(c,L["Use GuildLoom colors"],164,393,256,function()
        if ns.LootCouncil.ToggleStyle then report(ns.LootCouncil:ToggleStyle()) end
    end)
    local e=box(f,472,98,446,446)
    f.raid=e
    label(e,L["Link a raid"],20,18,406,18,"text",true)
    label(e,L["Link new awards to a raid. For scheduled raids, only awards from one hour before the pull to one hour after the end are imported."],20,59,406,13,"muted",false,66)
    e.prev=button(e,"<",20,148,34,function() changeEvent(-1) end)
    e.next=button(e,">",392,148,34,function() changeEvent(1) end)
    e.current=label(e,"",64,134,318,14,"accent",true,58)
    e.current:SetJustifyH("CENTER")
    if e.current.SetJustifyV then e.current:SetJustifyV("MIDDLE") end
    e.clear=button(e,L["Unlink raid"],20,208,195,function() report(ns.Loot:SelectEvent(nil)) end)
    e.filter=button(e,L["View raid loot"],230,208,196,function() V:Show("history",nil,nil,"event") end)
    label(e,L["Import history"],20,285,406,15,"gold",true)
    label(e,L["Copy RCLootCouncil awards to local history. Review them before sharing."],20,319,406,13,"muted",false,54)
    e.load=button(e,L["Import history"],20,393,195,function()
        if ns.Loot:Can("import") and ns.LootCouncil:Available() then report(ns.LootCouncil:ImportHistory()) end
    end,"primary")
    e.history=button(e,L["Loot history"],230,393,196,function() V:Show("history") end)
end
local function drawCouncil(f)
    local c,e=f.council,f.raid
    local ready=ns.LootCouncil:Available()
    enable(c.colors,ready and ns.LootCouncil.ToggleStyle)
    c.colors.label:SetText(ns.LootCouncil.Styled and ns.LootCouncil:Styled() and L["Restore RCLC colors"] or L["Use GuildLoom colors"])
    c.state:SetText(ready and L["RCLootCouncil connected"] or L["RCLootCouncil unavailable"])
    c.description:SetText(ready and L["Open the original addon windows or import its loot history into GuildLoom."]
        or L["Install and enable RCLootCouncil in WoW, then reload. Saved GuildLoom history is still available."])
    for key,b in pairs(c.native) do
        enable(b,ready and (key=="settings" or key=="history" or ns.Loot:Can(key)))
    end
    local events=ns.Loot:Events()
    local selected=findEvent(events,ns.Loot:SelectedEvent())
    e.current:SetText(#events>0 and eventLabel(selected) or L["No events available"])
    enable(e.prev,#events>0);enable(e.next,#events>0)
    enable(e.clear,selected);enable(e.filter,selected)
    enable(e.load,ready and ns.Loot:Can("import"))
end

local function discardPreview()
    if V.preview and ns.BiS.pending==V.preview then ns.BiS.pending=nil end
    V.preview=nil
end
local function preview()
    if not ns.Loot:Can("import") then return end
    local f=V.window.transfer
    f.edit:ClearFocus()
    local draft,err=ns.BiS:Preview(f.edit:GetText())
    V.preview=draft
    V:Refresh()
    message(draft and draft.summary or err,not draft)
end
local function apply()
    if not V.preview or not ns.Loot:Can("import") then return end
    local ok,err=ns.BiS:Apply(V.preview)
    if ok then V:Show("bis") end
    report(ok,err)
end
local function clearLists(b)
    if not ns.Loot:Can("import") then return end
    if not confirm(b,L["Delete all local BiS lists? Withdraw any shared copy separately."]) then return end
    discardPreview()
    report(ns.BiS:Clear())
end
-- Export filters never change the active raid used for new awards.
local function selectExportRaid(step)
    local events=V.exportEvents
    local _,index=findEvent(events,V.exportID)
    local event
    if step and #events>0 then
        local first=step>0 and 0 or 1
        event=events[((index or first)+step-1)%#events+1]
    end
    V.exportID,V.page=event and event.id,1
    V:Refresh()
end
local function buildScope(d)
    local s=CreateFrame("Frame",nil,d)
    d.scope=s
    s:SetPoint("TOPLEFT",16,-130);s:SetSize(318,300)
    label(s,L["Export selection"],0,0,318,14,"gold",true)
    s.prev=button(s,"<",0,42,34,function() selectExportRaid(-1) end)
    s.next=button(s,">",284,42,34,function() selectExportRaid(1) end)
    s.current=label(s,"",42,30,234,13,"accent",true,60)
    s.current:SetJustifyH("CENTER")
    if s.current.SetJustifyV then s.current:SetJustifyV("MIDDLE") end
    s.all=button(s,L["All local awards"],0,99,318,function() selectExportRaid() end,"tab")
    label(s,L["CSV pages"],0,154,318,14,"gold",true)
    s.pages={}
    for i=1,7 do
        s.pages[i]=button(s,"",46*(i-1),184,40,function(b)
            V.page=b.page
            V:Refresh()
        end,"tab")
    end
    s.hint=label(s,"",0,237,318,13,"muted",false,58)
end

local function exportRows(s)
    local history=ns.Loot:LocalHistory()
    local linked,items={},{}
    for _,r in ipairs(history) do
        if r.event then linked[r.event]=true end
        if V.exportID and r.event==V.exportID then items[#items+1]=r end
    end
    local active=ns.Loot:SelectedEvent()
    local events={}
    for _,event in ipairs(ns.Loot:Events()) do
        if linked[event.id] or event.id==active then events[#events+1]=event end
    end
    V.exportEvents=events
    local selected=findEvent(events,V.exportID)
    local canCycle=#events>(selected and 1 or 0)
    enable(s.prev,canCycle);enable(s.next,canCycle)
    W.skin(s.all,"tab",not V.exportID)
    if not V.exportID then
        s.current:SetText(L["No raid selected"])
        return history
    end
    -- If the chosen event becomes invisible, never silently widen to all history.
    s.current:SetText(selected and eventLabel(selected) or L["Event not found."])
    return selected and items or {}
end
local function buildTransfer(f)
    local t=box(f,18,98,536,446)
    f.transfer=t
    t.title=label(t,"",16,15,504,17,"text",true)
    t.help=label(t,"",16,52,504,12,"muted",false,46)
    local field=box(t,16,112,504,262,"input")
    local scroll=CreateFrame("ScrollFrame",nil,field,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",8,-7);scroll:SetSize(464,248)
    local e=edit(scroll,460,248,true)
    t.edit,t.scroll=e,scroll
    e:SetMaxLetters(2097153)
    scroll:SetScrollChild(e)
    e:SetScript("OnCursorChanged",function(_,_,y,_,height)
        local pos,offset=-y,scroll:GetVerticalScroll()
        if pos<offset then scroll:SetVerticalScroll(pos)
        elseif pos+height>offset+248 then scroll:SetVerticalScroll(pos+height-248) end
    end)
    e:SetScript("OnTextChanged",function()
        if V.changing or V.tab~="import" then return end
        V:CancelConfirm()
        if V.preview then
            discardPreview()
            V:Refresh()
        end
        message("")
    end)
    t.preview=button(t,L["Preview"],16,393,182,preview,"primary")
    t.clear=button(t,L["Clear text"],210,393,129,function() e:SetText("");e:SetFocus() end)
    t.copy=button(t,L["Select all"],16,393,182,function()
        V:Refresh()
        if not V.csv then return end
        e:SetText(V.csv);e:SetFocus();e:HighlightText()
    end,"primary")
    pager(t,342,393)
    local d=box(f,568,98,350,446)
    f.review=d
    buildScope(d)
    d.title=label(d,"",16,15,318,17,"text",true)
    d.info=label(d,"",16,54,318,13,"muted",false,70)
    d.sample=label(d,"",16,141,318,13,"text",false,135)
    d.apply=button(d,L["Apply import"],16,292,318,apply,"primary")
    d.clear=button(d,L["Clear local lists"],16,338,318,clearLists,"danger")
    d.tooltips=button(d,"",16,393,318,function()
        ns.BiS:SetTooltips(not ns.BiS:Tooltips())
        V:Refresh()
    end,"tab")
end

local function drawTransfer(f,p)
    local t,d=f.transfer,f.review
    local importing=V.tab=="import"
    t.edit:SetFont(p.font,13,"")
    for _,b in ipairs({t.copy,t.prev,t.pages,t.next,d.scope}) do b:SetShown(not importing) end
    for _,b in ipairs({t.preview,t.clear,d.apply,d.clear,d.tooltips,d.sample}) do b:SetShown(importing) end
    if importing then
        local can=ns.Loot:Can("import")
        local draft=V.preview
        t.title:SetText(L["Import from That's My BiS"])
        t.help:SetText(L["Paste CSV or raw JSON from the Gargul export. Preview the data before applying it."])
        enable(t.preview,can);enable(d.apply,can and draft);enable(d.clear,can)
        local tips=ns.BiS:Tooltips()
        d.tooltips.label:SetText(tips and L["Item tooltips enabled"] or L["Item tooltips disabled"])
        W.skin(d.tooltips,"tab",tips)
        d.title:SetText(L["Import preview"])
        d.info:SetText(L["Applying replaces only the included categories of your local lists. Private notes stay on this device."])
        local sample={}
        if draft then
            sample[1]=safe(draft.summary)
            if draft.warnings and draft.warnings[1] then sample[#sample+1]=safe(draft.warnings[1]) end
            for i=1,math.min(4,#draft.rows) do
                local r=draft.rows[i]
                sample[#sample+1]=join(kinds[r.kind],safe(r.name),itemName(r))
            end
        end
        d.sample:SetText(table.concat(sample,"\n"))
    else
        local s=d.scope
        local csv,pages,total=ns.BiS:Export(exportRows(s),V.page)
        pages=math.max(pages or 0,1)
        if V.page>pages then V.page=pages;return drawTransfer(f,p) end
        t.title:SetText(L["Export to That's My BiS"])
        t.help:SetText(L["Copy one page at a time with Ctrl+C and import it into That's My BiS. Changes here are temporary."])
        d.title:SetText(awardCount(total or 0))
        d.info:SetText(L["Only local awards are included. Shared awards and BiS imports are excluded."])
        s.hint:SetText(csv and L["Each page is a separate CSV file with its own header."] or L["No awards recorded yet."])
        local offset=math.floor((V.page-1)/#s.pages)*#s.pages
        for i,b in ipairs(s.pages) do
            b.page=offset+i
            b:SetShown(csv~=nil and b.page<=pages)
            b.label:SetText(tostring(b.page))
            W.skin(b,"tab",b.page==V.page)
        end
        if V.csv~=csv then
            V.csv=csv
            t.edit:SetText(csv or "")
            t.scroll:SetVerticalScroll(0)
        end
        enable(t.copy,csv)
        pageControls(t,pages)
    end
end

local function reset(f)
    V.changing=true
    V:CancelConfirm()
    discardPreview()
    V.csv,V.selected,V.itemID,V.player,V.filtered=nil,nil,nil,nil,nil
    V.exportID,V.exportEvents=nil,nil
    f.search:ClearFocus();f.search:SetText("")
    f.transfer.edit:ClearFocus();f.transfer.edit:SetText("")
    f.transfer.scroll:SetVerticalScroll(0)
    f.review.sample:SetText("")
    for _,row in ipairs(f.rows) do row.item=nil end
    V.changing=nil
end
local function build()
    V.labels,V.boxes={},{}
    local f=W.surface("Frame","GuildLoomLootWindow",UIParent)
    f:Hide();f:SetSize(936,604);f:SetFrameStrata("HIGH");f:SetPoint("CENTER")
    W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomLootWindow" end
    ns.UI:AddBackButton(f,792)
    f.close=W.button(f,"×",28,892,-13,function() V:Close() end)
    f.icon=W.icon(f,"ledger",24,"TOPLEFT",20,-14)
    f.title=label(f,L["Raid loot"],54,11,220,21,"text",true)
    f.network=label(f,"",277,16,357,13,"muted")
    f.plugins=button(f,L["Plugins"],648,11,128,function() ns.Plugins:Open() end)
    f.tabs={}
    for i,entry in ipairs(sections) do
        local tab=entry[1]
        f.tabs[tab]=button(f,entry[2],18+(i-1)*151,54,145,function() V:Show(tab) end,"tab")
    end
    buildList(f);buildDetails(f);buildCouncil(f);buildTransfer(f)
    f.message=label(f,"",20,551,895,13,"accent",false,42)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",function() V:Refresh() end)
    f:SetScript("OnHide",function()
        ns.UI:DismissPopups()
        reset(f)
        f.message:SetText("")
        V.tab,V.network=nil,nil
    end)
    V.window=f
end

function V:Refresh()
    local f=self.window
    if not f or not f:IsShown() or self.changing then return end
    if not allowed() then self:Close();return end
    local p,tab=W.theme(),self.tab
    W.fit(f);W.skin(f,"window")
    if self.palette~=p then
        self.palette=p
        W.skin(f.loomBack,"button");W.skin(f.close,"close")
        f.icon:SetVertexColor(unpack(p.gold))
        f.search:SetFont(p.font,13,"")
        for b,role in pairs(self.boxes) do W.skin(b,role) end
        for _,info in ipairs(self.labels) do
            info[1]:SetTextColor(unpack(p[info[3]]))
            info[1]:SetFont(info[4] and p.heading or p.font,info[2],"")
        end
    end
    f.network:SetText(safe(ns.db.label))
    local slot=0
    for _,section in ipairs(sections) do
        local b=f.tabs[section[1]]
        local visible=not not enabled(section[1])
        b:SetShown(visible);b:SetEnabled(visible)
        if visible then
            if b.lootSlot~=slot then
                b.lootSlot=slot
                b:ClearAllPoints();b:SetPoint("TOPLEFT",18+slot*151,-54)
            end
            W.skin(b,"tab",tab==section[1]);slot=slot+1
        end
    end
    local list=tab=="history" or tab=="stats" or tab=="bis"
    local transfer=tab=="import" or tab=="export"
    f.list:SetShown(list);f.details:SetShown(list)
    f.raid:SetShown(tab=="rclc");f.council:SetShown(tab=="rclc")
    f.transfer:SetShown(transfer);f.review:SetShown(transfer)
    if list then drawList(f,p)
    elseif transfer then drawTransfer(f,p)
    else drawCouncil(f) end
end

function V:Show(tab,query,itemID,filter)
    if not allowed(tab) then self:Close();return end
    local f=self.window
    reset(f)
    self.tab,self.page,self.itemID,self.filter=tab,1,itemID,filter or "all"
    if query and not itemID and query~="" then self.player=query:lower() end
    if tab=="export" then self.exportID=ns.Loot:SelectedEvent() end
    self.changing=true
    f.search:SetText(query or "")
    self.changing=nil
    message("")
    self:Refresh()
    if tab=="history" and not ns.LootCouncil:Available() then
        message(L["Install and enable RCLootCouncil in WoW, then reload. Saved GuildLoom history is still available."])
    end
end
function V:Close()
    if self.window then self.window:Hide() end
end
function V:Open(tab,player)
    tab=tab or "history"
    if not ns.Access:Can("other") then self:Close();ns:Print(L["Access restricted"]);return end
    if not enabled(tab) then ns.Plugins:Open();return end
    if not self.window then build() end
    self.network=ns.db.network
    ns.UI:Present(self.window)
    self:Show(tab,player)
end
