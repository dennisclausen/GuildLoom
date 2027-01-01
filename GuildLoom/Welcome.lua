local _, ns = ...
local L = ns.L
local unpack = unpack or table.unpack
local W = {}
ns.Welcome = W

-- Only a dismissal flag survives logout. Form fields, choices and pending
-- invitations are never copied into the guide's saved state.
local function remember()
    local a = ns.Access
    if not a.store or not a.scope then return end
    if type(a.store.welcome) ~= "table" then a.store.welcome = {} end
    a.store.welcome[a.scope] = true
end

function W:OnLogin()
    local a = ns.Access
    if a.loading then return end
    if not a.store or not a.scope or a.problem or a.store.accounts[a.scope] then
        ns.AccessUI:Open()
    elseif type(a.store.welcome) ~= "table" or a.store.welcome[a.scope] ~= true then
        self:Open()
    end
end

local function anchor(widget,x,y)
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT",x,-y)
end

function W:Exit()
    local v = ns.AccessUI
    remember()
    if not ns.Access:Active() then
        ns.Access:CancelClaim()
        ns:Print(L["Open the guide with /guildloom welcome or manage access with /guildloom access."])
    end
    self.step,self.path,self.style,self.theme,self.waiting = nil,nil,nil,nil,nil
    self.showHUD,self.share,self.topic = nil,nil,nil
    self.header:Hide()
    self.footer:Hide()
    self.tour:Hide()
    for _,panel in pairs(self.pages) do panel:Hide() end
    v.title:Show()
    v.summary:Show()
    anchor(v.status,20,605)
    anchor(v.panels.join.join,20,176)
    anchor(v.panels.create.create,20,352)
    if v.panels.join.code.SetEnabled then v.panels.join.code:SetEnabled(true) end
    v.panels.join.join:SetEnabled(true)
end

function W:Open()
    local a,v = ns.Access,ns.AccessUI
    if self.step then v.window:Raise();return end
    if not v.window then v:Create() end
    if v.window:IsShown() then v:Close() end
    if not self.header then v:BuildGuide() end
    self.style,self.theme,self.showHUD,self.share = ns.db.style,ns.db.theme,ns.db.hud,ns.db.shareRoster
    self.step = a:Active() and "finish" or a.pending and "join" or "intro"
    self.path = self.step=="join" and "join" or nil
    v.title:Hide()
    v.summary:Hide()
    anchor(v.status,24,541)
    anchor(v.panels.join.join,646,478)
    anchor(v.panels.create.create,630,478)
    self.header:Show()
    self.footer:Show()
    v:Open(true)
    -- If the native settings panel could not close, allow a clean retry.
    if not v.window:IsShown() then self:Exit() end
end

-- A draft palette is scoped to the guide, including dialogs opened from it.
function W:Palette()
    return self.style=="classic" and "classic" or self.theme
end

function W:OnActivation()
    local a = ns.Access
    if not a:Active() then return end
    remember()
    if self.step~="join" and self.step~="create" then return end
    -- Activate has already validated and installed the profile. Apply only
    -- local preferences before starting the first connection.
    ns.db.style,ns.db.theme,ns.db.hud,ns.db.shareRoster = self.style,self.theme,self.showHUD,self.share
    self.waiting = nil
    self.step = self.step=="create" and a:Can("invite") and "invite" or "finish"
    if self.step=="invite" then ns.AccessUI.kind="member" end
    ns.AccessUI:Message(true,"")
end

function W:Go(step)
    local v = ns.AccessUI
    if not self.step or ns.Access.pending then return end
    if ns.Access:Active() then
        if step~="finish" and not (step=="invite" and ns.Access:Can("invite")) then return end
    elseif step=="finish" or step=="invite" then return end
    v:ClearSecrets()
    v:InvalidateCode()
    for _,edit in ipairs(v.inputs) do edit:ClearFocus() end
    self.step = step
    if step=="invite" then v.kind="member" end
    if step=="intro" then self.path=nil end
    v:Message(true,"")
    v:Refresh()
end

local function launch(action)
    if not ns.Access:Active() then return end
    ns.AccessUI:Close()
    action()
end

-- Optional reference. Each topic has a title and three short, actionable tips.
local topics = {
    {L["Chat & channels"],
        {L["Talk to the network"],L["Use /loom, /loomgroup or /loomtrade (with permission). Click the smiley to add emoji. Press Enter to send."]},
        {L["Keep guild chat separate"],L["GuildLoom never forwards /g. The officer room uses your own guild’s /o channel. WoW checks your guild rank there."]},
        {L["Missing a message?"],L["Open /guildloom diagnose to select a chat tab and check channel access. Use /guildloom connect to retry. Never post keys in chat."]}},
    {L["Roster & HUD"],
        {L["Find someone"],L["Hover over the HUD and scroll for more players. Left-click the HUD or type /guildloom to search the full roster by name, class, level or zone."]},
        {L["Player actions"],L["Left-click a player to whisper. Right-click for invitations, favorites, notes and main links. Group alts to see linked characters together."]},
        {L["Missing players or HUD?"],L["A question mark means reports are missing. Each guild needs a connected member sharing its roster. Use /guildloom reset to restore the HUD if your role allows it."]}},
    {L["Groups & raids"],
        {L["Find a group"],L["Open /guildloom suite. Post an activity, role and duration or send a request. Accepting a request and inviting the player are separate actions."]},
        {L["Plan a raid"],L["Pick a date, invite and pull times in UTC and a meeting point under /guildloom events. The organizer invites confirmed players manually. Participants can read your role and sign-up note."]},
        {L["Notices and polls"],L["Post news on the notice board or vote on a time. Polls have a deadline and votes are visible to other participants."]}},
    {L["Crafting & tools"],
        {L["Find a crafter"],L["Open a profession and use /guildloom craft. Check the preview before sharing. Publishing replaces your previous list for that profession."]},
        {L["Map and PvP assistance"],L["Use /guildloom map to browse zones. Share a pin or call for help under /guildloom pvp. Pins expire after two minutes. Setting a waypoint replaces the old one."]},
        {L["Stats and games"],L["Open /guildloom games for tic-tac-toe or challenge a member to chess with /guildloom chess. Your profile shows your chess rating. See /guildloom stats for guild activity."]}},
    {L["Access & privacy"],
        {L["Membership and roles"],L["Admins and officers issue keys in /guildloom access. Guests have individual permissions. Network roles never grant WoW guild permissions."]},
        {L["Control your data"],L["Review sending and receiving per guild with /guildloom privacy. Applications, decisions and ledger entries stay local. The ledger never transfers gold."]},
        {L["Protect your keys"],L["Keep your master key, invitations and saved settings private. If a key leaks, the administrator should rotate it and issue new invitations."]}},
}

function W:Build(v,surface,label,button)
    local f = v.content
    self.pages,self.tints,self.strips,self.features = {},{},{},{}
    local function panel(parent,x,y,width,height)
        local p=CreateFrame("Frame",nil,parent)
        p:SetSize(width,height)
        p:SetPoint("TOPLEFT",x,-y)
        return p
    end
    local function caption(parent,title,x,y,width,size,height,tone)
        local text=label(parent,title,x,y,width,size,height)
        if height and text.SetJustifyV then text:SetJustifyV("TOP") end
        if tone then self.tints[text]=tone end
        return text
    end
    local function bar(parent,x,y,width,height,tone)
        local t=parent:CreateTexture(nil,"ARTWORK")
        t:SetSize(width,height)
        t:SetPoint("TOPLEFT",x,-y)
        self.strips[t]=tone
        return t
    end
    local function section(parent,x,y,width,height)
        local box=surface("Frame",nil,parent)
        box:SetPoint("TOPLEFT",x,-y)
        box:SetSize(width,height)
        return box
    end
    local header=panel(f,0,0,795,110)
    self.header=header
    self.logo=header:CreateTexture(nil,"ARTWORK")
    self.logo:SetSize(34,34)
    self.logo:SetPoint("TOPLEFT",22,-12)
    self.logo:SetTexture("Interface\\AddOns\\GuildLoom\\Media\\GuildLoom.tga")
    self.brand=caption(header,"GuildLoom",66,15,140,21,nil,"text")
    self.version=caption(header,"v"..ns.VERSION,207,21,140,12,nil,"muted")
    self.headline=caption(header,"",22,13,580,23,nil,"text")
    self.counter=caption(header,"",555,20,232,13,nil,"accent")
    self.counter:SetJustifyH("RIGHT")
    self.steps={}
    for i=1,5 do
        local item={text=caption(header,"",24,65,154,13),line=bar(header,24,91,154,3,"border")}
        self.steps[i]=item
        item.nav=button(header,"",0,0,180,function()
            if item.destination then W:Go(item.destination) end
        end)
    end
    local footer=panel(f,0,0,860,650)
    self.footer=footer
    bar(footer,24,577,812,1,"border")
    self.later=button(footer,L["Set up later"],24,598,180,function() v:Close() end)
    self.back=button(footer,L["Back"],470,598,143,function()
        if W.topic then W.topic=nil;v:Refresh();return end
        W:Go(W.step=="options" and "intro" or "options")
    end)
    self.next=button(footer,L["Continue"],630,598,206,function()
        if W.topic then
            W.topic=W.topic<#topics and W.topic+1 or nil
            v:Refresh()
        elseif W.step=="options" then W:Go(W.path)
        elseif W.step=="invite" then W:Go("finish") end
    end)
    self.explore=button(footer,L["Explore features"],254,598,206,function()
        W.topic=1
        v:Refresh()
    end)
    self.done=button(footer,L["Finish"],630,598,206,function() v:Close() end)
    for _,id in ipairs({"intro","options","join","create","invite","finish"}) do
        self.pages[id]=panel(f,0,120,860,418)
    end

    local intro=self.pages.intro
    intro.heading=caption(intro,L["Welcome to GuildLoom"],24,0,810,28)
    intro.lead=caption(intro,L["Connect guilds in your region, game mode and faction. Your guild and guild chat stay separate."],24,41,806,14,42,"muted")
    local function feature(icon,x,title,description)
        local item={x=x,line=bar(intro,x,99,3,57,"accent")}
        item.icon=ns.UI.Widgets.icon(intro,icon,21,"TOPLEFT",x,-94,ns.UI.Widgets.theme("modern").accent)
        item.title=caption(intro,title,x+14,96,230,15,nil,"accent")
        item.hint=caption(intro,description,x+14,121,238,13,56)
        self.features[#self.features+1]=item
    end
    feature("chat",24,L["Network chat"],L["Use /loom to chat together. Press Enter to send."])
    feature("roster",300,L["Online roster"],L["Find players by guild, level, class or zone."])
    feature("online",578,L["Hover HUD"],L["Hover by the minimap to see who is online."])
    local function path(id,x,title,copy,action)
        local box=section(intro,x,189,396,185)
        caption(box,title,19,18,358,17,nil,"accent")
        caption(box,copy,19,53,354,13,74)
        W[id]=button(box,action,19,138,356,function() W.path=id;W:Go("options") end)
    end
    path("join",24,L["I have an invitation"],
        L["Choose this if your guild already has a network. Ask an officer for a private invitation key if you need one."],
        L["Join a network"])
    path("create",440,L["I organize the network"],
        L["Only one organizer should create the network. Choose the guilds, set a private master key and invite the others."],
        L["Create network"])
    caption(intro,L["You can come back at any time with /guildloom welcome."],24,397,810,12,nil,"muted")

    local options=self.pages.options
    options.heading=caption(options,L["Make GuildLoom yours"],24,0,812,24)
    options.lead=caption(options,L["Preview a style and choose what to share. Your choices take effect only after setup succeeds."],24,38,807,14,43,"muted")
    self.themes=ns.UI.Widgets.themePicker(options,24,-93,393,function(style,id)
        W.style=style
        if style=="modern" then W.theme=id end
        v:Refresh()
    end)
    self.hud=button(options,"",24,143,393,function() W.showHUD=not W.showHUD;v:Refresh() end)
    self.sharing=button(options,"",24,185,393,function() W.share=not W.share;v:Refresh() end)
    local sample=section(options,442,90,394,131)
    caption(sample,L["HUD preview · sample data"],17,14,360,12,nil,"muted")
    self.example=caption(sample,"",17,40,287,15,38,"accent")
    self.sampleIcon=ns.UI.Widgets.icon(sample,"roster",15,"TOPLEFT",319,-42)
    caption(sample,"2",340,40,36,15,nil,"text")
    for i,player in ipairs({{"60","Mira",L["Thunder Bluff"]},{"42","Toran","Orgrimmar"}}) do
        local y=57+i*22
        caption(sample,player[1],17,y,35,13,nil,"muted")
        caption(sample,player[2],54,y,116,13)
        caption(sample,player[3],184,y,190,13)
    end
    caption(options,L["What will other players see?"],24,251,810,17,nil,"accent")
    self.disclosure=caption(options,"",24,284,805,14,68)
    caption(options,L["Private notes stay local. Manage each guild and data category later under /guildloom privacy."],24,368,805,13,46,"muted")

    local join=self.pages.join
    caption(join,L["Paste with Ctrl+V. Click Join below to verify your invitation."],20,176,559,13,39,"accent")
    caption(self.pages.create,L["Create the network on your main in one of these guilds. Only give players the invitations you issue in the next step."],20,351,808,13,58,"muted")
    local invite=self.pages.invite
    self.kinds=v.panels.invite.kinds
    self.issueHint=caption(invite,L["Optional · You can invite more players later under /guildloom access."],20,388,808,13,nil,"accent")

    local finish=self.pages.finish
    self.heading=caption(finish,"",24,0,812,22,57,"accent")
    finish.heading=self.heading
    self.membership=caption(finish,"",24,62,806,13,44)
    local function shortcut(id,y,title,help,callback)
        W[id]=button(finish,title,24,y,209,function() launch(callback) end)
        return caption(finish,help,256,y-1,571,13,48)
    end
    self.rosterHint=shortcut("roster",122,L["Open roster"],"",function()
        if ns.Access:Can("roster") and not ns.UI.window:IsShown() then ns.UI:Toggle() end
    end)
    shortcut("chat",190,L["Network chat"],L["Type /loom and your message, then press Enter. Only your guild sees /g. This button opens the chat editor."],function()
        ns.Transport:OpenChat("")
    end)
    shortcut("hub",258,L["Network hub"],L["Use /guildloom suite to find groups. Your permissions determine which events, polls and crafting offers you can see."],function()
        ns.SuiteUI:Toggle("groups")
    end)
    shortcut("settings",326,L["Settings"],L["Right-click the HUD for settings. Assign a shortcut under Key Bindings → AddOns → GuildLoom. Use /guildloom privacy to review sharing."],function()
        ns.UI:OpenSettings()
    end)
    caption(finish,L["Manage membership with /guildloom access. Reopen this guide with /guildloom welcome."],24,399,808,12,nil,"muted")
    self.more=button(footer,L["Invite members"],24,598,210,function() W:Go("invite") end)
    local tour=panel(f,0,120,860,430)
    self.tour=tour
    self.tabs={}
    for i,topic in ipairs(topics) do
        local index=i
        self.tabs[i]=button(tour,topic[1],24,9+(i-1)*60,213,function()
            W.topic=index;v:Refresh()
        end)
    end
    local notes=section(tour,257,0,579,420)
    self.notes=notes
    self.tips={}
    for i=1,3 do
        local top=20+(i-1)*134
        self.tips[i]={heading=caption(notes,"",20,top,537,16,nil,"accent"),
            body=caption(notes,"",20,top+30,537,14,92)}
    end
end

local function tint(text,color)
    text:SetTextColor(unpack(color))
end

local function highlight(button,colors)
    if W.style=="modern" then
        ns.UI.Widgets.skin(button,"primary",true,W:Palette())
        return
    end
    local c=colors.accent
    button:SetBackdropColor(c[1]*.23,c[2]*.23,c[3]*.23,1)
    button:SetBackdropBorderColor(unpack(c))
    tint(button.label,colors.text)
end

function W:Progress(colors)
    local v,widgets=ns.AccessUI,ns.UI.Widgets
    local modern=self.style=="modern"
    local creating=self.path=="create"
    local labels={L["Welcome"],L["Preferences"],creating and L["Create network"] or L["Join"],L["Quick start"]}
    if self.step=="intro" then labels[3]=L["Access"] end
    if creating then table.insert(labels,4,L["Invite"]) end
    local current=({intro=1,options=2,join=3,create=3,invite=4,finish=#labels})[self.step]
    if not self.path and (self.step=="finish" or self.step=="invite") then
        labels,current={self.step=="finish" and L["Quick start"] or L["Invite"]},1
    end
    self.counter:SetText(#labels==1 and L["Welcome guide"] or string.format(L["Step %d of %d"],current,#labels))
    if self.topic then
        labels,current={L["Feature guide"]},1
        self.counter:SetText(string.format(L["Topic %d of %d"],self.topic,#topics))
    end
    self.logo:SetShown(not modern)
    self.brand:SetShown(not modern)
    self.version:SetShown(not modern)
    self.headline:SetShown(modern)
    local page=self.pages[self.step]
    for _,p in pairs(self.pages) do
        anchor(p,0,modern and 96 or 120)
        if p.heading then p.heading:SetShown(not modern) end
        if p.lead then anchor(p.lead,24,modern and 5 or p==self.pages.intro and 41 or 38) end
    end
    anchor(self.membership,24,modern and 12 or 62)
    if modern then
        local title=page.heading or v.panels[self.step].heading
        self.headline:SetText(self.topic and topics[self.topic][1] or self.step=="finish" and ns:SafeText(ns.db.label) or title:GetText())
    end
    anchor(self.counter,modern and 22 or 555,modern and 45 or 20)
    self.counter:SetJustifyH(modern and "LEFT" or "RIGHT")
    self.counter:SetWidth(modern and 155 or 232)
    local width=math.floor((modern and 225 or 820)/#labels)
    local icons={"help","settings",creating and "create" or "join","members"}
    if creating then table.insert(icons,4,"invite") end
    if #labels==1 then icons[1]=self.step=="invite" and "invite" or "members" end
    if self.step=="intro" then icons[3]="access" end
    for i,element in ipairs(self.steps) do
        element.text:SetShown(not modern and i<=#labels)
        element.line:SetShown(i<=#labels and (not modern or #labels>1))
        element.nav:SetShown(modern and not self.topic and i<=#labels)
        element.destination=nil
        if i<=#labels then
            local x=(modern and 180 or 24)+(i-1)*width
            anchor(element.text,x,65)
            anchor(element.line,x,modern and 52 or 91)
            element.text:SetWidth(width-8)
            element.line:SetWidth(width-8)
            element.text:SetText(labels[i])
            tint(element.text,i==current and colors.accent or i<current and colors.text or colors.muted)
            element.line:SetColorTexture(unpack(i<=current and colors.accent or colors.border))
            if modern and not self.topic then
                -- Only steps already visited can be revisited. A player cannot
                -- skip validation or start over while a claim is pending.
                if i<current and not ns.Access:Active() and not ns.Access.pending then
                    element.destination=i==1 and "intro" or "options"
                end
                element.nav.label:SetText(labels[i])
                widgets.rail(element.nav,v.window,i,icons[i],i==current,self:Palette())
                element.nav:EnableMouse(element.destination~=nil)
            end
        end
    end
    for _,item in ipairs(self.features) do
        local icon=modern and item.icon~=nil
        if item.icon then item.icon:SetShown(modern);item.icon:SetVertexColor(unpack(colors.accent)) end
        item.line:SetShown(not icon)
        anchor(item.title,item.x+(icon and 30 or 14),96)
        anchor(item.hint,item.x+(icon and 0 or 14),modern and 125 or 121)
    end
end

function W:Refresh(colors)
    local a,v=ns.Access,ns.AccessUI
    local active=a:Active()
    if active and self.step=="invite" and not a:Can("invite") then
        self.step="finish";v:InvalidateCode()
    end
    for id,p in pairs(self.pages) do p:SetShown(not self.topic and self.step==id) end
    for text,tone in pairs(self.tints) do tint(text,colors[tone]) end
    for strip,tone in pairs(self.strips) do strip:SetColorTexture(unpack(colors[tone])) end
    self:Progress(colors)
    self.tour:SetShown(self.topic~=nil)
    self.explore:SetShown(not self.topic and (self.step=="intro" or self.step=="finish"))
    if self.topic then
        local modern=self.style=="modern"
        local icons={"chat","roster","groups","craft","access"}
        anchor(self.notes,modern and 24 or 257,0)
        self.notes:SetWidth(modern and 812 or 579)
        for i,b in ipairs(self.tabs) do
            if modern then
                ns.UI.Widgets.rail(b,v.window,i,icons[i],i==self.topic,self:Palette())
            else
                anchor(b,24,9+(i-1)*60)
                b:SetSize(213,26);b.label:SetWidth(203)
            end
        end
        self.back:Show()
        self.back:SetEnabled(true)
        self.later:Hide()
        self.done:Hide()
        self.more:Hide()
        self.next:Show()
        self.next.label:SetText(self.topic==#topics and L["Return"] or L["Next topic"])
        highlight(self.next,colors)
        if not modern then highlight(self.tabs[self.topic],colors) end
        for i,tip in ipairs(self.tips) do
            local copy=topics[self.topic][i+1]
            tip.heading:SetWidth(modern and 766 or 537)
            tip.body:SetWidth(modern and 766 or 537)
            tip.heading:SetText(copy[1])
            tip.body:SetText(copy[2])
        end
        return
    end
    self.later:SetShown(not active)
    self.later.label:SetText(a.pending and L["Cancel request"] or L["Set up later"])
    self.back:SetShown(self.step=="options" or self.step=="join" or self.step=="create")
    self.back:SetEnabled(not a.pending)
    v.panels.join.join:SetEnabled(not a.pending)
    if v.panels.join.code.SetEnabled then v.panels.join.code:SetEnabled(not a.pending) end
    v.panels.join.join.label:SetText(a.pending and L["Waiting for confirmation"] or L["Join"])
    self.next:SetShown(self.step=="options" or self.step=="invite")
    self.next.label:SetText(self.step=="invite" and not v.pendingCode and L["Skip invitations"] or L["Continue"])
    self.done:SetShown(self.step=="finish")
    self.more:SetShown(self.step=="finish" and a:Can("invite"))
    local primary=({intro=self.join, options=self.next, join=v.panels.join.join,
        create=v.panels.create.create, invite=self.next, finish=self.done})[self.step]
    highlight(primary,colors)
    if self.step=="options" then
        self.example:SetText(ns:SafeText(ns.db.label))
        self.themes:Refresh(self.style,self.theme)
        if self.style=="modern" then
            local skin=ns.UI.Widgets.skin
            skin(self.hud,"toggle",self.showHUD,self:Palette())
            skin(self.sharing,"toggle",self.share,self:Palette())
        end
        if self.sampleIcon then self.sampleIcon:SetVertexColor(unpack(colors.accent)) end
        self.hud.label:SetText(self.showHUD and L["HUD visible"] or L["HUD hidden"])
        self.sharing.label:SetText(self.share and L["Data sharing on"] or L["Data sharing off · chat only"])
        self.disclosure:SetText(self.share and L["Authorized players can see your GuildLoom version and guild roster, including names, levels, classes, zones, online status and officer flags. Guildless alts share their main character. Published activities can also be shared."]
            or L["Chat still works. Your addon will not exchange rosters or activities with other players. Another guild member may still report your character in the guild roster."])
    elseif self.step=="join" then
        if a.pending then
            self.waiting=true
            v:Message(true,a.pending.member and L["Waiting for WoW to load your guild. Keep this window open."]
                or L["Waiting for the issuer to confirm. Keep this window open for up to one minute. Closing cancels the request."])
        elseif self.waiting then
            self.waiting=nil
            v:Message(false,a:Status())
        end
    elseif self.step=="invite" then
        if self.style=="classic" then highlight(self.kinds[v.kind],colors) end
        self.issueHint:SetShown(v.kind~="member" or not ns.GuildJoin)
    elseif self.step=="finish" then
        self.heading:SetText(ns:SafeText(ns.db.label))
        self.membership:SetText(a:Role()=="guest" and L["Guest access is limited to this character. Ask the organizer if you need more permissions."]
            or L["Access is active. Guildless alts on this account in the same region, game mode and faction join automatically. Keep your saved settings private."])
        self.roster:SetEnabled(a:Can("roster"))
        self.rosterHint:SetText(not a:Can("roster") and L["This invitation does not include roster or HUD access."]
            or not ns.db.shareRoster and L["Data sharing is off. Enable it in Settings to see other guilds in the roster."]
            or not ns.db.hud and L["The HUD is hidden. Type /guildloom to open the roster or turn the HUD back on in Settings."]
            or L["Hover over the HUD for levels and zones. Click it for the roster or type /guildloom. A question mark means reports are missing."])
    end
end
