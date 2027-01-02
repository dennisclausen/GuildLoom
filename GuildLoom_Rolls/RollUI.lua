-- One journal window for live results, player statistics and local notes.
local _,private=...
local ns,R=private.ns,private.R
if not R or not ns.UI or not ns.UI.Widgets then return end
local L,W,S=ns.L,ns.UI.Widgets,ns.RollSync
local unpack=unpack or table.unpack
local tabs={{"history",L["Roll history"]},{"stats",L["Statistics"]},{"manual","/roll"},
    {"wishes",L["Wishlist"]},{"runs",L["Run recap"]},{"settings",L["Settings"]}}
local filters={L["All"],L["Local"],L["Shared"],L["My rolls"],L["Master loot"]}
local pageSize,detailSize=8,10
local function safe(value) return ns:SafeText(value or "") end
local function stamp(row) return ns.Community.FormatUTC(row.time).." UTC" end
local function label(f,parent,text,x,y,w,size,color,heading,height)
    local t=W.text(parent,size,"TOPLEFT",x,-y,w)
    if height then
        t:SetHeight(height);t:SetWordWrap(true)
        if t.SetJustifyV then t:SetJustifyV("TOP") end
    end
    t:SetText(text)
    f.fonts[#f.fonts+1]={t,size,color or "text",heading}
    return t
end
local function box(f,parent,x,y,w,h,role)
    local b=W.surface("Frame",nil,parent)
    b:SetSize(w,h);b:SetPoint("TOPLEFT",x,-y)
    f.boxes[b]=role or "card"
    return b
end
local function button(f,parent,text,x,y,w,fn)
    local b=W.button(parent,text,w,x,-y,function(self)
        if not R:Active() or not f:IsVisible() then return end
        f.message:SetText("")
        if f.confirm~=self then f.confirm=nil end
        fn(self)
    end)
    b:SetHeight(30)
    f.boxes[b]="button"
    return b
end
local function field(f,parent,x,y,w)
    local bg=box(f,parent,x,y,w,32,"input")
    local e=CreateFrame("EditBox",nil,bg)
    e:SetPoint("TOPLEFT",9,0);e:SetSize(w-18,32);e:SetAutoFocus(false)
    e:SetFont(W.theme().font,13,"");e:SetMaxLetters(300)
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    return e
end
local function settingText(id)
    local db=R.db
    if id=="warning" then return db.warning>0 and db.warning.." s" or L["Disabled"] end
    if id=="scale" then return math.floor(db.scale*100+.5).."%" end
    local on=db[id]~=false
    if id=="history" then on=S:Sharing()
    elseif id=="drops" then on=S:DropSharing()
    elseif id=="locked" then on=db.locked end
    return on and L["Enabled"] or L["Disabled"],on
end
local function settingsClick(b)
    local f,id,db=R.window,b.setting,R.db
    if id=="warning" then db.warning=({[0]=5,[5]=10,[10]=15,[15]=0})[db.warning] or 10
    elseif id=="scale" then db.scale=({[80]=.9,[90]=1,[100]=1.1,[110]=1.2,[120]=.8})[math.floor(db.scale*100+.5)] or 1
    elseif id=="history" or id=="drops" then
        local _,on=settingText(id)
        if not on and f.confirm~=b then
            local list={}
            for _,g in ipairs(ns.db.guilds) do if ns:Allows(g,"loot","send") then list[#list+1]=safe(g) end end
            if #list==0 then f.message:SetText(L["Enable loot sharing for a guild first."]);return end
            f.confirm,f.audience=b,table.concat(list,", ")
            f.message:SetText(L["Confirm sharing"].." · "..safe(ns.Access.name).."  /  "..f.audience)
        else
            if not on then
                local list={}
                for _,g in ipairs(ns.db.guilds) do if ns:Allows(g,"loot","send") then list[#list+1]=safe(g) end end
                if f.audience~=table.concat(list,", ") then f.confirm=nil;settingsClick(b);return end
            end
            f.confirm=nil
            local toggle=id=="history" and S.SetSharing or S.SetDropSharing
            local ok,err=toggle(S,not on)
            if not ok then f.message:SetText(err)
            elseif on then f.message:SetText(L["Sending stopped. Recipients may keep earlier copies."]) end
        end
    elseif id=="locked" then db.locked=not db.locked
    else db[id]=db[id]==false end
    R:Refresh();R:RefreshUI()
end
local function settings(f)
    local s=box(f,f,18,98,908,458)
    f.settings,f.switches=s,{}
    label(f,s,L["On-screen rolls"],20,17,430,18,"text",true)
    label(f,s,L["Sharing"].."  /  "..safe(ns.Access.name),471,17,416,17,"text",true)
    local function option(id,text,x,y)
        local b=button(f,s,"",x+286,y,126,settingsClick)
        b.setting=id
        label(f,s,text,x,y+7,280,14)
        f.switches[id]=b
    end
    option("warning",L["Expiry warning"],20,58)
    option("sound",L["Warning sound"],20,103)
    option("alerts",L["BiS screen alerts"],20,148)
    option("scale",L["Scale"],20,193)
    option("locked",L["Lock position"],20,238)
    option("hideBlizzard",L["Hide WoW roll windows"],20,283)
    button(f,s,L["Reset position"],20,328,195,function() R:ResetHUD() end)
    button(f,s,L["Preview"],225,328,207,function() f:Hide();R:Demo() end)
    label(f,s,L["Drag the header to move. Scroll to see more drops."],20,371,410,12,"muted",false,32)
    label(f,s,L["Set Need, Greed and Pass keys in WoW Key Bindings. They act on the first visible unanswered roll."],20,406,410,12,"muted",false,50)
    option("history",L["Share my results"],471,58)
    label(f,s,L["Send up to 64 recent results of this character, including item, zone and time, to eligible members of the selected guilds. Other players share their own results."],471,102,414,13,"muted",false,96)
    option("drops",L["Announce master loot"],471,204)
    label(f,s,L["As master looter, send drops to eligible GuildLoom members in this raid. This never awards items."],471,248,410,13,"muted",false,66)
    label(f,s,L["These choices apply to this character. Stopping future sends does not erase earlier copies."],471,321,410,13,"gold",false,66)
    button(f,s,L["Sharing"],471,397,195,function() ns.NetworkUI:Toggle("privacy") end)
end
local function clear(f)
    f.page,f.step,f.selected,f.confirm=1,1,nil,nil
    f.copy:Hide();f.copy:ClearFocus()
end
local function showTab(f,tab)
    clear(f);f.tab,f.filter=tab,1
    f.search:SetText("");f.search:ClearFocus();f.message:SetText("")
    R:RefreshUI()
end
local function turn(f,n)
    local page=math.min(f.pages,math.max(1,f.page+n))
    if f.page~=page then
        f.page,f.selected,f.step=page,nil,1
        f.copy:Hide();R:RefreshUI()
    end
end
local function addWish(f)
    local ok,err=R:Wish(f.search:GetText())
    if not ok then f.message:SetText(err);return end
    clear(f);f.search:SetText("");f.search:ClearFocus();R:RefreshUI()
end
local function selectAction(f)
    local v=f.entry
    if not v then return end
    if f.tab=="runs" then
        f.copy:SetText((R:Recap(v):gsub("|","||")))
        f.copy:Show();f.copy:SetFocus();f.copy:HighlightText()
        f.message:SetText(L["Press Ctrl+C to copy."])
    elseif v.itemID then
        local ok,err=R:Wish(v.itemID,R.db.wishes[v.itemID]~=nil)
        if not ok then f.message:SetText(err) end
        R:RefreshUI()
    end
end
local function itemTip(b)
    if GameTooltip and GameTooltip.SetHyperlink and b.itemID then
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..b.itemID)
    end
end
local function build()
    local f=W.surface("Frame","GuildLoomRollJournal",UIParent)
    R.window=f
    f:Hide();f:SetSize(944,610);f:SetFrameStrata("HIGH");f:SetPoint("CENTER")
    W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomRollJournal" end
    ns.UI:AddBackButton(f,794)
    f.fonts,f.boxes,f.rows,f.tabs,f.lines={},{},{},{},{}
    f.close=W.button(f,"×",28,902,-13,function() f:Hide() end)
    f.icon=W.icon(f,"stats",24,"TOPLEFT",20,-15)
    label(f,f,L["Loot rolls"],54,11,266,22,"text",true)
    f.subtitle=label(f,f,"",320,16,317,13,"muted")
    button(f,f,L["Preview"],649,11,128,function() f:Hide();R:Demo() end)
    for i,entry in ipairs(tabs) do
        local id=entry[1]
        f.tabs[id]=button(f,f,entry[2],18+(i-1)*152,54,148,function() showTab(f,id) end)
    end
    f.message=label(f,f,"",20,566,905,12,"gold",false,39)
    local a,b=box(f,f,18,98,493,458),box(f,f,523,98,403,458)
    f.list,f.detail=a,b
    f.search=field(f,a,13,12,308)
    f.search:SetScript("OnTextChanged",function()
        if not f.tab or not f:IsShown() then return end
        clear(f);R:RefreshUI()
    end)
    f.search:SetScript("OnEnterPressed",function(e)
        if f.tab=="wishes" then addWish(f) else e:ClearFocus() end
    end)
    f.filterButton=button(f,a,"",330,13,150,function()
        if f.tab=="wishes" then addWish(f);return
        elseif f.tab=="stats" then R.db.grouped=not R.db.grouped
        else f.filter=f.filter%#filters+1 end
        clear(f);R:RefreshUI()
    end)
    f.hint=label(f,a,"",16,54,462,12,"muted")
    f.empty=label(f,a,"",28,181,433,14,"muted",false,130)
    for i=1,pageSize do
        local row=CreateFrame("Button",nil,a)
        row:SetSize(469,40);row:SetPoint("TOPLEFT",12,-77-(i-1)*41)
        row.title=label(f,row,"",9,3,308,13,"text",true)
        row.meta=label(f,row,"",9,22,450,11,"muted")
        row.badge=label(f,row,"",316,4,144,12,"accent",true)
        row.badge:SetJustifyH("RIGHT")
        row:SetScript("OnClick",function(self)
            f.selected,f.step=self.key,1;f.copy:Hide();f.copy:ClearFocus();R:RefreshUI()
        end)
        row:SetScript("OnEnter",itemTip)
        row:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        f.rows[i]=row
    end
    f.total=label(f,a,"",17,420,340,13,"muted")
    f.prev=button(f,a,"<",413,415,30,function() turn(f,-1) end)
    f.next=button(f,a,">",450,415,30,function() turn(f,1) end)
    a:EnableMouseWheel(true);a:SetScript("OnMouseWheel",function(_,d) turn(f,d>0 and -1 or 1) end)
    f.title=label(f,b,"",17,16,369,18,"text",true)
    f.meta=label(f,b,"",17,48,366,12,"muted",false,40)
    f.head=label(f,b,"",17,96,368,13,"gold",true)
    for i=1,detailSize do
        f.lines[i]=label(f,b,"",17,124+(i-1)*24,370,13)
    end
    local function detailStep(n)
        f.step=math.min(f.steps,math.max(1,f.step+n));R:RefreshUI()
    end
    f.more=label(f,b,"",17,374,284,12,"muted")
    f.back=button(f,b,"<",318,367,30,function() detailStep(-1) end)
    f.forward=button(f,b,">",355,367,30,function() detailStep(1) end)
    b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,d) detailStep(d>0 and -1 or 1) end)
    f.action=button(f,b,"",17,411,368,function() selectAction(f) end)
    f.copy=CreateFrame("EditBox",nil,b)
    f.copy:SetPoint("TOPLEFT",17,-411);f.copy:SetSize(368,30);f.copy:SetAutoFocus(false)
    f.copy:SetScript("OnEscapePressed",function(e) e:ClearFocus();e:Hide();R:RefreshUI() end)
    f.copy:SetScript("OnEditFocusLost",function(e) e:Hide();R:RefreshUI() end)
    f.copy:Hide()
    settings(f)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",function() R:RefreshUI() end)
    f:SetScript("OnHide",function()
        f.tab,f.entry,f.confirm=nil,nil,nil
        f.search:ClearFocus();f.copy:ClearFocus();f.copy:SetText("");f.copy:Hide()
    end)
end
local function choice(r)
    return R:ChoiceLabel(r.choice)..(r.roll and "  "..r.roll or "")
end
local function rows(f)
    local tab,q=f.tab,f.search:GetText():lower()
    local list={}
    local function add(key,r,title,badge,meta)
        local target=table.concat({title,badge,meta,r.name or "",r.itemID or ""}," "):lower()
        if q=="" or target:find(q,1,true) then
            list[#list+1]={key=key,v=r,title=title,badge=badge,meta=meta}
        end
    end
    if tab=="history" then
        local shown={}
        for _,r in ipairs(R:History()) do
            local show=f.filter
            if show==1 or show==2 and not r.shared or show==3 and r.shared
                or show==4 and r.name==ns.Access.name or show==5 and r.master then
                local key=(r.shared and "s"..r.name or "l")..r.uid
                if not shown[key] then
                    local before=#list
                    add(key,r,r.item,choice(r),(r.won and L["Won"].." · " or "")..r.name.."  ·  "..stamp(r).."  ·  "..(r.shared and L["Shared"] or r.instance))
                    shown[key]=#list>before
                end
            end
        end
    elseif tab=="stats" then
        for _,s in ipairs(R:Stats()) do
            add(s.name,s,s.name,L["Wins"].."  "..s.wins,
                L["Need"].." "..s.need.."    "..L["Greed"].." "..s.greed.."    "..L["Pass"].." "..s.pass.."    "..L["Master loot"].." "..s.master)
        end
    elseif tab=="wishes" then
        for _,w in ipairs(R:Wishes()) do
            add(w.itemID,w,w.item,w.imported and "That's My BiS" or L["Local"],
                "#"..w.itemID.."   ·   "..L["Rolls"].." "..w.tries.."    "..L["Wins"].." "..w.wins)
        end
    elseif tab=="manual" then
        for i,v in ipairs(R.db.manual) do
            add(i,v,v.name,v.roll.."  ("..v.low.."–"..v.high..")",stamp(v).." · "..v.instance)
        end
    else
        for _,run in ipairs(R:Runs()) do
            add(run.rows[1].run,run,run.instance,L["Drops"].."  "..run.count,stamp(run))
        end
    end
    return list
end
local function details(f,item)
    local v=item and item.v
    local lines,head,action={},""
    f.entry=v
    f.title:SetText(item and safe(item.title) or L["No entry selected"])
    f.meta:SetText(item and safe(item.meta) or "")
    local function line(s) lines[#lines+1]=s end
    if v and f.tab=="history" then
        head=v.shared and L["Shared result"] or L["Observed choices"]
        local votes={}
        for _,r in ipairs(v.shared and {v} or R:History()) do
            if r.uid==v.uid and (v.shared or not r.shared) then
                votes[#votes+1]=r
            end
        end
        local order={need=1,greed=2,de=2,pass=3,master=4,unknown=5}
        table.sort(votes,function(a,b)
            if a.won~=b.won then return a.won end
            if order[a.choice]~=order[b.choice] then return order[a.choice]<order[b.choice] end
            if a.roll~=b.roll then return (a.roll or 0)>(b.roll or 0) end
            return a.name<b.name
        end)
        for _,r in ipairs(votes) do
            line((r.won and "+  " or "")..r.name.."   ·   "..choice(r)..(r.enriched and " · "..L["Shared"] or ""))
        end
    elseif v and f.tab=="stats" then
        head=L["Roll statistics"]
        line(L["Wins"].."  "..v.wins.."    "..L["Losses"].."  "..v.losses)
        line(L["Highest"].."  "..(v.high or "—").."    "..L["Lowest"].."  "..(v.low or "—"))
        line(L["Average"].."  "..(v.avg and string.format("%.1f",v.avg) or "—").."  ("..v.n..")")
        line(L["Without a win"].."  "..v.dry)
        line(L["Disenchant"].."  "..v.de.."    "..L["Master loot"].."  "..v.master)
        line("")
        for _,r in ipairs(v.rows) do line(choice(r).."  ·  "..r.item) end
    elseif v and f.tab=="manual" then
        head=L["Local rolls with the same range"]
        local group={}
        for _,r in ipairs(R.db.manual) do
            if r.low==v.low and r.high==v.high and math.abs(r.time-v.time)<=45 and r.instance==v.instance then group[#group+1]=r end
        end
        table.sort(group,function(a,b) return a.roll>b.roll end)
        for _,r in ipairs(group) do line(r.roll.."   ·   "..r.name) end
    elseif v and f.tab=="wishes" then
        head=L["Known group lists and previous awards"]
        local info=R:Insight({itemID=v.itemID,master=true})
        line(info.summary)
        for i=2,#info.lines-1 do line(info.lines[i]) end
    elseif v and f.tab=="runs" then
        head=string.format(L["%d drops · %d awarded"],v.count,v.awards)
        for _,r in ipairs(v.rows) do if r.won then line(r.name.."   ·   "..r.item) end end
        action=L["Copy recap"]
    end
    if v and v.itemID then action=R.db.wishes[v.itemID] and L["Remove local wish"] or L["Add to wishlist"] end
    f.action:SetShown(action~=nil and not f.copy:IsShown())
    f.action.label:SetText(action or "")
    f.head:SetText(head)
    f.steps=math.max(1,math.ceil(#lines/detailSize));f.step=math.min(f.steps,f.step)
    for i,t in ipairs(f.lines) do t:SetText(safe(lines[(f.step-1)*detailSize+i])) end
    f.more:SetText(f.steps>1 and f.step.." / "..f.steps or "")
    f.back:SetShown(f.steps>1);f.forward:SetShown(f.steps>1)
    f.back:SetEnabled(f.step>1);f.forward:SetEnabled(f.step<f.steps)
end
function R:RefreshUI()
    local f=self.window
    if not f or not f.tab or not f:IsShown() then return end
    if not self:Active() then f:Hide();return end
    local p=W.theme()
    W.fit(f);W.skin(f,"window")
    W.skin(f.loomBack,"button");W.skin(f.close,"close")
    for b,role in pairs(f.boxes) do W.skin(b,role) end
    for _,v in ipairs(f.fonts) do
        v[1]:SetFont(v[4] and p.heading or p.font,v[2],"");v[1]:SetTextColor(unpack(p[v[3]]))
    end
    f.search:SetFont(p.font,13,"");f.copy:SetFont(p.font,12,"")
    f.icon:SetVertexColor(unpack(p.gold))
    f.subtitle:SetText(safe(ns.db.label))
    for id,b in pairs(f.tabs) do W.skin(b,"tab",id==f.tab) end
    local settingsOpen=f.tab=="settings"
    f.settings:SetShown(settingsOpen);f.list:SetShown(not settingsOpen);f.detail:SetShown(not settingsOpen)
    if settingsOpen then
        for id,b in pairs(f.switches) do
            local text,on=settingText(id)
            b.label:SetText(f.confirm==b and L["Confirm"] or text)
            W.skin(b,"tab",on or f.confirm==b)
        end
        return
    end
    local tab=f.tab
    if tab=="stats" then
        f.filterButton.label:SetText(L["Group alts"]);W.skin(f.filterButton,"tab",self.db.grouped)
    elseif tab=="wishes" then f.filterButton.label:SetText(L["Add to wishlist"])
    else f.filterButton.label:SetText(filters[f.filter]) end
    f.filterButton:SetShown(tab=="stats" or tab=="wishes" or tab=="history")
    f.hint:SetText(tab=="wishes" and L["Enter an item ID or link."] or tab=="manual" and L["Local only · comparison within 45 seconds"]
        or L["Search entries..."])
    local list=rows(f)
    f.pages=math.max(1,math.ceil(#list/pageSize));f.page=math.min(f.page,f.pages)
    local first=(f.page-1)*pageSize
    local pick=list[first+1]
    for i=1,pageSize do
        local item=list[first+i]
        if item and f.selected==item.key then pick=item end
    end
    for i,row in ipairs(f.rows) do
        local item=list[first+i]
        row:SetShown(item~=nil)
        if item then
            row.key,row.itemID=item.key,item.v.itemID
            row.title:SetText(safe(item.title));row.meta:SetText(safe(item.meta));row.badge:SetText(safe(item.badge))
            row.badge:SetTextColor(unpack(item.v.won and p.gold or p.accent))
            W.stripe(row,i,item==pick)
        end
    end
    f.empty:SetShown(#list==0)
    f.empty:SetText(tab=="wishes" and L["Enter an item ID or link."] or L["No matching rolls. Try a preview or join a group to record results."])
    f.total:SetText(#list.."   ·   "..f.page.." / "..f.pages)
    f.prev:SetEnabled(f.page>1);f.next:SetEnabled(f.page<f.pages)
    details(f,pick)
end
function R:Open()
    if not self:Active() then return end
    if not self.window then build() end
    ns.UI:Present(self.window)
    showTab(self.window,"history")
end
