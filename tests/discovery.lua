-- Native addon GUILD queries, private offers and personal redemption on
-- simulated Forever clients. Keep the standard WHISPER transport intact.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local function setup()
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local members={}
    local function client(name,guild,account,withUI)
        local names=members[guild] or {}
        if guild then
            members[guild]=names
            names[#names+1]=name
        end
        local c=login(name,guild,account,names,withUI,"enUS","Horde",nil,{region=3,pvp=true})
        c.queries,c.changes={},0
        if not withUI then c.ns.AccessUI.DiscoveryChanged=function() c.changes=c.changes+1 end end
        local chat=c.e.C_ChatInfo
        local whisper=chat.SendAddonMessage
        chat.SendAddonMessage=function(prefix,data,distribution,target)
            if distribution=="WHISPER" then return whisper(prefix,data,distribution,target) end
            -- SendAddonMessage runs under pcall. Record protocol errors so
            -- the outer fixture still sees them after send returns.
            if distribution~="GUILD" or prefix~="GLA4" or target or not c.guild
                or #data~=26 or not data:match("^Q|[a-f0-9]+$") then world.invalid=true;return end
            c.queries[#c.queries+1]=data
            for _,other in ipairs(world.clients) do
                if other.playing and other.guild==c.guild then
                    local ok,err=pcall(other.event,other,"CHAT_MSG_ADDON",prefix,data,distribution,c.full)
                    if not ok then world.invalid=err end
                end
            end
            return 0
        end
        return c
    end
    local advance=world.Advance
    function world:Advance(seconds)
        advance(self,seconds)
        assert(not self.invalid,tostring(self.invalid))
    end
    local function create(name,label)
        local c=client(name,"Oak")
        local a=c.ns.Access
        assert(a:Create(label,{"Oak","Pine"},c.ns.Crypto.SHA256("offline discovery "..name)))
        a.account.discovery=true
        return c
    end
    return world,client,create
end
local function count(world,from,to,kind)
    local n=0
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLA4" and m.sender==from.full and m.target==to.full and m.data:sub(1,2)==kind.."|" then
            n=n+1
        end
    end
    return n
end

do
    local world,client,create=setup()
    local first=create("Mira North","Winter")
    local second=create("Mira South","Autumn")
    local recruit=client("Eira Ash","Oak",nil,true)
    world:Advance(5)
    local ui=recruit.ns.AccessUI.offer
    check(ui:IsShown() and ui.selected==first.ns.Access.account.id and ui.name:GetText()=="Winter",
        "first-run card stays on the first offer when another network responds")
    recruit.click(ui.next)
    check(ui.name:GetText()=="Autumn" and ui.selected==second.ns.Access.account.id,"browse the other network")
    recruit.click(ui.join)
    check(not ui.join:IsEnabled() and not recruit.ns.Access.account,"waiting for confirmation prevents duplicate requests")
    world:Advance(15)
    check(recruit.ns.Access:Active() and recruit.ns.Access.account.id==second.ns.Access.account.id and recruit.ns.Welcome.step=="finish"
        and not ui:IsShown() and not recruit.ns.AccessUI.panels.join.code:GetText():find("GL4",1,true),
        "first-run choice grants access without exposing the private invitation")
end

do
    local world,client,create=setup()
    local first=create("Mira North","Winter")
    local second=create("Mira South","Autumn")
    local old=create("Mira West","Legacy")
    old.ns.Access.account.discovery=nil
    local recruit=client("Eira Ash","Oak")
    local other=client("Eira Blue","Pine")
    local lone=client("Eira Gold")
    local g,a=recruit.ns.GuildJoin,recruit.ns.Access
    world:Advance(8)
    local options=g:Options()
    check(#options==2 and #recruit.queries==1 and recruit.changes>0,"two networks, one query, UI notified")
    check(options[1].label=="Autumn" and options[1].guildCount==2 and options[1].issuer==second.full
        and options[1].guild=="Oak" and options[2].id==first.ns.Access.account.id,"sorted options describe the network")
    check(#other.ns.GuildJoin:Options()==0 and #lone.queries==0,"neither cross-guild offers nor guildless queries")
    check(count(world,old,recruit,"W")==0 and #first.queries==0,"existing accounts never search or opt in implicitly")
    check(not a.account and count(world,recruit,first,"U")==0 and not next(second.ns.Access.account.tickets),
        "no personal credentials or automatic enrollment before selection")
    check(not g:Choose(old.ns.Access.account.id),"cannot select a network that never offered")
    assert(g:Choose(options[1].id))
    check(g.request and g.request.discovery and #g:Options()==0,"selected offer is pending")
    world:Advance(15)
    check(a:Active() and a.account.id==second.ns.Access.account.id and a:Role()=="member" and a:Peer(second.full),
        "only the selected network is joined via normal personal redemption")
    check(count(world,recruit,first,"U")==0 and count(world,recruit,second,"J")==1,"one private claim for the selected issuer")
    local alt=client("Eira Leaf","Oak",recruit:logout())
    world:Advance(15)
    check(alt.ns.Access:Role()=="twink" and #alt.queries==0 and alt.ns.Access.account.id==options[1].id,
        "the account network takes precedence over other guild offers")
    assert(alt.ns.Access:Leave())
    local relog=client("Eira Moss","Oak",alt:logout())
    world:Advance(25)
    check(#relog.queries==0 and #relog.ns.GuildJoin:Options()==0,"leaving opts out after relog")
    assert(relog.ns.GuildJoin:Retry())
    world:Advance(8)
    check(#relog.ns.GuildJoin:Options()==2,"explicit search works after opting out")
    relog.ns.GuildJoin:Later()
    world:Advance(30)
    check(#relog.ns.GuildJoin:Options()==0 and #relog.queries==1,"Later stops discovery for the session")
end

do
    local world,client,create=setup()
    local owner=create("Mira North","Seasons")
    local officer=client("Ari North","Pine")
    local a,b=owner.ns.Access,officer.ns.Access
    assert(b:Join(assert(a:Invite("member"))))
    world:Advance(10)
    assert(a:Officer(officer.full,true))
    world:Advance(6)
    assert(b.account.discovery,"partner must have received guild discovery from the owner")
    local localSettings=officer.ns.Copy(officer.ns.db)
    localSettings.label="Personal label"
    assert(officer.ns:ApplyConfig(localSettings))
    officer=client(officer.full,"Pine",officer:logout())
    assert(officer.ns.db.label=="Personal label" and officer.ns.Access.account.networkLabel=="Seasons")
    local recruit=client("Mira West","Pine")
    local g=recruit.ns.GuildJoin
    recruit.e.GetGuildInfoText=function() return "" end
    officer.e.C_GuildInfo.GetInfoText=function() return "" end
    assert(g:Retry())
    world:Advance(8)
    local options=g:Options()
    check(#options==1 and options[1].owner==owner.full and options[1].issuer==officer.full
        and options[1].label=="Seasons" and options[1].guild=="Pine","partner officer offers the original network with empty guild info")
    assert(g:Choose(options[1].id))
    world:Advance(15)
    local access=recruit.ns.Access
    check(access:Active() and access.account.owner==owner.full and access.account.id==a.account.id
        and access:Home()=="Pine" and count(world,owner,recruit,"W")==0,"partner guild membership comes from its own officer")
end

do
    local world,client,create=setup()
    local owner=create("Mira North","Seasons")
    local officer=client("Ari North","Oak")
    local a=owner.ns.Access
    assert(officer.ns.Access:Join(assert(a:Invite("member"))))
    world:Advance(10)
    assert(a:Officer(officer.full,true))
    world:Advance(6)
    officer.ns.Access.account.discovery=true
    local recruit=client("Mira West","Oak")
    world:Advance(8)
    local g=recruit.ns.GuildJoin
    local options=g:Options()
    check(#options==1 and options[1].issuers==2 and options[1].issuer==officer.full,"deduplicate offers from the same network")
    assert(g:Choose(options[1].id))
    officer:logout()
    world:Advance(35)
    check(count(world,recruit,officer,"U")==1 and count(world,recruit,owner,"U")==1
        and recruit.ns.Access:Active() and recruit.ns.Access.account.id==a.account.id,"retry a matching officer if the first goes offline")
end

do
    local world,client,create=setup()
    local owner=create("Mira North","Seasons")
    local a=owner.ns.Access
    local member=client("Mira East","Oak")
    assert(member.ns.Access:Join(assert(a:Invite("member"))))
    member.ns.Access.account.discovery=true
    local recruit=client("Mira West","Oak")
    local blocked=client("Mira Blocked","Oak")
    a.account.blocked[blocked.full:lower()]=true
    local g=recruit.ns.GuildJoin
    world:Advance(6)
    check(count(world,member,recruit,"W")==0 and count(world,owner,blocked,"W")==0,"ordinary members and blocked applicants excluded")
    local query=recruit.queries[1]
    local token=query:sub(3)
    local packet="W|"..token.."|abcdef0123456789|2|Other|"..owner.full.."|Oak"
    local function inject(c,data,channel,sender) c:event("CHAT_MSG_ADDON","GLA4",data,channel,sender) end
    inject(recruit,packet,"GUILD",member.full)
    inject(recruit,packet,"WHISPER","Other Guild")
    inject(recruit,packet:gsub(token,string.rep("c",24)),"WHISPER",member.full)
    inject(recruit,packet:gsub("|2|","|33|"),"WHISPER",member.full)
    inject(recruit,packet:gsub("abcdef0123456789",a.account.id),"WHISPER",member.full)
    inject(owner,"U|"..a.account.id.."|"..token.."|"..token,"GUILD",recruit.full)
    inject(owner,"U|"..a.account.id.."|"..token.."|"..token,"WHISPER",member.full)
    inject(owner,query,"WHISPER",member.full)
    inject(owner,query,"GUILD",recruit.full)
    world:Advance(1)
    check(#g:Options()==1 and g:Options()[1].issuer==owner.full and g:Options()[1].issuers==1
        and count(world,owner,recruit,"W")==1 and not next(a.account.tickets)
        and count(world,owner,member,"W")==0,"reject wrong distribution, stale, malformed, unrelated and duplicate requests")
    recruit.e.C_GuildInfo.GetInfoText=function() return "[GuildLoom:abcdef0123456789:Mira East]" end
    check(#g:Options()==0 and not g:Choose(a.account.id),"a new pin takes priority over an outstanding offer")
    recruit.e.C_GuildInfo.GetInfoText=function() return "[GuildLoom:invalid]" end
    world:Advance(15)
    check(#recruit.queries==1 and not recruit.ns.Access.account,"never ignore malformed guild pins")
    recruit.e.C_GuildInfo.GetInfoText=function() return "" end
    assert(g:Retry())
    world:Advance(5)
    assert(g:Choose(a.account.id))
    g:Later()
    world:Advance(10)
    check(not recruit.ns.Access.account and not recruit.ns.Access.pending and count(world,recruit,owner,"J")==0,
        "cancelling while awaiting a private invitation ignores late fragments")
end

for _,change in ipairs({"offer","chunks","redeem","confirm"}) do
    local world,client,create=setup()
    local owner=create("Mira North","Seasons")
    local recruit=client("Mira West","Oak")
    local a,g=owner.ns.Access,recruit.ns.GuildJoin
    local original=a.Queue
    function a:Queue(target,parts)
        local ok=original(self,target,parts)
        if change=="offer" and parts[1]=="W" then owner.roster={owner.full} end
        if change=="chunks" and parts[1]=="D" then a.account.discovery=false end
        return ok
    end
    world:Advance(6)
    if change=="offer" then
        check(count(world,owner,recruit,"W")==0,"check applicant roster again when sending a queued offer")
    else
        local chat=(change=="redeem" and recruit or owner).e.C_ChatInfo
        local send=chat.SendAddonMessage
        chat.SendAddonMessage=function(prefix,data,...)
            if change=="redeem" and data:sub(1,2)=="J|" then a.account.discovery=false end
            if change=="confirm" and data:sub(1,2)=="K|" then recruit.guild="Pine" end
            return send(prefix,data,...)
        end
        assert(g:Choose(a.account.id))
        world:Advance(12)
        check(not recruit.ns.Access.account and recruit.joins==0,"deny enrollment after change at "..change)
        if change=="chunks" then check(count(world,owner,recruit,"D")==0,"recheck policy before sending invitation chunks")
        elseif change=="redeem" then check(count(world,recruit,owner,"J")>0 and count(world,owner,recruit,"K")==0,
            "recheck discovery policy before confirming a ticket")
        else check(count(world,owner,recruit,"K")>0 and not recruit.ns.Access.pending,"reject late confirmation after a guild transfer") end
    end
end

do
    local world,client,create=setup()
    local owner=create("Mira North","Seasons")
    local recruit=client("Mira West","Oak")
    local g,a=recruit.ns.GuildJoin,owner.ns.Access
    world:Advance(5)
    check(#g:Options()==1,"offer exists before expiry")
    local token=recruit.queries[1]:sub(3)
    world.time=world.time+91 -- no ticks or automatic refresh during this interval
    check(#g:Options()==0 and not g:Choose(a.account.id),"expired offers cannot be selected between ticks")
    owner:event("CHAT_MSG_ADDON","GLA4","U|"..a.account.id.."|"..token.."|"..token,"WHISPER",recruit.full)
    check(not next(a.account.tickets),"the issuer independently enforces offer expiry")
end

do
    local world,client=setup()
    local recruit=client("Mira West","Oak")
    local requests=0
    recruit.e.C_GuildInfo.GuildRoster=function() requests=requests+1 end
    world:Advance(140)
    check(#recruit.queries==3,"automatic discovery backs off without responses")
    for _=1,16 do
        assert(recruit.ns.GuildJoin:Retry())
        world:Advance(.5)
    end
    check(#recruit.queries==4 and requests==3,"repeated manual searches and native roster requests are throttled")
end
do
    local world,client=setup()
    local guild,name=string.rep("x",64),string.rep("y",48)
    local owner=client(string.rep("O",47).." "..string.rep("N",48),guild)
    local a=owner.ns.Access
    assert(a:Create(name,{guild},owner.ns.Crypto.SHA256("offline long discovery")))
    local recruit=client("Mira West",guild)
    world:Advance(5)
    local g=recruit.ns.GuildJoin
    local offer=g:Options()[1]
    check(offer and offer.guild==guild and offer.label==name and offer.owner==owner.full,"maximum name lengths still fit the whisper budget")
    assert(g:Choose(offer.id))
    world:Advance(12)
    check(recruit.ns.Access:Active() and recruit.ns.Access.account.id==a.account.id,"long names survive the entire claim")
end
print("Guild discovery: "..checks.." checks passed (offline)")
