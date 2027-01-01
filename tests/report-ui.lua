-- Drive the local viewer before joining a network. Keep the report data
-- deterministic so the previews can be compared byte for byte.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function exercise(style,locale)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North",nil,{GuildLoomDB={style=style}},nil,true,locale)
    local ns,click=c.ns,c.click
    local v,L=assert(ns.ReportUI),ns.L
    c.e.UIParent:SetSize(800,550)
    local sent=#world.sent
    local captured=assert(ns.Reports:Capture("GuildLoom/UI.lua:583: bad argument #2 to 'SetText' (private payload)"))
    c.e.SlashCmdList.GUILDLOOM("errors")
    local f=assert(v.window)
    local list=f.list
    check(not ns.Access:Active() and f:IsVisible() and f.title:GetText()==L["Local bug reports"],"available before joining")
    check(f:GetWidth()*f.scale<=776 and f:GetHeight()*f.scale<=526,"small screen fit")
    click(f.copy)
    check(f.edit:GetText()==ns.Reports:Export(captured) and f.edit:GetText():find("SetText",1,true)
        and not f.edit:GetText():find("private payload",1,true),"copy only the sanitized export")
    click(f.system)
    check(f.edit:GetText()==ns.Reports:Export() and f.edit:GetText():find("71619",1,true),"system snapshot includes build")
    v:Close()

    -- Simulate long output and an error handler becoming available within a session.
    local data={entries={},active=true,cleared=0}
    function data:List() return self.entries end
    function data:Listening() return self.active end
    function data:Clear() self.cleared=self.cleared+1;self.entries={} end
    function data:Export(e)
        if not e then return "GuildLoom system report" end
        return "GuildLoom error "..e.id.."\n"..e.source.."\n"..e.summary.."\n"..string.rep("UI.lua:150\n",300)
    end
    ns.Reports=data
    v:Open()
    check(list.empty:IsVisible() and not list.next:IsVisible() and not f.clear:IsEnabled(),"empty history")
    check(f.edit:GetText()==data:Export() and not f.edit.focused,"system report without taking focus")
    data.active=false
    click(f.refresh)
    check(list.empty:GetText()==L["Automatic capture unavailable. You can still copy a system report."],"handler conflict disclosed")
    click(f.copy)
    check(f.edit.focused and f.edit.highlighted and f.edit:GetText()==data:Export(),"explicit full selection")
    f.edit.scripts.OnEscapePressed(f.edit)
    check(not f.edit.focused,"release keyboard with Escape")
    for i=1,7 do
        data.entries[i]={id=18-i,count=12-i,source="UI.lua:"..(200+i),summary="Attempt to index a nil value",last=1798632000-i*60}
    end
    click(f.refresh)
    check(f.edit:GetText()==data:Export(data.entries[1]) and not f.edit.focused,"newest full report")
    check(f.scroll:GetVerticalScrollRange()>0,"long text is scrollable")
    check(list.rows[1].source:GetText()=="UI.lua:201" and list.rows[1].count:GetText()=="× 11"
        and list.rows[1].when:GetText():find("UTC") and list.rows[1].summary:GetText()==data.entries[1].summary,"summary details")
    check(not list.empty:IsShown() and f.review:GetText()==L["Automatic capture unavailable. You can still copy a system report."],
        "capture status alongside old reports")
    data.active=true
    click(list.next)
    check(list.prev:IsEnabled() and not list.next:IsEnabled() and not list.rows[5]:IsShown(),"page controls")
    local row=list.rows[1]
    click(row)
    local selected=assert(data.entries[6])
    check(f.edit:GetText()==data:Export(selected) and v.selected==selected.id,"select older error")
    f.scroll:SetVerticalScroll(90)
    table.remove(data.entries,1)
    v:Refresh()
    check(f.edit:GetText()==data:Export(selected) and f.scroll:GetVerticalScroll()==90,"stable selection across reordered rows")
    f.edit:SetText("temporary paste")
    f.edit.scripts.OnTextChanged(f.edit,true)
    check(f.edit:GetText()==data:Export(selected),"discard accidental input")
    click(f.copy)
    check(f.edit.focused and f.edit.highlighted and f.edit:GetText()==data:Export(selected),"copy complete multiline report")
    click(f.system)
    check(f.edit:GetText()==data:Export() and not f.edit.focused and f.scroll:GetVerticalScroll()==0,"switch to system report")
    click(f.clear)
    check(data.cleared==0 and f.clear.label:GetText()==L["Confirm"],"clear requires confirmation")
    click(list.prev)
    check(f.clear.label:GetText()==L["Clear history"] and f.edit:GetText()==data:Export(),"navigation cancels clear and retains system report")
    click(list.rows[1]);click(f.clear);click(f.close)
    check(not f:IsVisible() and not f.edit.focused and f.edit:GetText()=="" and data.cleared==0,"closing discards preview and confirmation")
    v:Open()
    check(f==v.window and not v.confirm and f.edit:GetText()==data:Export(data.entries[1]),"reopen latest in one window")
    ns.db.style=style=="modern" and "classic" or "modern"
    v:Restyle()
    check(f.edit.font==ns.UI.Widgets.theme().font and f.edit:GetText()==data:Export(data.entries[1]),"style change retains report")
    click(f.clear);click(f.clear)
    check(data.cleared==1 and not f.clear:IsEnabled() and f.edit:GetText()==data:Export() and list.empty:IsVisible(),
        "confirmed deletion returns to system report")
    check(#world.sent==sent,"local viewer sends nothing")
    v:Close()
end
for _,style in ipairs({"modern","classic"}) do
    for _,locale in ipairs({"enUS","deDE"}) do exercise(style,locale) end
end
print("Local report UI: "..checks.." checks passed (offline)")
