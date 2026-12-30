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
print("Native slash editor: "..checks.." checks passed")
