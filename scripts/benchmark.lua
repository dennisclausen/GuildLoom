-- Run from the repository root with Lua 5.1. Same scenarios as the initial
-- 0.2.0 comparison, now counting GL4 verification and roster whispers together.
local worldNew,row=assert(loadfile("tests/transport.lua"))("benchmark")
local function probe(k, n, change, clients)
    clients=clients or 1
    local world=worldNew(true)
    local guilds={"stories", "ZDF Fernsehgarten"}
    if k==3 then guilds[3]="Third" end
    for i,g in ipairs(guilds) do
        local roster={}
        for j=1,n do roster[j]=row("Person"..i.." Character"..j) end
        for j=1,clients do world:Add(roster[j].name,g,roster,{}, {guilds=guilds}) end
    end
    local ready, prev, gaps, fullSeconds, high = nil, false, 0, 0, 0
    local arrival
    world:Start()
    for _,c in ipairs(world.clients) do assert(c.ns.Access:Active(), "benchmark requires GL4 membership") end
    for i=1,300 do
        if clients>1 and i%18==0 then
            world.clients[1].roster[n].zone="Thunder Bluff "..i
            for j=1,clients do world.clients[j].ns.Transport:OnEvent("GUILD_ROSTER_UPDATE") end
        elseif change and i==change+1 then
            local source=world.clients[1]
            source.roster[n].zone="Thunder Bluff"
            source.ns.Transport:OnEvent("GUILD_ROSTER_UPDATE")
        end
        world:Advance(1)
        local readyNow = true
        for _,c in ipairs(world.clients) do
            high=math.max(high,c.ns.Transport.queuedFrames or 0)
            for _,g in ipairs(guilds) do
                local s = c.ns.Model.snapshots[g:lower()]
                if not s or world.now-s.time>=c.ns.Model.TTL or #s.rows~=n then readyNow=false end
                if change and i>change and not arrival and c==world.clients[2] and g=="stories" and s and
                   world.now-s.time<c.ns.Model.TTL and s.rows[n] then
                    for _,member in ipairs(s.rows) do
                        if member.name==world.clients[1].roster[n].name.."-TestRealm" and member.zone=="Thunder Bluff" then
                            arrival=i
                            break
                        end
                    end
                end
            end
        end
        if readyNow then ready=ready or i; fullSeconds=fullSeconds+1 end
        if prev and not readyNow then gaps=gaps+1 end
        prev=readyNow
    end
    assert(ready, "no complete roster")
    if change then
        assert(arrival,"zone update never arrived")
        assert(arrival-change<=5,"zone update took more than five simulated seconds")
        print("zone change",k,n,change,"delay (s)",arrival and arrival-change)
    else
        assert(gaps==0,"fresh roster expired")
        assert(ready<60,"first roster took at least one minute")
        print(string.format("%d x %d (%d clients per guild): first=%s complete=%d/300 gaps=%d peakqueue=%d packets=%d",k,n,clients,tostring(ready),fullSeconds,gaps,high,#world.sent))
    end
end
for _,pair in ipairs({{2,20},{2,100},{2,250},{2,400},{2,500},{3,100},{3,250}}) do probe(pair[1], pair[2]) end
for _,n in ipairs({20,100,250,400}) do probe(2,n,75) end
probe(2,400,nil,3)
probe(3,250,nil,3)
