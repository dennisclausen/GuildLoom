-- Local Lua 5.1 simulation. Retained memory covers the entire fixture and all
-- four simulated clients together. Clear the packet log before each sample.
local w,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
local a,b,code=setup(100,50)
local c=login("Story 2","stories",nil,a.roster)
local d=login("Garden 2","ZDF Fernsehgarten",nil,b.roster)
for _,cl in ipairs({c,d}) do assert(cl.ns.Access:Join(code)) end
local peak,interrupts=0,0
for i=1,360 do
    if i%60==10 then c.locked=true elseif i%60==13 then c.locked=false end
    if i%12==0 then
        b.zones={[95]=i%24==0 and "Westfall" or "Durotar"}
        b:event("GUILD_ROSTER_UPDATE")
    end
    w:Advance(10)
    if i>6 then
        for _,cl in ipairs(w.clients) do
            if cl.ns.Model:Summary().online~=200 then interrupts=interrupts+1 end
            peak=math.max(peak,cl.ns.Transport.queuedFrames)
        end
    end
    w.sent={}
    if i%60==0 then
        collectgarbage("collect")
        print(string.format("%dm %.0f KiB, incomplete client samples=%d, peak queue after warmup=%d",i/6,collectgarbage("count"),interrupts,peak))
    end
end
assert(interrupts==0,"an authenticated roster became incomplete after warmup")
for _,cl in ipairs(w.clients) do assert(cl.ns.Model:Summary().online==200) end
