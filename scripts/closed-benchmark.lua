-- Real 0.4 startup, Access challenges, chat mocks, authenticated direct
-- transfer, optional guildless login, service sync and repeated revalidation.
local function probe(n,twink,third,reporters)
    local world,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
    local a,b,code=setup(n,n)
    local clients={a,b}
    if third then
        local c=login("Story Extra","stories",nil,a.roster)
        assert(c.ns.Access:Join(code))
        clients[#clients+1]=c
    end
    for i=2,reporters or 1 do
        local c=login(a.roster[i],a.guild,nil,a.roster)
        assert(c.ns.Access:Join(code))
        clients[#clients+1]=c
    end
    if twink then
        local alt=login("Wanderer",nil)
        assert(alt.ns.Access:Join(assert(a.ns.Access:Invite("personal",alt.full))))
        clients[#clients+1]=alt
    end
    local ready,delay,maxqueue=nil,nil,0
    local function present(c)
        local m=c.ns.Model
        local s=m.snapshots["stories"]
        local z=m.snapshots["zdf fernsehgarten"]
        return s and z and #s.rows==n and #z.rows==n and
            world.time-s.time<m.TTL and world.time-z.time<m.TTL and
            (not twink or m.individuals["wanderer-testrealm"])
    end
    local change=reporters and 175 or 75
    for i=1,300 do
        if i==change+1 then
            b.zones={[n]="Orgrimmar"}
            b:event("GUILD_ROSTER_UPDATE")
        end
        world:Advance(1)
        local complete=true
        for _,c in ipairs(clients) do
            if not present(c) then complete=false end
            maxqueue=math.max(maxqueue,c.ns.Transport.queuedFrames or 0)
        end
        if ready then assert(complete,"authenticated list interrupted") end
        if complete and not ready then ready=i end
        local s=a.ns.Model.snapshots["zdf fernsehgarten"]
        if not delay and s and i>change then
            for _,r in ipairs(s.rows) do if r.zone=="Orgrimmar" and r.name=="Garden "..n.."-TestRealm" then delay=i-change end end
        end
    end
    print(string.format("GL4 2 x %d, %d clients: first=%s zone=%s peakqueue=%d packets=%d",n,#clients,tostring(ready),tostring(delay),maxqueue,#world.sent))
    assert(ready and ready<change and delay and delay<60,"auth or change failed")
    -- In this loss-free run every client can share roster data. Revalidation
    -- must not repeat the optional version announcement on every heartbeat.
    local versions=0
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLA4" and m.data:find("|version|",1,true) then versions=versions+1 end
    end
    for _,viewer in ipairs(clients) do
        for _,peer in ipairs(clients) do
            if peer~=viewer then
                local active,version=viewer.ns.Access:AddonStatus(peer.full)
                assert(active and version==peer.ns.VERSION,"missing or incorrect peer version")
            end
        end
    end
    assert(versions==#clients*(#clients-1),"expected one version report per directed connection")
    print(string.format("GL4 client version reports=%d",versions))
    if reporters then
        local packets,repairs=0,0
        for _,m in ipairs(world.sent) do
            if m.prefix=="GLM4" then
                packets=packets+1
                if assert(a.ns.Protocol.Decode(m.data)).kind=="Q" then repairs=repairs+1 end
            end
        end
        print(string.format("GL4 roster packets=%d repairs=%d",packets,repairs))
        assert(maxqueue<300 and repairs<10 and packets<3000,"reporter backlog or repair storm")
        for _,c in ipairs(clients) do
            local found=false
            for _,r in ipairs(c.ns.Model.snapshots["zdf fernsehgarten"].rows) do
                if r.name=="Garden "..n.."-TestRealm" and r.zone=="Orgrimmar" then found=true end
            end
            assert(found,"a later recipient never caught up")
        end
    end
end
probe(20,false,false)
probe(400,false,false)
probe(250,true,true)
-- Asymmetric fan-out. The sole garden reporter must reach all twelve
-- recipients even while they compete to report their own guild back to it.
probe(500,false,false,12)
