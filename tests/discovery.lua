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
    assert(owner.ns.GuildPolicy:Set(a.account.guilds,true,false,false))
    local member=client("Mira East","Oak")
    assert(member.ns.Access:Join(assert(a:Invite("member"))))
    member.ns.Access.account.discovery=true
    local recruit=client("Mira West","Oak")
    local blocked=client("Mira Blocked","Oak")
    a.account.blocked[blocked.full:lower()]=true
    local g=recruit.ns.GuildJoin
    world:Advance(6)
    check(count(world,member,recruit,"W")==0 and count(world,owner,blocked,"W")==0,"officer-only mode excludes ordinary members and blocked applicants")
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

-- No partner guild officer is needed after a regular member has learned
-- the owner's setting. Each offer still requires the applicant's consent.
local function partner()
    local world,client,create=setup()
    local owner=create("Mira North","Seasons")
    local a=owner.ns.Access
    assert(a.account.discovery and a.account.memberDiscovery)
    local member=client("Lina East","Pine")
    local b=member.ns.Access
    assert(b:Join(assert(a:Invite("member"))))
    world:Advance(14)
    assert(b:Role()=="member" and b.account.discovery and b.account.memberDiscovery)
    return world,client,owner,member,a.account.id
end
local function noPrivileges(c,target)
    local a=c.ns.Access
    check(not a:Can("invite") and not a:Can("manage") and not c.ns.GuildJoin:Marker()
        and not a:Invite("member") and not a:Invite("personal",target) and not a:Invite("guest",target,1,true,true)
        and not c.ns.GuildPolicy:Set({"Pine"},true,false,true),"assisting guildmates grants no manual invite or admin rights")
end
do
    local world,client,owner,member,id=partner()
    owner:logout()
    local function enroll(issuer,name)
        local recruit=client(name,"Pine")
        noPrivileges(issuer,recruit.full)
        local g=recruit.ns.GuildJoin
        world:Advance(7)
        local offer=g:Options()[1]
        check(offer and offer.id==id and offer.issuer==issuer.full and offer.owner==owner.full
            and offer.guild=="Pine" and not recruit.ns.Access.account and count(world,issuer,recruit,"D")==0,
            "a member offers only their own guild's network before consent")
        assert(g:Choose(id))
        world:Advance(12)
        local a=recruit.ns.Access
        check(a:Active() and a.account.id==id and a.account.owner==owner.full and a:Role()=="member"
            and a:Home()=="Pine" and count(world,issuer,recruit,"K")==1,"one private confirmation admits a guildmate without an officer")
        return recruit
    end
    local first=enroll(member,"Rin West")
    member:logout()
    local second=enroll(first,"Ela West")
    local saved=second:logout()
    first:logout()
    local alt=client("Ela South","Pine",saved)
    assert(alt.ns.Access:Role()=="twink")
    enroll(alt,"Eira North")
end

do
    local world,client,owner,member,id=partner()
    owner:logout()
    member.ns.Access.account.blocked["rin west"]=true
    local first=client("Ela West","Pine")
    world:Advance(7)
    assert(first.ns.GuildJoin:Choose(id))
    world:Advance(12)
    check(first.ns.Access:Active() and not first.ns.Access.account.memberDiscovery,
        "a ticket cannot delegate assistance without the issuer's known blocks")
    member:logout()
    local blocked=client("Rin West","Pine")
    world:Advance(7)
    check(#blocked.ns.GuildJoin:Options()==0,"a second hop cannot bypass a known block")
end

for _,drop in ipairs({true,false}) do
    local world,client,owner,member=partner()
    local a=owner.ns.Access
    a.account.blocked["rin west"]=true
    a.account.rules["Brin west"]={kind="B",name="Rin West",author="Other Officer",value=true,time=owner.e.GetServerTime()}
    local chat=owner.e.C_ChatInfo
    local send=chat.SendAddonMessage
    chat.SendAddonMessage=function(prefix,data,...)
        if drop and prefix=="GLA4" and data:sub(1,2)=="R|" then return 0 end
        return send(prefix,data,...)
    end
    local recruit=client("Ela West","Pine")
    assert(recruit.ns.Access:Join(assert(a:Invite("member"))))
    world:Advance(22)
    local account=recruit.ns.Access.account
    check(account.discovery and (account.memberDiscovery==true)==(not drop)
        and (account.blocked["rin west"]==true)==(not drop),
        "owner sync enables help only after receipt of active block rules")
end

do
    local world,client,owner,member,id=partner()
    assert(owner.ns.Access:Officer(member.full,true))
    world:Advance(6)
    owner:logout()
    local marker=assert(member.ns.GuildJoin:Marker())
    local function info() return marker end
    member.e.C_GuildInfo.GetInfoText=info
    local first=client("Ela West","Pine")
    first.e.C_GuildInfo.GetInfoText=info
    world:Advance(14)
    check(first.ns.Access:Active() and first.ns.Access.account.memberDiscovery,
        "automatic marker enrollment can also pass on assistance in the current guild")
    member:logout()
    local nextPlayer=client("Rin West","Pine")
    nextPlayer.e.C_GuildInfo.GetInfoText=info
    world:Advance(30)
    check(not nextPlayer.ns.Access.account and nextPlayer.ns.GuildJoin:Choose(id),
        "a helper can offer the pinned network while its issuer is offline")
end

do
    local world,client,owner,member,id=partner()
    local a=owner.ns.Access
    local guest=client("Gus North","Pine")
    assert(guest.ns.Access:Join(assert(a:Invite("guest",guest.full,1,true,true))))
    world:Advance(8)
    assert(guest.ns.Access:Role()=="guest")
    owner:logout()
    local b=member.ns.Access
    b.account.blocked["rin west"]=true
    local blocked=client("Rin West","Pine")
    local other=client("Ada South","Oak")
    world:Advance(7)
    check(#blocked.ns.GuildJoin:Options()==0 and count(world,member,blocked,"W")==0
        and count(world,guest,blocked,"W")==0,"guests cannot assist and blocked players receive no offer")
    member:event("CHAT_MSG_ADDON","GLA4",other.queries[1],"GUILD",other.full)
    world:Advance(6)
    check(#other.ns.GuildJoin:Options()==0 and count(world,member,other,"W")==0,"even a listed partner guild cannot use a different guild's helper")
    b.account.memberDiscovery=nil
    local recruit=client("Sky East","Pine")
    world:Advance(7)
    check(#recruit.ns.GuildJoin:Options()==0,"no implicit member assistance for an older account without the setting")
    b.account.memberDiscovery,b.account.discovery=true,false
    local hidden=client("Ada East","Pine")
    world:Advance(7)
    check(#hidden.ns.GuildJoin:Options()==0,"disabling discovery takes priority over member assistance")
    b.account.discovery=true
    local alt=client("Lin South",nil,member:logout())
    local orphan=client("Io West","Pine")
    world:Advance(7)
    alt:event("CHAT_MSG_ADDON","GLA4",orphan.queries[1],"GUILD",orphan.full)
    world:Advance(7)
    check(not orphan.ns.GuildJoin:Choose(id) and count(world,alt,orphan,"W")==0,"a guildless alt cannot offer access for the account's home guild")
end

do
    local world,client,owner,member,id=partner()
    local a,b=owner.ns.Access,member.ns.Access
    assert(a:Officer(member.full,true))
    world:Advance(6)
    local code=assert(b:Invite("personal","Sky East"))
    assert(a:Officer(member.full,false))
    world:Advance(6)
    assert(b:Role()=="member" and b.account.memberDiscovery)
    owner:logout()
    local manual=client("Sky East","Pine")
    assert(manual.ns.Access:Join(code))
    world:Advance(7)
    check(count(world,manual,member,"J")>0 and count(world,member,manual,"K")==0 and not manual.ns.Access:Active(),
        "a demoted officer cannot redeem an outstanding manual ticket through member discovery")
    local recruit=client("Tia South","Pine")
    world:Advance(7)
    local chat=recruit.e.C_ChatInfo
    local send=chat.SendAddonMessage
    chat.SendAddonMessage=function(prefix,data,...)
        if prefix=="GLA4" and data:sub(1,2)=="J|" then b.account.memberDiscovery=false end
        return send(prefix,data,...)
    end
    assert(recruit.ns.GuildJoin:Choose(id))
    world:Advance(12)
    check(count(world,recruit,member,"J")>0 and count(world,member,recruit,"K")==0
        and not recruit.ns.Access:Active(),"member permission is rechecked at final confirmation")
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
do
    local world,client=setup()
    local player=client("Eira Ash","Oak")
    world:Advance(3)
    local g=player.ns.GuildJoin
    local function advertise(sender,id)
        player.roster[#player.roster+1]=sender
        player:event("CHAT_MSG_ADDON","GLA4","W|"..g.query.token.."|"..id.."|2|Seasons|Mira North|Oak","WHISPER",sender)
    end
    for i=1,100 do advertise("Player "..i,"1234567890abcdef") end
    advertise("Other Player","2234567890abcdef")
    local options=g:Options()
    check(#options==2 and options[1].issuers==3 and options[2].issuers==1 and player.changes==4,
        "mass offers from one network do not hide another network or force excessive UI refreshes")
end
print("Guild discovery: "..checks.." checks passed (offline)")
