local _,private=...
local ns,R=private.ns,private.R
if not R then return end
function R:Enable()
    local db=self.db
    if type(db.history)~="table" then db.history={} end
    if type(db.wishes)~="table" then db.wishes={} end
    if type(db.manual)~="table" then db.manual={} end
    db.warning=tonumber(db.warning) or 10
    db.scale=tonumber(db.scale) or 1
    db.sound=db.sound~=false
    self.live,self.recent={},{}
    if self.StartNative then self:StartNative() end
    if ns.RollSync and ns.RollSync.Start then ns.RollSync:Start() end
end
function R:Disable()
    if self.RestoreRollFrames then self:RestoreRollFrames() end
    if ns.RollSync and ns.RollSync.Reset then ns.RollSync:Reset() end
    if self.StopNative then self:StopNative() end
    if self.HideHUD then self:HideHUD() end
    if self.window then self.window:Hide() end
    self.awards,self.recheck,self.zone=nil,nil,nil
    self.live,self.recent,self.run,self.lastDrop,self.dirty,self.nextTick=nil,nil,nil,nil,nil,nil
end
function R:Tick(now)
    if self.nextTick and now<self.nextTick or not self:Active() then return end
    self.nextTick=now+.15
    if self.NativeTick then self:NativeTick(now) end
    for _,d in pairs(self.live) do if now>=d.ends then self:Finish(d,nil,"expired") end end
    for k,d in pairs(self.recent) do
        if d.untilTime<=now then self.recent[k]=nil;self.dirty=true end
    end
    if self.dirty or next(self.live) and now>=(self.recheck or 0) then
        self:Refresh()
        self.recheck=now+5
    end
    if self.TickHUD then self:TickHUD(now) end
    if self.SyncRollFrames and (next(self.live) or self.maskingRolls) then self:SyncRollFrames() end
    if self.refreshJournal then
        self.refreshJournal=nil
        self:RefreshUI()
    end
end
function R:OnPluginChanged(id)
    if id=="bis" or id=="loot" then self:HistoryChanged() end
end
ns.Plugins:Install(R)
