-- Explicit setup only. WoW owns the window, its saved layout and the
-- message filters. Network handles the protected channel separately.
local _,ns=...
local L=ns.L
local P={}
ns.PrivateChat=P

local groups={"GUILD","PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING",
    "WHISPER","WHISPER_INFORM","BN_WHISPER","BN_WHISPER_INFORM",
    "INSTANCE_CHAT","INSTANCE_CHAT_LEADER","CHANNEL"}

local function configure(frame,id)
    if not frame or not frame.AddMessageGroup or not frame.ContainsMessageGroup then return end
    for _,group in ipairs(groups) do
        -- Some clients fold outgoing whispers or leader chat into the base group.
        if (not ChatTypeGroup or ChatTypeGroup[group]) and not frame:ContainsMessageGroup(group) then
            frame:AddMessageGroup(group)
        end
    end
    return frame,id
end

local function prepare(state)
    if InCombatLockdown and InCombatLockdown() then return nil,L["Set up the Privat chat window after combat."] end
    for _,tab in ipairs(ns.Network:ChatTabs()) do
        if tab.title and tab.title:lower()=="privat" then
            if tab.id<=2 then return end -- Never repurpose General or the combat log.
            return configure(_G["ChatFrame"..tab.id],tab.id)
        end
    end
    if not FCF_OpenNewWindow or not FCF_UnDockFrame or not FCF_SavePositionAndDimensions or not UIParent then return end

    -- Opening a new window selects it in the dock and changes the last
    -- active edit box. Restore the user's selection after undocking it.
    state.selected=GENERAL_CHAT_DOCK and FCFDock_GetSelectedWindow and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    if ChatFrameUtil then
        state.active=ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow()
        state.editor=state.active or (ChatFrameUtil.GetLastActiveWindow and ChatFrameUtil.GetLastActiveWindow())
    end
    local frame,id=FCF_OpenNewWindow("Privat",true)
    if not frame then return nil,L["No free chat window. Close an unused chat tab and try again."] end
    id=id or frame:GetID()
    if type(id)~="number" or id<=2 or frame==DEFAULT_CHAT_FRAME or frame==COMBATLOG
        or (IsBuiltinChatWindow and IsBuiltinChatWindow(frame)) then return end
    state.created=frame
    FCF_UnDockFrame(frame)
    if frame.isDocked then return end
    frame:ClearAllPoints()
    frame:SetSize(math.min(440,math.floor(UIParent:GetWidth()*.36)),math.min(180,math.floor(UIParent:GetHeight()*.21)))
    frame:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-48,52)
    if frame.SetUserPlaced then frame:SetUserPlaced(true) end
    if FCF_SetTabPosition then FCF_SetTabPosition(frame,0) end
    if FCF_SetLocked then FCF_SetLocked(frame,false) end
    if FCF_UpdateButtonSide then FCF_UpdateButtonSide(frame) end
    FCF_SavePositionAndDimensions(frame)
    return configure(frame,id)
end

function P:Prepare()
    local state={}
    local ok,frame,id=pcall(prepare,state)
    if not ok or not frame then
        if state.created and FCF_Close then pcall(FCF_Close,state.created) end
        if not ok or not id then id=L["Could not set up Privat. Check your WoW chat settings."] end
        frame=nil
    end
    if state.created then
        if state.selected and FCF_SelectDockFrame then pcall(FCF_SelectDockFrame,state.selected) end
        if state.editor and ChatFrameUtil.SetLastActiveWindow then pcall(ChatFrameUtil.SetLastActiveWindow,state.editor) end
        if state.active and ChatFrameUtil.FocusActiveWindow then pcall(ChatFrameUtil.FocusActiveWindow) end
    end
    return frame,id
end
