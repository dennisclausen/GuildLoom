local checks=0
local function check(ok,label) checks=checks+1;assert(ok,label) end
for _,style in ipairs({"modern","classic"}) do
for _,locale in ipairs({"enUS","deDE"}) do
local world,_,login=assert(loadfile("tests/access.lua"))("benchmark")
local c=login("Mira North","Oak",{GuildLoomDB={style=style or "modern"}},nil,true,locale or "enUS","Horde",nil,{region=3,pvp=true})
local ns=c.ns;ns.AccessUI:Close()
assert(ns.Access:Create("Northern Lights",{"Oak","Pine"},ns.Crypto.SHA256("offline QA")))
local R,P,S=ns.Rolls,ns.Plugins,ns.RollSync
local function start()
    check(not P:IsEnabled("rolls") and not P.store.rolls.data and not S.running,"no startup or saved data by default")
    check(not P:IsEnabled("loot") and P:IsEnabled("bis"),"independent opt-in")
    assert(P:SetEnabled("rolls",true))
end
start()
local L,me,peer=ns.L,ns.Access.name,ns:CanonicalName("Jon Bright")
local click=c.click
function R:Members() return {me,peer} end
local function drop(key,id,ml)
    return assert(R:Drop({key=key,rollID=not ml and id or nil,itemID=id,item="Band "..id,quality=4,master=ml,canNeed=true,canGreed=true,canDE=true}))
end
local hits,actions=0,0
c.e.UIErrorsFrame={AddMessage=function() hits=hits+1 end}
function R:NativeRoll() actions=actions+1;return true end
local source=ns.BiS.Rows
function ns.BiS:Rows(id)
    if id and id~=71 then return {} end
    return {{kind="prio",name=me,itemID=71,item="Band 71",rank=2},{kind="wishlist",name=peer,itemID=71},
        {kind="prio",name="Outside",itemID=71},{kind="received",name=peer,itemID=71}}
end
local a=drop("first",71)
check(hits==1 and a.insight.bis and a.insight.received==1 and a.insight.wanted==1 and a.insight.label:find("2"),"BiS alerts use only group lists")
check(a.insight.interested==0 and a.insight.ahead==0,"previous recipients excluded from open wishes")
local imported=ns.BiS.Rows
function ns.BiS:Rows(id)
    return {{kind="prio",name=me,itemID=71,rank=2},{kind="prio",name=peer,itemID=71,rank=1}}
end
local ml=R:Insight({itemID=71,master=true})
check(ml.interested==1 and ml.ahead==1 and ml.tied==0 and not ml.odds,"no invented master loot odds")
ns.BiS.Rows=imported
R:Vote(a,peer,"need",72)
check(R:Insight(a).odds==.5,"equal Need odds")
c.e.GuildLoom_RollChoice("greed")
c.e.GuildLoom_RollChoice("pass")
check(actions==1 and not a.picked,"key targets the visible item once and waits for confirmation")
R:Vote(a,me,"greed",99)
check(R:Insight(a).odds==0,"need outranks greed")
R:Finish(a,peer,"won")
check(#R:History()==2 and R:Stats()[1].name==peer and R:Stats()[2].losses==1,"whole group preserved")
local b=drop("second",72,true)
check(not R:Choose(b,"need") and not b.insight.odds and hits==1,"read-only master drops")
R:Finish(b,me,"won")
check(#R:Runs()==1 and R:Recap(R:Runs()[1]):find("Band 72") and R:Stats()[2].master==1,"separate awards and recap")
local d=drop("third",73)
R:Vote(d,me,"de",87);R:Finish(d,me,"won")
check(R:Insight(d).received==0,"DE wins materials only")
local e=drop("fourth",74)
R:Finish(e,peer,"won")
local localRow=R:LocalRows()[1]
local remote=S.Rows
local copy={name=peer,itemID=74,item="Band 74",won=true,choice="need",roll=100,time=localRow.time,uid="123-4",master=false,shared=true}
function S:Rows() return {copy} end
local combined=R:History()
local found
for _,r in ipairs(combined) do if r.itemID==74 then found=r end end
check(#combined==5 and found.enriched and found.roll==100 and found.choice=="need" and not localRow.roll and localRow.choice=="unknown",
    "merge missing details only in the view")
S.Rows=remote
check(not R:History()[1].enriched,"consent data is revalidated")
R:ManualRoll(me,22,1,100);R:ManualRoll(peer,90,1,100)
c.e.SlashCmdList.GUILDLOOM("rolls")
local f=assert(R.window)
check(f:IsShown() and f.tab=="history" and f.rows[4]:IsVisible() and not f.rows[5]:IsVisible(),"one row per witnessed drop")
f.search:SetText("Jon Bright")
check(f.rows[2]:IsVisible() and not f.rows[3]:IsVisible(),"find a member across drops")
click(f.tabs.stats)
check(f.rows[1]:IsVisible() and f.rows[2]:IsVisible(),"player statistics")
click(f.filterButton);check(R.db.grouped,"group alts")
click(f.tabs.manual)
check(f.lines[1]:GetText():find("90") and #R:LocalRows()==5,"manual rolls stay separate")
click(f.tabs.wishes)
check(f.rows[1].itemID==71,"imported wish")
f.search:SetText("|Hitem:75:0|h[Silver Ring]|h");click(f.filterButton)
check(R.db.wishes[75] and #R:Wishes()==2,"add by link")
assert(P:SetEnabled("bis",false))
check(#R:Wishes()==1 and R:Insight({itemID=75,votes={}}).bis,"independent personal list")
check(not R:Wish("0") and not R:Wish("not an item"),"invalid wishlist entries")
click(f.tabs.runs);click(f.action)
check(f.copy:IsVisible() and f.copy:GetText():find("Band 72"),"copy recap")
click(f.tabs.settings)
local buttons=f.switches
click(buttons.warning);click(buttons.scale);click(buttons.alerts);click(buttons.sound)
check(R.db.warning==15 and R.db.scale==1.1 and R.db.alerts==false and R.db.sound==false,"warning and UI options")
click(buttons.history)
check(not S:Sharing() and f.message:GetText():find("Oak"),"confirm recipient list")
click(buttons.history)
check(S:Sharing() and not S:DropSharing(),"history consent independent")
click(buttons.drops);click(buttons.drops)
check(S:DropSharing(),"ML opt-in")
click(buttons.history)
check(not S:Sharing() and S:DropSharing(),"stop sending immediately")
click(buttons.history);click(buttons.history)
local w=drop("wished",75)
check(w.insight.bis and hits==1,"muted BiS stays highlighted")
R:Vote(w,me,"need")
R:Finish(w,nil,"cancelled")
check(#R:LocalRows()==5,"no fictitious losses after cancellation")
assert(P:SetEnabled("rolls",false))
check(not f:IsVisible() and not R.hud:IsVisible() and not S.running and not R.live,"shutdown")
c.e.GuildLoom_RollChoice("pass")
check(actions==1,"inactive binding cannot roll")
assert(P:SetEnabled("rolls",true))
check(R.db.warning==15 and S:Sharing() and S:DropSharing() and #R:LocalRows()==5,"settings and journal survive restart")
local alt=login("Mira South","Oak",c:logout(),nil,true,locale,"Horde",nil,{region=3,pvp=true})
check(alt.ns.Rolls:Active() and not alt.ns.RollSync:Sharing() and not alt.ns.RollSync:DropSharing(),"alt must consent independently")
end
end
print("Roll journal: "..checks.." checks passed (offline)")
