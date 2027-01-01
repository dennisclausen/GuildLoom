-- Use the real forms and saved account in both locales. A guild list edit
-- must never rewrite access, even if an old invitation is still in use.
for _,locale in ipairs({"enUS","deDE"}) do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(name,guild,save)
        return login(name,guild,save,nil,true,locale,"Horde",nil,{pvp=true,region=3})
    end
    local host=join("Mira North","Oak")
    local ns,click=host.ns,host.click
    local v,g,a,w=ns.AccessUI,ns.GuildJoin,ns.Access,ns.Welcome
    click(w.create)
    assert(w.example:GetText()==ns.L["Your network"] and not v.offer:IsShown())
    click(w.next)
    assert(v.panels.create.name:GetText()=="" and v.panels.create.guilds:GetText()=="Oak")
    v:Close()
    assert(a:Create("Northern lights",{"Oak","Ash","Fir"},ns.Crypto.SHA256("offline guild form")))
    local id,key,channel=a.account.id,a.key,a.account.channel
    local old=assert(a:Invite("member"))
    local personal=assert(a:Invite("personal","Lars Lake"))
    local guest=assert(a:Invite("guest","Ina Lake",1,true,true))
    v:Open()
    click(v.nav.invite)
    assert(v.panels.invite.markerHint:GetText():find(locale=="deDE" and "Angebot" or "join offer",1,true))
    click(v.nav.guilds)
    local p=v.panels.guilds
    assert(p:IsShown() and p.discover and not p.revoke and p.names:GetText()=="Oak\nAsh\nFir")
    p.names:SetText("Oak\nFir\nPine, Inc")
    click(p.pause)
    click(p.save)
    assert(p.confirm and not a.account.revokeOnLeave and a.account.guilds[2]=="Ash")
    p.names:SetText("Oak\nFir\nCedar")
    click(p.save)
    assert(not a.account.revokeOnLeave,"edited list must be confirmed again")
    click(p.save)
    assert(a.account.revokeOnLeave and a.account.id==id and a.key==key and a.account.channel==channel)
    assert(table.concat(a.account.guildSlots,",")=="1,3,0")
    ns.db.style="classic"
    v:Refresh()
    click(p.find);click(p.save)
    assert(not a.account.discovery and p.find.label:GetText()==ns.L["Guild discovery off"])
    p.names:SetText("Oak\nFir")
    click(v.nav.members);click(v.nav.guilds)
    assert(p.names:GetText()=="Oak\nFir\nCedar","navigation must discard unsaved drafts")
    v:Close()
    local member=join("Edda South","Fir")
    local newest=join("Neri West","Cedar")
    local friend=join("Lars Lake","Oak")
    local visitor=join("Ina Lake",nil)
    assert(member.ns.Access:Join(old) and newest.ns.Access:Join(assert(a:Invite("member"))))
    assert(friend.ns.Access:Join(personal) and visitor.ns.Access:Join(guest))
    world:Advance(30)
    for _,c in ipairs({member,newest,friend}) do
        local b=c.ns.Access
        assert(b:Active() and b.key==key and b.account.id==id and b.account.revokeOnLeave)
        assert(b.account.policyRevision==a.account.policyRevision and a:Peer(c.full))
        c.ns.AccessUI:Open()
        assert(not c.ns.AccessUI.nav.guilds:IsShown())
        c.ns.AccessUI:Close()
    end
    assert(a:Peer(member.full).home=="Fir" and a:Peer(newest.full).home=="Cedar")
    assert(visitor.ns.Access:Active() and visitor.ns.Access:Role()=="guest")
    local saved=host:logout()
    local restored=join("Mira North","Oak",saved)
    assert(restored.ns.Access:Active() and restored.ns.Access.key==key)
    assert(not restored.ns.Access.account.discovery and restored.ns.Access.account.revokeOnLeave)
    local alt=join("Alto West",nil,newest:logout())
    assert(alt.ns.Access:Role()=="twink" and alt.ns.Access.account.home=="Cedar")
    local former=join("Neri West",nil,alt:logout())
    former.e.IsInGuild=function() return former.guild~=nil end
    world:Advance(35)
    local paused=former.ns.AccessUI
    assert(former.ns.Access:Paused() and paused.page=="leave" and not paused.nav.join:IsShown())
    assert(not former.ns.Access:Join(old) and former.ns.Access:Paused(),"setup cannot replace paused access")
    former.guild="Cedar"
    world:Advance(6)
    assert(former.ns.Access:Active() and former.ns.Access.key==key and paused.page=="members")
    local localSettings=restored.ns.Copy(restored.ns.db)
    localSettings.label="Local title"
    assert(restored.ns:ApplyConfig(localSettings))
    assert(restored.ns.Access:Rotate(ns.Crypto.SHA256("offline rotation")))
    assert(restored.ns.Access.account.networkLabel=="Northern lights" and restored.ns.db.label=="Local title")
    assert(not restored.ns.Access.account.discovery and restored.ns.Access.account.revokeOnLeave)
end
print("Guild setup UI, pre-edit invitations, new slots and account continuity passed")
