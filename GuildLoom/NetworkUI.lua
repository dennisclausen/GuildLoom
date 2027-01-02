local ADDON, ns = ...
local L = ns.L
local A, W = ns.Network, ns.UI.Widgets
local unpack = unpack or table.unpack
local V = { active="privacy", offset=0, controls={} }
ns.NetworkUI=V
local tabs={{"privacy",L["Sharing"]},{"diagnose",L["Chat & status"]},{"profile",L["Access"]},
    {"craft",L["Crafting"]},{"pvp",L["PvP & map"]},{"stats",L["Activity"]}}
local function visible(id)
    if id~="craft" and id~="pvp" then return true end
    return not ns.Plugins or not ns.Plugins.IsEnabled or ns.Plugins:IsEnabled(id)
end
local function note(parent,value,x,y,width,size)
    local f=W.text(parent,size or 13,"TOPLEFT",x,-y,width)
    f:SetText(value)
    return f
end
local function wrap(f,height)
    f:SetWordWrap(true)
    f:SetHeight(height)
end
local function input(parent,x,y,w,max)
    local field=W.surface("EditBox",nil,parent)
    V.controls[field]="input"
    field:SetSize(w,28)
    field:SetPoint("TOPLEFT",x,-y)
    field:SetFont(W.theme().font,13,"")
    if field.SetTextInsets then field:SetTextInsets(7,7,0,0) end
    field:SetAutoFocus(false)
    field:SetMaxLetters(max)
    field:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    field:SetScript("OnEnterPressed",function(b) b:ClearFocus() end)
    field:SetScript("OnEditFocusGained",function(b) b.focused=true; W.skin(b,"input",true) end)
    field:SetScript("OnEditFocusLost",function(b) b.focused=nil; W.skin(b,"input",false) end)
    return field
end
local function message(ok,value)
    V.status:SetText(ns:SafeText(value or ""))
    V.status:SetTextColor(unpack(ok and W.theme().accent or {1,.42,.3}))
end
local function btn(parent,caption,x,y,w,action,role)
    local b=W.button(parent,caption,w,x,-y,action)
    V.controls[b]=role or "button"
    return b
end
local function panel()
    local frame=CreateFrame("Frame",nil,V.content)
    frame:SetPoint("TOPLEFT",0,-100)
    frame:SetSize(770,390)
    return frame
end
local function activity(zone)
    if zone=="" then return "–" end
    return zone
end
local function cycleGuild(delta)
    V.index=(V.index-1+delta)%#ns.db.guilds+1
    V:Refresh()
end
local function privacy()
    local p=panel()
    p.prev=btn(p,"‹",22,0,32,function() cycleGuild(-1) end)
    p.guild=note(p,"",66,5,353,15)
    p.next=btn(p,"›",425,0,32,function() cycleGuild(1) end)
    p.sendLabel=note(p,L["Send"],488,5,108)
    p.receiveLabel=note(p,L["Receive"],623,5,108)
    p.sendLabel:SetJustifyH("CENTER")
    p.receiveLabel:SetJustifyH("CENTER")
    p.options,p.rows={},{}
    for i,item in ipairs(ns.Categories) do
        local y=36+(i-1)*28
        local row=CreateFrame("Frame",nil,p)
        row:SetPoint("TOPLEFT",22,-y); row:SetSize(713,27)
        note(row,item[2],10,6,440)
        p.rows[i]=row
        p.options[item[1]]={}
        for _,direction in ipairs({"send","receive"}) do
            local category,dir=item[1],direction
            local b=btn(row,"",dir=="send" and 466 or 601,2,108,function()
                local entry=V.draft[ns.db.guilds[V.index]:lower()][dir]
                entry[category]=entry[category]==false
                V:Refresh()
                message(true,L["Change pending. Click Save to apply changes for all guilds."])
            end,"toggle")
            p.options[category][dir]=b
        end
    end
    p.hint=note(p,"",24,321,710,12)
    wrap(p.hint,38)
    p.save=btn(p,L["Save"],22,365,136,function()
        local c=ns.Copy(ns.db); c.sharing=ns.Copy(V.draft)
        local ok,err=ns:ApplyConfig(c)
        message(ok,ok and L["Sharing settings saved."] or err)
    end,"primary")
    btn(p,L["Reset"],168,365,138,function()
        V:LoadRules()
        V:Refresh()
        message(true,L["Unsaved changes discarded."])
    end)
    btn(p,L["General settings"],544,365,188,function() ns.UI:OpenSettings() end)
    return p
end
function V:LoadRules()
    -- A network change can restart plugins without an individual toggle.
    self.previousTab=nil
    self.draft=ns.Copy(ns.db.sharing)
    self.index=math.min(self.index or 1,#ns.db.guilds)
    self.configKey=ns.db.network.."\031"..table.concat(ns.db.guilds,"\031")
    for _,g in ipairs(ns.db.guilds) do
        local key=g:lower()
        self.draft[key]=self.draft[key] or {send={},receive={}}
    end
end
local function makeChat()
    local p=panel()
    note(p,L["Chat tab for /loom"],24,6,155)
    p.tab=btn(p,"",180,0,206,function()
        local options=A:ChatTabs()
        local _,id=A:ChatFrame()
        local nextTab=options[1]
        for i,t in ipairs(options) do
            if id==t.id then nextTab=options[i%#options+1] end
        end
        message(A:SelectTab(nextTab.id,nextTab.title))
        V:Refresh()
    end)
    p.private=btn(p,L["Set up Privat"],395,0,146,function()
        message(A:UsePrivateChat())
        V:Refresh()
    end,"primary")
    p.private:SetScript("OnEnter",function(b)
        if not GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Set up Privat"])
        GameTooltip:AddLine(L["Add a docked chat tab for party, raid, guild, whispers and GuildLoom. If Privat already exists, it stays where it is."],.8,.85,.9,true)
        GameTooltip:Show()
    end)
    p.private:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    p.repair=btn(p,L["Check connection"],550,0,187,function() message(A:Repair()); V:Refresh() end,"primary")
    p.state=note(p,"",24,32,710,12); wrap(p.state,38)
    return p
end
local sortLabels={recipe=L["Recipe"],crafter=L["Crafter"],profession=L["Profession"],
    guild=L["Guild"],count=L["Recipe count"],quality=L["Quality"]}
local sortOrders={recipes={"recipe","profession","crafter","guild"},
    crafters={"crafter","profession","count","guild"},special={"quality","recipe","profession","crafter","guild"}}
local function cycle(list,current,all)
    if not current then return list[1] end
    for i,name in ipairs(list) do
        if name==current then
            if i==#list and all then return nil end
            return list[i%#list+1]
        end
    end
end
local function craftChanged(p)
    if p.resetting then return end
    V.offset,V.confirm=0,nil
    for _,row in ipairs(V.rows or {}) do row.hovered=nil end
    message(true,"")
    V:Refresh()
end
local function craftMode(p,mode,owner)
    local f=p.filters
    f.mode,f.owner,f.quality,f.sort,f.preview=mode,owner,nil,nil,nil
    craftChanged(p)
end
local function clearCraft(p,query)
    p.resetting=true
    p.filters={mode="recipes"}
    p.search:SetText(query or "")
    p.resetting=nil
end
local function previewScan(p)
    clearCraft(p)
    p.filters.profession=A.lastProfession
    p.filters.owner=ns.Features:Self()
    p.filters.preview=A.recipes[A.lastProfession]~=nil
    craftChanged(p)
end
local function audience()
    return ns.Services and ns.Services.PublicationAudience and ns.Services:PublicationAudience("CRAFT")
end
local function pendingShare()
    local name=A.lastProfession
    return V.confirm and V.confirm==A.recipes[name] and V.confirmAudience==audience()
        and V.confirmQuality==(A.recipeQualities and A.recipeQualities[name])
end
local function craft()
    local p=panel()
    p.filters={mode="recipes"}
    p.search=input(p,22,0,296,100)
    p.searchIcon=W.icon(p.search,"search",15,"LEFT",10,0,W.theme("modern").muted)
    p.placeholder=note(p.search,L["Recipe, crafter, profession or guild"],34,7,256,12)
    p.guild=btn(p,"",326,1,149,function()
        p.filters.guild=cycle(ns.db.guilds,p.filters.guild,true)
        craftChanged(p)
    end)
    p.profession=btn(p,"",483,1,149,function()
        p.filters.profession=cycle(p.professions or {},p.filters.profession,true)
        craftChanged(p)
    end)
    p.reset=btn(p,L["Reset"],640,1,95,function() clearCraft(p);craftChanged(p) end)
    p.recipes=btn(p,L["Recipes"],22,37,110,function() craftMode(p,"recipes") end)
    p.crafters=btn(p,L["Crafters"],138,37,118,function() craftMode(p,"crafters") end)
    p.special=btn(p,L["Rare & epic"],262,37,135,function() craftMode(p,"special") end)
    p.quality=btn(p,"",405,37,139,function()
        p.filters.quality=cycle({4,3},p.filters.quality,true);craftChanged(p)
    end)
    p.owner=btn(p,"",405,37,139,function()
        if p.filters.preview then clearCraft(p);craftChanged(p) else craftMode(p,"crafters") end
    end)
    p.sort=btn(p,"",552,37,183,function()
        local f=p.filters
        local order=sortOrders[f.mode]
        f.sort=cycle(order,f.sort or order[1])
        craftChanged(p)
    end)
    p.empty=note(p,"",52,190,650,14)
    p.empty:SetJustifyH("CENTER");wrap(p.empty,70)
    p.scan=btn(p,L["Scan"],22,399,81,function()
        local ok,msg=A:Scan()
        if not ok then ok,msg=A:Scan(true) end
        if ok then previewScan(p) end
        message(ok,msg);V:Refresh()
    end)
    p.prof=btn(p,L["Profession"],110,399,177,function()
        local names={}
        for name in pairs(A.recipes) do names[#names+1]=name end
        for name in pairs(p.shared) do if not A.recipes[name] then names[#names+1]=name end end
        table.sort(names)
        A.lastProfession=cycle(names,A.lastProfession) or names[1]
        if A.lastProfession then previewScan(p) end
    end)
    p.send=btn(p,L["Share list"],294,399,131,function()
        local name=A.lastProfession
        if not name or not A.recipes[name] then return message(false,L["Open your profession window first."]) end
        if not pendingShare() then
            previewScan(p)
            V.confirm=A.recipes[name]
            V.confirmAudience=audience()
            V.confirmQuality=A.recipeQualities and A.recipeQualities[name]
            p.withdraw.label:SetText(L["Withdraw"])
            p.send.label:SetText(L["Confirm"])
            return message(true,string.format(L["%d visible recipes will replace your shared list for %s."],#A.recipes[name],name).." "..ns:SharingLabel("CRAFT"))
        end
        V.confirm=nil
        local ok,result=A:PublishRecipes(name)
        if ok then clearCraft(p);V.offset=0 end
        message(ok,result); V:Refresh()
    end)
    p.withdraw=btn(p,L["Withdraw"],432,399,127,function()
        local name=A.lastProfession
        if not name or not p.shared[name] then return message(false,L["No shared list for this profession."]) end
        if V.confirm~="withdraw:"..name then
            V.confirm="withdraw:"..name
            V:Refresh()
            return message(true,string.format(L["Withdraw the shared list for %s? Offline copies may remain."],name))
        end
        V.confirm=nil
        local ok,result=A:WithdrawRecipes(name)
        if ok then clearCraft(p);V.offset=0 end
        message(ok,result);V:Refresh()
    end,"danger")
    p.offers=btn(p,L["Manage offers"],566,399,169,function()
        if ns.SuiteUI then ns.SuiteUI:Toggle("craft") end
    end)
    p.search:SetScript("OnTextChanged",function() craftChanged(p) end)
    return p
end
local function pvp()
    local p=panel()
    local function confirm(action)
        if V.confirm~=action then
            V.confirm=action
            V:Refresh()
            return message(true,L["Confirm to share your current location for 2 minutes."].." "..ns:SharingLabel("HELP"))
        end
        V.confirm=nil
        message(A:SendPoint(action=="help"))
        V:Refresh()
    end
    p.help=btn(p,L["Call for PvP help"],22,0,178,function() confirm("help") end,"danger")
    p.point=btn(p,L["Share location"],214,0,178,function() confirm("point") end)
    btn(p,L["Cancel"],411,0,125,function() V.confirm=nil; message(true,""); V:Refresh() end)
    p.hint=note(p,L["Shares your location once with approved guilds. There is no tracking. Click a row to replace your current waypoint."],24,30,706,12)
    wrap(p.hint,40)
    return p
end

local PAGE=8
local function move(delta)
    for _,row in ipairs(V.rows) do row.hovered=nil end
    if GameTooltip then GameTooltip:Hide() end
    V.offset=math.max(0,math.min(V.maxOffset or 0,V.offset+delta))
    V:Refresh()
end
function V:Create()
    local frame=W.surface("Frame","GuildLoomNetworkWindow",UIParent)
    self.window=frame
    frame:SetSize(770,566); frame:SetPoint("CENTER"); frame:SetFrameStrata("FULLSCREEN_DIALOG")
    W.fit(frame)
    W.movable(frame)
    ns.UI:AddBackButton(frame,618)
    frame:Hide()
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomNetworkWindow" end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel",function(_,d) if V.table:IsShown() then move(-d*PAGE) end end)
    frame:SetScript("OnHide",function() V.confirm=nil;ns.UI:DismissPopups() end)
    local c=CreateFrame("Frame",nil,frame)
    self.content=c
    self.title=note(c,"",23,16,683,17)
    self.caption=note(c,"",22,44,660,12)
    btn(c,"×",715,10,32,function() frame:Hide() end,"close")
    self.tabs={}
    for i,t in ipairs(tabs) do
        local id=t[1]
        self.tabs[id]=btn(c,t[2],22+(i-1)*122,53,113,function() V:Open(id) end)
    end
    self.panels={privacy=privacy(),diagnose=makeChat(),pvp=pvp(),craft=craft(),stats=panel()}
    self.panels.stats.summary=note(self.panels.stats,"",23,0,700,14)
    self.panels.stats.hint=note(self.panels.stats,L["Showing the latest complete rosters. A question mark indicates missing data."],23,32,710,12)
    self.table=panel()
    self.table:EnableMouse(false)
    self.columns={}
    local x={26,232,388,578}
    local widths={195,148,180,156}
    for i=1,4 do self.columns[i]=note(self.table,"",x[i],80,widths[i],12) end
    self.rows={}
    for i=1,PAGE do
        local row=W.surface("Button",nil,self.table)
        self.rows[i]=row
        row:SetSize(713,29); row:SetPoint("TOPLEFT",22,-98-(i-1)*32)
        row.cells={}
        for j=1,4 do row.cells[j]=note(row,"",x[j]-20,7,widths[j],12) end
        local index=i
        row:SetScript("OnEnter",function(b)
            b.hovered=true
            W.stripe(b,index,true,ns.db.style)
            if GameTooltip and b.item then
                GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
                GameTooltip:SetText(ns:SafeText(b.item.tip or table.concat(b.item," · ")))
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave",function(b)
            b.hovered=nil
            W.stripe(b,index,false,ns.db.style)
            if GameTooltip then GameTooltip:Hide() end
            if V.deferred then V:Refresh() end
        end)
        row:SetScript("OnClick",function(b) if b.item and b.item.action then b.item.action() end end)
    end
    self.previous=btn(self.table,L["Back"],22,365,108,function() move(-PAGE) end)
    self.range=note(self.table,"",147,370,411)
    self.next=btn(self.table,L["Next"],622,365,108,function() move(PAGE) end)
    self.status=note(c,"",24,505,715,12); wrap(self.status,46)
end
local function whisper(owner)
    local f=ChatFrameUtil and ChatFrameUtil.SendTell or ChatFrame_SendTell
    if f then f(owner)
    else message(false,L["Whispering is unavailable."]) end
end
local function prettyOwner(owner)
    if ns.Model and ns.Model.DisplayName then return ns.Model:DisplayName(owner) end
    return owner
end
local function craftData(self,p)
    local f=p.filters
    local rows,professions,shared=A:RecipeRows(p.search:GetText(),f)
    p.professions=professions or {}
    p.shared=shared or {}
    if not A.recipes[A.lastProfession] and not p.shared[A.lastProfession] then
        A.lastProfession=next(p.shared) or next(A.recipes)
    end
    p.search:SetFont(W.theme().font,13,"")
    p.placeholder:SetShown(p.search:GetText()=="")
    p.placeholder:SetTextColor(unpack(W.theme().muted))
    p.prof.label:SetText(ns:SafeText(A.lastProfession or L["No profession"]))
    local mayShare=not ns.Features.CanPublish or ns.Features:CanPublish("CRAFT")
    local pending=mayShare and pendingShare()
    local withdrawing=mayShare and A.lastProfession and self.confirm=="withdraw:"..A.lastProfession and p.shared[A.lastProfession]
    if self.confirm and not pending and not withdrawing then self.confirm=nil;message(true,"") end
    p.withdraw.label:SetText(withdrawing and L["Confirm"] or L["Withdraw"])
    if p.send.SetEnabled then p.send:SetEnabled(mayShare) end
    if p.withdraw.SetEnabled then p.withdraw:SetEnabled(mayShare and p.shared[A.lastProfession]==true) end
    W.skin(p.withdraw,"danger")
    p.send.label:SetText(pending and L["Confirm"] or L["Share list"])
    p.guild.label:SetText(ns:SafeText(f.guild or L["All guilds"]))
    p.profession.label:SetText(ns:SafeText(f.profession or L["All professions"]))
    p.sort.label:SetText(string.format(L["Sort · %s"],sortLabels[f.sort or sortOrders[f.mode][1]]))
    p.quality:SetShown(f.mode=="special")
    p.quality.label:SetText(f.quality==4 and L["Epic"] or f.quality==3 and L["Rare"] or L["Both qualities"])
    p.owner:SetShown(f.owner~=nil)
    if f.owner then p.owner.label:SetText(ns:SafeText("× "..prettyOwner(f.owner))) end
    for mode in pairs(sortOrders) do W.skin(p[mode],mode==f.mode and "primary" or "button") end
    W.skin(p.guild,"tab",f.guild~=nil);W.skin(p.profession,"tab",f.profession~=nil)
    W.skin(p.send,"primary")
    p.empty:SetShown(#rows==0)
    p.empty:SetTextColor(unpack(W.theme().muted))
    p.empty:SetText(f.mode=="special" and L["No rare or epic items found. Scan a profession and share it again to add item quality."]
        or L["No matches. Reset the filters or open a profession to scan your recipes."])
    if self.status:GetText()=="" or self.status:GetText()==p.lastHint then
        p.lastHint=not mayShare and L["You do not have permission to share professions."]
            or f.mode=="crafters" and L["Select a crafter to see matching recipes and offers. Only connected players with shared data are listed alongside your scans."]
            or f.mode=="special" and L["Only rare and epic crafted items reported by WoW. Click a provider to whisper."]
            or L["Search by recipe, profession or player. Open a profession to scan visible recipes locally. Click a crafter to whisper."]
        self.status:SetText(p.lastHint)
        self.status:SetTextColor(unpack(W.theme().muted))
    end
    local headers=f.mode=="crafters" and {L["Crafter"],L["Profession"],L["Guild"],L["Recipes / offers"]}
        or {L["Recipe / offer"],L["Profession"],L["Crafter"],L["Guild"]}
    return headers,rows
end
-- Build UI objects only for the current page. Re-check the current view
-- before opening a whisper, even if a roster update was deferred on hover.
local function craftItem(p,r)
    local owner=prettyOwner(r.owner)
    local function selectRow()
        if V.active~="craft" or not visible("craft") then return end
        local current=A:RecipeRows(p.search:GetText(),p.filters)
        for _,item in ipairs(current) do
            if item.owner==r.owner and item.guild==r.guild and item.profession==r.profession and item.text==r.text then
                if r.count then craftMode(p,"recipes",r.owner)
                elseif not r.own then whisper(r.owner) end
                return
            end
        end
        craftChanged(p)
        message(false,L["Your permissions or the data source have changed."])
    end
    if r.count then
        local counts=string.format("%d  /  %d",r.count,r.offers)
        return {owner,r.profession,r.guild,counts,action=selectRow,
            tip=r.owner.." · "..r.guild.." · "..r.profession.." · "..string.format(L["%d recipes, %d offers, %d rare or epic"],r.count,r.offers,r.special)}
    end
    local state=r.quality==4 and L["Epic"] or r.quality==3 and L["Rare"] or r.offer and L["Offer / request"] or L["Recipe"]
    local who=r.isLocal and L["Private"] or owner
    local tip=r.text.." · "..state.." · "..r.profession.." · "..r.owner.." · "..(r.guild or "")
    return {r.text,r.profession,who,r.guild or "",quality=r.quality,action=not r.own and selectRow or nil,
        tip=tip..(r.isLocal and " · "..L["Private"] or not r.own and " · "..L["Whisper"] or "")}
end
function V:Data(p)
    local rows={}
    if self.active=="diagnose" then
        local summary,joined=A:Diagnostics()
        local label=L["Default chat tab (fallback)"]
        local _,id=A:ChatFrame()
        for _,t in ipairs(A:ChatTabs()) do
            if t.id==id and (id~=0 or ns.db.chatTab==0) then label=t.name end
        end
        p.tab.label:SetText(ns:SafeText(label))
        p.state:SetText(ns:SafeText((joined and L["Joined channel"] or L["Channel unavailable"]).." · "..ns.db.channel.." · "..ns:Status()))
        for _,r in ipairs(summary.guilds) do
            local age=r.age and string.format(L["%d s ago"],math.floor(r.age)) or L["No roster yet"]
            rows[#rows+1]={r.name,r.link,r.fresh and age or "? · "..age, r.reporter~="" and r.reporter or "–"}
        end
        return {L["Guild"],L["Connection"],L["Last valid roster"],L["Reported by"]},rows
    elseif self.active=="craft" then
        return craftData(self,p)
    elseif self.active=="pvp" then
        local mayShare=not ns.Features.CanPublish or ns.Features:CanPublish("HELP")
        if not mayShare then self.confirm=nil end
        if p.help.SetEnabled then p.help:SetEnabled(mayShare);p.point:SetEnabled(mayShare) end
        p.hint:SetText(mayShare and L["Shares your location once with approved guilds. There is no tracking. Click a row to replace your current waypoint."] or L["You do not have permission to request PvP help."])
        p.help.label:SetText(self.confirm=="help" and L["Confirm call"] or L["Call for PvP help"])
        p.point.label:SetText(self.confirm=="point" and L["Confirm location"] or L["Share location"])
        for _,r in ipairs(A:Points()) do
            local point=r
            local zone=C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(r.map)
            local pos=string.format("%.1f / %.1f",r.x/10,r.y/10)
            rows[#rows+1]={r.owner,r.help and L["Needs help"] or L["Location"],zone and zone.name or string.format(L["Map %d"],r.map),pos,
                tip=r.owner.." · "..r.guild.." · "..pos.." · "..string.format(L["%d s left"],math.max(0,r.time+120-GetServerTime())),
                action=function() message(A:Waypoint(point)) end}
        end
        return {L["Player"],L["Report"],L["Zone"],L["Coordinates"]},rows
    else
        local summary=ns.Model:Summary()
        p.summary:SetText(string.format(L["%d online · %d of %d guilds up to date"],summary.online,summary.fresh,summary.total))
        for _,r in ipairs(A:Statistics()) do
            rows[#rows+1]={r.guild,r.count and string.format("%d   /   %.1f",r.count,r.average) or "?",
                r.count and string.format("%d   /   %d   /   %d",r.active,r.afk,r.dnd) or "?",
                r.count and activity(r.zone)..(r.players>0 and " ("..r.players..")" or "") or "?"}
        end
        return {L["Guild"],L["Online / Avg. level"],L["Active / AFK / DND"],L["Most common zone"]},rows
    end
end

function V:Layout()
    local theme,modern=W.theme(),ns.db.style=="modern"
    W.shell(self.window,self.content,770,566,"settings",L["Network options"],ns.db.style)
    local scale=self.window:GetEffectiveScale()
    local changed=self.theme~=theme or self.scale~=scale or self.hudScale~=ns.db.scale
    if changed then
        self.theme,self.scale,self.hudScale=theme,scale,ns.db.scale
        self.title:ClearAllPoints()
        self.title:SetPoint("TOPLEFT",modern and 20 or 23,modern and -9 or -16)
        self.title:SetFont(theme.heading,modern and 25 or 17,"")
        self.title:SetWidth(modern and 683 or 582)
        self.title:SetTextColor(unpack(modern and theme.text or theme.accent))
        self.caption:SetShown(modern)
        self.caption:SetTextColor(unpack(theme.muted))
        self.range:SetJustifyH(modern and "CENTER" or "LEFT")
        self.range:SetTextColor(unpack(modern and theme.muted or theme.text))
        for b,role in pairs(self.controls) do
            W.skin(b,role,b.focused)
        end
        local privacy=self.panels.privacy
        privacy.guild:SetFont(theme.heading,15,"")
        privacy.sendLabel:SetTextColor(unpack(modern and theme.accent or theme.text))
        privacy.receiveLabel:SetTextColor(unpack(modern and theme.accent or theme.text))
        for i,row in ipairs(privacy.rows) do W.stripe(row,i,false,ns.db.style) end
        local craft=self.panels.craft
        craft.placeholder:ClearAllPoints()
        craft.placeholder:SetPoint("TOPLEFT",modern and 34 or 7,-7)
        if craft.searchIcon then craft.searchIcon:SetShown(modern);craft.searchIcon:SetVertexColor(unpack(theme.muted)) end
        if craft.search.SetTextInsets then craft.search:SetTextInsets(modern and 34 or 7,7,0,0) end
        for _,panel in pairs(self.panels) do
            if panel.hint then panel.hint:SetTextColor(unpack(modern and theme.muted or theme.text)) end
        end
        for _,row in ipairs(self.rows) do W.skin(row,"quiet") end
    end
    local directory=self.active=="craft" and self.panels.craft.filters.mode=="crafters"
    if changed or self.previousTab~=self.active or self.directoryLayout~=directory then
        self.directoryLayout=directory
        local isCraft=self.active=="craft"
        self.status:ClearAllPoints()
        self.status:SetPoint("TOPLEFT",24,isCraft and -530 or -505)
        self.status:SetHeight(isCraft and 32 or 46)
        local x=isCraft and {26,265,411,582} or {26,232,388,578}
        local widths=isCraft and {230,137,162,143} or {195,148,180,156}
        if directory then x,widths={26,201,446,598},{166,236,143,130} end
        for i,col in ipairs(self.columns) do
            col:ClearAllPoints(); col:SetPoint("TOPLEFT",x[i],-80); col:SetWidth(widths[i])
            for _,row in ipairs(self.rows) do
                local cell=row.cells[i]
                cell:ClearAllPoints();cell:SetPoint("TOPLEFT",x[i]-20,-7);cell:SetWidth(widths[i])
            end
        end
        local slot=0
        for _,tab in ipairs(tabs) do
            local id=tab[1]
            local b,selected=self.tabs[id],id==self.active
            if self.panels[id] then self.panels[id]:SetShown(selected) end
            local shown=visible(id)
            b:SetShown(shown)
            if shown then slot=slot+1 end
            if shown and modern then
                W.rail(b,self.window,slot,id,selected,ns.db.style)
            elseif shown then
                b:ClearAllPoints(); b:SetPoint("TOPLEFT",22+(slot-1)*122,-53)
                b:SetSize(113,26); b.label:SetWidth(103)
                b.label:SetTextColor(unpack(selected and theme.accent or theme.text))
            end
        end
        self.previousTab=self.active
    end
    self.title:SetText(modern and self.tabs[self.active].label:GetText() or ns:SafeText(ns.db.label.."  ·  "..L["Network options"]))
    self.caption:SetText(ns:SafeText(ns.db.label))
end

function V:OnPluginChanged(id)
    if id~="craft" and id~="pvp" then return end
    if id=="craft" and self.panels then clearCraft(self.panels.craft) end
    self.previousTab=nil
    self:Refresh()
end
function V:Refresh(timer)
    if not self.window or not self.window:IsShown() then return end
    if not visible(self.active) then
        self.active,self.confirm,self.offset="privacy",nil,0
        for _,row in ipairs(self.rows) do row.hovered=false;row.item=nil end
        message(true,"")
    end
    if timer and self.active~="diagnose" and self.active~="pvp" and self.active~="stats" and self.active~="craft" then return end
    if self.configKey~=ns.db.network.."\031"..table.concat(ns.db.guilds,"\031") then
        self:LoadRules(); self.confirm=nil; self.offset=0
        clearCraft(self.panels.craft)
        for _,row in ipairs(self.rows) do row.hovered=nil end
        message(true,"")
    end
    self:Layout()
    local p=self.panels[self.active]
    self.table:SetShown(self.active~="privacy")
    if self.active=="privacy" then
        local guild=ns.db.guilds[self.index]
        p.guild:SetText(ns:SafeText(guild.."  ·  "..self.index.."/"..#ns.db.guilds))
        for category,directions in pairs(p.options) do
            for dir,b in pairs(directions) do
                local rule=self.draft[guild:lower()][dir]
                local on=rule[category]~=false
                b.label:SetText(on and L["On"] or L["Off"])
                W.skin(b,"toggle",on)
                b.label:SetTextColor(unpack(on and W.theme().accent or W.theme().muted))
            end
        end
        p.hint:SetText((ns.db.shareRoster and L["Set sending and receiving separately for each guild."] or L["All sharing is off."])..
            " "..L["Applications, decisions, ledger and notes stay local. Map pins require zone sharing. Confirm before sharing your location."])
        return
    end
    for _,row in ipairs(self.rows) do
        if row.hovered then
            if self.active~="craft" or (ns.CraftDirectory and ns.CraftDirectory:CanDefer()) then
                self.deferred=true;return
            end
            row.hovered=nil
            if GameTooltip then GameTooltip:Hide() end
        end
    end
    self.deferred=nil
    local headers,items=self:Data(p)
    for i,f in ipairs(self.columns) do f:SetText(headers[i]); f:SetTextColor(unpack(W.theme().accent)) end
    self.maxOffset=math.max(0,math.floor((#items-1)/PAGE)*PAGE)
    self.offset=math.min(self.offset,self.maxOffset)
    for i,row in ipairs(self.rows) do
        row.item=items[i+self.offset]
        if self.active=="craft" and row.item then row.item=craftItem(p,row.item) end
        row:SetShown(row.item~=nil)
        if row.item then
            W.stripe(row,i,false,ns.db.style)
            for j,f in ipairs(row.cells) do f:SetText(ns:SafeText(row.item[j])) end
            if self.directoryLayout and row.cells[2].GetUnboundedStringWidth and row.cells[2]:GetUnboundedStringWidth()>236 then
                local list=items[i+self.offset].professions
                if list and #list>1 then row.cells[2]:SetText(ns:SafeText(list[1].."  +"..(#list-1))) end
            end
            local q=row.item.quality
            row.cells[1]:SetTextColor(unpack(q==4 and {.77,.48,1} or q==3 and {.32,.72,1} or W.theme().text))
            row.cells[4]:SetTextColor(unpack(ns.db.style=="modern" and row.item.action and W.theme().accent or W.theme().text))
        end
    end
    if self.previous.SetEnabled then
        self.previous:SetEnabled(self.offset>0)
        self.next:SetEnabled(self.offset<self.maxOffset)
    end
    W.skin(self.previous,"button")
    W.skin(self.next,"button")
    self.range:SetText(#items==0 and L["No entries"] or string.format(L["%d–%d of %d"],self.offset+1,math.min(#items,self.offset+PAGE),#items))
end
function V:Open(id,query)
    if id=="profile" or not ns.Access:Active() then
        ns.AccessUI:Open()
        return
    end
    if not self.window then self:Create() end
    if query or (self.configKey and self.configKey~=ns.db.network.."\031"..table.concat(ns.db.guilds,"\031")) then
        clearCraft(self.panels.craft,query)
    end
    if not self.window:IsShown() then self:LoadRules() end
    self.active=self.panels[id] and visible(id) and id or "privacy"
    self.offset,self.confirm=0,nil
    for _,row in ipairs(self.rows) do row.hovered=nil end
    W.fit(self.window)
    ns.UI:Present(self.window)
    message(true,"")
    self:Refresh()
end
function V:Toggle(id)
    if self.window and self.window:IsShown() and self.active==(id or "privacy") then self.window:Hide()
    else self:Open(id) end
end
