local addon=...
if not GuildLoom_BundledPlugin then return end
local ns=GuildLoom_BundledPlugin(addon)
if not ns then return end
local L,W=ns.L,ns.UI.Widgets
local unpack=unpack or table.unpack
local V={minutes=5,page=1}
ns.ChessUI=V

local SIZE,ROWS=54,7
local pieces={R=0,N=1,B=2,Q=3,K=4,P=5}
local atlas="Interface\\AddOns\\GuildLoom\\Media\\Chess.tga"
local reasons={
    checkmate=L["Checkmate"],stalemate=L["Stalemate"],material=L["Insufficient material"],
    repetition=L["Threefold repetition"],fifty=L["Fifty-move rule"],resign=L["Resignation"],
    timeout=L["Time expired"],disconnected=L["Disconnected"],declined=L["Challenge declined"],
    expired=L["Challenge expired"],cancelled=L["Challenge cancelled"],
}
local modern={{.38,.49,.59,1},{.81,.87,.91,1}}
local classic={{.61,.42,.29,1},{.93,.83,.66,1}}
local selected,last,check,legal={.15,.82,1,.76},{1,.82,.16,.53},{1,.24,.17,.74},{.02,.16,.24,.68}

local function display(name)
    return ns:SafeText(ns.Model:DisplayName(name))
end
local function label(parent,text,x,y,w,size,align,wrap)
    local o=W.text(parent,size or 13,"TOPLEFT",x,-y,w)
    o:SetJustifyH(align or "LEFT")
    if wrap then o:SetWordWrap(true) end
    o:SetText(text)
    return o
end
local function pieceIcon(parent,size,anchor,x,y)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetSize(size,size);t:SetPoint(anchor,x,y)
    t:SetTexture(atlas)
    return t
end
local function setPiece(t,piece,mirror)
    t:SetShown(piece~=nil)
    if not piece or not t.SetTexCoord then return end
    local u,v=pieces[piece:upper()]/8,piece==piece:upper() and 0 or .5
    -- Sample inside the sprite to keep neighbouring cells out at small UI scales.
    local left,right=u+.5/512,u+1/8-.5/512
    if mirror then left,right=right,left end
    t:SetTexCoord(left,right,v+.5/128,v+.5-.5/128)
end

-- This panel belongs to Games. The board and standings are still built
-- only when opened, even when the network has no opponents online.
function V:CreateLauncher(parent)
    local f=W.surface("Frame",nil,parent)
    setPiece(pieceIcon(f,42,"TOPLEFT",12,-11),"N")
    f.title=label(f,L["Chess"],62,14,205,17)
    f.rating=label(f,"",0,15,114,15,"RIGHT")
    f.rating:ClearAllPoints()
    f.rating:SetPoint("TOPRIGHT",-14,-15)
    f.modes=label(f,L["Play a network member with or without a clock."],62,37,390,12)
    f.stats=label(f,"",14,64,430,12)
    f.play=W.button(f,L["Play chess"],200,14,0,function() V:Open() end)
    f.standings=W.button(f,L["Chess leaderboard"],200,0,0,function() ns.ChessStandingsUI:Open() end)
    return f
end

function V:LayoutLauncher(f,width,height,p,modern)
    W.skin(f,"card")
    f.title:SetFont(p.heading,modern and 17 or 15,"")
    f.title:SetTextColor(unpack(p.text))
    f.rating:SetFont(p.heading,15,"")
    f.rating:SetTextColor(unpack(p.accent))
    f.modes:SetWidth(width-76)
    f.modes:SetTextColor(unpack(p.muted))
    f.stats:SetWidth(width-28)
    f.stats:SetTextColor(unpack(p.text))
    f.stats:ClearAllPoints()
    f.stats:SetPoint("TOPLEFT",14,modern and -70 or -58)
    local w,h=math.floor((width-36)/2),modern and 30 or 26
    for i,b in ipairs({f.play,f.standings}) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",14+(i-1)*(w+8),-height+h+12)
        b:SetSize(w,h)
        b.label:SetWidth(w-10)
        W.skin(b,i==1 and "primary" or "button")
    end
end

function V:RefreshLauncher(f)
    local profile=ns.ChessMatch:Profile()
    f.rating:SetText(profile.elo.." "..L["Elo"])
    f.stats:SetText(string.format(L["Wins %d · Losses %d · Draws %d"],profile.wins,profile.losses,profile.draws))
end

local function clearInput()
    V.from,V.targets,V.promotion,V.confirming=nil,nil,nil,nil
end
local function act(action,...)
    clearInput()
    local match=ns.ChessMatch
    local ok,err=match[action](match,...)
    V.error=not ok and err or nil
    V:Refresh()
end

local function squareClick(b)
    local match=ns.ChessMatch
    local g=match.game
    if not g or g.phase~="playing" or not match:MyTurn() or V.confirming or V.promotion then return end
    if g~=V.game or g.board.ply~=V.ply then V:Refresh();return end
    V.error=nil
    local square=b.square
    local move=V.targets and V.targets[square]
    if move then
        if #move==4 then return act("Move",move) end
        V.promotion=move:sub(1,4)
    else
        local piece=g.board.squares[square]
        if V.from~=square and piece and (piece==piece:upper())==(g.color=="w") then
            V.from,V.targets=square,{}
            for _,uci in ipairs(ns.Chess.Moves(g.board,square)) do
                V.targets[uci:sub(3,4)]=uci
            end
        else clearInput() end
    end
    V:Refresh()
end
local function promote(b)
    if V.promotion then act("Move",V.promotion..b.piece) end
end
local function buildBoard(f)
    f.preview=ns.Chess.New()
    f.squares,f.files,f.ranks={}, {}, {}
    for i=1,8 do
        f.files[i]=label(f,"",34+(i-1)*SIZE,525,SIZE,11,"CENTER")
        f.ranks[i]=label(f,"",11,111+(i-1)*SIZE,22,11,"CENTER")
        for j=1,8 do
            local b=CreateFrame("Button",nil,f)
            b.square=string.char(96+i)..j
            b.file,b.rank=i,j
            b:SetSize(SIZE,SIZE)
            b:SetScript("OnClick",squareClick)
            b.base=b:CreateTexture(nil,"BACKGROUND");b.base:SetAllPoints()
            b.tint=b:CreateTexture(nil,"BORDER");b.tint:SetAllPoints()
            b.piece=pieceIcon(b,SIZE-4,"CENTER",0,0)
            b.dot=W.icon(b,"thumb",16,"CENTER",0,0,legal)
            local hover=b:CreateTexture(nil,"HIGHLIGHT")
            hover:SetAllPoints();hover:SetColorTexture(1,1,1,.2)
            f.squares[b.square]=b
        end
    end
    f.players,f.clocks={},{}
    for _,side in ipairs({"w","b"}) do
        local bar=W.surface("Frame",nil,f)
        bar:SetSize(SIZE*8,32)
        setPiece(pieceIcon(bar,25,"LEFT",7,0),side=="w" and "K" or "k")
        bar.player=label(bar,"",38,7,285,14)
        f.players[side]=bar
        f.clocks[side]=label(bar,"",326,5,94,17,"RIGHT")
    end
end

local function positionBoard(f,flipped,p)
    if f.flipped==flipped and f.palette==p then return end
    f.flipped,f.palette=flipped,p
    local shades=p==W.theme("classic") and classic or modern
    for _,b in pairs(f.squares) do
        local file,rank=b.file,b.rank
        local col,row=flipped and 8-file or file-1,flipped and rank-1 or 8-rank
        b:ClearAllPoints();b:SetPoint("TOPLEFT",f,"TOPLEFT",34+col*SIZE,-90-row*SIZE)
        b.base:SetColorTexture(unpack(shades[1+(file+rank)%2]))
    end
    for i=1,8 do
        f.files[i]:SetText(string.char(96+(flipped and 9-i or i)))
        f.ranks[i]:SetText(tostring(flipped and i or 9-i))
        f.files[i]:SetTextColor(unpack(p.muted));f.ranks[i]:SetTextColor(unpack(p.muted))
    end
    for side,bar in pairs(f.players) do
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT",f,"TOPLEFT",34,(side=="b")==flipped and -540 or -52)
    end
end
local function drawBoard(f,g,playing,p)
    positionBoard(f,g~=nil and g.color=="b",p)
    local board=g and g.board or f.preview
    local previous=board.last or ""
    local first,second=previous:sub(1,2),previous:sub(3,4)
    local inCheck=ns.Chess.InCheck(board,board.side)
    local king=board.side=="w" and "K" or "k"
    local enabled=playing and ns.ChessMatch:MyTurn() and not V.confirming and not V.promotion
    for square,b in pairs(f.squares) do
        local piece=board.squares[square]
        b.legal=V.targets~=nil and V.targets[square]~=nil
        b:SetEnabled(enabled)
        setPiece(b.piece,piece)
        local color=inCheck and piece==king and check or V.from==square and selected
            or b.legal and piece and selected or (square==first or square==second) and last
        b.tint:SetShown(color~=nil)
        if color then b.tint:SetColorTexture(unpack(color)) end
        b.dot:SetShown(b.legal and not piece)
    end
    return inCheck
end

local function pageBy(step)
    if not ns.ChessMatch.game then
        V.page=V.page+step
        V:Refresh()
    end
end
local function chooseOpponent(row)
    V.opponent,V.error=row.player,nil
    V:Refresh()
end
local function chooseMinutes(b)
    V.minutes=b.minutes
    V:Refresh()
end
local function buildLobby(f,parent)
    f.rows,f.minutes={},{}
    f.lobby=CreateFrame("Frame",nil,parent)
    f.lobby:SetAllPoints()
    local lobby=f.lobby
    lobby:EnableMouseWheel(true)
    lobby:SetScript("OnMouseWheel",function(_,delta) pageBy(delta>0 and -1 or 1) end)
    f.empty=label(lobby,L["No players available"],12,147,230,13,"CENTER",true)
    for i=1,ROWS do
        local row=W.button(lobby,"",226,14,-54-(i-1)*30,chooseOpponent)
        row:SetHeight(28)
        row.label:ClearAllPoints();row.label:SetPoint("LEFT",row,"LEFT",10,0)
        row.label:SetJustifyH("LEFT");row.label:SetWidth(206)
        f.rows[i]=row
    end
    f.prev=W.button(lobby,"<",30,14,-273,function() pageBy(-1) end)
    f.pages=label(lobby,"",44,278,68,12,"CENTER")
    f.next=W.button(lobby,">",30,112,-273,function() pageBy(1) end)
    f.refresh=W.button(lobby,L["Refresh"],90,150,-273,function() V:Refresh() end)
    f.timeLabel=label(lobby,L["Time per player"],14,322,226)
    for i,minutes in ipairs({0,3,5,10}) do
        local x=i==1 and 14 or 102+(i-2)*47
        local b=W.button(lobby,minutes==0 and L["Untimed"] or tostring(minutes).."m",
            i==1 and 85 or 44,x,-346,chooseMinutes)
        b.minutes=minutes;b:SetHeight(30)
        f.minutes[minutes]=b
    end
    f.challenge=W.button(lobby,L["Challenge"],226,14,-462,function()
        if V.opponent then act("Challenge",V.opponent,V.minutes) end
    end)
    f.challenge:SetHeight(38)
end
local function drawLobby(f,p)
    local peers=ns.ChessMatch:Opponents()
    local available=false
    for _,name in ipairs(peers) do
        if name==V.opponent then available=true;break end
    end
    if not available then V.opponent=nil end
    local pages=math.max(1,math.ceil(#peers/ROWS))
    V.page=math.min(pages,math.max(1,V.page))
    f.empty:SetShown(#peers==0)
    f.empty:SetTextColor(unpack(p.muted))
    for i,row in ipairs(f.rows) do
        local name=peers[(V.page-1)*ROWS+i]
        row.player=name
        row:SetShown(name~=nil)
        if name then
            row.label:SetText((name==V.opponent and ">  " or "")..display(name))
            W.skin(row,"button",name==V.opponent)
        end
    end
    f.prev:SetEnabled(V.page>1);f.next:SetEnabled(V.page<pages)
    f.pages:SetText(V.page.." / "..pages)
    W.skin(f.prev,"button");W.skin(f.next,"button");W.skin(f.refresh,"button")
    f.timeLabel:SetTextColor(unpack(p.muted))
    for n,b in pairs(f.minutes) do
        W.skin(b,"tab",n==V.minutes)
        if n==V.minutes then
            b:SetBackdropBorderColor(unpack(p.accent));b.label:SetTextColor(unpack(p.accent))
        end
    end
    f.challenge:SetEnabled(available and ns.Access:Can("other"))
    W.skin(f.challenge,"primary")
    if not available then f.challenge.label:SetTextColor(unpack(p.muted)) end
end

local function buildActions(f,parent)
    f.info=label(parent,"",14,54,226,14,"LEFT",true)
    f.detail=label(parent,"",14,103,226,13,"LEFT",true)
    f.caption=label(parent,"",14,163,226,12)
    f.lastMove=label(parent,"",14,184,226,22)
    f.whiteKnight=pieceIcon(parent,78,"TOPLEFT",52,-163)
    f.blackKnight=pieceIcon(parent,78,"TOPLEFT",124,-163)
    setPiece(f.whiteKnight,"N",true);setPiece(f.blackKnight,"n")
    f.prompt=label(parent,"",14,267,226,15,"CENTER",true)
    f.promotions={}
    for i,piece in ipairs({"q","r","b","n"}) do
        local b=W.button(parent,"",52,14+(i-1)*58,-305,promote)
        b:SetHeight(52);b.piece=piece
        b.icon=pieceIcon(b,44,"CENTER",0,0)
        f.promotions[piece]=b
    end
    f.accept=W.button(parent,L["Accept"],226,14,-415,function() act("Accept") end)
    f.decline=W.button(parent,L["Decline"],226,14,-462,function() act("Decline") end)
    f.resign=W.button(parent,L["Resign"],226,14,-462,function()
        clearInput();V.confirming=true;V:Refresh()
    end)
    f.confirm=W.button(parent,L["Confirm resignation"],226,14,-415,function()
        if V.confirming then act("Resign") end
    end)
    f.cancel=W.button(parent,L["Cancel"],226,14,-462,function() clearInput();V:Refresh() end)
    f.reset=W.button(parent,L["Back to lobby"],226,14,-462,function() act("Reset") end)
    for _,b in ipairs({f.accept,f.decline,f.resign,f.confirm,f.cancel,f.reset}) do b:SetHeight(38) end
end

local function resultText(g)
    if not g.result then return reasons[g.reason] or L["Game over"] end
    if g.result=="1/2-1/2" then return L["Draw"] end
    return ((g.result=="1-0")==(g.color=="w")) and L["Win"] or L["Loss"]
end
local function drawActions(f,g,phase,inCheck,p)
    local incoming,outgoing=phase=="incoming",phase=="outgoing"
    local playing,finished=phase=="playing",phase=="finished"
    local promoting=V.promotion~=nil
    f.whiteKnight:SetShown(incoming or outgoing)
    f.blackKnight:SetShown(incoming or outgoing)
    f.accept:SetShown(incoming);f.decline:SetShown(incoming or outgoing)
    f.decline.label:SetText(incoming and L["Decline"] or L["Cancel"])
    f.resign:SetShown(playing and not V.confirming and not promoting)
    f.confirm:SetShown(V.confirming==true);f.cancel:SetShown(V.confirming==true or promoting)
    f.reset:SetShown(finished)
    for piece,b in pairs(f.promotions) do
        b:SetShown(promoting)
        if promoting then
            W.skin(b,"button")
            setPiece(b.icon,g.color=="w" and piece:upper() or piece)
        end
    end
    for _,o in ipairs({f.info,f.detail,f.prompt}) do o:SetShown(g~=nil) end
    local lastMove=g and g.board and g.board.last
    f.caption:SetShown(lastMove~=nil);f.lastMove:SetShown(lastMove~=nil)
    if not g then
        f.status:SetText(L["Choose an opponent"])
        return
    end
    W.skin(f.accept,"primary");W.skin(f.decline,"button")
    W.skin(f.resign,"danger");W.skin(f.confirm,"danger")
    W.skin(f.cancel,"button");W.skin(f.reset,"primary")
    local mine=playing and ns.ChessMatch:MyTurn()
    local title=incoming and L["Chess invitation"] or outgoing and L["Challenge sent"]
        or phase=="confirming" and L["Waiting for a reply"] or finished and resultText(g) or mine and L["Your turn"] or L["Opponent's turn"]
    f.status:SetText(title)
    f.info:SetFont(p.heading,15,"");f.info:SetText(display(g.opponent))
    local control=g.minutes and g.minutes>0 and g.minutes.." min" or L["Untimed"]
    local side=g.color=="w" and L["White"] or L["Black"]
    f.detail:SetText(L["Time per player"].."  ·  "..control..(g.color and "\n"..L["You"].."  ·  "..side or ""))
    f.detail:SetTextColor(unpack(p.muted))
    if lastMove then
        f.caption:SetText(L["Last move"].."  ·  "..L["Move"].." "..math.ceil(g.board.ply/2))
        f.caption:SetTextColor(unpack(p.muted))
        local suffix=#lastMove==5 and " = "..lastMove:sub(5):upper() or ""
        f.lastMove:SetText(lastMove:sub(1,2).."  –  "..lastMove:sub(3,4)..suffix)
    end
    local prompt=""
    if outgoing then prompt=L["Waiting for a reply"]
    elseif finished and g.result then
        local delta=g.delta and ("  ·  Elo "..string.format("%+d",g.delta)) or ""
        prompt=(reasons[g.reason] or L["Game over"]).."\n"..g.result..delta
    elseif playing then
        if V.confirming then prompt=L["Resign this game?"]
        elseif promoting then prompt=L["Choose a promotion"]
        else
            if mine then prompt=V.from and L["Select a destination"] or L["Select a piece"] end
            if inCheck then prompt=L["Check"].."\n"..prompt end
        end
    end
    f.prompt:SetText(prompt)
    f.prompt:SetTextColor(unpack(p.gold))
end

local function build()
    local f=W.surface("Frame","GuildLoomChessWindow",UIParent)
    f:Hide();f:SetSize(754,590);f:SetFrameStrata("HIGH");f:SetPoint("CENTER")
    W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomChessWindow" end
    ns.UI:AddBackButton(f,610)
    f.close=W.button(f,"×",28,710,-13,function() f:Hide() end)
    setPiece(pieceIcon(f,31,"TOPLEFT",29,-8),"N")
    f.title=label(f,L["Chess"],66,11,132,21)
    f.stats=label(f,"",208,16,382,12,"RIGHT")
    f.panel=W.surface("Frame",nil,f)
    f.panel:SetSize(254,518);f.panel:SetPoint("TOPLEFT",484,-54)
    f.status=label(f.panel,"",14,15,226,17,"LEFT",true)
    f.errorText=label(f.panel,"",14,379,226,12,"LEFT",true)
    f.errorText:SetTextColor(1,.61,.59,1)
    buildBoard(f);buildLobby(f,f.panel);buildActions(f,f.panel)
    f:SetScript("OnHide",function()
        clearInput()
        V.error,V.opponent,V.page,V.game=nil,nil,1,nil
    end)
    V.window=f
end

-- Only the match ticker updates elapsed time. The board and lobby stay idle
-- between actions even when a timed game is open.
function V:RefreshClock()
    local f,g=self.window,ns.ChessMatch.game
    if not f or not f:IsShown() then return end
    for side,o in pairs(f.clocks) do
        local seconds
        if g and g.minutes and g.minutes>0 then
            seconds=math.max(0,math.ceil(g.board and ns.ChessMatch:Seconds(side) or g.minutes*60))
        end
        if o.seconds~=seconds then
            o.seconds=seconds
            o:SetText(seconds and string.format("%02d:%02d",math.floor(seconds/60),seconds%60) or "")
        end
    end
end
local function drawPlayers(f,g,playing,p)
    local profile=ns.ChessMatch:Profile()
    local ownName=ns:PlayerName()
    local peer=g and g.opponent or V.opponent
    local ownSide=g and g.color or "w"
    f.stats:SetText(string.format(L["Wins %d · Losses %d · Draws %d"],profile.wins,profile.losses,profile.draws))
    f.stats:SetTextColor(unpack(p.muted))
    for side,bar in pairs(f.players) do
        local mine=side==ownSide
        local name=mine and (ownName and display(ownName) or L["You"]) or (peer and display(peer) or L["Opponent"])
        local elo=mine and profile.elo or g and g.peerElo
        bar.player:SetText(name..(elo and "   ·   Elo "..elo or ""))
        local active=playing and g.board.side==side
        W.skin(bar,"tab",active)
        if active then bar:SetBackdropBorderColor(unpack(p.accent)) end
        bar.player:SetTextColor(unpack(active and p.accent or p.text))
        f.clocks[side]:SetTextColor(unpack(active and p.gold or p.muted))
    end
end

function V:Refresh()
    local f=self.window
    if not f or not f:IsShown() then return end
    if not ns.Access:Can("other") or not ns.ChessMatch:Enabled() then f:Hide();return end
    local g,p=ns.ChessMatch.game,W.theme()
    local phase=g and g.phase
    local ply=g and g.board and g.board.ply
    if self.game~=g or self.phase~=phase or self.ply~=ply then
        clearInput()
        self.game,self.phase,self.ply,self.error=g,phase,ply,nil
    end
    W.fit(f);W.skin(f,"window");W.skin(f.panel,"card")
    W.skin(f.loomBack,"button");W.skin(f.close,"close")
    f.title:SetFont(p.heading,21,"");f.title:SetTextColor(unpack(p.text))
    f.status:SetFont(p.heading,17,"");f.status:SetTextColor(unpack(p.accent))
    f.lobby:SetShown(not g)
    if not g then drawLobby(f,p) end
    local playing=phase=="playing"
    local inCheck=drawBoard(f,g,playing,p)
    drawPlayers(f,g,playing,p)
    drawActions(f,g,phase,inCheck,p)
    f.errorText:SetText(self.error or "")
    self:RefreshClock()
end

function V:Open()
    if not ns.Access:Can("other") then ns:Print(L["Access restricted"]);return end
    if not ns.ChessMatch:Enabled() then ns.Plugins:Open("games");return end
    if not self.window then build() end
    ns.UI:Present(self.window)
    self:Refresh()
end
