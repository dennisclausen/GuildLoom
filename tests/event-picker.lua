-- Exercise the calendar and event form with the normal access, navigation
-- and persistence paths. No local timezone or wall-clock dependencies.
local checks=0
local function check(value,label) checks=checks+1;assert(value,label) end
local function exercise(locale,style)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",{GuildLoomDB={style=style}},nil,true,locale,"Horde",nil,{region=3,pvp=true})
    local ns=c.ns
    local s,p,C=ns.SuiteUI,ns.EventPicker,ns.Community
    local function click(button)
        assert(button and button:IsVisible(),"hidden click target")
        c.click(button)
    end
    local function action(key)
        for _,button in ipairs(s.window.actions) do
            if button:IsVisible() and button.label:GetText()==ns.L[key] then click(button);return end
        end
        error("Missing action: "..key)
    end
    ns.AccessUI:Close()
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline schedule test")))
    world:Advance(5)
    s:Toggle("events")
    local chosen,lead
    local function choose(utc,minutes) chosen,lead=utc,minutes end
    p:Open("2028-03-01 00:05",nil,choose)
    check(ns.UI:DialogOpen() and p.dialog:IsVisible() and p.dialog:GetFrameLevel()>s.window:GetFrameLevel(),"modal above hub")
    check(p.days[3].date=="2028-03-01" and not p.days[1]:IsVisible(),"Monday-first grid")
    check(p.monthTitle:GetText()==ns.L["March"].." 2028","localized month")
    check(p.lead==15 and p.invite.date:GetText()=="2028-02-29","default lead crosses leap day")
    check(p.invite.hour:GetText()=="23" and p.invite.minute:GetText()=="50","invite on previous day")
    click(p.previous)
    check(p.days[30].date=="2028-02-29" and not p.days[31]:IsVisible(),"leap February")
    click(p.days[30])
    check(p.pull.date:GetText()=="2028-02-29","select leap day")
    click(p.next)
    click(p.days[3])
    click(p.pull.hourUp)
    check(p.pull.hour:GetText()=="01" and p.invite.hour:GetText()=="00" and p.lead==15,"pull moves both times")
    click(p.invite.minuteDown)
    check(p.lead==20 and p.invite.minute:GetText()=="45" and p.pull.minute:GetText()=="05","invite changes gap")
    click(p.invite.minuteUp)
    check(p.lead==15,"increase invite time")
    for _,minutes in ipairs({45,60,15,30}) do
        click(p.presets[minutes])
        check(p.lead==minutes and p.pull.hour:GetText()=="01","preset keeps pull")
    end
    click(p.apply)
    check(chosen=="2028-03-01 01:05" and lead==30 and not p.dialog:IsShown(),"applied once")
    p:Open(nil,nil,choose)
    local clock=c.e.GetServerTime()
    check(p.stamp-clock>=900 and p.stamp-clock<2700 and p.stamp%1800==0,"next eligible half hour")
    click(p.today)
    local past
    for _,b in ipairs(p.days) do if b.stamp and b.stamp+86400<=clock then past=b end end
    check(past and not past:IsEnabled() and not p.previous:IsEnabled(),"disabled past dates")
    click(p.cancel)
    check(not ns.UI:DialogOpen() and not p.callback,"cancel discards draft")
    p:Open("2099-12-31 23:59",15,choose)
    check(not p.next:IsEnabled(),"last supported month")
    click(p.pull.minuteUp)
    check(p.pull.minute:GetText()=="59","no year overflow")
    click(p.pull.minuteDown)
    check(p.pull.minute:GetText()=="54","minute step")
    p.pull.minuteDown.scripts.OnMouseWheel(p.pull.minuteDown,-1)
    check(p.pull.minute:GetText()=="53","precise minute wheel")
    click(p.close)
    check(not p.dialog:IsShown(),"close")
    p:Open("2028-12-31 23:55",15,choose)
    click(p.pull.minuteUp)
    check(p.pull.date:GetText()=="2029-01-01" and p.year==2029 and p.month==1,"pull crosses year")
    click(p.pull.minuteDown)
    check(p.pull.date:GetText()=="2028-12-31" and p.invite.minute:GetText()=="40","pull crosses back")
    click(p.dialog)
    check(not p.dialog:IsShown(),"backdrop dismisses")
    p:Open(C.FormatUTC(clock),1,choose)
    check(not p.apply:IsEnabled() and p.warning:IsVisible(),"elapsed pull is not selectable")
    p.invite.minuteUp.scripts.OnMouseWheel(p.invite.minuteUp,1)
    check(p.lead==1 and not p.invite.minuteUp:IsEnabled(),"cannot invite at or after pull")
    click(p.pull.minuteUp)
    check(p.apply:IsEnabled() and not p.warning:IsVisible(),"future pull clears warning")
    world.time=world.time+300
    click(p.apply)
    check(not p.apply:IsEnabled() and p.dialog:IsShown(),"expired draft rechecked on apply")
    world.time=world.time-300
    p:Open("2028-04-04 15:00",1440,choose)
    p.invite.minuteDown.scripts.OnMouseWheel(p.invite.minuteDown,-1)
    check(p.lead==1440 and not p.invite.hourDown:IsEnabled(),"cannot invite more than a day before pull")
    click(p.next)
    click(p.pull.hourUp)
    check(p.month==5 and p.pull.date:GetText()=="2028-04-04","clock adjustments preserve calendar navigation")
    p.network="another network"
    click(p.apply)
    check(chosen=="2028-03-01 01:05" and not p.dialog:IsShown(),"network change invalidates draft")
    p:Open("2075-11-02 16:00",15,choose)
    ns.Access.account.disabled=true
    click(p.apply)
    check(chosen=="2028-03-01 01:05" and lead==30 and not p.dialog:IsShown(),"access revoked while editing")
    p:Open("2075-11-02 16:00",15,choose)
    check(not p.dialog:IsShown(),"access required to open")
    ns.Access.account.disabled=nil

    local f=s.window
    local title,pull,place=s.controls[1].edit,s.controls[2].edit,s.controls[3].edit
    title:SetText("UBRS")
    pull:SetText("2028-03-01 00:05")
    pull:SetFocus()
    click(f.calendar)
    check(p.dialog:IsVisible() and not pull.focused and p.lead==15,"calendar takes focus from event fields")
    click(p.presets[30])
    click(p.pull.hourUp)
    click(p.cancel)
    check(pull:GetText()=="2028-03-01 00:05" and not s.eventLead,"cancel preserves original form")
    click(f.calendar)
    click(p.apply)
    check(s.controls[2].title:GetText():find("2028-02-29 23:50",1,true),"invite preview includes previous date")
    for i,expected in ipairs({ns.L["Instance"],"Orgrimmar",ns.L["Undercity"]}) do
        click(f.places[i])
        check(place:GetText()==expected,"meeting preset "..i)
    end
    click(f.places[1])
    action("Create event")
    local event=assert(s:Selection(),f.message:GetText())
    local savedPull,savedInvite=C.EventTimes(event)
    check(event.fields[1]=="UBRS" and event.fields[3]==ns.L["Instance"],"create with preset")
    check(savedPull=="2028-03-01 00:05" and savedInvite=="2028-02-29 23:50","save both times")
    click(f.rows[1])
    click(f.calendar)
    click(p.presets[30])
    click(p.invite.minuteDown)
    click(p.pull.hourUp)
    click(p.apply)
    place:SetText("Blackrock Mountain")
    action("Save changes")
    local updated=assert(s:Selection(),f.message:GetText())
    savedPull,savedInvite=C.EventTimes(updated)
    check(updated.id==event.id and updated.fields[3]=="Blackrock Mountain","custom place saved in existing entry")
    check(savedPull=="2028-03-01 01:05" and savedInvite=="2028-03-01 00:30","custom interval saved")
    action("New event")
    check(pull:GetText()=="" and place:GetText()=="" and not s.eventLead,"new event clears custom schedule")
    click(f.rows[1])
    click(f.calendar)
    check(p.lead==35 and p.pull.hour:GetText()=="01","reopen saved schedule")
    s:ShowTab("notice")
    check(not p.dialog:IsShown() and not f.calendar:IsShown() and not f.places[1]:IsShown(),"tab change clears picker and presets")
    s:ShowTab("events")
    click(f.calendar)
    s.window:Hide()
    check(not p.dialog:IsShown() and not p.callback,"closing hub discards draft")
end
for _,locale in ipairs({"enUS","deDE"}) do
    for _,style in ipairs({"modern","classic"}) do exercise(locale,style) end
end
print("Event calendar: "..checks.." checks passed (offline)")
