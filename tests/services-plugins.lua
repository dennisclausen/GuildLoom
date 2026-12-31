-- Exercise real module switches, saved records, service pages and live tasks.
-- Core chat, guild access, the roster and appointments must stay independent.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local world,setup,login=assert(loadfile("tests/access.lua"))("benchmark")
local author,reader=setup(2,"module switches")
local a,b=author.ns,reader.ns
local f,s,network=a.Features,a.Services,a.Network
local function toggle(ns,id,active)
    assert(ns.Plugins:SetEnabled(id,active),id)
    assert(ns.Plugins:IsEnabled(id)==active,id)
end
author.e.GetGuildInfo=function() return author.guild,"Guild Master",0 end
world:Advance(14)
check(a.Access:Peer(reader.full) and b.Access:Peer(author.full),"authenticated peers")

-- Previously stored rows are hidden, never discarded on deactivation.
local application=assert(f:Apply(author.guild,"Local note","Tank"))
assert(f:Decide(application.id,"accepted",""))
local entry=assert(f:Book(150,"Repairs",""))
toggle(a,"management",false)
check(not f:CanBook() and not f:CanInvite() and not f:Invite(reader.full),"no management actions")
check(not f:Book(100,"Hidden","") and not f:Apply(author.guild,"","Tank"),"no writes while disabled")
check(not f:Find(entry.id) and not f:Find(application.id) and #f:Applications()==0 and f:LedgerBalance()==0,"no hidden data exposed")
assert(f:Reconfigure())
check(f.store[entry.id] and f.store[application.id],"saving and reloading retains disabled records")
toggle(a,"management",true)
check(f:LedgerBalance()==150 and f:ApplicationState(application.id)=="accepted","local records restored")

-- A pending scan must not run even across a quick disable/enable cycle.
local timer,scans=nil,0
author.e.C_Timer.After=function(_,fn) timer=fn end
author.e.GetNumTradeSkills=function() scans=scans+1;return 1 end
author.e.GetTradeSkillLine=function() return "Alchemy" end
author.e.GetTradeSkillInfo=function() return "Potion","optimal" end
network:OnEvent("TRADE_SKILL_SHOW")
local late=assert(timer)
timer=nil
toggle(a,"craft",false)
network:OnEvent("TRADE_SKILL_SHOW")
check(not timer and not network:Scan() and not network:PublishRecipes("Alchemy"),"no passive or active profession work")
check(not f:OfferCraft("Alchemy","Potion") and #network:RecipeRows()==0,"craft actions unavailable")
check(a.Access:Can("craft") and a.ChatGuard:Channel("trade"),"trade chat still authorized")
toggle(a,"craft",true)
late()
check(scans==0,"pending callback invalidated")
check(network:Scan() and scans==1 and #network:RecipeRows()==1,"scanning resumes on demand")
author.e.C_Timer.After=nil

local recipe=assert(f:OfferCraft("Alchemy",string.rep("x",234)))
local notice=assert(f:PostNotice("Keep this notice"))
s:Work()
local frames=s.frames
-- The first fragment is allowed. Disabling must cancel the rest without
-- dropping another feature's packet or stalling the page acknowledgement.
s:Reply(reader.full,"WHISPER","mixed",1)
s:Work()
check(s.frames>frames,"catch-up page queued")
for _=1,frames do
    if s.queue[1] and s.queue[1].record.kind=="CRAFT" then break end
    s:Pump()
end
s:Pump()
check(s.queue[1] and s.queue[1].index==2,"first craft fragment sent")
toggle(a,"craft",false)
check(s.frames<frames and s.frames>0,"only craft batches purged")
check(not s:Publish(recipe) and not s:QueueRecord(assert(s.Codec.Encode(recipe)),{target=reader.full,distribution="WHISPER"},"0"),"direct publishing and replay blocked")
check(not f:Find(recipe.id) and not f:Delete(recipe.id) and not f:Update(recipe.id,{"Alchemy","hidden"}),"saved offer cannot be changed")
world:Advance(12)
local expected
for _,m in ipairs(world.sent) do
    if m.sender==author.full and m.prefix==s.PREFIX then
        local p=s:DecodePacket(m.data)
        if p and p[3]=="P" and p[4]=="mixed" then expected=tonumber(p[7]) end
    end
end
check(expected==1 and b.Features:Find(notice.id) and not b.Features.store[recipe.id],"mixed page counts only delivered records")
check(not b.Features.store[entry.id] and not b.Features.store[application.id],"management data stays local")
local authorKey="WHISPER:"..author.full:lower()
assert(b.Services:Request({name=author.full,distribution="WHISPER"},11,"A"))
world:Advance(3)
check(not b.Services.requests[authorKey],"a cursor beyond the new end closes after a module switch")
toggle(a,"craft",true)
check(f:Find(recipe.id) and #network:RecipeRows()==2,"cached scan and offer restored")

-- Disabled inbound rows count for pagination but never reach storage.
toggle(b,"craft",false)
for i=1,10 do assert(f:OfferCraft("Alchemy","Formula "..i)) end
local later=assert(f:PostNotice("Second page"))
s.tasks={};s.replay=nil;s.replayDirty=false
assert(b.Services:Request({name=author.full,distribution="WHISPER"},1,"A"))
world:Advance(26)
check(b.Features:Find(later.id) and not b.Features.store[recipe.id],"muted first page does not block later pages")
toggle(b,"craft",true)
world:Advance(25)
check(#b.Features:List("CRAFT")==11,"missing recipes recovered from their author")

local poll=assert(f:CreatePoll("Where?",{"OG","UC"},60))
assert(f:CastVote(poll.id,1))
toggle(a,"polls",false)
check(not f:Find(poll.id) and f:PollResults(poll.id).total==0 and not f:CastVote(poll.id,2),"poll and vote switch together")
check(not f:CreatePoll("Hidden",{"A","B"},30),"cannot create a disabled poll")
local event=assert(f:AddEvent("Raid","Tomorrow","OG"))
toggle(a,"games",false)
local office=assert(f:AssignOffice(author.full,"Raid lead"))
check(not f:Create("GAME",{"test","Draw","test"}),"local game results disabled")
world:Advance(10)
check(b.Features:Find(event.id) and b.Features:Find(office.id) and not b.Features.store[poll.id],"events and offices unaffected by disabled polls and games")
toggle(a,"polls",true)
check(f:PollResults(poll.id).total==1,"saved vote retained")

author.e.C_Map={GetBestMapForUnit=function() return 1413 end,GetPlayerMapPosition=function() return {x=.3,y=.4} end}
assert(network:SendPoint(true))
local pin=assert(network:Points()[1])
toggle(a,"pvp",false)
check(not network:SendPoint(true) and not network:Waypoint(pin) and not next(network.points),"pins and actions removed")
world:Advance(16)
check(#b.Network:Points()==0 and not network:SendPoint(false),"queued help suppressed and sending remains disabled after cooldown")
check(#a.Activities:ZoneGroups("")>0,"roster zones remain available")
toggle(a,"pvp",true)
check(#network:Points()==0,"stale pins do not reappear")
toggle(b,"pvp",false)
assert(network:SendPoint(true))
world:Advance(8)
check(not next(b.Network.points),"no incoming pins stored while disabled")

-- WoW can omit entire child addons independently of GuildLoom's saved switch.
local disabled={craft=true,pvp=true,management=true,polls=true}
local bare=login(author.name,author.guild,author:logout(),nil,false,nil,nil,nil,nil,disabled)
local n=bare.ns
check(n.Access:Active() and n.Access:Can("craft") and n.Features:Find(event.id),"core membership and calendar survive absent children")
check(not n.Features:Find(recipe.id) and not n.Features:OfferCraft("Alchemy","New") and not n.Network:Scan(),"no crafting if WoW skipped the addon")
check(not n.Features:Find(entry.id) and not n.Features:Find(application.id) and not n.Features:Find(poll.id),"unloaded children hide their data")
check(not n.Network:SendPoint(true) and not n.Plugins:SetEnabled("pvp",true),"local switch cannot start an unloaded native module")
bare:loadChild("craft")
check(n.Features:Find(recipe.id) and not n.Features:Find(entry.id),"late native activation only opens its own records")
local restored=login(author.name,author.guild,bare:logout())
check(restored.ns.Features:LedgerBalance()==150 and restored.ns.Features:PollResults(poll.id).total==1,
    "native toggles do not overwrite saved preferences or disabled records")
print("Bundled plugin services: "..checks.." checks passed (offline)")
