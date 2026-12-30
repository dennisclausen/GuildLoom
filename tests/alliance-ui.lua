local ns, check = ...
-- Callbacks for the additional alliance panels share the frame fixture in ui.lua.
local function click(b) assert(b.scripts.OnClick)(b) end
local function load(name) assert(loadfile("GuildLoom/"..name..".lua"))("GuildLoom",ns) end
ns.db=ns.Copy(ns.DEFAULTS)
ns.Model:Reset()
ns.Features={Reconfigure=function() end, Self=function() return "Player-ForeverPvE","stories" end,
    List=function() return {{owner="Team-ForeverPvE",guild="stories",fields={"Schmied","Dolch"}}} end}
load("Alliance")
load("AllianceUI")
local v,a=ns.AllianceUI,ns.Alliance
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
    check(v.rows[1].item[2]==ns.L["Your guild"] and v.rows[2].item[3]:find("?"),"connection details distinguish unknown")
    click(v.tabs.profile)
    local editor=v.panels.profile
    click(editor.copy)
    check(editor.code:GetText()==a:Profile(),"copy exports active alliance only")
    local new=ns.Copy(ns.db);new.label=style.." Verbund"
    editor.code:SetText(a:Profile(new));click(editor.apply)
    check(ns.db.label~=new.label and v.pending,"profile preview precedes applying")
    editor.code:SetText("bad")
    click(editor.apply)
    check(not v.pending and ns.db.label~=new.label,"editing invalidates approval")
    editor.code:SetText(a:Profile(new));click(editor.apply);click(editor.apply)
    check(ns.db.label==new.label,"explicit profile approval changes config")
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
