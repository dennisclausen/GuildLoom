-- Real 0.4 startup, Access challenges, chat mocks, authenticated direct
-- transfer, optional guildless login, service sync and repeated revalidation.
local function probe(n,twink,third)
    local world,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
    local a,b,code=setup(n,n)
    local clients={a,b}
    if third then
        local c=login("Story Extra","stories",nil,a.roster)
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
    for i=1,300 do
        if i==76 then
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
        if not delay and s and i>75 then
            for _,r in ipairs(s.rows) do if r.zone=="Orgrimmar" and r.name=="Garden "..n.."-TestRealm" then delay=i-75 end end
        end
    end
    print(string.format("GL4 2 x %d, %d clients: first=%s zone=%s peakqueue=%d packets=%d",n,#clients,tostring(ready),tostring(delay),maxqueue,#world.sent))
    assert(ready and ready<75 and delay and delay<60,"auth or change failed")
end
probe(20,false,false)
probe(400,false,false)
probe(250,true,true)
