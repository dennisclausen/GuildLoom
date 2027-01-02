local _,ns=...
local R,A,W,L=ns.Ranks,ns.Access,ns.UI.Widgets,ns.L
local unpack=unpack or table.unpack
local V={tab="ranks"}
ns.RankUI=V
local WIDTH,HEIGHT=914,704
local tabs={{"ranks",L["Ranks"],"office"},{"members",L["Members"],"members"},
    {"history",L["Change history"],"ledger"},{"titles",L["Titles"],"star"}}
local colors={"ffc45c","ff8080","fa95cd","bd92ff","73b5ff","5cdeec","78db9b","d6dbe2"}
local animations={{"auto",L["Automatic"]},{"normal",L["Standard"]},{"officer",L["Officer"]},{"off",L["Off"]}}
local sounds={{"auto",L["Automatic"]},{"on",L["On"]},{"off",L["Off"]}}

local function safe(value) return ns:SafeText(value or "") end
local function validColor(hex)
    return type(hex)=="string" and hex:match("^%x%x%x%x%x%x$")~=nil
end
local function rgb(hex)
    if not validColor(hex) then return W.theme().text end
    return {tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255}
end
local function anchor(f,x,y)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",x,-y)
end
local function frame(parent,x,y,w,h,role)
    local f=role and W.surface("Frame",nil,parent) or CreateFrame("Frame",nil,parent)
    f:SetSize(w,h);anchor(f,x,y)
    if role then V.surfaces[f]=role end
    return f
end
local function label(parent,text,x,y,w,tone,size,height)
    local f=W.text(parent,size or 12,"TOPLEFT",x,-y,w)
    f:SetText(text)
    if height then f:SetWordWrap(true);f:SetHeight(height) end
    V.fonts[f]={tone or "text",size or 12}
    return f
end
local function button(parent,text,x,y,w,click)
    return W.button(parent,text,w,x,-y,click)
end
local function style(b,enabled,role,on)
    b:SetEnabled(not not enabled)
    W.skin(b,role or "button",on==true)
    b:SetAlpha((enabled or ns.db.style=="modern") and 1 or .6)
    if ns.db.style=="classic" then
        b.label:SetTextColor(unpack(on and W.theme().accent or W.theme().text))
        if on then b:SetBackdropBorderColor(unpack(W.theme().accent)) end
    end
end
local function input(parent,x,y,w,len,callback)
    local f=frame(parent,x,y,w,30,"input")
    local e=CreateFrame("EditBox",nil,f)
    e:SetSize(w-16,24);anchor(e,8,3)
    e:SetFont(W.theme().font,13,"");e:SetAutoFocus(false);e:SetMaxLetters(len)
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    e:SetScript("OnEnterPressed",function() e:ClearFocus() end)
    e:SetScript("OnTextChanged",function() if not V.loading then callback(e:GetText()) end end)
    V.fonts[e]={"text",13}
    return e
end
local function pager(parent,x,y,w,change)
    local p={}
    p.prev=button(parent,"<",x,y,34,function() change(-1) end)
    p.next=button(parent,">",x+w-34,y,34,function() change(1) end)
    p.label=label(parent,"",x+35,y+6,w-70,"muted");p.label:SetJustifyH("CENTER")
    function p:Show(page,total,limit)
        local pages=math.max(1,math.ceil(total/limit))
        page=math.max(1,math.min(page,pages))
        self.label:SetText(page.." / "..pages)
        style(self.prev,page>1);style(self.next,page<pages)
        self.prev:SetShown(pages>1);self.next:SetShown(pages>1);self.label:SetShown(pages>1)
        return page
    end
    return p
end
local function status(text,problem)
    V.message,V.issue=text,problem
    local f=V.window.status
    f:SetText(safe(text or V.hint))
    f:SetTextColor(unpack(problem and W.theme().gold or text and W.theme().accent or W.theme().muted))
end
local function cancel()
    V.confirm=nil;status()
end
local function confirm(action,text)
    if V.confirm==action then V.confirm=nil;return true end
    V.confirm=action;status(text,true);return false
end
local function write(fn)
    V.writing=true
    local ok,message,id=fn()
    V.writing=nil
    V.confirm=nil
    status(message,not ok)
    return ok,id
end
local function refresh() V:Refresh() end
local function same(a,b)
    if not a or not b or a.id~=b.id or a.name~=b.name or a.icon~=b.icon or a.color~=b.color
        or a.animation~=b.animation or a.sound~=b.sound then return false end
    for _,p in ipairs(R.permissions) do
        if a.permissions[p.key]~=b.permissions[p.key] then return false end
    end
    return true
end
local function edit(id)
    local p=V.editor
    local r=V.byID[id] or V.byID[R:Default()] or V.list[1]
    V.rankPage=math.ceil(V.order[r.id]/#p.rows)
    V.original,V.draft=r,ns.Copy(r)
    V.creating,V.dirty,V.stale=nil,nil,nil
    V.loading=true
    p.name:SetText(r.name);p.hex:SetText(r.color)
    V.loading=nil
    p.name:ClearFocus();p.hex:ClearFocus();p.newName:ClearFocus()
end
local function changed()
    V.dirty=not same(V.draft,V.original)
    cancel();refresh()
end
local function discard(action)
    return not V.dirty or confirm(action,L["You have unsaved changes. Click again to discard them."])
end
local function chooseRank(b)
    if not b.rank or not discard(b.rank.id) then return end
    cancel();edit(b.rank.id);refresh()
end
local function move(delta)
    local id=V.original.id
    if write(function() return R:Move(id,delta) end) then V.focus=id end
    refresh()
end
local function newRank()
    if not discard("new") then return end
    cancel();edit(V.original.id);V.creating=true
    V.editor.newName:SetText("");refresh();V.editor.newName:SetFocus()
end
local function create()
    local name=ns.Trim(V.editor.newName:GetText())
    local ok,id=write(function() return R:Create(name) end)
    if ok then V.focus=id end
    refresh()
end
local function save()
    local d=V.draft
    if V.dirty and not V.stale and write(function() return R:Save(d.id,ns.Copy(d)) end) then V.focus=d.id end
    refresh()
end
local function remove()
    local r=V.original
    if not confirm("delete",string.format(L["Delete %s and move its members to the default rank? Click Delete rank again."],r.name)) then return end
    if write(function() return R:Delete(r.id) end) then V.focus=R:Default() end
    refresh()
end
local function makeDefault()
    local r=V.original
    if not confirm("default",string.format(L["Use %s for new members? Click Set default again."],r.name)) then return end
    write(function() return R:SetDefault(r.id) end)
    refresh()
end

local function buildPermissions(parent)
    local f=frame(parent,14,90,590,365)
    local groups={}
    for _,p in ipairs(R.permissions) do
        if not groups[p.group] then groups[p.group]={};groups[#groups+1]=p.group end
        local group=groups[p.group]
        group[#group+1]=p
    end
    f.controls={}
    -- Group pairs (network + features, visibility + plugins) occupy two
    -- balanced columns. The API supplies localized labels and stable keys.
    local y={0,0}
    for i,heading in ipairs(groups) do
        local col=1+(i-1)%2
        local x=(col-1)*300
        label(f,heading,x+2,y[col]+5,286,"accent")
        y[col]=y[col]+24
        for _,p in ipairs(groups[heading]) do
            local key=p.key
            local b=button(f,p.label,x,y[col],290,function()
                local values=V.draft.permissions
                values[key]=not values[key];changed()
            end)
            b:SetHeight(24)
            b.caption=p.label
            f.controls[key]=b
            y[col]=y[col]+26
        end
    end
    return f
end
local function picker(parent,choices,key,x,y,width)
    local result={}
    local w=math.floor((width+6)/#choices)-6
    for i,pair in ipairs(choices) do
        local value=pair[1]
        result[value]=button(parent,pair[2],x+(i-1)*(w+6),y,w,function() V.draft[key]=value;changed() end)
    end
    return result
end
local function appearance(parent)
    local f=frame(parent,14,90,590,365)
    f.colors,f.icons={},{}
    label(f,L["Rank color"],4,13,310,"accent",13)
    for i,hex in ipairs(colors) do
        local b=button(f,"",4+(i-1)*47,39,41,function() V.editor.hex:SetText(hex) end)
        local swatch=b:CreateTexture(nil,"ARTWORK")
        swatch:SetSize(31,16);swatch:SetPoint("CENTER",0,0);swatch:SetColorTexture(unpack(rgb(hex)))
        b.marker=W.icon(b,"check",16,"CENTER",0,0,{.05,.05,.05})
        f.colors[hex]=b
    end
    label(f,L["Hex color"],389,44,88,"muted")
    f.hex=input(f,482,37,105,7,function(value)
        V.draft.color=value:lower():gsub("^#","")
        changed()
    end)
    label(f,L["Rank icon"],4,86,360,"accent",13)
    for i,name in ipairs(R.icons) do
        local b=button(f,"",4+(i-1)*49,111,43,function() V.draft.icon=name;changed() end)
        b:SetHeight(34);b.glyph=W.icon(b,name,20,"CENTER",0,0)
        f.icons[name]=b
    end
    label(f,L["Login animation"],4,170,375,"accent",13)
    f.animation=picker(f,animations,"animation",4,195,582)
    label(f,L["Login sound · Achtung!"],4,242,380,"accent",13)
    f.sound=picker(f,sounds,"sound",4,267,582)
    label(f,L["Automatic follows the existing login rules. Each player can still mute sounds and animations in Settings."],4,310,574,"muted",12,43)
    return f
end
local function rankRow(parent,x,y,w,h,callback)
    local b=button(parent,"",x,y,w,callback)
    b:SetHeight(h)
    b.glyph=W.icon(b,"office",18,"LEFT",10,0)
    b.name=label(b,"",36,math.floor((h-16)/2),w-44,"text",13)
    return b
end
local function drawRank(b,r,selected,enabled)
    b.rank=r;b:SetShown(r~=nil)
    if not r then return end
    style(b,enabled,selected and "tab" or "quiet",selected)
    local color=rgb(r.color)
    W.glyph(b.glyph,r.icon,color)
    b.name:SetText(safe(r.name));b.name:SetTextColor(unpack(color))
end
local function buildRanks(parent)
    local f=frame(parent,18,112,878,544)
    local rail=frame(f,0,0,248,544,"card")
    label(rail,L["Rank order"],14,18,112,"accent",13)
    f.add=button(rail,L["New rank"],128,12,108,newRank)
    f.rows={}
    for i=1,11 do
        local b=rankRow(rail,10,49+(i-1)*37,228,34,chooseRank)
        b.mark=W.icon(b,"check",14,"RIGHT",-9,0)
        f.rows[i]=b
    end
    f.pager=pager(rail,14,461,220,function(d) V.rankPage=V.rankPage+d;refresh() end)
    f.up=button(rail,L["Move up"],12,503,109,function() move(-1) end)
    f.down=button(rail,L["Move down"],127,503,109,function() move(1) end)
    local editor=frame(f,260,0,618,544,"card");f.form=editor
    f.permissions=button(editor,L["Permissions"],14,12,287,function() V.appearance=false;cancel();refresh() end)
    f.appearance=button(editor,L["Appearance & alerts"],307,12,297,function() V.appearance=true;cancel();refresh() end)
    f.glyph=W.icon(editor,"office",24,"TOPLEFT",18,-53)
    f.name=input(editor,52,50,327,24,function(value) V.draft.name=value;changed() end)
    f.default=button(editor,L["Set default"],389,52,215,makeDefault)
    f.matrix=buildPermissions(editor)
    f.look=appearance(editor);f.hex=f.look.hex
    f.hint=label(editor,"",16,451,584,"muted",12,44)
    f.delete=button(editor,L["Delete rank"],14,502,161,remove)
    f.reset=button(editor,L["Discard edits"],262,502,154,function() cancel();edit(V.original.id);refresh() end)
    f.save=button(editor,L["Save changes"],424,502,180,save)
    local box=frame(f,260,0,618,544,"card");f.creation=box
    label(box,L["New rank"],22,22,510,"text",20)
    label(box,L["Choose a rank name. After creating it, review its permissions and appearance before assigning members."],22,57,560,"muted",13,54)
    label(box,L["Rank name"],22,140,560,"accent",13)
    f.newName=input(box,22,164,565,24,function(value) style(f.create,ns.Trim(value)~="","primary") end)
    f.cancel=button(box,L["Cancel"],22,222,140,function() cancel();edit(V.original.id);refresh() end)
    f.create=button(box,L["Create rank"],417,222,170,create)
    return f
end
local function drawEditor(f,manage)
    local d=V.draft
    local editable=manage and not V.stale
    local canSet=editable and not V.dirty
    local all=d.id=="owner" or d.id=="guest"
    local fixed=all or d.id==R:Default()
    local governance=false
    for key,enabled in pairs(d.permissions) do
        if enabled and R:IsAdministrative(key) then governance=true;break end
    end
    local color=rgb(d.color)
    W.glyph(f.glyph,d.icon,color)
    for _,field in ipairs({f.name,f.hex}) do
        if field.SetEnabled then field:SetEnabled(editable) else field:EnableMouse(editable) end
    end
    f.default.label:SetText(d.id==R:Default() and L["Default rank"] or L["Set default"])
    style(f.default,canSet and not fixed and d.id~="officer" and not governance,"tab",d.id==R:Default())
    style(f.permissions,true,"tab",not V.appearance);style(f.appearance,true,"tab",V.appearance)
    f.matrix:SetShown(not V.appearance);f.look:SetShown(V.appearance)
    if V.appearance then
        local t=f.look
        for hex,b in pairs(t.colors) do
            b.marker:SetShown(hex==d.color)
            style(b,editable,"tab",hex==d.color)
        end
        for icon,b in pairs(t.icons) do
            style(b,editable,"tab",icon==d.icon)
            b.glyph:SetVertexColor(unpack(icon==d.icon and color or W.theme().muted))
        end
        for _,key in ipairs({"animation","sound"}) do
            for value,b in pairs(t[key]) do style(b,editable,"tab",value==d[key]) end
        end
    else
        local modern=ns.db.style=="modern"
        for key,b in pairs(f.matrix.controls) do
            local on=d.permissions[key]
            local locked=fixed and R:IsAdministrative(key)
            b.label:SetText(modern and b.caption or (on and "[x]  " or "[ ]  ")..b.caption)
            style(b,editable and not all and not locked,modern and "toggle" or "tab",on)
        end
    end
    local hint=not manage and L["Only the network owner can edit ranks."] or V.stale and L["This rank changed. Discard edits to reload it."]
        or not validColor(d.color) and L["Enter six hex digits for the rank color, for example #88CCFF."]
        or not V.appearance and all and L["Owner and guest permissions are fixed. You can edit their names and appearance."]
        or not V.appearance and d.id==R:Default() and L["New members start with this rank. The default rank cannot grant management permissions."]
        or not V.appearance and governance and L["Ranks with management permissions cannot be the default."]
        or L["Changes apply to this network only. WoW guild ranks stay unchanged."]
    f.hint:SetText(hint)
    style(f.reset,V.dirty)
    style(f.save,editable and V.dirty and validColor(d.color) and ns.Trim(d.name)~="","primary")
    style(f.delete,canSet and not d.builtin and not fixed,"danger")
end
local function drawRanks(f,manage)
    if V.focus or not V.original or not V.byID[V.original.id] then
        edit(V.focus);V.focus=nil
    elseif not same(V.original,V.byID[V.original.id]) then
        if V.dirty then V.stale=true else edit(V.original.id) end
    end
    local index=V.order[V.original.id]
    V.rankPage=f.pager:Show(V.rankPage,#V.list,#f.rows)
    for i,b in ipairs(f.rows) do
        local ix=i+(V.rankPage-1)*#f.rows
        local r=V.list[ix]
        local default=r and r.id==R:Default()
        drawRank(b,r,not V.creating and ix==index,true)
        b.name:SetWidth(default and 164 or 184);b.mark:SetShown(default==true)
        b.mark:SetVertexColor(unpack(W.theme().accent))
    end
    local movable=manage and not V.creating and not V.dirty and index>1 and index<#V.list
    style(f.up,movable and index>2);style(f.down,movable and index<#V.list-1)
    style(f.add,manage and not V.creating and #V.list<R.limit,"primary")
    f.form:SetShown(not V.creating);f.creation:SetShown(V.creating==true)
    if not V.creating then drawEditor(f,manage) end
end

local function closeMenu()
    V.menuOpen=false
    V.members.menu:Hide()
end
local function selectMember(b)
    if not b.member then return end
    closeMenu();cancel()
    V.member,V.choice=b.member.name,nil
    refresh()
end
local function selectOption(b)
    if not b.rank then return end
    V.choice,V.proposed,V.previous=b.rank.id,b.rank,R:For(V.member)
    closeMenu();cancel();refresh()
end
local function applyRank()
    local name,id=V.member,V.choice
    closeMenu()
    if name and id and R:CanAssign(name,id) and same(R:For(name),V.previous) and same(R.byID[id],V.proposed) then
        if write(function() return R:Assign(name,id) end) then
            V.choice=nil
            if R:IsPending(name) then V.waiting={name=name,id=id} end
        end
    else
        V.choice=nil;status(L["Rank or member changed. Review the assignment again."],true)
    end
    refresh()
end
local function buildMembers(parent)
    local f=frame(parent,18,112,878,544)
    local list=frame(f,0,0,476,544,"card")
    f.search=input(list,12,12,451,72,function()
        V.memberPage=1;V.member=nil;V.choice=nil
        closeMenu();cancel();refresh()
    end)
    f.placeholder=label(f.search,L["Search members or ranks"],3,4,395,"muted",13)
    label(list,L["Main character"],20,59,236,"accent")
    label(list,L["Rank"],268,59,180,"accent")
    f.rows={}
    for i=1,12 do
        local b=button(list,"",10,83+(i-1)*34,456,selectMember)
        b:SetHeight(32)
        b.name=label(b,"",11,8,232,"text",13)
        b.icon=W.icon(b,"office",16,"LEFT",257,0)
        b.rankName=label(b,"",281,8,164,"text",13)
        f.rows[i]=b
    end
    f.empty=label(list,L["No matching members."],20,225,425,"muted",13);f.empty:SetJustifyH("CENTER")
    f.pager=pager(list,12,503,451,function(d)
        V.memberPage=V.memberPage+d;V.member,V.choice=nil,nil
        closeMenu();cancel();refresh()
    end)
    local box=frame(f,488,0,390,544,"card")
    label(box,L["Rank assignment"],16,17,354,"accent")
    f.selected=label(box,"",16,42,354,"text",18)
    f.current=label(box,"",16,74,354,"muted",13)
    f.pick=rankRow(box,16,115,358,34,function()
        V.menuOpen=not V.menuOpen;V.optionPage=1;refresh()
    end)
    f.pick.arrow=W.icon(f.pick,"down",18,"RIGHT",-12,0)
    f.details={}
    for i=1,4 do
        local b=frame(box,16,161+(i-1)*65,354,65)
        b.heading=label(b,"",0,0,354,"accent")
        b.list=label(b,"",0,17,354,"muted",12,48)
        if b.list.SetJustifyV then b.list:SetJustifyV("TOP") end
        f.details[i]=b
    end
    f.apply=button(box,L["Assign rank"],16,500,358,applyRank)
    f.note=label(box,"",16,421,354,"muted",12,65)
    f.menu=frame(box,16,153,358,260,"input")
    f.menu:EnableMouse(true)
    f.choices={}
    for i=1,7 do
        f.choices[i]=rankRow(f.menu,6,6+(i-1)*31,346,29,selectOption)
    end
    f.options=pager(f.menu,8,227,342,function(d) V.optionPage=V.optionPage+d;refresh() end)
    f.menu:EnableMouseWheel(true)
    f.menu:SetScript("OnMouseWheel",function(_,d) V.optionPage=V.optionPage+(d>0 and -1 or 1);refresh() end)
    f.menu:Hide()
    return f
end
local function drawMembers(f,manage)
    if V.waiting and not R:IsPending(V.waiting.name) then
        local r=R:For(V.waiting.name)
        if V.member==V.waiting.name and V.message==L["Assignment requested. Waiting for the owner."] then
            local ok=r and r.id==V.waiting.id
            status(ok and L["Role saved."] or L["Rank assignment could not be confirmed. Refresh and try again."],not ok)
        end
        V.waiting=nil
    end
    local q=ns.Trim(f.search:GetText()):lower()
    f.placeholder:SetShown(f.search:GetText()=="")
    local members={}
    for _,m in ipairs(R:Members()) do
        local r=V.byID[m.rank]
        if r and (q=="" or m.name:lower():find(q,1,true) or r.name:lower():find(q,1,true)) then
            members[#members+1]=m
        end
    end
    V.memberPage=f.pager:Show(V.memberPage,#members,#f.rows)
    local first=(V.memberPage-1)*#f.rows
    local selected
    for i=1,#f.rows do
        local m=members[first+i]
        if m and m.name==V.member then selected=m end
    end
    if not selected then
        selected=members[first+1]
        -- Open on an editable main where possible. The owner normally
        -- sorts first but cannot be reassigned, even by the owner.
        if R:Can("assign") then
            for i=1,#f.rows do
                local m=members[first+i]
                if m and not m.blocked and m.name~=A.name and m.rank~="owner" and m.rank~="guest" then
                    selected=m;break
                end
            end
        end
        V.member,V.choice=selected and selected.name,nil
        closeMenu()
    end
    for i,b in ipairs(f.rows) do
        local m=members[first+i]
        b.member=m;b:SetShown(m~=nil)
        if m then
            local r=V.byID[m.rank]
            local color=rgb(r.color)
            style(b,true,m==selected and "tab" or "quiet",m==selected)
            W.stripe(b,i,m==selected,ns.db.style)
            b.name:SetText(safe(m.name));b.name:SetTextColor(unpack(m.blocked and W.theme().gold or W.theme().text))
            W.glyph(b.icon,r.icon,color)
            b.rankName:SetText(safe(r.name));b.rankName:SetTextColor(unpack(color))
        end
    end
    local options={}
    if selected and R:Can("assign") then
        for _,r in ipairs(V.list) do
            if r.id~=selected.rank and R:CanAssign(selected.name,r.id) then options[#options+1]=r end
        end
    end
    local pending=selected and R:IsPending(selected.name)
    local offline=not manage and not A:Peer(A.account.owner)
    local eligible=#options>0 and not pending and not offline
    if not eligible then closeMenu() end
    if V.choice and (not eligible or not R:CanAssign(selected.name,V.choice)
        or not same(V.byID[V.choice],V.proposed) or not same(V.byID[selected.rank],V.previous)) then
        V.choice=nil;status(L["Rank or member changed. Review the assignment again."],true)
    end
    local current=selected and V.byID[selected.rank]
    local pick=V.byID[V.choice] or current
    f.empty:SetShown(not selected)
    f.selected:SetText(selected and safe(selected.name) or L["No entry selected"])
    f.current:SetText(current and string.format(L["Current rank · %s"],safe(current.name)) or "")
    drawRank(f.pick,pick,false,eligible)
    style(f.pick,eligible,"tab",V.menuOpen)
    f.pick.arrow:SetShown(eligible)
    f.apply.label:SetText(pending and L["Waiting for the owner"] or L["Assign rank"])
    style(f.apply,V.choice~=nil and not V.menuOpen,"primary")
    f.menu:SetShown(V.menuOpen)
    if V.menuOpen then
        V.optionPage=f.options:Show(V.optionPage,#options,#f.choices)
        for i,b in ipairs(f.choices) do
            local r=options[(V.optionPage-1)*#f.choices+i]
            drawRank(b,r,r and r.id==V.choice,true)
        end
    end
    local rights={}
    for _,p in ipairs(R.permissions) do
        if not rights[p.group] then rights[p.group]={};rights[#rights+1]=p.group end
        local group=rights[p.group]
        if pick and pick.permissions[p.key] then group[#group+1]=p.label end
    end
    for i,group in ipairs(rights) do
        local b=f.details[i]
        b:SetShown(not V.menuOpen and selected~=nil)
        b.heading:SetText(group)
        b.list:SetText(#rights[group]>0 and table.concat(rights[group]," · ") or L["No permissions"])
    end
    local note=not selected and "" or selected.blocked and L["Blocked"] or pending and L["Waiting for the owner"]
        or not R:Can("assign") and L["You can view ranks but cannot assign them."]
        or not eligible and #options==0 and L["This member’s rank cannot be changed here."]
        or offline and L["The owner must be online to confirm this assignment."]
        or L["Alts inherit the rank. Only the membership main can use administrative and ledger permissions."]
    f.note:SetText(note)
end
local function buildHistory(parent)
    local f=frame(parent,18,112,878,544,"card")
    label(f,L["Time"],18,18,151,"accent")
    label(f,L["Changed by"],175,18,192,"accent")
    label(f,L["Change"],390,18,466,"accent")
    f.rows={}
    for i=1,9 do
        local b=frame(f,10,47+(i-1)*49,858,47)
        b.time=label(b,"",8,15,144,"muted")
        b.actor=label(b,"",165,15,201)
        b.change=label(b,"",380,1,466,"text",12,44)
        f.rows[i]=b
    end
    f.empty=label(f,L["No rank changes yet."],20,226,838,"muted",14);f.empty:SetJustifyH("CENTER")
    f.pager=pager(f,16,503,846,function(d) V.historyPage=V.historyPage+d;refresh() end)
    return f
end
local function drawHistory(f)
    local history=R:History()
    f.empty:SetShown(#history==0)
    V.historyPage=f.pager:Show(V.historyPage,#history,#f.rows)
    for i,b in ipairs(f.rows) do
        local entry=history[(V.historyPage-1)*#f.rows+i]
        b:SetShown(entry~=nil)
        if entry then
            W.stripe(b,i,false,ns.db.style)
            b.time:SetText(date and date(L["%Y-%m-%d %H:%M"],entry.time) or tostring(entry.time))
            b.actor:SetText(safe(entry.actor));b.change:SetText(safe(entry.text))
        end
    end
end

local function navigate(tab)
    if tab==V.tab or not discard(tab) then return end
    closeMenu();cancel()
    V.editor.name:ClearFocus();V.editor.hex:ClearFocus();V.members.search:ClearFocus()
    if V.tab=="ranks" then edit(V.original.id) end
    if tab=="titles" then
        ns.SuiteUI:Toggle("office")
        return
    end
    V.tab=tab;refresh()
end
local function build()
    V.surfaces,V.fonts={},{}
    local f=W.surface("Frame","GuildLoomRanks",UIParent)
    f:Hide();f:SetFrameStrata("HIGH");f:SetPoint("CENTER");W.movable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomRanks" end
    ns.UI:AddBackButton(f,768)
    local c=CreateFrame("Frame",nil,f)
    f.content=c
    f.title=label(c,"",20,10,700,"text",24)
    f.subtitle=label(c,"",21,45,715,"muted",12)
    f.close=button(c,"×",868,13,28,function()
        if discard("close") then f:Hide() end
    end)
    f.tabs={}
    for i,tab in ipairs(tabs) do
        local id=tab[1]
        f.tabs[id]=button(f,tab[2],0,0,215,function() navigate(id) end)
    end
    V.editor=buildRanks(c);V.members=buildMembers(c);V.history=buildHistory(c)
    f.status=label(c,"",21,661,869,"muted",12,36)
    f:RegisterEvent("UI_SCALE_CHANGED");f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:SetScript("OnEvent",refresh)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,d)
        local key=V.tab=="ranks" and "rankPage" or V.tab=="members" and "memberPage" or "historyPage"
        V[key]=V[key]+(d>0 and -1 or 1)
        if key=="memberPage" then V.member,V.choice=nil,nil;closeMenu() end
        refresh()
    end)
    f:SetScript("OnHide",function()
        closeMenu();V.members.search:ClearFocus();V.editor.newName:ClearFocus()
        V.editor.name:ClearFocus();V.editor.hex:ClearFocus()
    end)
    f:SetScript("OnShow",refresh)
    V.window=f
end
local function available()
    return A:Active() and A:Role()~="guest"
end
function V:Refresh()
    local f=self.window
    if self.writing or not f or not f:IsShown() then return end
    if not available() or self.network~=ns.db.network then f:Hide();return end
    local modern=ns.db.style=="modern"
    local palette=W.theme()
    W.shell(f,f.content,WIDTH,HEIGHT,"office",L["Ranks & permissions"],ns.db.style)
    local scale=f:GetEffectiveScale()
    if self.palette~=palette or self.scale~=scale then
        self.palette,self.scale=palette,scale
        for surface,role in pairs(self.surfaces) do W.skin(surface,role) end
        for font,spec in pairs(self.fonts) do
            font:SetFont(spec[2]>=18 and palette.heading or palette.font,spec[2],"")
            font:SetTextColor(unpack(palette[spec[1]]))
        end
    end
    style(f.close,true,"close")
    for i,t in ipairs(tabs) do
        local id=t[1]
        local b=f.tabs[id]
        local enabled=id~="titles" or ns.SuiteUI:AllowedTab("office")
        b:SetEnabled(enabled)
        if modern then W.rail(b,f,i,t[3],self.tab==id,ns.db.style)
        else
            anchor(b,18+(i-1)*221,75);b:SetSize(215,26)
            style(b,enabled,"tab",self.tab==id)
        end
        if id==self.tab then f.title:SetText(modern and t[2] or "GuildLoom  /  "..L["Ranks & permissions"]) end
    end
    f.subtitle:SetText(safe(ns.db.label))
    local manage=A:Can("manage")
    self.editor:SetShown(self.tab=="ranks");self.members:SetShown(self.tab=="members");self.history:SetShown(self.tab=="history")
    self.list,self.byID,self.order=R:List(),{},{}
    for i,r in ipairs(self.list) do self.byID[r.id],self.order[r.id]=r,i end
    if not self.list[1] then f:Hide();return end
    if self.tab=="ranks" then
        self.hint=manage and L["Set permissions per rank. Select Appearance & alerts to change the icon, color and login effects."]
            or L["Only the network owner can edit ranks."]
        drawRanks(self.editor,manage)
    elseif self.tab=="members" then
        self.hint=L["Each membership main appears once. Assigning a network rank never changes a WoW guild rank."]
        drawMembers(self.members,manage)
    else
        self.hint=manage and L["Recent changes to network ranks and assignments."] or L["Recent rank changes recorded on this account."]
        drawHistory(self.history)
    end
    status(self.message,self.issue)
end

function V:Open(tab)
    if not available() then return end
    if not self.window then build() end
    tab=(tab=="members" or tab=="history") and tab or "ranks"
    if self.window:IsShown() and self.network==ns.db.network then navigate(tab);return end
    self.network,self.tab=ns.db.network,tab
    self.rankPage,self.memberPage,self.optionPage,self.historyPage=1,1,1,1
    self.original,self.focus,self.member,self.choice,self.appearance,self.waiting=nil,nil,nil,nil,false,nil
    self.loading=true;self.members.search:SetText("");self.loading=nil
    closeMenu();cancel()
    ns.UI:Present(self.window)
end
