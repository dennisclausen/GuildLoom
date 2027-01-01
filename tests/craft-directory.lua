-- Three regional characters use the regular plugin registry, GL4 access,
-- GLMS4 delivery and public directory API. Only the game itself is mocked.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local function player(name,guild)
    return login(name,guild,nil,nil,false,nil,nil,nil,{region=3,pvp=true})
end
local mira=player("Mira West","Moonwatch")
local zara=player("Zara North","Wild Hearth")
local aria=player("Aria East","Moonwatch")
local a=mira.ns.Access
assert(a:Create("Northern Lights",{mira.guild,zara.guild},mira.ns.Crypto.SHA256("offline recipe tests")))
local key=assert(a:Invite("member"))
assert(zara.ns.Access:Join(key))
assert(aria.ns.Access:Join(key))
world:Advance(14)
check(a:Peer(zara.full) and a:Peer(aria.full),"same-guild and partner crafters are authenticated")
local function scan(c,profession,entries)
    local e=c.e
    e.GetTradeSkillLine=function() return profession end
    e.GetNumTradeSkills=function() return #entries end
    e.GetTradeSkillInfo=function(i) return entries[i][1],"optimal" end
    e.GetTradeSkillItemLink=function(i)
        local hex=({[2]="1eff00",[3]="0070dd",[4]="a335ee"})[entries[i][2]]
        if hex then return "|cff"..hex.."|Hitem:"..i.."|h[Output]|h|r" end
    end
    assert(c.ns.Network:Scan())
end
local function rows(search,filters)
    return mira.ns.Network:RecipeRows(search,filters)
end
local function share(c,profession)
    assert(c.ns.Network:PublishRecipes(profession))
end

local helm="Großer Löwenhelm"
local blade="Schwert [A+B] 100%"
local paired="Flamme / / Frost ~s"
scan(mira,"Schmiedekunst",{{helm,3},{helm,3}})
local mine=rows("LOEWEN")
check(#mine==1 and mine[1].own and mine[1].isLocal and mine[1].quality==3,"private scan belongs to this character")
check(#mira.ns.Features:List("CRAFT")==0 and #zara.ns.Network:RecipeRows()==0,"no implicit publication")
share(mira,"Schmiedekunst")
mine=rows("LÖWEN")
check(#mine==1 and mine[1].own and not mine[1].isLocal,"local and shared copies collapse without hiding shared state")

scan(zara,"Schmiedekunst",{{helm,3},{blade,4},{paired,4},{"Schattenerz",2},{"[Q4] Asche"}})
share(zara,"Schmiedekunst")
scan(zara,"Alchemie",{{"Heiltrank",3}})
share(zara,"Alchemie")
assert(zara.ns.Features:OfferCraft("Schmiedekunst","[Q4] Handschuhe nach Wunsch"))
assert(zara.ns.Access:SetProfile("Jörg Gold",zara.full))
-- 1.17 and earlier send only names for a scanned profession.
assert(aria.ns.Features:OfferCraft("Alchemie",aria.ns.RECIPE_PREFIX.."Feueröl / Frostöl"))
assert(aria.ns.Features:OfferCraft("Alchemie","Freie Aufträge"))
world:Advance(18)

local all,professions=rows("")
check(#all==11 and #professions==2 and professions[1]=="Alchemie" and professions[2]=="Schmiedekunst",
    "directory includes scans and free text with unique sorted professions")
check(rows("")==all,"unchanged source and query can reuse the sorted view")
local found=rows("  LOeWEN    wild  JOERG   nord  ")
check(#found==0,"a missing word rejects an otherwise matching recipe")
found=rows("  LOeWEN   wild  JOERG   north  groß  SCHMIED ")
check(#found==1 and found[1].owner==zara.full and found[1].text==helm and found[1].guild==zara.guild,
    "terms can match different fields in any order, retaining the real character name")
check(#rows("grosser LÖWEN")==2 and #rows("GROẞER")==2,"umlauts and both German sharp S forms match")
check(#rows("löwen schwert")==0 and #rows("feuer frostöl")==0,"two names in one batch cannot satisfy one search")
check(#rows("100% [A+B]")==1 and #rows("%d+")==0 and #rows(".*")==0,"query text is literal, including Lua pattern characters")
check(#rows("FROSTOEL")==1 and rows("frostöl")[1].owner==aria.full,"plain old-client recipe lists are searchable")
check(rows("flamme")[1].text==paired and #rows("~s")==1,"slash separators and escape text round-trip")
check(rows("asche")[1].text=="[Q4] Asche" and not rows("asche")[1].quality,"reserved prefixes in item names stay literal")
check(#rows("",{guild=mira.guild})==4 and #rows("",{guild=zara.guild})==7,"guild scope includes all permitted members")
check(#rows("",{profession="Alchemie"})==4 and #rows("",{guild=zara.guild,profession="Alchemie"})==1,
    "profession and guild filters compose")

local people=rows("",{mode="crafters"})
check(#people==3 and people[1].owner==aria.full and people[2].owner==mira.full and people[3].owner==zara.full,
    "default crafter view is alphabetical and has one row per provider")
local byCount=rows("",{mode="crafters",sort="count"})
check(byCount[1].owner==zara.full and byCount[1].count==6 and byCount[1].offers==1 and byCount[1].special==4
    and byCount[1].profession=="Alchemie, Schmiedekunst","recipe counts, offers and specialties are distinct across professions")
check(byCount[2].owner==aria.full and byCount[2].count==2 and byCount[2].offers==1 and byCount[2].special==0
    and byCount[3].own and byCount[3].count==1,"descending count ranks plain legacy and self providers accurately")
local filtered=rows("loewe",{mode="crafters",sort="guild"})
check(#filtered==2 and filtered[1].owner==mira.full and filtered[2].owner==zara.full and filtered[2].count==1,
    "guild grouping and per-provider totals reflect the current search")
local drill=rows("",{owner=byCount[1].owner,sort="profession"})
check(#drill==7 and drill[1].text=="Heiltrank" and drill[2].profession=="Schmiedekunst","drilling into a crafter preserves all professions")
for _,entry in ipairs(drill) do check(entry.owner==zara.full,"drill results never include another provider") end
check(#rows("auftraege",{mode="crafters",profession="Alchemie"})==1,"offers remain discoverable by profession")
local specials=rows("",{mode="special"})
check(#specials==5 and specials[1].text==paired and specials[2].text==blade and specials[3].quality==3,
    "epic outputs precede rare ones with stable alphabetical ties")
for _,r in ipairs(specials) do
    check(not r.offer and (r.quality==3 or r.quality==4),"only marked recipe outputs count as special")
end
check(#rows("",{mode="special",quality=3})==3 and #rows("",{mode="special",quality=4})==2,
    "quality filters select only the requested tier")
check(#rows("",{mode="special",quality=4,owner=mira.full})==0
    and #rows("",{mode="special",quality=3,profession="Schmiedekunst",guild=zara.guild})==1,
    "specials respect crafter, profession and guild")
check(#rows("[Q4]",{mode="special"})==0 and #rows("schatten",{mode="special"})==0
    and #rows("öl",{mode="special"})==0,"typed offers, green items, literal prefixes and legacy recipes do not imply quality")

-- A cached result cannot outlive changes to profiles or access.
assert(zara.ns.Access:SetProfile("Neue Schmiede",zara.full))
world:Advance(8)
check(#rows("joerg")==0 and #rows("neue schmiede")==7,"profile changes invalidate the search index")
local visible=rows("",{mode="special"})
mira.ns.db.sharing["wild hearth"]={send={},receive={craft=false}}
check(#rows("",{mode="special"})==1 and #rows("zara")==0,"revoking receive access hides a cached partner")
mira.ns.db.sharing["wild hearth"]=nil
check(#rows("",{mode="special"})==#visible,"sharing restored without retransmitting saved recipes")
local peer=assert(a:Peer(zara.full))
local last=peer.last
peer.last=world.time-135
check(#rows("",{mode="special"})==1 and #rows("",{mode="crafters"})==2,"stale identity cannot keep recipes or summary visible")
peer.last=last
check(#rows("")==11,"restoring a valid identity restores its rows")
assert(mira.ns.Plugins:SetEnabled("craft",false))
local hidden,filters=rows("")
check(#hidden==0 and #filters==0,"disabling the plugin hides the cached results and filter vocabulary")
assert(mira.ns.Plugins:SetEnabled("craft",true))
check(#rows("")==11,"re-enabling the plugin restores the authorized view")

-- Multi-batch replacement includes both ordinary and escaped names.
local long={}
for i=1,12 do long[i]={"Pattern "..i.." / "..string.rep("x",150),i%2==0 and 4 or 3} end
scan(aria,"Tailoring",long)
share(aria,"Tailoring")
world:Advance(55)
local patterns=rows("pattern",{mode="special",owner=aria.full})
check(#patterns==12 and patterns[1].quality==4 and patterns[7].quality==3,"all long recipe batches arrive and retain quality")
check(#rows("pattern 12",{profession="Tailoring"})==1,"late batches are searchable")
local tailors=rows("",{mode="crafters",profession="Tailoring"})
check(#tailors==1 and tailors[1].count==12,"record boundaries do not split the crafter")
scan(aria,"Tailoring",{{long[1][1],4}})
share(aria,"Tailoring")
world:Advance(30)
local replacement=rows("pattern",{mode="special"})
check(#replacement==1 and replacement[1].text==long[1][1] and replacement[1].quality==4,
    "revisions and tombstones replace the previous cached batches")
assert(aria.ns.Network:WithdrawRecipes("Tailoring"))
world:Advance(15)
check(#rows("pattern")==0 and #aria.ns.Network:RecipeRows("pattern")==1,
    "withdrawal hides the list remotely and preserves the personal scan")
check(not aria.ns.Network:WithdrawRecipes("Tailoring") and #rows("frostöl")==1 and #rows("auftraege")==1,
    "withdrawal is scoped to the current profession and leaves offers intact")
-- A large sync can change the order returned by pairs(). Keep surviving
-- rows sorted and merge revisions, additions and removals exactly once.
local batches={}
local ns={db={network="test"},Network={recipes={}},Features={},Trim=mira.ns.Trim,
    Access={},RECIPE_PREFIX=mira.ns.RECIPE_PREFIX}
function ns.Features:Self() return "Local","Guild" end
function ns.Features:CraftSources()
    local records={}
    for i,r in ipairs(batches) do records[i]=r end
    return records
end
dofile("tests/craft-fixture.lua")(ns)
local function batch(i,title)
    return {id=i,owner="Provider"..math.ceil(i/10),guild="Guild",fields={"Alchemy",ns.RECIPE_PREFIX..title}}
end
for i=1,1010 do batches[i]=batch(i,string.format("Ingredient %04d",i)) end
local large=ns.CraftDirectory:Find("")
check(#large==1010 and large[1].text=="Ingredient 0001","more than 1000 batches remain visible")
batches[1],batches[3],batches[1010]=batch(1,"Zinc"),batch(3,"Ash"),nil
local merged=ns.CraftDirectory:Find("")
check(#merged==1009 and merged[1].text=="Ash" and merged[1009].text=="Zinc",
    "incremental ordering handles additions at both ends and a removal")
check(#ns.CraftDirectory:Find("ingredient")==1007 and #ns.CraftDirectory:Find("",{mode="crafters"})==101,
    "changing the filter or view does not resurrect removed rows")
print("Crafting directory: "..checks.." checks passed (offline)")
