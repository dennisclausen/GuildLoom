local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local function visible(s) return (s:gsub("|cff%x%x%x%x%x%x",""):gsub("|r","")) end
for _,locale in ipairs({"enUS","deDE"}) do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(name,account,guild)
        return login(name,guild,account,nil,true,locale,"Horde",nil,{region=3,pvp=true})
    end
    local owner=join("Mira North",nil,"stories")
    local host=owner.ns
    owner.e.SlashCmdList.GUILDLOOM("profile")
    check(host.AccessUI.window:IsShown() and not host.UI.profile,"profile requires a membership")
    host.AccessUI:Close()
    assert(host.Access:Create(host.db.label,host.db.guilds,host.Crypto.SHA256("offline player profile fixture")))
    owner.click(host.UI.window.profile)
    local first=host.UI.profile
    check(first:IsShown() and first.choices[1].check:IsShown() and not first.next:IsShown() and first.height<486,
        "first login has a compact picker and no public profile")
    owner.click(first.choices[2]);owner.click(first.save)
    local account=owner:logout()
    for _,name in ipairs({"Ada North","Ben North","Cy North"}) do account=join(name,account):logout() end
    local alt=join("Mara East",account)
    local ns,ui=alt.ns,alt.ns.UI
    local model=ns.Model
    local whisper
    alt.e.ChatFrameUtil.SendTell=function(name) whisper=name end
    alt.e.UnitLevel=function() return 19 end
    world:Advance(5)
    local prior=alt.joins
    for _,style in ipairs({"classic","modern"}) do
        ns.db.style=style;ui:Refresh()
        alt.e.SlashCmdList.GUILDLOOM(locale=="deDE" and "profil" or "profile")
        local f=ui.profile
        check(f:IsShown() and f.selected=="Mira North" and f.page==2 and f.choices[3].check:IsShown(),
            "reopens on the saved main and never lists other accounts")
        check(visible(f.preview:GetText()):find("[Mira North · Mara East]: (19)",1,true),"main as fallback label")
        alt.click(f.previous)
        check(f.page==1 and f.choices[2].character==alt.full,"current character is first")
        alt.click(f.choices[2]);f.nickname:SetText("My|text")
        alt.click(f.save)
        check(f:IsShown() and f.message:GetText()~="" and select(2,ns.Access:Profile())=="Mira North",
            "invalid nickname leaves the previous main in place")
        alt.click(f.cancel)
        ui:OpenSettings();alt.click(ui.settings.profile)
        check(f:IsShown() and f.nickname:GetText()=="" and f.selected=="Mira North","cancel discards choice and nickname")
        f.nickname:SetText("Hansi")
        check(visible(f.preview:GetText()):find("[Hansi · Mara East]: (19)",1,true),"real speaker and current level in preview")
        alt.click(f.save);ui.settingsFallback:Hide()
        check(not f:IsShown() and ns.Access:Profile()=="Hansi" and not ns.Access:Can("invite") and prior==alt.joins,
            "save closes without reconnecting or granting access")
        local shown=model:RosterRows({search="hansi"})
        check(#shown==1 and shown[1].name==alt.full and shown[1].displayMain=="Mira North","search public profile")
        check(#model:RosterRows({search="Mira North"})==1,"main search matches the guildless alt")
        ui:Toggle();ui:ShowHover()
        for _,row in ipairs({ui.window.rows[1],ui.hover.rows[1]}) do
            check(row.name:GetText():find("Hansi · Mara East",1,true),"roster and hover show real character beside alias")
            whisper=nil;alt.click(row)
            check(whisper==alt.full,"alias cannot redirect a whisper")
        end
        ui.hover:Hide();ui:Toggle()
        ui:OpenProfile();alt.click(f.reset)
        check(f.nickname:GetText()=="" and not f.selected and ns.Access:Profile()=="Hansi","reset is a draft")
        alt.click(f.save)
        check(not ns.Access:Profile() and not select(2,ns.Access:Profile()),"reset and save clears both fields")
        assert(ns.Access:SetProfile("","Mira North"))
    end
    ui:OpenProfile()
    ui.profile.nickname:SetText("Unsaved")
    ns.Access:Leave()
    check(not ui.profile:IsShown() and ui.profile.nickname:GetText()=="","leave clears the draft")
end

do
    local world,setup=assert(loadfile("tests/access.lua"))("benchmark")
    local owner,member=setup(1,151)
    local model,db=owner.ns.Model,owner.ns.db
    world:Advance(12)
    local who=member.full
    check(model:ChatLevel(who:lower())==42 and not model:ChatLevel("Missing"),"case-insensitive exact roster lookup")
    local t=world.time
    assert(model:Replace(member.guild,{{name=who,level=13,class="MAGE",status="ONLINE",zone=""}},who,t,"remote"))
    model:PersonalRow(who,member.guild,who,"member",5,"MAGE","","ONLINE")
    check(model:ChatLevel(who)==5,"recent individual data wins over a snapshot")
    world.time=t+110
    check(model:ChatLevel(who)==13,"expired individual falls back to fresh guild data")
    db.sharing[member.guild:lower()]={receive={roster=false}}
    check(not model:ChatLevel(who),"a denied guild cannot supply chat levels")
    db.sharing={}
    world.time=t+180
    check(not model:ChatLevel(who),"expired roster never decorates a chat message")
    check(not model:ProfileLabel(who,"Garden 1",nil),"avoid duplicate label for own-realm character")
end
print("Profile UI and chat levels: "..checks.." checks passed")
