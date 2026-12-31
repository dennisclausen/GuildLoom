-- Raw TMB data, real plugin lifecycle, both tooltip APIs. No optional addons.
local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local function client(locale,legacy)
    local env=setmetatable({},{__index=_G})
    env.GetLocale=function() return locale end
    env.GetNormalizedRealmName=function() return "Forever" end
    env.RegionalUniqueNamesEnabled=function() return true end
    env.issecretvalue=function(x) return x=="hidden" end
    local hooks={}
    local tooltip={lines={}}
    function tooltip:AddLine(s) self.lines[#self.lines+1]=s end
    function tooltip:GetItem() return "Blade","|Hitem:19019:0|h[Blade]|h" end
    function tooltip:HookScript(event,fn)
        assert(event=="OnTooltipSetItem")
        hooks[#hooks+1]=fn
    end
    env.GameTooltip,env.ItemRefTooltip=tooltip,false
    env.Enum={TooltipDataType={Item=0}}
    env.TooltipDataProcessor={AddTooltipPostCall=function(kind,fn)
        assert(kind==0);hooks[#hooks+1]=fn
    end}
    if legacy then env.TooltipDataProcessor=false end
    local ns,personal={},{}
    local function load(name)
        local addon=name=="BiS" and "GuildLoom_BiS" or name=="LootCouncil" and "GuildLoom_Loot" or "GuildLoom"
    local path=addon.."/"..name..".lua"
        local chunk
        if setfenv then chunk=assert(loadfile(path));setfenv(chunk,env)
        else chunk=assert(loadfile(path,"t",env)) end
        chunk(addon,ns)
    end
    load("Locale");load("Core")
    ns.db={network="test"}
    ns.Access={account={main="Ana"},Can=function() return true end}
    ns.Model={Personal=function() return personal end}
    local loot={shared={},awards={},changed=0,reads=0}
    function loot:Changed() self.changed=self.changed+1;ns.BiS:Invalidate() end
    function loot:SharedRows() self.reads=self.reads+1;return self.shared end
    function loot:History() return self.awards end
    function loot:Can() return ns.Plugins:Active() end
    ns.Loot=loot
    load("Plugins");load("Bundled");load("BiS")
    ns.Plugins:Start()
    return ns,tooltip,hooks
end

local combined=table.concat({
    "type,raid_group_name,member_name,character_name,character_class,character_is_alt,character_inactive_at,character_note,sort_order,item_name,item_id,is_offspec,note,received_at,import_id,item_note,item_prio_note,officer_note,item_tier,item_tier_label,created_at,updated_at,instance_name,source_name",
    'wishlist,R1,account,Ana Smith,WARRIOR,0,,private,2,"Blade, Blue",19019,0,"First ""pick"", tests'.."\n"..'line two",,,,,secret,1,S,2026-03-01,,MC,Fire',
    "prio,R1,account,Ana Smith,WARRIOR,0,,,1,Blade,19019,1,,,,,,secret,1,S,,,,",
    "prio,R1,account,Bob,MAGE,0,,,1,Blade,19019,0,,2026-04-04,,,,secret,1,S,,,,",
    "received,R1,account,Bob,MAGE,0,,,,Blade,19019,0,,2026-04-04,1743000000-1,,,secret,1,S,,,,",
    "received,R1,account,Bob,MAGE,0,,,,Blade,19019,0,,2026-04-04,1743000000-2,,,secret,1,S,,,,",
    "received,R1,account,Bob,MAGE,0,,,,Blade,19019,0,,2026-04-04,1743000000-2,,,secret,1,S,,,,",
    "item_note,,,,,,,,,Blade,19019,,,,,Public,Tanks,secret,1,S,,",
},"\r\n")
local function exercise(locale,legacy)
    local ns,tip,hooks=client(locale,legacy)
    local b,loot=ns.BiS,ns.Loot
    check(b.enabled and #hooks==1 and b:Tooltips(),"enabled with one tooltip hook")
    local p=assert(b:Preview("\239\187\191"..combined))
    check(#b:Rows()==0 and loot.changed==0 and p.count==6 and p.duplicates==1,"preview is read-only")
    check(p.kind=="combined" and #p.warnings==1 and p.summary:find("6"),"combined summary")
    check(b:Apply(p) and not b:Apply(p) and loot.changed==1,"atomic one-shot apply")
    check(#b:Rows("19019")==6 and #b:Rows(nil,"received")==2,"separate awards with unique IDs")
    local wish=b:Rows(19019,"wishlist")[1]
    check(wish.name=="Ana Smith" and wish.class=="WARRIOR" and wish.item=="Blade, Blue" and
        wish.rank==2 and wish.note:find('First "pick", tests line two',1,true),"quoted multiline CSV")
    local note=b:Rows(19019,"note")[1]
    check(note.note:find("Public") and note.note:find("Tanks") and note.note:find("S"),"short item-note row")
    for _,r in ipairs(b:Rows()) do
        for _,s in pairs(r) do
            if type(s)=="string" then assert(not s:match("secret") and not s:match("private") and not s:match("account")) end
        end
    end
    check(b:Priority("Ana Smith-Forever",19019):find("#1 %(OS%)") and not b:Priority("Bob",19019),
        "prefer prio to wish and exclude fulfilled entries")
    local lookups=loot.reads
    for _=1,20 do b:Priority("Ana Smith",19019) end
    check(loot.reads==lookups,"index reused across candidate lookups")
    hooks[1](tip,{id="hidden"})
    check(#tip.lines==0,"protected values")
    if legacy then hooks[1](tip) else hooks[1](tip,{id=19019}) end
    check(#tip.lines==3 and tip.lines[2]:find("Ana Smith"),"tooltip includes only unfulfilled requests")
    b:SetTooltips(false)
    hooks[1](tip,{id=19019})
    check(#tip.lines==3,"tooltips optional")
    local single="type;character_name;item_id;spec;sort_order;note\nwishlist;Céline;19019;Frost;4;|Tfoo|t"
    local draft=assert(b:Preview(single))
    check(b:Apply(draft) and #b:Rows()==6 and b:Rows(19019,"wishlist")[1].spec=="Frost",
        "single-list import retains other data")
    check(not b:Rows(19019,"wishlist")[1].note:find("|"),"pasted markup cannot render textures")
    loot.shared={{itemID=19019,name="Céline",kind="wishlist",rank=1,issuer="Officer"},
        {itemID=19019,name="Bob",kind="received",date="2026-04-04",issuer="Officer"},
        {itemID=19019,name="Sam",kind="prio",rank=8,issuer="Officer"}}
    loot:Changed()
    check(#b:LocalRows()==6 and #b:Rows()==7 and b:Priority("Céline",19019):find("#4"),"local precedence over shared rows")
    loot.shared={};loot:Changed()
    check(not b:Priority("Sam",19019),"revoked sharing clears cache")
    local guild=assert(b:Preview("name,id,instance_name,source_name,guild_note,prio_note,officer_note,tier,tier_label,created_at,updated_at\nBlade,19019,MC,Fire,Public,Rogues,secret,2,A,,"))
    check(guild.kind=="note" and guild.rows[1].item=="Blade" and guild.rows[1].note:find("Rogues")
        and not guild.rows[1].note:find("secret"),"guild item notes schema")
    local raw=[=[{"wishlists":{"19019":["ana smith(OS)|2|1|0","zo\u00eb||3||2||4"]},"groups":{"4":"Raid A"},"loot":"19019 > Tanks\n","notes":{"19019":"Line \ud83d\udc51"},"tiers":{"19019":"S"}}]=]
    local parsed=assert(b:Preview(raw))
    check(not b:Apply(guild) and b:Apply(parsed) and #b:Rows()==5,"Gargul raw leaves awards intact and invalidates prior preview")
    check(b:Priority("Ana Smith",19019):find("#2 %(OS%)") and b:Priority("Zoë",19019):find("#3"),
        "Gargul rank, type, offspec, UTF-8 and escaped separators")
    check(b:Rows(19019,"note")[1].note=="Line 👑 · Tanks · S","Gargul public notes, tier and priority text")
    local tier=assert(b:Preview('{"wishlists":{"99":["ana||2||1"]},"tiers":{"99":3}}'))
    check(tier.rows[2].note=="3" and tier.rows[1].rank==2,"numeric tiers and legacy separators")
    local stored=b:LocalRows()
    for _,data in ipairs({"","nonsense","itemID,name\n123,Ana","type,character,item_id\nwishlist,Nobody,0",
        "type,item_id,name\nprio,100,Alice\nprio,100",single..'"',single..'\n"unclosed',
        'type,name,name,itemID\nprio,A,A,1','type,itemID,name\nprio,12,|Ktest|k',
        'type,itemID,name\nprio,12,Ana\000a','{"wishlists":{"1":["ana|1|9|3"]}}',
        '{"wishlists":{},"wishlists":{}}','{"wishlists":[],"notes":{"3":"\\ud800"}}',
        '{"wishlists":[[[[[[[[]]]]]]]]}','{"wishlists":[],"notes":[]}','{"wishlists":{}} trailing',
        "type,item_id,name,item_name\nprio,12,Ana,"..string.rep("[",16384),string.rep("x",2097153)}) do
        local draftBad,reason=b:Preview(data)
        check(not draftBad and type(reason)=="string" and b:LocalRows()==stored,"malformed input stays local and atomic")
    end
    local old=assert(b:Preview(single))
    ns.db.network="other"
    check(not b:Apply(old) and not b:Preview(single) and #b:Rows()==0,"membership change closes stale access")
    ns.db.network="test"
    old=assert(b:Preview(single))
    b.db.rows[#b.db.rows+1]={itemID=19019,kind="unexpected"}
    b.db.rows[#b.db.rows+1]={itemID=19019,kind="prio",name="Ana",item={}}
    ns.Plugins:SetEnabled("bis",false)
    check(not b:Apply(old) and #b:Rows()==0 and not b:Preview(single),"disable discards drafts and hides data")
    ns.Plugins:SetEnabled("bis",true)
    check(not b:Apply(old) and #b:Rows()==5 and not b:Tooltips() and #hooks==1,"toggle preserves lists without duplicate hooks")
    check(b:Export()==nil,"never export TMB received data as native awards")
    check(b:Clear() and #b:Rows()==0,"clear local")
    for i=1,151 do
        loot.awards[i]={id="1735689600-"..i,name="Ana Smith",class="MAGE",itemID=19019,
            item='|Hitem:19019:0|h[Blade, "Blue"]|h',time=1735689600,response="Offspec",offspec=true,
            responseID=3,boss="=SUM(10)",instance="\t@formula",note="secret",issuer="Officer"}
    end
    loot.awards[152]=loot.awards[1]
    loot.awards[153]={id="1735689600-500",name="Other Player",itemID=19019,shared=true}
    local first,pages,total=b:Export()
    local second=b:Export(nil,2)
    local _,lines=first:gsub("\r\n","")
    check(pages==2 and total==151 and lines==151 and first:match("^player,date,time,id,item,itemID,")
        and not first:find("1735689600-151",1,true) and second:find("1735689600-151",1,true),"150 distinct awards per page with headers")
    check(first:find('2025/01/01,00:00:00,1735689600-1,"Blade, ""Blue""",19019,item:19019:0,Offspec',1,true)
        and first:find(",3,false,",1,true),"RCLC header, original ID, UTC, response ID, link and escaping")
    check(first:find("' @formula",1,true) and first:find("'=SUM",1,true)
        and not first:find("secret") and not first:find("Officer"),"CSV formula and private data safety")
    local award=assert(b:Preview(second))
    check(award.count==1 and award.rows[1].kind=="received" and award.rows[1].offspec,
        "read RCLC output back as offspec receipt without including shared awards")
end
exercise("enUS",false)
exercise("deDE",true)
print("That's My BiS: "..checks.." checks passed")
