-- Each game starts from New() and is reconstructed with legal coordinate
-- moves. Uppercase pieces are white. board.side identifies the next player.
local addon=...
if not GuildLoom_BundledPlugin then return end
local ns=GuildLoom_BundledPlugin(addon)
if not ns then return end
local C={}
ns.Chess=C

local other={w="b",b="w"}
local owner={P="w",R="w",N="w",B="w",Q="w",K="w",p="b",r="b",n="b",b="b",q="b",k="b"}
local king={w="K",b="k"}
local pawn={w="P",b="p"}
local knight={w="N",b="n"}
local promotions={"q","r","b","n"}
local captures={w={},b={}}
local squares,file,rank,rays,kings,knights={},{},{},{},{},{}
local directions={{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
local jumps={{2,1},{2,-1},{-2,1},{-2,-1},{1,2},{1,-2},{-1,2},{-1,-2}}
local function square(x,y)
    if x>=1 and x<=8 and y>=1 and y<=8 then return string.char(96+x,48+y) end
end
-- Precompute board geometry once. The same rays drive attacks and moves.
for y=1,8 do
    for x=1,8 do
        local s=square(x,y)
        squares[#squares+1]=s
        file[s],rank[s]=x,y
        rays[s],kings[s],knights[s]={},{},{}
        for i,d in ipairs(directions) do
            local ray={}
            rays[s][i]=ray
            for step=1,7 do
                local dest=square(x+step*d[1],y+step*d[2])
                if not dest then break end
                ray[step]=dest
            end
            kings[s][#kings[s]+1]=ray[1]
            knights[s][#knights[s]+1]=square(x+jumps[i][1],y+jumps[i][2])
        end
        for side,dy in pairs({w=1,b=-1}) do
            local list={}
            list[#list+1]=square(x-1,y+dy)
            list[#list+1]=square(x+1,y+dy)
            captures[side][s]=list
        end
    end
end

local castles={
    g1={right="K",from="e1",rook="h1",via="f1"},c1={right="Q",from="e1",rook="a1",via="d1",extra="b1"},
    g8={right="k",from="e8",rook="h8",via="f8"},c8={right="q",from="e8",rook="a8",via="d8",extra="b8"},
}
local castleTargets={w={"g1","c1"},b={"g8","c8"}}
local rookRights={h1="K",a1="Q",h8="k",a8="q"}
local function kingSquare(board,side)
    local k=king[side]
    for _,s in ipairs(squares) do if board.squares[s]==k then return s end end
end
local function attacked(map,target,by)
    for _,s in ipairs(captures[other[by]][target]) do if map[s]==pawn[by] then return true end end
    for _,s in ipairs(knights[target]) do if map[s]==knight[by] then return true end end
    for _,s in ipairs(kings[target]) do if map[s]==king[by] then return true end end
    for i,ray in ipairs(rays[target]) do
        for _,s in ipairs(ray) do
            local p=map[s]
            if p then
                if owner[p]==by then
                    local kind=p:upper()
                    if kind=="Q" or kind==(i<=4 and "R" or "B") then return true end
                end
                break
            end
        end
    end
    return false
end
function C.InCheck(board,side)
    side=side or board.side
    local s=kingSquare(board,side)
    return s~=nil and attacked(board.squares,s,other[side])
end

-- Try moves on the square map alone. Removing the captured pawn here is
-- essential when an en passant capture would uncover a rook or bishop.
local function movePieces(board,from,to)
    local map=board.squares
    local piece,removed=map[from],map[to]
    local ep,castle
    if piece==pawn[board.side] and to==board.ep and not removed then
        ep=square(file[to],rank[from])
        map[ep]=nil
    elseif piece==king[board.side] and math.abs(file[to]-file[from])==2 then
        castle=castles[to]
        map[castle.via],map[castle.rook]=map[castle.rook],nil
    end
    map[from],map[to]=nil,piece
    return removed,ep,castle
end
local function safe(board,from,to,k)
    local map=board.squares
    local removed,ep,castle=movePieces(board,from,to)
    local ok=not attacked(map,from==k and to or k,other[board.side])
    map[from],map[to]=map[to],removed
    if ep then map[ep]=pawn[other[board.side]] end
    if castle then map[castle.rook],map[castle.via]=map[castle.via],nil end
    return ok
end
local function canCaptureEP(board,from)
    local to=board.ep
    return to and not board.squares[to] and board.squares[square(file[to],rank[from])]==pawn[other[board.side]]
end

local function pieceMoves(board,from,k,moves)
    local map,side=board.squares,board.side
    local piece=map[from]
    if owner[piece]~=side then return end
    local kind=piece:upper()
    local function offer(to)
        if owner[map[to]]==side or map[to]==king[other[side]] or not safe(board,from,to,k) then return end
        local move=from..to
        if kind=="P" and (rank[to]==8 or rank[to]==1) then
            for _,p in ipairs(promotions) do moves[#moves+1]=move..p end
        else
            moves[#moves+1]=move
        end
    end
    if kind=="P" then
        local x,y,dy=file[from],rank[from],side=="w" and 1 or -1
        local one=square(x,y+dy)
        if one and not map[one] then
            offer(one)
            if y==(side=="w" and 2 or 7) then
                local two=square(x,y+dy*2)
                if not map[two] then offer(two) end
            end
        end
        for _,to in ipairs(captures[side][from]) do
            if map[to] or (to==board.ep and canCaptureEP(board,from)) then offer(to) end
        end
    elseif kind=="N" then
        for _,to in ipairs(knights[from]) do offer(to) end
    elseif kind=="K" then
        for _,to in ipairs(kings[from]) do offer(to) end
        for _,to in ipairs(castleTargets[side]) do
            local c=castles[to]
            if from==c.from and board.castling:find(c.right,1,true)
                and map[c.rook]==(side=="w" and "R" or "r")
                and not map[c.via] and not map[to] and not map[c.extra]
                and not attacked(map,from,other[side]) and not attacked(map,c.via,other[side]) then
                offer(to)
            end
        end
    else
        for i=kind=="B" and 5 or 1,kind=="R" and 4 or 8 do
            for _,to in ipairs(rays[from][i]) do
                offer(to)
                if map[to] then break end
            end
        end
    end
end
local function legalMoves(board,from,firstOnly)
    local moves={}
    if board.result then return moves end
    local k=kingSquare(board,board.side)
    if not k then return moves end
    if from~=nil then
        pieceMoves(board,from,k,moves)
    else
        for _,s in ipairs(squares) do
            pieceMoves(board,s,k,moves)
            if firstOnly and #moves>0 then break end
        end
    end
    return moves
end
function C.Moves(board,from)
    return legalMoves(board,from,false)
end

-- Repetition depends on actual move rights. An en passant target matters
-- only if at least one pawn could legally use it in this position.
function C.Position(board)
    local parts={board.side,board.castling,"-"}
    if board.ep then
        for _,from in ipairs(captures[other[board.side]][board.ep]) do
            if board.squares[from]==pawn[board.side] and canCaptureEP(board,from)
                and safe(board,from,board.ep,kingSquare(board,board.side)) then
                parts[3]=board.ep
                break
            end
        end
    end
    for _,s in ipairs(squares) do parts[#parts+1]=board.squares[s] or "." end
    return table.concat(parts)
end
local function deadMaterial(map)
    local knightsLeft,bishopColor=0,nil
    for s,piece in pairs(map) do
        local p=piece:upper()
        if p=="R" or p=="Q" or p=="P" then return false end
        if p=="N" then knightsLeft=knightsLeft+1 end
        if p=="B" then
            local color=(file[s]+rank[s])%2
            if bishopColor and color~=bishopColor then return false end
            bishopColor=color
        end
    end
    return knightsLeft==0 or (knightsLeft==1 and not bishopColor)
end
function C.New()
    local board={side="w",squares={},castling="KQkq",halfmove=0,ply=0,seen={}}
    local pieces="RNBQKBNR"
    for x=1,8 do
        board.squares[square(x,1)]=pieces:sub(x,x)
        board.squares[square(x,2)]="P"
        board.squares[square(x,7)]="p"
        board.squares[square(x,8)]=pieces:sub(x,x):lower()
    end
    board.seen[C.Position(board)]=1
    return board
end

function C.Play(board,move)
    if board.result or type(move)~="string" or not move:match("^[a-h][1-8][a-h][1-8][qrbn]?$") then return nil end
    local from,to=move:sub(1,2),move:sub(3,4)
    local found=false
    for _,legal in ipairs(C.Moves(board,from)) do if move==legal then found=true;break end end
    if not found then return nil end
    local piece=board.squares[from]
    local rights=board.castling
    local removed=movePieces(board,from,to)
    if #move==5 then
        local promotion=move:sub(5)
        board.squares[to]=board.side=="w" and promotion:upper() or promotion
    end
    if piece==king[board.side] then
        board.castling=board.castling:gsub(board.side=="w" and "[KQ]" or "[kq]","")
    end
    if rookRights[from] then board.castling=board.castling:gsub(rookRights[from],"") end
    if rookRights[to] then board.castling=board.castling:gsub(rookRights[to],"") end
    local pawnMove=piece==pawn[board.side]
    board.ep=nil
    if pawnMove and math.abs(rank[to]-rank[from])==2 then board.ep=square(file[from],(rank[from]+rank[to])/2) end
    board.halfmove=(pawnMove or removed) and 0 or board.halfmove+1
    board.side,board.last,board.ply=other[board.side],move,board.ply+1
    -- Older positions are unreachable after an irreversible change.
    if board.halfmove==0 or board.castling~=rights then board.seen={} end
    local key=C.Position(board)
    board.seen[key]=(board.seen[key] or 0)+1
    if #legalMoves(board,nil,true)==0 then
        if C.InCheck(board) then
            board.result,board.reason=board.side=="w" and "0-1" or "1-0","checkmate"
            return true
        end
        board.reason="stalemate"
    elseif deadMaterial(board.squares) then board.reason="material"
    elseif board.seen[key]>=3 then board.reason="repetition"
    elseif board.halfmove>=100 then board.reason="fifty" end
    if board.reason then board.result="1/2-1/2" end
    return true
end
