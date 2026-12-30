local ADDON, ns = ...
local L = ns.L
local unpack = unpack or table.unpack
local S = { tab="office", offset=0, selected={}, controls={} }
ns.SuiteUI = S
local tabs={
    {id="office",label=L["Offices"],kind="OFFICE"},{id="rooms",label=L["Chat rooms"]},
    {id="applications",label=L["Applications"],kind="APPLICATION"},{id="ledger",label=L["Ledger"],kind="LEDGER"},
    {id="map",label=L["Map"]},{id="games",label=L["Games"],kind="GAME"},
    {id="notice",label=L["Notice board"],kind="NOTICE"},{id="events",label=L["Events"],kind="EVENT"},{id="craft",label=L["Crafting"],kind="CRAFT"},
    {id="groups",label=L["Group finder"],kind="GROUP"},{id="requests",label=L["Requests"],kind="REQUEST"},{id="polls",label=L["Polls"],kind="POLL"},
}
local byID={}; for _,t in ipairs(tabs) do byID[t.id]=t end
function S:TabCategory(id)
    id=id or self.tab
    local kind=byID[id] and byID[id].kind
    return kind and ns.Features:Category(kind) or (id=="map" and "roster" or id=="rooms" and "groups" or "other")
end
function S:AllowedTab(id)
    return not ns.Access or (ns.Access:Active() and ns.Access:Can(self:TabCategory(id)))
end
local palettes={
    modern={bg={.105,.113,.121,.96},border={.02,.025,.03,1},accent={.24,.72,.95,1},text={.93,.94,.96,1},muted={.62,.65,.69,1},font="Fonts\\ARIALN.TTF"},
    classic={bg={.09,.07,.045,.98},border={.68,.51,.24,1},accent={1,.82,.36,1},text={1,.94,.81,1},muted={.72,.66,.52,1},font="Fonts\\FRIZQT__.TTF"},
}
local function palette() return palettes[ns.db.style] or palettes.modern end
local function display(value) return tostring(value or ""):gsub("|","||"):gsub("[%z\1-\9\11-\31\127]"," ") end
local function single(value) return ns:SafeText(value) end
local function source(value) return value=="local" and L["local"] or value=="guild" and L["your guild"] or L["reported"] end
local applicationStates = {all=L["all"], pending=L["pending"], accepted=L["accepted"], rejected=L["rejected"], withdrawn=L["withdrawn"]}
local attendanceStates = {yes=L["Going"], no=L["Not going"], maybe=L["Maybe"]}
local function own(record)
    local name=ns.Features:Self()
    return record and type(name)=="string" and record.owner:lower()==name:lower()
end
local function style(frame)
    local p=palette(); local classic=ns.db.style=="classic"
    frame:SetBackdrop({bgFile=classic and "Interface\\Tooltips\\UI-Tooltip-Background" or "Interface\\Buttons\\WHITE8X8",
        edgeFile=classic and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\Buttons\\WHITE8X8",
        tile=classic,tileSize=16,edgeSize=classic and 12 or 1/math.max(.1,frame:GetEffectiveScale()),
        insets={left=classic and 3 or 1,right=classic and 3 or 1,top=classic and 3 or 1,bottom=classic and 3 or 1}})
    frame:SetBackdropColor(unpack(p.bg)); frame:SetBackdropBorderColor(unpack(p.border))
end
local function surface(kind,parent)
    local f=CreateFrame(kind or "Frame",nil,parent,"BackdropTemplate")
    S.surfaces=S.surfaces or {}; S.surfaces[#S.surfaces+1]=f; style(f); return f
end
local function label(parent,size,x,y,width,wrap)
    local f=parent:CreateFontString(nil,"OVERLAY")
    f:SetFont(palette().font,size,""); f:SetTextColor(unpack(palette().text)); f:SetJustifyH("LEFT")
    f:SetWordWrap(wrap or false); f:SetPoint("TOPLEFT",x,y); f:SetWidth(width)
    S.fonts=S.fonts or {}; S.fonts[#S.fonts+1]={object=f,size=size}; return f
end
local function button(parent,title,width,x,y,callback)
    local b=surface("Button",parent); b:SetPoint("TOPLEFT",x,y); b:SetSize(width,26)
    b.label=label(b,12,5,-6,width-10); b.label:SetJustifyH("CENTER"); b.label:SetText(title)
    b:SetScript("OnClick",callback)
    b:SetScript("OnEnter",function(self) self:SetBackdropBorderColor(unpack(palette().accent)) end)
    b:SetScript("OnLeave",function(self) self:SetBackdropBorderColor(unpack(palette().border)) end)
    return b
end
local function field(parent,index)
    local t=label(parent,11,0,-(index-1)*42,252)
    local bg=surface("Frame",parent); bg:SetPoint("TOPLEFT",0,-15-(index-1)*42); bg:SetSize(254,24)
    local e=CreateFrame("EditBox",nil,bg); e:SetPoint("TOPLEFT",7,-3); e:SetPoint("BOTTOMRIGHT",-7,3)
    e:SetFont(palette().font,12,""); e:SetAutoFocus(false); e:SetMaxLetters(256)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    return {title=t,bg=bg,edit=e}
end
local function screenFit(frame)
    frame:SetScale(math.min(1,math.max(.25,(UIParent:GetWidth()-24)/900),math.max(.25,(UIParent:GetHeight()-24)/720)))
end
local function makeMovable(frame)
    frame:SetMovable(true); frame:SetClampedToScreen(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
end
function S:Message(text,isError)
    self.window.message:SetText(display(text or ""))
    self.window.message:SetTextColor(unpack(isError and {1,.4,.32,1} or palette().accent))
end
function S:Action(callback,message)
    if not self:AllowedTab() then self:Refresh();self:Message(L["You do not have permission to use this section."],true);return end
    self:Message(""); local result,err=callback()
    if result==nil or result==false then self:Message(err or L["Action unavailable."],true); return end
    self:Refresh(); self:Message(message or L["Saved."]); return result
end
function S:ShowCopy(title,value)
    if not self:AllowedTab() then self:Message(L["You do not have permission to export this data."],true);return end
    if value==nil then self:Message(L["No data to export."],true); return end
    if not self.copy then
        local f=surface("Frame",self.window); self.copy=f; f:SetSize(650,500); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        f.title=label(f,18,16,-14,580)
        f.hint=label(f,11,16,-43,600); f.hint:SetText(L["Click the text and press Ctrl+A, then Ctrl+C to copy. Edits here are temporary."])
        local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",16,-74); scroll:SetPoint("BOTTOMRIGHT",-38,55)
        local edit=CreateFrame("EditBox",nil,scroll); edit:SetWidth(578); edit:SetHeight(350); edit:SetMultiLine(true)
        edit:SetFont(palette().font,12,""); edit:SetAutoFocus(false); scroll:SetScrollChild(edit)
        edit:SetScript("OnEscapePressed",function() f:Hide() end)
        edit:SetScript("OnCursorChanged",function(_,_,cursorY,_,cursorHeight)
            local position=-cursorY; local offset=scroll:GetVerticalScroll()
            if position<offset then scroll:SetVerticalScroll(position)
            elseif position+cursorHeight>offset+scroll:GetHeight() then scroll:SetVerticalScroll(position+cursorHeight-scroll:GetHeight()) end
        end)
        f.edit=edit; f.scroll=scroll
        f.measure=f:CreateFontString(nil,"BACKGROUND"); f.measure:SetFont(palette().font,12,""); f.measure:SetWidth(578); f.measure:SetWordWrap(true); f.measure:Hide()
        f:SetScript("OnHide",function()
            edit:ClearFocus();edit:SetText("");f.measure:SetText("");f.title:SetText("")
            S.copyCategory,S.copyRecord=nil,nil
        end)
        button(f,L["Select all"],160,16,-459,function() edit:SetFocus(); edit:HighlightText() end)
        button(f,L["Close"],130,504,-459,function() f:Hide() end); f:Hide()
    end
    self.copy.title:SetText(display(title)); self.copy.edit:SetFont(palette().font,12,"")
    self.copy.measure:SetFont(palette().font,12,""); self.copy.measure:SetText(tostring(value))
    self.copy.edit:SetText(tostring(value)); self.copy.edit:SetHeight(math.max(350,self.copy.measure:GetStringHeight()+20))
    self.copy.scroll:SetVerticalScroll(0); self.copy:Show(); self.copy:Raise()
    self.copyCategory=self:TabCategory();self.copyRecord=self:Selection()
end
local definitions={
    office={fields={L["Player (Name-Realm)"],L["Office / title"]},hint=L["Only your guild master can assign alliance offices to members of your guild."]},
    rooms={fields={L["Message (optional)"]},hint=L["Officer chat stays within your guild. Group and trade chat use WoW channels."]},
    applications={fields={L["Target guild"],L["Private note"],L["Preferred role"],L["Candidate to add"]},hint=L["Applications and decisions stay on this device. You need guild permissions to invite players."]},
    ledger={fields={L["Amount (+/- gold or g/s/c)"],L["Reason"],L["Reference (optional)"]},hint=L["Local ledger only. No bank balance or gold transfers. Guild ranks 0 and 1 can post entries. To correct an entry, post a reversal."]},
    map={fields={},hint=L["Zones come from recent reports. Only available maps can open. Exact positions and layers are unknown."]},
    games={fields={},hint=""},notice={fields={L["Notice"]},hint=L["Share notices with the alliance. You can edit and delete your own posts."]},
    events={fields={L["Title"],"UTC: YYYY-MM-DD HH:MM",L["Meeting point"],L["My role (Tank/Healer/DPS/Flex)"],L["Public RSVP note"],L["Character to invite"]},hint=L["UTC events appear in date order. Sharing settings apply to roles and RSVPs. Click to invite."]},
    craft={fields={L["Profession"],L["Offer / request"]},hint=L["Offers and requests are visible to the alliance. Use WoW chat to contact players."]},
    groups={fields={L["Activity / dungeon / raid"],L["Role (Tank/Healer/DPS/Flex)"],L["Open spots (1–40)"],L["Expires in minutes (1–1440)"],L["Public note"]},hint=L["Listings expire automatically. Sending or accepting a request does not send a group invite."]},
    requests={fields={L["Public reply"]},hint=L["The listing owner confirms requests. Once confirmed, click to send an invite. No one joins automatically."]},
    polls={fields={L["Question"],L["2–8 options separated by semicolons"],L["Duration in minutes"],L["My choice (number)"]},hint=L["One public vote per character. You can change your vote. Multiple characters can belong to one person."]},
}
function S:Values()
    local values={}; for i,control in ipairs(self.controls) do values[i]=control.edit:GetText() or "" end; return values
end
function S:LoadFields(record)
    if not record or not record.fields then return end
    local fields=record.fields
    if self.tab=="applications" then fields={fields[2] or "",fields[3] or "",fields[4] or "",fields[1] or ""} end
    if self.tab=="groups" then fields={fields[2],fields[3],fields[4],tostring(math.max(1,math.ceil((tonumber(fields[5])-(GetServerTime and GetServerTime() or 0))/60))),fields[6]} end
    if self.tab=="requests" then fields={""} end
    if self.tab=="polls" then local options={};for i=3,#fields do options[#options+1]=fields[i] end;fields={fields[1],table.concat(options,"; "),"30",""} end
    if self.tab=="events" then fields={fields[1],fields[2],fields[3],"","",""} end
    for i,control in ipairs(self.controls) do control.edit:SetText(fields[i] or "") end
end
function S:ShowTab(id)
    if not byID[id] then id="office" end
    self.changingTab=true
    if self.copy then self.copy:Hide() end
    self.tab=id; self.offset=0; self.window.search:SetText("")
    local definition=definitions[id]; local _,guild=ns.Features:Self()
    for i,control in ipairs(self.controls) do
        local title=definition.fields[i]; control.title:SetShown(title~=nil); control.bg:SetShown(title~=nil)
        control.title:SetText(title or ""); control.edit:SetText("")
    end
    if id=="applications" then self.controls[1].edit:SetText(guild or ns.db.guilds[1] or "") end
    if id=="groups" then self.controls[3].edit:SetText("1");self.controls[4].edit:SetText("30") end
    if id=="polls" then self.controls[3].edit:SetText("30") end
    self.window.formChild:SetHeight(math.max(130,#definition.fields*42));self.window.formScroll:SetVerticalScroll(0)
    self.window.formScroll:SetShown(#definition.fields>0);self.window.sharing:SetShown(#definition.fields>0)
    self.changingTab=nil
    self.window.hint:SetText(definition.hint); self:Message(""); self:Refresh()
end
function S:GetItems()
    if not self:AllowedTab() then return {} end
    local query=self.window.search:GetText() or ""
    if self.tab=="rooms" then
        local items={}; for _,room in ipairs(ns.Activities:Rooms()) do
            if query=="" or (room.label.." "..room.description):lower():find(query:lower(),1,true) then items[#items+1]=room end
        end; return items
    elseif self.tab=="map" then return ns.Activities:ZoneGroups(query)
    elseif self.tab=="games" then
        local items={}; for _,record in ipairs(ns.Activities:GameScores()) do
            local title,detail=ns.Features:FormatRecord(record)
            if query=="" or (tostring(title).." "..tostring(detail)):lower():find(query:lower(),1,true) then items[#items+1]=record end
        end; return items
    end
    if self.tab=="groups" then return ns.Features:Groups(query) end
    if self.tab=="requests" then return ns.Features:GroupRequests(nil,query) end
    if self.tab=="applications" then return ns.Features:Applications(query,self.applicationFilter or "all") end
    if self.tab=="events" then return ns.Features:Events(query) end
    return ns.Features:List(byID[self.tab].kind,query)
end
function S:Selection()
    local key=self.selected[self.tab]
    for _,item in ipairs(self.items or {}) do if (item.id or item.zone)==key then return item end end
end
function S:RecordDetails(record)
    -- The poll panel computes the complete vote breakdown once below.
    local title,detail
    if record.kind=="POLL" then title,detail=record.fields[1],""
    else title,detail=ns.Features:FormatRecord(record) end
    self.window.detailTitle:SetText(display(title))
    self.window.detailOwner:SetText(string.format(L["By %s · %s"],single(record.owner),single(record.guild)))
    self.window.detailSource:SetText(string.format(own(record) and L["Source: %s · your entry"] or L["Source: %s · other player"],source(record.source)))
    self.window.detailText:SetText(display(detail)); self.window.detailChild:SetHeight(math.max(68,self.window.detailText:GetStringHeight()+8))
end
function S:SetActions(actions)
    local top=self.tab=="games" and 442 or 336
    local selected,tab,network=self:Selection(),self.tab,ns.db.network
    for i,b in ipairs(self.window.actions) do
        local item=actions[i]; b:SetShown(item~=nil)
        b.callback=nil
        if item then
            local callback=item[2]
            b.label:SetText(item[1]); b.callback=function()
                if network~=ns.db.network or tab~=S.tab or not S:AllowedTab(tab)
                    or (selected and selected.kind and not ns.Features:Visible(selected)) then
                    S:Refresh();S:Message(L["Your permissions or the data source have changed."],true);return
                end
                return callback()
            end; b:SetEnabled(item[3]~=false)
            b.label:SetTextColor(unpack(item[3]==false and palette().muted or palette().text)); b:ClearAllPoints()
            b:SetPoint("TOPLEFT",self.window.right,"TOPLEFT",14+((i-1)%2)*140,-top-math.floor((i-1)/2)*29)
        end
    end
    local hintTop=top+math.ceil(#actions/2)*29+5
    self.window.hint:ClearAllPoints(); self.window.hint:SetPoint("TOPLEFT",14,-hintTop)
    self.window.hint:SetHeight(math.max(1,520-hintTop-7))
end
function S:RefreshDetails()
    local f=self.window; local selected=self:Selection(); local values=function() return self:Values() end
    local actions={}; local _,guild=ns.Features:Self()
    local function add(caption,callback,allowed) actions[#actions+1]={caption,callback,allowed} end
    f.detailTitle:SetText(L["No entry selected"]); f.detailOwner:SetText(""); f.detailSource:SetText("")
    f.detailText:SetText(L["Select an entry on the left or use the form."]); f.detailChild:SetHeight(68)
    local recordKind=byID[self.tab].kind
    f.sharing:SetText(ns.SharingLabel and ns:SharingLabel(recordKind) or ((recordKind=="APPLICATION" or recordKind=="LEDGER") and L["Local only"] or L["Shared according to your alliance settings"]))
    local detailKey=self.tab..":"..tostring(selected and (selected.id or selected.zone) or "")
    if detailKey~=self.detailKey then f.detailScroll:SetVerticalScroll(0); self.detailKey=detailKey end
    for _,b in ipairs(f.gameCells) do b:Hide() end
    if not self:AllowedTab() then
        f.detailTitle:SetText(L["Access restricted"]);f.detailText:SetText(L["You need active alliance access and permission to use this section."])
        f.sharing:SetText(L["Permission required to share"]);f.formScroll:Hide()
        for _,control in ipairs(self.controls) do control.edit:SetText("") end
        self:SetActions({});return
    end
    f.formScroll:SetShown(#definitions[self.tab].fields>0)
    if selected and selected.kind then self:RecordDetails(selected) end
    if self.tab=="office" then
        add(L["Assign office"],function() local v=values(); S:Action(function() return ns.Features:AssignOffice(v[1],v[2]) end,L["Office assigned."]) end,ns.Features:CanManage(guild))
    elseif self.tab=="rooms" then
        local room=selected
        f.sharing:SetText(room and room.id=="officer" and L["Your guild's officer chat"] or (ns.Access and L["WoW channel with alliance password · WoW manages access"] or L["Public WoW channel · anyone can join"]))
        f.detailTitle:SetText(room and display(room.label) or L["Select a chat room"]); f.detailOwner:SetText(L["Use the standard WoW chat controls"])
        f.detailSource:SetText(room and room.id=="officer" and L["Officer chat · your guild only"] or (ns.Access and L["WoW chat · alliance password required"] or L["Visible channel · privacy is not guaranteed"]))
        f.detailText:SetText(room and display(room.description) or L["Select a room on the left."])
        add(L["Open room"],function() if not room then return end local v=values(); S:Action(function() return ns.Activities:OpenRoom(room.id,v[1]) end,L["Chat opened. Press Enter to send your message."]) end,room~=nil)
        add(L["Copy history"],function()
            if not room then return end
            local out={}; for _,entry in ipairs(ns.Activities:History(room.id,"")) do out[#out+1]=tostring(entry.name)..": "..tostring(entry.text) end
            S:ShowCopy(string.format(L["%s – local history"],room.label),table.concat(out,"\n"))
        end,room~=nil)
    elseif self.tab=="applications" then
        add(L["Apply to guild"],function() local v=values(); S:Action(function() return ns.Features:Apply(v[1],v[2],v[3]) end,L["Application saved locally. No data was sent."]) end)
        add(L["Add candidate"],function() local v=values(); S:Action(function() return ns.Features:AddCandidate(v[4],v[1],v[2],v[3]) end,L["Candidate saved locally."]) end,ns.Features:CanInvite(guild))
        local target=selected and selected.fields[2]; local mayDecide=selected~=nil and ns.Features:CanInvite(target)
        add(L["Accept"],function() if selected then S:Action(function() return ns.Features:Decide(selected.id,"accepted",values()[2]) end,L["Application accepted. Send the invite separately."]) end end,mayDecide)
        add(L["Decline"],function() if selected then S:Action(function() return ns.Features:Decide(selected.id,"rejected",values()[2]) end,L["Application declined."]) end end,mayDecide)
        add(L["Withdraw"],function() if selected then S:Action(function() return ns.Features:Decide(selected.id,"withdrawn",values()[2]) end,L["Application withdrawn."]) end end,own(selected) or false)
        add(L["Invite player"],function() if selected then S:Action(function() return ns.Features:Invite(selected.fields[1]) end,L["Guild invite requested."]) end end,mayDecide)
        add(string.format(L["Status: %s"],applicationStates[self.applicationFilter or "all"]),function()
            local states={"all","pending","accepted","rejected","withdrawn"};local index=1;for i,state in ipairs(states) do if state==S.applicationFilter then index=i end end
            S.applicationFilter=states[index%#states+1];S.offset=0;S:Refresh()
        end)
        if selected then for _,decision in ipairs(ns.Features:List("DECISION","")) do if decision.fields[1]==selected.id then
            local state=applicationStates[decision.fields[2]] or decision.fields[2]
            f.detailSource:SetText(string.format(L["Decision: %s · %s"],single(state),source(decision.source))); break
        end end end
    elseif self.tab=="ledger" then
        if not selected then f.detailTitle:SetText(L["Alliance ledger"]) end
        add(L["Add entry"],function()
            local v=values(); local copper,err=ns.Features:ParseMoney(v[1]); if not copper then S:Message(err or L["Invalid amount."],true); return end
            S:Action(function() return ns.Features:Book(copper,v[2],v[3]) end,L["Entry recorded. No gold changed hands."])
        end,ns.Features:CanBook(guild))
        add(L["Copy CSV"],function() S:ShowCopy(L["Alliance ledger – CSV"],ns.Features:ExportCSV("LEDGER")) end)
    elseif self.tab=="map" then
        if selected then
            f.detailTitle:SetText(string.format(L["%s · %d online"],display(selected.zone),selected.count)); f.detailOwner:SetText(L["Recently reported zones"])
            f.detailSource:SetText(L["Exact positions and layers are unknown"])
            local names={}; for _,player in ipairs(selected.players) do names[#names+1]=single(player.name).." · "..single(player.guild) end
            f.detailText:SetText(table.concat(names,"\n")); f.detailChild:SetHeight(math.max(68,f.detailText:GetStringHeight()+8))
        end
        add(L["Open map"],function() if selected then S:Action(function() return ns.Activities:OpenMap(selected.zone) end,L["World map opened."]) end end,selected~=nil)
        add(L["Player list"],function() if selected then local out={}; for _,p in ipairs(selected.players) do out[#out+1]=string.format(L["%s · %s · Level %d"],p.name,p.guild,p.level) end S:ShowCopy(selected.zone,table.concat(out,"\n")) end end,selected~=nil)
    elseif self.tab=="games" then
        local state=ns.Activities:GameState(); local states={playing=L["Your turn (X)"],won=L["You win"],lost=L["Computer wins"],draw=L["Draw"]}
        f.detailTitle:SetText(L["Tic-tac-toe"]); f.detailOwner:SetText(L["Play against the computer · local · no stakes"])
        f.detailSource:SetText(state and states[state.status] or L["Start a new game"])
        f.detailText:SetText(state and string.format(L["Wins %d · Losses %d · Draws %d"],state.wins or 0,state.losses or 0,state.draws or 0) or L["Start a new game. You play X and the computer plays O."])
        for i,b in ipairs(f.gameCells) do
            b:Show(); b.label:SetText(state and state.board[i] or ""); b:SetEnabled(state~=nil and state.status=="playing" and state.board[i]=="")
            b.label:SetTextColor(unpack(state and state.board[i]=="O" and palette().muted or palette().accent))
        end
        add(L["New game"],function() S:Action(function() return ns.Activities:NewGame() end,L["Started a new local game."]) end)
        add(L["Copy game results"],function() S:ShowCopy(L["Tic-tac-toe – self-reported results"],ns.Features:ExportCSV("GAME")) end)
    elseif self.tab=="notice" then add(L["Post notice"],function() S:Action(function() return ns.Features:PostNotice(values()[1]) end,L["Notice saved. Sharing follows the settings shown."]) end)
    elseif self.tab=="events" then add(L["Create event"],function() local v=values(); S:Action(function() return ns.Features:AddEvent(v[1],v[2],v[3]) end,L["Event saved. Sharing follows the settings shown."]) end)
        add(L["Schedule raid (UTC)"],function() local v=values();S:Action(function() return ns.Features:AddRaidEvent(v[1],v[2],v[3],180) end,L["Raid scheduled in UTC for 180 minutes."]) end)
        if selected then
            local attendance=ns.Features:EventRoster(selected.id);local lines={}
            for _,r in ipairs(attendance.players) do lines[#lines+1]=r.owner.." · "..(attendanceStates[r.fields[2]] or r.fields[2]).." · "..r.fields[3]..(r.fields[4]~="" and " · "..r.fields[4] or "") end
            f.detailSource:SetText(string.format(L["RSVPs · %d going · %d declined · %d maybe"],attendance.yes,attendance.no,attendance.maybe))
            local _,base=ns.Features:FormatRecord(selected);f.detailText:SetText(display(base.."\n"..table.concat(lines,"\n")));f.detailChild:SetHeight(math.max(68,f.detailText:GetStringHeight()+8))
        end
        for _,entry in ipairs({{L["Attend"],"yes"},{L["Decline event"],"no"},{L["Maybe"],"maybe"}}) do local status=entry[2]
            add(entry[1],function() if selected then local v=values();S:Action(function() return ns.Features:RespondEvent(selected.id,status,v[4],v[5]) end,L["RSVP saved."]) end end,selected~=nil)
        end
        add(L["Invite attendee"],function() if selected then S:Action(function() return ns.Features:InviteEvent(selected.id,values()[6]) end,L["Group invite requested."]) end end,own(selected) and ns.Features:CanLeadGroup() or false)
        add(L["Copy RSVPs"],function() if selected then local out={};for _,r in ipairs(ns.Features:EventRoster(selected.id).players) do out[#out+1]=r.owner..";"..r.fields[2]..";"..r.fields[3]..";"..r.fields[4] end;S:ShowCopy(L["Event – reported RSVPs"],table.concat(out,"\n")) end end,selected~=nil)
    elseif self.tab=="groups" then
        for _,entry in ipairs({{L["Looking for group"],"looking"},{L["Looking for more"],"need"}}) do local mode=entry[2]
            add(entry[1],function() local v=values();S:Action(function() return ns.Features:PostGroup(mode,v[1],v[2],v[3],v[4],v[5]) end,L["Group listing saved."]) end)
        end
        add(L["Send request"],function() if selected then local v=values();S:Action(function() return ns.Features:RequestGroup(selected.id,v[2],v[5]) end,L["Request saved with the sharing settings shown. No one was invited."]) end end,selected~=nil and not own(selected))
        add(L["My requests"],function() S:ShowTab("requests") end)
        add(L["Close listing"],function() if selected then S:Action(function() return ns.Features:Delete(selected.id) end,L["Group listing closed."]) end end,own(selected) or false)
    elseif self.tab=="requests" then
        local group=selected and ns.Features:Find(selected.fields[1]);local mayRespond=selected~=nil and own(group) or false
        add(L["Confirm"],function() if selected then S:Action(function() return ns.Features:RespondGroup(selected.id,true,values()[1]) end,L["Request confirmed. Send the invite separately."]) end end,mayRespond)
        add(L["Decline"],function() if selected then S:Action(function() return ns.Features:RespondGroup(selected.id,false,values()[1]) end,L["Request declined."]) end end,mayRespond)
        add(L["Withdraw"],function() if selected then S:Action(function() return ns.Features:WithdrawGroup(selected.id) end,L["Request withdrawn."]) end end,own(selected) or false)
        local me=ns.Features:Self();local mayInvite=selected and group and ns.Features:RequestState(selected.id)=="accepted" and ((group.fields[1]=="need" and own(group)) or (group.fields[1]=="looking" and selected.owner==me))
        add(L["Invite to group"],function() if selected then S:Action(function() return ns.Features:InviteGroup(selected.id) end,L["WoW group invite requested."]) end end,mayInvite and ns.Features:CanLeadGroup() or false)
    elseif self.tab=="polls" then
        local result=selected and ns.Features:PollResults(selected.id)
        if selected then
            local lines={}
            for i,option in ipairs(result.options) do lines[#lines+1]=string.format(L["%d. %s · Votes %d"],i,option.label,option.count) end
            f.detailSource:SetText(string.format(L["Character votes reported: %d · %s"],result.total,result.closed and L["closed"] or L["open"]));f.detailText:SetText(display(table.concat(lines,"\n")));f.detailChild:SetHeight(math.max(68,f.detailText:GetStringHeight()+8))
        end
        add(L["Create poll"],function() local v=values();local options={};for option in (v[2]..";"):gmatch("(.-);") do options[#options+1]=ns.Trim(option) end;S:Action(function() return ns.Features:CreatePoll(v[1],options,v[3]) end,L["Poll created."]) end)
        add(L["Vote"],function() if selected then S:Action(function() return ns.Features:CastVote(selected.id,values()[4]) end,L["Vote saved."]) end end,selected~=nil and not result.closed)
        add(L["Copy results"],function() if selected then local result=ns.Features:PollResults(selected.id);local out={selected.fields[1],string.format(L["Votes reported: %d"],result.total)};for _,option in ipairs(result.options) do out[#out+1]=option.label..": "..option.count end;S:ShowCopy(L["Poll"],table.concat(out,"\n")) end end,selected~=nil)
        add(L["Delete poll"],function() if selected then S:Action(function() return ns.Features:Delete(selected.id) end,L["Poll deleted."]) end end,own(selected) or false)
    elseif self.tab=="craft" then add(L["Post offer"],function() local v=values(); S:Action(function() return ns.Features:OfferCraft(v[1],v[2]) end,L["Crafting listing saved. Sharing follows the settings shown."]) end)
        add(L["Recipes & scan"],function() if ns.AllianceUI then ns.AllianceUI:Toggle("craft") end end)
    end
    local editable=self.tab=="office" or self.tab=="notice" or self.tab=="events" or self.tab=="craft"
    if editable then
        add(L["Save changes"],function()
            if not selected then return end local fields={}; local v=values(); for i=1,#definitions[S.tab].fields do fields[i]=v[i] end
            S:Action(function()
                if S.tab=="events" then return ns.Features:UpdateEvent(selected.id,v[1],v[2],v[3]) end
                return ns.Features:Update(selected.id,fields)
            end,L["Entry updated."])
        end,own(selected) or false)
        add(L["Delete my entry"],function() if selected then S:Action(function() return ns.Features:Delete(selected.id) end,L["Your entry was deleted."]) end end,own(selected) or false)
    end
    if selected and selected.kind and #actions<6 and self.tab~="games" then
        add(L["Copy details"],function()
            local title,detail=ns.Features:FormatRecord(selected)
            S:ShowCopy(title,tostring(detail).."\n\n"..string.format(L["By %s · %s"],selected.owner,selected.guild).."\n"..string.format(L["Source: %s"],source(selected.source)))
        end)
    end
    self:SetActions(actions); f.hint:SetTextColor(unpack(palette().muted))
end
-- A list row needs only the title. Computing discarded poll or group details
-- here would scan the same votes or requests once for each visible row.
local function rowTitle(item)
    if item.kind=="POLL" then return item.fields[1] end
    if item.kind=="GROUP" then
        return string.format(item.fields[1]=="looking" and L["Looking for: %s"] or L["We need: %s"],item.fields[2])
    end
    return ns.Features:FormatRecord(item)
end
function S:Refresh()
    if not self.window or not self.window:IsShown() or self.refreshing or self.changingTab then return end
    if self.network~=ns.db.network then
        local previous=self.network
        self.network=ns.db.network
        if previous then
            self.items,self.selected,self.applicationFilter={}, {}, nil
            return self:ShowTab(self.tab)
        end
    end
    self.refreshing=true
    local theme,scale=palette(),self.window:GetEffectiveScale()
    if self.appliedTheme~=theme or self.appliedScale~=scale then
        self.appliedTheme,self.appliedScale=theme,scale
        for _,font in ipairs(self.fonts or {}) do font.object:SetFont(theme.font,font.size,""); font.object:SetTextColor(unpack(theme.text)) end
        for _,frame in ipairs(self.surfaces or {}) do style(frame) end
        self.window.search:SetFont(theme.font,12,"")
        for _,control in ipairs(self.controls) do control.edit:SetFont(theme.font,12,"") end
        self.window.scroll:GetThumbTexture():SetVertexColor(unpack(theme.accent))
    end
    self.window.title:SetText(single(ns.db.label).." · "..L["Alliance hub"]); self.window.title:SetTextColor(unpack(palette().accent))
    local status=ns.Services and ns.Services.Status and ns.Services:Status() or L["Starting sync"]
    self.window.status:SetText(single(status)); self.window.status:SetTextColor(unpack(palette().muted))
    for id,b in pairs(self.window.tabs) do b.label:SetTextColor(unpack(id==self.tab and palette().accent or palette().text)) end
    if ns.Access then
        for id,b in pairs(self.window.tabs) do b:SetEnabled(self:AllowedTab(id)) end
        if self.copy and self.copy:IsShown() and (not ns.Access:Active() or not ns.Access:Can(self.copyCategory)
            or (self.copyRecord and self.copyRecord.kind and not ns.Features:Visible(self.copyRecord))) then
            self.copy.edit:SetText("");self.copy:Hide()
        end
    end
    self.items=self:GetItems() or {}
    if self.selected[self.tab]==nil and self.items[1] then self.selected[self.tab]=self.items[1].id or self.items[1].zone end
    self.maxOffset=math.max(0,#self.items-11); self.offset=math.max(0,math.min(self.offset,self.maxOffset)); local f=self.window
    f.scroll:SetMinMaxValues(0,self.maxOffset); f.scroll:SetValue(self.offset); f.scroll:SetShown(self.maxOffset>0)
    f.listTitle:SetText(self.tab=="rooms" and L["CHAT ROOMS"] or self.tab=="map" and L["ZONES · REPORTED PLAYERS"] or self.tab=="games" and L["SELF-REPORTED GAME HISTORY"] or byID[self.tab].label:upper())
    if self.tab=="ledger" then local _,guild=ns.Features:Self(); local balance=ns.Features:LedgerBalance(guild)
        f.listTitle:SetText(string.format(L["RECORDED ENTRIES · %s: %s"],single(guild or L["no guild"]),single(ns.Features:FormatMoney(balance or 0)))) end
    for i,row in ipairs(f.rows) do
        local item=self.items[i+self.offset]; row.item=item; row:SetShown(item~=nil)
        if item then
            local key=item.id or item.zone; row.background:SetColorTexture(1,1,1,self.selected[self.tab]==key and .10 or i%2==0 and .035 or 0)
            if self.tab=="rooms" then row.title:SetText(display(item.label)); row.meta:SetText(display(item.description))
            elseif self.tab=="map" then row.title:SetText(display(item.zone)); row.meta:SetText(string.format(L["Players reported in this zone: %d"],item.count))
            else row.title:SetText(display(rowTitle(item))); row.meta:SetText(single(item.owner).." · "..single(item.guild).." · "..source(item.source)) end
            row.meta:SetTextColor(unpack(palette().muted))
        end
    end
    f.empty:SetShown(#self.items==0)
    f.count:SetText(#self.items==0 and L["No entries"] or string.format(L["%d–%d of %d · Scroll with the mouse wheel"],self.offset+1,math.min(#self.items,self.offset+11),#self.items))
    f.count:SetTextColor(unpack(palette().muted)); f.searchHint:SetShown((f.search:GetText() or "")==""); f.searchHint:SetTextColor(unpack(palette().muted))
    self:RefreshDetails(); self.refreshing=false
end
function S:Create()
    if self.window or not ns.db or not ns.Features or not ns.Activities then return end
    local f=CreateFrame("Frame","GuildLoomSuiteWindow",UIParent,"BackdropTemplate")
    self.window=f; self.surfaces={f}; self.fonts={}; style(f)
    f:SetSize(900,720); f:SetPoint("CENTER"); f:SetFrameStrata("HIGH"); makeMovable(f); screenFit(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomSuiteWindow" end
    f.title=label(f,22,18,-18,805); f.status=label(f,11,20,-49,700)
    button(f,"×",26,856,-15,function() f:Hide(); if S.copy then S.copy:Hide() end end)
    f.tabs={}; for i,tab in ipairs(tabs) do local id=tab.id; f.tabs[id]=button(f,tab.label,139,18+((i-1)%6)*143,-78-math.floor((i-1)/6)*31,function() S:ShowTab(id) end) end
    f.left=surface("Frame",f); f.left:SetPoint("TOPLEFT",18,-146); f.left:SetSize(548,520)
    f.right=surface("Frame",f); f.right:SetPoint("TOPLEFT",580,-146); f.right:SetSize(302,520)
    local searchBG=surface("Frame",f.left); searchBG:SetPoint("TOPLEFT",14,-14); searchBG:SetSize(520,28)
    f.search=CreateFrame("EditBox",nil,searchBG); f.search:SetPoint("TOPLEFT",8,-5); f.search:SetPoint("BOTTOMRIGHT",-8,5)
    f.search:SetAutoFocus(false); f.search:SetMaxLetters(100); f.search:SetFont(palette().font,12,"")
    f.search:SetScript("OnTextChanged",function() S.offset=0; S:Refresh() end); f.search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    f.searchHint=label(searchBG,12,8,-7,490); f.searchHint:SetText(L["Search entries…"]); f.listTitle=label(f.left,11,14,-58,510)
    f.rows={}; for i=1,11 do
        local row=CreateFrame("Button",nil,f.left); row:SetPoint("TOPLEFT",14,-81-(i-1)*34); row:SetSize(505,34)
        row.background=row:CreateTexture(nil,"BACKGROUND"); row.background:SetAllPoints(); row.title=label(row,13,5,-3,493); row.meta=label(row,10,5,-20,493)
        row:SetScript("OnClick",function(self)
            if not self.item then return end; S.selected[S.tab]=self.item.id or self.item.zone
            if self.item.kind then S:LoadFields(self.item) end; S:Message(""); S:Refresh()
        end); f.rows[i]=row
    end
    f.scroll=CreateFrame("Slider",nil,f.left); f.scroll:SetPoint("TOPLEFT",526,-81); f.scroll:SetSize(8,374)
    f.scroll:SetOrientation("VERTICAL"); f.scroll:SetMinMaxValues(0,0); f.scroll:SetValueStep(1)
    if f.scroll.SetObeyStepOnDrag then f.scroll:SetObeyStepOnDrag(true) end
    f.scroll:SetThumbTexture("Interface\\Buttons\\WHITE8X8"); f.scroll:GetThumbTexture():SetSize(7,28)
    f.scroll:SetScript("OnValueChanged",function(_,value) if not S.refreshing then S.offset=math.floor(value+.5); S:Refresh() end end)
    f.left:EnableMouseWheel(true); f.left:SetScript("OnMouseWheel",function(_,delta) S.offset=math.max(0,math.min(S.maxOffset or 0,S.offset-delta*3)); S:Refresh() end)
    f.empty=label(f.left,12,20,-106,490,true); f.empty:SetText(L["No matching entries. Use the form on the right to create an entry."])
    f.count=label(f.left,11,14,-502,515); f.detailTitle=label(f.right,15,14,-15,274)
    f.detailOwner=label(f.right,10,14,-38,274); f.detailSource=label(f.right,10,14,-54,274)
    f.detailScroll=CreateFrame("ScrollFrame",nil,f.right); f.detailScroll:SetPoint("TOPLEFT",14,-75); f.detailScroll:SetSize(274,68)
    f.detailChild=CreateFrame("Frame",nil,f.detailScroll); f.detailChild:SetSize(270,68); f.detailScroll:SetScrollChild(f.detailChild)
    f.detailText=label(f.detailChild,11,0,0,267,true)
    f.detailScroll:EnableMouseWheel(true); f.detailScroll:SetScript("OnMouseWheel",function(self,delta) self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*20))) end)
    f.sharing=label(f.right,11,14,-147,274,true);f.sharing:SetHeight(36)
    f.formScroll=CreateFrame("ScrollFrame",nil,f.right,"UIPanelScrollFrameTemplate");f.formScroll:SetPoint("TOPLEFT",14,-190);f.formScroll:SetSize(258,136)
    f.formChild=CreateFrame("Frame",nil,f.formScroll);f.formChild:SetSize(254,252);f.formScroll:SetScrollChild(f.formChild)
    self.controls={}; for i=1,6 do self.controls[i]=field(f.formChild,i) end
    f.actions={}; for i=1,12 do local b=button(f.right,"",134,14,-336,function(self) if self.callback then self.callback() end end); b:Hide(); f.actions[i]=b end
    f.hint=label(f.right,10,14,-456,274,true); f.hint:SetHeight(25)
    f.gameCells={}; for i=1,9 do local cell=i
        local b=button(f.right,"",82,22+((i-1)%3)*88,-170-math.floor((i-1)/3)*88,function() S:Action(function() return ns.Activities:Play(cell) end,"") end)
        b:SetHeight(82); b.label:ClearAllPoints(); b.label:SetPoint("CENTER"); self.fonts[#self.fonts].size=28; b.label:SetFont(palette().font,28,""); b:Hide(); f.gameCells[i]=b
    end
    f.message=label(f,12,20,-681,860,true); f.message:SetHeight(30)
    button(f,L["Sharing"],90,740,-42,function() if ns.AllianceUI then ns.AllianceUI:Toggle("privacy") end end)
    f:RegisterEvent("UI_SCALE_CHANGED"); f:RegisterEvent("DISPLAY_SIZE_CHANGED"); f:SetScript("OnEvent",function() screenFit(f); S:Refresh() end)
    local elapsed=0
    f:SetScript("OnUpdate",function(_,dt)
        if ns.Access or S.tab=="groups" or S.tab=="requests" or S.tab=="polls" or S.tab=="events" then
            elapsed=elapsed+dt;if elapsed>=1 then elapsed=0;S:Refresh() end
        end
    end)
    f:SetScript("OnShow",function() screenFit(f); S:Refresh() end)
    f:SetScript("OnHide",function() if S.copy then S.copy:Hide() end end)
    f:Hide(); self:ShowTab(self.tab)
end
function S:Toggle(tab)
    self:Create(); if not self.window then return end
    if not tab and not self.window:IsShown() and not self:AllowedTab() and self:AllowedTab("groups") then tab="groups" end
    if tab and byID[tab] then self:ShowTab(tab); self.window:Show() else self.window:SetShown(not self.window:IsShown()) end
end
