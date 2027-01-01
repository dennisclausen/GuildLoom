-- Load client locales side by side, without changing the enclosing test suite.
local checks=0
local function check(ok,label)
    checks=checks+1
    assert(ok,label)
end
local function client(locale)
    local ns,env={},setmetatable({},{__index=_G})
    env.GetLocale=locale and function() return locale end or false
    for _,name in ipairs({"Locale","Core","Features","Community","Activities","Network"}) do
        local path="GuildLoom/"..name..".lua"
        local chunk
        if setfenv then
            chunk=assert(loadfile(path))
            setfenv(chunk,env)
        else
            chunk=assert(loadfile(path,"t",env))
        end
        chunk("GuildLoom",ns)
    end
    dofile("tests/craft-fixture.lua")(ns)
    ns.db=ns.Copy(ns.DEFAULTS)
    env.GetNormalizedRealmName=function() return "TestRealm" end
    dofile("tests/access-fixture.lua")(ns,{env=env})
    return ns
end

for _,locale in ipairs({false,"enUS","enGB","frFR","esES","deDE"}) do
    local ns=client(locale)
    local de=locale=="deDE"
    local function expect(en,german)
        check(ns.L[en]==(de and german or en),tostring(locale).." · "..en)
    end
    expect("Join","Beitreten")
    expect("Guild Network","Gildenverbund")
    expect("Join a network","Verbund beitreten")
    expect("Create network","Verbund erstellen")
    expect("Network roster","Online-Übersicht")
    expect("Network chat","Verbundchat")
    expect("Network options","Verbundoptionen")
    expect("Officer","Offizier")
    expect("Group finder","Gruppensuche")
    expect("Level","Stufe")
    expect("Save","Speichern")
    expect("Toggle the GuildLoom main window","GuildLoom-Hauptfenster öffnen / schließen")
    expect("Future untranslated text","Future untranslated text")
    check(ns.DEFAULTS.label==ns.L["Guild Network"] and #ns.DEFAULTS.guilds==1 and ns.DEFAULTS.guilds[1]==ns.L["Guild"],
        "unconfigured labels follow the client locale")
    local _,err=ns:ValidateConfig(false)
    check(err==(de and "Ungültige Einstellungen." or "Invalid settings."),"localized validation")
    local F=ns.Features
    local recipe="Rezepte · Fire Oil / Frostöl"
    local _,line=F:FormatRecord({kind="CRAFT",fields={"Alchemy",recipe}})
    check(line==(de and recipe or "Recipes · Fire Oil / Frostöl"),"legacy recipe marker displays in client language")
    F.List=function() return {{owner="Cook",guild="stories",fields={"Alchemy",recipe}}} end
    F.CraftSources=F.List
    local results=ns.Network:RecipeRows("Frostöl")
    check(#results==1 and results[1].text=="Frostöl" and not results[1].isLocal,"recipe content stays untouched")
    for _,fields in ipairs({{"Tic-tac-toe · Computer","Draw","9 moves · local game"},
                           {"Drei gewinnt · Computer","Unentschieden","9 Züge · lokale Partie"}}) do
        local title,description=F:FormatRecord({kind="GAME",fields=fields})
        check(title==(de and "Drei gewinnt · Computer" or "Tic-tac-toe · Computer")
            and description==(de and "Unentschieden · 9 Züge · lokale Partie" or "Draw · 9 moves · local game"),
            "old and new game results render in the receiving locale")
    end
    check(F:FormatRecord({kind="NOTICE",fields={"Save"}})=="Save","user text equal to a key is preserved")
end
print("Locale selection and data compatibility: "..checks.." checks passed")
