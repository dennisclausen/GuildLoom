local _,ns=...
local L=ns.L
local C={
    title=L["Loot"],
    description=L["Track raid loot and show wishlists and previous awards in RCLootCouncil."],
}
local LIMIT=300
local HISTORY_EVENT="RCMLLootHistorySend"
local function plain(v) return not (issecretvalue and issecretvalue(v)) end
local function text(v,n)
    if plain(v) and type(v)=="string" and #v<=n and not v:find("[|%c]") then return ns.Trim(v) end
end
local function character(value)
    local name=text(value,96)
    return name and ns:CanonicalName(name)
end
local function native()
    local rc=_G.RCLootCouncil
    if not plain(rc) or type(rc)~="table" or type(rc.GetActiveModule)~="function" then return end
    if rc.IsEnabled then
        local ok,enabled=pcall(rc.IsEnabled,rc)
        if not ok or not plain(enabled) or not enabled then return end
    end
    return rc
end
local function current(self)
    return self.enabled and ns.Access:Active() and self.network==ns.db.network and self.player==ns.Access.name
end
local function permitted(self,action)
    return current(self) and ns.Loot:Can(action)
end
local function canVote(rc)
    -- Same visibility conditions as /rc open. A GuildLoom office alone
    -- never grants a view into RCLootCouncil's voting sessions.
    return (plain(rc.isCouncil) and rc.isCouncil) or (plain(rc.mldb) and type(rc.mldb)=="table"
        and plain(rc.mldb.observe) and rc.mldb.observe) or (plain(rc.nnp) and rc.nnp)
end
function C:Available()
    return native()~=nil
end
function C:Open()
    return ns.LootUI:Open("history")
end
local commands={settings="config",council="council",history="history",voting="open"}
function C:OpenNative(page)
    local rc=native()
    if not rc then return nil,L["Enable RCLootCouncil for WoW Forever first."] end
    if not current(self) or not commands[page] or
        (page=="council" and not permitted(self,page)) or
        (page=="voting" and (not permitted(self,page) or not canVote(rc))) then
        return nil,L["You cannot open this RCLootCouncil page right now."]
    end
    if InCombatLockdown and InCombatLockdown() then return nil,L["Open RCLootCouncil after combat."] end
    -- Let the native command handler enforce its own access checks.
    if not pcall(rc.ChatCommand,rc,commands[page]) then
        return nil,L["This version of RCLootCouncil could not open that page."]
    end
    return true
end
local function item(value)
    if not plain(value) then return end
    local id,link
    if type(value)=="number" then id=value
    elseif type(value)=="string" and #value<=1024 and not value:find("%c") then
        local body=value:match("^|c%x%x%x%x%x%x%x%x(.-)|r$") or value:match("^|cnIQ%d+:(.-)|r$") or value
        local token=body:match("^|H(item:[^|]+)|h%[[^|]+%]|h$")
        if token then link=value else token=value end
        id=tonumber(token:match("^item:(%d+):[^|]*$") or token:match("^item:(%d+)$") or token:match("^(%d+)$"))
    end
    if id and id>0 and id<100000000 and id==math.floor(id) then return id,link or ("item:"..id) end
end

-- Append through RCLC's ColumnAPI. Inserting in the middle would shift
-- existing native cells if the plugin is enabled during a live raid.
local function lookup(self,kind,row)
    if not row or not permitted(self,"voting") or not self.rc or not canVote(self.rc) then return "" end
    local name=character(row.name)
    if not name then return "" end
    local session=self.vote:GetCurrentSession()
    local loot=self.rc:GetLootTable()
    local award=loot and loot[session]
    if not award then return "" end
    local id=item(award.link or award.itemID)
    if not id then return "" end
    local value
    if kind=="priority" then value=ns.BiS:Priority(name,id)
    else value=ns.Loot:Previous(name,id) end
    if not plain(value) then return "" end
    return text(tostring(value or ""),96) or ""
end
local function column(kind,title,width)
    local key="GuildLoom_"..kind
    local function cell(data,realrow,index,show)
        local row=data and data[realrow]
        if not plain(row) or not row then return "" end
        local value=show and lookup(C,kind,row) or ""
        local slot=row.cols and row.cols[index]
        if slot and slot.colName==key then slot.value=value end
        return value
    end
    local function draw(_,frame,data,_,_,realrow,index,show)
        local ok,value=pcall(cell,data,realrow,index,show)
        if frame and frame.text then frame.text:SetText(ok and value or "") end
    end
    return {colName=key,name=title,width=width,align="CENTER",DoCellUpdate=draw}
end
local columns={column("priority",L["Wishlist"],97),column("previous",L["Previous loot"],107)}
local function updateColumn(vote,spec,add)
    local found=vote:GetColumn(spec.colName)
    if add then
        if not found and vote:GetColumn("name") then vote:AddColumn(spec) end
    elseif found and found.DoCellUpdate==spec.DoCellUpdate then
        vote:RemoveColumn(spec.colName)
    end
end
local function clearColumns(self)
    local vote=self.vote
    self.vote=nil
    if not vote then return end
    for i=#columns,1,-1 do pcall(updateColumn,vote,columns[i],false) end
end
-- Use the native skin interface only on request. Do not write into the
-- user's saved RCLC profile or undo a skin chosen from its own options.
local function restore(self)
    local rc=self.rc
    if rc and self.skin and rc.activeSkin==self.skin then
        rc.activeSkin=self.originalSkin
        pcall(rc.UpdateFrames,rc)
    end
    self.skin,self.originalSkin=nil,nil
end
function C:Styled()
    return self.rc and self.skin and self.rc.activeSkin==self.skin or false
end
function C:ToggleStyle()
    if not current(self) or not self.rc or not self.rc.UpdateFrames or type(self.rc.activeSkin)~="table" then
        return nil,L["This RCLootCouncil version cannot change colors."]
    end
    if InCombatLockdown and InCombatLockdown() then return nil,L["Open RCLootCouncil after combat."] end
    if self:Styled() then restore(self);return true,L["Original RCLootCouncil colors restored."] end
    local p=ns.UI.Widgets.theme()
    local skin=ns.Copy(self.rc.activeSkin)
    skin.bgColor,skin.borderColor=ns.Copy(p.bg),ns.Copy(p.accent)
    skin.background="ChatFrameBackground"
    skin.border="Blizzard Tooltip"
    skin.edgeSize=ns.db.style=="classic" and 14 or 8
    if skin.scrollTable then
        skin.scrollTable.background=skin.background
        skin.scrollTable.bgColor,skin.scrollTable.borderColor=ns.Copy(p.bg),ns.Copy(p.border)
    end
    self.skin,self.originalSkin=skin,self.rc.activeSkin
    self.rc.activeSkin=skin
    if not pcall(self.rc.UpdateFrames,self.rc) then
        restore(self)
        return nil,L["This RCLootCouncil version cannot change colors."]
    end
    return true,L["GuildLoom colors applied for this session."]
end
local function detach(self)
    restore(self)
    if self.listener then
        pcall(self.listener.UnregisterMessage,self,HISTORY_EVENT)
        self.listener=nil
    end
    self.rc=nil
    clearColumns(self)
end

local function listedGuild()
    local guild=GetGuildInfo and GetGuildInfo("player")
    return plain(guild) and ns:GuildName(guild)
end
-- RCLC's history is shared by the faction/realm. Limit imports to known
-- people in this network, including offline members of the local guild.
local function roster(self)
    local names={[self.player:lower()]=true}
    if listedGuild() and GetNumGuildMembers and GetGuildRosterInfo then
        local count=GetNumGuildMembers()
        if plain(count) and type(count)=="number" then
            for i=1,math.min(1000,count) do
                local name=character(GetGuildRosterInfo(i))
                if name then names[name:lower()]=true end
            end
        end
    end
    for _,snap in pairs(ns.Model.snapshots) do
        if ns:GuildName(snap.guild) then
            for key in pairs(snap.byName) do names[key]=true end
        end
    end
    return names
end
local function recipient(self,name,names)
    local account=ns.Access.account
    local key=name:lower()
    local known=account.known[key]
    if account.blocked[key] or (known and account.blocked[known.main:lower()]) then return false end
    if (known and known.role~="guest") or name==self.player then return true end
    if names then return names[key] end
    -- Live awards may include invited raiders from outside the guilds.
    if IsInRaid and IsInRaid() and GetRaidRosterInfo then
        for i=1,math.min(40,GetNumGroupMembers()) do
            local who=character(GetRaidRosterInfo(i))
            if who and who:lower()==key then return true end
        end
    end
    return roster(self)[key]
end
local function normalize(name,row,now)
    if not plain(row) or type(row)~="table" then return end
    local id=text(row.id,30)
    if not id or not id:match("^%d+%-%d+$") then return end
    local stamp=tonumber(id:match("^%d+"))
    if not stamp or stamp<1 or stamp>now+300 then return end
    local itemID,link=item(row.lootWon)
    if not itemID then return end
    local response=text(row.response,96) or ""
    local responseID=row.responseID
    if not plain(responseID) then responseID=nil
    elseif type(responseID)=="number" then
        if responseID~=math.floor(responseID) or math.abs(responseID)>100000 then responseID=nil end
    else responseID=text(responseID,48) end
    local isAwardReason=plain(row.isAwardReason) and row.isAwardReason==true
    local compact=response:lower():gsub("[%s%-]","")
    -- Response buttons are configurable. The second button is the default
    -- off-spec choice, but an actual response label takes precedence.
    local offspec=compact=="os" or compact:find("offspec",1,true)~=nil or compact:find("nebenspezialisierung",1,true)~=nil
        or (response=="" and not isAwardReason and responseID==2)
    local class=text(row.class,24)
    if class and not class:match("^[A-Z_]+$") then class=nil end
    -- No notes, voter data, gear or references to the foreign database.
    -- RCLC's owner is the previous item holder, not the master looter.
    return {id=id,time=stamp,name=name,itemID=itemID,item=link,response=response,
        responseID=responseID,isAwardReason=isAwardReason,class=class,offspec=offspec,
        boss=text(row.boss,120),instance=text(row.instance,120)}
end
local function newest(a,b)
    if a.time~=b.time then return a.time>b.time end
    return a.id>b.id
end
local function trim(rows,seen)
    table.sort(rows,newest)
    for i=#rows,LIMIT+1,-1 do
        seen[rows[i].id]=nil
        rows[i]=nil
    end
end
local function read(self,rc,counts)
    local history=rc:GetHistoryDB()
    if not plain(history) or type(history)~="table" then return end
    local names,now=roster(self),GetServerTime()
    local first,last=ns.Loot:EventWindow()
    -- Both the copied rows and the ID index stay bounded even if the native
    -- database contains years of loot across different guilds.
    local rows,seen={},{}
    for player,list in pairs(history) do
        local name=character(player)
        if name and recipient(self,name,names) and plain(list) and type(list)=="table" then
            for _,raw in pairs(list) do
                local row=normalize(name,raw,now)
                if row and (not first or (row.time>=first and row.time<=last)) then
                    local key=row.id
                    if seen[key] then counts.duplicates=counts.duplicates+1
                    else
                        seen[key]=true
                        rows[#rows+1]=row
                        if #rows==LIMIT*2 then trim(rows,seen) end
                    end
                else counts.skipped=counts.skipped+1 end
            end
        end
    end
    trim(rows,seen)
    return rows
end
function C:ImportHistory()
    local rc=native()
    if not rc then return nil,L["Enable RCLootCouncil for WoW Forever first."] end
    if not permitted(self,"import") then return nil,L["You cannot import loot history."] end
    if InCombatLockdown and InCombatLockdown() then return nil,L["Import loot history after combat."] end
    local counts={imported=0,duplicates=0,skipped=0}
    local ok,rows=pcall(read,self,rc,counts)
    if not ok or not rows then return nil,L["RCLootCouncil history is unavailable."] end
    for i=#rows,1,-1 do
        local added,reason=ns.Loot:Record(rows[i],"import")
        if added then counts.imported=counts.imported+1
        elseif reason=="duplicate" then counts.duplicates=counts.duplicates+1
        else counts.skipped=counts.skipped+1 end
    end
    if counts.imported>0 then ns.Loot:Changed() end
    return true,string.format(L["Latest 300 network awards · %d imported, %d duplicates, %d skipped."],
        counts.imported,counts.duplicates,counts.skipped),counts
end
local function award(self,row,winner)
    local rc=self.rc
    if not rc or rc~=native() or not permitted(self,"award") or rc.testMode or rc.nnp
        or not rc.isMasterLooter or not listedGuild() or ns:PlayerName()~=self.player then return end
    local name=character(winner)
    if not name or not recipient(self,name) then return end
    local entry=normalize(name,row,GetServerTime())
    if entry then
        entry.issuer=self.player
        ns.Loot:Record(entry,"award")
    end
end
-- The ML emits this event after assigning the history ID. Listening to the
-- earlier RCMLAwardSuccess too would duplicate awards and ignore opt-outs.
function C:OnLootHistory(_,row,winner)
    pcall(award,self,row,winner)
end
function C:Refresh()
    if not current(self) then detach(self);return end
    local rc=native()
    if rc~=self.rc then detach(self) end
    if not rc then return end
    self.rc=rc
    -- AceEvent's mixin functions accept a separate receiver. Never register
    -- under RCLC's identity or replace its own handlers.
    if not self.listener and rc.RegisterMessage and rc.UnregisterMessage then
        if pcall(rc.RegisterMessage,self,HISTORY_EVENT,"OnLootHistory") then self.listener=rc end
    end
    local ok,vote=pcall(rc.GetActiveModule,rc,"votingframe")
    if not ok or not plain(vote) or type(vote)~="table" or not vote.GetColumn or not vote.AddColumn
        or not vote.RemoveColumn then clearColumns(self);return end
    if self.vote~=vote then clearColumns(self) end
    self.vote=vote
    for _,spec in ipairs(columns) do
        pcall(updateColumn,vote,spec,spec.colName~="GuildLoom_priority" or ns.BiS.enabled~=false)
    end
    return true
end
function C:OnPluginsReady()
    self:Refresh()
end
function C:OnPluginChanged(id)
    if id=="bis" or id=="loot" then self:Refresh() end
end
function C:OnAddonLoaded(name)
    if name~="RCLootCouncil" or not self.enabled then return end
    -- RCLC's AceAddon initialization may run after our ADDON_LOADED handler.
    if C_Timer and C_Timer.After then
        C_Timer.After(0,function() if self.enabled then self:Refresh() end end)
    else self:Refresh() end
end
function C:Enable()
    self.network,self.player=ns.db.network,ns.Access.name
    ns.Loot:Changed()
    return true
end
function C:Disable()
    detach(self)
    self.network,self.player=nil,nil
end
ns.LootCouncil=ns.Plugins:Register("loot",C)
