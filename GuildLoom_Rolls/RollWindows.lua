-- Forever reuses four mouse/keyboard slots. Hide() would free a slot and
-- run Blizzard's OnHide while the roll is still active. Leave that lifecycle
-- alone and temporarily suppress only the matching display and input.
local _,private=...
local R=private.R
if not R then return end
local unpack=unpack or table.unpack
local masked,hooks={},{}
local inputs={
    {"IsMouseClickEnabled","SetMouseClickEnabled"},
    {"IsMouseMotionEnabled","SetMouseMotionEnabled"},
    {"IsMouseWheelEnabled","EnableMouseWheel"},
}
local function readable(value)
    if issecretvalue and issecretvalue(value) then error("Restricted roll window") end
    return value
end
local function editable(frame)
    return not (frame.IsForbidden and readable(frame:IsForbidden()))
        and not (frame.IsProtected and readable(frame:IsProtected()))
end
local function collect(frame,changes)
    if not editable(frame) then return false end
    for i,api in ipairs(inputs) do
        local get,set=api[1],api[2]
        if frame[get] then
            if readable(frame[get](frame)) then
                if not frame[set] then return false end
                changes[#changes+1]={frame,get,set,true,false}
            end
        elseif i<3 then return false end
    end
    for _,child in ipairs({frame:GetChildren()}) do
        if not collect(child,changes) then return false end
    end
    return true
end
local function undo(change)
    local f,get,set,original,ours=unpack(change)
    if readable(f[get](f))==ours then f[set](f,original) end
end
local function restore(frame)
    local saved=masked[frame]
    if not saved then return end
    masked[frame]=nil
    -- A failed mutation must not prevent the remaining controls recovering.
    for i=saved.applied,1,-1 do pcall(undo,saved.changes[i]) end
    R.maskingRolls=next(masked)~=nil
end
function R:RestoreRollFrames()
    for frame in pairs(masked) do restore(frame) end
end
local function suppress(frame,d)
    local alpha=readable(frame:GetAlpha())
    if not alpha or alpha<=0 then return end
    local changes={}
    if not collect(frame,changes) then return end
    changes[#changes+1]={frame,"GetAlpha","SetAlpha",alpha,0}
    local saved={drop=d,changes=changes,applied=0}
    masked[frame],R.maskingRolls=saved,true
    for i,c in ipairs(changes) do
        saved.applied=i
        c[1][c[3]](c[1],c[5])
        if readable(c[1][c[2]](c[1]))~=c[5] then restore(frame);return end
    end
end
local function match(frame,hud)
    if not frame:IsShown() then return end
    local id=readable(frame.rollID)
    if type(id)~="number" or readable(frame.canTransmog) then return end
    local buttons=frame.LootButtonContainer
    local transmog=buttons and buttons.TransmogButton
    if transmog and readable(transmog:IsShown()) then return end
    for _,d in ipairs(hud.drops) do
        if d.rollID==id and R:CanReplaceRoll(d) then
            -- Scrollable drops have a reachable card even outside the viewport.
            if hud.limit>1 then return d end
            for _,row in ipairs(hud.rows) do
                if row.drop==d and row:IsVisible() and row.buttons.pass:IsVisible() then return d end
            end
        end
    end
end
local function onShow()
    if R.enabled and R.db and R.db.hideBlizzard~=false then R:SyncRollFrames() end
end
local function update(frame,hud)
    if not editable(frame) then restore(frame);return end
    if not hooks[frame] then
        frame:HookScript("OnHide",restore)
        frame:HookScript("OnShow",onShow)
        hooks[frame]=true
    end
    local d=match(frame,hud)
    local saved=masked[frame]
    if saved and saved.drop~=d then restore(frame) end
    if d and not masked[frame] then suppress(frame,d) end
end
local function usable(f)
    if not f or not f.drops or not f:IsVisible() or (f.GetEffectiveAlpha and readable(f:GetEffectiveAlpha())<=0)
        or (InputUtil and InputUtil.IsGamepadUIEnabled and readable(InputUtil.IsGamepadUIEnabled())) then return false end
    for _,d in ipairs(f.drops) do
        if d.rollID and not d.master and not d.demo and not d.reason then return true end
    end
    return false
end
function R:SyncRollFrames()
    local f=self.hud
    local ok,visible=pcall(usable,f)
    if not ok or not visible or not self:Active() or self.db.hideBlizzard==false then
        self:RestoreRollFrames()
        return
    end
    for i=1,4 do
        local frame=_G["GroupLootFrame"..i]
        if frame and not pcall(update,frame,f) then restore(frame) end
    end
end
