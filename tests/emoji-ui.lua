-- Run inside the shared UI fixture. No Blizzard code or live chat required.
local ns,check,object=...
local e=ns.Emoji
local access,guard=ns.Access,ns.ChatGuard
local oldOpen,oldPrint=ns.Transport.OpenChat,ns.Print
local draft,notice,active
local allowed,locked=true,false
-- Keep the same character and membership as the other UI callbacks.
ns.Access=setmetatable({Active=function() return allowed and access:Active() end,
    Can=function(_,category) return allowed and access:Can(category) end},{__index=access})
ns.ChatGuard={
    IsLocked=function() return locked end,
    JoinedRoom=function(_,id) return id==7 and "all" or id==8 and "trade" or nil end
}
ns.Transport.OpenChat=function(_,code) draft=code;return true end
ns.Print=function(_,text) notice=text end
ChatFrameUtil.GetActiveWindow=function() return active end
local function click(b) b.scripts.OnClick(b) end
check(#e.entries==32,"32 available emoji")
for _,style in ipairs({"modern","classic"}) do
    ns.db.style=style
    ns.UI:Refresh()
    click(ns.UI.window.emoji)
    local f=e.picker
    check(f:IsShown() and #f.buttons==32 and f.hint:GetStringHeight()<=f.hint.height,style.." complete picker")
    local seen={}
    for i,b in ipairs(f.buttons) do
        b.scripts.OnEnter(b)
        local entry=e.entries[i]
        check(f.code:GetText()==entry.code and entry.icon==e:Render(entry.code) and not seen[entry.icon],
            style.." picker and chat agree on "..entry.code)
        check(b.point[4]+b.width<=f.width and -b.point[5]+b.height<199 and b.label:GetText():find(":26:26:",1,true),
            style.." icon within grid "..i)
        seen[entry.icon]=true
        b.scripts.OnLeave(b)
    end
    click(f.buttons[17])
    check(draft==":heart:" and not f:IsShown(),style.." new network draft contains only text")
    draft=nil
end
ns.db.style="modern"
ns.UI:Refresh()
e:Toggle()
ns.Transport.pendingChat={text="kept"}
click(e.picker.buttons[1])
check(not draft and notice and ns.Transport.pendingChat.text=="kept","do not overwrite a queued draft")
ns.Transport.pendingChat=nil

local box=object("EditBox",UIParent)
function box:GetChatType() return self.chatType end
function box:GetChannelTarget() return self.id end
function box:HasFocus() return true end
function box:GetRight() return self.right end
function box:GetVisibleTextByteLimit() return 255 end
function box:Insert(str)
    local text=self:GetText()
    self:SetText(text:sub(1,self.caret)..str..text:sub(self.caret+1))
    self.caret=self.caret+#str
end
active=box
box.chatType,box.id,box.caret,box.right="CHANNEL",7,3,200
box:SetText("GG friends!")
do
    local after,delayed=C_Timer.After
    C_Timer.After=function(_,callback) delayed=callback end
    e:OnDraft(box,7)
    e:Close()
    delayed()
    check(not e.shortcut and not e.editor,"a delayed parse callback cannot restore a cancelled emoji shortcut")
    C_Timer.After=after
end
e:OnDraft(box,7)
check(e.shortcut:IsShown() and e.shortcut.point[1]=="LEFT","draft shortcut fits to the right of the editor")
click(e.shortcut)
click(e.picker.buttons[25])
click(e.picker.buttons[3])
check(box:GetText()=="GG :fire::joy:friends!" and not draft,"two clicks insert at the caret and preserve the rest")
box.chatType="WHISPER"
click(e.picker.buttons[1])
check(box:GetText()=="GG :fire::joy:friends!" and not draft,"switching to a whisper blocks insertion")
e.shortcut.scripts.OnUpdate(e.shortcut,0.11)
check(not e.shortcut:IsShown() and not e.picker:IsShown(),"chat switch hides both controls")
box.chatType,box.id,box.right="CHANNEL",8,1910
e:OnDraft(box,8)
check(e.shortcut.point[1]=="BOTTOMRIGHT","right-aligned draft keeps the button above the input")
click(e.shortcut)
local full=string.rep("ä",126)
box:SetText(full)
click(e.picker.buttons[1])
check(box:GetText()==full and notice==ns.L["There is not enough room in this chat draft."],"full UTF-8 draft is unchanged")
box:SetText("WTS")
box.caret=3
box.setText=1
click(e.picker.buttons[1])
check(box:GetText()=="WTS","wait for WoW to parse the channel")
box.setText=0
box.id=7
click(e.picker.buttons[1])
check(box:GetText()=="WTS","another GuildLoom room cannot inherit a pending click")
box.id=8
locked=true
click(e.picker.buttons[1])
check(box:GetText()=="WTS","lockdown prevents editing")
locked=false
click(e.picker.buttons[1])
check(box:GetText()=="WTS:smile:","insert in the trade channel")
active=nil
click(e.picker.buttons[1])
check(not draft and box:GetText()=="WTS:smile:","lost focus does not redirect into network chat")
e:Close()
allowed=false
e:Toggle()
check(not e.picker:IsShown(),"picker requires access")
ns.Access,ns.ChatGuard=access,guard
ns.Transport.OpenChat,ns.Print=oldOpen,oldPrint
ChatFrameUtil.GetActiveWindow=nil
