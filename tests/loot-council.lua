-- Contract tests for RCLootCouncil 3.26.4-forever. Use the actual GuildLoom
-- plugin lifecycle with isolated WoW, AceEvent and data-service boundaries.
local checks=0
local function check(value,label)
    checks=checks+1
    assert(value,label)
end
local env=setmetatable({},{__index=_G})
env._G=env
env.GameTooltip,env.ItemRefTooltip,env.TooltipDataProcessor={},{},{}
local ns={L=setmetatable({},{__index=function(_,key) return key end})}
local function load(name)
    local addon=name=="BiS" and "GuildLoom_BiS" or name=="LootCouncil" and "GuildLoom_Loot" or "GuildLoom"
    local path=addon.."/"..name..".lua"
    local chunk
    if setfenv then chunk=setfenv(assert(loadfile(path)),env)
    else chunk=assert(loadfile(path,"t",env)) end
    chunk(addon,ns)
end
local clock,player,guild=1799630000,"Mira North","stories"
local secret={}
env.issecretvalue=function(x) return x==secret end
env.RegionalUniqueNamesEnabled=function() return true end
env.GetServerTime=function() return clock end
env.GetUnitName=function() return player end
env.GetGuildInfo=function() return guild end
env.GetNumGuildMembers=function() return 2 end
env.GetGuildRosterInfo=function(i) return i==1 and "Guild Friend" or secret end
env.GetNumGroupMembers=function() return 1 end
env.GetRaidRosterInfo=function(i)
    if i==2 then error("temporarily unavailable") end
    if i==40 then return "Raid Guest" end
end
env.IsInRaid=function() return true end
local combat=false
env.InCombatLockdown=function() return combat end
local timer
env.C_Timer={After=function(_,f) timer=f end}
local nativeTouches=0
local function touched() nativeTouches=nativeTouches+1 end
env.RCLootCouncil=setmetatable({},{__index=touched,__newindex=touched})
load("Core")
ns.db=dofile("tests/network-fixture.lua")(ns.Copy(ns.DEFAULTS))
local personal,opened={},nil
ns.Model={snapshots={remote={guild="ZDF Fernsehgarten",byName={["remote person"]={}}}},
    Personal=function() return personal end}
local active=true
local account={main=player,known={["verified friend"]={main="Verified Friend",role="member"},
    ["blocked alt"]={main="Blocked Main",role="twink"}},blocked={["blocked main"]=true}}
ns.Access={name=player,account=account,Active=function() return active end,Can=function() return active end}
ns.LootUI={Open=function(_,page) opened=page end}
local allowed={import=true,award=true,council=true,voting=true}
local entries,seen={},{}
ns.Loot={
    Changed=function(self) self.changes=(self.changes or 0)+1 end,
    RefreshRaid=function(self) self.refreshes=(self.refreshes or 0)+1 end,
    StopRaidTracking=function(self) self.stops=(self.stops or 0)+1 end,
    EnableTooltips=function(self) self.tooltips=(self.tooltips or 0)+1 end,
    Can=function(_,action) return allowed[action] end,
    Previous=function(_,name,id) return name=="Verified Friend" and id==18803 and "2 x" or "" end,
    Record=function(_,entry,source)
        if seen[entry.id] then return nil,"duplicate" end
        seen[entry.id]=true
        entries[#entries+1]={row=entry,source=source}
        return true
    end,
}
load("Plugins");load("Bundled")
ns.BiS.Priority=function(_,name,id) return name=="Verified Friend" and id==18803 and "P1" or "" end
load("LootCouncil")
local C=ns.LootCouncil
ns.Plugins:Start()
ns.Plugins:Dispatch("OnAddonLoaded","RCLootCouncil")
ns.Plugins:Open("loot")
check(C.installed and not C.enabled and not C.db and not opened and not ns.Loot.refreshes and not ns.Loot.tooltips,
    "fresh installs leave experimental raid loot, tracking and tooltips off")
check(not C:Available() and nativeTouches==0 and not timer,
    "default-off leaves RCLC untouched during load, login and late addon events")
env.RCLootCouncil=false
assert(ns.Plugins:SetEnabled("loot",true))
ns.BiS.enabled=true -- Stand-in service until the production storage checks below.
ns.Plugins:Open("loot")
check(C.enabled and opened=="history" and not C:Available(),"the local plugin opens without RCLootCouncil")
check(ns.Loot.refreshes==1 and ns.Loot.tooltips==1,"raid tracking and item tooltips start without RCLC")
check(not C:ImportHistory() and not C:OpenNative("voting"),"native features need an available client")
local link="|cffa335ee|Hitem:18803:::::::::60::::::|h[Aura]|h|r"
local vote={columns={name={colName="name"}},adds=0,removes=0,session=2}
function vote:GetCurrentSession() return self.session end
function vote:GetColumn(key) return self.columns[key] end
function vote:AddColumn(spec)
    assert(not self.columns[spec.colName])
    self.columns[spec.colName]=ns.Copy(spec)
    self.adds=self.adds+1
end
function vote:RemoveColumn(key)
    assert(self.columns[key] and key~="name")
    self.removes=self.removes+1
    self.columns[key]=nil
end
local rc={enabled=true,history={},mldb={},isCouncil=true,isMasterLooter=true,
    loot={{link="item:100"},{link=link}},commands={}}
function rc:GetActiveModule(name) if name=="votingframe" then return vote end end
function rc:GetLootTable() return self.loot end
function rc:GetHistoryDB() return self.history end
function rc:IsEnabled() return self.enabled end
function rc:ChatCommand(msg) self.commands[#self.commands+1]=msg end
local hooks,registrations={},0
function rc.RegisterMessage(target,event,method)
    assert(target~=rc and event=="RCMLLootHistorySend" and type(target[method])=="function")
    hooks[target]=method
    registrations=registrations+1
end
function rc.UnregisterMessage(target,event)
    assert(event=="RCMLLootHistorySend")
    hooks[target]=nil
end
local function award(row,name)
    for target,method in pairs(hooks) do target[method](target,"RCMLLootHistorySend",row,name) end
end
env.RCLootCouncil=rc
ns.Plugins:Dispatch("OnAddonLoaded","Other")
check(not timer,"irrelevant loads do not start a timer")
ns.Plugins:Dispatch("OnAddonLoaded","RCLootCouncil")
timer()
C:Refresh()
check(C:Available() and vote.adds==2 and registrations==1,"late load registers two columns and a single distinct AceEvent listener")
local skin={name="Custom",scrollTable={}}
ns.UI={Widgets={theme=function() return {bg={0,0,0,1},accent={1,1,1,1},border={1,1,0,1}} end}}
rc.activeSkin=skin
function rc:UpdateFrames() self.restyles=(self.restyles or 0)+1 end
check(C:ToggleStyle() and C:Styled() and rc.activeSkin~=skin and not skin.bgColor,"style is temporary")
check(C:ToggleStyle() and not C:Styled() and rc.activeSkin==skin and rc.restyles==2,"restore previous native skin")
combat=true
check(not C:ToggleStyle() and rc.restyles==2,"skip protected configuration in combat")
combat=false
local priority=vote:GetColumn("GuildLoom_priority")
local previous=vote:GetColumn("GuildLoom_previous")
local frame={text={SetText=function(self,s) self.value=s end}}
local data={{name="Other Player"},{name="Verified Friend-Hidden",cols={{colName=priority.colName}}}}
local function draw(col,show)
    col.DoCellUpdate(nil,frame,data,nil,1,2,1,show,nil)
    return frame.text.value
end
check(draw(priority,true)=="P1" and data[2].cols[1].value=="P1" and draw(previous,true)=="2 x",
    "native lib-st callbacks choose realrow and the current loot session")
check(draw(priority,false)=="" and data[2].cols[1].value=="" and draw(previous,true)=="2 x","a recycled hidden cell is cleared")
vote.session=1
check(draw(priority,true)=="","changing sessions cannot retain previous priority")
vote.session=2
data[2].name=secret
check(draw(previous,true)=="","restricted candidates never reach a lookup")
data[2].name="Verified Friend"
allowed.voting=false
check(draw(priority,true)=="" and not C:OpenNative("voting"),"native council access does not bypass network restrictions")
allowed.voting=true
local throwing={text={SetText=function() error("destroyed cell") end}}
check(pcall(priority.DoCellUpdate,nil,throwing,data,nil,1,2,1,true),"a failed cell write cannot break the native draw pass")
frame.text.value="Foreign"
priority.DoCellUpdate(nil,frame,data,{{colName="Other"}},1,2,1,true)
check(frame.text.value=="Foreign","a stale callback cannot overwrite a reassigned native cell")
rc.isCouncil=false
check(not C:OpenNative("voting") and draw(priority,true)=="","GuildLoom cannot override voting visibility")
rc.mldb.observe=true
check(C:OpenNative("voting") and draw(priority,true)=="P1","RCLC-authorized observers can open voting")
allowed.council=false
check(not C:OpenNative("council") and not C:OpenNative("test"),"no arbitrary commands or unauthorized council management")
allowed.council=true
check(C:OpenNative("council") and C:OpenNative("settings") and C:OpenNative("history")
    and table.concat(rc.commands,",")=="open,council,config,history","only documented commands reach RCLC")
combat=true
check(not C:OpenNative("settings") and not C:ImportHistory(),"no window or history work in combat")
combat=false
local function history(i)
    return {id=(clock-i).."-"..i,lootWon=link,boss="Onyxia",instance="Lair",response="Offspec/Greed",
        class="MAGE",responseID=2,isAwardReason=false,owner="Previous Owner",note="private",SR={}}
end
local row=history(1)
for _,field in ipairs({"testMode","nnp"}) do rc[field]=true;award(row,player);rc[field]=false end
rc.isMasterLooter=false;award(row,player);rc.isMasterLooter=true
local other="Not In Network"
award(row,other)
award(row,"Blocked Alt")
award(row,secret)
guild="Wrong Guild";award(row,player);guild="stories"
player="Wrong Character";award(row,"Verified Friend");player=ns.Access.name
allowed.award=false;award(row,player);allowed.award=true
check(#entries==0 and ns.Loot.refreshes==1,"live history requires the right ML, network, guild, character and recipient")
award(row,"Verified Friend")
check(ns.Loot.refreshes==2,"an accepted award refreshes the raid context before storage")
local accepted=entries[1].row
check(entries[1].source=="award" and accepted.id==row.id and accepted.time==clock-1 and accepted.itemID==18803 and
    accepted.name=="Verified Friend" and accepted.item==link and accepted.class=="MAGE" and accepted.offspec
    and accepted.responseID==2 and accepted.isAwardReason==false,"live rows retain the native ID and export fields")
check(accepted.issuer==player and not accepted.owner and not accepted.note and not accepted.SR and row.note=="private",
    "native history is never modified and private information stays out of the copy")
local localized=history(2)
localized.response="Nebenspezialisierung/Gier"
award(localized,"Raid Guest")
check(#entries==2 and entries[2].row.offspec,"live invited raiders and German off-spec awards are recognized")
local custom=history(3)
custom.responseID=3;custom.response="Special";custom.isAwardReason=true
custom.lootWon="|cnIQ4:|Hitem:18803:0|h[Reward]|h|r"
rc.history={
    ["Verified Friend"]={row},[player]={custom,custom,{id="bad",lootWon=link},{id="12-4",lootWon=secret},
        {id="12-5",lootWon=link.."|Tbad|t"},history(-2000)},
    ["Remote Person"]={history(4)},["Guild Friend"]={history(5)},["Blocked Alt"]={history(6)},
    ["Raid Guest"]={history(7)},[other]={history(8)},
}
allowed.import=false
check(not C:ImportHistory() and #entries==2,"import permission is checked before any writes")
allowed.import=true
function ns.Loot:EventWindow() end
local ok,_,counts=C:ImportHistory()
check(ok and counts.imported==3 and counts.duplicates==2 and counts.skipped==4 and #entries==5 and ns.Loot.changes==2,
    "manual imports accept only network recipients and skip live duplicates and malformed rows")
check(entries[3].source=="import" and entries[3].row.name=="Guild Friend" and entries[4].row.name=="Remote Person"
    and entries[5].row.isAwardReason and entries[5].row.responseID==3 and not entries[5].row.offspec,
    "import preserves award reasons and visits older history before newer rows")
ok,_,counts=C:ImportHistory()
check(ok and counts.imported==0 and #entries==5,"re-importing is idempotent")
rc.history={[player]={}}
for i=10,999 do rc.history[player][i]=history(i) end
ok,_,counts=C:ImportHistory()
check(ok and counts.imported==300 and entries[6].row.time==clock-309 and entries[#entries].row.time==clock-10,
    "the newest 300 distinct records win regardless of table order")
function ns.Loot:EventWindow() return clock-952,clock-950 end
ok,_,counts=C:ImportHistory()
check(ok and counts.imported==3,"old raid window is applied before the newest-300 limit")
rc.history=secret
check(not C:ImportHistory(),"restricted history is unavailable")
rc.GetHistoryDB=function() error("foreign error") end
check(not C:ImportHistory() and C.enabled,"foreign API errors do not disable local history")
active=false
check(not C:ImportHistory() and not C:OpenNative("history") and draw(priority,true)=="","lost access suppresses native actions and columns")
active=true
local stale=next(hooks)
check(ns.Plugins:SetEnabled("loot",false) and vote.removes==2 and not next(hooks) and vote.columns.name,
    "disabling releases just our hooks and our two columns")
check(ns.Loot.stops==1 and not C:Available() and not C:OpenNative("settings"),"disabled plugins cannot run RCLC commands")
award(history(0),player)
check(#entries==308 and draw(previous,true)=="","stale callbacks are inert")
local replacement={colName=previous.colName,DoCellUpdate=function() end}
vote.columns[previous.colName]=replacement
check(ns.Plugins:SetEnabled("loot",true) and vote.adds==3 and registrations==2,"re-enable preserves a conflicting foreign column")
stale:OnLootHistory("RCMLLootHistorySend",history(0),player)
check(#entries==308,"an old AceEvent registration cannot deliver to a newly enabled plugin")
ns.Plugins:Dispatch("OnAddonLoaded","RCLootCouncil")
ns.Plugins:Stop()
timer()
check(vote.removes==3 and not next(hooks) and vote.columns[previous.colName]==replacement and not C.db,
    "logout and late-load callbacks leave no listener, foreign column changes or active storage")

-- A live RCLC 3.26.4 voting frame caches data and header/cell objects in
-- lib-st even after RemoveColumn. Another addon can append after our cells.
do
    local nameCell={colName="name",value="Friend"}
    local cells={nameCell}
    local head,rowFrame={cols={}},{cols={}}
    local st={cols={vote.columns.name},head=head,rows={rowFrame},data={{cols=cells}}}
    local live={frame={st=st},changes=0}
    local function show(self) self.visible=true end
    local function hide(self) self.visible=false end
    local function setText(self,value) self.value=value end
    function live:GetColumnIndex(key)
        for i,col in ipairs(st.cols) do if col.colName==key then return i end end
    end
    function live:GetColumn(key) return st.cols[self:GetColumnIndex(key)] end
    function live:AddColumn(spec)
        self.changes=self.changes+1
        st.cols[#st.cols+1]=ns.Copy(spec)
        local i=#st.cols
        head.cols[i]=head.cols[i] or {Show=show,Hide=hide,visible=true}
        rowFrame.cols[i]=rowFrame.cols[i] or {Show=show,visible=true,text={SetText=setText}}
        rowFrame.cols[i].text.value=spec.name
    end
    function live:RemoveColumn(key)
        self.changes=self.changes+1
        local last=#st.cols
        table.remove(st.cols,assert(self:GetColumnIndex(key)))
        rowFrame.cols[last].visible=false
    end
    local originalModule=rc.GetActiveModule
    function rc:GetActiveModule() return live end
    ns.Plugins:Start()
    ns.BiS.enabled=true
    C:Refresh()
    check(#cells==3 and #st.cols==3 and cells[1]==nameCell,"late attachment aligns cached candidate rows")
    local foreignCell={colName="foreign",value="Keep me"}
    live:AddColumn(foreignCell)
    cells[#cells+1]=foreignCell
    assert(C:ToggleStyle())
    local updates,layout=rc.restyles,live.changes
    combat=true
    check(ns.Plugins:SetEnabled("loot",false) and not next(hooks) and rc.activeSkin==skin
        and rc.restyles==updates and live.changes==layout,"combat disable releases access without changing protected frames")
    C:AfterCombat()
    check(live.changes==layout,"cleanup waits until lockdown actually ends")
    combat=false
    C:AfterCombat()
    check(rc.restyles==updates+1 and #cells==2 and #st.cols==2 and cells[1]==nameCell and cells[2]==foreignCell
        and st.cols[2].colName=="foreign","cleanup restores the native skin and keeps other addons' live table data")
    check(not head.cols[3].visible and not head.cols[4].visible and rowFrame.cols[4].text.value=="",
        "cached headers and residual font strings do not remain visible")
    combat=true
    check(ns.Plugins:SetEnabled("loot",true) and next(hooks) and #st.cols==2,
        "enabling in combat starts listening without resizing the vote frame")
    combat=false
    C:AfterCombat()
    check(#cells==4 and #st.cols==4 and head.cols[3].visible and rowFrame.cols[4].visible,
        "re-enabled columns reuse lib-st frames after combat")
    assert(C:ToggleStyle())
    local chosen={name="Picked in RCLC"}
    rc.activeSkin=chosen
    local granted=false
    ns.Ranks={Can=function(_,permission) return permission~="plugin_loot" or granted end}
    award(history(0),player)
    check(#entries==308 and not C:OpenNative("history"),"rank revocation prevents writes and commands immediately")
    ns.Plugins:RanksChanged()
    check(not next(hooks) and #st.cols==2 and rc.activeSkin==chosen,
        "rank revocation tears down integration without overriding a new native skin")
    granted=true
    ns.Plugins:RanksChanged()
    check(next(hooks) and #st.cols==4,"regaining permission restores the selected integration once")
    ns.Plugins:Stop()
    ns.Ranks=nil
    rc.GetActiveModule,rc.activeSkin=originalModule,skin
end

-- A foreign API may fail before or after changing state. Keep its own
-- listener, original skin and base columns, even if a local hook fails too.
do
    vote.columns[previous.colName]=nil
    local register,unregister,remove,update,stop=rc.RegisterMessage,rc.UnregisterMessage,
        vote.RemoveColumn,rc.UpdateFrames,ns.Loot.StopRaidTracking
    local foreign={}
    hooks[foreign]="NativeHandler"
    function rc.RegisterMessage(...)
        register(...)
        error("post-registration error")
    end
    ns.Plugins:Start()
    check(C.enabled and not C.listener and next(hooks)==foreign and not next(hooks,foreign),
        "a partial registration is undone without disabling local loot")
    local fail=true
    function rc.UnregisterMessage(...)
        if fail then fail=false;error("temporary unregistration failure") end
        unregister(...)
    end
    rc.RegisterMessage=register
    C:Refresh()
    function rc:UpdateFrames() error("unknown skin") end
    check(not C:ToggleStyle() and not C:Styled() and rc.activeSkin==skin,"failed restyle rolls back the native skin")
    rc.UpdateFrames=update
    local retries=0
    function vote:RemoveColumn(key)
        retries=retries+1
        if retries==1 then error("temporary column failure") end
        remove(self,key)
        error("failed after removal")
    end
    function ns.Loot:StopRaidTracking() error("tracker failed") end
    ns.Plugins:Stop()
    check(retries==2 and not C.listener and next(hooks)==foreign and not next(hooks,foreign)
        and vote.columns.name and not vote.columns[previous.colName],
        "independent cleanup survives temporary listener, layout and tracker failures")
    hooks[foreign]=nil
    rc.UnregisterMessage,vote.RemoveColumn,ns.Loot.StopRaidTracking=unregister,remove,stop
end

-- Cross the real GuildLoom data boundary as well. A live award and a later
-- manual import of that same ID must produce exactly one export row.
vote.columns[previous.colName]=nil
ns.LootSync={Rows=function() return {} end,Start=function() end,Reset=function() end}
load("Loot")
load("BiS")
ns.Plugins:Start()
local parsed=assert(ns.BiS:Preview('{"wishlists":{"18803":["verified friend||2|1|0"]}}'))
assert(ns.BiS:Apply(parsed))
check(draw(priority,true):find("#2",1,true),"real wishlist rank reaches the corresponding candidate")
check(ns.Plugins:SetEnabled("bis",false) and not vote.columns[priority.colName] and vote.columns[previous.colName],"disabling BiS removes only its column")
check(ns.Plugins:SetEnabled("bis",true) and vote.columns[priority.colName],"enabling BiS restores priority")
check(draw(previous,true)=="–","empty local and shared histories have no previous award")
award(row,"Verified Friend")
check(draw(previous,true):find("1×",1,true),"live award invalidates the displayed history index")
function rc:GetHistoryDB() return {["Verified Friend"]={row,custom}} end
ok,_,counts=C:ImportHistory()
check(ok and counts.imported==1 and counts.duplicates==1 and #ns.Loot:History()==2
    and draw(previous,true):find("2×",1,true),"native ID deduplication and cache refresh work with production storage")
local csv,_,total=ns.BiS:Export()
check(total==2 and csv:find(row.id,1,true) and csv:find(custom.id,1,true)
    and csv:find(",3,true,",1,true) and not csv:find("private",1,true),"native IDs and award reasons reach export without notes")
assert(ns.Plugins:SetEnabled("loot",false))
ns.Plugins:Stop()
local nativeChecks,adds,commands=0,vote.adds,#rc.commands
function rc:IsEnabled() nativeChecks=nativeChecks+1;return true end
timer=nil
ns.Plugins:Start()
ns.Plugins:Dispatch("OnAddonLoaded","RCLootCouncil")
check(not C.enabled and not C.db and not next(hooks) and not timer and vote.adds==adds and nativeChecks==0,
    "a saved opt-out leaves native RCLC completely alone on login and late load")
rc:ChatCommand("open")
check(#rc.commands==commands+1 and rc.commands[#rc.commands]=="open" and rc.activeSkin==skin,
    "native voting commands and colors remain available independently")
ns.Plugins:Stop()
print("RCLootCouncil integration: "..checks.." checks passed (offline)")
