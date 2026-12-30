-- Simulate Forever build 71619. ParseText clears the slash editor on return,
-- SendMessage clears it again, and OpenChat applies its text in OnUpdate.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function client(locale)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","stories",nil,nil,true,locale,"Horde",nil,{region=3,pvp=true})
    local ns,e=c.ns,c.e
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline chat fixture")))
    local frame=e.DEFAULT_CHAT_FRAME
    local callbacks,active,box={},nil,{}
    local opens,sends=0,0
    e.C_Timer.After=function(delay,fn)
        if delay==0 then callbacks[#callbacks+1]=fn end
    end
    e.ChatFrameUtil.GetActiveWindow=function() return active end
    e.ChatFrameUtil.OpenChat=function(text,target)
        check(target==frame,"chosen native editor")
        opens=opens+1
        active=box;box.shown=true;box.pending=text
        return box
    end
    e.C_ChatInfo.SendChatMessage=function() sends=sends+1 end
    local function step()
        local ready=callbacks;callbacks={}
        for _,fn in ipairs(ready) do fn() end
        if box.shown and box.pending then
            local id,text=box.pending:match("^/(%d+) (.*)$")
            box.pending=nil
            box.channel,box.value=tonumber(id),text
        end
    end
    local function clear()
        active=nil;box.shown=false;box.value=""
    end
    local function slash(handler,text)
        active=box;box.shown=true;box.value=text
        e.SlashCmdList[handler](text,box)
        clear();clear()
    end
    check(ns.ChatGuard:Ready("all") and not next(ns.Transport.peers),"channel is ready before any peer has been discovered")
    check(e.SLASH_GUILDLOOMCHAT1=="/loom" and e.SLASH_GUILDLOOMCHAT2=="/bund","both aliases share one handler")
    slash("GUILDLOOMCHAT","Test")
    step()
    check(box.shown and active==box and box.channel==7 and box.value=="Test","/bund Test survives native slash cleanup")
    check(opens==1 and sends==0,"one draft opens without automatic delivery")
    slash("GUILDLOOMCHAT","")
    step()
    check(box.shown and box.channel==7 and box.value=="","bare command opens the correct empty channel")
    slash("GUILDLOOMCHAT","First")
    slash("GUILDLOOMCHAT","Second 👍")
    step()
    check(opens==3 and box.value=="Second :thumbs_up:","only the latest request opens with emoji encoded once")
    slash("GUILDLOOMCHAT","Saved")
    local whisper={value="Unrelated conversation"}
    active=whisper
    step()
    check(active==whisper and whisper.value=="Unrelated conversation" and opens==3,"pending slash cannot take over another edit box")
    check(ns.Transport.pendingChat and ns.Transport.pendingChat.expired,"interrupted draft waits for manual recovery")
    slash("GUILDLOOMCHAT","")
    step()
    check(box.shown and box.value=="Saved" and not ns.Transport.pendingChat,"bare command recovers an interrupted draft")
    clear()
    check(ns.Transport:OpenChat("Button") and active==box,"explicit roster button still opens immediately")
    step()
    check(box.value=="Button" and sends==0,"the player controls sending")
    for _,handler in ipairs({"GUILDLOOMGROUP","GUILDLOOMTRADE"}) do
        slash(handler,"Topic")
        step()
        check(box.shown and box.value=="Topic" and box.channel==7,"topic command survives cleanup")
    end
    local before=opens
    slash("GUILDLOOMCHAT","Old profile")
    ns.Access:Leave()
    step()
    check(not active and opens==before and not ns.Transport.pendingChat and sends==0,"leaving cancels a scheduled editor")
end
client("enUS")
client("deDE")
do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local env={region=3,pvp=true}
    local sender=login("Mira North","stories",nil,nil,false,"enUS","Horde",nil,env)
    local reader=login("Mira South","ZDF Fernsehgarten",nil,nil,false,"deDE","Horde",nil,env)
    local function tab(c)
        local f=c.e.DEFAULT_CHAT_FRAME
        f.channelList={"General"}
        f.adds=0
        function f:AddChannel(name)
            self.adds=self.adds+1
            table.insert(self.channelList,name)
        end
        return f
    end
    local first,second=tab(sender),tab(reader)
    local ns=sender.ns
    assert(ns.Access:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("offline tab fixture")))
    local roster=reader.e.C_ChatInfo.GetChannelRosterInfo
    reader.e.C_ChatInfo.GetChannelRosterInfo=function() end
    assert(reader.ns.Access:Join(assert(ns.Access:Invite("member"))))
    check(second.adds==0 and not reader.ns.ChatGuard:Ready("all"),"delayed channel metadata does not grant early access")
    reader.e.C_ChatInfo.GetChannelRosterInfo=roster
    world:Advance(3)
    reader:event("CHANNEL_ROSTER_UPDATE")
    check(reader.ns.ChatGuard:Ready("all") and second.channelList[2]==sender.channel,"late join attaches the receiving tab")
    reader:event("UPDATE_CHAT_WINDOWS")
    reader:event("CHANNEL_COUNT_UPDATE")
    check(first.adds==1 and second.adds==1,"repeated events do not duplicate subscriptions")
    second.channelList[2]=nil
    reader:event("UPDATE_CHAT_WINDOWS")
    check(second.adds==2 and second.channelList[2]==reader.channel and second.channelList[1]=="General","same-tab rebuild restores only the protected room")
    second.channelList[2]=reader.channel:lower()
    reader:event("UPDATE_CHAT_WINDOWS")
    check(second.adds==2,"normalized channel casing does not create duplicates")
    local deferred
    sender.e.C_Timer.After=function(delay,fn) if delay==0 then deferred=fn end end
    sender.e.SlashCmdList.GUILDLOOMCHAT("Hello")
    check(deferred and not sender.editor,"native editor waits for command cleanup")
    deferred()
    check(sender.editor=="/7 Hello" and #reader.ns.Activities:History("all")==0,"draft is private until Enter")
    -- Simulate WoW accepting the player's Enter and delivering the message.
    local channel,text=sender.editor:match("^/(%d+) (.+)$")
    check(sender.pw==reader.pw and reader.channel==sender.channel and tonumber(channel)==sender.e.GetChannelName(sender.channel),
        "both clients use the same keyed room")
    reader:event("CHAT_MSG_CHANNEL",text,sender.full,nil,nil,nil,nil,nil,7,reader.channel)
    local messages=reader.ns.Activities:History("all")
    check(#messages==1 and messages[1].text=="Hello" and messages[1].name==sender.full,"the other guild sees the confirmed network message once")
end
print("Native slash editor: "..checks.." checks passed")
