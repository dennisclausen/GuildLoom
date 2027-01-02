local ADDON, ns = ...
local L = ns.L
local A = { points={}, recipes={}, recipeQualities={}, serial=0 }
ns.Network = A
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function goodText(x,max)
    return plain(x) and type(x)=="string" and #x>0 and #x<=max and not x:find("[%c|]")
end
local function integer(x,lo,hi) return type(x)=="number" and x>=lo and x<=hi and x==math.floor(x) end
local function now() return GetTime and GetTime() or 0 end
local function epoch() return GetServerTime and GetServerTime() or 0 end
local function same(a,b) return type(a)=="string" and type(b)=="string" and a:lower()==b:lower() end

local function windowCount()
    local limit=Constants and Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatWindows
    return math.min(50,limit or NUM_CHAT_WINDOWS or 10)
end
local function window(id)
    local f=_G["ChatFrame"..id]
    if not f or not f.AddChannel or f.isTemporary or f==COMBATLOG then return end
    if f~=DEFAULT_CHAT_FRAME and IsBuiltinChatWindow and IsBuiltinChatWindow(f) then return end
    local get=GetChatWindowInfo or FCF_GetChatWindowInfo
    if not get then return f end
    local title,_,_,_,_,_,shown,_,docked=get(id)
    if not plain(shown) or not plain(docked) or shown==false and not docked then return end
    if goodText(title,128) then return f,title end
end
-- WoW can assign a different slot on another character or rebuild. Never
-- route to an unrelated tab just because it took the previous slot.
local function resolve(id,title)
    if not id or id==0 then return end
    local f,name=window(id)
    if not title or title=="" then return f,id end
    if same(name,title) then return f,id end
    local match,index
    for i=1,windowCount() do
        local other,otherName=window(i)
        if same(otherName,title) then
            if match then return end
            match,index=other,i
        end
    end
    return match,index
end
function A:ChatTabs()
    local tabs={{id=0,name=L["Default window"],title=""}}
    for id=1,windowCount() do
        local _,title=window(id)
        if title then tabs[#tabs+1]={id=id,name=id.." · "..title,title=title} end
    end
    return tabs
end
function A:ChatFrame(config)
    local c=config or ns.db
    local f,id=resolve(c.chatTab,c.chatTabName)
    if f then return f,id end
    return DEFAULT_CHAT_FRAME,0
end
function A:SelectTab(id,title)
    local c=ns.Copy(ns.db)
    c.chatTab,c.chatTabName=id,title or ""
    for slot,name in pairs(c.chatCopies) do
        if same(name,title) then c.chatCopies[slot]=nil end
    end
    local ok,err=ns:ApplyConfig(c)
    if not ok then return nil,err end
    self:AttachChat()
    return true,L["Chat tab saved. Click again to select the next tab."]
end
function A:UsePrivateChat()
    if not ns.Access:Active() then return nil,L["No active network access."] end
    local frame,id=ns.PrivateChat:Prepare()
    if not frame then return nil,id end
    local ok,err=self:SelectTab(id,"Privat")
    if not ok then return nil,err end
    self:WatchChatTabs()
    return true,L["GuildLoom messages now appear in Privat."]
end

-- Native checkboxes call SetChannelEnabled. Automatic joins and rebuilds
-- use AddChannel directly, so they must never overwrite a user's choice.
local watched=setmetatable({},{__mode="k"})
local function channelToggled(frame,channel,enabled)
    if not plain(channel) or not plain(enabled) or not ns.db or not same(channel,ns.db.channel)
        or not ns.Access:Active() or A.attaching or not frame.GetID then return end
    local id=frame:GetID()
    if not integer(id,1,windowCount()) then return end
    local current,title=window(id)
    if current~=frame or not title then return end
    local copies=ns.db.chatCopies
    for slot,name in pairs(copies) do
        if same(name,title) then copies[slot]=nil end
    end
    local target=A:ChatFrame()
    if enabled and frame~=target then
        copies[id]=title
    elseif not enabled and frame==target then
        for slot,name in pairs(copies) do
            local other,resolved=resolve(slot,name)
            if other and other~=frame then A:SelectTab(resolved,name);return end
        end
        if frame~=DEFAULT_CHAT_FRAME then A:SelectTab(0,"") end
    end
end
function A:WatchChatTabs()
    if not hooksecurefunc then return end
    for id=1,windowCount() do
        local frame=_G["ChatFrame"..id]
        if frame and frame.SetChannelEnabled and not watched[frame] then
            watched[frame]=pcall(hooksecurefunc,frame,"SetChannelEnabled",channelToggled)
        end
    end
end
-- AddChannel appends to the native frame's list. A channel can already be
-- present after a join, or disappear when WoW rebuilds the same chat tab.
local function subscribed(frame,channel)
    if type(frame.channelList)=="table" then
        for _,value in pairs(frame.channelList) do
            if plain(value) and same(value,channel) then return true end
        end
    elseif frame.ContainsChannel then
        local ok,found=pcall(frame.ContainsChannel,frame,channel)
        if ok and plain(found) then return found end
    end
    return false
end
function A:AttachChat()
    if not ns.Access:Active() then return end
    local frame=self:ChatFrame()
    if not frame or not frame.AddChannel or self.attaching then return end
    local channels={}
    local main=ns.ChatGuard:Ready("all")
    if main then channels[1]=ns.db.channel end
    for _,id in ipairs({"group","trade"}) do
        if ns.ChatGuard:Ready(id) then channels[#channels+1]=ns.ChatGuard:Channel(id) end
    end
    if not channels[1] then return end
    self.attaching=true
    local keep={}
    local function attach(target,channel)
        -- A tab configured for guild or party alone may not yet listen
        -- for channel events, even when its channel list is populated.
        if target~=DEFAULT_CHAT_FRAME and target.ContainsMessageGroup and target.AddMessageGroup then
            local ok,enabled=pcall(target.ContainsMessageGroup,target,"CHANNEL")
            if not ok or not plain(enabled) then return false end
            if not enabled then
                if not pcall(target.AddMessageGroup,target,"CHANNEL") then return false end
                ok,enabled=pcall(target.ContainsMessageGroup,target,"CHANNEL")
                if not ok or not plain(enabled) or not enabled then return false end
            end
        end
        if subscribed(target,channel) then return true end
        local ok=pcall(target.AddChannel,target,channel)
        return ok and (not (target.channelList or target.ContainsChannel) or subscribed(target,channel))
    end
    for slot,title in pairs(ns.db.chatCopies or {}) do
        local copy=resolve(slot,title)
        if main and copy and copy~=frame then
            keep[copy]=true
            attach(copy,ns.db.channel)
        end
    end
    local prior=self.lastFrame
    local function detach(old,channel)
        if old and old~=frame and old.RemoveChannel and not (keep[old] and channel==ns.db.channel) then
            if old==prior or subscribed(old,channel) then pcall(old.RemoveChannel,old,channel) end
        end
    end
    for _,channel in ipairs(channels) do
        -- A late join can auto-subscribe General. Wait until the selected
        -- frame actually holds the room before removing that fallback.
        if attach(frame,channel) then
            if channel==ns.db.channel or not main then self.lastFrame=frame end
            detach(prior,channel)
            if prior~=DEFAULT_CHAT_FRAME then detach(DEFAULT_CHAT_FRAME,channel) end
        end
    end
    self.attaching=nil
end
function A:SwitchTab(old)
    local prior=self.lastFrame or self:ChatFrame(old)
    if old.channel==ns.db.channel then
        self.lastFrame=prior
        self:AttachChat()
        return
    end
    if prior and prior.RemoveChannel then pcall(prior.RemoveChannel,prior,old.channel) end
    self.lastFrame=nil
end

function A:Diagnostics()
    local joined=ns.ChatGuard:Ready("all")
    if not ns.Access:Can("roster") then return {guilds={},fresh=0,total=0,online=0},joined end
    local T=ns.Transport
    local age=now()
    local summary=ns.Model:Summary(age)
    local _,own=ns.Features:Self()
    for _,row in ipairs(summary.guilds) do
        local s=ns.Model.snapshots[row.name:lower()]
        row.reporter=s and s.reporter or ""
        row.localGuild=row.name==own
        row.link=row.localGuild and L["Home guild"] or L["Searching"]
        if not row.localGuild then
            local peer
            for _,p in pairs(T.peers or {}) do
                if p.guild==row.name and p.confirmed and age-p.last<=150 then
                    peer=true
                    break
                end
            end
            if not ns:Allows(row.name,"roster","receive") then row.link=L["Receiving disabled"]
            elseif peer then row.link=L["Peer responding"]
            elseif row.fresh then row.link=L["Via guild contact"]
            elseif T.wasBlocked then row.link=L["Paused by WoW"] end
        end
    end
    return summary,joined
end
function A:Repair()
    if not ns.Access:Active() then return nil,L["No active network access."] end
    -- Use the normal handshake, restriction, probe and queue limits.
    if ns.Transport.wasBlocked or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
        and C_ChatInfo.InChatMessagingLockdown()) then return nil,L["WoW has paused data sharing."] end
    if now()<(self.nextRepair or 0) then return nil,L["A connection check is already running."] end
    self.nextRepair=now()+15
    ns.Transport:Connect()
    self:AttachChat()
    return true,L["Checking the channel and connections again."]
end

local function available(kind)
    if ns.Plugins and ns.Plugins.AllowsKind and not ns.Plugins:AllowsKind(kind) then return false end
    return ns.Access:Can(ns:RecordCategory(kind))
end
local function canShare(kind,peer)
    return not ns.Features.CanPublish or ns.Features:CanPublish(kind,peer)
end
function A:OnPluginChanged(id,enabled)
    if enabled then return end
    if id=="craft" then
        -- Invalidate callbacks already scheduled by an open profession, even
        -- if the player switches the module back on before the timer fires.
        self.scanTicket=(self.scanTicket or 0)+1
    elseif id=="pvp" then
        self.points={}
    end
end

-- Map points stay in memory and are never part of page sync or SavedVariables.
local function position()
    if not C_Map or not C_Map.GetBestMapForUnit or not C_Map.GetPlayerMapPosition then return end
    local id=C_Map.GetBestMapForUnit("player")
    if not plain(id) or not integer(id,1,1000000) then return end
    local v=C_Map.GetPlayerMapPosition(id,"player")
    if not plain(v) or not v then return end
    local x,y
    if v.GetXY then x,y=v:GetXY() else x,y=v.x,v.y end
    if not plain(x) or not plain(y) or type(x)~="number" or type(y)~="number"
        or not (x>=0 and x<=1 and y>=0 and y<=1) or (x==0 and y==0) then return end
    return id,math.floor(x*1000+.5),math.floor(y*1000+.5)
end
function A:SendPoint(help)
    if not available("HELP") or not canShare("HELP") then return nil,L["You do not have permission to request PvP help."] end
    if not ns.db.shareRoster or not ns.Services or not ns.Services.started or not GetServerTime then return nil,L["Data sharing is off."] end
    if now()<(self.nextPoint or 0) then return nil,L["Please wait before sending another call for help."] end
    local owner,guild=ns.Features:Self()
    if not owner or not guild or not ns:Allows(guild,"pvp","send") then return nil,L["Location sharing is off for your guild."] end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
        return nil,L["WoW has paused data sharing."]
    end
    local ok,id,x,y=pcall(position)
    if not ok or not id then return nil,L["WoW cannot provide your location here."] end
    local stamp=epoch()
    self.serial=self.serial+1
    local record={kind="HELP",id="loc:"..stamp..":"..self.serial,guild=guild,owner=owner,created=stamp,
        updated=stamp,revision=1,deleted=false,fields={tostring(id),tostring(x),tostring(y),help and "help" or "point"}}
    if not ns.Services:Publish(record) then return nil,L["Could not queue the map pin."] end
    self.nextPoint=now()+15
    self:ReceivePoint(record)
    return true,L["Queued for two minutes. Delivery depends on your connection."]
end
function A:ReceivePoint(record,sender)
    if not available("HELP") or type(record)~="table" or type(record.fields)~="table" then return false end
    if not canShare("HELP",sender) then return false end
    local me,home=ns.Features:Self()
    if same(record.owner,me) then
        if sender or not same(record.guild,home) then return false end
    else
        local peer=type(sender)=="string" and ns.Access:Peer(sender)
        if not peer or not same(record.owner,sender) or not same(record.guild,peer.home) or not ns.Access:PeerCan(sender,"pvp") then return false end
    end
    local f=record.fields
    if record.deleted or #f~=4 or record.revision~=1 or record.created~=record.updated or
        record.created>epoch()+2 or epoch()-record.created>=120 or (f[4]~="point" and f[4]~="help")
        or not ns:Allows(record.guild,"pvp","receive") then return false end
    local owner=ns:CanonicalName(record.owner)
    local map,x,y=tonumber(f[1]),tonumber(f[2]),tonumber(f[3])
    if not owner or not integer(map,1,1000000) or not integer(x,0,1000) or not integer(y,0,1000) then return false end
    local key=owner:lower()
    local old=self.points[key]
    if old and old.time>=record.created then return false end
    local count=0
    for k,item in pairs(self.points) do
        if epoch()-item.time>=120 then self.points[k]=nil else count=count+1 end
    end
    if not old and count>=100 then return false end
    self.points[key]={owner=owner,guild=record.guild,map=map,x=x,y=y,time=record.created,help=f[4]=="help"}
    if f[4]=="help" and owner~=ns.Features:Self() and now()>=(self.nextNotice or 0) then
        self.nextNotice=now()+8
        ns:Print(string.format(L["PvP help requested by %s · /guildloom pvp"],owner))
    end
    ns:Changed()
    return true
end
function A:Points()
    local rows={}
    if not available("HELP") then return rows end
    local me,home=ns.Features:Self()
    for k,p in pairs(self.points) do
        if epoch()-p.time>=120 then self.points[k]=nil
        elseif ns:Allows(p.guild,"pvp","receive") then
            local peer=ns.Access:Peer(p.owner)
            if (same(p.owner,me) and same(p.guild,home))
                or (peer and same(p.guild,peer.home) and ns.Access:PeerCan(p.owner,"pvp") and canShare("HELP",p.owner)) then rows[#rows+1]=p end
        end
    end
    table.sort(rows,function(a,b) if a.time~=b.time then return a.time>b.time end return a.owner<b.owner end)
    return rows
end
function A:Waypoint(point)
    if not available("HELP") then return nil,L["You do not have permission to request PvP help."] end
    local visible=false;for _,p in ipairs(self:Points()) do if p==point then visible=true end end
    if not visible then return nil,L["This source can no longer share map pins."] end
    if not point or self.points[point.owner:lower()]~=point or epoch()-point.time>=120 then return nil,L["This map pin has expired."] end
    if not C_Map or not C_Map.SetUserWaypoint or not UiMapPoint or not UiMapPoint.CreateFromCoordinates then
        return nil,L["This client does not support waypoints. See the list for coordinates."]
    end
    local ok,result=pcall(function()
        if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(point.map) then return false end
        return C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(point.map,point.x/1000,point.y/1000))
    end)
    if not ok or not result then return nil,L["Waypoints are unavailable in this zone."] end
    return true,L["Waypoint set."]
end

-- Crafting difficulty, recipe links and crafting ranks describe the recipe,
-- not the rarity of the item it produces. Never use an enchant/spell link.
local function optional(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok and plain(value) then return value end
end
local function modernOutput(id)
    local api=C_TradeSkillUI
    local link=optional(api.GetRecipeItemLink,id)
    if link and link~="" then return link end
    local output=optional(api.GetRecipeOutputItemData,id)
    if output and plain(output.hyperlink) and output.hyperlink and output.hyperlink~="" then return output.hyperlink end
    if output and plain(output.itemID) and output.itemID then return output.itemID end
    local schematic=optional(api.GetRecipeSchematic,id,false)
    if schematic and plain(schematic.outputItemID) then return schematic.outputItemID end
end
local function itemQuality(id)
    local q=optional(C_Item and C_Item.GetItemQualityByID,id)
    if type(q)=="number" and q>=0 then return q end
    local info=C_Item and C_Item.GetItemInfo or GetItemInfo
    if info then
        local ok,_,_,quality=pcall(info,id)
        if ok and plain(quality) and type(quality)=="number" and quality>=0 then return quality end
    end
end
local function outputQuality(link)
    local id,color
    if type(link)=="string" then
        color,id=link:match("^|c%x%x(%x%x%x%x%x%x)|Hitem:(%d+)")
        id=tonumber(id or link:match("^|Hitem:(%d+)") or link:match("^item:(%d+)"))
    elseif type(link)=="number" then id=link end
    if not id or not integer(id,1,2147483647) then return end
    local q=itemQuality(id)
    if q then return q end
    if color then
        color=color:lower()
        if color=="0070dd" then return 3 end
        if color=="a335ee" then return 4 end
    end
    return nil,id
end

-- Read only an open, personal profession. No scan performs a publication.
local function scan(craft)
    local list,seen,qualities,pending={},{},{},{}
    local function add(name,getOutput,index)
        if not goodText(name,200) then return end
        if not seen[name] then list[#list+1]=name; seen[name]=true end
        local q,id=outputQuality(optional(getOutput,index))
        if q==3 or q==4 then
            qualities[name]=math.max(qualities[name] or 0,q)
        elseif id then
            pending[name]=id
        end
    end
    local modern=C_TradeSkillUI
    if (modern and modern.IsTradeSkillLinked and modern.IsTradeSkillLinked())
        or (modern and modern.IsTradeSkillGuild and modern.IsTradeSkillGuild())
        or (IsTradeSkillLinked and IsTradeSkillLinked()) then return end
    local profession
    if craft and GetNumCrafts and GetCraftInfo then
        profession=GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()
        for i=1,math.min(2000,GetNumCrafts() or 0) do
            local name,_,kind=GetCraftInfo(i)
            if kind~="header" and kind~="subheader" then add(name,GetCraftItemLink,i) end
        end
    elseif GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillLine then
        profession=GetTradeSkillLine()
        for i=1,math.min(2000,GetNumTradeSkills() or 0) do
            local name,kind=GetTradeSkillInfo(i)
            if kind~="header" and kind~="subheader" then add(name,GetTradeSkillItemLink,i) end
        end
    elseif modern and modern.GetAllRecipeIDs and modern.GetRecipeInfo then
        local info=modern.GetBaseProfessionInfo and modern.GetBaseProfessionInfo()
        profession=info and info.professionName or (modern.GetTradeSkillDisplayName and modern.GetTradeSkillDisplayName())
        for i,id in ipairs(modern.GetAllRecipeIDs() or {}) do
            if i>2000 then break end
            local recipe=modern.GetRecipeInfo(id)
            if recipe and recipe.learned then add(recipe.name,modernOutput,id) end
        end
    end
    if not goodText(profession,80) or profession=="UNKNOWN" or #list==0 then return end
    table.sort(list)
    return profession,list,qualities,pending
end
function A:Scan(craft)
    if not available("CRAFT") then return nil,L["You do not have permission to share professions."] end
    local ok,profession,recipes,qualities,pending=pcall(scan,craft)
    if not ok or not profession then return nil,L["Open your profession window and show the recipes."] end
    self.recipes[profession]=recipes
    self.recipeQualities[profession]=qualities
    self.lastProfession=profession
    -- GetItemInfo warms the local item cache. Retry unresolved IDs in at
    -- most two batches, without reopening the profession or sharing it.
    if next(pending) and C_Timer and C_Timer.After
        and (GetItemInfo or (C_Item and (C_Item.GetItemInfo or C_Item.GetItemQualityByID))) then
        if C_Item and C_Item.RequestLoadItemDataByID and not (C_Item.GetItemInfo or GetItemInfo) then
            for _,id in pairs(pending) do optional(C_Item.RequestLoadItemDataByID,id) end
        end
        local ticket=self.scanTicket
        local function retry(final)
            if ticket~=self.scanTicket or self.recipes[profession]~=recipes or not available("CRAFT") then return end
            local updated
            for name,id in pairs(pending) do
                local q=itemQuality(id)
                if q then pending[name]=nil end
                if (q==3 or q==4) and q>(qualities[name] or 0) then
                    updated=updated or ns.Copy(qualities)
                    updated[name]=q
                end
            end
            if updated then
                qualities=updated
                self.recipeQualities[profession]=qualities
                if ns.NetworkUI then ns.NetworkUI:Refresh() end
            end
            if not final and next(pending) then C_Timer.After(2,function() retry(true) end) end
        end
        C_Timer.After(.5,retry)
    end
    if ns.NetworkUI then ns.NetworkUI:Refresh() end
    return true,string.format(L["%s · Visible recipes saved locally: %d"],profession,#recipes)
end
local prefix=ns.RECIPE_PREFIX
-- Keep the existing GL4 batch format readable by older clients. Only
-- recipe entries carry quality. A typed offer is never an item record.
local function wireName(name,quality)
    if name:find(" / ",1,true) or name:match("^%[Q%d%] ") then
        name=name:gsub("~","~~"):gsub("/","~s")
        return "[Q"..(quality or 0).."] "..name
    end
    if quality==3 or quality==4 then return "[Q"..quality.."] "..(name:gsub("~","~~")) end
    return name
end
local function sharedBatches(profession)
    local F,existing=ns.Features,{}
    local owner,guild=F:Self()
    if not owner or not guild then return nil,L["Your guild is outside the network."] end
    for _,r in ipairs(F:CraftSources()) do
        if r.owner==owner and r.guild==guild and r.fields[1]==profession and r.fields[2]:sub(1,#prefix)==prefix then
            existing[#existing+1]=r
        end
    end
    return existing
end
function A:WithdrawRecipes(profession)
    if not available("CRAFT") or not canShare("CRAFT") then return nil,L["You do not have permission to share professions."] end
    local existing,err=sharedBatches(profession)
    if not existing then return nil,err end
    if #existing==0 then return nil,L["No shared list for this profession."] end
    for _,r in ipairs(existing) do
        local ok,why=ns.Features:Delete(r.id)
        if not ok then return nil,string.format(L["Sync incomplete. %s"],tostring(why)) end
    end
    return true,L["List withdrawn. Private scans and offers are unchanged."]
end
function A:PublishRecipes(profession)
    if not available("CRAFT") or not canShare("CRAFT") then return nil,L["You do not have permission to share professions."] end
    local recipes=self.recipes[profession]
    if not recipes or #recipes==0 then return nil,L["Open your profession window first."] end
    local groups={}
    local qualities=self.recipeQualities and self.recipeQualities[profession] or {}
    for _,recipe in ipairs(recipes) do
        local name=wireName(recipe,qualities[recipe])
        if #name+#prefix>250 then return nil,L["A recipe name is too long to share. Your previous list is intact."] end
        if not groups[#groups] or #groups[#groups]+#name+3>250 then
            groups[#groups+1]=prefix..name
        else
            groups[#groups]=groups[#groups].." / "..name
        end
    end
    local F=ns.Features
    local existing,err=sharedBatches(profession)
    if not existing then return nil,err end
    -- Tombstones also occupy slots. Reject a list that cannot fit before
    -- publishing the first fragment or overwriting an existing offer.
    local occupied=0
    for _,r in pairs(F.store or {}) do if r.kind=="CRAFT" then occupied=occupied+1 end end
    if occupied+math.max(0,#groups-#existing)>F:Limit("CRAFT") then
        return nil,L["Profession storage is full. Your previous list is intact."]
    end
    table.sort(existing,function(a,b)
        if a.created~=b.created then return a.created<b.created end
        local x,y=tonumber(a.id:match(":(%d+)$")) or 0,tonumber(b.id:match(":(%d+)$")) or 0
        if x~=y then return x<y end
        return a.id<b.id
    end)
    local audience=ns.Services and ns.Services.PublicationAudience and ns.Services:PublicationAudience("CRAFT")
    for i=1,math.max(#existing,#groups) do
        local old,content=existing[i],groups[i]
        local ok,why=true
        if not content then ok,why=F:Delete(old.id)
        elseif not old then ok,why=F:OfferCraft(profession,content)
        elseif old.fields[2]~=content or (audience and old.audience~=audience) then
            ok,why=F:Update(old.id,{profession,content})
        end
        if not ok then return nil,string.format(L["Sync incomplete. %s"],tostring(why)) end
    end
    return true,string.format(L["Recipes: %d · %s"],#recipes,ns:SharingLabel("CRAFT"))
end
function A:RecipeRows(query,options)
    if not available("CRAFT") or not ns.CraftDirectory then return {},{} end
    return ns.CraftDirectory:Find(query,options)
end
function A:Statistics()
    if not ns.Access:Can("roster") then return {} end
    local rows=ns.Model:Rows(nil,nil,now())
    local out={}
    for _,g in ipairs(ns.db.guilds) do
        local n,levels,active,afk,dnd,zones=0,0,0,0,0,{}
        for _,r in ipairs(rows) do
            if r.guild==g then
                n=n+1; levels=levels+r.level
                if r.status=="AFK" then afk=afk+1 elseif r.status=="DND" then dnd=dnd+1 else active=active+1 end
                if r.zone~="" then zones[r.zone]=(zones[r.zone] or 0)+1 end
            end
        end
        local top,count="",0
        for zone,members in pairs(zones) do
            if members>count or (members==count and zone<top) then top,count=zone,members end
        end
        local s=ns.Model.snapshots[g:lower()]
        local fresh=s and now()-s.time<ns.Model.TTL
        out[#out+1]={guild=g,count=fresh and n or nil,average=n>0 and levels/n or 0,
            active=active,afk=afk,dnd=dnd,zone=top,players=count}
    end
    return out
end
function A:Reset()
    if ns.CraftDirectory then ns.CraftDirectory.cache=nil end
    self.points,self.recipes,self.recipeQualities,self.lastProfession,self.nextRepair={}, {}, {}, nil, nil
    self.scanTicket=(self.scanTicket or 0)+1
end
function A:OnEvent(event,unit)
    if event=="UPDATE_CHAT_WINDOWS" or event=="PLAYER_ENTERING_WORLD" then self:WatchChatTabs() end
    if event=="PLAYER_GUILD_UPDATE" and (unit==nil or unit=="player") then self:Reset()
    elseif event=="UPDATE_CHAT_WINDOWS" or event=="PLAYER_ENTERING_WORLD" or event=="CHANNEL_UI_UPDATE"
        or event=="CHAT_MSG_CHANNEL_NOTICE"
        or event=="CHANNEL_ROSTER_UPDATE" or event=="CHANNEL_COUNT_UPDATE" then
        self:AttachChat()
    elseif event:find("^TRADE_SKILL_") or event:find("^CRAFT_") then
        if not available("CRAFT") then return end
        self.scanTicket=(self.scanTicket or 0)+1
        if event:find("CLOSE$") then return end
        local ticket=self.scanTicket
        local function collect() if ticket==self.scanTicket then A:Scan(event:find("^CRAFT_")~=nil) end end
        if C_Timer and C_Timer.After then C_Timer.After(.35,collect) else collect() end
    end
end
function A:Start()
    if self.started then return end
    self.started=true
    self:WatchChatTabs()
    self.lastFrame=self:ChatFrame()
    if C_Timer and C_Timer.NewTicker then
        self.timer=C_Timer.NewTicker(5,function()
            if next(A.points) then A:Points() end
            if ns.NetworkUI then ns.NetworkUI:Refresh(true) end
            -- A late owner check can finish without a second channel notice.
            if not ns.Access:Active() or ns.ChatGuard:IsLocked() then return end
            local frame=A:ChatFrame()
            if A.lastFrame~=frame or next(ns.db.chatCopies) or (frame and (frame.channelList or frame.ContainsChannel)
                and not subscribed(frame,ns.db.channel)) then A:AttachChat() end
        end)
    end
end
