-- Supply one or more unpacked release versions, or test all supported
-- GL4 releases. See docs/TEST-RESULTS.md for the git archive layout.
local versions={...}
if #versions==0 then
    versions={"0.4.0","0.5.0","0.6.0","0.7.0","0.8.0","1.0.0","1.0.1","1.1.0",
        "1.1.1","1.2.0","1.2.1","1.3.0","1.3.1","1.4.0","1.5.0","1.6.0","1.6.1","1.7.0","1.8.0","1.9.0","1.15.0","1.16.0","1.17.0","1.18.0","1.20.1","1.21.0","1.22.0","1.22.1"}
end

-- Use the actual 1.6.1 formatter and service transport. Older players must
-- see both times and be able to sign up, even across a UTC day boundary.
local function checkEvents(world,old,current)
    local prior,latest=old.ns.Features,current.ns.Features
    local raid=assert(latest:AddRaidEvent("UBRS","2032-03-01 00:05","OG",120))
    local original=assert(prior:AddRaidEvent("MC","2032-03-03 20:00","UC",90))
    world:Advance(20)
    local function verifyOldView(pull,invite,place)
        local event=assert(prior:Find(raid.id),"1.6.1 did not receive the scheduled event")
        local title,details=prior:FormatRecord(event)
        assert(title=="UBRS" and details:find(invite,1,true) and details:find(pull,1,true)
            and details:find(place,1,true),"1.6.1 must display invite, pull and meeting point")
        assert(tonumber(event.fields[4])==old.ns.Community.ParseUTC(pull)
            and event.fields[5]=="120","1.6.1 must use the pull for sorting and expiry")
    end
    verifyOldView("2032-03-01 00:05","2032-02-29 23:50","OG")
    local received=assert(latest:Find(original.id),"missing 1.6.1 event")
    local pull,invite=current.ns.Community.EventTimes(received)
    assert(pull=="2032-03-03 20:00" and not invite and received.fields[5]=="90",
        "a prior schedule must keep its duration without inventing an invite time")
    assert(prior:RespondEvent(raid.id,"yes","Tank",""))
    assert(latest:RespondEvent(original.id,"yes","Healer",""))
    world:Advance(20)
    assert(latest:EventRoster(raid.id).roles.Tank==1 and prior:EventRoster(original.id).roles.Healer==1,
        "RSVPs must reach both organizers")
    assert(latest:UpdateEvent(raid.id,"UBRS","2032-03-01 00:10","UC","2032-02-29 23:40"))
    world:Advance(20)
    verifyOldView("2032-03-01 00:10","2032-02-29 23:40","UC")
    assert(prior:EventRoster(raid.id).roles.Tank==1,"rescheduling must preserve the older client's signup")
end

for _,v in ipairs(versions) do
    for _,oldHost in ipairs({true,false}) do
        local w,_,login=assert(loadfile("tests/access.lua"))("benchmark")
        local host=login("Host","stories",nil,nil,false,nil,nil,oldHost and v)
        local partner=login("Partner","ZDF Fernsehgarten",nil,nil,false,nil,nil,not oldHost and v)
        local old=oldHost and host or partner
        assert(old.ns.VERSION==v)
        assert(host.ns.Access:Create(host.ns.db.label,host.ns.db.guilds,host.ns.Crypto.SHA256("offline QA profile")))
        assert(partner.ns.Access:Join(assert(host.ns.Access:Invite("member"))))
        w:Advance(15)
        assert(#host.ns.Model:Rows()==2 and #partner.ns.Model:Rows()==2)
        if v=="1.6.1" then checkEvents(w,old,oldHost and partner or host) end
        assert(host.ns.Access:Officer(partner.full,true))
        w:Advance(2)
        assert(host.ns.Access:Invite("guest","QA Guest",1,true,true))
        local note=assert(old.ns.Features:PostNotice("Test data"))
        if v=="1.17.0" then
            -- The historical fixture extracts only the core. Register the
            -- bundled provider before creating a list with its original API.
            old.ns.Plugins:Install(old.ns.Plugins.byID.craft)
            assert(old.ns.Features:OfferCraft("Alchemy",old.ns.RECIPE_PREFIX.."Prior potion / Older elixir"))
        end
        old.ns.Model:SetFavorite("QA Favorite",true)
        local cfg=old.ns.Copy(old.ns.db);cfg.style="classic";cfg.sharing.stories={send={zone=false},receive={}}
        assert(old.ns:ApplyConfig(cfg))
        w:Advance(180)
        assert(#host.ns.Model:Rows()==2 and #partner.ns.Model:Rows()==2)
        if v=="1.7.0" or v=="1.8.0" or v=="1.9.0" then
            assert(old.ns.Access:SetProfile("Mira",old.full))
            old.ns.Access.account.chess={elo=1216,wins=1,losses=0,draws=0}
        end
        if v=="1.9.0" then
            local draft=assert(old.ns.BiS:Preview("type,name,item_id\nwishlist,QA Alt,19019"))
            assert(old.ns.BiS:Apply(draft))
            assert(old.ns.Plugins:SetEnabled("bis",false))
        end
        if v=="1.21.0" then
            -- The extracted historical core includes the registry and storage.
            -- Simulate one default-on profile and one explicit opt-in.
            local plugins=old.ns.Plugins
            plugins:Install(plugins.byID.loot)
            assert(plugins:IsEnabled("loot") and plugins.store.loot.enabled==nil)
            old.ns.Loot:SetGrouped(true)
            if oldHost then
                assert(plugins:SetEnabled("loot",false) and plugins:SetEnabled("loot",true))
            end
        end
        local id,key,channel=old.ns.Access.account.id,old.ns.Access.key,old.ns.db.channel
        local originalDiscovery=old.ns.Access.account.discovery
        local memberDiscovery=old.ns.Access.account.memberDiscovery==true
        local profile=old:logout()
        w:Advance(2)
        local alt=login("QA Alt",nil,profile,nil,true,"deDE")
        assert(alt.ns.Access:Active() and alt.ns.Access:Role()=="twink" and alt.ns.db.style=="classic")
        assert(not alt.ns.Ranks:Can("invite") and not alt.ns.Ranks:Can("assign"),"upgraded alt has no admin powers")
        assert(not alt.ns:Allows("stories","zone","send"))
        if v=="1.7.0" or v=="1.8.0" or v=="1.9.0" then
            local board=alt.ns.ChessStandings:Rows()
            assert(#board==1 and board[1].mine and board[1].name==old.full and board[1].elo==1216)
            assert(alt.ns.Access:Profile()=="Mira")
        end
        if v=="1.9.0" then
            assert(alt.ns.Plugins:IsInstalled("bis") and not alt.ns.Plugins:IsEnabled("bis"))
            assert(alt.ns.Plugins:SetEnabled("bis",true) and #alt.ns.BiS:LocalRows()==1)
            assert(alt.ns.Plugins:IsEnabled("games") and not alt.ns.Plugins:IsEnabled("loot"))
        end
        if v=="1.21.0" then
            assert(alt.ns.Plugins:IsEnabled("loot")==oldHost,"manual opt-in survives, implicit enablement expires")
            assert(alt.ns.Plugins.store.loot.data.groupPlayers,"previously saved Loot settings are retained")
        end
        local main=login(old.name,old.guild,alt:logout(),nil,true,"enUS")
        if v=="1.21.0" then
            assert(main.ns.Plugins:IsEnabled("loot")==oldHost)
            assert(main.ns.Plugins:SetEnabled("loot",true) and main.ns.Loot:Grouped())
        end
        assert(main.ns.Access:Active() and main.ns.Access:Role()==(oldHost and "admin" or "officer"))
        local a=main.ns.Access
        assert(a.account.id==id and a.key==key and main.ns.db.channel==channel)
        assert(a.account.discovery==originalDiscovery and not a.account.revokeOnLeave
            and (a.account.memberDiscovery==true)==memberDiscovery,"upgrades keep the original discovery and officer permissions")
        if v=="1.17.0" then
            assert(#main.ns.Network:RecipeRows("prior alchemy")==1 and #main.ns.Network:RecipeRows("older")==1)
            assert(#main.ns.Network:RecipeRows("",{mode="special"})==0)
        end
        if oldHost and v=="1.16.0" then
            assert(a.account.discovery and main.ns.GuildPolicy:Set(a.account.guilds,true,false,true))
            w:Advance(20)
            assert(partner.ns.Access.account.memberDiscovery and a.account.id==id and a.key==key)
        end
        if oldHost and v=="1.15.0" then
            assert(main.ns.GuildPolicy:Set(a.account.guilds,true,false))
            w:Advance(20)
            assert(partner.ns.Access.account.discovery and partner.ns.Access:Role()=="officer")
            assert(a.key==key and a.account.id==id and main.ns.db.channel==channel)
        end
        assert(main.ns.Features:Find(note.id) and main.ns.Model:IsFavorite("QA Favorite"))
        if v=="1.17.0" or v=="1.18.0" then
            -- Upgrade the actual main after the alt. Preserve historical
            -- officer access until the owner deliberately changes it.
            local owner=oldHost and main or host
            local officer=oldHost and partner or main
            w:Advance(25)
            local ranks=owner.ns.Ranks
            assert(officer.ns.Ranks:For().id=="officer" and officer.ns.Ranks:Can("invite"))
            if oldHost then assert(not officer.ns.Ranks:Can("assign")) end
            local ok,reason,rankID=ranks:Create("Organizer")
            assert(ok,reason)
            assert(ranks:Assign(officer.full,rankID))
            w:Advance(25)
            assert(officer.ns.Ranks:For().id==rankID and not officer.ns.Access:Can("invite"))
            assert(not officer.ns.Access.account.officers[officer.full:lower()])
            assert(a.key==key and a.account.id==id and main.ns.db.channel==channel)
        end
        main.e.SlashCmdList.GUILDLOOMCHAT("Test :heart:")
        assert(main.editor=="/7 Test :heart:")
        main.e.GuildLoom_ToggleMain()
        assert(main.ns.UI.window:IsShown())
        print(v.." mixed host="..tostring(oldHost).." pair, upgrade via guildless alt, main, saved role, notice, privacy, favorite, draft, keybinding OK")
    end
end
