-- Drive the actual START_LOOT_ROLL handler and HUD. Blizzard still owns
-- the lifetime of each popup, including its queue and confirmation dialogs.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local unpack=unpack or table.unpack
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local c=login("Mira North","Oak",nil,nil,true,nil,"Horde",nil,{region=3,pvp=true})
local ns,e,click=c.ns,c.e,c.click
assert(ns.Access:Create("Northern Lights",{"Oak","Pine"},ns.Crypto.SHA256("offline roll windows")))
local r=ns.Rolls
local native
local create=e.CreateFrame
e.CreateFrame=function(...)
    local f=create(...)
    function f:RegisterEvent(event)
        if event=="START_LOOT_ROLL" then native=self end
    end
    function f:UnregisterAllEvents() end
    return f
end
local function region(clicks,motion,...)
    local f={clicks=clicks,motion=motion,children={...},shown=true,alpha=.72,writes=0,hooks={}}
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha=a;self.writes=self.writes+1 end
    function f:GetChildren() return unpack(self.children) end
    function f:IsForbidden() return self.forbidden==true end
    function f:IsProtected() return self.protected==true end
    function f:IsMouseClickEnabled() return self.clicks end
    function f:IsMouseMotionEnabled() return self.motion end
    function f:IsMouseWheelEnabled() return self.wheel==true end
    function f:EnableMouseWheel(v) self.wheel=v;self.writes=self.writes+1 end
    function f:SetMouseClickEnabled(v) self.clicks=v;self.writes=self.writes+1 end
    function f:SetMouseMotionEnabled(v) self.motion=v;self.writes=self.writes+1 end
    function f:HookScript(key,fn)
        local old=self.hooks[key]
        self.hooks[key]=function() if old then old() end;fn(self) end
    end
    function f:reuse(id)
        self.shown=false
        if self.hooks.OnHide then self.hooks.OnHide() end
        self.rollID,self.shown=id,true
        if self.hooks.OnShow then self.hooks.OnShow() end
    end
    return f
end
local function popup(id)
    local button=region(true,true)
    local container=region(false,false,button)
    button.wheel=true
    local f=region(false,true,container)
    f.rollID,f.button,f.LootButtonContainer=id,button,container
    return f
end
local function hidden(f)
    return f.shown and f.alpha==0 and not f.clicks and not f.motion and not f.button.clicks and not f.button.motion and not f.button.wheel
end
local function restored(f)
    return f.shown and f.alpha==.72 and not f.clicks and f.motion and f.button.clicks and f.button.motion
        and f.button.wheel and not f.children[1].clicks and not f.children[1].motion
end
local a,b,d,g=popup(1),popup(2),popup(3),popup(4)
e.GroupLootFrame1,e.GroupLootFrame2,e.GroupLootFrame3,e.GroupLootFrame4=a,b,d,g
e.StaticPopup1=popup(1)
local actions,loading=0,true
function e.GetLootRollItemLink(id)
    if id~=5 or not loading then return "|cffa335ee|Hitem:19019::::::::::|h[Blade]|h|r" end
end
function e.GetLootRollItemInfo(id) return 404,"Blade",1,4,true,true,true,false,0,0,0,0,id==6 end
function e.GetLootRollTimeLeft(id) return 30000+id*1000 end
function e.RollOnLoot() actions=actions+1;return false end
local function tick()
    world.time=world.time+.25
    r:Tick(world.time)
end
local function start(id)
    native.scripts.OnEvent(native,"START_LOOT_ROLL",id,60000,100+id)
    tick()
end
assert(ns.Plugins:SetEnabled("rolls",true))
r:Demo();tick()
check(a.writes==0 and b.writes==0 and d.writes==0 and g.writes==0,"preview never conceals a real popup")
start(1)
check(hidden(a) and r.hud:IsVisible(),"matching roll keeps WoW queue alive without invisible mouse targets")
check(b.writes==0 and d.writes==0 and g.writes==0,"other IDs are untouched even for the same item")
check(e.StaticPopup1.writes==0 and actions==0,"no hidden confirmation or automatic vote")
b.protected,d.forbidden,g.button.protected=true,true,true
start(2);start(3);start(4)
check(restored(b) and restored(d) and restored(g),"protected or forbidden roots and children preserve native controls")
b.protected,d.forbidden,g.button.protected=nil,nil,nil
b:reuse(2);d:reuse(3);g:reuse(4);tick()
check(hidden(a) and hidden(b) and hidden(d) and hidden(g),"four native rolls covered by three rows and scrolling")
e.InputUtil={IsGamepadUIEnabled=function() return true end}
tick()
check(restored(a) and restored(g),"gamepad mode keeps WoW controls available")
local motion=g.button.SetMouseMotionEnabled
g.button.SetMouseMotionEnabled=function() error("protected action") end
e.InputUtil=nil;tick()
check(restored(g) and hidden(a),"failed mutation rolls back earlier changes on this popup")
g.button.SetMouseMotionEnabled=motion;tick()
click(r.hud.next)
check(r.hud.rows[3].drop.rollID==4 and hidden(a) and hidden(g),"scrolling never duplicates a reachable roll")
click(r.hud.prev)
b:reuse(95);tick()
check(restored(b) and hidden(a),"frame reuse restores the original alpha and individual mouse flags")
b:reuse(2);tick()
check(hidden(b),"a late WoW popup matches an already open roll")
local link=e.GetLootRollItemLink
e.GetLootRollItemLink=function(id) if id==2 then return "item:9" end;return link(id) end
tick()
check(restored(b) and hidden(a),"a reused roll ID cannot hide a different item")
e.GetLootRollItemLink=link
local submit=e.RollOnLoot
e.RollOnLoot=nil;tick()
check(restored(a) and restored(b),"missing vote API leaves native windows available")
e.RollOnLoot=submit;tick()
r:Open()
click(r.window.tabs.settings)
local toggle=r.window.switches.hideBlizzard
click(toggle)
check(r.db.hideBlizzard==false and restored(a) and restored(b),"settings restore native controls immediately")
click(toggle)
check(hidden(a) and hidden(b),"settings apply to rolls in progress")
r.window:Hide()
r:HideHUD();tick()
check(restored(a) and restored(b) and restored(d) and restored(g),"no suppressed rolls without a HUD")
r:DrawHUD();tick()
check(hidden(a),"fresh HUD takes over active rolls")
click(r.hud.rows[1].buttons.need);tick()
check(actions==1 and restored(a) and hidden(b),"failed native action leaves the affected roll usable in WoW")
d:reuse(5);start(5)
check(restored(d),"uncached item remains available in WoW")
loading=false;tick()
check(hidden(d),"loaded item can be handled by the overlay")
d:reuse(6);start(6)
check(restored(d),"native item data offers an extra transmog choice")
d.canTransmog=true
d:reuse(3);tick()
check(restored(d),"the WoW frame advertises transmog independently")
g:reuse(7)
g.LootButtonContainer.TransmogButton=region(true,true)
start(7)
check(restored(g),"an extra visible native choice is preserved")
g.LootButtonContainer.TransmogButton=nil
g:reuse(4);tick()
check(hidden(g),"an ordinary roll can be handled again in a reused frame")
assert(ns.Plugins:SetEnabled("rolls",false))
check(restored(b) and restored(d) and restored(g) and e.StaticPopup1.writes==0,"plugin shutdown restores all original controls")
a:reuse(1);b:reuse(2)
check(restored(a) and restored(b) and actions==1,"old popup callbacks are inert after shutdown")
print("Roll windows: "..checks.." checks passed (offline)")
