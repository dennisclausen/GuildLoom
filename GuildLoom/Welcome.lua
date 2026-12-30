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
    self.step,self.path,self.style,self.waiting = nil,nil,nil,nil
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
    anchor(v.panels.invite.days,296,40)
    anchor(v.panels.invite.tip,20,220)
    if v.panels.join.code.SetEnabled then v.panels.join.code:SetEnabled(true) end
    v.panels.join.join:SetEnabled(true)
end

function W:Open()
    local a,v = ns.Access,ns.AccessUI
    if self.step then v.window:Raise();return end
    if not v.window then v:Create() end
    if v.window:IsShown() then v:Close() end
    if not self.header then v:BuildGuide() end
    self.style,self.showHUD,self.share = ns.db.style,ns.db.hud,ns.db.shareRoster
    self.step = a:Active() and "finish" or a.pending and "join" or "intro"
    self.path = self.step=="join" and "join" or nil
    v.title:Hide()
    v.summary:Hide()
    anchor(v.status,24,541)
    anchor(v.panels.join.join,646,478)
    anchor(v.panels.create.create,630,478)
    anchor(v.panels.invite.days,562,173)
    self.header:Show()
    self.footer:Show()
    v:Open(true)
end

function W:OnActivation()
    local a = ns.Access
    if not a:Active() then return end
    remember()
    if self.step~="join" and self.step~="create" then return end
    -- Activate has already validated and installed the profile. Apply only
    -- these three local preferences, before starting the first connection.
    ns.db.style,ns.db.hud,ns.db.shareRoster = self.style,self.showHUD,self.share
    self.waiting = nil
    self.step = self.step=="create" and a:Can("invite") and "invite" or "finish"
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
        {L["Talk to the alliance"],L["Use /loom for the whole alliance, /loomgroup for groups and /loomtrade for trading. Press Enter to send. Trade access depends on your role."]},
        {L["Keep guild chat separate"],L["GuildLoom never forwards /g. The officer room uses your own guild’s /o channel. WoW checks your guild rank there."]},
        {L["Missing a message?"],L["Open /guildloom diagnose to select a chat tab and check channel access. Use /guildloom connect to retry. Never post keys in chat."]}},
    {L["Roster & HUD"],
        {L["Find someone"],L["Hover over the HUD and scroll for more players. Left-click the HUD or type /guildloom to search the full roster by name, class, level or zone."]},
        {L["Player actions"],L["Left-click a player to whisper. Right-click for invitations, favorites, notes and main links. Group alts to see linked characters together."]},
        {L["Missing players or HUD?"],L["A question mark means reports are missing. Each guild needs a connected member sharing its roster. Use /guildloom reset to restore the HUD if your role allows it."]}},
    {L["Groups & raids"],
        {L["Find a group"],L["Open /guildloom suite. Post an activity, role and duration or send a request. Accepting a request and inviting the player are separate actions."]},
        {L["Plan a raid"],L["Events use UTC. Sign up as going, not going or maybe. The organizer can invite confirmed players. Other participants can read your role and sign-up note."]},
        {L["Notices and polls"],L["Post news on the notice board or vote on a time. Polls have a deadline and votes are visible to other participants."]}},
    {L["Crafting & tools"],
        {L["Find a crafter"],L["Open a profession and use /guildloom craft. Check the preview before sharing. Publishing replaces your previous list for that profession."]},
        {L["Map and PvP assistance"],L["Use /guildloom map to browse zones. Share a pin or call for help under /guildloom pvp. Pins expire after two minutes. Setting a waypoint replaces the old one."]},
        {L["Stats and games"],L["Compare guild activity with /guildloom stats. Play tic-tac-toe against the computer with /guildloom games. Game results follow your sharing settings."]}},
    {L["Access & privacy"],
        {L["Membership and roles"],L["Admins and officers issue keys in /guildloom access. Guests have individual permissions. Alliance roles never grant WoW guild permissions."]},
        {L["Control your data"],L["Review sending and receiving per guild with /guildloom privacy. Applications, decisions and ledger entries stay local. The ledger never transfers gold."]},
        {L["Protect your keys"],L["Keep your master key, invitations and saved settings private. If a key leaks, the administrator should rotate it and issue new invitations."]}},
}

function W:Build(v,surface,label,button)
    local f = v.window
    self.pages,self.tints,self.strips = {},{},{}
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
    -- Interwoven shield. All strips share the header's palette.
    for y,row in ipairs({"AAAAAAAAA","A.......A","A.W...W.A","A..W.W..A","A...A...A","A..A.W..A",".AA...WA.","..AA.AA..","...AAA...","....A...."}) do
        for x=1,#row do
            local pixel=row:sub(x,x)
            if pixel~="." then bar(header,21+x*3,11+y*3,3,3,pixel=="A" and "accent" or "text") end
        end
    end
    caption(header,"GuildLoom",66,15,140,21,nil,"text")
    caption(header,"v"..ns.VERSION,207,21,140,12,nil,"muted")
    self.counter=caption(header,"",555,20,232,13,nil,"accent")
    self.counter:SetJustifyH("RIGHT")
    self.steps={}
    for i=1,5 do
        self.steps[i]={text=caption(header,"",24,65,154,13),line=bar(header,24,91,154,3,"border")}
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
    caption(intro,L["Welcome to GuildLoom"],24,0,810,28)
    caption(intro,L["Bring several guilds together on your realm and faction. Your guild and its own chat stay separate."],24,41,806,14,42,"muted")
    local function feature(x,title,description)
        bar(intro,x,99,3,57,"accent")
        caption(intro,title,x+14,96,238,15,nil,"accent")
        caption(intro,description,x+14,121,238,13,56)
    end
    feature(24,L["Alliance chat"],L["Use /loom to chat together. Press Enter to send."])
    feature(300,L["Online roster"],L["Find players by guild, level, class or zone."])
    feature(578,L["Hover HUD"],L["Hover by the minimap to see who is online."])
    local function path(id,x,title,copy,action)
        local box=section(intro,x,189,396,185)
        caption(box,title,19,18,358,17,nil,"accent")
        caption(box,copy,19,53,354,13,74)
        W[id]=button(box,action,19,138,356,function() W.path=id;W:Go("options") end)
    end
    path("join",24,L["I have an invitation"],
        L["Choose this if your guild already has an alliance. Ask an officer for a private invitation key if you need one."],
        L["Join an alliance"])
    path("create",440,L["I organize the alliance"],
        L["Only one organizer should create the alliance. Choose the guilds, set a private master key and invite the others."],
        L["Create alliance"])
    caption(intro,L["You can come back at any time with /guildloom welcome."],24,397,810,12,nil,"muted")

    local options=self.pages.options
    caption(options,L["Make GuildLoom yours"],24,0,812,24)
    caption(options,L["Preview a style and choose what to share. Your choices take effect only after setup succeeds."],24,38,807,14,43,"muted")
    self.modern=button(options,L["Modern style"],24,93,191,function() W.style="modern";v:Refresh() end)
    self.classic=button(options,L["Classic style"],226,93,191,function() W.style="classic";v:Refresh() end)
    self.hud=button(options,"",24,143,393,function() W.showHUD=not W.showHUD;v:Refresh() end)
    self.sharing=button(options,"",24,185,393,function() W.share=not W.share;v:Refresh() end)
    local sample=section(options,442,90,394,131)
    caption(sample,L["HUD preview · sample data"],17,14,360,12,nil,"muted")
    self.example=caption(sample,"",17,40,287,15,38,"accent")
    caption(sample,"2 ●",319,40,60,15,nil,"accent")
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
    caption(join,L["Paste with Ctrl+V. Click Join below to verify your invitation."],20,176,801,13,nil,"accent")
    caption(join,L["Which character should I use?"],20,276,804,15,nil,"accent")
    caption(join,L["Use a character in a listed guild for a member key. A personal invitation also works for a guildless main. Start with your main so other players can recognize your alts. Guests only have access on the invited character."],20,305,808,13,83)
    caption(self.pages.create,L["Create the alliance on your main in one of these guilds. Only give players the invitations you issue in the next step."],20,351,808,13,58,"muted")
    local invite=self.pages.invite
    self.kinds={}
    for i,item in ipairs({{"member",L["Member key"]},{"personal",L["Personal invitation"]},{"guest",L["Guest invitation"]}}) do
        local id=item[1]
        self.kinds[id]=button(invite,item[2],20+271*(i-1),40,260,function() v:SelectKind(id) end)
    end
    self.issueHint=caption(invite,L["Issue a member key once, reveal it and copy it privately to your guild members. Choose a personal invitation above for individual access."],20,194,780,14,66,"muted")
    caption(invite,L["Optional · You can invite more players later under /guildloom access."],20,388,808,13,nil,"accent")

    local finish=self.pages.finish
    self.heading=caption(finish,"",24,0,812,22,57,"accent")
    self.membership=caption(finish,"",24,62,806,13,44)
    local function shortcut(id,y,title,help,callback)
        W[id]=button(finish,title,24,y,209,function() launch(callback) end)
        return caption(finish,help,256,y-1,571,13,48)
    end
    self.rosterHint=shortcut("roster",122,L["Open roster"],"",function()
        if ns.Access:Can("roster") and not ns.UI.window:IsShown() then ns.UI:Toggle() end
    end)
    shortcut("chat",190,L["Alliance chat"],L["Type /loom and your message, then press Enter. Only your guild sees /g. This button opens the chat editor."],function()
        ns.Transport:OpenChat("")
    end)
    shortcut("hub",258,L["Alliance hub"],L["Use /guildloom suite to find groups. Your permissions determine which events, polls and crafting offers you can see."],function()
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
    local c=colors.accent
    button:SetBackdropColor(c[1]*.23,c[2]*.23,c[3]*.23,1)
    button:SetBackdropBorderColor(unpack(c))
    tint(button.label,colors.text)
end

function W:Progress(colors)
    local creating=self.path=="create"
    local labels={L["Welcome"],L["Preferences"],creating and L["Create alliance"] or L["Join"],L["Quick start"]}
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
    local width=math.floor(820/#labels)
    for i,element in ipairs(self.steps) do
        element.text:SetShown(i<=#labels)
        element.line:SetShown(i<=#labels)
        if i<=#labels then
            local x=24+(i-1)*width
            anchor(element.text,x,65)
            anchor(element.line,x,91)
            element.text:SetWidth(width-8)
            element.line:SetWidth(width-8)
            element.text:SetText(labels[i])
            tint(element.text,i==current and colors.accent or i<current and colors.text or colors.muted)
            element.line:SetColorTexture(unpack(i<=current and colors.accent or colors.border))
        end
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
        self.back:Show()
        self.back:SetEnabled(true)
        self.later:Hide()
        self.done:Hide()
        self.more:Hide()
        self.next:Show()
        self.next.label:SetText(self.topic==#topics and L["Return"] or L["Next topic"])
        highlight(self.next,colors)
        highlight(self.tabs[self.topic],colors)
        for i,tip in ipairs(self.tips) do
            local copy=topics[self.topic][i+1]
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
        highlight(self.style=="modern" and self.modern or self.classic,colors)
        self.hud.label:SetText(self.showHUD and L["HUD visible"] or L["HUD hidden"])
        self.sharing.label:SetText(self.share and L["Data sharing on"] or L["Data sharing off · chat only"])
        self.disclosure:SetText(self.share and L["Authorized players can see your guild roster, including names, levels, classes, zones and status. Guildless alts share their main character. Published activities can also be shared."]
            or L["Chat still works. Your addon will not exchange rosters or activities with other players. Another guild member may still report your character in the guild roster."])
    elseif self.step=="join" then
        if a.pending then
            self.waiting=true
            v:Message(true,L["Waiting for the issuer to confirm. Keep this window open for up to one minute. Closing cancels the request."])
        elseif self.waiting then
            self.waiting=nil
            v:Message(false,a:Status())
        end
    elseif self.step=="invite" then
        highlight(self.kinds[v.kind],colors)
        self.issueHint:SetShown(v.kind=="member")
        anchor(v.panels.invite.tip,20,v.kind=="member" and 100 or 220)
    elseif self.step=="finish" then
        self.heading:SetText(ns:SafeText(ns.db.label))
        self.membership:SetText(a:Role()=="guest" and L["Guest access is limited to this character. Ask the organizer if you need more permissions."]
            or L["Access is active. Guildless alts on this WoW account, realm and faction can join automatically. Keep your saved settings private."])
        self.roster:SetEnabled(a:Can("roster"))
        self.rosterHint:SetText(not a:Can("roster") and L["This invitation does not include roster or HUD access."]
            or not ns.db.shareRoster and L["Data sharing is off. Enable it in Settings to see other guilds in the roster."]
            or not ns.db.hud and L["The HUD is hidden. Type /guildloom to open the roster or turn the HUD back on in Settings."]
            or L["Hover over the HUD for levels and zones. Click it for the roster or type /guildloom. A question mark means reports are missing."])
    end
end
