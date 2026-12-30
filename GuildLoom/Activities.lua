local ADDON, ns = ...
local L = ns.L
local A={history={},joined={},rooms={
    {id="all",label=L["Network"],description=L["Shared WoW channel with a network password."]},
    {id="group",label=L["Group finder"],description=L["Password-protected channel for groups and activities."]},
    {id="trade",label=L["Trade and professions"],description=L["Password-protected channel for trading and crafting."]},
    {id="officer",label=L["Officers · Your guild"],description=L["Your guild’s officer chat. WoW checks your permissions."]}}}
ns.Activities=A
local function now() return GetServerTime and GetServerTime() or math.floor(GetTime and GetTime() or 0) end
local function plain(v) return not(issecretvalue and issecretvalue(v)) end
function A:Rooms() return ns.Copy(self.rooms) end
function A:Channel(room)
    if ns.ChatGuard then return ns.ChatGuard:Channel(room) end
    if room=="all" then return ns.db.channel end
    if room~="group" and room~="trade" then return nil end
    local value=ns.db.channel:lower()..":"..ns.db.network
    local suffix=7.0;for i=1,#value do suffix=(suffix*31+value:byte(i))%100000000 end
    return ns.db.channel:sub(1,15)..(room=="group" and "G" or "H")..string.format("%08d",suffix)
end
local function officerAllowed()
    if not ns.Access then return select(2,ns.Features:Self()) end
    local guild=GetGuildInfo and GetGuildInfo("player")
    if not plain(guild) or not ns:IsMemberGuild(guild) then return false end
    -- Network roles and a guest's logical home grant no native privileges.
    -- WoW remains authoritative for custom guild ranks and the /o action.
    return true
end
function A:OpenRoom(room,value)
    value=value or ""
    if ns.ChatGuard and not ns.Access then return nil,L["Access checks are unavailable."] end
    if ns.Access and not ns.Access:Active() then return nil,L["No active network membership."] end
    if (ns.ChatGuard and ns.ChatGuard:IsLocked()) or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
        return nil,L["WoW has paused chat."]
    end
    if room=="all" then return ns.Transport:OpenChat(value) end
    local prefix,target
    local frame=ns.Network and ns.Network:ChatFrame() or DEFAULT_CHAT_FRAME
    if room=="officer" then
        if not officerAllowed() then return nil,L["Officer chat is for your own guild. WoW checks your permissions."] end
        prefix="/o "
    else
        local channel=self:Channel(room)
        if not channel then return nil,L["Unknown room."] end
        if ns.Access then
            if not ns.ChatGuard then return nil,L["Protected chat is unavailable."] end
            if not ns.ChatGuard:Ready(room) then
                local ok,err=ns.ChatGuard:Join(room,frame)
                if not ok then return nil,err end
                if not ns.ChatGuard:Ready(room) then return nil,L["Joining the room. Open it again once connected."] end
            end
        end
        local id=GetChannelName and GetChannelName(channel)
        if not plain(id) then return nil,L["WoW has paused chat."] end
        if not id or id==0 then
            if ns.Access then return nil,L["Waiting to join the channel."] end
            if not JoinPermanentChannel then return nil,L["The channel API is unavailable."] end
            local ok=pcall(JoinPermanentChannel,channel,"",DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME:GetID() or 1,1)
            if not ok then return nil,L["WoW could not open the room."] end
            self.joined[channel]=true
            return nil,L["Joining the room. Open it again once connected."]
        end
        prefix="/"..id.." "
        target=id
        if ns.Network and ns.Network.AttachChat then ns.Network:AttachChat()
        elseif frame and frame.AddChannel then pcall(frame.AddChannel,frame,channel) end
    end
    local open=ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    if not open then return nil,L["The WoW chat input is unavailable."] end
    if room~="officer" and ns.Emoji then value=ns.Emoji:Encode(value,255-#prefix) end
    local ok,editor=pcall(open,prefix..value,room=="officer" and DEFAULT_CHAT_FRAME or frame)
    if not ok or editor==false then return nil,L["The WoW chat input is unavailable."] end
    if target and ns.Emoji and ns.Emoji.OnDraft then ns.Emoji:OnDraft(editor,target) end
    return true
end
function A:OnEvent(event,...)
    if event~="CHAT_MSG_CHANNEL" and event~="CHAT_MSG_OFFICER" then return end
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return end
    if ns.Access and not ns.Access:Active() then return end
    local message,sender,_,_,_,_,_,channelID,base=...
    if not plain(message) or not plain(sender) or type(message)~="string" or type(sender)~="string" then return end
    local room=event=="CHAT_MSG_OFFICER" and "officer" or nil
    if not room and ns.Access then
        room=ns.ChatGuard and ns.ChatGuard:JoinedRoom(channelID,base)
    elseif not room and plain(channelID) then
        for _,id in ipairs({"all","group","trade"}) do
            local name=self:Channel(id)
            local channel=name and GetChannelName and GetChannelName(name)
            if plain(channel) and channel and channel>0 and channel==channelID then room=id;break end
        end
    end
    if not room then return end
    if ns.Access then
        if room=="officer" then
            if not officerAllowed() then return end
        elseif not ns.ChatGuard or not ns.ChatGuard:Ready(room) then return end
    end
    self.history[room]=self.history[room] or {};local history=self.history[room]
    table.insert(history,1,{name=sender:sub(1,96),text=message:sub(1,1000),time=now()})
    if #history>100 then table.remove(history) end
    ns:DataChanged()
end
function A:History(room,query)
    local rows={};query=ns.Trim(query):lower()
    if ns.Access and (not ns.Access:Active() or (room=="officer" and not officerAllowed())
        or (room~="officer" and (not ns.ChatGuard or not ns.ChatGuard:Ready(room)))) then return rows end
    for _,r in ipairs(self.history[room] or {}) do if query=="" or (r.name.." "..r.text):lower():find(query,1,true) then rows[#rows+1]=ns.Copy(r) end end
    return rows
end
function A:Reconfigure(old)
    if old and (old.channel~=ns.db.channel or old.network~=ns.db.network) then
        for channel in pairs(self.joined) do if LeaveChannelByName then LeaveChannelByName(channel) end end
        self.joined={}
    end
    self.history={};self.game=nil
end
function A:ZoneGroups(search)
    local groups={};search=ns.Trim(search):lower()
    for _,row in ipairs(ns.Model:Rows(nil,nil,GetTime and GetTime() or 0)) do
        local zone=row.zone~="" and row.zone or L["Unknown"]
        if search=="" or (zone.." "..row.name.." "..row.guild):lower():find(search,1,true) then
            groups[zone]=groups[zone] or {zone=zone,count=0,players={}}
            local g=groups[zone];g.count=g.count+1;g.players[#g.players+1]=row
        end
    end
    local result={};for _,g in pairs(groups) do result[#result+1]=g end
    table.sort(result,function(a,b) if a.count~=b.count then return a.count>b.count end return a.zone<b.zone end)
    return result
end
function A:OpenMap(zone)
    local id
    -- Resolve localized zone names only from the client's native map catalog.
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo and C_Map.GetMapChildrenInfo then
        local root=C_Map.GetBestMapForUnit("player")
        for _=1,16 do
            local info=root and C_Map.GetMapInfo(root)
            if not info or not info.parentMapID or info.parentMapID==0 or info.parentMapID==root then break end
            root=info.parentMapID
        end
        local matches={}
        for i,info in ipairs(root and C_Map.GetMapChildrenInfo(root,nil,true) or {}) do
            if i>2000 then break end
            if info.name==zone then matches[#matches+1]=info.mapID end
        end
        if #matches==1 then id=matches[1] end
    end
    if not id then return nil,L["WoW could not identify a unique map for this zone."] end
    if not WorldMapFrame and UIParentLoadAddOn then UIParentLoadAddOn("Blizzard_WorldMap") end
    if WorldMapFrame then
        if not WorldMapFrame:IsShown() then
            if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
        end
        if id and WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(id) end
        return true
    end
    if ToggleWorldMap then ToggleWorldMap();return true end
    return nil,L["The world map is unavailable on this client."]
end
local wins={{1,2,3},{4,5,6},{7,8,9},{1,4,7},{2,5,8},{3,6,9},{1,5,9},{3,5,7}}
local order={5,1,3,7,9,2,4,6,8}
local function winner(board)
    for _,line in ipairs(wins) do local a,b,c=board[line[1]],board[line[2]],board[line[3]];if a~="" and a==b and b==c then return a end end
    for i=1,9 do if board[i]=="" then return nil end end
    return "draw"
end
local memo={}
local function evaluate(board,turn)
    local done=winner(board)
    if done then return done=="O" and 1 or done=="X" and -1 or 0 end
    local key=turn..table.concat(board,".")
    if memo[key]~=nil then return memo[key] end
    local best=turn=="O" and -2 or 2
    for _,cell in ipairs(order) do if board[cell]=="" then
        board[cell]=turn;local score=evaluate(board,turn=="O" and "X" or "O");board[cell]=""
        if turn=="O" then best=math.max(best,score) else best=math.min(best,score) end
    end end
    memo[key]=best;return best
end
function A:NewGame()
    self.game={board={"","","","","","","","",""},turn="X",status="playing",wins=0,losses=0,draws=0}
    if ns.Features.saved then
        local stats=type(ns.Features.saved.gameStats)=="table" and ns.Features.saved.gameStats or {}
        for _,k in ipairs({"wins","losses","draws"}) do local v=stats[k];self.game[k]=type(v)=="number" and v==v and v>=0 and v<=1000000000 and math.floor(v)==v and v or 0 end
    end
    return self:GameState()
end
function A:GameState()
    if not self.game then self:NewGame() end
    return ns.Copy(self.game)
end
function A:FinishGame()
    local result=winner(self.game.board)
    if not result then return false end
    self.game.status=result=="X" and "won" or result=="O" and "lost" or "draw"
    local field=result=="X" and "wins" or result=="O" and "losses" or "draws"
    self.game[field]=self.game[field]+1
    if ns.Features.saved then ns.Features.saved.gameStats={wins=self.game.wins,losses=self.game.losses,draws=self.game.draws} end
    local moves=0;for i=1,9 do if self.game.board[i]~="" then moves=moves+1 end end
    -- Store the same result on every client. FormatRecord translates it for the reader.
    local label=({won="Win",lost="Loss",draw="Draw"})[self.game.status]
    ns.Features:Create("GAME",{"Tic-tac-toe · Computer",label,tostring(moves).." moves · local game"})
    return true
end
function A:Play(cell)
    if not self.game then self:NewGame() end
    if type(cell)~="number" or cell~=math.floor(cell) or cell<1 or cell>9 then return nil,L["Invalid square."] end
    if self.game.status~="playing" then return nil,L["The game is over. Start a new game."] end
    local b=self.game.board
    if b[cell]~="" then return nil,L["This square is taken."] end
    b[cell]="X"
    if not self:FinishGame() then
        local best,chosen=-2,nil
        for _,index in ipairs(order) do if b[index]=="" then
            b[index]="O";local score=evaluate(b,"X");b[index]=""
            if score>best then best,chosen=score,index end
        end end
        if chosen then b[chosen]="O" end
        self:FinishGame()
    end
    ns:Changed();return true
end
function A:GameScores() return ns.Features:List("GAME") end
