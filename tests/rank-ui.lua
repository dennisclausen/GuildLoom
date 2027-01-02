-- Exercise the same controls used by the network owner and by ordinary
-- members. Neither tester is a WoW guild master.
local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local function scenario(style,locale)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(name,guild)
        local c=login(name,guild,{GuildLoomDB={style=style}},nil,true,locale,"Horde",nil,{region=3,pvp=true})
        c.e.GetGuildInfo=function() return guild,"Recruit",5 end
        c.ns.AccessUI:Close()
        return c
    end
    local c=join("Mira North","Moonwatch")
    local ns,click=c.ns,c.click
    local A,R,V=ns.Access,ns.Ranks,ns.RankUI
    assert(A:Create("Northern Lights",{c.guild,"Wild Hearth"},ns.Crypto.SHA256("offline rank controls")))
    local other=join("Aria West","Wild Hearth")
    assert(other.ns.Access:Join(assert(A:Invite("member"))))
    world:Advance(16)
    assert(A:Peer(other.full))
    c.e.SlashCmdList.GUILDLOOM("ranks")
    local f,p,m=V.window,V.editor,V.members
    check(f and f:IsVisible() and V.tab=="ranks" and not m:IsVisible(),"slash command opens the ranks editor")
    check(V.original.id==R:Default() and not p.default:IsEnabled(),"the default rank is initially selected")
    check(p.add:IsEnabled() and p.matrix.controls.events:IsEnabled(),"an ordinary guild member can manage a network they own")
    check(not p.matrix.controls.assign:IsEnabled() and not p.matrix.controls.invite:IsEnabled(),"default rank cannot grant administrative permissions")
    check(not p.matrix.controls.lootPublish:IsEnabled(),"default rank cannot grant loot publishing")
    for _,permission in ipairs(R.permissions) do
        check(p.matrix.controls[permission.key].label:GetText():find(permission.label,1,true),"permission has a labeled toggle")
    end
    click(p.rows[1])
    check(not p.matrix.controls.events:IsEnabled() and not p.down:IsEnabled(),"owner access and position are fixed")
    click(p.rows[2])
    check(not p.default:IsEnabled() and not p.delete:IsEnabled(),"the built-in officer rank cannot be deleted or made default")
    click(p.add)
    check(p.creation:IsVisible() and not p.create:IsEnabled(),"empty names cannot be submitted")
    p.newName:SetText("Navigator")
    click(p.create)
    local id=V.original.id
    check(R.byID[id].name=="Navigator" and p.form:IsVisible(),"fresh rank selected after creation")
    click(p.matrix.controls.lootPublish);click(p.save)
    check(R.byID[id].permissions.lootPublish and not p.default:IsEnabled(),"loot publishing is configurable on a non-default rank")
    click(p.matrix.controls.lootPublish);click(p.save)
    local index=R.order[id]
    click(p.up)
    check(R.order[id]==index-1 and V.original.id==id,"rank moves up without losing selection")
    click(p.down)
    check(R.order[id]==index,"rank moves back down")
    p.name:SetText("Scout")
    click(p.matrix.controls.events)
    click(p.matrix.controls.plugin_games)
    click(p.appearance)
    click(p.look.colors.ff8080)
    check(p.hex:GetText()=="ff8080","swatches update the editable color value")
    p.hex:SetText("ffzz")
    check(not p.save:IsEnabled(),"invalid hex colors cannot be saved")
    p.hex:SetText("#B4a1f2")
    click(p.look.icons.games)
    click(p.look.animation.officer)
    click(p.look.sound.on)
    ns:Changed();V:Refresh()
    check(R.byID[id].name=="Navigator" and p.name:GetText()=="Scout" and V.dirty,"draft survives a background refresh without publishing")
    click(f.tabs.members)
    check(V.tab=="ranks" and V.dirty,"accidental tab switch does not lose a draft")
    click(p.save)
    local saved=R.byID[id]
    check(saved.name=="Scout" and saved.color=="b4a1f2" and saved.icon=="games","custom rank name, icon and hex color saved")
    check(saved.animation=="officer" and saved.sound=="on","per-rank login options saved")
    check(not saved.permissions.events and not saved.permissions.plugin_games,"feature and plugin permissions are independent")
    click(p.permissions)
    click(p.default)
    check(R:Default()~=id,"changing the default requires confirmation")
    click(p.default)
    check(R:Default()==id and not p.delete:IsEnabled() and R:For(other.full).id~=id,"existing ranks are kept when choosing a new default")
    click(p.rows[R.order.member]);click(p.default);click(p.default)
    check(R:Default()=="member","previous default can be restored")
    click(f.tabs.members)
    check(m.pick:IsEnabled() and V.member==other.full,"assignment opens on the first permitted main")
    m.search:SetText("ARIA")
    check(m.rows[1].member.name==other.full and not m.rows[2]:IsVisible(),"search selects another guild's main")
    click(m.rows[1]);click(m.pick)
    check(m.menu:IsVisible() and not m.apply:IsEnabled(),"choosing a rank uses an explicit dropdown")
    local choice
    for _,b in ipairs(m.choices) do if b.rank and b.rank.id==id then choice=b end end
    click(choice)
    check(m.apply:IsEnabled() and not m.menu:IsVisible() and R:For(other.full).id~=id,"selection does not assign yet")
    local revised=ns.Copy(R.byID[id]);revised.permissions.craft=false
    assert(R:Save(id,revised))
    check(not m.apply:IsEnabled() and not V.choice,"a changed permission invalidates the pending selection")
    click(m.pick);click(choice)
    click(m.apply)
    check(R:For(other.full).id==id and not m.apply:IsEnabled(),"assignment applies to the selected main")
    m.search:SetText("no match")
    check(m.empty:IsVisible() and not m.pick:IsVisible() and not m.apply:IsEnabled(),"empty search clears stale controls")
    click(f.tabs.history)
    check(V.history.rows[1].change:GetText():find(other.full,1,true),"history records the affected main")
    click(f.tabs.ranks)
    click(p.rows[R.order[id]])
    click(p.delete)
    check(R.byID[id],"deleting a rank needs confirmation")
    click(p.delete)
    check(not R.byID[id] and R:For(other.full).id==R:Default(),"deleting the custom rank restores default membership")
    click(f.tabs.titles)
    check(ns.SuiteUI.window:IsVisible() and ns.SuiteUI.tab=="office" and not f:IsVisible(),"titles open separately from rank permissions")
    click(ns.SuiteUI.window.ranks)
    check(f:IsVisible() and not ns.SuiteUI.window:IsVisible(),"the hub opens a single rank window")
    ns.AccessUI:Open("members")
    click(ns.AccessUI.panels.members.ranks)
    check(V.tab=="members" and V.members:IsVisible(),"member management links directly to the assignment panel")
    local view=other.ns.RankUI
    view:Open()
    check(not view.editor.add:IsEnabled() and not view.editor.matrix.controls.chat:IsEnabled(),
        "a regular network member can read but cannot edit the matrix")
    other.click(view.window.tabs.members)
    check(not view.members.pick:IsEnabled() and not view.members.apply:IsEnabled(),"ordinary members cannot assign themselves ranks")
    local third=join("Dara East","Moonwatch")
    assert(third.ns.Access:Join(assert(A:Invite("member"))))
    world:Advance(14)
    local officer=ns.Copy(R.byID.officer);officer.permissions.assign=true
    assert(R:Save("officer",officer))
    assert(R:Assign(other.full,"officer"))
    world:Advance(30)
    local list=view.members
    list.search:SetText("Dara")
    check(list.pick:IsEnabled() and list.rows[1].member.name==third.full,"a delegate can open the picker for a lower rank")
    other.click(list.pick)
    local trial
    for _,b in ipairs(list.choices) do if b.rank and b.rank.id=="trial" then trial=b end end
    other.click(trial);other.click(list.apply)
    check(not list.apply:IsEnabled() and other.ns.Ranks:IsPending(third.full),"an assignment request waits for the owner")
    world:Advance(35)
    check(not other.ns.Ranks:IsPending(third.full) and list.apply.label:GetText()==other.ns.L["Assign rank"]
        and view.window.status:GetText()==other.ns.L["Role saved."] and R:For(third.full).id=="trial",
        "owner confirmation clears both pending messages")
    c:logout();world:Advance(3)
    check(not list.pick:IsEnabled() and list.note:GetText()==other.ns.L["The owner must be online to confirm this assignment."],
        "the picker reports when the owner cannot confirm")
end
local function maximum()
    local _,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","Moonwatch",nil,nil,true,"enUS","Horde",nil,{region=3,pvp=true})
    local ns,click=c.ns,c.click
    assert(ns.Access:Create("Northern Lights",{c.guild,"Wild Hearth"},ns.Crypto.SHA256("offline pagination")))
    local V,R=ns.RankUI,ns.Ranks
    V:Open("ranks")
    local p=V.editor
    for i=1,R.limit-#R:List() do assert(R:Create("Extra "..i)) end
    check(not p.add:IsEnabled() and p.pager.next:IsEnabled(),"bounded rank storage exposes another page")
    click(p.pager.next)
    check(p.rows[1]:IsVisible() and p.rows[1].rank.id==R:List()[12].id,"later ranks remain selectable")
    local a=ns.Access.account
    for i=1,16 do
        local name="Ari "..string.char(64+i).."ay"
        a.known[name:lower()]={name=name,main=name,role="member"}
    end
    click(V.window.tabs.members)
    local m=V.members
    click(m.pager.next)
    check(m.rows[5]:IsVisible() and not m.rows[6]:IsVisible(),"the last page removes stale rows")
    click(m.pick);click(m.options.next)
    local b=m.choices[1]
    check(b:IsVisible() and b.rank.id:match("^r%d+$"),"an extra page exposes lower custom ranks")
    local target,id=V.member,b.rank.id
    click(b);click(m.apply)
    check(R:For(target).id==id,"dropdown pages cannot redirect assignments to an earlier row")
    ns.Access:Leave()
    check(not V.window:IsVisible(),"leaving the network hides its member list")
end
scenario("modern","deDE")
scenario("classic","enUS")
maximum()
print("Rank UI: "..checks.." checks passed (offline)")
