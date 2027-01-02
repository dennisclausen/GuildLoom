-- Exercise the real plugin lifecycle, shared widget toolkit and HUD controls.
-- Replace the sorted drop list so pointer races are deterministic.
local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
local function run(theme,locale)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local style=theme=="classic" and "classic" or "modern"
    local c=login("Mira North","Oak",{GuildLoomDB={style=style}},nil,true,locale,"Horde",nil,{region=3,pvp=true})
    local ns,e,click=c.ns,c.e,c.click
    assert(ns.Access:Create("Northern Lights",{"Oak","Pine"},ns.Crypto.SHA256("offline roll overlay")))
    local r=ns.Rolls
    check(not r:Active() and not r.hud,"No roll overlay or frames before opt-in")
    assert(ns.Plugins:SetEnabled("rolls",true))
    ns.db.style,ns.db.theme=style,theme
    local sounds,casts,opened=0,0,0
    e.SOUNDKIT={RAID_WARNING=765}
    e.PlaySound=function(id,channel) if id==765 and channel=="SFX" then sounds=sounds+1 end end
    local tip={lines={}}
    function tip:SetOwner(b) self.owner=b;self.lines={} end
    function tip:IsOwned(b) return b==self.owner end
    function tip:SetText(value) self.lines[1]=value end
    function tip:SetHyperlink(link) self.link=link end
    function tip:AddLine(value) self.lines[#self.lines+1]=value end
    function tip:Show() self.shown=true end
    function tip:Hide() self.shown=false end
    e.GameTooltip=tip
    local function drop(n,seconds)
        return {key="drop"..n,rollID=n,item="Blade "..n,itemID=100+n,quality=4,icon=200+n,amount=3,
            canNeed=true,canGreed=true,canDE=true,started=world.time,ends=world.time+seconds,
            link="item:"..(100+n),bop=true,source="Garr",votes={mia={name="Mia",choice="need",roll=92}},
            insight={label="BiS #1",bis=true,summary="1 in 2",lines={"Priority 1"}}}
    end
    local a,b,d,g=drop(1,30),drop(2,32),drop(3,34),drop(4,36)
    b.canDE,b.canNeed=false,false
    d.master,d.rollID=true,nil
    local list={a,b}
    function r:VisibleDrops() return list end
    function r:Choose(item,choice) casts=casts+1;item.picked=choice;return true end
    function r:Open() opened=opened+1 end
    r.db.warning,r.db.sound,r.db.locked=10,true,false
    r:DrawHUD()
    local f=assert(r.hud)
    local p=ns.UI.Widgets.theme()
    local first,second,third=f.rows[1],f.rows[2],f.rows[3]
    local need=first.buttons.need
    check(f:IsVisible() and #f.rows==3 and not third:IsVisible() and f.loomPalette==p,"Compact, themed overlay")
    check(first.texture.texture==201 and first.amount:GetText()=="3" and first.title:GetText()==a.item,"Icon, quantity and item")
    check(first.tag:GetText()=="BiS" and first.context:GetText():find("1 in 2",1,true),"Priority and estimated chances")
    check(first.time:GetText()=="0:30" and first.fill:GetWidth()==306,"Initial countdown")
    check(first.spark:IsShown()==(style=="modern") and first.tip:IsShown()==(style=="modern")
        and f.wash:IsShown()==(style=="modern"),"Modern countdown highlights stay out of Classic")
    check(need.label:GetText():find("1",1,true) and not second.buttons.need:IsEnabled() and not second.buttons.de:IsVisible(),"Vote count and eligible actions")
    first.item.scripts.OnEnter(first.item)
    local text=table.concat(tip.lines," ")
    check(tip.link==a.link and text:find("Mia (92)",1,true) and text:find("Priority 1",1,true),"Item tooltip with individual roll and context")
    list={d,a,b}
    r:DrawHUD()
    check(first.drop==a and second.drop==b and third.drop==d,"No moving targets or duplicate items while hovering")
    check(not third.buttons.need:IsVisible() and third.result:IsVisible(),"Master loot is view-only")
    tip.owner={}
    first.item.scripts.OnLeave(first.item)
    check(tip.shown,"Does not dismiss another addon's tooltip")
    r:TickHUD(world.time)
    check(first.drop==d and second.drop==a,"Sort order resumes after leaving")
    check((first:GetHeight()<second:GetHeight())==(style=="modern") and not first.spark:IsShown()
        and first.track:IsShown()==(style=="classic"),"Only modern read-only rows collapse and omit the time track")
    if style=="modern" then
        local compact=f:GetHeight()
        second.scripts.OnEnter(second)
        ns.db.style="classic";r:DrawHUD()
        check(f:GetHeight()==compact and not f.wash:IsShown() and not second.tip:IsShown(),
            "An earlier result cannot move a hovered target during a theme change")
        second.scripts.OnLeave(second);r:TickHUD(world.time)
        check(f:GetHeight()==compact+15,"Classic spacing returns after the pointer exits")
        ns.db.style=style;r:DrawHUD()
    end
    list={a,b,d,g}
    r:DrawHUD()
    check(f.next:IsVisible() and f.next:IsEnabled() and not f.prev:IsEnabled(),"Overflow controls")
    need.scripts.OnMouseDown(need)
    f.scripts.OnMouseWheel(f,-1)
    check(first.drop==b and third.drop==g and not f.next:IsEnabled(),"Mouse wheel shows remaining items")
    click(f.prev)
    need.scripts.OnMouseDown(need)
    list={g,b,d}
    r:DrawHUD()
    click(need)
    check(casts==0,"A mouse press cannot submit for a replacement item")
    first.scripts.OnEnter(first)
    list={a,b,d}
    r:DrawHUD()
    need.scripts.OnClick(need)
    check(not first:IsVisible() and casts==0,"Removed drops leave no clickable target")
    first.scripts.OnLeave(first)
    r:TickHUD(world.time)
    check(first.drop==a,"Gap reclaimed on exit")
    if style=="modern" then
        local expanded=f:GetHeight()
        second.scripts.OnEnter(second)
        a.winner="Mia"
        r:DrawHUD()
        check(f:GetHeight()==expanded and first.result:IsVisible() and second.drop==b and not first.track:IsShown(),
            "Finishing the top roll keeps the next action under the pointer")
        second.scripts.OnLeave(second);r:TickHUD(world.time)
        check(f:GetHeight()==expanded-15 and first.mark:IsVisible(),"Result compacts after the pointer leaves")
        a.winner=nil;r:DrawHUD()
    end
    world.time=world.time+23
    r:TickHUD(world.time)
    local alpha=first.fill.alpha
    r:TickHUD(world.time+.2)
    check(sounds==1 and first.fill:GetWidth()<90 and first.fill.alpha~=alpha,"Pulse and one reminder for simultaneous warnings")
    click(need)
    check(casts==1 and a.picked=="need" and not first.buttons.pass:IsEnabled(),"Explicit, single choice")
    click(second.buttons.greed)
    check(casts==2 and b.picked=="greed","Greed on an eligible drop")
    g.started,g.ends=world.time,world.time+4
    g.demo=true
    list={g,a,b,d}
    r:DrawHUD();r:TickHUD(world.time)
    check(sounds==1,"No demo, answered or master loot warning")
    click(first.buttons.pass)
    check(casts==3 and g.picked=="pass","Pass forwarded to the model")
    g.winner,g.reason="Mia","won"
    r:DrawHUD()
    check(first.result:IsVisible() and first.result:GetText():find("Mia",1,true) and not first.buttons.pass:IsVisible(),"Result replaces choices")
    r.db.sound=false
    local late=drop(5,2)
    list={late}
    r:DrawHUD();r:TickHUD(world.time)
    check(sounds==1,"Muted reminders")
    world.time=world.time+3
    r:TickHUD(world.time)
    need.scripts.OnClick(need)
    check(casts==3 and first.result:IsVisible(),"Expired roll is inert even before model cleanup")
    click(f.report)
    check(opened==1,"History shortcut")
    f.GetLeft=function() return 100 end
    f.GetTop=function() return 500 end
    f.scripts.OnDragStart(f);f.scripts.OnDragStop(f)
    check(r.db.position and r.db.position.x>0 and r.db.position.y>0,"Drag persists relative screen position")
    click(f.lock);f.scripts.OnDragStart(f)
    check(r.db.locked and not f.dragging,"Lock prevents dragging")
    click(f.reset)
    check(not r.db.position,"Reset clears saved anchor")
    e.UIParent:SetSize(400,265)
    r.db.scale=1.2
    r:DrawHUD()
    check(f:GetWidth()*f.scale<=400 and f:GetHeight()*f.scale<=265,"Fits small screens")
    list={}
    r:DrawHUD()
    check(not f:IsVisible() and not first.drop,"Idle HUD retains no active target")
    list={drop(6,5)}
    r.db.sound=true
    r:DrawHUD()
    assert(ns.Plugins:SetEnabled("rolls",false))
    r:DrawHUD();r:TickHUD(world.time);need.scripts.OnClick(need)
    check(not f:IsVisible() and sounds==1 and casts==3,"Disabled plugin stays silent and cannot act")
end
run("horizon","enUS")
run("ember","deDE")
run("obsidian","enUS")
run("classic","deDE")
-- Exercise the unstubbed model as well. A real drop can displace the demo
-- between mouse down and mouse up. Native confirmations can be cancelled.
do
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local c=login("Mira North","Oak",nil,nil,true,"enUS","Horde",nil,{region=3,pvp=true})
    local ns,r=c.ns,c.ns.Rolls
    assert(ns.Access:Create("Northern Lights",{"Oak","Pine"},ns.Crypto.SHA256("offline roll preview")))
    assert(ns.Plugins:SetEnabled("rolls",true))
    local sent=0
    function r:NativeRoll() sent=sent+1;return true end
    r:Demo()
    local f=assert(r.hud)
    local first=f.rows[1]
    f.hovered=true
    c.click(first.buttons.need)
    check(first.result:IsVisible() and sent==0 and #r:LocalRows()==0,"Preview simulates a win without real rolls or history")
    r:Demo()
    local b=first.buttons.greed
    b.scripts.OnMouseDown(b)
    local real=assert(r:Drop({key="live",rollID=9,itemID=24,item="Band",canNeed=true,canGreed=true,ends=world.time+20}))
    check(first:IsVisible() and first.drop==real and not f.rows[2]:IsVisible(),"Real loot immediately displaces the demo")
    c.click(b)
    check(sent==0,"A held preview click never casts a real roll")
    c.click(b)
    check(sent==1 and not b:IsEnabled() and not real.picked,"Pending confirmation does not invent a vote")
    world.time=world.time+3
    r:Tick(world.time)
    check(b:IsEnabled() and sent==1,"Cancelled confirmation allows retry without an automatic action")
    r:Vote(real,c.full,"greed",67)
    r:Finish(real,c.full,"won")
    r:Refresh()
    check(first.result:GetText():find("67",1,true) and #r:LocalRows()==1,"Confirmed winning roll appears in the strip and journal")
    world.time=world.time+8
    r:Tick(world.time)
    check(not f:IsVisible(),"Result strip expires on the model clock")
end
print("Roll HUD: "..checks.." checks passed (offline)")
