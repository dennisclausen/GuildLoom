-- Exercise actual UI actions, per-network storage, and the tooltip hook
-- without requiring RCLootCouncil or mutating its saved variables.
local checks=0
local function check(x,label) checks=checks+1;assert(x,label) end
local function run(locale,style)
    local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
    local function join(saved)
        return login("Mira North","Oak",saved or {GuildLoomDB={style=style}},nil,true,locale,"Horde",nil,{region=3,pvp=true})
    end
    local c=join()
    local ns=c.ns
    ns.AccessUI:Close()
    local hooks={}
    local function hook(...) for _,cb in ipairs(hooks) do cb(...) end end
    c.e.TooltipDataProcessor={AddTooltipPostCall=function(_,cb) hooks[#hooks+1]=cb end}
    c.e.Enum={TooltipDataType={Item=1}}
    assert(ns.Access:Create("Northern Lights",{"Oak","Pine"},ns.Crypto.SHA256("offline insights")))
    check(#hooks==1 and ns.BiS.enabled and not ns.LootCouncil.enabled and not ns.Loot.tipsInstalled,
        "only BiS installs its tooltip before Loot is enabled")
    assert(ns.Plugins:SetEnabled("loot",true))
    local m,v,db=ns.Loot,ns.LootUI,ns.LootCouncil.db
    local stamp=c.e.GetServerTime()
    local alt,other="Mira South","Liam West"
    ns.Access.account.profile.characters[alt:lower()]=alt
    ns.Access.account.known["jon south"]={main="Jon North",name="Jon South",role="twink",expires=0}
    local function click(button)
        assert(button and button:IsVisible() and button:IsEnabled(),"visible, enabled control")
        c.click(button)
    end
    local function award(t,n,who,instance)
        local r={id=t.."-"..n,time=t,name=who,itemID=19019,item="Blade "..n,offspec=n==2,
            instance=instance or "Molten Core",boss="Garr"}
        assert(m:Record(r,"award"))
        return db.awards[r.id]
    end
    local sessions={}
    db.raidSessions=sessions
    for i=1,5 do
        local t=stamp-i*3600
        local members={[c.full:lower()]=c.full,[alt:lower()]=alt,[other:lower()]=other}
        sessions[i]={id="r"..i,title="Raid "..i,instance="Molten Core",start=t,last=t+45,finish=t+45,members=members}
        award(t+1,i,i==2 and alt or c.full,i==2 and "Geschmolzener Kern" or "Molten Core")
    end
    local old=award(stamp-20000,6,"Jon South","Other")
    local function find(rows,name) for _,p in ipairs(rows) do if p.name==name then return p end end end
    check(not m:Grouped() and #m:Stats()==3,"character view by default")
    local stats,raids,sampled=m:Fairness()
    check(raids==4 and sampled==4 and #stats==3 and stats[1].name==other and stats[1].count==0,"four raids include zero-loot attendees")
    check(find(stats,alt).count==1 and find(stats,alt).offspec==1 and find(stats,c.full).count==3,"spec, attendee and old-raid cutoff")
    local reports=m:RaidReports()
    check(#reports==6 and reports[6].inferred and reports[6].rows[1]==old,"older imports have an explicitly inferred day")
    check(m:Previous(alt,19019):find("1×",1,true),"previous column before grouping")
    v:Open("stats")
    local f=v.window
    click(f.group);click(f.fair)
    check(m:Grouped() and f.rows[1].item.name==other and f.rows[2].item.count==4 and not f.rows[3]:IsVisible(),"grouped fairness in UI")
    check(f.rows[2].item.attended==4 and f.rows[2].item.last==stamp-3599,"one attendance per main per raid")
    check(m:Identity("Jon South")=="Jon North","authenticated member links")
    assert(ns.Model:SetMain("Jon North","Jon East"))
    check(m:Identity("Jon South")=="Jon East" and m:Identity("Jon North")=="Jon East","manual link after a verified link")
    assert(ns.Model:SetMain("Jon North","Jon South"))
    check(m:Identity("Jon South")=="Jon South" and m:Identity("Jon North")=="Jon South","use an alt as preferred main without cycling")
    assert(ns.Model:SetMain("Jon North",""))
    check(m:Previous(alt,19019):find("5×",1,true),"previous column follows setting")
    assert(ns.Model:SetMain("Jon South",other))
    check(m:Previous(other,19019):find("1×",1,true),"manual roster override invalidates cache")
    click(f.rows[2]);click(f.details.action)
    check(f.rows[5].item and not f.rows[6].item and f.rows[2].item.name==alt,"history follows main while retaining actual recipient")
    click(f.clearSearch);click(f.filters[4])
    check(f.rows[5].item and f.rows[2].item.name==alt,"mine includes own alts")
    local csv=assert(ns.BiS:Export())
    check(csv:find(alt,1,true),"export keeps actual recipient")
    click(f.auto)
    check(v.confirm==f.auto and not ns.LootSync:AutoHistory(),"first click cannot share")
    click(f.auto)
    check(ns.LootSync:AutoHistory() and not f.publish:IsEnabled(),"second click enables automatic mode")
    world:Advance(5)
    check(m:Published("history"),"confirmed historical awards published")
    click(f.auto)
    check(not ns.LootSync:AutoHistory() and m:Published("history"),"stop retains last publication")
    click(f.withdraw);click(f.withdraw)
    check(not m:Published("history"),"withdraw snapshot")
    c.e.SlashCmdList.GUILDLOOM("recap")
    check(v.tab=="reports" and f.recap:IsVisible() and not f.searchField:IsVisible(),"report entry point")
    assert(ns.Model:SetMain(other,c.full))
    v:Refresh()
    check(f.recap.info:GetText():find(string.format(ns.L["%d observed"],1),1,true),"report follows a changed main link")
    assert(ns.Model:SetMain(other,""))
    click(f.reportNav.next);click(f.recap.copy)
    check(f.recap.edit:GetText():find(alt,1,true) and f.recap.edit:GetText():find("Blade 2",1,true),"copy contains actual item and alt")
    for i=7,15 do award(stamp-7200+i,i,alt) end
    v:Refresh()
    check(f.recap.edit:GetText():find("Blade 15",1,true) and f.recap.edit:GetText():find("Blade 2",1,true),"copy covers every page")
    click(f.list.next)
    check(f.rows[2]:IsVisible() and not f.rows[3]:IsVisible(),"report paging")
    click(f.tabs.rclc)
    check(f.recap.edit:GetText()=="","clear clipboard view on navigation")
    click(f.council.options.trackRaids)
    check(db.trackRaids==false and not f.council.options.autoRaid:IsEnabled(),"tracking opt-out")
    click(f.council.options.trackRaids);click(f.council.options.autoRaid)
    check(db.trackRaids and db.autoRaid==false,"calendar matching independent")
    local tip={lines={},AddLine=function(self,line) self.lines[#self.lines+1]=line end}
    hook(tip,{id=19019})
    check(#tip.lines==4 and tip.lines[3]:find(alt,1,true),"history tooltip shows three latest awards and alt")
    click(f.council.options.historyTips);hook(tip,{id=19019})
    check(#tip.lines==4,"history tooltip opt-out")
    click(f.council.options.historyTips)
    local marker={}
    c.e.issecretvalue=function(x) return x==marker end
    hook(tip,{id=marker})
    check(#tip.lines==4,"restricted values skipped")
    assert(ns.Plugins:SetEnabled("loot",false))
    hook(tip,{id=19019})
    check(#tip.lines==4 and #m:RaidReports()==0 and not f:IsVisible(),"no stale view or tooltip while disabled")
    assert(ns.Plugins:SetEnabled("loot",true))
    hook(tip,{id=19019})
    check(#hooks==2 and #tip.lines==8 and m:Grouped() and #m:History()==15,"re-enable without duplicate hooks or data loss")
    local shared={id=stamp.."-28",itemID=12,time=stamp,event="shared-raid",name="Jon South",shared=true}
    local rows=ns.LootSync.Rows
    ns.LootSync.Rows=function() return {shared,shared,old} end
    m:Changed()
    local recent=m:RaidReports()[1]
    check(#recent.rows==1 and recent.rows[1]==shared and not recent.members and not recent.inferred,"network report deduplicates without inventing attendance")
    stats,raids,sampled=m:Fairness()
    check(raids==4 and sampled==3 and find(stats,other).count==1,"shared awards included with known attendance denominator")
    shared.time,shared.id,shared.instance=stamp-3597,(stamp-3597).."-77","Molten Core"
    db.raidSessions[1].event="different-team"
    m:Changed()
    check(#m:RaidReports()==7 and m:RaidReports()[1].rows[1]==shared,"different calendar teams at the same time and place remain separate")
    ns.LootSync.Rows=rows
    local reloaded=join(c:logout()).ns
    check(reloaded.Loot:Grouped() and #reloaded.Loot:History()==15 and not reloaded.LootSync:AutoHistory(),"reload keeps preferences and local data")
end
run("enUS","modern")
run("deDE","classic")
print("Loot insights: "..checks.." checks passed (offline)")
