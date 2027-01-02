-- Build reports from the same access-filtered, deduplicated rows as History.
-- Attendance is observed locally. A calendar RSVP is never proof of attendance.
local _,ns=...
local M,L=ns.Loot,ns.L
function M:RaidUpdated()
    self.reports=nil
    local v=ns.LootUI
    if v and v.window and v.window:IsShown() then ns:DataChanged() end
end

function M:RaidReports()
    if not self:Can("voting") then return {} end
    local history=self:History()
    if self.reports and self.reports.history==history then return self.reports.list end
    local list,byID,byEvent,byDay={},{},{},{}
    local function add(id,title,stamp)
        local report={id=id,title=title,start=stamp,rows={}}
        list[#list+1]=report
        return report
    end
    for _,raid in ipairs(self:RaidSessions()) do
        local report=add(raid.id,raid.title,raid.start)
        report.members,report.finish,report.instance=raid.members,raid.finish,self:InstanceKey(raid.instance)
        report.event=raid.event
        byID[raid.id]=report
        if raid.event and not byEvent[raid.event] then byEvent[raid.event]=report end
    end
    local observed=#list
    for _,award in ipairs(history) do
        local r=byID[award.raid]
        if not r then
            local instance=self:InstanceKey(award.instance)
            for i=1,observed do
                local raid=list[i]
                if award.time>=raid.start and (not raid.finish or award.time<=raid.finish)
                    and ((award.event and award.event==raid.event)
                        or (not award.event and instance and raid.instance==instance)) then
                    r=raid;break
                end
            end
        end
        if not r and award.event then
            r=byEvent[award.event]
            if not r then
                local event=ns.Access:Can("events") and ns.Features:Find(award.event)
                local title=event and event.kind=="EVENT" and not event.deleted and ns.Features:Visible(event) and event.fields[1]
                r=add("event:"..award.event,title or award.instance or L["Selected raid"],award.time)
                byEvent[award.event]=r
            end
        end
        if not r then
            -- A foreign or pre-upgrade award can have neither a raid nor an
            -- event ID. Label the fallback explicitly and exclude from fairness.
            local key=math.floor(award.time/86400)..":"..(self:InstanceKey(award.instance) or "")
            r=byDay[key]
            if not r then
                r=add("day:"..key,award.instance and award.instance~="" and award.instance or L["Loot history"],award.time)
                r.inferred=true
                byDay[key]=r
            end
        end
        if not r.members then r.start=math.min(r.start,award.time) end
        r.rows[#r.rows+1]=award
    end
    table.sort(list,function(a,b)
        if a.start~=b.start then return a.start>b.start end
        return a.id>b.id
    end)
    self.reports={history=history,list=list}
    return list
end

function M:Fairness()
    local rows,attendance,raids,sampled={},{},0,0
    for _,report in ipairs(self:RaidReports()) do
        if not report.inferred then
            raids=raids+1
            if report.members and next(report.members) then
                sampled=sampled+1
                local seen={}
                for _,name in pairs(report.members) do
                    local main=self:Identity(name)
                    local key=main:lower()
                    if not seen[key] then
                        local p=attendance[key] or {name=main,count=0}
                        p.count=p.count+1
                        attendance[key],seen[key]=p,true
                    end
                end
            end
            for _,r in ipairs(report.rows) do rows[#rows+1]=r end
            if raids==4 then break end
        end
    end
    local stats=self:Stats(rows)
    for _,p in ipairs(stats) do
        local key=p.name:lower()
        p.attended=attendance[key] and attendance[key].count or 0
        attendance[key]=nil
    end
    for _,p in pairs(attendance) do
        stats[#stats+1]={name=p.name,main=self:MainFor(p.name),count=0,attended=p.count,last=0,offspec=0}
    end
    -- Keep zero-loot attendees visible, without ranking unobserved players by a ratio.
    table.sort(stats,function(a,b)
        if a.count~=b.count then return a.count<b.count end
        if a.attended~=b.attended then return a.attended>b.attended end
        return a.name<b.name
    end)
    return stats,raids,sampled
end

function M:OnRaidFinished(raid)
    if not self:Can("voting") then return end
    self.reports=nil
    for _,report in ipairs(self:RaidReports()) do
        if report.id==raid.id then
            ns:Print(string.format(L["%s ended · %d awards · /guildloom recap"],ns:SafeText(report.title),#report.rows))
            return
        end
    end
end

local function append(tooltip,data)
    if not M:Can("voting") or ns.LootCouncil.db.historyTips==false or not tooltip or not tooltip.AddLine then return end
    if issecretvalue and issecretvalue(data) then return end
    local id=data and data.id
    if issecretvalue and issecretvalue(id) then return end
    if not id and tooltip.GetItem then
        local _,link=tooltip:GetItem()
        if issecretvalue and issecretvalue(link) then return end
        id=type(link)=="string" and link:match("item:(%d+)")
    end
    if not tonumber(id) then return end
    local history=M:History()
    if not M.itemIndex or M.itemIndex.history~=history then
        local index={history=history}
        for _,r in ipairs(history) do
            local bucket=index[r.itemID] or {}
            bucket[#bucket+1]=r
            index[r.itemID]=bucket
        end
        M.itemIndex=index
    end
    local awards=M.itemIndex[tonumber(id)]
    if not awards then return end
    tooltip:AddLine("GuildLoom · "..L["Loot history"].." ("..#awards..")",.2,.8,1)
    for i=1,math.min(3,#awards) do
        local r=awards[i]
        local main=M:Identity(r.name)
        local who=main==r.name and r.name or main.." ("..r.name..")"
        local date=ns.Community.FormatUTC(r.time)
        tooltip:AddLine(ns:SafeText(who).." · "..date:sub(1,10)..(r.offspec and " · "..L["Off-spec"] or ""),.93,.94,1)
    end
end
local function hook(tooltip,data)
    -- Hooks cannot be removed on every supported client. The callback stays
    -- inert while disabled, including when a tooltip contains restricted data.
    if ns.LootCouncil.enabled then pcall(append,tooltip,data) end
end
function M:EnableTooltips()
    if self.tipsInstalled then return end
    local post=TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    local item=Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if post and item and pcall(post,item,hook) then self.tipsInstalled=true;return end
    for _,tip in pairs({GameTooltip,ItemRefTooltip}) do
        if tip and tip.HookScript and pcall(tip.HookScript,tip,"OnTooltipSetItem",hook) then self.tipsInstalled=true end
    end
end
