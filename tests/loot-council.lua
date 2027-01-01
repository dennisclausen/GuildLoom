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
env.GetRaidRosterInfo=function() return "Raid Guest" end
env.IsInRaid=function() return true end
local combat=false
env.InCombatLockdown=function() return combat end
local timer
env.C_Timer={After=function(_,f) timer=f end}
env.RCLootCouncil=false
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
ns.BiS.enabled=nil
load("LootCouncil")
local C=ns.LootCouncil
ns.Plugins:Start()
ns.Plugins:Open("loot")
check(C.enabled and opened=="history" and not C:Available(),"the local plugin opens without RCLootCouncil")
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
check(#entries==0,"live history requires the right ML, network, guild, character and recipient")
award(row,"Verified Friend")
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
check(ns.Plugins:SetEnabled("loot",false) and vote.removes==2 and not next(hooks) and vote.columns.name,
    "disabling releases just our hooks and our two columns")
award(history(0),player)
check(#entries==308 and draw(previous,true)=="","stale callbacks are inert")
local replacement={colName=previous.colName,DoCellUpdate=function() end}
vote.columns[previous.colName]=replacement
check(ns.Plugins:SetEnabled("loot",true) and vote.adds==3 and registrations==2,"re-enable preserves a conflicting foreign column")
ns.Plugins:Dispatch("OnAddonLoaded","RCLootCouncil")
ns.Plugins:Stop()
timer()
check(vote.removes==3 and not next(hooks) and vote.columns[previous.colName]==replacement and not C.db,
    "logout and late-load callbacks leave no listener, foreign column changes or active storage")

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
ns.Plugins:Stop()
print("RCLootCouncil integration: "..checks.." checks passed (offline)")
