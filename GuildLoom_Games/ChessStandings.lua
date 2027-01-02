-- Aggregate results only. The transport supplies the verified character,
-- membership main and guild. A packet never gets to name the ranked player.
local addon=...
if not GuildLoom_BundledPlugin then return end
local ns=GuildLoom_BundledPlugin(addon)
if not ns then return end
local A=ns.Access
local S={}
ns.ChessStandings=S

local MAX_PLAYERS=2000
local function enabled()
    return A:Can("other") and (not ns.ChessMatch or ns.ChessMatch:Enabled())
end
local function total(p)
    return p.wins+p.losses+p.draws
end
local function count(n,limit)
    return type(n)=="number" and n>=0 and n<=limit and n==math.floor(n)
end
local function valid(p)
    return type(p)=="table" and count(p.elo,9999) and count(p.wins,1e8)
        and count(p.losses,1e8) and count(p.draws,1e8) and total(p)>0
end
local function eligible(p,direction)
    return p and p.chess~=false and enabled() and A:PeerCan(p.name,"other")
        and (not ns.Plugins or not ns.Plugins.Permitted or ns.Plugins:Permitted("games",p.name))
        and p.main:lower()~=A.account.main:lower() and ns:Allows(p.home,"other",direction)
end
local function changed()
    local view=ns.ChessStandingsUI
    if view and view.window and view.window:IsShown() then ns:DataChanged() end
end

function S:OnResult()
    if not enabled() then return end
    for _,p in pairs(A.online) do
        if eligible(p,"send") then p.scorePending=true end
    end
    changed()
end
function S:OnConnect(p)
    if valid(A.account.chess) and eligible(p,"send") then p.scorePending=true end
end

-- Use the existing paced GL4 queue. Serialize at dispatch time so a delayed
-- update cannot publish a stale score or bypass a change in permissions.
function S:Queue(p)
    if not eligible(p,"send") or not valid(A.account.chess) or A:Queue(p.name,{"E",A.account.id}) then
        p.scorePending=nil
    end
end
function S:Packet(p)
    if not eligible(p,"send") then return end
    local v=A.account.chess
    if valid(v) then return table.concat({"E",A.account.id,v.elo,v.wins,v.losses,v.draws},"|") end
end

function S:Receive(p,f)
    if #f~=6 or not eligible(p,"receive") then return end
    for i=3,6 do
        if #f[i]>9 or not f[i]:match("^%d+$") then return end
    end
    local score={name=p.main,sender=p.name,guild=p.home,elo=tonumber(f[3]),wins=tonumber(f[4]),
        losses=tonumber(f[5]),draws=tonumber(f[6])}
    if not valid(score) then return end
    local a=A.account
    if type(a.chessStandings)~="table" then a.chessStandings={} end
    local cache,key=a.chessStandings,p.main:lower()
    local old=cache[key]
    if valid(old) then
        -- A character switch repeats the same cumulative counters. Never
        -- add two snapshots together or let delayed traffic rewind them.
        if score.wins<old.wins or score.draws<old.draws or score.losses<old.losses then return end
        if total(score)==total(old) and (score.elo~=old.elo or
            (score.guild==old.guild and score.sender==old.sender)) then return end
    elseif not old then
        local n=0
        for _ in pairs(cache) do n=n+1;if n>=MAX_PLAYERS then return end end
    end
    cache[key]=score
    changed()
end

local function add(rows,name,p,mine)
    rows[#rows+1]={name=name,elo=p.elo,wins=p.wins,losses=p.losses,draws=p.draws,mine=mine}
end
function S:Rows()
    local rows={}
    if not enabled() then return rows end
    local a=A.account
    if valid(a.chess) then add(rows,a.main,a.chess,true) end
    if type(a.chessStandings)=="table" and ns.db.shareRoster then
        for key,p in pairs(a.chessStandings) do
            if valid(p) and type(p.name)=="string" and p.name:lower()==key and ns:CanonicalName(p.name)==p.name
                and key~=a.main:lower() and not a.blocked[key] and type(p.sender)=="string"
                and not a.blocked[p.sender:lower()] and type(p.guild)=="string" and ns:Allows(p.guild,"other","receive") then
                add(rows,p.name,p,false)
            end
        end
    end
    table.sort(rows,function(x,y)
        if x.elo==y.elo then return x.name:lower()<y.name:lower() end
        return x.elo>y.elo
    end)
    for i,row in ipairs(rows) do
        row.rank=i>1 and rows[i-1].elo==row.elo and rows[i-1].rank or i
    end
    return rows
end
