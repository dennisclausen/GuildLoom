-- Simulate native chat creation. The addon must never manage positioning
-- on login or clear the user's existing messages or subscriptions.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function fixture()
    local env={}
    env._G=env
    setmetatable(env,{__index=_G})
    local ns={L=setmetatable({},{__index=function(_,key) return key end}),Network={}}
    local state={tabs={{id=0},{id=1,title="General"},{id=2,title="Combat Log"}},opens=0,adds=0}
    function ns.Network:ChatTabs() return state.tabs end
    local function frame(id)
        local f={groups={},isDocked=true}
        function f:GetID() return id end
        function f:ContainsMessageGroup(group) return self.groups[group] end
        function f:AddMessageGroup(group)
            assert(not self.groups[group])
            self.groups[group]=true
            state.adds=state.adds+1
        end
        function f:ClearAllPoints() self.moved=true end
        function f:SetSize(w,h) self.width,self.height=w,h end
        function f:SetPoint(point,parent,relative,x,y)
            assert(parent==env.UIParent and point==relative and x<0 and y>0)
            self.point=point
        end
        function f:SetUserPlaced(v) self.placed=v end
        env["ChatFrame"..id]=f
        return f
    end
    env.DEFAULT_CHAT_FRAME=frame(1)
    env.COMBATLOG=frame(2)
    state.original=frame(3)
    state.tabs[4]={id=3,title="Party"}
    state.selected=state.original
    state.draft={text="unfinished"}
    state.editor=state.draft
    env.InCombatLockdown=function() return state.combat end
    env.GENERAL_CHAT_DOCK={}
    env.FCFDock_GetSelectedWindow=function() return state.selected end
    env.FCF_SelectDockFrame=function(f) state.selected=f end
    env.ChatFrameUtil={
        GetActiveWindow=function() return state.editor end,
        SetLastActiveWindow=function(v) state.editor=v end,
        FocusActiveWindow=function() state.focus=state.editor end,
    }
    env.UIParent={GetWidth=function() return 1280 end,GetHeight=function() return 720 end}
    env.FCF_OpenNewWindow=function(title,noDefaultChannels)
        assert(title=="Privat" and noDefaultChannels==true)
        state.opens=state.opens+1
        if state.full then return end
        state.tabs[5]={id=4,title=title}
        state.selected,state.editor=frame(4),{}
        return state.selected,4
    end
    env.FCF_UnDockFrame=function(f) f.isDocked=nil;state.selected=env.DEFAULT_CHAT_FRAME end
    env.FCF_SetTabPosition=function(f,x) f.tab=x end
    env.FCF_SetLocked=function(f,v) f.locked=v end
    env.FCF_SavePositionAndDimensions=function(f) state.saved=f end
    env.FCF_Close=function(f) state.closed=f end
    local path="GuildLoom/PrivateChat.lua"
    local load=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
    load("GuildLoom",ns)
    return ns.PrivateChat,state,env
end
do
    local p,s,e=fixture()
    check(s.opens==0 and s.adds==0,"loading the module makes no changes")
    local f,id=p:Prepare()
    check(f==e.ChatFrame4 and id==4 and not f.isDocked and f.locked==false,"create and undock one movable window")
    check(s.saved==f and f.placed and f.point=="BOTTOMRIGHT" and f.tab==0 and f.width>0 and f.height>0,
        "save the bottom-right frame and anchor the tab to it")
    check(s.selected==s.original and s.editor==s.draft and s.focus==s.draft and s.draft.text=="unfinished",
        "restore original dock selection and editor")
    check(not s.original.moved and not next(s.original.groups) and not next(e.ChatFrame1.groups)
        and not next(e.ChatFrame2.groups),"leave unrelated chat frames alone")
    for _,k in ipairs({"GUILD","PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING",
        "WHISPER","BN_WHISPER","INSTANCE_CHAT","INSTANCE_CHAT_LEADER","CHANNEL"}) do
        check(f.groups[k],"include "..k)
    end
    check(not f.groups.SAY and not f.groups.YELL and not f.groups.OFFICER,"no unrelated subscriptions")
    s.saved=nil
    f.point="TOPLEFT"
    local adds=s.adds
    check(p:Prepare()==f and s.opens==1 and s.adds==adds and not s.saved and f.point=="TOPLEFT",
        "running setup twice keeps the player's later layout")
end
do
    local p,s,e=fixture()
    s.tabs[4].title="privat"
    s.original.groups={SAY=true,GUILD=true}
    e.FCF_OpenNewWindow=false
    e.ChatTypeGroup={GUILD={},WHISPER={},CHANNEL={}}
    local f,id=p:Prepare()
    check(f==s.original and id==3 and f.isDocked and not f.moved and not s.saved,"reuse a docked window without moving")
    check(s.adds==2 and f.groups.SAY and f.groups.GUILD and f.groups.WHISPER and f.groups.CHANNEL,
        "only add missing supported groups")
end
do
    local p,s,e=fixture()
    s.combat=true
    local f,msg=p:Prepare()
    check(not f and msg:find("combat") and s.opens==0,"combat defers setup")
    s.combat=false;s.full=true
    f,msg=p:Prepare()
    check(not f and msg:find("No free") and not s.closed,"no slots leaves existing windows intact")
    s.full=false
    e.FCF_SavePositionAndDimensions=false
    f,msg=p:Prepare()
    check(not f and msg and s.opens==1,"missing layout API prevents creation")
    e.FCF_SavePositionAndDimensions=function() error("simulated failure") end
    f,msg=p:Prepare()
    check(not f and msg:find("Could not") and s.closed==e.ChatFrame4 and s.selected==s.original and s.editor==s.draft,
        "native failure closes only the new frame and restores selection")
end
print("Private chat: "..checks.." checks passed (offline)")
