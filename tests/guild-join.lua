-- Guild info is public. Credentials travel only through the normal direct,
-- server-attributed addon whispers in the shared multi-client fixture.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local function setup(locale)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function client(name,guild,account,roster)
        local c=login(name,guild,account,roster,true,locale,"Horde",nil,{region=3,pvp=true})
        local function publicChat() c.publicChat=true end
        c.e.SendChatMessage=publicChat
        c.e.C_ChatInfo.SendChatMessage=publicChat
        return c
    end
    local owner=client("Mira North","stories")
    owner.ns.AccessUI:Close()
    local ns=owner.ns
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline guild join "..locale)))
    return world,client,owner
end
local function show(c,marker,legacy)
    local info=function() return "Raid 20:00\n"..marker.."\nWelcome!" end
    if legacy then c.e.GetGuildInfoText=info else c.e.C_GuildInfo.GetInfoText=info end
    c:event("GUILD_ROSTER_UPDATE")
end
local function count(world,from,to,verb)
    local sent=0
    for _,m in ipairs(world.sent) do
        if m.prefix=="GLA4" and m.sender==from.full and m.target==to.full and m.data:sub(1,2)==verb.."|" then
            sent=sent+1
        end
    end
    return sent
end
local function connected(c,issuer)
    local a,b=c.ns.Access,issuer.ns.Access
    check(a:Active() and a:Role()=="member" and a.account.id==b.account.id
        and a.account.main==c.full and a.account.owner==b.account.owner,"membership is bound to the applicant and network")
    check(a:Peer(issuer.full) and b:Peer(c.full) and c.channel==issuer.channel,"membership establishes a verified peer")
    check(not c.publicChat and not issuer.publicChat,"no invitation data goes into native chat")
    check(not c.ns.Welcome.step or c.ns.Welcome.step=="finish","first-run introduction is resolved")
end

do
    local world,client,owner=setup("enUS")
    local a=owner.ns.Access
    a.account.discovery=nil -- Existing networks can continue using their pin.
    local marker=assert(owner.ns.GuildJoin:Marker())
    check(marker=="[GuildLoom:"..a.account.id..":"..owner.full.."]","guild info contains only the network ID and issuer")
    local names={owner.full,"Mira South"}
    owner.roster=names
    show(owner,marker)
    local recruit=client(names[2],owner.guild,nil,names)
    check(recruit.ns.Welcome.step=="intro","new install begins at the guide")
    show(recruit,marker)

    -- Hold the response and try the same chunks from an unrelated sender
    -- and a public distribution before delivering the genuine whispers.
    local chat=owner.e.C_ChatInfo
    local send,parts,n=chat.SendAddonMessage,{},0
    chat.SendAddonMessage=function(prefix,data,distribution,target)
        if target==recruit.full and prefix=="GLA4" and data:sub(1,2)=="D|" then
            assert(distribution=="WHISPER" and #data<=240,"private chunk within addon message budget")
            local index,count=data:match("^D|%x+|%x+|(%d+)|(%d+)|")
            parts[tonumber(index)],n=data,tonumber(count)
            return 0
        end
        return send(prefix,data,distribution,target)
    end
    for _=1,20 do
        world:Advance(1)
        if n>0 and #parts==n then break end
    end
    check(count(world,recruit,owner,"U")>0 and n>0 and #parts==n,"request receives a complete personal invitation")
    chat.SendAddonMessage=send
    for _,packet in ipairs(parts) do
        recruit:event("CHAT_MSG_ADDON","GLA4",packet,"WHISPER","Mira Impostor")
        recruit:event("CHAT_MSG_ADDON","GLA4",packet,"GUILD",owner.full)
    end
    check(not recruit.ns.Access:Active() and count(world,recruit,owner,"J")==0 and recruit.joins==0,
        "spoofed chunks cannot start redemption")
    for _,packet in ipairs(parts) do recruit:event("CHAT_MSG_ADDON","GLA4",packet,"WHISPER",owner.full) end
    world:Advance(15)
    connected(recruit,owner)
    check(count(world,recruit,owner,"J")>0 and count(world,owner,recruit,"K")>0,"normal personal redemption completed")
    check(not recruit.ns.GuildJoin:Marker(),"members cannot authorize onboarding")
    local alt=client("Mira West",nil,recruit:logout())
    world:Advance(12)
    check(alt.ns.Access:Role()=="twink" and alt.ns.Access.account.main==recruit.full and a:Peer(alt.full),
        "a guildless alt inherits the granted account access")
    check(not alt.ns.GuildJoin:Marker(),"an alt cannot publish a marker")

    local main=client(recruit.full,recruit.guild,alt:logout(),names)
    show(main,marker)
    assert(main.ns.Access:Leave())
    local attempts=count(world,main,owner,"U")
    main=client(main.full,main.guild,main:logout(),names)
    show(main,marker)
    world:Advance(25)
    check(not main.ns.Access:Active() and count(world,main,owner,"U")==attempts,"leaving opts out through relog")
    local panel=main.ns.AccessUI
    panel:Open()
    main.click(panel.panels.join.guild)
    panel:Close()
    world:Advance(10)
    check(not main.ns.Access:Active() and count(world,main,owner,"U")==attempts,"closing before discovery cancels an explicit retry")
    assert(main.ns.GuildJoin:Retry())
    world:Advance(20)
    connected(main,owner)
end

do
    local world,client,owner=setup("deDE")
    local first=client("Mira West","ZDF Fernsehgarten")
    local second=client("Mira South","stories")
    local blank=client("Mira Guest",nil)
    first.ns.AccessUI:Close()
    second.ns.AccessUI:Close()
    local key=assert(owner.ns.Access:Invite("member"))
    assert(first.ns.Access:Join(key));assert(second.ns.Access:Join(key))
    world:Advance(12)
    check(first.ns.Access:Active() and second.ns.Access:Active(),"member key works for both participating guilds")
    check(not blank.ns.Access:Join(key) and not blank.ns.Access:Active(),"guildless first login cannot redeem member key")
    blank:logout();second:logout()
    check(not first.ns.GuildJoin:Marker(),"ordinary member cannot issue an automatic invitation")
    assert(owner.ns.Access:Officer(first.full,true))
    world:Advance(4)
    check(first.ns.Access:Can("invite"),"delegate invite privileges to a second guild")
    local marker=assert(first.ns.GuildJoin:Marker())
    local names={first.full,"Mira East"}
    first.roster=names
    show(first,marker,true)
    local recruit=client(names[2],first.guild,nil,names)
    show(recruit,marker,true)
    world:Advance(20)
    connected(recruit,first)
    check(recruit.ns.Access:Home()==first.guild and recruit.ns.Access.account.owner==owner.full,
        "legacy guild info API preserves the local guild and network owner")
end

do
    local world,client,owner=setup("enUS")
    local a=owner.ns.Access
    local marker=assert(owner.ns.GuildJoin:Marker())
    local enrolled={owner.full,"No Marker","Wrong Network","Issuer Offline"}
    owner.roster=enrolled
    show(owner,marker)
    local missing=client(enrolled[2],owner.guild,nil,enrolled)
    show(missing,"Raid night")
    local wrong=client(enrolled[3],owner.guild,nil,enrolled)
    local id=a.account.id
    local other=(id:sub(1,1)=="a" and "b" or "a")..id:sub(2)
    show(wrong,(marker:gsub(id,other)))
    local offline=client(enrolled[4],owner.guild,nil,enrolled)
    local getRoster=offline.e.GetGuildRosterInfo
    offline.e.GetGuildRosterInfo=function(i)
        if i==1 then return owner.full,"Member",4,42,"Mage","","","",false,0,"MAGE" end
        return getRoster(i)
    end
    show(offline,marker)
    local foreign=client("Mira Elsewhere","ZDF Fernsehgarten")
    show(foreign,marker)
    local unlisted=client("Mira Unlisted",owner.guild,nil,{owner.full,"Mira Unlisted"})
    show(unlisted,marker)
    world:Advance(20)
    for _,c in ipairs({missing,wrong,offline,foreign,unlisted}) do
        check(not c.ns.Access:Active() and c.joins==0 and count(world,owner,c,"D")==0,
            "no invitation for "..c.full)
    end
    check(count(world,missing,owner,"U")==0 and count(world,offline,owner,"U")==0
        and count(world,foreign,owner,"U")==0,"missing, offline or foreign issuers do not get whispered")
    check(count(world,unlisted,owner,"U")>0,"issuer verifies its own roster even if applicant sees an issuer")
end

do
    -- Drop the applicant from the issuer's roster immediately after the
    -- personal invitation arrives and before the server delivers the claim.
    local world,client,owner=setup("deDE")
    local marker=assert(owner.ns.GuildJoin:Marker())
    local names={owner.full,"Mira West"}
    owner.roster=names
    show(owner,marker)
    local removed=client(names[2],owner.guild,nil,names)
    local chat=removed.e.C_ChatInfo
    local send=chat.SendAddonMessage
    chat.SendAddonMessage=function(prefix,data,...)
        if prefix=="GLA4" and data:sub(1,2)=="J|" then owner.roster={owner.full} end
        return send(prefix,data,...)
    end
    show(removed,marker)
    world:Advance(20)
    check(count(world,removed,owner,"J")>0,"member left after a real automatic ticket was issued")
    check(count(world,owner,removed,"K")==0 and not removed.ns.Access:Active() and removed.joins==0,
        "an unlisted applicant cannot finish automatic redemption")
    local request
    for _,m in ipairs(world.sent) do if m.data:sub(1,2)=="J|" then request=m.data end end
    removed:logout()
    owner.roster=names
    world:Advance(75)
    owner:event("CHAT_MSG_ADDON","GLA4",request,"WHISPER",removed.full)
    check(count(world,owner,removed,"K")==0,"an old automatic ticket stays expired after rejoining the guild")
end

for _,change in ipairs({"guild","marker","faction"}) do
    local stage=change=="guild" and "D" or "K"
    local world,client,owner=setup("enUS")
    local marker=assert(owner.ns.GuildJoin:Marker())
    local names={owner.full,"Mira South"}
    owner.roster=names
    show(owner,marker)
    local candidate=client(names[2],owner.guild,nil,names)
    candidate.click(candidate.ns.Welcome.join)
    candidate.click(candidate.ns.Welcome.next)
    local chat=owner.e.C_ChatInfo
    local send=chat.SendAddonMessage
    chat.SendAddonMessage=function(prefix,data,...)
        if prefix=="GLA4" and data:sub(1,2)==stage.."|" then
            if change=="faction" then candidate.e.UnitFactionGroup=function() return "Neutral" end
            elseif stage=="D" then candidate.guild="ZDF Fernsehgarten"
            else candidate.e.C_GuildInfo.GetInfoText=function() return "" end end
        end
        return send(prefix,data,...)
    end
    show(candidate,marker)
    world:Advance(16)
    check(count(world,owner,candidate,stage)>0,"membership changed during "..stage.." delivery")
    check(not candidate.ns.Access.account and not candidate.ns.Access.pending and candidate.joins==0,
        "the applicant rechecks the guild and marker before accepting "..stage)
    if stage=="K" then
        local v=candidate.ns.AccessUI
        check(v.panels.join.guild:IsEnabled() and v.panels.join.join:IsEnabled() and not v.waiting
            and v.status:GetText()==candidate.ns.Access:Status() and candidate.ns.Access.problem,
            "a rejected confirmation restores both buttons and displays the reason")
    end
end

do
    local world,client,owner=setup("deDE")
    local marker=assert(owner.ns.GuildJoin:Marker())
    local names={owner.full,"Mira Join","Mira Create","Mira Manual"}
    owner.roster=names
    show(owner,marker)
    local join=client(names[2],owner.guild,nil,names)
    local create=client(names[3],owner.guild,nil,names)
    local manual=client(names[4],owner.guild,nil,names)
    join.click(join.ns.Welcome.join)
    join.click(join.ns.Welcome.themes.classic)
    create.click(create.ns.Welcome.create)
    manual.click(manual.ns.Welcome.join)
    manual.click(manual.ns.Welcome.next)
    local edit=manual.ns.AccessUI.panels.join.code
    edit:SetText("GL4.partial")
    for _,c in ipairs({join,create,manual}) do show(c,marker) end
    world:Advance(20)
    connected(join,owner)
    check(join.ns.db.style=="classic","joining from options respects the selected style")
    check(not create.ns.Access:Active() and count(world,create,owner,"U")==0,
        "choosing to create a network suspends auto-join")
    check(not manual.ns.Access:Active() and count(world,manual,owner,"U")==0 and edit:GetText()=="GL4.partial",
        "a manual invitation draft is never replaced")
    manual.click(manual.ns.AccessUI.panels.join.join)
    world:Advance(10)
    check(not manual.ns.Access:Active() and count(world,manual,owner,"U")==0,
        "an invalid manual invitation does not fall back to another network")
end
do
    local world,client,owner=setup("enUS")
    local create=client("Mira Create",owner.guild)
    local manual=client("Mira Manual",owner.guild)
    local locked=client("Mira Locked",owner.guild)
    local waiting=client("Mira Waiting",owner.guild)
    local pinned=client("Mira Pinned",owner.guild)
    for _,c in ipairs({create,manual,locked,waiting,pinned}) do
        local chat=c.e.C_ChatInfo
        local send=chat.SendAddonMessage
        chat.SendAddonMessage=function(prefix,data,distribution,...)
            if distribution=="GUILD" then c.broadcast=true;return 0 end
            return send(prefix,data,distribution,...)
        end
        show(c,"")
    end
    create.click(create.ns.Welcome.create)
    manual.click(manual.ns.Welcome.join)
    manual.click(manual.ns.Welcome.next)
    manual.ns.AccessUI.panels.join.code:SetText("GL4.partial")
    locked.locked=true
    assert(waiting.ns.Access:Join(assert(owner.ns.Access:Invite("personal",waiting.full))))
    show(pinned,assert(owner.ns.GuildJoin:Marker()))
    owner:logout()
    world:Advance(15)
    check(not create.broadcast and not manual.broadcast and not locked.broadcast and not waiting.broadcast,
        "creation, manual draft, chat lock and pending manual claim suppress discovery")
    check(pinned.broadcast and not pinned.ns.Access.account,"an offline pin permits lookup but never grants automatic entry")
    check(waiting.ns.Access.pending and not waiting.ns.Access.pending.auto,"the pending personal claim keeps priority")
    locked.locked=false
    world:Advance(6)
    check(locked.broadcast,"discovery resumes after the chat restriction ends")
end
-- A manual invitation needs the original issuer's confirmation. A missing
-- roster row is not a logout, but a known offline issuer must not be probed.
for _,kind in ipairs({"personal","guest"}) do
    local world,client,owner=setup(kind=="personal" and "enUS" or "deDE")
    local names={owner.full,"Nora West"}
    local code=assert(owner.ns.Access:Invite(kind,names[2],1,true,true))
    local saved=owner:logout()
    local recruit=client(names[2],owner.guild,nil,names)
    local a=recruit.ns.Access
    local info=recruit.e.GetGuildRosterInfo
    recruit.e.GetGuildRosterInfo=function(i)
        if i==1 then return names[1].."-HiddenShard","Member",4,42,"Mage","","","",false,0,"MAGE" end
        return info(i)
    end
    local ok,message=a:Join(code)
    check(ok and a.pending and message==recruit.ns.L["Redeeming invitation. The issuer must be online."],
        kind.." waits without claiming that the request was sent")
    world:Advance(22)
    check(not a:Active() and count(world,recruit,owner,"J")==0,kind.." skips all retries to an offline issuer")
    if kind=="guest" then
        world:Advance(39)
        check(not a.pending and not a:Active() and count(world,recruit,owner,"J")==0,
            "waiting for a guest issuer never extends the one-minute deadline")
        assert(a:Join(code))
    else
        world:Advance(36) -- The next regular retry would be after the deadline.
    end
    owner=client(names[1],owner.guild,saved,names)
    recruit.e.GetGuildRosterInfo=info
    recruit:event("GUILD_ROSTER_UPDATE")
    world:Advance(10)
    check(a:Active() and a:Role()==(kind=="guest" and "guest" or "member")
        and count(world,recruit,owner,"J")==1,kind.." resumes once and still requires a genuine response")
end
do
    local world,client,owner=setup("enUS")
    for _,guild in ipairs({owner.guild,"ZDF Fernsehgarten"}) do
        local name=guild==owner.guild and "Nora East" or "Nora South"
        local recruit=client(name,guild)
        assert(recruit.ns.Access:Join(assert(owner.ns.Access:Invite("personal",name))))
        check(count(world,recruit,owner,"J")==1,"missing and cross-guild issuers are not considered offline")
        world:Advance(5)
        check(recruit.ns.Access:Active(),"an issuer outside the roster can still confirm a personal invitation")
    end
end
-- A pinned officer can be offline or playing without the addon. In either
-- case a regular helper can offer only the pinned network after confirmation.
for _,online in ipairs({false,true}) do
    local world,client,owner=setup("enUS")
    local a=owner.ns.Access
    local pin=assert(owner.ns.GuildJoin:Marker())
    local names={"Nora West","Sola North"}
    local helper=client(names[1],owner.guild,nil,names)
    helper.ns.AccessUI:Close()
    assert(helper.ns.Access:Join(assert(a:Invite("member"))))
    world:Advance(12)
    assert(helper.ns.Access.account.memberDiscovery)
    local id=a.account.id
    owner:logout()
    if online then names[3]=owner.full end
    local recruit=client(names[2],owner.guild,nil,names)
    show(helper,pin)
    show(recruit,pin)
    local chat=recruit.e.C_ChatInfo
    local send=chat.SendAddonMessage
    chat.SendAddonMessage=function(prefix,data,distribution,target)
        if distribution~="GUILD" then return send(prefix,data,distribution,target) end
        helper:event("CHAT_MSG_ADDON",prefix,data,distribution,recruit.full)
        return 0
    end
    local g=recruit.ns.GuildJoin
    world:Advance(7)
    if online then
        check(not g.query and count(world,recruit,owner,"U")==1,"named issuer has first priority")
        world:Advance(20)
    end
    assert(g.query)
    recruit:event("CHAT_MSG_ADDON","GLA4","W|"..g.query.token.."|1111111111111111|2|Other|Other Owner|"..owner.guild,
        "WHISPER",helper.full)
    local offers=g:Options()
    check(#offers==1 and offers[1].id==id and offers[1].issuer==helper.full
        and not recruit.ns.Access.account and not recruit.ns.Access.pending,"pin permits only a matching, explicit offer")
    assert(g:Choose(id))
    world:Advance(12)
    connected(recruit,helper)
    check(not helper.ns.Access:Can("invite") and not helper.ns.GuildJoin:Marker(),"fallback grants no officer rights")
end
print("Guild onboarding: "..checks.." checks passed (offline)")
