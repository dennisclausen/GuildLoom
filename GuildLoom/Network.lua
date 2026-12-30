local ADDON, ns = ...
local L = ns.L
local A = { points={}, recipes={}, serial=0 }
ns.Network = A
local function plain(x) return not (issecretvalue and issecretvalue(x)) end
local function goodText(x,max)
    return plain(x) and type(x)=="string" and #x>0 and #x<=max and not x:find("[%c|]")
end
local function integer(x,lo,hi) return type(x)=="number" and x>=lo and x<=hi and x==math.floor(x) end
local function now() return GetTime and GetTime() or 0 end
local function epoch() return GetServerTime and GetServerTime() or 0 end
local function allowed(category) return not ns.Access or (ns.Access:Active() and ns.Access:Can(category)) end
local function same(a,b) return type(a)=="string" and type(b)=="string" and a:lower()==b:lower() end

-- A profile contains only public connection details. Lengths are UTF-8 bytes.
function A:Profile(config)
    local c=config or ns.db
    local values={c.label,c.network,c.channel}
    for _,g in ipairs(c.guilds) do values[#values+1]=g end
    local out={"GL1",tostring(#values)}
    for _,v in ipairs(values) do out[#out+1]=#v..":"..v end
    return table.concat(out,"/")
end
function A:ReadProfile(code)
    if ns.Access then return nil,L["GL1 profiles do not grant network access. Use a valid personal invitation."] end
    code=ns.Trim(code)
    local count,pos=code:match("^GL1/(%d+)()")
    count=tonumber(count)
    if #code>2400 or not integer(count,4,35) then return nil,L["Invalid invitation code."] end
    local values={}
    for i=1,count do
        local n,nextPos=code:sub(pos):match("^/(%d+)%:()")
        n=tonumber(n)
        if not integer(n,1,64) then return nil,L["Incomplete profile."] end
        pos=pos+nextPos-1
        values[i]=code:sub(pos,pos+n-1)
        pos=pos+n
    end
    if pos~=#code+1 then return nil,L["Paste the entire code without any extra text."] end
    local c=ns.Copy(ns.db)
    c.label,c.network,c.channel,c.guilds=values[1],values[2],values[3],{}
    for i=4,#values do c.guilds[#c.guilds+1]=values[i] end
    if c.network~=ns.db.network or c.channel:lower()~=ns.db.channel:lower() then c.contacts={} end
    return ns:ValidateConfig(c)
end

function A:ChatTabs()
    local tabs={{id=0,name=L["Default window"]}}
    for id=1,math.min(50,NUM_CHAT_WINDOWS or 10) do
        local frame=_G["ChatFrame"..id]
        if frame and frame.AddChannel then
            local title=GetChatWindowInfo and GetChatWindowInfo(id)
            if goodText(title,128) then tabs[#tabs+1]={id=id,name=id.." · "..title} end
        end
    end
    return tabs
end
function A:ChatFrame(config)
    local id=(config or ns.db).chatTab
    if id and id>0 then
        local frame=_G["ChatFrame"..id]
        if frame and frame.AddChannel and (not GetChatWindowInfo or goodText(GetChatWindowInfo(id),128)) then return frame end
    end
    return DEFAULT_CHAT_FRAME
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
    if ns.Access and (not ns.Access:Active() or not ns.ChatGuard) then return end
    local frame=self:ChatFrame()
    if not frame or not frame.AddChannel or self.attaching then return end
    local channels={}
    if ns.ChatGuard then
        for _,id in ipairs({"all","group","trade"}) do
            if ns.ChatGuard:Ready(id) then channels[#channels+1]=ns.ChatGuard:Channel(id) end
        end
    else channels[1]=ns.db.channel end
    if not channels[1] then return end
    self.attaching=true
    for _,channel in ipairs(channels) do
        if self.lastFrame and self.lastFrame~=frame and self.lastFrame.RemoveChannel then
            pcall(self.lastFrame.RemoveChannel,self.lastFrame,channel)
        end
        if not subscribed(frame,channel) then pcall(frame.AddChannel,frame,channel) end
    end
    self.lastFrame=frame
    self.attaching=nil
end
function A:SwitchTab(old)
    local prior=self.lastFrame or self:ChatFrame(old)
    if ns.ChatGuard and old.channel==ns.db.channel then
        self.lastFrame=prior
        self:AttachChat()
        return
    end
    if prior and prior.RemoveChannel and (prior~=self:ChatFrame() or old.channel~=ns.db.channel) then
        pcall(prior.RemoveChannel,prior,old.channel)
    end
    self.lastFrame=nil
    if old.channel==ns.db.channel then self:AttachChat() end
end

function A:Diagnostics()
    local joined=not ns.ChatGuard or ns.ChatGuard:Ready("all")
    local channel=joined and GetChannelName and GetChannelName(ns.db.channel)
    joined=plain(channel) and type(channel)=="number" and channel>0
    if not allowed("roster") then return {guilds={},fresh=0,total=0,online=0},joined end
    local T=ns.Transport
    local age=now()
    local summary=ns.Model:Summary(age)
    local _,own=ns.Features:Self()
    for _,row in ipairs(summary.guilds) do
        local s=ns.Model.snapshots[row.name:lower()]
        row.reporter=s and s.reporter or ""
        row.localGuild=row.name==own
        row.link=row.localGuild and (ns.Access and L["Home guild"] or L["Your guild"]) or L["Searching"]
        if not row.localGuild then
            local peer,old
            for _,p in pairs(T.peers or {}) do
                if p.guild==row.name and p.confirmed and age-p.last<=150 then
                    peer=true
                    if tostring(p.version):match("^0%.[12]%.") then old=true end
                end
            end
            if not ns:Allows(row.name,"roster","receive") then row.link=L["Receiving disabled"]
            elseif peer then row.link=old and L["Peer · older version"] or L["Peer responding"]
            elseif row.fresh then row.link=L["Via guild contact"]
            elseif T.wasBlocked then row.link=L["Paused by WoW"] end
        end
    end
    return summary,joined
end
function A:Repair()
    if ns.Access and not ns.Access:Active() then return nil,L["No active network access."] end
    -- Use the normal handshake, restriction, probe and queue limits.
    if ns.Transport.wasBlocked or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
        and C_ChatInfo.InChatMessagingLockdown()) then return nil,L["WoW has paused data sharing."] end
    if now()<(self.nextRepair or 0) then return nil,L["A connection check is already running."] end
    self.nextRepair=now()+15
    ns.Transport:Connect()
    self:AttachChat()
    return true,L["Checking the channel and connections again."]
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
    if not allowed("pvp") then return nil,L["You do not have permission to request PvP help."] end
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
    if not allowed("pvp") or type(record)~="table" or type(record.fields)~="table" then return false end
    if ns.Access then
        local me,home=ns.Features:Self()
        if same(record.owner,me) then
            if sender or not same(record.guild,home) then return false end
        else
            local peer=type(sender)=="string" and ns.Access:Peer(sender)
            if not peer or not same(record.owner,sender) or not same(record.guild,peer.home) or not ns.Access:PeerCan(sender,"pvp") then return false end
        end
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
    if not allowed("pvp") then return rows end
    for k,p in pairs(self.points) do
        if epoch()-p.time>=120 then self.points[k]=nil
        elseif ns:Allows(p.guild,"pvp","receive") then
            local me,home=ns.Features:Self()
            local peer=ns.Access and ns.Access:Peer(p.owner)
            if not ns.Access or (same(p.owner,me) and same(p.guild,home))
                or (peer and same(p.guild,peer.home) and ns.Access:PeerCan(p.owner,"pvp")) then rows[#rows+1]=p end
        end
    end
    table.sort(rows,function(a,b) if a.time~=b.time then return a.time>b.time end return a.owner<b.owner end)
    return rows
end
function A:Waypoint(point)
    if not allowed("pvp") then return nil,L["You do not have permission to request PvP help."] end
    if ns.Access then
        local visible=false;for _,p in ipairs(self:Points()) do if p==point then visible=true end end
        if not visible then return nil,L["This source can no longer share map pins."] end
    end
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

-- Read only an open, personal profession. No scan performs a publication.
local function scan(craft)
    local list,seen={},{}
    local function add(name)
        if goodText(name,200) and not seen[name] then list[#list+1]=name; seen[name]=true end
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
            if kind~="header" and kind~="subheader" then add(name) end
        end
    elseif GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillLine then
        profession=GetTradeSkillLine()
        for i=1,math.min(2000,GetNumTradeSkills() or 0) do
            local name,kind=GetTradeSkillInfo(i)
            if kind~="header" and kind~="subheader" then add(name) end
        end
    elseif modern and modern.GetAllRecipeIDs and modern.GetRecipeInfo then
        local info=modern.GetBaseProfessionInfo and modern.GetBaseProfessionInfo()
        profession=info and info.professionName or (modern.GetTradeSkillDisplayName and modern.GetTradeSkillDisplayName())
        for i,id in ipairs(modern.GetAllRecipeIDs() or {}) do
            if i>2000 then break end
            local recipe=modern.GetRecipeInfo(id)
            if recipe and recipe.learned then add(recipe.name) end
        end
    end
    if not goodText(profession,80) or profession=="UNKNOWN" or #list==0 then return end
    table.sort(list)
    return profession,list
end
function A:Scan(craft)
    if not allowed("craft") then return nil,L["You do not have permission to share professions."] end
    local ok,profession,recipes=pcall(scan,craft)
    if not ok or not profession then return nil,L["Open your profession window and show the recipes."] end
    self.recipes[profession]=recipes
    self.lastProfession=profession
    if ns.NetworkUI then ns.NetworkUI:Refresh() end
    return true,string.format(L["%s · Visible recipes saved locally: %d"],profession,#recipes)
end
local prefix=ns.RECIPE_PREFIX
function A:PublishRecipes(profession)
    if not allowed("craft") then return nil,L["You do not have permission to share professions."] end
    local recipes=self.recipes[profession]
    if not recipes or #recipes==0 then return nil,L["Open your profession window first."] end
    local groups={}
    for _,name in ipairs(recipes) do
        if not groups[#groups] or #groups[#groups]+#name+3>250 then
            groups[#groups+1]=prefix..name
        else
            groups[#groups]=groups[#groups].." / "..name
        end
    end
    local F,existing=ns.Features,{}
    local owner,guild=F:Self()
    if not owner or not guild then return nil,L["Your guild is outside the network."] end
    for _,r in ipairs(F:List("CRAFT")) do
        if r.owner==owner and r.guild==guild and r.fields[1]==profession and r.fields[2]:sub(1,#prefix)==prefix then
            existing[#existing+1]=r
        end
    end
    -- Tombstones also occupy slots. Reject a list that cannot fit before
    -- publishing the first fragment or overwriting an existing offer.
    local occupied=0
    for _,r in pairs(F.store or {}) do if r.kind=="CRAFT" then occupied=occupied+1 end end
    if occupied+math.max(0,#groups-#existing)>F.MAX_PER_KIND then
        return nil,L["Profession storage is full. Your previous list is intact."]
    end
    table.sort(existing,function(a,b)
        if a.created~=b.created then return a.created<b.created end
        local x,y=tonumber(a.id:match(":(%d+)$")) or 0,tonumber(b.id:match(":(%d+)$")) or 0
        if x~=y then return x<y end
        return a.id<b.id
    end)
    for i=1,math.max(#existing,#groups) do
        local old,content=existing[i],groups[i]
        local ok,why=true
        if not content then ok,why=F:Delete(old.id)
        elseif not old then ok,why=F:OfferCraft(profession,content)
        elseif old.fields[2]~=content then ok,why=F:Update(old.id,{profession,content}) end
        if not ok then return nil,string.format(L["Sync incomplete. %s"],tostring(why)) end
    end
    return true,string.format(L["Recipes: %d · %s"],#recipes,ns:SharingLabel("CRAFT"))
end
function A:RecipeRows(query)
    local hits={}
    if not allowed("craft") then return hits end
    query=ns.Trim(query):lower()
    for profession,names in pairs(self.recipes) do
        for _,name in ipairs(names) do
            if (profession.." "..name):lower():find(query,1,true) then
                hits[#hits+1]={isLocal=true,owner=L["Local"],profession=profession,text=name}
            end
        end
    end
    for _,r in ipairs(ns.Features:List("CRAFT",query)) do
        local body=r.fields[2]
        if body:sub(1,#prefix)==prefix then
            for part in (body:sub(#prefix+1).." / "):gmatch("(.-) / ") do
                if (r.owner.." "..r.guild.." "..r.fields[1].." "..part):lower():find(query,1,true) then
                    hits[#hits+1]={owner=r.owner,profession=r.fields[1],text=part}
                end
            end
        else hits[#hits+1]={owner=r.owner,profession=r.fields[1],text=body} end
    end
    table.sort(hits,function(a,b) if a.text==b.text then return a.owner<b.owner end return a.text<b.text end)
    return hits
end
function A:Statistics()
    if not allowed("roster") then return {} end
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
    self.points,self.recipes,self.lastProfession,self.nextRepair={}, {}, nil, nil
    self.scanTicket=(self.scanTicket or 0)+1
end
function A:OnEvent(event,unit)
    if event=="PLAYER_GUILD_UPDATE" and (unit==nil or unit=="player") then self:Reset()
    elseif event=="UPDATE_CHAT_WINDOWS" or event=="CHAT_MSG_CHANNEL_NOTICE"
        or event=="CHANNEL_ROSTER_UPDATE" or event=="CHANNEL_COUNT_UPDATE" then
        self:AttachChat()
    elseif event:find("^TRADE_SKILL_") or event:find("^CRAFT_") then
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
    self.lastFrame=self:ChatFrame()
    if C_Timer and C_Timer.NewTicker then
        self.timer=C_Timer.NewTicker(5,function()
            if next(A.points) then A:Points() end
            if ns.NetworkUI then ns.NetworkUI:Refresh(true) end
            -- A late owner check can finish without a second channel notice.
            local frame=A:ChatFrame()
            if A.lastFrame~=frame or (frame and (frame.channelList or frame.ContainsChannel)
                and not subscribed(frame,ns.db.channel)) then A:AttachChat() end
        end)
    end
end
