-- Integration across the native checkbox, temporary rooms, chat layouts and alt logins.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function windows(c)
    local e=c.e
    e.NUM_CHAT_WINDOWS=6
    e.GetChatWindowInfo=function(id)
        local f=e["ChatFrame"..id]
        if f then return f.title,nil,nil,nil,nil,nil,f.shown,nil,f.isDocked end
    end
    e.hooksecurefunc=function(f,key,cb)
        local prior=f[key]
        f.hooks=(f.hooks or 0)+1
        f[key]=function(...) prior(...);cb(...) end
    end
    local function add(id,name)
        local f={title=name,shown=true,channelList={},groups={},adds=0}
        function f:GetID() return id end
        function f:ContainsMessageGroup(group) return self.groups[group] end
        function f:AddMessageGroup(group) assert(not self.groups[group]);self.groups[group]=true end
        function f:AddChannel(channel)
            if self.refuse then return end
            self.adds=self.adds+1
            self.channelList[#self.channelList+1]=channel
        end
        function f:RemoveChannel(channel)
            for i=#self.channelList,1,-1 do
                if self.channelList[i]==channel then table.remove(self.channelList,i) end
            end
        end
        function f:SetChannelEnabled(channel,on)
            if on then self:AddChannel(channel) else self:RemoveChannel(channel) end
        end
        function f:count(channel)
            local n=0
            for _,value in pairs(self.channelList) do if value==channel then n=n+1 end end
            return n
        end
        function f:AddMessage() end
        function f:ClearAllPoints() self.moved=true end
        function f:SetSize(w,h) self.width,self.height=w,h end
        function f:SetPoint(point) self.position=point end
        e["ChatFrame"..id]=f
        return f
    end
    e.DEFAULT_CHAT_FRAME=add(1,"General")
    e.DEFAULT_CHAT_FRAME:AddChannel("Trade")
    add(2,"Combat Log")
    e.COMBATLOG=e.ChatFrame2
    e.FCF_OpenNewWindow=function(name,noDefaults)
        assert(noDefaults and name=="Privat" and not e.ChatFrame4)
        local f=add(4,name)
        f.isDocked,f.shown=true,false -- inactive tabs stay in the dock
        return f,4
    end
    e.FCF_UnDockFrame=function(f) f.isDocked=nil end
    e.FCF_SavePositionAndDimensions=function(f) f.saved=true end
    return e.DEFAULT_CHAT_FRAME,add
end
for _,locale in ipairs({"enUS","deDE"}) do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",nil,nil,true,locale)
    local general,add=windows(c)
    local ns,e=c.ns,c.e
    local separate=add(3,"Guild & Party")
    local special=add(6,"Transcription")
    e.IsBuiltinChatWindow=function(f) return f==special or f==general or f==e.COMBATLOG end
    check(#ns.Network:ChatTabs()==3,"exclude the combat log and transcription windows, keep General")
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline multi-window setup")))
    local channel=c.channel
    check(general:count(channel)==1 and not e.ChatFrame4,"no automatic changes to the layout before setup")
    local joins=c.joins
    e.SlashCmdList.GUILDLOOM(locale=="deDE" and "privat" or "private")
    local target=e.ChatFrame4
    check(target and target.isDocked and not target.shown and not target.saved and not target.moved
        and not target.position and not target.width,"command keeps the native tab docked and its layout untouched")
    check(target.groups.GUILD and target.groups.RAID and target.groups.PARTY and target.groups.WHISPER
        and target.groups.CHANNEL,"configure social groups on the inactive tab")
    check(ns.Network:ChatFrame()==target and target:count(channel)==1 and general:count(channel)==0
        and general:count("Trade")==1 and c.joins==joins,"move the joined channel without touching ordinary subscriptions")
    e.SlashCmdList.GUILDLOOM("diagnose")
    local p=ns.NetworkUI.panels.diagnose
    c.click(p.private)
    check(ns.Network:ChatFrame()==target and target.isDocked and not target.shown and target.adds==1
        and p.tab.label:GetText():find("Privat"),"button reuses an inactive tab without selecting it")
    c.click(p.tab)
    check(ns.Network:ChatFrame()==general and general:count(channel)==1 and target:count(channel)==0,
        "the regular selector can switch back to General")
    c.click(p.private)
    check(ns.Network:ChatFrame()==target and target:count(channel)==1 and p.tab.label:GetText():find("Privat"),
        "return to the private tab without creating another one")
    separate:SetChannelEnabled("General",true)
    check(not next(ns.db.chatCopies),"ignore unrelated native checkbox changes")
    separate:SetChannelEnabled(channel,true)
    check(ns.db.chatCopies[3]=="Guild & Party","remember a manually selected extra window")
    separate:RemoveChannel(channel)
    target:RemoveChannel(channel)
    c:event("UPDATE_CHAT_WINDOWS");c:event("CHANNEL_UI_UPDATE")
    check(separate.groups.CHANNEL,"a guild-only frame also receives channel events")
    check(separate:count(channel)==1 and target:count(channel)==1 and separate.hooks==1 and target.hooks==1,
        "rebuilding the same windows causes no duplicate routes or hooks")
    target:RemoveChannel(channel)
    world:Advance(6)
    check(target:count(channel)==1,"a silent rebuild is repaired")
    general:AddChannel(channel)
    c:event("CHANNEL_COUNT_UPDATE")
    check(general:count(channel)==0 and general:count("Trade")==1,"remove only the auto-added GuildLoom channel")
    local alt=login("Mira West",nil,c:logout(),nil,true,locale)
    local main,create=windows(alt)
    local wrong=create(4,"Unrelated")
    local other=create(5,"Guild & Party")
    alt:event("UPDATE_CHAT_WINDOWS")
    local a=alt.ns.Network
    check(a:ChatFrame()==main and main:count(channel)==1 and wrong:count(channel)==0 and other:count(channel)==1,
        "late target falls back safely, extra window restored by title on an alt")
    local new=create(3,"Privat")
    new.isDocked,new.shown=true,false
    new.refuse=true
    alt:event("UPDATE_CHAT_WINDOWS")
    check(main:count(channel)==1,"failed subscription keeps the working fallback")
    new.refuse=nil
    new.groups.CHANNEL=nil
    local subscribe=new.AddMessageGroup
    new.AddMessageGroup=function() end
    alt:event("UPDATE_CHAT_WINDOWS")
    check(main:count(channel)==1,"a missing event subscription keeps the working fallback")
    new.AddMessageGroup=subscribe
    alt:event("UPDATE_CHAT_WINDOWS")
    check(a:ChatFrame()==new and new:count(channel)==1 and main:count(channel)==0 and wrong:count(channel)==0,
        "return to the inactive docked tab even if its old slot was recycled")
    other:SetChannelEnabled(channel,false)
    alt:event("UPDATE_CHAT_WINDOWS")
    check(other:count(channel)==0 and not next(alt.ns.db.chatCopies),"native uncheck removes a secondary preference")
    main:SetChannelEnabled(channel,true)
    alt:event("UPDATE_CHAT_WINDOWS")
    check(main:count(channel)==1 and new:count(channel)==1,"native main window copy is respected")
    new:SetChannelEnabled(channel,false)
    alt:event("UPDATE_CHAT_WINDOWS")
    check(a:ChatFrame()==main and main:count(channel)==1 and new:count(channel)==0,"promote a remaining window")
    local id=alt.ns.db.chatTab
    alt.e.InCombatLockdown=function() return true end
    alt.e.SlashCmdList.GUILDLOOM("privat")
    check(alt.ns.db.chatTab==id and a:ChatFrame()==main,"failed setup keeps the previous route")
end
print("Chat window routing: "..checks.." checks passed (offline)")
