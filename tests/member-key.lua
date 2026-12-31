-- Exercise the copy and join fields before the native guild name is ready.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
for _,locale in ipairs({"enUS","deDE"}) do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(name,guild)
        return login(name,guild,nil,nil,true,locale,"Horde",nil,{region=3,pvp=true})
    end
    local issuer=join("Mira North","stories")
    local ns=issuer.ns
    local access,ui=ns.Access,ns.AccessUI
    ui:Close()
    local master=ns.Crypto.SHA256("offline key usability fixture")
    assert(access:Create(ns.db.label,ns.db.guilds,master))
    ui:Open()
    issuer.click(ui.nav.invite)
    local panel=ui.panels.invite
    check(ui.kind=="member" and panel.issue:IsVisible(),"reusable is the default invitation")
    issuer.click(panel.issue)
    issuer.click(panel.reveal)
    local code=ui.copy.edit:GetText()
    check(code==ui.pendingCode and code:sub(1,4)=="GL4." and #code>255,"copy the whole reusable key")
    check(panel.marker:GetText()==ns.GuildJoin:Marker() and not panel.marker:GetText():find(master,1,true),
        "only a separate public marker belongs in the guild information")
    issuer:logout()

    local function enter(c,text)
        local welcome=c.ns.Welcome
        c.click(welcome.join);c.click(welcome.next)
        local p=c.ns.AccessUI.panels.join
        p.code:SetText(text)
        c.click(p.join)
        check(p.code:GetText()=="","never retain the invitation in the form")
    end
    local a=join("Roberto Blinko","stories")
    enter(a,code)
    check(a.ns.Access:Active() and a.ns.Welcome.step=="finish","first guild redeems key without issuer")
    local b=join("Hans Werneri",nil)
    b.e.IsInGuild=function() return true end
    enter(b,code:sub(1,124).."\n "..code:sub(125))
    check(b.ns.Access.pending and b.ns.Access.pending.member and not b.ns.Access:Active(),"wait for native data")
    world:Advance(3)
    b.guild=" ZDF Fernsehgarten "
    world:Advance(3)
    check(b.ns.Access:Active() and b.ns.Access.account.home=="ZDF Fernsehgarten" and b.ns.Welcome.step=="finish",
        "reuse the same code in the second guild after its name becomes available")
    for _,m in ipairs(world.sent) do
        assert(not m.data:find(code,1,true) and not m.data:find(master,1,true),"never send the reusable credential")
    end
    local c=join("Paula North",nil)
    c.e.IsInGuild=function() return true end
    enter(c,code)
    c.ns.AccessUI:Close()
    c.guild="stories"
    world:Advance(4)
    check(not c.ns.Access.pending and not c.ns.Access:Active(),"closing the window cancels late guild lookup")
    local d=join("Paula West","Other guild")
    enter(d,code)
    check(not d.ns.Access.pending and not d.ns.Access:Active(),"unlisted guild cannot redeem a reusable invitation")
    local e=join("Paula South",nil)
    e.e.IsInGuild=function() return false end
    enter(e,code)
    check(not e.ns.Access.pending and not e.ns.Access:Active(),"guildless first login needs personal invitation")
    local x=join("Paula East","stories")
    enter(x,master)
    check(not x.ns.Access:Active() and not x.ns.Access.pending,"master key is not an invitation")
end
print("Reusable keys: "..checks.." checks passed (offline)")
