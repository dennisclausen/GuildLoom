-- Feature enforcement is checked separately from rank packet delivery.
-- Apply the exact saved snapshot on both sides to exercise actions while
-- controls, saved entries and service queues are already live.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local owner=login("Mira North","stories",nil,nil,true)
local player=login("Aria East","ZDF Fernsehgarten",nil,nil,true)
local a,b=owner.ns,player.ns
assert(a.Access:Create(a.db.label,a.db.guilds,a.Crypto.SHA256("offline rank gates")))
assert(b.Access:Join(assert(a.Access:Invite("member"))))
world:Advance(14)
local r,f,p=a.Ranks,b.Features,b.Plugins
local function copy()
    b.Ranks:Use(assert(b.Ranks:Validate(r.policy)))
    b.Ranks:Refresh()
end
local _,_,id=r:Create("Archivist")
assert(id)
local function set(changes)
    local draft=a.Copy(r.byID[id])
    for key,value in pairs(changes) do
        assert(draft.permissions[key]~=nil,key)
        draft.permissions[key]=value
    end
    assert(r:Save(id,draft))
    copy()
end
assert(r:Assign(player.full,id))
copy()
local guild=player.guild
local function guildRank(rank)
    player.e.GetGuildInfo=function() return guild,"Member",rank end
end
guildRank(0)
check(not f:CanManage() and not f:AssignOffice(owner.full,"Guild master"),"WoW rank zero cannot override network title permissions")
guildRank(9)
player.e.CanGuildInvite=function() return false end
set({offices=true,invite=true})
local office=assert(f:AssignOffice(owner.full,"Raid caller"))
check(f:CanManage() and not f:CanInvite() and not f:Invite("New Friend"),"low WoW rank may assign a title without acquiring native invite rights")
local candidate=assert(f:AddCandidate("New Friend",guild,"Private note","Tank"))
check(f:Decide(candidate.id,"accepted","") and not f:CanInvite(guild),"network recruiters can record a decision independently of native invitations")
check(not b.Loot:Can("publish"),"invitation privileges do not permit publishing loot snapshots")
local entry=assert(f:Book(125,"Repairs"))
local authored=assert(f:PostNotice("Original"))
local event=assert(a.Features:AddEvent("Raid","Friday","OG"))
local group=assert(a.Features:PostGroup("need","Raid","",10,30,""))
local poll=assert(a.Features:CreatePoll("Night?",{"Friday","Saturday"},45))
local offer=assert(a.Features:OfferCraft("Alchemy","Mana potion"))
world:Advance(35)
check(a.Features:Find(office.id) and a.Features:Find(authored.id),"a permitted author reaches a second guild")
check(f:Find(event.id) and f:Find(group.id) and f:Find(poll.id) and f:Find(offer.id),"shared entries visible to an authorized reader")
local queued=assert(f:PostNotice("Queued"))
b.Services:Work()
set({ledger=false,offices=false,notices=false,events=false,groups=false,polls=false,craft=false,pvp=false})
check(not f:CanBook() and not f:Book(200,"Denied") and not f:Delete(entry.id)
    and f:LedgerBalance()==125,"ledger read survives write revocation")
check(not f:CanManage() and not f:AssignOffice(owner.full,"Denied") and not f:Update(office.id,{owner.full,"Denied"}),
    "title revocation blocks assignment and editing")
check(not f:PostNotice("Denied") and not f:Delete(authored.id) and not b.Services:Publish(queued),
    "notice permissions cover direct and replay publication")
check(not a.Features:Find(authored.id) and not a.Features:Find(office.id) and not a.Features:Receive(queued,"reported",player.full),
    "receivers stop displaying and accepting unauthorized data")
check(not f:AddEvent("Denied","Friday","OG") and f:RespondEvent(event.id,"yes","Tank",""),"signup without event creation")
check(not f:PostGroup("looking","Raid","",1,15,"") and f:RequestGroup(group.id,"Tank",""),"application without listing rights")
check(not f:CreatePoll("Denied",{"Yes","No"},30) and f:CastVote(poll.id,1),"voting without poll creation")
b.Network.recipes.Alchemy={"Healing potion"}
check(not f:OfferCraft("Alchemy","Denied") and not b.Network:PublishRecipes("Alchemy")
    and #b.Network:RecipeRows("mana")==1,"recipe search without publication")
local _,errorText=b.Network:SendPoint(true)
check(errorText==b.L["You do not have permission to request PvP help."],"map call denied before location lookup")
b.NetworkUI:Open("craft")
check(not b.NetworkUI.panels.craft.send:IsEnabled(),"visible directory is read-only")
b.NetworkUI:Open("pvp")
check(not b.NetworkUI.panels.pvp.help:IsEnabled() and not b.NetworkUI.panels.pvp.point:IsEnabled(),"location sharing controls disabled")
world:Advance(15)
check(not a.Features.store[queued.id] and a.Features.store[authored.id],"queued work withheld without deleting prior entries")
check(a.Features:EventRoster(event.id).yes==1 and a.Features:PollResults(poll.id).total==1
    and #a.Features:GroupRequests(group.id)==1,"participation still reaches the organizer")

local all={"craft","pvp","games","management","polls","reports","loot","bis"}
local modules={}
assert(p:SetEnabled("games",false))
for _,plugin in ipairs(all) do modules["plugin_"..plugin]=false end
set(modules)
for _,plugin in ipairs(all) do
    check(not p:IsEnabled(plugin) and not p:SetEnabled(plugin,true) and not p.byID[plugin].db,
        "denied plugin cannot be started or access personal storage: "..plugin)
end
check(not f:Find(entry.id) and not f:Find(offer.id) and not f:Find(poll.id) and not f:CastVote(poll.id,2),
    "denied plugins hide cached rows and prevent voting")
check(not a.Plugins:AllowsKind("CRAFT",player.full) and not a.Plugins:AllowsKind("VOTE",player.full),
    "rank revocation also restricts remote recipients")
check(b.NetworkUI.active=="privacy" and not b.NetworkUI.tabs.craft:IsShown(),"disabled active tab closes")
b.PluginUI:Open("management")
local function card(id)
    for _,c in ipairs(b.PluginUI.window.cards) do
        if c.plugin==p.byID[id] then return c end
    end
end
local denied=assert(card("management"))
check(not denied.toggle:IsEnabled() and not denied.open:IsEnabled()
    and denied.state:GetText()==b.L["Access restricted"],"restricted plugin has a visible explanation and no usable toggle")
p:Start()
check(not p:IsEnabled("craft") and p.store.games.enabled==false,"a restart cannot bypass policy or lose manual choices")
for _,plugin in ipairs(all) do modules["plugin_"..plugin]=true end
set(modules)
check(not p:IsEnabled("games") and p:IsEnabled("craft") and p:IsEnabled("reports") and not p:IsEnabled("loot")
    and p:IsEnabled("bis") and p:IsEnabled("pvp"),"restored permissions respect personal disabled modules")
assert(p:SetEnabled("loot",true))
check(f:Find(entry.id) and f:Find(offer.id) and f:Find(poll.id) and not f:CanBook(),"saved data returns with writes still restricted")
set({notices=true,ledger=true,events=true,offices=true})
check(f:CanBook() and f:Update(entry.id,{"200","Allowed",""}) and f:CanManage() and a.Features:Find(authored.id),
    "restoration follows the network policy")
assert(r:Assign(player.full,"officer"))
copy()
check(b.Loot:Can("publish") and a.Loot:Publisher(player.full,"history"),"officer role allows local and remote publication")
local officer=a.Copy(r.byID.officer)
officer.permissions.plugin_loot=false
assert(r:Save("officer",officer))
copy()
check(not b.LootCouncil.enabled and not a.Loot:Publisher(player.full,"history") and a.Loot:Publisher(player.full,"bis"),
    "loot and wishlist snapshots have separate permissions")
officer.permissions.plugin_bis=false
assert(r:Save("officer",officer))
copy()
check(not b.Loot:Can("publish") and not b.Loot:Can("import"),"a restricted officer cannot access either loot feature")
assert(r:Assign(player.full,id))
copy()
check(b.LootCouncil.enabled and not b.Loot:Can("publish") and not a.Loot:Publisher(player.full,"history"),
    "demotion blocks publication without disabling personal loot access")
set({invite=false,lootPublish=true})
check(not b.Access:Can("invite") and b.Loot:Can("publish") and a.Loot:Publisher(player.full,"history")
    and a.Loot:Publisher(player.full,"bis"),"a custom rank can publish loot without invite privileges")
set({lootPublish=false})
check(not b.Loot:Can("publish") and not a.Loot:Publisher(player.full,"history"),
    "publication rights can be revoked while the plugin remains available")
print("Rank feature permissions: "..checks.." checks passed (offline)")
