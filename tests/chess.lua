-- Engine-only tests. The board and history belong to a single match.
local ns={}
local f=assert(loadfile("GuildLoom_Games/Chess.lua"))
local old=GuildLoom_BundledPlugin
GuildLoom_BundledPlugin=function() return ns end
f("GuildLoom_Games",{})
GuildLoom_BundledPlugin=old
local C=ns.Chess
local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local function play(b,line)
    for move in line:gmatch("%S+") do assert(C.Play(b,move),"unexpected illegal move "..move) end
    return b
end
local function position(pieces,side,rights,ep)
    local b=C.New()
    b.squares,b.side,b.castling,b.ep=pieces,side or "w",rights or "",ep
    b.seen={[C.Position(b)]=1}
    return b
end
local function has(b,move)
    for _,m in ipairs(C.Moves(b,move:sub(1,2))) do if m==move then return true end end
    return false
end
local function state(b)
    local counts={}
    for k,n in pairs(b.seen) do counts[#counts+1]=k.."="..n end
    table.sort(counts)
    return table.concat({C.Position(b),b.ply,b.halfmove,b.last or "",b.ep or "",b.result or "",
        b.reason or "",table.concat(counts,";")},"/")
end
local function illegal(b,move)
    local before=state(b)
    check(C.Play(b,move)==nil and state(b)==before,"rejected moves cannot alter the game: "..tostring(move))
end
local function copy(t)
    local out={}
    for k,v in pairs(t) do out[k]=type(v)=="table" and copy(v) or v end
    return out
end
local function perft(board,depth)
    local all=C.Moves(board)
    if depth==1 then return #all end
    local total=0
    for _,move in ipairs(all) do
        local branch=copy(board)
        assert(C.Play(branch,move),"move generator and validator disagree on "..move)
        total=total+perft(branch,depth-1)
    end
    return total
end

do
    local b=C.New()
    local before=state(b)
    check(b.side=="w" and b.squares.d1=="Q" and b.squares.e8=="k" and b.ply==0,"initial placement")
    check(perft(b,1)==20 and perft(b,2)==400 and perft(b,3)==8902,"starting position move tree")
    check(#C.Moves(b,"a2")==2 and #C.Moves(b,"e7")==0 and #C.Moves(b,"e1")==0,"only legal sources")
    check(before==state(b),"move previews leave the board unchanged")
    for _,m in ipairs({"e2e4q","e2e5","e1g1","a7a5","a1a4","a2a2","e2e4 ","E2E4","i2i3","",false,{},13}) do
        illegal(b,m)
    end
    illegal(b,nil)
    play(b,"e2e4")
    check(b.last=="e2e4" and b.ep=="e3" and b.side=="b" and b.ply==1,"turn advances on a legal move")
    local noTarget=copy(b)
    noTarget.ep=nil
    check(C.Position(b)==C.Position(noTarget),"non-capturable target does not break repetition")
    illegal(b,"e4e5")
    check(state(C.New())==before,"another match is independent")
end

do
    -- Kiwipete includes both castling directions and several pins.
    local b=position({a8="r",e8="k",h8="r",a7="p",c7="p",d7="p",e7="q",f7="p",g7="b",
        a6="b",b6="n",e6="p",f6="n",g6="p",d5="P",e5="N",b4="p",e4="P",c3="N",f3="Q",h3="p",
        a2="P",b2="P",c2="P",d2="B",e2="B",f2="P",g2="P",h2="P",a1="R",e1="K",h1="R"},"w","KQkq")
    check(perft(b,1)==48 and perft(b,2)==2039,"Kiwipete move tree")
    local endgame=position({c7="p",d6="p",a5="K",b5="P",h5="r",b4="R",f4="p",h4="k",e2="P",g2="P"})
    check(perft(endgame,1)==14 and perft(endgame,2)==191 and perft(endgame,3)==2812,"rook endgame move tree")
end

do
    local b=position({e1="K",a1="R",h1="R",e8="k",a8="r",h8="r"},"w","KQkq")
    local initial=state(b)
    check(has(b,"e1g1") and has(b,"e1c1") and state(b)==initial,"preview both flanks without moving either rook")
    play(b,"e1g1 e8c8")
    check(b.squares.g1=="K" and b.squares.f1=="R" and not b.squares.h1,"white short castle")
    check(b.squares.c8=="k" and b.squares.d8=="r" and not b.squares.a8 and b.castling=="","black long castle")
    b=position({e1="K",h1="R",e8="k",h8="r"},"w","Kk")
    play(b,"h1h8")
    check(b.castling=="","capturing the opposing rook removes both rights")
    b=position({e1="K",h1="R",e8="k",a8="r"},"w","K")
    local first=C.Position(b)
    play(b,"h1h2 a8a7 h2h1 a7a8")
    check(not has(b,"e1g1") and first~=C.Position(b),"returning a rook cannot restore castling rights")
    for _,square in ipairs({"e8","f8","g8"}) do
        illegal(position({a8="k",e1="K",h1="R",[square]="r"},"w","K"),"e1g1")
    end
    illegal(position({a8="k",e1="K",a1="R",b1="N"},"w","Q"),"e1c1")
    illegal(position({a8="k",e1="K"},"w","K"),"e1g1")
    check(has(position({h8="k",e1="K",a1="R",b8="r"},"w","Q"),"e1c1"),
        "an attack on the rook's path alone does not prevent castling")
end

do
    local b=play(C.New(),"e2e4 a7a6 e4e5 d7d5")
    local ignored=copy(b)
    ignored.ep=nil
    check(has(b,"e5d6") and C.Position(b)~=C.Position(ignored),"available en passant changes position identity")
    local late=play(copy(b),"d2d3 h7h6")
    illegal(late,"e5d6")
    play(b,"e5d6")
    check(not b.squares.d5 and b.squares.d6=="P" and b.halfmove==0 and not b.ep,"white en passant")
    b=play(C.New(),"a2a3 e7e5 a3a4 e5e4 d2d4 e4d3")
    check(b.squares.d3=="p" and not b.squares.d4,"black en passant")
    b=position({a5="K",b5="P",c5="p",h5="r",e8="k"},"w","","c6")
    illegal(b,"b5c6")
    local pinned=C.Position(b)
    b.ep=nil
    check(pinned==C.Position(b),"pinned en passant cannot change repetition rights")
end

do
    local b=position({h1="K",a7="P",h8="k",b8="r"})
    check(#C.Moves(b,"a7")==8,"four promotions for a push and four for a capture")
    for _,suffix in ipairs({"q","r","b","n"}) do
        local moved=play(copy(b),"a7b8"..suffix)
        check(moved.squares.b8==suffix:upper() and moved.last=="a7b8"..suffix,"promotion to "..suffix)
    end
    for _,bad in ipairs({"a7a8","a7a8k","a7a8Q","a7a8p"}) do illegal(b,bad) end
    b=position({a1="K",h2="p",e8="k"},"b")
    play(b,"h2h1n")
    check(b.squares.h1=="n" and b.reason=="material","black underpromotion")
end

do
    local b=position({e1="K",e2="R",e8="r",a8="k"})
    illegal(b,"e2f2")
    check(has(b,"e2e8"),"a pinned rook may capture its attacker")
    illegal(position({d1="K",f2="k"}),"d1e1")
    b=play(C.New(),"f2f3 e7e5 g2g4 d8h4")
    check(b.result=="0-1" and b.reason=="checkmate" and C.InCheck(b,"w") and not C.InCheck(b,"b"),"black mates")
    check(#C.Moves(b)==0,"a finished game offers no moves")
    illegal(b,"a2a3")
    b=position({f6="K",g6="Q",h8="k"})
    b.halfmove=99
    play(b,"g6g7")
    check(b.result=="1-0" and b.reason=="checkmate","mate takes precedence over the move clock")
    b=play(position({f7="K",g5="Q",h8="k"}),"g5g6")
    check(b.result=="1/2-1/2" and b.reason=="stalemate" and not C.InCheck(b),"stalemate")
end

do
    local b=play(C.New(),"g1f3 g8f6 f3g1 f6g8")
    check(not b.result,"two occurrences leave the game active")
    play(b,"g1f3 g8f6 f3g1 f6g8")
    check(b.result=="1/2-1/2" and b.reason=="repetition","automatic threefold repetition")
    illegal(b,"e2e4")
    b=C.New()
    b.halfmove=99
    check(play(copy(b),"e2e3").halfmove==0,"pawn move resets the halfmove clock")
    play(b,"g1f3")
    check(b.result=="1/2-1/2" and b.reason=="fifty","automatic fifty-move draw")
    b=position({e1="K",b1="R",b2="p",e8="k"})
    b.halfmove=99
    play(b,"b1b2")
    check(b.halfmove==0 and not b.result,"capture resets the halfmove clock")
    for _,extra in ipairs({{},{c1="B"},{b1="N"},{c1="B",f8="b"}}) do
        extra.e1,extra.e8="K","k"
        b=play(position(extra),"e1d1")
        check(b.result=="1/2-1/2" and b.reason=="material","dead material")
    end
    for _,extra in ipairs({{b1="N",g1="N"},{c1="B",g8="b"},{c1="B",b1="N"}}) do
        extra.e1,extra.e8="K","k"
        b=play(position(extra),"e1d1")
        check(not b.result,"positions allowing a possible mate stay playable")
    end
end

print("Chess engine: "..checks.." checks passed")
