local addon=...
if not GuildLoom_BundledPlugin then return end
local ns=GuildLoom_BundledPlugin(addon)
if not ns then return end
local L,A,C=ns.L,ns.Access,ns.Chess
local M={PREFIX="GLMC1"}
ns.ChessMatch=M

function M:Enabled()
    return not ns.Plugins or not ns.Plugins.IsEnabled or ns.Plugins:IsEnabled("games")
end

-- Moves stay between the two players. Only aggregate results go to standings.
local modes={[0]=true,[3]=true,[5]=true,[10]=true}
local function natural(n,max)
    return type(n)=="number" and n>=0 and n<=max and n==math.floor(n)
end
function M:Profile()
    local p=A.account and A.account.chess
    if type(p)=="table" and natural(p.elo,9999) and natural(p.wins,1e8)
        and natural(p.losses,1e8) and natural(p.draws,1e8) then return p end
    return {elo=1200,wins=0,losses=0,draws=0}
end

local function peer(name)
    local p=A:Peer(name)
    if p and p.name~=A.name and A:Can("other") and A:PeerCan(name,"other")
        and (not ns.Plugins or not ns.Plugins.Permitted or ns.Plugins:Permitted("games",p.name))
        and ns:Allows(p.home,"other","send") and ns:Allows(p.home,"other","receive") then return p end
end
function M:Opponents()
    local list={}
    if not self:Enabled() then return list end
    for _,p in pairs(A.online or {}) do
        if p.chess and peer(p.name) then list[#list+1]=p.name end
    end
    table.sort(list)
    return list
end

local function clock()
    return GetServerTime and GetServerTime() or time()
end
local function available()
    return M.ready and not ns.ChatGuard:IsLocked()
end
local function notify(text)
    local ui=ns.ChessUI
    if ui and ui.window and ui.window:IsShown() then ui:Refresh()
    elseif text then ns:Print(text) end
end
local function transmit(g,body)
    if g.network~=ns.db.network or not available() or not peer(g.opponent) then return end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,M.PREFIX,
        g.network.."|"..g.id.."|"..body,"WHISPER",g.opponent)
    return ok and (result==0 or result==true)
end

-- Keep only one unacknowledged turn per game. Receiving the next valid turn
-- also acknowledges the previous one. Duplicate moves cannot advance a board.
local function send(g,body,ack)
    g.pending={body=body,ack=ack,next=GetTime()+2,untilTime=GetTime()+12}
    transmit(g,body)
end
local function clear()
    M.game,M.recent,M.tail=nil,{},nil
end
function M:Start()
    clear()
    -- Prefix registration survives plugin toggles until UI reload.
    if not self.registered and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and C_ChatInfo.SendAddonMessage then
        local ok,result=pcall(C_ChatInfo.RegisterAddonMessagePrefix,self.PREFIX)
        self.registered=ok and (result==0 or result==true)
    end
    self.ready=self.registered==true
end
function M:Stop()
    clear()
    self.ready=false
    if ns.ChessUI and ns.ChessUI.window then ns.ChessUI.window:Hide() end
    if ns.ChessStandingsUI and ns.ChessStandingsUI.window then ns.ChessStandingsUI.window:Hide() end
end
function M:CanDisable()
    local phase=self.game and self.game.phase
    if phase=="playing" or phase=="confirming" then
        return false,L["Finish the chess game before disabling Games."]
    end
    return true
end
function M:EnablePlugin()
    self:Start()
    A:GamesChanged(true)
end
function M:DisablePlugin()
    -- Cancel outstanding invitations once while the transport is still live.
    -- Logout and membership loss always stop games, even in mid-match.
    local g=self.game
    if g and (g.phase=="incoming" or g.phase=="outgoing") then transmit(g,"D") end
    self:Stop()
    if ns.Activities then ns.Activities:StopGame() end
    A:GamesChanged(false)
end

function M:Seconds(side)
    local g=self.game
    if not g or not g.left or g.minutes==0 then return 0 end
    if g.awaiting and side==g.board.side then return g.awaiting.remaining end
    local used=g.phase=="playing" and g.board.side==side and math.max(0,clock()-g.since) or 0
    return math.max(0,g.left[side]-used)
end
function M:MyTurn()
    local g=self.game
    return g and g.phase=="playing" and g.color==g.board.side or false
end

local function winner(side)
    return side=="w" and "1-0" or "0-1"
end
local function finish(g,reason,result)
    if g.phase=="finished" then return end
    if g.left then g.left[g.board.side]=M:Seconds(g.board.side) end
    g.awaiting,g.pending=nil,nil
    g.phase,g.reason,g.result="finished",reason,result
    if result then
        local p=M:Profile()
        local score=result=="1/2-1/2" and .5 or result==winner(g.color) and 1 or 0
        local expected=1/(1+10^((g.peerElo-p.elo)/400))
        local field=score==1 and "wins" or score==0 and "losses" or "draws"
        p[field]=p[field]+1
        local elo=math.max(0,math.min(9999,p.elo+math.floor(32*(score-expected)+.5)))
        g.delta,p.elo=elo-p.elo,elo
        A.account.chess=p
        if ns.ChessStandings then ns.ChessStandings:OnResult() end
        if ns.UI.profile and ns.UI.profile:IsShown() then ns.UI.profile:RefreshChess() end
    end
    notify(L["Chess"].." · "..(result or L["Game over"]).." · /guildloom chess")
end
local function begin(g,stamp)
    g.phase,g.board,g.since="playing",C.New(),stamp
    g.left={w=g.minutes*60,b=g.minutes*60}
    g.heard,g.ping=GetTime(),GetTime()+15
end

function M:Reset()
    local g=self.game
    if g and g.phase~="finished" then return nil,L["Finish the current game first."] end
    if g then
        g.keep=GetTime()+14
        self.tail,self.game=g,nil
    end
    notify()
    return true
end
local function newGame(name,id,minutes,phase,stamp)
    M.game={network=ns.db.network,opponent=name,id=id,phase=phase,minutes=minutes,
        color=phase=="outgoing" and "w" or "b",expires=stamp+60}
    return M.game
end
function M:Challenge(name,minutes)
    if self.game then return nil,L["Finish the current game first."] end
    local p=peer(name)
    if not self:Enabled() or not p or not p.chess or not modes[minutes] or not available() then return nil,L["Chess is unavailable for this player."] end
    local stamp=clock()
    local id=tostring(stamp)..string.format("%06d",math.random(0,999999))
    local g=newGame(p.name,id,minutes,"outgoing",stamp)
    send(g,table.concat({"I",minutes,self:Profile().elo,stamp},"|"),"I")
    notify()
    return true
end
function M:Accept()
    local g=self.game
    local stamp=clock()
    if not g or g.phase~="incoming" or not available() or not peer(g.opponent) or stamp>=g.expires then
        return nil,L["Chess invitation unavailable."]
    end
    begin(g,stamp)
    send(g,"A|"..self:Profile().elo.."|"..stamp,"A")
    notify()
    return true
end
function M:Decline()
    local g=self.game
    if not g or (g.phase~="incoming" and g.phase~="outgoing") then return nil,L["Chess invitation unavailable."] end
    finish(g,g.phase=="incoming" and "declined" or "cancelled")
    send(g,"D","D")
    return true
end
-- A local terminal action is only rated once its peer has acknowledged it.
local function settle(g,reason,result)
    g.phase,g.awaiting="confirming",{reason=reason,result=result,remaining=M:Seconds(g.board.side)}
    notify()
end
function M:Resign()
    local g=self.game
    if not g or g.phase~="playing" or not available() or not peer(g.opponent) then return nil,L["Disconnected"] end
    if g.pending or (g.minutes>0 and self:Seconds(g.board.side)<=0) then return nil,L["Waiting for a reply"] end
    send(g,"R","R")
    settle(g,"resign",winner(g.color=="w" and "b" or "w"))
    return true
end

local function play(g,move,stamp)
    local side=g.board.side
    local used=stamp-g.since
    if used<0 or (g.minutes>0 and used>=g.left[side]) or not C.Play(g.board,move) then return end
    if g.minutes>0 then g.left[side]=g.left[side]-used end
    g.since=stamp
    return true
end
function M:Move(move)
    local g=self.game
    if not self:MyTurn() then return nil,L["Opponent's turn"] end
    if not available() or not peer(g.opponent) then return nil,L["Disconnected"] end
    local stamp=math.max(clock(),g.since)
    if not play(g,move,stamp) then return nil,L["Illegal move."] end
    local ply=tostring(g.board.ply)
    send(g,"M|"..ply.."|"..move.."|"..stamp,ply)
    if g.board.result then settle(g,g.board.reason,g.board.result) else notify() end
    return true
end

local function validStamp(stamp)
    return stamp and stamp>=clock()-12 and stamp<=clock()+2
end
local function invitation(name,id,body)
    local mode,elo,stamp=body:match("^I|(%d+)|(%d+)|(%d+)$")
    mode,elo,stamp=tonumber(mode),tonumber(elo),tonumber(stamp)
    if not modes[mode] or not natural(elo,9999) or not validStamp(stamp) then return end
    local g=M.game
    -- Limit new requests to one per sender per second and at most 32
    -- across a retry window. Repeat a lost reply without reopening the UI.
    local t=GetTime()
    local target={network=ns.db.network,opponent=name,id=id}
    for i=#M.recent,1,-1 do
        local entry=M.recent[i]
        if t-entry.time>16 then table.remove(M.recent,i)
        elseif entry.opponent==name then
            if t-entry.time<1 then return end
            if id==entry.id then
                if t-entry.last>=1 then
                    transmit(target,entry.reply)
                    entry.last=t
                end
                return
            end
        end
    end
    if #M.recent>=32 then return end
    target.time,target.last,target.reply=t,t,"D"
    M.recent[#M.recent+1]=target
    if g and g.phase=="finished" and not (ns.ChessUI and ns.ChessUI.window and ns.ChessUI.window:IsShown()) then
        M:Reset()
    end
    if M.game then
        transmit(target,"D")
        return
    end
    g=newGame(name,id,mode,"incoming",stamp)
    g.peerElo=elo
    target.reply="K|I"
    transmit(g,target.reply)
    notify(string.format(L["%s challenged you to chess. Open /guildloom chess."],ns:SafeText(name)))
end

function M:Receive(packet,distribution,sender)
    if not self:Enabled() then return end
    if issecretvalue and (issecretvalue(packet) or issecretvalue(distribution) or issecretvalue(sender)) then return end
    if distribution~="WHISPER" or type(packet)~="string" or #packet>100 or type(sender)~="string"
        or not available() or not A:Active() then return end
    local network,id,body=packet:match("^(%x+)|(%d+)|(.+)$")
    if not id or network~=ns.db.network or #id>20 then return end
    local p=peer(ns:CanonicalName(sender))
    if not p then return end
    if body:sub(1,2)=="I|" then return invitation(p.name,id,body) end
    local g=self.game
    if not g or g.id~=id then g=self.tail end
    if not g or g.opponent~=p.name or g.id~=id or network~=g.network then return end
    if body:sub(1,2)=="K|" then
        if g.pending and body:sub(3)==g.pending.ack then
            g.pending,g.heard=nil,GetTime()
            if g.awaiting then finish(g,g.awaiting.reason,g.awaiting.result) end
        end
        return
    end
    if body=="D" then
        transmit(g,"K|D")
        if g.phase=="incoming" or g.phase=="outgoing" or (g.phase=="playing" and g.board.ply==0) then
            g.pending=nil
            finish(g,g.color=="w" and "declined" or "cancelled")
        end
        return
    end
    local elo,stamp=body:match("^A|(%d+)|(%d+)$")
    if elo then
        stamp,elo=tonumber(stamp),tonumber(elo)
        if g.color~="w" or not natural(elo,9999) or not validStamp(stamp) or stamp>=g.expires then return end
        if g.phase=="outgoing" then
            g.pending,g.peerElo=nil,elo
            begin(g,stamp)
            notify(L["Chess"].." · "..L["Your turn"].." · /guildloom chess")
        end
        if g.board then transmit(g,"K|A") end
        return
    end
    if not g.board then return end
    if body=="R" or body=="T|"..g.board.ply then
        local timeout=body~="R"
        if timeout and (g.minutes==0 or g.board.side==g.color or clock()+2<g.since+g.left[g.board.side]) then return end
        if g.awaiting then
            -- Concurrent resignations are resolved identically on both boards.
            -- A completed mating move takes priority over a late resignation.
            if g.awaiting.reason~="resign" or (g.color=="w" and not timeout) then return end
            g.phase,g.awaiting="playing",nil
        end
        transmit(g,timeout and "K|T" or "K|R")
        if g.phase=="playing" then
            g.pending=nil
            if timeout then g.left[g.board.side]=0 end
            finish(g,timeout and "timeout" or "resign",winner(g.color))
        end
        return
    end
    if g.lastReceived==body then transmit(g,"K|"..body:match("^M|(%d+)"));return end
    local resigning=g.awaiting and g.awaiting.reason=="resign"
    if g.phase~="playing" and not resigning then return end
    if body=="P|"..g.board.ply then g.heard=GetTime();return end
    if g.board.side==g.color then return end
    local ply,move,when=body:match("^M|(%d+)|([a-h][1-8][a-h][1-8][qrbn]?)|(%d+)$")
    when=tonumber(when)
    if tonumber(ply)~=g.board.ply+1 or not validStamp(when) or not play(g,move,when) then return end
    g.lastReceived,g.heard=body,GetTime()
    if not resigning then g.pending=nil end
    transmit(g,"K|"..ply)
    if g.board.result then g.awaiting=nil;finish(g,g.board.reason,g.board.result)
    elseif not resigning then notify(L["Chess"].." · "..L["Your turn"].." · /guildloom chess") end
end

local function retry(g,t)
    local p=g.pending
    if not p or t<p.next then return end
    if t>=p.untilTime then
        g.pending=nil
        if g.phase=="playing" or g.phase=="confirming" or g.phase=="outgoing" then finish(g,"disconnected") end
        return
    end
    p.next=t+2
    transmit(g,p.body)
end
-- Reuse the transport ticker. No polling of the roster or creation of extra
-- timers when the board is closed. Time is based on server seconds.
function M:Tick(t)
    local g=self.game
    if not g and not self.tail then return end
    if t<(self.nextTick or 0) then return end
    self.nextTick=t+.25
    if self.tail then
        if t>=self.tail.keep then self.tail=nil else retry(self.tail,t) end
    end
    if not g then return end
    retry(g,t)
    if g.phase=="finished" then return end
    if not peer(g.opponent) or not available() then
        g.pending=nil
        return finish(g,"disconnected")
    end
    if g.phase~="playing" then
        if g.phase=="confirming" then return end
        if clock()>=g.expires+(g.phase=="outgoing" and 12 or 0) then finish(g,"expired") end
        return
    end
    if t-g.heard>50 then return finish(g,"disconnected") end
    if t>=g.ping then
        transmit(g,"P|"..g.board.ply)
        g.ping=t+15
    end
    if g.minutes==0 then return end
    local side=g.board.side
    local deadline=g.since+g.left[side]
    -- Never award a win based on silence. A delayed pre-deadline move
    -- can arrive throughout the retry window, even at zero on our display.
    if clock()>=deadline and side==g.color then
        send(g,"T|"..g.board.ply,"T")
        return settle(g,"timeout",winner(side=="w" and "b" or "w"))
    end
    if clock()>=deadline+14 then return finish(g,"disconnected") end
    local ui=ns.ChessUI
    if ui and ui.window and ui.window:IsShown() then ui:RefreshClock() end
end
