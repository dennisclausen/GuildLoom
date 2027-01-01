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
    alt.e.RAID_CLASS_COLORS={MAGE={r=64/255,g=128/255,b=1,colorStr="ff4080ff"}}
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
        ui:OpenSettings()
        local panel=ui.settings
        local toggle=panel.fields.displayNameOnly
        check(not toggle:GetChecked() and ns.db.displayNameOnly==false and
            visible(panel.chatPreview:GetText()):find("[Hansi · Mira]: (19)",1,true),"default keeps character names")
        local label=ns.db.chatLabel
        panel.fields.chatLabel:SetText("[unfinished]")
        toggle:SetChecked(true);alt.click(toggle)
        check(ns.db.displayNameOnly and alt.e.GuildLoomDB.displayNameOnly and
            visible(panel.chatPreview:GetText()):find("[Hansi]: (19)",1,true),
            "a click updates the chat preference and preview without Save")
        check(ns.db.chatLabel==label and panel.fields.chatLabel:GetText()=="[unfinished]" and prior==alt.joins,
            "a live toggle leaves unrelated drafts and the connection alone")
        ui.settingsFallback:Hide()
        ui:OpenSettings()
        check(toggle:GetChecked() and panel.fields.chatLabel:GetText()==label,"close and reopen without Save")
        alt.click(panel.save)
        check(ns.db.displayNameOnly and prior==alt.joins and ns.Access:Profile()=="Hansi","save changes only the display")
        alt.click(panel.profile)
        check(visible(f.preview:GetText()):find("[Hansi]: (19)",1,true) and
            f.preview:GetText():lower():find("|cff4080ffhansi|r",1,true),"profile preview uses the active alt's level and class")
        f.nickname:SetText("")
        check(visible(f.preview:GetText()):find("[Mira North · Mara East]: (19)",1,true),"a main without a nickname keeps both names")
        alt.click(f.cancel);ui.settingsFallback:Hide()
        assert(ns:Initialize())
        check(ns.db.displayNameOnly and ns.Access:Active(),"local name preference survives a saved settings reload")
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
        ui:OpenSettings()
        check(toggle:GetChecked(),"settings restore the saved toggle")
        toggle:SetChecked(false);alt.click(toggle);ui.settingsFallback:Hide()
        ui:OpenSettings()
        check(not toggle:GetChecked() and not alt.e.GuildLoomDB.displayNameOnly,"disabling also persists without Save")
        ui.settingsFallback:Hide()
        check(not ns.db.displayNameOnly and alt.joins==prior,"reverting the preference does not reconnect")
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
-- Recreate the local profile dialog after a character switch, including
-- partial SavedVariables and the regional chat names used on Forever.
for _,locale in ipairs({"enUS","deDE"}) do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(name,guild,saved)
        return login(name,guild,saved,nil,true,locale,"Horde",nil,{region=3,pvp=true,senderSuffix="-Hidden"})
    end
    local main=join("Roberto Blinko","stories")
    local a=main.ns.Access
    assert(a:Create(main.ns.db.label,main.ns.db.guilds,main.ns.Crypto.SHA256("offline profile recovery")))
    local peer=join("Observer North","ZDF Fernsehgarten")
    assert(peer.ns.Access:Join(assert(a:Invite("member"))))
    main.ns.UI:OpenProfile()
    local dialog=main.ns.UI.profile
    main.click(dialog.choices[2])
    dialog.nickname:SetText("Gärtner")
    dialog.nickname.scripts.OnEnterPressed(dialog.nickname)
    check(not dialog:IsShown() and a:Profile()=="Gärtner","Enter saves the displayed name and main")
    main.faction="Neutral"
    world:Advance(1)
    main.faction="Horde"
    check(a:Active() and a:Profile()=="Gärtner","transient scope changes never delete profile data")
    local storage=main:logout()
    local scope=a.scope
    local function recovered(saved,name)
        local alt=join(name,nil,saved)
        alt.ns.UI:OpenProfile()
        local f=alt.ns.UI.profile
        check(f:IsVisible() and f.nickname:GetText()=="Gärtner" and f.selected=="Roberto Blinko",
            "the first profile view on the guildless alt is already filled in")
        check(alt.ns.Access:Role()=="twink" and not alt.ns.Access:Can("invite"),"display choices never import permissions")
        return alt
    end
    local alt=recovered(main.ns.Copy(storage),"Hans Werneri")
    world:Advance(12)
    check(peer.ns.Access:Profile(alt.full)=="Gärtner","the switched character also shares the saved nickname")
    local saved=alt:logout()
    saved.GuildLoomAccess.accounts[scope].profile.nickname=nil
    local nextAlt=recovered(saved,"Berta West")
    local missing=nextAlt:logout()
    missing.GuildLoomAccess.accounts[scope].profile=nil
    local last=recovered(missing,"Emma West")
    local f=last.ns.UI.profile
    last.click(f.reset);last.click(f.save)
    local blank=last:logout()
    blank.GuildLoomAccess.accounts[scope].profile=nil
    local back=join("Roberto Blinko","stories",blank)
    back.ns.UI:OpenProfile()
    check(back.ns.UI.profile.nickname:GetText()=="" and not back.ns.UI.profile.selected,"explicit reset survives another switch")
    assert(back.ns.Access:SetProfile("Original",back.full))
    assert(back.ns.Access:Leave())
    assert(back.ns.Access:Create("Another network",back.ns.db.guilds,back.ns.Crypto.SHA256("second profile network")))
    check(not back.ns.Access:Profile(),"unrelated memberships have separate display settings")
end
print("Profile UI and chat levels: "..checks.." checks passed")
