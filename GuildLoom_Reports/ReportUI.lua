-- The local viewer is available even when network setup itself has failed.
local addon,child=...
if not GuildLoom_BundledPlugin then return end
local ns,M=GuildLoom_BundledPlugin(addon)
if not ns or not ns.UI or not ns.UI.Widgets then return end
local L,W=ns.L,ns.UI.Widgets
local unpack=unpack or table.unpack
local V={page=1}
ns.ReportUI=V
local PER_PAGE=5

local function label(parent,text,x,y,w,size,align)
    local t=W.text(parent,size,"TOPLEFT",x,-y,w)
    t:SetJustifyH(align or "LEFT")
    t:SetText(text)
    return t
end

local function panel(parent,x,y,w,h)
    local p=W.surface("Frame",nil,parent)
    p:SetPoint("TOPLEFT",x,-y);p:SetSize(w,h)
    return p
end

local function turn(step)
    V.page=V.page+step
    V:Refresh()
end

local function choose(b)
    -- Reserve false for an explicit system report, nil for the newest error.
    V.selected=b.id or false
    V:Refresh()
end

local function history(f)
    local list=panel(f,18,76,268,412)
    f.list=list
    list.title=label(list,"",15,13,238,15)
    list.empty=label(list,"",24,150,220,14,"CENTER")
    list.empty:SetWordWrap(true);list.empty:SetHeight(108)
    list.rows={}
    for i=1,PER_PAGE do
        local b=CreateFrame("Button",nil,list)
        b:SetSize(258,64);b:SetPoint("TOPLEFT",5,-42-(i-1)*65)
        b.source=label(b,"",11,6,236,14)
        b.summary=label(b,"",11,25,236,12)
        b.when=label(b,"",11,43,168,12)
        b.count=label(b,"",181,42,66,13,"RIGHT")
        local hover=b:CreateTexture(nil,"HIGHLIGHT")
        hover:SetAllPoints();hover:SetColorTexture(1,1,1,.08)
        b:SetScript("OnClick",choose)
        list.rows[i]=b
    end
    list.prev=W.button(list,"<",34,14,-373,function() turn(-1) end)
    list.pages=label(list,"",50,378,168,13,"CENTER")
    list.next=W.button(list,">",34,220,-373,function() turn(1) end)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel",function(_,d) turn(d>0 and -1 or 1) end)
end

-- Use the same read-only copy control for local errors, the outgoing
-- preview and received reports. Background updates never steal focus.
function child.ReportText(field)
    local width,height=field:GetWidth()-48,field:GetHeight()-20
    local scroll=CreateFrame("ScrollFrame",nil,field,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",10,-10);scroll:SetSize(width+4,height)
    local edit=CreateFrame("EditBox",nil,scroll)
    edit:SetSize(width,height);edit:SetAutoFocus(false);edit:SetMultiLine(true)
    edit:SetFont(W.theme().font,13,"");edit:SetMaxLetters(5500)
    if edit.SetNonSpaceWrap then edit:SetNonSpaceWrap(true) end
    scroll:SetScrollChild(edit)
    local measure=field:CreateFontString(nil,"BACKGROUND")
    measure:Hide();measure:SetWidth(width);measure:SetWordWrap(true)
    if measure.SetNonSpaceWrap then measure:SetNonSpaceWrap(true) end
    edit:SetScript("OnEscapePressed",function(e) e:ClearFocus() end)
    edit:SetScript("OnTextChanged",function(e,user)
        if user then e:SetText(e.snapshot or "");return end
        measure:SetFont(W.theme().font,13,"")
        measure:SetText(e:GetText() or "")
        e:SetHeight(math.max(height,measure:GetStringHeight()+8))
    end)
    edit:SetScript("OnCursorChanged",function(_,_,y,_,line)
        local pos,offset=-y,scroll:GetVerticalScroll()
        if pos<offset then scroll:SetVerticalScroll(pos)
        elseif pos+line>offset+height then scroll:SetVerticalScroll(pos+line-height) end
    end)
    function edit:Display(body)
        if self.snapshot==body then return end
        self.snapshot=body
        self:ClearFocus();self:SetText(body or "")
        if self.SetCursorPosition then self:SetCursorPosition(0) end
        scroll:SetVerticalScroll(0)
    end
    function edit:SelectReport()
        if not self.snapshot then return end
        self:SetText(self.snapshot);self:SetFocus();self:HighlightText()
    end
    return edit,scroll
end

local function prompt(confirm)
    local f,p=V.window,W.theme()
    V.confirm=confirm
    f.clear.label:SetText(confirm and L["Confirm"] or L["Clear history"])
    f.hint:SetText(confirm and L["Delete all saved errors?"] or L["Press Ctrl+C to copy (Cmd+C on Mac)."])
    f.hint:SetTextColor(unpack(confirm and p.gold or p.accent))
end

local function build()
    local f=W.surface("Frame","GuildLoomReportsWindow",UIParent)
    f:Hide();f:SetSize(852,552);f:SetFrameStrata("HIGH");f:SetPoint("CENTER")
    W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomReportsWindow" end
    ns.UI:AddBackButton(f,708)
    f.close=W.button(f,"×",28,808,-13,function() V:Close() end)
    f.icon=W.icon(f,"ledger",23,"TOPLEFT",19,-15)
    f.title=label(f,L["Local bug reports"],53,11,308,21)
    f.version=label(f,"GuildLoom  "..ns.VERSION,363,17,197,13,"RIGHT")
    f.refresh=W.button(f,L["Refresh"],120,574,-13,function()
        V.selected,V.page=nil,1
        V:Refresh()
    end)
    f.notice=label(f,L["Stored locally. Choose whether to attach an error to a report."],20,47,812,13)
    history(f)
    local card=panel(f,298,76,536,412)
    f.card=card
    f.subject=label(card,"",15,14,340,15)
    f.system=W.button(card,L["System report"],156,366,-10,choose)
    f.field=panel(card,14,47,508,350)
    f.edit,f.scroll=child.ReportText(f.field)
    f.clear=W.button(f,L["Clear history"],150,18,-504,function()
        if not V.confirm then prompt(true);return end
        ns.Reports:Clear()
        V.page,V.selected=1,nil
        V:Refresh()
    end)
    f.hint=label(f,"",184,498,450,13)
    f.review=label(f,"",184,515,450,12)
    f.review:SetWordWrap(true);f.review:SetHeight(31)
    f.copy=W.button(f,L["Select report"],184,650,-504,function()
        prompt(false)
        -- WoW requires the player to use the OS copy shortcut.
        f.edit:SelectReport()
    end)
    f.clear:SetHeight(30);f.copy:SetHeight(30)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",function() V:Restyle() end)
    f:SetScript("OnHide",function()
        V.selected,V.confirm=nil,nil
        f.edit:Display(nil)
    end)
    V.window=f
end

function V:Restyle()
    local f=self.window
    if not f or not f:IsShown() then return end
    local p=W.theme()
    W.fit(f);W.skin(f,"window")
    W.skin(f.loomBack,"button");W.skin(f.close,"close");W.skin(f.refresh,"button")
    W.skin(f.list,"card");W.skin(f.card,"card");W.skin(f.field,"input")
    W.skin(f.list.prev,"button");W.skin(f.list.next,"button")
    W.skin(f.system,"tab",not self.selected);W.skin(f.clear,"danger");W.skin(f.copy,"primary")
    f.icon:SetVertexColor(unpack(p.gold))
    f.title:SetFont(p.heading,21,"")
    f.edit:SetFont(p.font,13,"");f.edit:SetTextColor(unpack(p.text))
    for _,t in ipairs({f.list.title,f.subject}) do t:SetFont(p.heading,15,"") end
    for _,t in ipairs({f.notice,f.version,f.list.pages,f.list.empty,f.review}) do t:SetTextColor(unpack(p.muted)) end
    for i,b in ipairs(f.list.rows) do
        local selected=b.id==self.selected
        W.stripe(b,i,selected)
        b.source:SetTextColor(unpack(selected and p.accent or p.text))
        b.when:SetTextColor(unpack(p.muted));b.count:SetTextColor(unpack(p.gold))
    end
    prompt(self.confirm)
end

function V:Refresh()
    local f=self.window
    if not f or not f:IsShown() then return end
    local list,rows=f.list,ns.Reports:List()
    local pages=math.max(1,math.ceil(#rows/PER_PAGE))
    self.page=math.min(pages,math.max(1,self.page))
    list.title:SetText(L["Lua errors"].."  ·  "..#rows)
    local stopped=not ns.Reports:Listening()
    local warning=L["Automatic capture unavailable. You can still copy a system report."]
    list.empty:SetShown(#rows==0)
    list.empty:SetText(stopped and warning or L["No GuildLoom errors recorded. You can still copy a system report."])
    f.review:SetText(stopped and #rows>0 and warning or L["Review the report before sharing."])
    list.pages:SetText(self.page.." / "..pages)
    list.prev:SetEnabled(self.page>1);list.next:SetEnabled(self.page<pages)
    for _,item in ipairs({list.prev,list.pages,list.next}) do item:SetShown(pages>1) end
    for i,b in ipairs(list.rows) do
        local r=rows[(self.page-1)*PER_PAGE+i]
        b.id=r and r.id
        b:SetShown(r~=nil)
        if r then
            b.source:SetText(ns:SafeText(r.source))
            b.summary:SetText(ns:SafeText(r.summary))
            b.count:SetText("× "..r.count)
            local stamp=ns.Community and ns.Community.FormatUTC and ns.Community.FormatUTC(r.last)
            b.when:SetText(stamp and stamp.." UTC" or "—")
        end
    end
    local selected
    if self.selected~=false then
        for _,r in ipairs(rows) do if r.id==self.selected then selected=r;break end end
        selected=selected or rows[1]
        self.selected=selected and selected.id
    end
    f.subject:SetText(selected and ns:SafeText(selected.source) or L["System report"])
    f.clear:SetEnabled(#rows>0)
    self.confirm=nil
    self:Restyle()
    f.edit:Display(ns.Reports:Export(selected))
end

function V:Open()
    if not self.window then build() end
    self.page,self.selected=1,nil
    if ns.db then ns.UI:Present(self.window) else self.window:Show() end
    self:Refresh()
end

function V:Close()
    if self.window then self.window:Hide() end
end
