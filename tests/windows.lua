-- Exercise real navigation callbacks. Rendering just the requested frame
-- misses sibling windows whose children can overlap the requested view.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local function exercise(locale,style)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",{GuildLoomDB={style=style}},nil,true,locale,"Horde",nil,{region=3,pvp=true})
    local ns=c.ns
    local ui,hub,options,access=ns.UI,ns.SuiteUI,ns.NetworkUI,ns.AccessUI
    local function click(button)
        assert(button and button:IsVisible(),"hidden click target")
        c.click(button)
    end
    local function only(expected,step)
        local count=0
        local roots={roster=ui.window,suite=hub.window,network=options.window,
            access=access.window,profile=ui.profile,settings=ui.settingsFallback}
        for _,frame in pairs(roots) do if frame:IsVisible() then count=count+1 end end
        check(expected and expected:IsVisible() and count==1 or not expected and count==0,
            locale.." "..style.." "..step.." ("..count.." windows visible)")
    end
    local function slash(text) c.e.SlashCmdList.GUILDLOOM(text) end
    access:Close()
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline window test")))
    world:Advance(5)
    click(ui.hud)
    only(ui.window,"HUD opens roster")
    ui.window.search:SetText("Mira")
    click(ui.window.hub)
    only(hub.window,"roster to hub")
    check(hub.window.loomBack:IsVisible() and hub.window.loomBack.label:GetText()==ns.L["Back"],"localized back")
    hub.window.search:SetText("Draft search")
    hub.controls[1].edit:SetText("Unsaved input")
    hub:ShowCopy("Export","Private text")
    check(hub.copy:IsVisible(),"hub overlay")
    click(hub.window.sharingLink)
    only(options.window,"hub to privacy")
    check(not hub.copy:IsShown() and hub.copy.edit:GetText()=="","hidden export clears")
    click(options.panels.privacy.options.zone.send)
    local draft=options.draft
    click(options.tabs.profile)
    only(access.window,"privacy to access")
    click(access.nav.invite)
    click(access.panels.invite.issue)
    click(access.panels.invite.reveal)
    local copy=access.copy
    check(copy:IsVisible() and copy:GetFrameLevel()>access.panels.invite.issue:GetFrameLevel(),"invitation above form")
    slash("emoji")
    check(not ns.Emoji.picker or not ns.Emoji.picker:IsVisible(),"emoji cannot cover a private invitation")
    copy:Hide()
    access.window:SetFrameLevel(60)
    click(access.panels.invite.reveal)
    check(copy:GetFrameLevel()>access.panels.invite.issue:GetFrameLevel(),"reopen above raised owner")
    click(access.window.loomBack)
    only(options.window,"return to privacy")
    check(not access.pendingCode and not copy:IsShown() and copy.edit:GetText()=="","no invitation in history")
    check(options.draft==draft and draft[ns.db.guilds[options.index]:lower()].send.zone==false,"privacy edit preserved")
    click(options.window.loomBack)
    only(hub.window,"return to hub")
    check(hub.window.search:GetText()=="Draft search" and hub.controls[1].edit:GetText()=="Unsaved input","hub draft preserved")
    click(hub.window.loomBack)
    only(ui.window,"return to roster")
    check(ui.window.search:GetText()=="Mira","roster search preserved")
    click(ui.window.profile)
    only(ui.profile,"roster to profile")
    click(ui.profile.cancel)
    only(ui.window,"cancel returns to roster")
    click(ui.window.settings)
    only(ui.settingsFallback,"standalone settings")
    ui.settings.fields.label:SetText("Draft")
    click(ui.settings.profile)
    only(ui.profile,"settings to profile")
    click(ui.profile.save)
    only(ui.settingsFallback,"save returns to settings")
    check(ui.settings.fields.label:GetText()=="Draft","unsaved settings retained")
    click(ui.settings.diagnose)
    only(options.window,"settings to diagnostics")
    slash("suite")
    only(hub.window,"slash command switches roots")
    slash("stats")
    only(options.window,"reopening an ancestor unwinds history")
    slash("emoji")
    check(ns.Emoji.picker:IsVisible() and ns.Emoji.picker:GetFrameLevel()>options.window:GetFrameLevel(),"emoji over options")
    click(options.window.loomBack)
    only(ui.settingsFallback,"back does not cycle")
    check(not ns.Emoji.picker:IsVisible(),"emoji closes with its owner")
    slash("profile")
    only(ui.profile,"profile via command")
    ui.profile.nickname:SetText("Discard")
    slash("access")
    only(access.window,"access via command")
    check(ui.profile.nickname:GetText()=="","abandoned profile draft cleared")
    slash("welcome")
    only(access.window,"welcome guide shares the access window")
    check(ns.Welcome.step and not access.window.loomBack:IsShown(),"guide uses its own navigation")
    c.e.GuildLoom_ToggleMain()
    only(ui.window,"binding returns to roster")
    check(not ns.Welcome.step,"switch exits guide")
    ui:ShowHover()
    assert(ui.hover.rows[1]:IsVisible())
    ui.hover.rows[1].scripts.OnClick(ui.hover.rows[1],"RightButton")
    check(ui.playerMenu:IsVisible() and not ui.hover:IsShown(),"hover cannot cover player menu")
    click(ui.window.hub)
    check(not ui.playerMenu:IsShown(),"no orphan menu")
    hub.window:Hide()
    only(nil,"Escape closes without reopening siblings")
    slash("suite")
    only(hub.window,"reopen hub alone")
    check(not hub.window.loomBack:IsShown(),"closed window loses history")
    slash("settings")
    if style=="classic" then slash("access") end
    ns.Access:Leave()
    only(access.window,"revocation closes previous view")
    check(not access.window.loomBack:IsShown() and #ui.history==0,"no route back to a revoked account")
end
for _,locale in ipairs({"enUS","deDE"}) do
    for _,style in ipairs({"classic","modern"}) do exercise(locale,style) end
end
-- Native settings are managed by Blizzard. Only the GuildLoom category
-- can hand off to another view, and its unsaved text must survive a return.
do
    local _,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",nil,nil,true,"enUS","Horde",nil,{region=3,pvp=true})
    local ns,env=c.ns,c.e
    ns.AccessUI:Close()
    local panel,blocked
    env.SettingsPanel=env.CreateFrame("Frame",nil,env.UIParent)
    env.SettingsPanel:Hide()
    env.Settings={
        RegisterCanvasLayoutCategory=function(content) panel=content;return {ID=42} end,
        RegisterAddOnCategory=function() end,
        OpenToCategory=function(id) assert(id==42);env.SettingsPanel:Show();panel:Show() end,
    }
    env.HideUIPanel=function(frame)
        assert(frame==env.SettingsPanel and panel:IsVisible())
        if not blocked then frame:Hide();panel:Hide() end
    end
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline native category test")))
    local ui=ns.UI
    ui:Toggle()
    c.click(ui.window.settings)
    check(panel:IsVisible() and not ui.window:IsShown() and panel.loomBack:IsVisible(),"native settings take over")
    panel.fields.label:SetText("Draft")
    local label=panel.fields.chatLabel
    label:SetText("GF")
    label.scripts.OnTextChanged(label,true)
    local toggle=panel.fields.displayNameOnly
    toggle:SetChecked(true);c.click(toggle)
    check(ns.db.displayNameOnly and ns.db.chatLabel=="GF" and ns.db.label~="Draft","native category commits only the two chat preferences")
    blocked=true
    c.click(panel.profile)
    check(panel:IsVisible() and not ui.profile:IsShown(),"blocked handoff does not stack a profile")
    ns.Welcome:Open()
    check(panel:IsVisible() and not ns.Welcome.step and not ns.AccessUI.window:IsVisible(),"blocked guide can retry")
    blocked=false
    c.click(panel.profile)
    check(not panel:IsVisible() and ui.profile:IsVisible(),"profile replaces native settings")
    c.click(ui.profile.cancel)
    check(panel:IsVisible() and panel.fields.label:GetText()=="Draft","native category resumes its draft")
    c.click(panel.loomBack)
    check(ui.window:IsVisible() and not env.SettingsPanel:IsShown(),"native back returns to roster")
    ui:OpenSettings()
    check(toggle:GetChecked() and label:GetText()=="GF" and panel.fields.label:GetText()~="Draft","native close retains the two chat preferences")
    c.click(panel.loomBack)
    ns.Welcome:Open()
    check(ns.Welcome.step and ns.AccessUI.window:IsVisible() and not ui.window:IsShown(),"guide retry succeeds")
    local alt=login("Mira West",nil,c:logout(),nil,true,"enUS","Horde",nil,{region=3,pvp=true})
    alt.ns.UI:OpenSettings()
    check(alt.ns.db.displayNameOnly and alt.ns.UI.settings.fields.displayNameOnly:GetChecked(),
        "the account preference survives login on a guildless alt")
    local second=alt.ns.UI.settings.fields.displayNameOnly
    second:SetChecked(false);alt.click(second)
    local main=login("Mira North","stories",alt:logout(),nil,true,"enUS","Horde",nil,{region=3,pvp=true})
    check(not main.ns.db.displayNameOnly,"switching off on the alt survives a return to the main")
end
print("Window navigation: "..checks.." checks passed")
