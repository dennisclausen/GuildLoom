local ADDON, ns = ...
local L = ns.L
local unpack = unpack or table.unpack

local UI = {}
ns.UI = UI

local ROWS, ROW_HEIGHT = 12, 24
local MEDIA = "Interface\\AddOns\\GuildLoom\\Media\\"
-- Keep the client font for locales outside the bundled Latin family.
local locale = GetLocale and GetLocale() or "enUS"
local latin = locale:match("^en") or locale:match("^de") or locale:match("^es")
    or locale:match("^fr") or locale:match("^it") or locale:match("^pt")
local defaultFont = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local palettes = {
    horizon = {
        bg = { .114,.143,.184, .995 }, border = { .226,.272,.326, 1 },
        accent = { .215,.772,1,1 }, text = { .95,.963,.987,1 },
        muted = { .652,.703,.77,1 }, gold = { 1,.778,.407,1 },
        font = latin and MEDIA.."Outfit.ttf" or defaultFont,
        heading = latin and MEDIA.."Outfit-SemiBold.ttf" or defaultFont,
    },
    obsidian = {
        bg = { .046,.046,.048,.997 }, border = { .223,.216,.224,1 },
        accent = { 1,.576,.731,1 }, text = { .985,.975,.98,1 },
        muted = { .736,.711,.725,1 }, gold = { .992,.816,.596,1 },
        banner = { .92,.815,.85,1 },
    },
    ember = {
        bg = { .102,.079,.070,.996 }, border = { .32,.24,.188,1 },
        accent = { 1,.677,.346,1 }, text = { 1,.96,.904,1 },
        muted = { .778,.699,.627,1 }, gold = { 1,.825,.50,1 },
        banner = { 1,.70,.41,1 },
    },
    classic = {
        bg = { 0.09, 0.07, 0.045, 0.98 }, border = { 0.68, 0.51, 0.24, 1 },
        accent = { 1, 0.82, 0.36, 1 }, text = { 1, 0.94, 0.81, 1 },
        muted = { 0.72, 0.66, 0.52, 1 }, font = "Fonts\\FRIZQT__.TTF",
        heading = "Fonts\\FRIZQT__.TTF", gold = { 1,.82,.36,1 },
    },
}

local function now()
    return GetTime and GetTime() or 0
end

local function safe(value)
    return ns:SafeText(tostring(value or ""))
end

local function theme(style)
    style=style or (ns.db and ns.db.style) or "modern"
    if style=="modern" then style=ns.db and ns.db.theme end
    return palettes[style] or palettes.horizon
end

local function text(parent, size, anchor, x, y, width)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(theme().font, size, "")
    f:SetTextColor(unpack(theme().text))
    f:SetJustifyH("LEFT")
    f:SetWordWrap(false)
    f:SetPoint(anchor or "TOPLEFT", parent, anchor or "TOPLEFT", x or 0, y or 0)
    if width then f:SetWidth(width) end
    UI.fonts = UI.fonts or {}
    UI.fonts[#UI.fonts + 1] = { object = f, size = size }
    return f
end

local function backdrop(frame, isTooltip, style)
    local p = theme(style)
    local classic = p == palettes.classic
    local scale = frame:GetEffectiveScale() or 1
    if frame.loomPalette==p and frame.loomScale==scale then return end
    frame.loomPalette,frame.loomScale=p,scale
    if frame.SetSnapToPixelGrid then frame:SetSnapToPixelGrid(true) end
    frame:SetBackdrop({
        bgFile = classic and "Interface\\Tooltips\\UI-Tooltip-Background" or "Interface\\Buttons\\WHITE8X8",
        edgeFile = classic and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\Buttons\\WHITE8X8",
        tile = classic, tileSize = 16, edgeSize = classic and 12 or (1 / math.max(scale, 0.1)),
        insets = { left = classic and 3 or 0, right = classic and 3 or 0, top = classic and 3 or 0, bottom = classic and 3 or 0 },
    })
    frame:SetBackdropColor(unpack(p.bg))
    frame:SetBackdropBorderColor(unpack(p.border))
    if isTooltip then frame:SetFrameStrata("TOOLTIP") end
end

local function fit(frame)
    if not frame then return end
    local scale = math.max(.1, math.min(1, (UIParent:GetWidth()-24) / frame:GetWidth(),
        (UIParent:GetHeight()-24) / frame:GetHeight()))
    if frame.loomFit~=scale then
        frame:SetScale(scale);frame.loomFit=scale
        if frame.loomPalette then backdrop(frame) end
    end
end

local function surface(kind, name, parent)
    local f = CreateFrame(kind or "Frame", name, parent, "BackdropTemplate")
    UI.surfaces = UI.surfaces or {}
    UI.surfaces[#UI.surfaces + 1] = f
    backdrop(f)
    return f
end

-- Shared window chrome. Decorations live on their owner and are reused when
-- switching styles. They never intercept clicks or create update handlers.
palettes.horizon.tones = {
    sidebar={.072,.095,.123,1}, card={.135,.169,.217,1}, input={.066,.089,.118,1},
    button={.112,.141,.182,1}, active={.092,.218,.314,1}, hot={.136,.247,.337,1},
    primary={.012,.471,.746,1}, primaryHot={.025,.559,.832,1}, edge={.094,.626,.903,1},
    danger={.34,.137,.164,1}, red={1,.61,.59,1}, hidden={0,0,0,0},
    row={.155,.193,.24,.68}, rowAlt={.129,.161,.204,.65}, dim={.409,.46,.527,1},
}
palettes.obsidian.tones = {
    sidebar={.023,.023,.025,1}, card={.082,.082,.087,1}, input={.016,.016,.018,1},
    button={.101,.099,.106,1}, active={.197,.103,.144,1}, hot={.168,.147,.162,1},
    primary={.59,.157,.334,1}, primaryHot={.689,.184,.383,1}, edge={.86,.386,.582,1},
    row={.102,.102,.107,.82}, rowAlt={.068,.068,.071,.86}, dim={.49,.47,.48,1},
}
palettes.ember.tones = {
    sidebar={.063,.047,.041,1}, card={.149,.113,.095,1}, input={.054,.041,.035,1},
    button={.167,.133,.107,1}, active={.269,.159,.087,1}, hot={.232,.177,.125,1},
    primary={.596,.265,.083,1}, primaryHot={.657,.303,.10,1}, edge={.888,.488,.207,1},
    row={.186,.146,.11,.73}, rowAlt={.131,.103,.09,.75}, dim={.522,.45,.389,1},
}
for _,p in ipairs({palettes.obsidian,palettes.ember}) do
    p.font,p.heading=palettes.horizon.font,palettes.horizon.heading
    for _,key in ipairs({"hidden","danger","red"}) do p.tones[key]=palettes.horizon.tones[key] end
end
local iconIDs={
    roster=0, members=0, community=1, settings=2, access=3, chat=4, join=5, create=6, invite=7,
    rotate=8, leave=9, help=10, office=11, crown=11, rooms=12, applications=13, ledger=14, map=15,
    games=16, notice=17, events=18, craft=19, groups=20, requests=21, polls=22, privacy=23,
    profile=24, pvp=25, stats=26, search=27, refresh=28, star=29, connect=30, close=31,
    track=32, thumb=33, up=34, down=35, check=36, arrow=37, online=38, guide=10, diagnose=4,
    dice=39,coins=40,disenchant=41,unlock=42,history=43,gem=44,glow=45,wash=46,
}
local function glyph(tex,name,color)
    local n=iconIDs[name] or 1
    if tex.SetTexture and tex.SetTexCoord then
        tex:SetTexture(MEDIA.."Icons.tga")
        local u,v=n%8/8,math.floor(n/8)/8
        local inset=name=="wash" and 1.5/256 or 0
        tex:SetTexCoord(u+inset,u+1/8-inset,v+inset,v+1/8-inset)
        tex:SetVertexColor(unpack(color or theme().text))
    end
end
local function icon(parent,name,size,anchor,x,y,color)
    if not parent.CreateTexture then return end
    local tex=parent:CreateTexture(nil,"ARTWORK")
    tex:SetSize(size,size);tex:SetPoint(anchor,x,y)
    glyph(tex,name,color)
    return tex
end
local function bar(parent,anchor,x,y,w,h,color)
    local tex=parent:CreateTexture(nil,"ARTWORK")
    tex:SetPoint(anchor,x,y);tex:SetSize(w,h)
    tex:SetColorTexture(unpack(color))
    return tex
end
local function move(o,anchor,parent,x,y)
    o:ClearAllPoints()
    o:SetPoint(anchor,parent,anchor,x,y)
end
local function paint(f)
    local role,on,hot=f.loomRole,f.loomOn,f.loomHot
    local p=f.loomPalette or theme()
    local bg,edge,fg=p.bg,p.border,p.text
    local tones=p.tones
    if tones then
        if role=="rail" then
            bg=hot and tones.hot or on and tones.active or tones.hidden
            edge=tones.hidden
            fg=on and p.accent or hot and p.text or p.muted
        elseif role=="primary" then
            bg=hot and tones.primaryHot or tones.primary
            edge=hot and p.accent or tones.edge
        elseif role=="danger" then
            bg=hot and tones.danger or tones.input
            edge=hot and tones.red or tones.danger
            fg=tones.red
        elseif role=="input" then
            bg=tones.input
            edge=on and tones.edge or p.border
        elseif role=="card" or role=="toggle" then
            bg=hot and tones.hot or tones.card
        elseif role=="close" then
            bg=hot and tones.danger or tones.input
            edge=hot and tones.red or p.border
        elseif role=="quiet" or role=="column" then
            bg=hot and tones.hot or tones.hidden
            edge=tones.hidden
            fg=on and p.accent or hot and p.text or p.muted
        elseif role=="rollCard" then
            bg,edge=tones.card,tones.hidden
        elseif role=="rollChoice" then
            bg=hot and tones.hot or (on or f.choice=="need") and tones.active or tones.button
            edge=(hot or on) and tones.edge or tones.hidden
            fg=(on or f.choice=="need") and p.accent or p.text
        elseif role=="button" or role=="tab" then
            bg=hot and tones.hot or on and tones.active or tones.button
            edge=(hot or on) and tones.edge or p.border
            fg=on and p.accent or p.text
        end
        if f.IsEnabled and f:IsEnabled()==false then
            fg=tones.dim
            if role=="rollChoice" then
                bg=on and tones.active or tones.input
                edge=on and tones.edge or tones.hidden
                if on then fg=p.accent end
            elseif role=="rail" then bg,edge=tones.hidden,tones.hidden
            else bg,edge=tones.input,p.border end
        end
    elseif hot then edge=p.accent end
    f:SetBackdropColor(unpack(bg));f:SetBackdropBorderColor(unpack(edge))
    if f.label and f.label.SetTextColor then f.label:SetTextColor(unpack(fg)) end
    if role=="rail" and f.loomIcon then f.loomIcon:SetVertexColor(unpack(fg)) end
    if role=="rollChoice" and f.choiceIcon then f.choiceIcon:SetVertexColor(unpack(fg)) end
end
local function enterControl(f) f.loomHot=true;paint(f) end
local function leaveControl(f) f.loomHot=nil;paint(f) end
local function skin(f,role,selected,style)
    if not f then return end
    local p=theme(style)
    backdrop(f,false,style)
    local tones=p.tones
    local rail=tones~=nil and role=="rail"
    local toggle=tones~=nil and role=="toggle"
    if f.loomIcon then
        f.loomIcon:SetShown(rail);f.loomLine:SetShown(rail and selected or false)
    end
    if toggle and not f.loomTrack then
        f.loomTrack=icon(f,"track",30,"RIGHT",-9,0)
        f.loomThumb=icon(f,"thumb",14,"RIGHT",-11,0)
    end
    if f.loomTrack then
        f.loomTrack:SetShown(toggle);f.loomThumb:SetShown(toggle)
        if toggle then
            f.loomTrack:SetVertexColor(unpack(selected and tones.edge or tones.dim))
            move(f.loomThumb,"RIGHT",f,selected and -11 or -23,0)
        end
    end
    if f.label and (toggle or rail or f.loomInset) then
        if rail or toggle then
            move(f.label,"LEFT",f,rail and 39 or 12,0)
            f.label:SetJustifyH("LEFT")
            f.label:SetWidth(math.max(1,f:GetWidth()-(rail and 44 or 57)))
            f.label:SetFont(rail and selected and p.heading or p.font,rail and 13 or 12,"")
            f.loomInset=true
        else
            move(f.label,"CENTER",f,0,0)
            f.label:SetWidth(math.max(1,f:GetWidth()-10))
            f.label:SetJustifyH("CENTER");f.label:SetFont(p.font,12,"")
            f.loomInset=nil
        end
    end
    if f.label and f.label.SetFont and not rail and not toggle then
        local size=(role=="close" and tones) and 19 or 12
        if f.loomFace~=p.font or f.loomSize~=size then
            f.label:SetFont(p.font,size,"")
            f.loomFace,f.loomSize=p.font,size
        end
    end
    f.loomRole,f.loomOn=role,selected
    paint(f)
end
local function rail(b,window,index,name,selected,style)
    local p=theme(style)
    if not p.tones then return end
    b:ClearAllPoints();b:SetPoint("TOPLEFT",window,"TOPLEFT",9,-92-(index-1)*39)
    b:SetSize(184,36)
    if not b.loomIcon then
        b.loomIcon=icon(b,name,18,"LEFT",12,0)
        b.loomLine=bar(b,"LEFT",0,0,3,36,p.accent)
    elseif name~=b.loomGlyph then glyph(b.loomIcon,name) end
    b.loomGlyph=name
    b.loomLine:SetColorTexture(unpack(p.accent))
    skin(b,"rail",selected,style)
end
local function stripe(row,index,selected,style)
    local tones=theme(style).tones
    if not tones then
        if row.loomStripe then row.loomStripe:Hide() end
        return
    end
    if not row.loomStripe then
        row.loomStripe=row:CreateTexture(nil,"BACKGROUND")
        row.loomStripe:SetAllPoints()
    end
    row.loomStripe:SetColorTexture(unpack(selected and tones.active or index%2==0 and tones.row or tones.rowAlt))
    row.loomStripe:Show()
end
local function shellArtwork(frame,width,height)
    local art={}
    local modern=palettes.horizon
    local function add(o) art[#art+1]=o;return o end
    local function title(value,anchor,x,y,size,color,face)
        local t=add(frame:CreateFontString(nil,"OVERLAY"))
        t:SetPoint(anchor,x,y);t:SetFont(face or modern.font,size,"")
        t:SetText(value);t:SetTextColor(unpack(color))
        return t
    end
    art.sidebar=add(bar(frame,"TOPLEFT",1,-1,201,height+22,modern.tones.sidebar))
    art.rules={
        add(bar(frame,"TOPLEFT",201,-1,1,height+22,modern.border)),
        add(bar(frame,"TOPLEFT",14,-76,174,1,modern.border)),
        add(bar(frame,"BOTTOMLEFT",14,42,174,1,modern.border)),
        add(bar(frame,"TOPLEFT",202,-93,width-1,1,modern.border)),
    }
    local logo=add(frame:CreateTexture(nil,"ARTWORK"))
    logo:SetSize(44,44);logo:SetPoint("TOPLEFT",16,-17)
    if logo.SetTexture then logo:SetTexture(MEDIA.."GuildLoom.tga") end
    art.brand=title("GuildLoom","TOPLEFT",69,-17,21,modern.text,modern.heading)
    art.edition=title("F O R E V E R","TOPLEFT",70,-44,10,modern.gold,modern.heading)
    art.version=title("v"..tostring(ns.VERSION or ""),"BOTTOMLEFT",21,15,11,modern.muted)
    local banner=add(frame:CreateTexture(nil,"ARTWORK"))
    art.banner=banner
    banner:SetPoint("TOPRIGHT",-1,-1);banner:SetSize(368,92)
    if banner.SetTexture then banner:SetTexture(MEDIA.."Horizon.tga") end
    art.line=add(bar(frame,"TOPLEFT",222,-93,46,2,modern.accent))
    art.mark=add(icon(frame,"roster",15,"TOPLEFT",222,-13,modern.gold))
    art.caption=title("","TOPLEFT",244,-13,12,modern.muted)
    return art
end
local function shell(frame,content,width,height,name,caption,style)
    local p=theme(style)
    local active=p.tones~=nil
    if frame.loomModern~=active or frame.loomContent~=content
        or frame.loomWidth~=width or frame.loomHeight~=height then
        frame.loomModern,frame.loomContent=active,content
        frame.loomWidth,frame.loomHeight=width,height
        frame:SetSize(width+(active and 202 or 0),height+(active and 24 or 0))
        if content then
            content:SetSize(width,height)
            move(content,"TOPLEFT",frame,active and 202 or 0,active and -24 or 0)
        end
        if active and not frame.loomArt then frame.loomArt=shellArtwork(frame,width,height) end
        for _,obj in ipairs(frame.loomArt or {}) do obj:SetShown(active) end
        local back=frame.loomBack
        if back then
            if active then move(back,"BOTTOMLEFT",frame,102,9)
            else move(back,"TOPLEFT",frame,back.classicX,-13) end
            skin(back,"button",false,style)
        end
    end
    local art=frame.loomArt
    if active and art then
        if art.palette~=p then
            art.sidebar:SetColorTexture(unpack(p.tones.sidebar))
            for _,rule in ipairs(art.rules) do rule:SetColorTexture(unpack(p.border)) end
            art.line:SetColorTexture(unpack(p.accent))
            art.brand:SetTextColor(unpack(p.text))
            art.edition:SetTextColor(unpack(p.gold))
            art.version:SetTextColor(unpack(p.muted))
            art.caption:SetTextColor(unpack(p.muted))
            if art.banner.SetDesaturated then art.banner:SetDesaturated(p.banner~=nil) end
            if p.banner then art.banner:SetVertexColor(unpack(p.banner))
            else art.banner:SetVertexColor(1,1,1,1) end
            art.palette,art.name=p,nil
        end
        if art.name~=name then glyph(art.mark,name,p.gold);art.name=name end
        art.caption:SetText(caption or "")
    end
    fit(frame)
    skin(frame,"window",false,style)
end

local function button(parent, caption, width, x, y, callback)
    local b = surface("Button", nil, parent)
    b:SetSize(width, 26)
    b:SetPoint("TOPLEFT", x, y)
    b.label = text(b, 12, "CENTER", 0, 0, width - 10)
    b.label:SetJustifyH("CENTER")
    b.label:SetText(caption)
    b:SetScript("OnClick", callback)
    b:SetScript("OnEnter", enterControl)
    b:SetScript("OnLeave", leaveControl)
    b:SetScript("OnHide", leaveControl)
    b:SetScript("OnEnable",paint)
    b:SetScript("OnDisable",leaveControl)
    skin(b,caption=="×" and "close" or "button")
    return b
end

local function enableDragging(frame)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
end

local function makeMovable(frame)
    enableDragging(frame)
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
        self.moving = true
    end)
    frame:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self:StopMovingOrSizing()
        self.moving = nil
    end)
end

UI.Widgets={surface=surface,text=text,button=button,movable=makeMovable,theme=theme,fit=fit,
    shell=shell,skin=skin,rail=rail,stripe=stripe,icon=icon,glyph=glyph}

-- A swatch uses its own palette, including when switching back to Classic.
-- The check mark distinguishes the current choice without relying on color.
function UI.Widgets.themePicker(parent,x,y,width,onChoose)
    local choices={{"horizon",L["Horizon"]},{"obsidian",L["Obsidian"]},{"ember",L["Ember"]},{"classic",L["Classic"]}}
    local picker={}
    local w=math.floor((width-18)/4)
    for i,choice in ipairs(choices) do
        local id=choice[1]
        local b=button(parent,choice[2],w,x+(i-1)*(w+6),y,function()
            onChoose(id=="classic" and "classic" or "modern",id)
        end)
        local p=palettes[id]
        b.swatch=bar(b,"BOTTOM",0,2,w-10,2,p.accent)
        b.check=icon(b,"check",13,"LEFT",5,0,p.accent)
        picker[id]=b
    end
    function picker:Refresh(style,palette)
        for _,choice in ipairs(choices) do
            local id=choice[1]
            local b=self[id]
            local selected=(style=="classic" and "classic" or palette)==id
            skin(b,"tab",selected,id)
            b.check:SetShown(selected)
            b.swatch:SetWidth(selected and w-10 or 22)
            move(b.label,"CENTER",b,selected and 6 or 0,1)
            b.label:SetWidth(w-(selected and 21 or 8))
        end
    end
    return picker
end

function UI.Widgets.showDialog(dialog,owner)
    -- Recompute after the parent has been raised or moved since the last use.
    if dialog.SetFrameLevel and owner.GetFrameLevel then dialog:SetFrameLevel(owner:GetFrameLevel()+20) end
    dialog:Show()
    dialog:Raise()
end

-- A frame's children can draw above a sibling window in the same stratum.
-- Switch entire views, keeping only the existing frames as return targets.
-- Never reopen a view from OnHide (Escape, UIParent hiding or loss of access).
function UI:DismissPopups()
    if ns.EventPicker then ns.EventPicker:Close() end
    if self.hover then self.hover:Hide() end
    if self.playerMenu then self.playerMenu:Hide() end
    if self.personalEditor then self.personalEditor:Hide() end
    if ns.Emoji and ns.Emoji.picker then ns.Emoji.picker:Hide() end
end

function UI:ShowPopup(frame)
    local owner=self.currentView
    if owner and owner:IsShown() then
        frame:SetFrameStrata("FULLSCREEN_DIALOG")
        self.Widgets.showDialog(frame,owner)
    else
        frame:SetFrameStrata("DIALOG")
        frame:Show()
        frame:Raise()
    end
end

function UI:DialogOpen()
    local keys=ns.MasterKeyUI and ns.MasterKeyUI.dialog
    local invite=ns.AccessUI and ns.AccessUI.copy
    local export=ns.SuiteUI and ns.SuiteUI.copy
    local picker=ns.EventPicker and ns.EventPicker.dialog
    return picker and picker:IsShown() or keys and keys:IsShown() or invite and invite:IsShown() or export and export:IsShown()
end

function UI:AddBackButton(frame,classicX,parent)
    local back=button(parent or frame,L["Back"],86,classicX,-13,function() UI:Back(frame) end)
    back.classicX=classicX
    back:Hide()
    frame.loomBack=back
end

function UI:Present(frame)
    local current=self.currentView
    local sameNetwork=self.viewNetwork==ns.db.network and ns.Access:Active()
    if current==frame and frame:IsShown() and sameNetwork then
        if frame~=self.settings then frame:Raise() end
        return
    end
    local wasOpen=current and current:IsShown()
    if wasOpen and current==self.settings and current~=frame and current:IsVisible() then
        -- Blizzard owns the canvas. A blocked close must not open another view on top.
        if SettingsPanel and HideUIPanel then HideUIPanel(SettingsPanel) end
        if current:IsVisible() then return end
    end
    self:DismissPopups()
    local history=self.history or {}
    local returning=false
    if not wasOpen or not sameNetwork then
        history={}
    else
        -- Each view occurs at most once. Reopening an ancestor unwinds the path.
        for i,previous in ipairs(history) do
            if previous==frame then
                for j=#history,i,-1 do history[j]=nil end
                returning=true
                break
            end
        end
        if frame==self.window then
            history={}
        elseif not returning and (current==self.window or current==self.settingsFallback or current==self.settings
            or ns.PluginUI and current==ns.PluginUI.window
            or ns.RankUI and current==ns.RankUI.window
            or ns.ChatUI and current==ns.ChatUI.window
            or ns.InboxUI and current==ns.InboxUI.window
            or ns.SuiteUI and current==ns.SuiteUI.window or ns.NetworkUI and current==ns.NetworkUI.window) then
            history[#history+1]=current
        end
    end
    if wasOpen and current~=frame and current~=self.settings then current:Hide() end
    self.currentView,self.history,self.viewNetwork=frame,history,ns.db.network
    if frame.loomBack then frame.loomBack:SetShown(#history>0 and not (ns.Welcome and ns.Welcome.step)) end
    if frame==self.settingsFallback or frame==self.settings then self.settings.resume=returning end
    if frame==self.settings then return end
    frame:Show()
    frame:Raise()
end

function UI:Back(frame)
    if frame~=self.currentView or not frame:IsShown() then return end
    local previous=self.history[#self.history]
    if not previous or self.viewNetwork~=ns.db.network or not ns.Access:Active()
        or (previous==self.window and not ns.Access:Can("roster")) then
        frame:Hide()
        return
    end
    if previous==self.settings then self:OpenSettings();return end
    self:Present(previous)
    if ns.NetworkUI and previous==ns.NetworkUI.window then ns.NetworkUI:Refresh() end
    if ns.RankUI and previous==ns.RankUI.window then ns.RankUI:Refresh() end
end

local function whisper(name)
    if not name then return end
    if ChatFrameUtil and ChatFrameUtil.SendTell then
        ChatFrameUtil.SendTell(name)
    elseif ChatFrame_SendTell then
        ChatFrame_SendTell(name)
    elseif ChatFrameUtil and ChatFrameUtil.OpenChat then
        ChatFrameUtil.OpenChat("/w " .. name .. " ", DEFAULT_CHAT_FRAME)
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat("/w " .. name .. " ", DEFAULT_CHAT_FRAME)
    end
end

local function ageLabel(age)
    if not age then return L["No updates yet."] end
    if age < 60 then return string.format(L["Updated %d s ago"], math.max(0, math.floor(age))) end
    return string.format(L["Updated %d min ago"], math.floor(age / 60))
end

local function guildSummary(summary)
    local parts = {}
    for _, guild in ipairs(summary.guilds or {}) do
        parts[#parts + 1] = safe(guild.name) .. ": " .. (guild.fresh and tostring(guild.count or 0) or L["waiting"])
    end
    return table.concat(parts, "    ·    ")
end

local function rosterName(item)
    local name=ns.db.style=="modern" and ns.Model:DisplayName(item.name) or item.name
    return safe(item.alias and (item.alias.." · "..name) or name)
end

function UI:HideHoverLater()
    if not self.hover then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.12, function()
            if UI.hover and not UI.hover:IsMouseOver() and not UI.hud:IsMouseOver() then UI.hover:Hide() end
        end)
    else
        self.hover:Hide()
    end
end

local function hoverRowHighlight(row,on)
    if not row.loomStripe or not theme().tones then return end
    stripe(row,row.index,on)
    row.focus:SetShown(on)
end

local function styleHover(f,p)
    local modern=p.tones~=nil
    f.palette=p
    f.pending:SetColorTexture(unpack(p.gold))
    f.symbol:SetVertexColor(unpack(p.accent))
    f.rule:SetColorTexture(unpack(p.border))
    f.rule:SetShown(modern)
    f.art:SetShown(modern)
    if f.art.SetDesaturated then f.art:SetDesaturated(p.banner~=nil) end
    f.art:SetVertexColor(unpack(p.banner or {1,1,1}))
    f.title:SetFont(p.heading,modern and 15 or 14,"")
    f.title:SetWidth(modern and 350 or 558)
    f.count:SetShown(modern)
    f.count:SetFont(p.heading,13,"")
    f.count:SetTextColor(unpack(p.accent))
    f.accent:SetShown(modern)
    f.accent:SetColorTexture(unpack(p.accent))
    f.divider:SetShown(modern)
    f.divider:SetColorTexture(unpack(p.border))
    f.headers[2]:SetJustifyH(modern and "CENTER" or "LEFT")
    f.headers[3]:SetWidth(modern and 74 or 165)
    f.headers[4]:SetWidth(modern and 158 or 178)
    for i,header in ipairs(f.headers) do
        move(header,"TOPLEFT",f,({14,199,244,modern and 326 or 416})[i],modern and -62 or -56)
        header:SetFont(modern and p.heading or p.font,11,"")
        header:SetTextColor(unpack(p.muted))
    end
    for i,row in ipairs(f.rows) do
        local dy=modern and -5 or 0
        move(row,"TOPLEFT",f,14,modern and -81-(i-1)*25 or -75-(i-1)*21)
        row:SetSize(modern and 472 or 580,modern and 25 or 21)
        move(row.level,"TOPLEFT",row,185,dy)
        row.level:SetJustifyH(modern and "CENTER" or "LEFT")
        move(row.guild,"TOPLEFT",row,230,dy)
        row.guild:SetWidth(modern and 74 or 165)
        row.guild:SetTextColor(unpack(modern and p.muted or p.text))
        move(row.zone,"TOPLEFT",row,modern and 312 or 402,dy)
        row.zone:SetWidth(modern and 158 or 178)
        row.star:SetVertexColor(unpack(p.gold))
        row.focus:SetColorTexture(unpack(p.accent))
        local hot=modern and row:IsMouseOver()
        row.focus:SetShown(hot)
        stripe(row,i,hot)
        if row.loomStripe then
            row.loomStripe:ClearAllPoints()
            row.loomStripe:SetPoint("TOPLEFT",-5,0)
            row.loomStripe:SetPoint("BOTTOMRIGHT",5,0)
        end
    end
end

function UI:ShowHover(summary)
    if self.hud.editing or self.hud.moving or self:DialogOpen() then return end
    if not ns.Access:Can("roster") then if self.hover then self.hover:Hide() end;return end
    if not self.hover then
        self.hover = surface("Frame", nil, UIParent)
        self.hover:SetWidth(610)
        self.hover:SetClampedToScreen(true)
        self.hover:SetFrameStrata("TOOLTIP")
        self.hover:EnableMouse(true)
        self.hover:EnableMouseWheel(true)
        self.hover:SetScript("OnMouseWheel",function(_,delta)
            UI.hoverOffset=(UI.hoverOffset or 0)-delta*3;UI.hoverSnapshot=nil;UI:ShowHover()
        end)
        self.hover:SetScript("OnHide",function() UI.hoverSnapshot=nil;UI.hoverOffset=0 end)
        self.hover:SetScript("OnLeave", function() UI:HideHoverLater() end)
        local art=self.hover:CreateTexture(nil,"ARTWORK")
        art:SetSize(208,52);art:SetPoint("TOPRIGHT",-1,-1)
        if art.SetTexture then art:SetTexture(MEDIA.."Horizon.tga") end
        art:SetAlpha(.4)
        self.hover.art=art
        self.hover.symbol = icon(self.hover,"roster",16,"TOPLEFT",14,-13,theme().accent)
        self.hover.count=text(self.hover,13,"TOPRIGHT",-14,-14,94)
        self.hover.count:SetJustifyH("RIGHT")
        self.hover.title = text(self.hover, 14, "TOPLEFT", 36, -13, 558)
        self.hover.subtitle = text(self.hover, 11, "TOPLEFT", 14, -34, 580)
        self.hover.headers = {}
        for _, h in ipairs({ { L["PLAYER"], 14, 180 }, { L["LEVEL"], 199, 38 }, { L["GUILD"], 244, 165 }, { L["ZONE"], 416, 178 } }) do
            local label = text(self.hover, 11, "TOPLEFT", h[2], -56, h[3])
            label:SetText(h[1])
            self.hover.headers[#self.hover.headers + 1] = label
        end
        self.hover.rows = {}
        for i = 1, 14 do
            local row = CreateFrame("Button", nil, self.hover)
            row.index=i
            row.star=icon(row,"star",12,"LEFT",0,0)
            row.focus=bar(row,"LEFT",-5,0,2,17,theme().accent)
            row.name = text(row, 12, "TOPLEFT", 0, 0, 180)
            row.level = text(row, 12, "TOPLEFT", 185, 0, 38)
            row.guild = text(row, 11, "TOPLEFT", 230, 0, 165)
            row.zone = text(row, 11, "TOPLEFT", 402, 0, 178)
            row:RegisterForClicks("LeftButtonUp","RightButtonUp")
            row:SetScript("OnClick",function(self,mouseButton)
                if mouseButton=="RightButton" then UI:OpenPlayerMenu(self.playerName,self) else whisper(self.playerName) end
            end)
            row:SetScript("OnEnter",function(self) hoverRowHighlight(self,true);UI:PlayerTooltip(self,self.item) end)
            row:SetScript("OnLeave",function(self)
                hoverRowHighlight(self,false)
                if GameTooltip then GameTooltip:Hide() end
                UI:HideHoverLater()
            end)
            self.hover.rows[i] = row
        end
        self.hover.footer = text(self.hover, 11, "BOTTOMLEFT", 14, 12, 580)
        self.hover.rule=bar(self.hover,"TOPLEFT",14,-53,472,1,theme().border)
        self.hover.accent=bar(self.hover,"TOPLEFT",14,-53,30,2,theme().accent)
        self.hover.divider=bar(self.hover,"BOTTOMLEFT",14,34,472,1,theme().border)
        self.hover.pending=bar(self.hover,"BOTTOMLEFT",14,17,12,2,theme().gold)
        self.hover.coverage=text(self.hover,11,"BOTTOMLEFT",33,12,453)
        self.hover.coverage:SetText(L["Some guilds have not sent a recent update."])
    end
    local rows,total,offset
    local pinned=self.hover:IsMouseOver() or (self.playerMenu and self.playerMenu:IsShown())
    for _,row in ipairs(self.hover.rows) do if row:IsMouseOver() then pinned=true;break end end
    if not pinned then self.hoverSnapshot=nil end
    local stamp, fresh = now()
    if self.hoverSnapshot then
        rows,total,offset=self.hoverSnapshot,self.hoverTotal,self.hoverOffset
        -- Only a pinned list needs to reconcile old targets with a new roster.
        fresh={}
        for _,entry in ipairs(ns.Model:RosterRows({},stamp,true)) do fresh[entry.name:lower()]=entry end
    else
        rows,total,offset=ns.Model:HoverRows(14,self.hoverOffset,stamp)
        self.hoverSnapshot,self.hoverTotal,self.hoverOffset=rows,total,offset
    end
    summary = summary or ns.Model:Summary(stamp)
    local count = math.min(#rows, #self.hover.rows)
    local incomplete=summary.fresh<summary.total
    local modern=theme().tones~=nil
    local height=modern and (count==0 and 148 or 122+count*25) or (count==0 and 130 or 108+count*21)
    self.hover:SetHeight(height+(incomplete and 17 or 0))
    move(self.hover.divider,"BOTTOMLEFT",self.hover,14,(incomplete and 51 or 34)+(count==0 and 25 or 0))
    self.hover.pending:SetShown(incomplete)
    self.hover.coverage:SetShown(incomplete)
    self.hover.coverage:SetTextColor(unpack(theme().gold))
    move(self.hover.footer,"BOTTOMLEFT",self.hover,14,incomplete and 29 or 12)
    self.hover:SetWidth(modern and 500 or 610)
    if self.hover.palette~=theme() then styleHover(self.hover,theme()) end
    fit(self.hover)
    self.hover:ClearAllPoints()
    local scale=self.hud.GetScale and self.hud:GetScale() or 1
    local top=self.hud.GetTop and self.hud:GetTop()
    local right=self.hud.GetRight and self.hud:GetRight()
    local below=top and UIParent:GetHeight()-top*scale<self.hover:GetHeight()*self.hover.loomFit+5
    local side=right and right*scale>UIParent:GetWidth()/2 and "RIGHT" or "LEFT"
    self.hover:SetPoint((below and "TOP" or "BOTTOM")..side,self.hud,
        (below and "BOTTOM" or "TOP")..side,0,below and -3 or 3)
    local online=string.format(L["%d online"],summary.online)
    self.hover.title:SetText(safe(ns.db.label)..(modern and "" or "  ·  "..online))
    self.hover.count:SetText(online)
    self.hover.subtitle:SetText(guildSummary(summary))
    self.hover.subtitle:SetTextColor(unpack(theme().muted))
    for i, row in ipairs(self.hover.rows) do
        local original = rows[i]
        local item=original
        if original and fresh then
            item=fresh[original.name:lower()]
            if not item then item=ns.Copy(original);item.obsolete=true end
        end
        row:SetShown(item ~= nil)
        if item then
            row.item=item
            row.playerName = item.name
            local star=modern and item.favorite
            row.star:SetShown(not not star)
            move(row.name,"TOPLEFT",row,star and 16 or 0,modern and -5 or 0)
            row.name:SetWidth(star and 164 or 180)
            row.name:SetText((item.favorite and not modern and "* " or "")..rosterName(item)
                ..(item.obsolete and " ["..L["waiting"].."]" or item.status == "AFK" and " [AFK]" or item.status == "DND" and " [DND]" or ""))
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.class]
            row.name:SetTextColor(color and color.r or theme().text[1], color and color.g or theme().text[2], color and color.b or theme().text[3])
            row.level:SetText(tostring(item.level or "?"))
            row.guild:SetText(safe(item.affiliation or (modern and ns.Model:GuildTag(item.guild) or item.guild)))
            row.zone:SetText(safe(item.zone ~= "" and item.zone or L["Unknown"]))
            row.zone:SetTextColor(unpack(item.sameZone and theme().accent or theme().text))
        end
    end
    self.hover.subtitle:SetWidth(modern and 472 or 580);self.hover.footer:SetWidth(modern and 472 or 580)
    self.hover.footer:SetWordWrap(count==0)
    self.hover.footer:SetHeight(count==0 and 40 or 15)
    self.hover.footer:SetText(count==0 and (ns.db.shareRoster and L["No roster data yet. Connect to a GuildLoom user in each partner guild."]
        or L["Data sharing is off. Enable it in Settings to see other guilds in the roster."])
        or total>count and string.format(L["%d more · Scroll for more players · Right-click for actions"],total-count)
        or L["Left-click to whisper · Right-click for actions"])
    self.hover.footer:SetTextColor(unpack(theme().muted))
    backdrop(self.hover, true)
    self.hover:Show()
end

local function positionHUD(hud)
    if hud.moving then return end
    local pos = ns.db.position or ns.DEFAULTS.position
    local anchor = ns.db.hudAnchor=="minimap" and Minimap or UIParent
    if UI.hudAnchor==anchor and UI.hudPosition==pos then return end
    UI.hudAnchor,UI.hudPosition=anchor,pos
    hud:ClearAllPoints()
    if anchor==UIParent then
        hud:SetPoint(pos.point, UIParent, pos.relativePoint, pos.x, pos.y)
    else
        hud:SetPoint("BOTTOMRIGHT",Minimap,"BOTTOMLEFT",-36,0)
    end
end

local function updateHUDAlpha(hud)
    local idle = not (hud.hovered or hud.moving or hud.editing)
    local p=theme()
    if p.tones and hud.idle~=idle then
        hud:SetBackdropBorderColor(unpack(idle and p.border or p.accent))
        hud.wash:SetAlpha(idle and .13 or .23)
        hud.idle=idle
    end
    local alpha = idle and ns.db.fadeHUD and .60 or 1
    if hud.lastAlpha ~= alpha then
        hud:SetAlpha(alpha)
        hud.lastAlpha = alpha
    end
end

local function hideMoveHint(hud)
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(hud) then GameTooltip:Hide() end
end

local function stopHUDDrag(hud, cancel)
    if not hud.moving then return end
    hud:StopMovingOrSizing()
    hud.moving = nil
    -- StartMoving detaches the minimap anchor. Keep SavedVariables as the
    -- single source of truth, including after an interrupted drag.
    if not cancel then
        local point, _, relativePoint, x, y = hud:GetPoint(1)
        if point and relativePoint and x and y then
            ns.db.position = { point=point, relativePoint=relativePoint, x=x, y=y }
            ns.db.hudAnchor = "free"
            local dock = UI.settings.fields.hudDock
            dock:SetChecked(false)
            dock:Restyle()
        end
    end
    if hud.SetUserPlaced then hud:SetUserPlaced(false) end
    UI.hudPosition = nil
    positionHUD(hud)
    updateHUDAlpha(hud)
end

local function enableHUDEditing(hud)
    local blizzard, ellesmere = false, false
    local function sync()
        local active = blizzard or ellesmere
        if hud.editing == active then return end
        hud.editing = active
        stopHUDDrag(hud, true)
        hideMoveHint(hud)
        if UI.hover then UI.hover:Hide() end
        hud:SetFrameStrata(active and "DIALOG" or "MEDIUM")
        hud:SetBackdropBorderColor(unpack(active and theme().accent or theme().border))
        updateHUDAlpha(hud)
    end
    -- These are registry callbacks, not frame events. Edit Mode can hide
    -- its manager temporarily without ending the editing session.
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Enter", function() blizzard=true; sync() end, hud)
        EventRegistry:RegisterCallback("EditMode.Exit", function() blizzard=false; sync() end, hud)
        if EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive then
            blizzard = EditModeManagerFrame:IsEditModeActive() or false
        end
    end
    -- Unlock Mode is separate from Blizzard Edit Mode. GuildLoom saves
    -- its own position on drop, without modifying an EllesmereUI profile.
    if type(EllesmereUI)=="table" and type(EllesmereUI.RegisterUnlockModeListener)=="function" then
        local function unlock(visible) ellesmere=visible; sync() end
        -- A partial update to the optional addon must not block login.
        local ok = pcall(EllesmereUI.RegisterUnlockModeListener, EllesmereUI, ADDON, unlock, unlock)
        if not ok then ellesmere=false end
    end
    sync()
end

local function createHUD()
    local hud = surface("Button", "GuildLoomHUD", UIParent)
    UI.hud = hud
    hud:SetSize(48, 24)
    hud:SetFrameStrata("MEDIUM")
    hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    enableDragging(hud)
    hud:SetScript("OnDragStart", function(self)
        if self.moving or (ns.db.locked and not self.editing) then return end
        if UI.hover then UI.hover:Hide() end
        hideMoveHint(self)
        self:StartMoving()
        self.moving = true
        updateHUDAlpha(self)
    end)
    hud:SetScript("OnDragStop", function(self) stopHUDDrag(self, false) end)
    hud.label = text(hud, 12, "LEFT", 12, 0, 124)
    hud.count = text(hud, 14, "RIGHT", -12, 0, 52)
    hud.count:SetJustifyH("RIGHT")
    hud.wash=icon(hud,"wash",22,"LEFT",1,0,theme().accent)
    hud.symbol=icon(hud,"roster",17,"LEFT",10,0,theme().accent)
    hud.live=icon(hud,"online",8,"LEFT",18,-5,{.40,.93,.72,1})
    hud.rule=bar(hud,"RIGHT",-63,0,1,17,theme().border)
    -- This underline has no effect on the measured width or the click area.
    hud.pending=bar(hud,"BOTTOMRIGHT",-6,2,12,2,theme().gold)
    hud.measure = hud:CreateFontString(nil, "BACKGROUND")
    hud.measure:Hide()
    hud.label:SetWordWrap(true)
    if hud.label.SetNonSpaceWrap then hud.label:SetNonSpaceWrap(true) end
    hud:SetScript("OnEnter", function(self)
        self.hovered = true
        updateHUDAlpha(self)
        if self.editing and not self.moving and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetText("GuildLoom")
            GameTooltip:AddLine(L["Drag to move. The position is saved on drop."])
            GameTooltip:Show()
        else
            UI:ShowHover()
        end
    end)
    hud:SetScript("OnLeave", function(self)
        self.hovered = nil
        updateHUDAlpha(self)
        hideMoveHint(self)
        UI:HideHoverLater()
    end)
    hud:SetScript("OnHide", function(self)
        self.hovered = nil
        hideMoveHint(self)
        stopHUDDrag(self, true)
        updateHUDAlpha(self)
        if UI.hover then UI.hover:Hide() end
    end)
    hud:SetScript("OnClick", function(self, mouseButton)
        if self.editing or self.moving then return end
        if UI.hover then UI.hover:Hide() end
        if mouseButton == "RightButton" then UI:OpenSettings() else UI:Toggle() end
    end)
    hud:RegisterEvent("UI_SCALE_CHANGED")
    hud:RegisterEvent("DISPLAY_SIZE_CHANGED")
    hud:SetScript("OnEvent", function()
        fit(UI.window);fit(UI.settingsFallback);fit(UI.personalEditor);fit(UI.playerMenu);fit(UI.profile)
        fit(ns.NetworkUI and ns.NetworkUI.window)
        fit(ns.RankUI and ns.RankUI.window)
        fit(ns.AccessUI and ns.AccessUI.window)
        fit(ns.SuiteUI and ns.SuiteUI.window)
        fit(ns.Emoji and ns.Emoji.picker)
        UI.parentScale=nil
        UI.hud.lastWidth=nil
        UI:Refresh()
    end)
end

local function sizeHUD(hud)
    -- Measure independently of the visible columns, so their previous widths
    -- cannot truncate the measurement after a rename or a theme/scale change.
    local measure = hud.measure
    local parentWidth = UIParent:GetWidth()
    local p,compact = theme(),ns.db.compactHUD
    if hud.lastWidth==parentWidth and hud.lastScale==ns.db.scale and hud.lastPalette==p and hud.lastCompact==compact
        and hud.lastLabel==hud.label:GetText() and hud.lastCount==hud.count:GetText() then return end
    hud.lastWidth,hud.lastScale,hud.lastPalette,hud.lastCompact=parentWidth,ns.db.scale,p,compact
    hud.lastLabel,hud.lastCount=hud.label:GetText(),hud.count:GetText()
    local function width()
        if measure.GetUnboundedStringWidth then return measure:GetUnboundedStringWidth() end
        return measure:GetStringWidth()
    end
    measure:SetWidth(0)
    measure:SetWordWrap(false)
    hud.label:SetShown(not compact)
    hud.wash:SetShown(p.tones~=nil)
    hud.wash:SetVertexColor(unpack(p.accent))
    hud.wash:SetSize(compact and 32 or 69,compact and 22 or 34)
    move(hud.live,"LEFT",hud,compact and 17 or 23,compact and -5 or -6)
    hud.symbol:SetShown(compact or p.tones~=nil)
    hud.rule:SetShown(not compact and p.tones~=nil)
    hud.rule:SetColorTexture(unpack(p.border))
    hud.pending:SetColorTexture(unpack(p.gold))
    -- Reserve a little extra clearance above the thicker Classic frame.
    local lift = compact and not p.tones and 1 or 0
    move(hud.pending,"BOTTOMRIGHT",hud,compact and -6 or -12,compact and 2+lift or 6)
    hud.symbol:SetVertexColor(unpack(p.accent))
    hud.symbol:SetSize(compact and 15 or 17, compact and 15 or 17)
    move(hud.symbol,"LEFT",hud,compact and 6 or 10,0)
    move(hud.count,"RIGHT",hud,compact and -6 or -12,lift)
    local countFont,countSize = compact and p.heading or p.font, compact and 13 or 14
    hud.count:SetFont(countFont,countSize,"")
    measure:SetFont(countFont,countSize,"")
    measure:SetText(hud.count:GetText())
    local countWidth = math.max(compact and 16 or 52, math.ceil(width()) + 2)
    if compact then
        hud.count:SetWidth(countWidth)
        hud:SetSize(6 + 15 + 5 + countWidth + 6, 24)
        return
    end
    measure:SetFont(p.font, 12, "")
    measure:SetText(hud.label:GetText())
    local inset=p.tones and 57 or 34
    local desired = math.max(202, math.ceil(width()) + countWidth + inset)
    local maximum = parentWidth and parentWidth > 24 and (parentWidth - 24) / (ns.db.scale or 1) or desired
    local hudWidth = math.min(desired, math.floor(maximum))
    countWidth = math.min(countWidth, math.max(1, hudWidth - 58))
    local labelWidth = math.max(1, hudWidth - countWidth - inset)
    move(hud.label,"LEFT",hud,inset-22,0)
    move(hud.rule,"RIGHT",hud,-countWidth-7,0)
    measure:SetWidth(labelWidth)
    measure:SetWordWrap(true)
    if measure.SetNonSpaceWrap then measure:SetNonSpaceWrap(true) end
    local labelHeight = math.ceil(measure:GetStringHeight()) + 2
    hud.label:SetWidth(labelWidth)
    hud.label:SetHeight(labelHeight)
    hud.count:SetWidth(countWidth)
    hud:SetSize(hudWidth, math.max(36, labelHeight + 16))
end

-- The reporting guild and a character's main can both be different clients.
local function addonStatus(item)
    if item and ns.Access and ns.Access.AddonStatus then return ns.Access:AddonStatus(item.name) end
    return false
end

function UI:PlayerTooltip(owner,item)
    if not item or not GameTooltip then return end
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT");GameTooltip:SetText(safe(item.name))
    GameTooltip:AddLine(safe(item.guild),1,.82,.36)
    local active,version=addonStatus(item)
    if active then
        local color=theme().accent
        local line=version and string.format(L["GuildLoom · Version %s"],safe(version)) or L["GuildLoom · Version unknown"]
        GameTooltip:AddLine(line,color[1],color[2],color[3])
    end
    local rank=ns.Ranks and ns.Ranks:Label(item.name)
    if rank then GameTooltip:AddLine(string.format(L["Network rank · %s"],rank),.8,.85,.9,true) end
    if item.zone and item.zone~="" then GameTooltip:AddLine(safe(item.zone),.8,.85,.9,true) end
    if item.nickname then GameTooltip:AddLine(string.format(L["Display name · %s"],safe(item.nickname)),.8,.85,.9,true) end
    if item.displayMain then GameTooltip:AddLine(string.format(L["Chosen main · %s"],safe(item.displayMain)),.8,.85,.9,true) end
    if item.affiliation then GameTooltip:AddLine(string.format(L["Network role · %s"],safe(item.affiliation)),.8,.85,.9,true) end
    if item.obsolete then GameTooltip:AddLine(L["No recent online status."],1,.65,.3) end
    GameTooltip:AddLine(ageLabel(item.age),.7,.7,.7)
    local note=ns.Model:Note(item.name);local main=ns.Model:Main(item.name)
    if note~="" then GameTooltip:AddLine(string.format(L["Private note · %s"],safe(note)),.8,.85,.9,true) end
    if main and main~=item.name then GameTooltip:AddLine(string.format(L["Local main · %s"],safe(main)),.8,.85,.9,true) end
    for _,alt in ipairs(item.alts or {}) do GameTooltip:AddLine(string.format(L["Alt · %s"],safe(alt)),.8,.85,.9,true) end
    GameTooltip:AddLine(L["Left-click to whisper · Right-click for actions"],.36,.88,.74);GameTooltip:Show()
end
function UI:InvitePlayer(name)
    local ok,reason=ns:InviteToParty(name)
    if not ok then ns:Print(reason) end
    return ok,reason
end
function UI:EditPersonal(name,kind)
    if not self.personalEditor then
        local f=surface("Frame","GuildLoomPersonalEditor",UIParent);self.personalEditor=f
        f:SetSize(420,190);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:EnableMouse(true)
        f.title=text(f,15,"TOPLEFT",15,-15,390)
        f.caption=text(f,11,"TOPLEFT",15,-42,390);f.caption:SetWordWrap(true);f.caption:SetHeight(32)
        local bg=surface("Frame",nil,f);bg:SetSize(390,28);bg:SetPoint("TOPLEFT",15,-84)
        f.edit=CreateFrame("EditBox",nil,bg);f.edit:SetPoint("TOPLEFT",8,-5);f.edit:SetPoint("BOTTOMRIGHT",-8,5)
        f.edit:SetFont(theme().font,12,"");f.edit:SetAutoFocus(false);f.edit:SetMaxLetters(256)
        f.edit:SetScript("OnEscapePressed",function() f:Hide() end)
        f.error=text(f,11,"TOPLEFT",15,-120,390)
        button(f,L["Save"],120,15,-151,function()
            local ok,err
            if f.kind=="note" then ok,err=ns.Model:SetNote(f.target,f.edit:GetText()) else ok,err=ns.Model:SetMain(f.target,f.edit:GetText()) end
            if ok then f:Hide() else f.error:SetText(safe(err));f.error:SetTextColor(1,.35,.3) end
        end)
        button(f,L["Remove"],120,145,-151,function()
            if f.kind=="note" then ns.Model:SetNote(f.target,"") else ns.Model:SetMain(f.target,"") end;f:Hide()
        end)
        button(f,L["Close"],120,275,-151,function() f:Hide() end)
        f:Hide();if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomPersonalEditor" end
    end
    local f=self.personalEditor;f.target=name;f.kind=kind
    f.title:SetText(kind=="note" and L["Private note"] or L["Link alt to main"])
    f.caption:SetText(safe(name).."\n"..(kind=="note" and L["Saved locally. Up to 256 bytes."] or L["Saved locally. Enter the main character's full name."]))
    f.edit:SetText(kind=="note" and ns.Model:Note(name) or ((ns.Model:Main(name)~=name and ns.Model:Main(name)) or ""))
    fit(f);f.error:SetText("");self:ShowPopup(f)
end
function UI:OpenPlayerMenu(name,owner)
    local target=ns:CanonicalName(name);if not target then return end
    if self:DialogOpen() then return end
    self:DismissPopups()
    if GameTooltip then GameTooltip:Hide() end
    if not self.playerMenu then
        local f=surface("Frame","GuildLoomPlayerMenu",UIParent);self.playerMenu=f
        f:SetSize(310,270);f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true);f:EnableMouse(true)
        f.title=text(f,12,"TOPLEFT",12,-12,285)
        f.title:SetWordWrap(true);f.title:SetHeight(48)
        if f.title.SetNonSpaceWrap then f.title:SetNonSpaceWrap(true) end
        f.actions={}
        local function action(caption,fn)
            local b=button(f,caption,286,12,-70-#f.actions*31,function() local captured=f.target;f:Hide();fn(captured) end)
            f.actions[#f.actions+1]=b;return b
        end
        action(L["Whisper"],whisper)
        action(L["Invite to group"],function(full) UI:InvitePlayer(full) end)
        f.favorite=action(L["Add to favorites"],function(full) local ok,err=ns.Model:SetFavorite(full,not ns.Model:IsFavorite(full));if not ok then ns:Print(err) end end)
        action(L["Private note"],function(full) UI:EditPersonal(full,"note") end)
        action(L["Link alt to main"],function(full) UI:EditPersonal(full,"main") end)
        action(L["Close"],function() end)
        f:Hide();if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomPlayerMenu" end
    end
    local f=self.playerMenu;f.target=target;f.title:SetText(safe(target))
    f.favorite.label:SetText(ns.Model:IsFavorite(target) and L["Remove from favorites"] or L["Add to favorites"])
    fit(f);f:ClearAllPoints();f:SetPoint("TOPLEFT",owner or self.hud,"BOTTOMLEFT",0,-3);self:ShowPopup(f)
end
local function openNetworkOptions()
    if ns.NetworkUI and ns.NetworkUI.Toggle then ns.NetworkUI:Toggle() else ns:Print(L["Network options are not available yet."]) end
end

local function createMain()
    local f = surface("Frame", "GuildLoomWindow", UIParent)
    UI.window = f
    f.content=CreateFrame("Frame",nil,f)
    f:SetSize(760, 582)
    fit(f)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    makeMovable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "GuildLoomWindow" end
    f.title = text(f, 20, "TOPLEFT", 20, -17, 570)
    f.caption = text(f, 11, "TOPLEFT", 20, -43, 675)
    f.close=button(f, "×", 28, 716, -14, function() f:Hide() end)
    local searchBG = surface("Frame", nil, f)
    f.searchBG=searchBG
    f.glass=icon(searchBG,"search",15,"LEFT",10,0,theme().muted)
    searchBG:SetSize(383, 29)
    searchBG:SetPoint("TOPLEFT", 20, -68)
    f.search = CreateFrame("EditBox", nil, searchBG)
    f.search:SetPoint("TOPLEFT", 9, -4)
    f.search:SetPoint("BOTTOMRIGHT", -9, 4)
    f.search:SetAutoFocus(false)
    f.search:SetFont(theme().font, 13, "")
    f.search:SetMaxLetters(80)
    f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.search:SetScript("OnTextChanged", function() UI.offset = 0;UI.allowReorder=true;UI:RefreshRows() end)
    f.searchHint = text(searchBG, 12, "LEFT", 9, 0, 355)
    f.searchHint:SetText(L["Search by player, guild or zone"])
    f.searchHint:SetTextColor(unpack(theme().muted))
    f.filter = button(f, L["All guilds"], 205, 413, -68, function()
        local guilds = ns.db.guilds
        UI.filterIndex = ((UI.filterIndex or 0) + 1) % (#guilds + 1)
        UI.offset = 0
        UI.allowReorder=true
        UI:RefreshRows()
    end)
    f.update=button(f, L["Refresh"], 112, 628, -68, function() ns.Transport:RequestRefresh() end)
    local function filterChanged() UI.offset=0;UI.allowReorder=true;UI:RefreshRows() end
    local classOrder={false,"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID","DEATHKNIGHT","MONK","DEMONHUNTER","EVOKER"}
    f.classFilter=button(f,L["All classes"],110,20,-107,function()
        UI.classIndex=((UI.classIndex or 1)%#classOrder)+1;UI.classToken=classOrder[UI.classIndex] or nil;filterChanged()
    end)
    f.zoneFilter=button(f,L["My zone"],98,136,-107,function() UI.myZone=not UI.myZone;filterChanged() end)
    f.favoriteFilter=button(f,L["Favorites"],90,240,-107,function() UI.onlyFavorites=not UI.onlyFavorites;filterChanged() end)
    f.altFilter=button(f,L["Group alts"],122,336,-107,function() UI.collapseAlts=not UI.collapseAlts;filterChanged() end)
    local levelLabel=text(f,11,"TOPLEFT",466,-114,42);levelLabel:SetText(L["Level"])
    f.levelLabel=levelLabel
    local function levelInput(x)
        local bg=surface("Frame",nil,f);bg:SetSize(42,26);bg:SetPoint("TOPLEFT",x,-107)
        local edit=CreateFrame("EditBox",nil,bg);edit.container=bg;edit:SetPoint("TOPLEFT",6,-5);edit:SetPoint("BOTTOMRIGHT",-6,5)
        edit:SetFont(theme().font,12,"");edit:SetAutoFocus(false);edit:SetMaxLetters(3)
        if edit.SetNumeric then edit:SetNumeric(true) end
        edit:SetScript("OnTextChanged",filterChanged);edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end);return edit
    end
    f.minLevel=levelInput(508);local dash=text(f,12,"TOPLEFT",554,-113,12);dash:SetText("–");f.maxLevel=levelInput(566);f.dash=dash
    f.reset=button(f,L["Reset filters"],124,616,-107,function()
        UI:ResetFilters()
    end)
    local headers = { { L["PLAYER"], 22, 234,"name" }, { "LVL", 263, 49,"level" }, { L["GUILD"], 322, 137,"guild" }, { L["ZONE"], 580, 130,"zone" } }
    f.rankHeader=text(f,12,"TOPLEFT",465,-148,110)
    f.rankHeader:SetText(L["RANK"])
    f.headers={}
    for _, h in ipairs(headers) do
        local key=h[4]
        f.headers[key]=button(f,h[1],h[3],h[2],-141,function()
            if UI.sortKey==key then UI.sortDescending=not UI.sortDescending else UI.sortKey=key;UI.sortDescending=false end
            filterChanged()
        end)
    end
    f.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, f)
        row:SetPoint("TOPLEFT", 20, -170 - (i - 1) * ROW_HEIGHT)
        row:SetSize(702, ROW_HEIGHT)
        row.highlight = row:CreateTexture(nil, "BACKGROUND")
        row.highlight:SetAllPoints()
        row.highlight:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0)
        row.name = text(row, 13, "LEFT", 4, 0, 233)
        row.addonBadge = row:CreateTexture(nil, "ARTWORK")
        row.addonBadge:SetSize(14, 14)
        row.addonBadge:SetPoint("LEFT", 221, 0)
        row.addonBadge:SetTexture(MEDIA.."GuildLoom.tga")
        row.addonBadge:Hide()
        row.level = text(row, 12, "LEFT", 243, 0, 48)
        row.guild = text(row, 12, "LEFT", 302, 0, 135)
        row.rankIcon = icon(row,"members",14,"LEFT",445,0)
        row.rank = text(row, 12, "LEFT", 463, 0, 90)
        row.zone = text(row, 12, "LEFT", 560, 0, 135)
        row:SetScript("OnEnter", function(self)
            self.highlight:SetColorTexture(1, 1, 1, 0.09)
            if theme().tones then stripe(self,i,true) end
            UI:PlayerTooltip(self,self.item)
        end)
        row:SetScript("OnLeave", function(self)
            self.highlight:SetColorTexture(1, 1, 1, not theme().tones and i % 2 == 0 and 0.035 or 0)
            stripe(self,i,false)
            if GameTooltip then GameTooltip:Hide() end
            if UI.pendingRosterRefresh then UI:RefreshRows() end
        end)
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(self,mouseButton)
            if not self.item then return end
            if mouseButton=="RightButton" then UI:OpenPlayerMenu(self.item.name,self) else whisper(self.item.name) end
        end)
        f.rows[i] = row
    end
    f.scroll = CreateFrame("Slider", nil, f, "BackdropTemplate")
    f.scroll:SetPoint("TOPLEFT", 729, -170)
    f.scroll:SetSize(10, ROWS * ROW_HEIGHT)
    f.scroll:SetOrientation("VERTICAL")
    f.scroll:SetMinMaxValues(0, 0)
    f.scroll:SetValueStep(1)
    if f.scroll.SetObeyStepOnDrag then f.scroll:SetObeyStepOnDrag(true) end
    f.scroll:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    f.scroll:GetThumbTexture():SetSize(7, 34)
    f.scroll:GetThumbTexture():SetVertexColor(unpack(theme().accent))
    f.scroll:SetScript("OnValueChanged", function(_, value)
        if UI.refreshingRows then return end
        UI.offset = math.floor(value + 0.5)
        UI.allowReorder=true
        UI:RefreshRows()
    end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        UI.offset = math.max(0, math.min(UI.maxOffset or 0, (UI.offset or 0) - delta * 3))
        UI.allowReorder=true
        UI:RefreshRows()
    end)
    f.empty = text(f, 13, "TOPLEFT", 24, -188, 680)
    f.empty:SetWordWrap(true)
    f.empty:SetText(L["No roster data yet. Connect to a GuildLoom user in each partner guild."])
    f.page = text(f, 11, "TOPLEFT", 22, -466, 690)
    f.guildSummary = text(f, 12, "TOPLEFT", 22, -489, 713)
    f.guildSummary:SetHeight(35)
    f.guildSummary:SetWordWrap(true)
    f.roster=button(f,L["Network roster"],184,9,-92,function() UI:ResetFilters() end)
    f.chat=button(f, L["Network chat"], 122, 20, -534, function()
        if ns.ChatUI then ns.ChatUI:Open("all") else ns.Transport:OpenChat("") end
    end)
    if ns.Emoji then f.emoji=ns.Emoji:Button(f,148,-534) end
    f.connect=button(f, L["Connect"], 112, 190, -534, function() ns.Transport:Connect() end)
    f.settings=button(f, L["Settings"], 122, 312, -534, function() UI:OpenSettings() end)
    f.hub=button(f, L["Network hub"], 138, 444, -534, function() if ns.SuiteUI then ns.SuiteUI:Toggle() end end)
    f.options=button(f,L["Network options"],148,592,-534,openNetworkOptions)
    f.access=button(f,L["Access"],110,594,-17,function() if ns.AccessUI then ns.AccessUI:Open() end end)
    f.profile=button(f,L["My profile"],110,476,-17,function() UI:OpenProfile() end)
    f.brand = text(f, 11, "TOPRIGHT", -20, -507, 180)
    f.brand:SetJustifyH("RIGHT")
    f.brand:SetText("GuildLoom " .. tostring(ns.VERSION or ""))
    f.brand:ClearAllPoints();f.brand:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-20,4)
    f:SetScript("OnShow", function() UI.allowReorder=true;UI:Refresh() end)
    f:SetScript("OnHide", function() UI:DismissPopups() end)
    f:Hide()
end

local function layoutRoster(f)
    local p=theme()
    local wide=p.tones~=nil
    f.glass:SetVertexColor(unpack(p.muted))
    local body=f.content
    shell(f,body,760,wide and 636 or 582,"roster",L["Network roster"])
    local function at(o,x,y) move(o,"TOPLEFT",body,x,-y) end
    local function action(b,index,name,x,y,width)
        if not b then return end
        if wide then rail(b,f,index,name,index==1)
        else b:SetSize(width,26);at(b,x,y);skin(b,"button") end
    end
    f.roster:SetShown(wide)
    if wide then rail(f.roster,f,1,"roster",true) end
    action(f.hub,2,"community",444,534,138)
    action(f.options,3,"privacy",592,534,148)
    action(f.access,4,"access",594,17,110)
    action(f.profile,5,"profile",476,17,110)
    action(f.settings,6,"settings",312,534,122)
    action(f.connect,11,"connect",190,534,112)
    f.brand:SetShown(not wide)
    if wide then
        move(f.chat,"TOPLEFT",f,15,-553);f.chat:SetSize(134,31)
        if f.emoji then move(f.emoji,"TOPLEFT",f,154,-553);f.emoji:SetHeight(31) end
    else
        at(f.chat,20,534);f.chat:SetSize(122,26)
        if f.emoji then at(f.emoji,148,534);f.emoji:SetHeight(26) end
    end
    f.chat.label:SetWidth(f.chat:GetWidth()-10)
    skin(f.chat,wide and "primary" or "button")
    at(f.close,716,14);skin(f.close,"close")
    at(f.title,20,wide and 12 or 17)
    f.title:SetFont(p.heading,wide and 22 or (f.profile and 16 or 20),"")
    f.title:SetWidth(wide and 668 or (f.profile and 446 or 570))
    at(f.caption,20,wide and 41 or 43)
    local top=wide and 86 or 68
    at(f.searchBG,20,top)
    f.glass:SetShown(wide)
    f.search:ClearAllPoints()
    f.search:SetPoint("TOPLEFT",wide and 33 or 9,-4);f.search:SetPoint("BOTTOMRIGHT",-9,4)
    move(f.searchHint,"LEFT",f.searchBG,wide and 33 or 9,0)
    f.searchHint:SetWidth(wide and 341 or 355)
    for _,field in ipairs({f.search,f.minLevel,f.maxLevel}) do
        field.container=field.container or f.searchBG
        skin(field.container,"input")
        field:SetScript("OnEditFocusGained",function(e) skin(e.container,"input",true) end)
        field:SetScript("OnEditFocusLost",function(e) skin(e.container,"input",false) end)
    end
    at(f.filter,413,top);at(f.update,628,top)
    f.filter:SetHeight(wide and 29 or 26);f.update:SetHeight(wide and 29 or 26)
    local y=top+39
    at(f.classFilter,20,y);at(f.zoneFilter,136,y)
    at(f.favoriteFilter,240,y);at(f.altFilter,336,y)
    at(f.levelLabel,466,y+7);at(f.minLevel.container,508,y)
    at(f.dash,554,y+6);at(f.maxLevel.container,566,y)
    at(f.reset,616,y)
    skin(f.reset,wide and "quiet" or "button")
    at(f.rankHeader,465,wide and 168 or 148)
    f.rankHeader:SetTextColor(unpack(wide and p.muted or p.gold))
    for key,x in pairs({name=22,level=263,guild=322,zone=580}) do
        local b=f.headers[key];at(b,x,wide and 161 or 141)
        move(b.label,wide and "LEFT" or "CENTER",b,wide and 2 or 0,0)
        b.label:SetJustifyH(wide and "LEFT" or "CENTER")
        skin(b,wide and "column" or "button",key==(UI.sortKey or "name"))
    end
    local start,height=wide and 190 or 170,wide and 30 or ROW_HEIGHT
    for i,row in ipairs(f.rows) do
        at(row,20,start+(i-1)*height)
        row:SetHeight(height)
        row.highlight:SetColorTexture(1,1,1,not wide and i%2==0 and .035 or 0)
        stripe(row,i,false)
        row.name:SetFont(p.heading,13,"")
        row.level:SetTextColor(unpack(wide and p.gold or p.text))
        row.guild:SetTextColor(unpack(wide and p.muted or p.text))
    end
    at(f.scroll,729,start);f.scroll:SetHeight(ROWS*height)
    at(f.empty,24,start+18)
    at(f.page,22,wide and 562 or 466)
    at(f.guildSummary,22,wide and 587 or 489)
end

function UI:ResetFilters()
    local f=self.window
    self.filterIndex,self.classIndex,self.classToken=0,1,nil
    self.myZone,self.onlyFavorites,self.collapseAlts=false,false,false
    self.resettingFilters=true
    f.minLevel:SetText("");f.maxLevel:SetText("");f.search:SetText("")
    self.resettingFilters=nil
    self.offset,self.allowReorder=0,true
    self:RefreshRows()
end

function UI:RefreshRows()
    if self.resettingFilters or not self.window or not self.window:IsShown() or not ns.db then return end
    local f = self.window
    if not self.allowReorder then
        for _,row in ipairs(f.rows) do if row:IsShown() and row:IsMouseOver() then self.pendingRosterRefresh=true;return end end
    end
    self.allowReorder=nil;self.pendingRosterRefresh=nil
    local index = self.filterIndex or 0
    if index > #ns.db.guilds then index = 0 self.filterIndex = 0 end
    local guild = index > 0 and ns.db.guilds[index] or nil
    local search = f.search:GetText() or ""
    f.searchHint:SetShown(search == "")
    f.filter.label:SetText(guild and safe(guild) or L["All guilds"])
    local minText,maxText=f.minLevel:GetText() or "",f.maxLevel:GetText() or ""
    local minLevel,maxLevel=tonumber(minText),tonumber(maxText)
    local invalid=(minText~="" and (not minLevel or minLevel<1 or minLevel>255 or minLevel~=math.floor(minLevel)))
        or (maxText~="" and (not maxLevel or maxLevel<1 or maxLevel>255 or maxLevel~=math.floor(maxLevel))) or (minLevel and maxLevel and minLevel>maxLevel)
    local rows=invalid and {} or ns.Model:RosterRows({search=search,guild=guild,class=self.classToken,
        minLevel=minLevel,maxLevel=maxLevel,myZone=self.myZone,favorites=self.onlyFavorites,collapseAlts=self.collapseAlts,
        sort=self.sortKey or "name",descending=self.sortDescending},now())
    f.classFilter.label:SetText(self.classToken and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[self.classToken]) or self.classToken) or L["All classes"])
    f.zoneFilter.label:SetText(L["My zone"]);f.zoneFilter.label:SetTextColor(unpack(self.myZone and theme().accent or theme().text))
    f.favoriteFilter.label:SetText(L["Favorites"]);f.favoriteFilter.label:SetTextColor(unpack(self.onlyFavorites and theme().accent or theme().text))
    f.altFilter.label:SetText(L["Group alts"]);f.altFilter.label:SetTextColor(unpack(self.collapseAlts and theme().accent or theme().text))
    for key,header in pairs(f.headers) do
        local title=({name=L["PLAYER"],level="LVL",guild=L["GUILD"],zone=L["ZONE"]})[key]
        local sorted=(self.sortKey or "name")==key
        header.label:SetText(title..(sorted and (self.sortDescending and " ↓" or " ↑") or ""))
        if theme().tones then skin(header,"column",sorted) end
    end
    if theme().tones then
        skin(f.filter,"button",guild~=nil)
        skin(f.classFilter,"button",self.classToken~=nil)
        skin(f.zoneFilter,"button",self.myZone)
        skin(f.favoriteFilter,"button",self.onlyFavorites)
        skin(f.altFilter,"button",self.collapseAlts)
    end
    self.maxOffset = math.max(0, #rows - ROWS)
    self.offset = math.max(0, math.min(self.offset or 0, self.maxOffset))
    self.refreshingRows = true
    f.scroll:SetMinMaxValues(0, self.maxOffset)
    f.scroll:SetValue(self.offset)
    f.scroll:SetShown(self.maxOffset > 0)
    self.refreshingRows = nil
    for i, row in ipairs(f.rows) do
        local item = rows[i + self.offset]
        row.item = item
        row:SetShown(item ~= nil)
        local active = addonStatus(item)
        row.addonBadge:SetShown(active)
        row.name:SetWidth(active and 213 or 233)
        if item then
            local suffix = item.status == "AFK" and " [AFK]" or item.status == "DND" and " [DND]" or ""
            row.name:SetText((item.favorite and "* " or "")..rosterName(item)
                ..suffix..(item.alts and #item.alts>0 and (" (+"..#item.alts..")") or ""))
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[item.class]
            row.name:SetTextColor(color and color.r or theme().text[1], color and color.g or theme().text[2], color and color.b or theme().text[3])
            row.level:SetText(tostring(item.level or "?"))
            row.guild:SetText(safe(item.affiliation or item.guild))
            local rank=ns.Ranks and ns.Ranks:For(item.name)
            row.rank:SetText(rank and safe(rank.name) or "")
            row.rankIcon:SetShown(not not rank)
            if rank then
                -- Cache just the visual appearance on the twelve recycled
                -- rows. Membership is still looked up on every refresh.
                if row.rankHex~=rank.color or row.rankSymbol~=rank.icon then
                    local rgb=tonumber(rank.color,16)
                    row.rankHex,row.rankSymbol=rank.color,rank.icon
                    row.rankTint={math.floor(rgb/65536)/255,math.floor(rgb/256)%256/255,rgb%256/255}
                    glyph(row.rankIcon,rank.icon,row.rankTint)
                end
                row.rank:SetTextColor(unpack(row.rankTint))
            end
            row.zone:SetText(safe(item.zone ~= "" and item.zone or L["Unknown"]))
            row.zone:SetTextColor(unpack(item.sameZone and theme().accent or theme().text))
        end
    end
    f.empty:SetShown(#rows == 0)
    local filtered=search~="" or guild or self.classToken or minLevel or maxLevel or self.myZone or self.onlyFavorites
    f.empty:SetText(invalid and L["Check the level range. Use 1–255 and keep the minimum at or below the maximum."]
        or filtered and L["No players match. Check your filters and network connection."]
        or not ns.db.shareRoster and L["Data sharing is off. Enable it in Settings to see other guilds in the roster."]
        or L["No roster data yet. Connect to a GuildLoom user in each partner guild."])
    f.page:SetText(#rows == 0 and L["0 players"] or string.format(L["%d–%d of %d players · Use the mouse wheel to scroll · Click to whisper"], self.offset + 1, math.min(#rows, self.offset + ROWS), #rows))
    f.page:SetTextColor(unpack(theme().muted))
end

local function copyConfig(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = copyConfig(item) end
    return copy
end

local function lines(value)
    local result = {}
    for line in (value or ""):gmatch("[^\r\n,;]+") do
        local item = line:match("^%s*(.-)%s*$")
        if item ~= "" then result[#result + 1] = item end
    end
    return result
end

local function input(parent, title, x, y, width, height, multiline)
    local label = text(parent, 12, "TOPLEFT", x, y, width)
    label:SetText(title)
    local frame = surface("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", x, y - 20)
    frame:SetSize(width, height)
    local clip
    if multiline then
        clip = CreateFrame("ScrollFrame", nil, frame)
        clip:SetPoint("TOPLEFT", 7, -5)
        clip:SetPoint("BOTTOMRIGHT", -7, 5)
        clip:EnableMouseWheel(true)
        clip:SetScript("OnMouseWheel", function(self, delta)
            self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 24)))
        end)
    end
    local edit = CreateFrame("EditBox", nil, clip or frame)
    edit.container,edit.caption=frame,label
    if multiline then
        edit:SetWidth(width - 18)
        edit:SetHeight(height - 10)
        clip:SetScrollChild(edit)
        local measure = frame:CreateFontString(nil, "BACKGROUND")
        measure:SetFont(theme().font, 13, "")
        measure:SetWidth(width - 18)
        measure:SetWordWrap(true)
        measure:Hide()
        edit:SetScript("OnTextChanged", function(self)
            measure:SetFont(theme().font, 13, "")
            measure:SetText(self:GetText() or "")
            self:SetHeight(math.max(height - 10, measure:GetStringHeight() + 8))
        end)
        edit:SetScript("OnCursorChanged", function(self, _, cursorY, _, cursorHeight)
            local position = -cursorY
            local offset = clip:GetVerticalScroll()
            local visible = clip:GetHeight()
            if position < offset then clip:SetVerticalScroll(position)
            elseif position + cursorHeight > offset + visible then clip:SetVerticalScroll(position + cursorHeight - visible) end
        end)
    else
        edit:SetPoint("TOPLEFT", 8, -6)
        edit:SetPoint("BOTTOMRIGHT", -8, 6)
    end
    edit:SetAutoFocus(false)
    edit:SetFont(theme().font, 13, "")
    edit:SetMultiLine(multiline or false)
    edit:SetMaxLetters(multiline and 2500 or 120)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    if not multiline then edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end) end
    return edit
end

UI.Widgets.input=input

local function previewLine(channel,sender,level,rgb)
    local color="|cff"..rgb
    return channel..color.."["..sender..color.."]|r"..color..": |r"..level..color..L["Hi!"].."|r"
end

-- Shared profiles are separate from personal notes about other players.
-- Only the access layer supplies eligible characters for the picker.
local function createProfile()
    local f=surface("Frame","GuildLoomProfileWindow",UIParent)
    f:Hide()
    f:SetSize(500,510)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    makeMovable(f)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="GuildLoomProfileWindow" end
    local function caption(label,size,y)
        local c=text(f,size,"TOPLEFT",22,-y,456)
        c:SetText(label)
        return c
    end
    local title=caption(L["My profile"],21,16)
    title:SetWidth(290)
    local subtitle=caption(L["One profile for all your characters in this network."],12,41)
    f.rank=caption("",12,58)
    button(f,L["Access"],110,332,-16,function() ns.AccessUI:Open() end)
    button(f,"×",26,452,-16,function() f:Hide() end)
    local edit=input(f,L["Display name (optional, up to 20 characters)"],22,-78,456,30)
    edit:SetMaxLetters(20)
    f.nickname=edit
    local main=caption(L["Main character"],14,148)
    main:SetWidth(255)
    local page=text(f,12,"TOPLEFT",352,-150,82)
    page:SetJustifyH("CENTER")
    local hint=caption(L["Log in with a character in this network to add it to the list."],12,304)
    hint:SetWordWrap(true);hint:SetHeight(31)
    local sample=caption(L["Chat preview"],12,343)
    f.preview=caption("",14,363)
    f.preview:SetWordWrap(true);f.preview:SetHeight(36)
    f.message=caption("",12,404)
    f.message:SetWordWrap(true);f.message:SetHeight(36)
    local function preview()
        if not f.network then return end
        local a=ns.Access
        local nickname=a:Nickname(edit:GetText())
        local chat=ns.ChatStyle
        local currentLevel,class=ns.Model:ChatLevel(a.name)
        local player=safe(ns.Model:DisplayName(a.name))
        local name=chat:SenderLabel(a.name,nickname,f.selected,player,ns.db.displayNameOnly,class)
        local color=chat:Color("all")
        local label=ns.db.compactChat and "|cff"..color.."["..safe(chat:Label("all")).."]|r " or ""
        f.preview:SetText(previewLine(label..chat:RankTag(a.name),name,chat:LevelText(currentLevel),color))
        local shared=false
        if a:Can("roster") then
            for _,guild in ipairs(ns.db.guilds) do
                if ns:Allows(guild,"roster","send") then shared=true;break end
            end
        end
        f.message:SetText(shared and L["Roster sharing includes your display name and chosen main. Your access and permissions stay the same."]
            or L["Only you can see your profile while roster sharing is unavailable."])
        f.message:SetTextColor(unpack(theme().muted))
    end
    function f:RefreshRank()
        local label=ns.Ranks and ns.Ranks:Label(ns.Access.name)
        if self.rankLabel==label then return end
        self.rankLabel=label
        self.rank:SetText(label and string.format(L["Network rank · %s"],label) or "")
        preview()
    end
    local perPage=3
    f.choices={}
    local function renderChoices()
        local pages=math.max(1,math.ceil(#f.characters/perPage))
        f.previous:SetShown(pages>1);f.next:SetShown(pages>1);page:SetShown(pages>1)
        page:SetText(f.page.." / "..pages)
        for i,b in ipairs(f.choices) do
            local character
            if i>1 then character=f.characters[(f.page-1)*perPage+i-1] end
            b.character=character
            b:SetShown(i==1 or character~=nil)
            if b:IsShown() then
                local name=character and safe(ns.Model:DisplayName(character)) or L["No main selected"]
                if character==ns.Access.name then name=name.."  ·  "..L["Current character"] end
                b.label:SetText(name)
                local selected=character==f.selected
                skin(b,"tab",selected)
                b.check:SetVertexColor(unpack(theme().accent))
                b.check:SetShown(selected)
            end
        end
        preview()
    end
    local function turn(delta)
        local pages=math.max(1,math.ceil(#f.characters/perPage))
        f.page=(f.page-1+delta)%pages+1
        renderChoices()
    end
    f.previous=button(f,"<",32,308,-143,function() turn(-1) end)
    f.next=button(f,">",32,446,-143,function() turn(1) end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,d) turn(d>0 and -1 or 1) end)
    for i=1,perPage+1 do
        local b=button(f,"",456,22,-176-(i-1)*30,function(self)
            f.selected=self.character
            renderChoices()
        end)
        move(b.label,"LEFT",b,12,0);b.label:SetWidth(405);b.label:SetJustifyH("LEFT")
        b.check=icon(b,"check",16,"RIGHT",-10,0)
        f.choices[i]=b
    end
    f.chess=caption("",13,440)
    function f:RefreshChess()
        local visible=ns.ChessMatch and (not ns.Plugins or not ns.Plugins.IsEnabled or ns.Plugins:IsEnabled("games"))
        self.chess:SetShown(not not visible)
        if not visible then self.chess:SetText("");return end
        local p=ns.ChessMatch:Profile()
        self.chess:SetText(string.format(L["Chess · %d Elo · %d wins · %d losses · %d draws"],p.elo,p.wins,p.losses,p.draws))
    end
    f.reset=button(f,L["Reset"],118,22,-466,function()
        f.selected,f.page=nil,1
        edit:SetText("");renderChoices()
    end)
    if ns.Plugins then
        f.loot=button(f,L["Loot"],76,148,-466,function()
            if ns.LootCouncil and ns.LootCouncil.enabled then ns.LootUI:Open("history",ns.Access.name) end
        end)
    end
    f.cancel=button(f,L["Cancel"],118,232,-466,function() UI:Back(f) end)
    local function saveProfile()
        if f.network~=ns.db.network or not ns.Access:Active() then f:Hide();return end
        local ok,err=ns.Access:SetProfile(edit:GetText(),f.selected)
        if ok then UI:Back(f);return end
        f.message:SetText(safe(err));f.message:SetTextColor(1,.4,.32)
    end
    f.save=button(f,L["Save"],120,358,-466,saveProfile)
    edit:SetScript("OnEnterPressed",saveProfile)
    edit:SetScript("OnTextChanged",preview)
    edit:SetScript("OnEditFocusGained",function() skin(edit.container,"input",true) end)
    edit:SetScript("OnEditFocusLost",function() skin(edit.container,"input") end)
    f:SetScript("OnHide",function()
        UI:DismissPopups()
        f.network,f.characters,f.selected=nil,nil,nil
        f.rankLabel=nil;f.rank:SetText("")
        edit:ClearFocus();edit:SetText("")
        f.preview:SetText("")
    end)
    function f:Restyle()
        local p=theme()
        title:SetFont(p.heading,21,"")
        for _,c in ipairs({subtitle,hint,page}) do c:SetTextColor(unpack(p.muted)) end
        self:RefreshChess()
        if self.loot then self.loot:SetShown(ns.LootCouncil and ns.LootCouncil.enabled or false) end
        for _,c in ipairs({main,sample,edit.caption,f.chess}) do c:SetTextColor(unpack(p.accent)) end
        edit:SetFont(p.font,13,"")
        skin(edit.container,"input");skin(f.save,"primary")
        renderChoices()
    end
    function f:RefreshCharacters()
        f.characters,f.page=ns.Access:ProfileCharacters(),1
        local selected=f.selected
        f.selected=nil
        for i,name in ipairs(f.characters) do
            if name==selected then f.selected,f.page=name,math.ceil(i/perPage);break end
        end
        local space=30*math.max(0,perPage-#f.characters)
        f:SetHeight(510-space)
        move(f.chess,"TOPLEFT",f,22,-440+space)
        move(hint,"TOPLEFT",f,22,-304+space)
        move(sample,"TOPLEFT",f,22,-343+space)
        move(f.preview,"TOPLEFT",f,22,-363+space)
        move(f.message,"TOPLEFT",f,22,-404+space)
        move(f.reset,"TOPLEFT",f,22,-466+space)
        if f.loot then move(f.loot,"TOPLEFT",f,148,-466+space) end
        move(f.cancel,"TOPLEFT",f,232,-466+space)
        move(f.save,"TOPLEFT",f,358,-466+space)
        fit(f);f:Restyle()
    end
    f:SetScript("OnShow",function()
        local saved,selected=ns.Access:Profile()
        f.network,f.selected=ns.db.network,selected
        f:RefreshRank()
        edit:SetText(saved or "")
        f:RefreshCharacters()
    end)
    return f
end

function UI:OpenProfile()
    if not ns.Access:Active() then
        if ns.AccessUI then ns.AccessUI:Open() end
        return
    end
    if not self.profile then self.profile=createProfile() end
    self:Present(self.profile)
end

local function checkbox(parent, title, x, y)
    local check = surface("CheckButton", nil, parent)
    check:SetSize(20, 20)
    if check.SetHitRectInsets then check:SetHitRectInsets(0,-270,-3,-3) end
    check:SetPoint("TOPLEFT", x, y)
    check:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check.label = text(check, 12, "LEFT", 28, 0, 270)
    check.label:SetText(title)
    check.track=icon(check,"track",30,"LEFT",0,0)
    check.thumb=icon(check,"thumb",14,"LEFT",2,0)
    function check:Restyle()
        local enabled=self:GetChecked()
        local tones=theme().tones
        local wide=tones~=nil
        self.track:SetShown(wide);self.thumb:SetShown(wide)
        if wide then
            self.track:SetVertexColor(unpack(enabled and tones.edge or tones.dim))
            move(self.thumb,"LEFT",self,enabled and 14 or 2,0)
            self:SetBackdropColor(0,0,0,0);self:SetBackdropBorderColor(0,0,0,0)
        end
        if self.GetCheckedTexture then
            local mark=self:GetCheckedTexture()
            if mark and mark.SetAlpha then mark:SetAlpha(wide and 0 or 1) end
        end
        move(self.label,"LEFT",self,wide and 38 or 28,0)
        self.label:SetWidth(wide and 260 or 270)
    end
    check:SetScript("OnClick",check.Restyle)
    return check
end

local function createSettings()
    local panel = CreateFrame("Frame", "GuildLoomSettingsPanel", UIParent)
    panel.name = "GuildLoom"
    panel:SetSize(700, 690)
    panel:Hide()
    UI.settings = panel
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -28, 0)
    local c = CreateFrame("Frame", nil, scroll)
    c:SetSize(640, 756)
    scroll:SetScrollChild(c)
    local title = text(c, 22, "TOPLEFT", 18, -16, 590)
    title:SetText("GuildLoom")
    local intro = text(c, 12, "TOPLEFT", 18, -48, 590)
    intro:SetWordWrap(true)
    intro:SetText(L["Your invitation sets up guilds and channels. The network name and appearance apply only to you. Manage membership and keys under Access."])
    intro:SetHeight(36)
    panel.fields = {}
    local fields = panel.fields
    fields.label = input(c, L["Network name"], 18, -96, 290, 28)
    fields.label:SetMaxLetters(48)
    fields.chatLabel = input(c, L["Chat label (up to 16 characters)"], 18, -158, 290, 28)
    fields.chatLabel:SetMaxLetters(16)
    local chatHint = text(c, 11, "TOPLEFT", 18, -209, 290)
    panel.chatHint=chatHint
    chatHint:SetWordWrap(true)
    chatHint:SetHeight(26)
    fields.contacts = input(c, L["Contacts – one full name per line"], 326, -238, 290, 62, true)
    panel.profile=button(c,L["My profile"],140,326,-116,function() UI:OpenProfile() end)
    local accessEntry=button(c,L["Manage access"],142,474,-116,function() if ns.AccessUI then ns.AccessUI:Open() end end)
    local previewTitle=text(c,12,"TOPLEFT",326,-158,290)
    previewTitle:SetText(L["Chat preview"])
    fields.displayNameOnly=checkbox(c,L["Show only display names in chat"],18,-237)
    fields.displayNameOnly:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(L["Show only display names in chat"])
        GameTooltip:AddLine(L["Saves immediately for new messages on your screen. Display names use the current character's class color. Their level and whisper link stay the same."],.8,.85,.9,true)
        GameTooltip:Show()
    end)
    fields.displayNameOnly:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    fields.showChatRanks=checkbox(c,L["Show network ranks in chat"],18,-263)
    local contactsHint=text(c,11,"TOPLEFT",18,-286,290)
    contactsHint:SetWordWrap(true);contactsHint:SetHeight(43)
    contactsHint:SetText(L["Missing a guild? Save an online contact from that guild, then use Connect while you are both online."])
    panel.chatPreview=text(c,12,"TOPLEFT",326,-178,290)
    panel.chatPreview:SetHeight(52)
    panel.chatPreview:SetWordWrap(true)
    local function previewChat()
        local compact=fields.compactChat:GetChecked()
        local chat=ns.ChatStyle
        local custom=ns:ChatLabel(fields.chatLabel:GetText())
        local p=theme()
        chatHint:SetText(custom and L["Saves as you type. Clear for an automatic label."]
            or L["Invalid label. The last valid label is still in use."])
        chatHint:SetTextColor(unpack(custom and (p.tones and p.muted or p.text) or {1,.35,.3}))
        local label=chat and chat:Label("all",custom,fields.label:GetText()) or "GuildLoom"
        local color=chat and chat:Color("all",panel.pendingStyle) or "40ff40"
        local prefix=chat and chat:ShortPreview() and "" or "1. "
        local channel=compact and ("|cff"..color.."["..prefix..safe(label).."]|r ") or (L["Using WoW channel names"].."\n")
        local sender,level="|cff3FC7EBMira|r",""
        if chat then
            channel=channel..chat:RankTag(ns.Access.name)
            sender=chat:SenderLabel("Mira","Hansi",nil,sender,fields.displayNameOnly:GetChecked(),"MAGE")
            level=chat:LevelText(19)
        end
        panel.chatPreview:SetText(previewLine(channel,sender,level,color))
    end
    local hint = text(c, 11, "TOPLEFT", 18, -330, 598)
    hint:SetWordWrap(true)
    hint:SetText(L["Keep access keys private. Never include them in WoW chat, public profiles, screenshots or bug reports."])
    hint:SetHeight(36)
    local themeLabel=text(c,12,"TOPLEFT",18,-367,402)
    themeLabel:SetText(L["Theme"])
    panel.themes=UI.Widgets.themePicker(c,18,-387,393,function(style,id)
        panel.pendingStyle=style
        if style=="modern" then panel.pendingTheme=id end
        panel.themes:Refresh(style,panel.pendingTheme)
        previewChat()
    end)
    fields.scale = input(c, L["HUD scale (0.60–2.00)"], 422, -367, 194, 28)
    fields.hud = checkbox(c, L["Show HUD"], 18, -420)
    fields.hudDock = checkbox(c, L["Dock HUD by the minimap"], 326, -420)
    fields.compactHUD = checkbox(c, L["Compact HUD"], 18, -446)
    fields.locked = checkbox(c, L["Only move HUD in Edit Mode"], 326, -446)
    fields.fadeHUD = checkbox(c, L["Dim HUD until hovered"], 18, -472)
    fields.shareRoster = checkbox(c, L["Enable network data sharing"], 326, -472)
    fields.chatEmoji = checkbox(c, L["Show emoji in GuildLoom chat"], 18, -498)
    fields.compactChat = checkbox(c, L["Short channel names"], 326, -498)
    fields.compactChat:SetScript("OnClick",function(self) self:Restyle();previewChat() end)
    fields.showChatRanks:SetScript("OnClick",function(self)
        ns.db.showChatRanks=not not self:GetChecked()
        self:Restyle()
        previewChat()
    end)
    fields.displayNameOnly:SetScript("OnClick",function(self)
        -- Chat reads this account-wide preference on each new line. Leave
        -- the rest of the form as a draft until the user chooses Save.
        ns.db.displayNameOnly=not not self:GetChecked()
        self:Restyle()
        previewChat()
    end)
    fields.chatLabel:SetScript("OnTextChanged",function(self,userInput)
        -- Loading a panel also fires OnTextChanged. Only user edits may
        -- change the current network's label, including an explicit clear.
        if userInput and panel.labelNetwork==ns.db.network then ns.Access:SetChatLabel(self:GetText()) end
        previewChat()
    end)
    fields.label:SetScript("OnTextChanged",previewChat)
    fields.officerSound = checkbox(c, L["Play “Achtung!” on officer login"], 18, -524)
    fields.officerPreview = button(c, L["Preview sound"], 144, 326, -521, function()
        local ok, message
        if ns.OfficerAlerts and ns.OfficerAlerts.Preview then
            ok, message = ns.OfficerAlerts:Preview()
        end
        panel.error:SetText(ok and L["Playing “Achtung!”"] or message
            or L["Sound unavailable. Check your sound effects and addon installation."])
        panel.error:SetTextColor(unpack(ok and theme().accent or { 1, 0.35, 0.3 }))
    end)
    fields.officerSound:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Network ranks can override the default officer alert. Turn this off to mute all login sounds. Preview still works."],1,1,1,true)
        GameTooltip:Show()
    end)
    fields.officerSound:SetScript("OnLeave",function() GameTooltip:Hide() end)
    fields.loginAnimations = checkbox(c, L["Animate logins on the HUD"], 18, -552)
    fields.animationPreview = button(c, L["Preview animation"], 144, 326, -549, function()
        local shown = ns.HUDArrival and ns.HUDArrival:Preview()
        panel.error:SetText(shown and "" or L["Show the HUD and exit Edit Mode to preview the animation."])
        panel.error:SetTextColor(unpack(theme().gold))
    end)
    local explanation = text(c, 11, "TOPLEFT", 18, -580, 598)
    explanation:SetWordWrap(true)
    explanation:SetText(L["Turning off data sharing pauses roster and hub updates. Network chat still works. Other members can still report your guild roster. Choose guilds and categories in Network options."])
    explanation:SetHeight(42)
    panel.error = text(c, 12, "TOPLEFT", 18, -625, 598)
    panel.error:SetWordWrap(true)
    panel.error:SetHeight(34)
    local save=button(c, L["Save"], 194, 18, -663, function()
        local candidate = copyConfig(ns.db)
        candidate.label = fields.label:GetText()
        candidate.contacts = lines(fields.contacts:GetText())
        candidate.style = panel.pendingStyle
        candidate.theme = panel.pendingTheme
        local scaleText = (fields.scale:GetText() or ""):gsub(",", ".")
        candidate.scale = tonumber(scaleText)
        candidate.hud = fields.hud:GetChecked() and true or false
        candidate.compactHUD = fields.compactHUD:GetChecked() and true or false
        candidate.fadeHUD = fields.fadeHUD:GetChecked() and true or false
        candidate.locked = fields.locked:GetChecked() and true or false
        candidate.shareRoster = fields.shareRoster:GetChecked() and true or false
        candidate.chatEmoji = fields.chatEmoji:GetChecked() and true or false
        candidate.compactChat = fields.compactChat:GetChecked() and true or false
        candidate.chatLabel = fields.chatLabel:GetText()
        candidate.officerSound = fields.officerSound:GetChecked() and true or false
        candidate.loginAnimations = fields.loginAnimations:GetChecked() and true or false
        candidate.hudAnchor = fields.hudDock:GetChecked() and "minimap" or "free"
        local applied, connectionChanged = ns:ApplyConfig(candidate)
        if not applied then
            panel.error:SetText(safe(connectionChanged or L["Could not save settings."]))
            panel.error:SetTextColor(1, 0.35, 0.3)
            return
        end
        panel.error:SetText(connectionChanged and L["Saved. Updating the network connection."]
            or L["Saved. Local display updated."])
        panel.error:SetTextColor(unpack(theme().accent))
    end)
    panel.save=save
    button(c, L["Reset HUD"], 166, 224, -663, function()
        ns.db.position = ns.Copy(ns.DEFAULTS.position)
        ns.db.hudAnchor,ns.db.scale,ns.db.hud = "minimap",1,true
        fields.hudDock:SetChecked(true);fields.scale:SetText("1.00");fields.hud:SetChecked(true)
        fields.hudDock:Restyle();fields.hud:Restyle()
        UI:Refresh()
        panel.error:SetText(L["HUD position reset."])
        panel.error:SetTextColor(unpack(theme().accent))
    end)
    button(c, L["Network roster"], 166, 402, -663, function() UI:Toggle() end)
    button(c,L["Network options"],194,18,-701,openNetworkOptions)
    if ns.NetworkUI then
        panel.diagnose=button(c,L["Chat & status"],190,426,-701,function()
            ns.NetworkUI:Open("diagnose")
        end)
    end
    if ns.Welcome then
        button(c,L["Welcome guide"],194,222,-701,function()
            ns.Welcome:Open()
        end)
    end
    local logo=c:CreateTexture(nil,"ARTWORK")
    logo:SetSize(28,28);logo:SetPoint("TOPLEFT",18,-12)
    if logo.SetTexture then logo:SetTexture(MEDIA.."GuildLoom.tga") end
    local dividers={}
    for _,y in ipairs({89,363,622}) do
        dividers[#dividers+1]=bar(c,"TOPLEFT",18,-y,598,1,theme().border)
    end
    function panel:Restyle()
        local p=theme()
        local wide=p.tones~=nil
        logo:SetShown(wide)
        for _,rule in ipairs(dividers) do rule:SetShown(wide);rule:SetColorTexture(unpack(p.border)) end
        themeLabel:SetTextColor(unpack(wide and p.accent or p.text))
        panel.themes:Refresh(panel.pendingStyle or ns.db.style,panel.pendingTheme or ns.db.theme)
        move(title,"TOPLEFT",c,wide and 54 or 18,-16)
        title:SetText(wide and "GuildLoom  /  "..L["Settings"] or "GuildLoom")
        title:SetFont(p.heading,wide and 19 or 22,"")
        for _,label in ipairs({intro,hint,explanation}) do
            label:SetTextColor(unpack(wide and p.muted or p.text))
        end
        previewTitle:SetTextColor(unpack(wide and p.accent or p.text))
        previewChat()
        for _,field in pairs(fields) do
            if field.Restyle then field:Restyle() end
            if field.container then
                skin(field.container,"input")
                field.caption:SetTextColor(unpack(wide and p.accent or p.text))
            end
        end
        skin(save,"primary")
        skin(accessEntry,"tab",wide)
    end
    function panel:LoadSettings()
        if not ns.db then return end
        fields.label:SetText(ns.db.label)
        fields.contacts:SetText(table.concat(ns.db.contacts or {}, "\n"))
        fields.scale:SetText(string.format("%.2f", ns.db.scale))
        fields.hud:SetChecked(ns.db.hud)
        fields.compactHUD:SetChecked(ns.db.compactHUD)
        fields.fadeHUD:SetChecked(ns.db.fadeHUD)
        fields.locked:SetChecked(ns.db.locked)
        fields.shareRoster:SetChecked(ns.db.shareRoster)
        fields.chatEmoji:SetChecked(ns.db.chatEmoji)
        fields.compactChat:SetChecked(ns.db.compactChat ~= false)
        fields.displayNameOnly:SetChecked(ns.db.displayNameOnly==true)
        fields.showChatRanks:SetChecked(ns.db.showChatRanks==true)
        panel.labelNetwork=ns.db.network
        fields.chatLabel:SetText(ns.db.chatLabel or "")
        fields.officerSound:SetChecked(ns.db.officerSound ~= false)
        fields.loginAnimations:SetChecked(ns.db.loginAnimations ~= false)
        fields.hudDock:SetChecked(ns.db.hudAnchor=="minimap")
        panel.pendingStyle,panel.pendingTheme=ns.db.style,ns.db.theme
        panel.error:SetText("")
        panel:Restyle()
    end
    panel:SetScript("OnShow",function()
        if UI.category and SettingsPanel then UI:Present(panel) end
        if panel.resume then panel.resume=nil;panel:Restyle() else panel:LoadSettings() end
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory and Settings.OpenToCategory then
        UI:AddBackButton(panel,526,c)
        panel:SetScript("OnHide",function()
            if UI.currentView==panel then UI.currentView=nil;UI:DismissPopups() end
        end)
        local category = Settings.RegisterCanvasLayoutCategory(panel, "GuildLoom")
        Settings.RegisterAddOnCategory(category)
        UI.category = category
    else
        local fallback = surface("Frame", "GuildLoomSettingsWindow", UIParent)
        fallback:SetSize(710, 710)
        fit(fallback)
        fallback:SetPoint("CENTER")
        fallback:SetFrameStrata("DIALOG")
        makeMovable(fallback)
        UI:AddBackButton(fallback,526,c)
        panel:SetParent(fallback)
        panel:SetPoint("TOPLEFT", 8, -8)
        panel:SetPoint("BOTTOMRIGHT", -8, 8)
        button(fallback, "×", 26, 673, -8, function() fallback:Hide() end)
        fallback:SetScript("OnShow", function() panel:Show() end)
        fallback:SetScript("OnHide", function() panel:Hide();UI:DismissPopups() end)
        fallback:Hide()
        UI.settingsFallback = fallback
        if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "GuildLoomSettingsWindow" end
    end
end

function UI:Create()
    if self.hud or not ns.db then return end
    createHUD()
    createMain()
    createSettings()
    enableHUDEditing(self.hud)
    self:Refresh()
end

function UI:Refresh()
    if not self.hud or not ns.db then return end
    if self.profile and self.profile:IsShown() and
        (self.profile.network~=ns.db.network or not ns.Access:Active()) then self.profile:Hide() end
    if self.profile and self.profile:IsShown() then self.profile:RefreshRank() end
    if self.network and self.network~=ns.db.network then
        if self.hover then self.hover:Hide() end
        if self.playerMenu then self.playerMenu:Hide() end
        if self.personalEditor then self.personalEditor:Hide() end
        if self.settings:IsShown() then self.settings:LoadSettings() end
        self:ResetFilters()
    end
    self.network=ns.db.network
    if self.window.emoji then
        self.window.emoji:SetShown(ns.db.chatEmoji)
        if not ns.db.chatEmoji then ns.Emoji:Close() end
    end
    local p = theme()
    local scale = UIParent:GetEffectiveScale()
    if self.appliedTheme~=p or self.appliedScale~=ns.db.scale or self.parentScale~=scale then
        self.appliedTheme,self.appliedScale,self.parentScale=p,ns.db.scale,scale
        self.hud.idle,self.hud.lastWidth=nil,nil
        if self.hover then self.hover.palette=nil end
        if ns.Rolls and ns.Rolls.hud then ns.Rolls.hud.palette=nil end
        for _, item in ipairs(self.fonts or {}) do
            item.object:SetFont(p.font, item.size, "")
            item.object:SetTextColor(unpack(p.text))
        end
        self.hud:SetScale(ns.db.scale or 1)
        for _, frame in ipairs(self.surfaces or {}) do
            backdrop(frame)
            -- The font pass restores base sizes, including custom close buttons.
            -- Invalidate the skin cache even when only the palette changed.
            frame.loomFace=nil
            if frame.loomRole=="close" then skin(frame,"close")
            elseif frame.loomRole then paint(frame) end
        end
        if self.hud.editing then self.hud:SetBackdropBorderColor(unpack(p.accent)) end
        layoutRoster(self.window)
        self.settings:Restyle()
        if self.profile and self.profile:IsShown() then self.profile:Restyle() end
        self.window.search:SetFont(p.font, 13, "")
        self.window.minLevel:SetFont(p.font,12,"");self.window.maxLevel:SetFont(p.font,12,"")
        if self.personalEditor then self.personalEditor.edit:SetFont(p.font,12,"") end
        for _, field in pairs(self.settings.fields) do
            if field.GetObjectType and field:GetObjectType() == "EditBox" then field:SetFont(p.font, 13, "") end
        end
        self.window.scroll:GetThumbTexture():SetVertexColor(unpack(p.accent))
    end
    if not ns.Access:Can("roster") then
        self.hud:Hide();self.window:Hide()
        if self.hover then self.hover:Hide() end
        if self.playerMenu then self.playerMenu:Hide() end
        if self.personalEditor then self.personalEditor:Hide() end
        return
    end
    positionHUD(self.hud)
    self.hud:SetShown(ns.db.hud ~= false)
    if ns.db.hud == false and self.hover then self.hover:Hide() end
    if not self.hud:IsShown() and not self.window:IsShown() then return end
    local summary = ns.Model:Summary(now())
    self.hud.label:SetText(safe(ns.db.label))
    self.hud.pending:SetShown(summary.fresh < summary.total)
    self.hud.live:SetShown(p.tones~=nil and summary.total>0 and summary.fresh==summary.total)
    self.hud.count:SetText(tostring(summary.online))
    sizeHUD(self.hud)
    updateHUDAlpha(self.hud)
    self.hud.count:SetTextColor(unpack(ns.db.compactHUD and p.text or (summary.fresh == summary.total and p.accent or p.muted)))
    if self.hover and self.hover:IsShown() then self:ShowHover(summary) end
    if not self.window:IsShown() then return end
    self.window.title:SetText(safe(ns.db.label) .. "  ·  " .. string.format(L["%d online"], summary.online))
    self.window.title:SetTextColor(unpack(p.tones and p.text or p.accent))
    self.window.caption:SetText(safe(ns:Status()))
    self.window.caption:SetTextColor(unpack(p.muted))
    self.window.guildSummary:SetText(guildSummary(summary) .. (summary.fresh < summary.total and "\n"..L["Some guilds have not sent a recent update."] or ""))
    self.window.guildSummary:SetTextColor(unpack(p.muted))
    self.window.brand:SetTextColor(unpack(p.muted))
    self.window.searchHint:SetTextColor(unpack(p.muted))
    self:RefreshRows()
end

function UI:Toggle()
    if not ns.Access:Can("roster") then if ns.AccessUI then ns.AccessUI:Open() end;return end
    if not self.window then self:Create() end
    if self.window then
        if self.window:IsShown() then self.window:Hide() else self:Present(self.window) end
    end
end

function UI:OpenSettings()
    if not self.settings then self:Create() end
    if self.category and Settings and Settings.OpenToCategory then
        local id = self.category.GetID and self.category:GetID() or self.category.ID
        Settings.OpenToCategory(id or "GuildLoom")
    elseif self.settingsFallback then
        self:Present(self.settingsFallback)
    end
end
