local ns, check = ...
-- Callbacks for the additional network panels share the frame fixture in ui.lua.
local function click(b) assert(b.scripts.OnClick)(b) end
local function load(name) assert(loadfile("GuildLoom/"..name..".lua"))("GuildLoom",ns) end
assert(ns.Access:Active())
local prefs=ns.Copy(ns.db)
prefs.shareRoster,prefs.sharing=true,{}
assert(ns:ApplyConfig(prefs))
ns.Model:Reset()
local previousAccessUI=ns.AccessUI
local opened=0
ns.AccessUI={Open=function() opened=opened+1 end}
ns.Features={Reconfigure=function() end, Self=function() return "Player-ForeverPvE","stories" end,
    List=function() return {{owner="Team-ForeverPvE",guild="stories",fields={"Schmied","Dolch"}}} end}
ns.Features.CraftSources=ns.Features.List
load("Network")
dofile("tests/craft-fixture.lua")(ns)
load("NetworkUI")
local v,a=ns.NetworkUI,ns.Network
for _,style in ipairs({"modern","classic"}) do
    ns.db.style=style
    ns.UI:Refresh()
    v:Open("privacy")
    local p=v.panels.privacy
    check(v.window:IsShown() and p:IsShown() and not v.table:IsShown(),style.." privacy panel opens")
    click(p.next)
    local guild=ns.db.guilds[v.index]
    local before=ns:Allows(guild,"zone","send")
    click(p.options.zone.send)
    check(ns:Allows(guild,"zone","send")==before,"unsaved switch does not mutate live permissions")
    click(p.save)
    check(ns:Allows(guild,"zone","send")~=before and ns:Allows(guild,"zone","receive"),"save per-direction option")
    click(v.tabs.diagnose)
    check(v.rows[1].item[2]==ns.L["Home guild"] and v.rows[2].item[3]:find("?"),"connection details distinguish unknown")
    local beforeOpen=opened
    click(v.tabs.profile)
    check(v.tabs.profile.label:GetText()==ns.L["Access"] and opened==beforeOpen+1,"the network profile tab opens Access management")
    check(v.active=="diagnose","opening Access preserves the active network tab")
    click(v.tabs.craft)
    v.panels.craft.search:SetText("Dolch")
    check(v.rows[1].item[1]=="Dolch" and v.rows[1].item.action,"craft provider search links to whispers")
    click(v.tabs.pvp);click(v.panels.pvp.help)
    check(v.confirm=="help" and not next(a.points),"first click cannot share position")
    click(v.tabs.stats)
    check(not v.confirm and v.rows[1].item[2]=="?","tab change cancels pending share and missing stats remain unknown")
    v:Toggle("stats")
    check(not v.window:IsShown(),"toggle closes the window")
end
do
    local current=a.RecipeRows
    local calls=0
    a.RecipeRows=function()
        calls=calls+1
        local rows={}
        for i=1,17 do rows[i]={text="Recipe "..i,profession="Alchemy",owner="Test"} end
        return rows
    end
    v:Open("craft")
    local row=v.rows[1]
    row.scripts.OnEnter(row);row.scripts.OnLeave(row)
    check(calls==1,"moving the pointer between rows leaves the recipe index untouched")
    row.scripts.OnEnter(row);v:Refresh();row.scripts.OnLeave(row)
    check(calls==2,"an update held during hover is applied on leave")
    v.window.scripts.OnMouseWheel(v.window,-1)
    check(v.offset==8 and row.item[1]=="Recipe 9","mouse wheel and next button use the same recipe pages")
    v.window.scripts.OnMouseWheel(v.window,-10)
    check(v.offset==16 and row.item[1]=="Recipe 17","last partial page remains reachable")
    v.window:Hide();a.RecipeRows=current
end
ns.AccessUI=previousAccessUI
