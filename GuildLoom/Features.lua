local ADDON, ns = ...
local L = ns.L
local F = { MAX_PER_KIND=1000, MAX_CRAFT=4096, sequence=0 }
-- Profession lists use several batches per character. Preserve a bounded
-- budget for the directory independently of single-record features.
function F:Limit(kind) return kind=="CRAFT" and self.MAX_CRAFT or self.MAX_PER_KIND end
ns.Features = F
local kinds = { OFFICE=2, APPLICATION=4, DECISION=3, LEDGER=3, NOTICE=1, EVENT=-1, CRAFT=2, GAME=3,
    GROUP=6, REQUEST=5, RSVP=4, POLL=-1, VOTE=2 }
local localKinds={APPLICATION=true,DECISION=true,LEDGER=true}
function F:IsLocalKind(kind) return localKinds[kind]==true end
local function epoch() return GetServerTime and GetServerTime() or math.floor(GetTime and GetTime() or 0) end
local function plain(v) return not (issecretvalue and issecretvalue(v)) end
local function text(v,max,empty)
    return type(v)=="string" and plain(v) and #v<=(max or 256) and (empty or #ns.Trim(v)>0) and not v:find("[%c|]")
end
local function integer(v,min,max) return type(v)=="number" and v==v and v==math.floor(v) and v>=min and v<=max end
local function same(a,b) return type(a)=="string" and type(b)=="string" and a:lower()==b:lower() end
function F:Category(kind) return localKinds[kind] and "local" or ns:RecordCategory(kind) end
function F:CanUse(kind)
    -- Check the record kind, not its shared permission category. In particular,
    -- games use the same permission as offices, and crafting shares trade chat.
    if ns.Plugins and ns.Plugins.AllowsKind and not ns.Plugins:AllowsKind(kind) then return false end
    return ns.Access:Can(self:Category(kind))
end
-- Authoring is distinct from reading or replying. A member can sign up
-- for a raid, request a spot, or vote without being able to create one.
local writes={OFFICE="offices",LEDGER="ledger",NOTICE="notices",EVENT="events",
    GROUP="groups",POLL="polls",CRAFT="craft",HELP="pvp"}
function F:CanPublish(kind,peer)
    if peer and ns.Plugins and ns.Plugins.AllowsKind and not ns.Plugins:AllowsKind(kind,peer) then return false end
    local key=writes[kind]
    if not key then return true end
    if ns.Ranks and ns.Ranks.Can then return ns.Ranks:Can(key,peer)==true end
    if kind=="OFFICE" then
        if peer then return ns.Access:PeerCan(peer,"manage") end
        return ns.Access:Can("manage") and ns.Access:Role()=="admin"
    end
    if kind=="LEDGER" then return ns.Access:Can("local") and ns.Access:Role()~="guest" and ns.Access:Role()~="twink" end
    return true
end
local function nativeGuild()
    local guild=GetGuildInfo and GetGuildInfo("player")
    return plain(guild) and ns:GuildName(guild) or nil
end
function F:Self()
    local name=ns:PlayerName()
    local guild=ns.Access:Home()
    if not name or not plain(guild) then return nil end
    return name,ns:GuildName(guild)
end
function F:CanManage(guild)
    local _,home=self:Self()
    return home~=nil and (not guild or ns:GuildName(guild)==home)
        and self:CanUse("OFFICE") and self:CanPublish("OFFICE")
end
function F:CanRecruit(targetGuild)
    local _,home=self:Self()
    return home~=nil and (not targetGuild or ns:GuildName(targetGuild)==home)
        and self:CanUse("APPLICATION") and ns.Access:Can("invite")
end
function F:CanInvite(targetGuild)
    if not self:CanRecruit(targetGuild) then return false end
    local guild=nativeGuild();if not guild or (targetGuild and ns:GuildName(targetGuild)~=guild) then return false end
    if CanGuildInvite then return CanGuildInvite()==true end
    if C_GuildInfo and C_GuildInfo.CanInvite then return C_GuildInfo.CanInvite()==true end
    -- If the client lacks an invite capability API, only the native guild
    -- leader is known to have this particular WoW privilege.
    local _,_,rank=GetGuildInfo("player")
    return plain(rank) and rank==0
end
function F:CanBook(targetGuild)
    local _,home=self:Self()
    return home~=nil and (not targetGuild or ns:GuildName(targetGuild)==home)
        and self:CanUse("LEDGER") and self:CanPublish("LEDGER")
end
local function validFields(r,stored)
    local f=r.fields
    if r.deleted then return #f==0 end
    if kinds[r.kind]~=-1 and #f~=kinds[r.kind] then return false end
    for _,v in ipairs(f) do if not text(v,256,true) then return false end end
    if r.kind=="EVENT" then
        if #f==3 then return text(f[1],256) end
        return ns.Community and ns.Community.Validate(r,stored) or false
    end
    if r.kind=="GROUP" or r.kind=="REQUEST" or r.kind=="RSVP" or r.kind=="POLL" or r.kind=="VOTE" then
        return ns.Community and ns.Community.Validate(r,stored) or false
    end
    if r.kind=="OFFICE" then return ns:CanonicalName(f[1])~=nil and text(f[2],80) end
    if r.kind=="APPLICATION" then return ns:CanonicalName(f[1])~=nil and (ns:GuildName(f[2])~=nil or (stored and text(f[2],64))) and text(f[4],80,true) end
    if r.kind=="DECISION" then return text(f[1],64) and (f[2]=="accepted" or f[2]=="rejected" or f[2]=="withdrawn") end
    if r.kind=="LEDGER" then local a=tonumber(f[1]);return integer(a,-9999999999,9999999999) and a~=0 and f[1]:match("^%-?%d+$")~=nil and text(f[2],256) end
    if r.kind=="GAME" then return text(f[1],64) and text(f[2],64) and text(f[3],64) end
    return text(f[1],256)
end
function F:Validate(r,stored)
    if type(r)~="table" or not kinds[r.kind] or not text(r.id,64) or not r.id:match("^[%w_:-]+$")
        or not text(r.owner,96) or ns:CanonicalName(r.owner)~=r.owner or not text(r.guild,64) or (not stored and not ns:GuildName(r.guild))
        or not integer(r.created,0,4102444800) or not integer(r.updated,r.created,4102444800)
        or r.updated>epoch()+300 or not integer(r.revision,1,1000000000)
        or type(r.fields)~="table" or #r.fields>12 or (r.deleted~=nil and type(r.deleted)~="boolean") then return nil,L["Invalid record."] end
    local bytes=#r.owner+#r.guild+#r.id+80
    local count=0
    for k,v in pairs(r.fields) do
        if not integer(k,1,#r.fields) or type(v)~="string" then return nil,L["Invalid fields."] end
        count=count+1
        bytes=bytes+#v
    end
    if count~=#r.fields or not validFields(r,stored) then return nil,L["Invalid content."] end
    if r.audience~=nil and (type(r.audience)~="string" or #r.audience>2200) then return nil,L["Invalid record."] end
    if bytes>4096 then return nil,L["Record too large."] end
    return {kind=r.kind,id=r.id,owner=r.owner,guild=ns:GuildName(r.guild) or r.guild,created=r.created,
        updated=r.updated,revision=r.revision,fields=ns.Copy(r.fields),deleted=r.deleted==true,
        audience=r.audience}
end
function F:Start()
    if self.started then return true end
    if type(GuildLoomData)~="table" then GuildLoomData={schema=1,networks={}} end
    if GuildLoomData.schema~=1 then self.problem=L["Update GuildLoom to read this newer network hub data."];return false end
    if type(GuildLoomData.networks)~="table" then GuildLoomData.networks={} end
    self.started=true
    return self:Reconfigure()
end
function F:Reconfigure()
    if not self.started then return self:Start() end
    local faction=UnitFactionGroup and UnitFactionGroup("player") or "Faction"
    local realm=ns:RealmKey() or "Realm"
    self.scope=tostring(realm)..":"..tostring(faction)..":"..ns.db.network
    local saved=GuildLoomData.networks[self.scope]
    if type(saved)~="table" then saved={records={}};GuildLoomData.networks[self.scope]=saved end
    self.store={};self.isolated=type(saved.isolated)=="table" and saved.isolated or {};local counts={}
    self.counts=counts
    local name=self:Self()
    for _,r in pairs(type(saved.records)=="table" and saved.records or {}) do
        local valid=self:Validate(r,true)
        if valid and (counts[valid.kind] or 0)<self:Limit(valid.kind) then
            valid.source=r.source=="local" and "local" or r.source=="guild" and "guild" or "reported"
            if localKinds[valid.kind] and (valid.source~="local" or not same(valid.owner,name)) then
                self.isolated[valid.id]=valid
            else
                self.store[valid.id]=valid;counts[valid.kind]=(counts[valid.kind] or 0)+1
            end
        end
    end
    -- Isolation is reversible: signing back into the original character
    -- restores its own private history without exposing it to an alt.
    if name then
        for id,r in pairs(self.isolated) do
            local valid=self:Validate(r,true)
            if valid and valid.id==id and r.source=="local" and localKinds[valid.kind] and same(valid.owner,name) and not self.store[id]
                and (counts[valid.kind] or 0)<self.MAX_PER_KIND then
                valid.source="local"
                self.store[id]=valid;self.isolated[id]=nil;counts[valid.kind]=(counts[valid.kind] or 0)+1
            end
        end
    end
    saved.records=self.store;saved.isolated=self.isolated;self.saved=saved
    return true
end
function F:Receive(r,source,sender)
    if not self.started and not self:Start() then return nil,self.problem end
    local valid,err=self:Validate(r);if not valid then return nil,err end
    if source~="local" and localKinds[valid.kind] then return nil,L["Applications, decisions and the ledger stay on this device."] end
    if not self:CanUse(valid.kind) then return nil,L["You do not have permission to use this section."] end
    local name,home=self:Self()
    if source=="local" then
        if not same(valid.owner,name) or not same(valid.guild,home) then return nil,L["This record does not belong to this character and home guild."] end
        if not self:CanPublish(valid.kind) then return nil,L["Your network rank does not allow this action."] end
    else
        local peer=type(sender)=="string" and ns.Access:Peer(sender)
        local category=self:Category(valid.kind)
        if not peer or not same(valid.owner,sender) or not same(valid.guild,peer.home)
            or not ns.Access:PeerCan(sender,category) then return nil,L["Unverified data source."] end
        if not self:CanPublish(valid.kind,sender) then return nil,L["Unverified data source."] end
        if not ns:Allows(valid.guild,category,"receive") then return nil,L["Receiving this type of data is disabled."] end
        if same(valid.owner,name) then return nil,L["Other players cannot overwrite your own records."] end
    end
    local old=self.store[valid.id]
    if old and (old.owner:lower()~=valid.owner:lower() or old.kind~=valid.kind or old.guild~=valid.guild
        or old.created~=valid.created or old.revision>=valid.revision or old.updated>valid.updated) then return false,L["Duplicate or conflicting record."] end
    if not old then
        local count=self.counts[valid.kind] or 0
        if count>=self:Limit(valid.kind) then return nil,string.format(L["Storage limit reached for %s. Existing data is intact."],valid.kind) end
        self.counts[valid.kind]=count+1
    end
    valid.source=source=="local" and "local" or source=="guild" and "guild" or "reported"
    self.store[valid.id]=valid
    -- One profession may generate hundreds of local batches in one click.
    -- Apply every record now, but coalesce their redraws like incoming data.
    if source=="local" and valid.kind~="CRAFT" then ns:Changed() else ns:DataChanged() end
    return true
end
-- Narrow before authorization, allocation and sorting. Never cache permission
-- checks between queries: an invitation can expire without a record change.
local function selectRecords(self,kind,ownOnly,search)
    local result={}
    local name,home=self:Self()
    if ownOnly and not name then return result end
    for _,r in pairs(self.store or {}) do
        if (not kind or (r.kind==kind and not r.deleted)) and (not ownOnly or same(r.owner,name)) then
            if self:Visible(r,name,home) and ns:IsMemberGuild(r.guild) and (not search or search==""
                or (r.owner.." "..r.guild.." "..table.concat(r.fields," ")):lower():find(search,1,true)) then
                result[#result+1]=ns.Copy(r)
            end
        end
    end
    table.sort(result,function(a,b) if a.updated~=b.updated then return a.updated>b.updated end return a.id<b.id end)
    return result
end
function F:AllRecords() return selectRecords(self) end
function F:OwnRecords()
    return selectRecords(self,nil,true)
end
function F:List(kind,search)
    if not kinds[kind] or not self:CanUse(kind) then return {} end
    return selectRecords(self,kind,false,ns.Trim(search):lower())
end
-- Internal read-only view. A single scan reuses the access check for
-- batches from the same author, guild and audience. Never carry grants
-- across calls. Receive replaces records rather than mutating their fields.
function F:CraftSources()
    local records,grants={},{}
    if not self:CanUse("CRAFT") then return records end
    local me,home=self:Self()
    for _,r in pairs(self.store or {}) do
        if r.kind=="CRAFT" and not r.deleted then
            local check=grants[r.owner]
            if not check or check.guild~=r.guild or check.audience~=r.audience then
                check={guild=r.guild,audience=r.audience,allow=self:Visible(r,me,home) and ns:IsMemberGuild(r.guild)}
                grants[r.owner]=check
            end
            if check.allow then records[#records+1]=r end
        end
    end
    return records
end
function F:Visible(r,name,home)
    if not r or not self:CanUse(r.kind) then return false end
    if not name then name,home=self:Self() end
    if same(r.owner,name) then return same(r.guild,home) and (not localKinds[r.kind] or r.source=="local") end
    -- Saved craft records can outlive a home-guild change on the reader.
    -- Preserve older records without an audience, as the transport does.
    if r.kind=="CRAFT" and r.audience and (not home or not r.audience:find("\031"..home:lower().."\031",1,true)) then
        return false
    end
    if localKinds[r.kind] then return false end
    local peer=ns.Access:Peer(r.owner)
    local category=self:Category(r.kind)
    return peer and same(peer.home,r.guild) and ns.Access:PeerCan(r.owner,category)
        and self:CanPublish(r.kind,r.owner)
        and ns:Allows(r.guild,category,"receive") or false
end
function F:Find(id)
    local r=self.store and self.store[id]
    return r and self:Visible(r) and ns.Copy(r) or nil
end
function F:Allowed(kind,fields,recordGuild)
    if not self:CanUse(kind) then return nil,L["You do not have permission to use this section."] end
    local name,guild=self:Self()
    if not name or not guild then return nil,L["Your guild is not in the network."] end
    if not self:CanPublish(kind) then return nil,L["Your network rank does not allow this action."] end
    if recordGuild and not same(recordGuild,guild) then return nil,L["This record does not belong to this character and home guild."] end
    if kind=="APPLICATION" and (ns:CanonicalName(fields[1]) or ""):lower()~=name:lower()
        and not self:CanRecruit(fields[2]) then return nil,L["A recruiting member needs network invitation rights and the same home guild."] end
    if kind=="DECISION" then
        local a=self:Find(fields[1])
        if not a or a.kind~="APPLICATION" or a.deleted then return nil,L["Application not found."] end
        if fields[2]=="withdrawn" then
            if a.owner:lower()~=name:lower() then return nil,L["You can only withdraw your own application."] end
        elseif not self:CanRecruit(a.fields[2]) then return nil,L["A recruiting member needs network invitation rights and the same home guild."] end
    end
    if ns.Community and ns.Community.Allowed then
        return ns.Community:Allowed(kind,fields,recordGuild)
    end
    return true
end
function F:Publish(record)
    -- Services also records an empty audience while sharing is disabled.
    if not localKinds[record.kind] and ns.Services and ns.Services.Publish then ns.Services:Publish(record) end
end
local function ownerCode(name)
    local n=5381;for i=1,#name do n=(n*33+name:byte(i))%2147483647 end
    return tostring(n)
end
function F:Create(kind,fields)
    if not self.started and not self:Start() then return nil,self.problem end
    if type(fields)~="table" or not kinds[kind] then return nil,L["Unknown data type."] end
    local ok,err=self:Allowed(kind,fields);if not ok then return nil,err end
    local name,guild=self:Self();self.sequence=self.sequence+1;local stamp=epoch()
    local id="l"..ownerCode(name)..":"..stamp..":"..self.sequence
    while self.store[id] do self.sequence=self.sequence+1;id="l"..ownerCode(name)..":"..stamp..":"..self.sequence end
    local r={kind=kind,id=id,owner=name,guild=guild,created=stamp,updated=stamp,revision=1,fields=ns.Copy(fields)}
    local valid,why=self:Validate(r);if not valid then return nil,why end
    local received,message=self:Receive(valid,"local");if not received then return nil,message end
    self:Publish(valid)
    return self:Find(id)
end
function F:Update(id,fields)
    local old=self:Find(id);local name=self:Self()
    if not old or old.deleted or not name or old.owner:lower()~=name:lower() then return nil,L["You can only edit your own active entries."] end
    if type(fields)~="table" then return nil,L["Invalid fields."] end
    if old.kind=="POLL" then
        for _,vote in ipairs(self:List("VOTE")) do if vote.fields[1]==old.id then return nil,L["A poll cannot be edited once someone has voted."] end end
    end
    local ok,err=self:Allowed(old.kind,fields,old.guild);if not ok then return nil,err end
    old.fields,old.revision,old.updated=ns.Copy(fields),old.revision+1,math.max(epoch(),old.updated)
    local valid,why=self:Validate(old);if not valid then return nil,why end
    local received,message=self:Receive(valid,"local");if not received then return nil,message end
    self:Publish(valid)
    return self:Find(id)
end
function F:Delete(id)
    local old=self:Find(id);local name=self:Self()
    if not old or old.deleted or not name or old.owner:lower()~=name:lower() then return nil,L["You can only remove your own entries."] end
    local allowed,why=self:Allowed(old.kind,old.fields,old.guild);if not allowed then return nil,why end
    old.deleted,old.fields,old.revision,old.updated=true,{},old.revision+1,math.max(epoch(),old.updated)
    local ok,err=self:Receive(old,"local");if not ok then return nil,err end
    self:Publish(old)
    return true
end
function F:AssignOffice(name,title) return self:Create("OFFICE",{ns:CanonicalName(name) or "",ns.Trim(title)}) end
function F:Apply(guild,note,role)
    local name=self:Self();return self:Create("APPLICATION",{name or "",ns:GuildName(guild) or "",ns.Trim(note),ns.Trim(role)})
end
function F:AddCandidate(name,guild,note,role)
    if not self:CanRecruit(guild) then return nil,L["A recruiting member needs network invitation rights and the same home guild."] end
    return self:Create("APPLICATION",{ns:CanonicalName(name) or "",ns:GuildName(guild) or "",ns.Trim(note),ns.Trim(role)})
end
function F:Decide(id,status,note) return self:Create("DECISION",{id,status,ns.Trim(note)}) end
function F:Invite(name)
    name=ns:CanonicalName(name)
    if not name or not self:CanInvite() then return nil,L["Check the character name and your WoW invite permissions."] end
    if InCombatLockdown and InCombatLockdown() then return nil,L["Leave combat before sending an invitation."] end
    local invite=C_GuildInfo and C_GuildInfo.Invite or GuildInvite
    if not invite then return nil,L["The invitation API is unavailable."] end
    local ok,result=pcall(invite,name)
    if not ok or result==false then return nil,L["WoW blocked the invitation."] end
    return true
end
function F:ParseMoney(value)
    value=ns.Trim(value):lower()
    local sign=1;if value:sub(1,1)=="-" then sign=-1;value=value:sub(2) elseif value:sub(1,1)=="+" then value=value:sub(2) end
    local gold,decimal=value:match("^(%d+)[.,](%d+)$");local amount
    if gold then
        if #decimal>4 then return nil,L["Gold amounts can have up to four decimal places."] end
        amount=tonumber(gold)*10000+tonumber(decimal..string.rep("0",4-#decimal))
    elseif value:match("^%d+$") then amount=tonumber(value)*10000
    else
        amount=0;local found,seen=false,{}
        local remaining=value:gsub("(%d+)%s*([gsc])",function(n,unit)
            if seen[unit] then seen.bad=true end;seen[unit]=true;found=true
            local a=tonumber(n);if unit~="g" and a>99 then seen.bad=true end
            amount=amount+a*(unit=="g" and 10000 or unit=="s" and 100 or 1)
            return ""
        end)
        if not found or seen.bad or remaining:find("%S") then return nil,L["Enter an amount such as 12.3456 or 12g 34s 56c."] end
    end
    amount=amount*sign
    if not integer(amount,-9999999999,9999999999) or amount==0 then return nil,L["Enter a nonzero amount within the allowed range."] end
    return amount
end
function F:FormatMoney(amount)
    amount=tonumber(amount) or 0;local sign=amount<0 and "-" or "";amount=math.abs(math.floor(amount))
    return string.format("%s%dg %02ds %02dc",sign,math.floor(amount/10000),math.floor(amount/100)%100,amount%100)
end
function F:Book(amount,reason,reference)
    amount=tonumber(amount)
    if not integer(amount,-9999999999,9999999999) or amount==0 then return nil,L["Invalid copper amount."] end
    return self:Create("LEDGER",{string.format("%.0f",amount),ns.Trim(reason),ns.Trim(reference)})
end
function F:LedgerBalance(guild)
    local total=0;for _,r in ipairs(self:List("LEDGER")) do if not guild or r.guild==guild then total=total+tonumber(r.fields[1]) end end
    return total
end
function F:PostNotice(value) return self:Create("NOTICE",{ns.Trim(value)}) end
function F:AddEvent(title,whenText,place) return self:Create("EVENT",{ns.Trim(title),ns.Trim(whenText),ns.Trim(place)}) end
function F:OfferCraft(profession,value) return self:Create("CRAFT",{ns.Trim(profession),ns.Trim(value)}) end
-- Recognize only the bundled game's generated summaries, including 0.4 data.
-- Leave player-entered text and unrelated records untouched.
local gameResults = {Win=L["Win"],Loss=L["Loss"],Draw=L["Draw"],
    Sieg=L["Win"],Niederlage=L["Loss"],Unentschieden=L["Draw"]}
local function gameSummary(f)
    if f[1]=="Tic-tac-toe · Computer" or f[1]=="Drei gewinnt · Computer" then
        local moves=f[3]:match("^([1-9]) moves · local game$") or f[3]:match("^([1-9]) Züge · lokale Partie$")
        if moves and gameResults[f[2]] then
            return L["Tic-tac-toe · Computer"],string.format(L["%s · %d moves · local game"],gameResults[f[2]],tonumber(moves))
        end
    end
    return f[1],f[2].." · "..f[3]
end
function F:FormatRecord(r)
    local f=r.fields
    if ns.Community and ns.Community.FormatRecord then
        local title,detail=ns.Community:FormatRecord(r)
        if title then return title,detail end
    end
    if r.kind=="OFFICE" then return f[1],f[2]
    elseif r.kind=="APPLICATION" then return f[1].." → "..f[2],(f[4]~="" and f[4].." · " or "")..f[3]
    elseif r.kind=="DECISION" then return ({accepted=L["Accepted"],rejected=L["Rejected"],withdrawn=L["Withdrawn"]})[f[2]] or f[2],f[1].." · "..f[3]
    elseif r.kind=="LEDGER" then return self:FormatMoney(f[1]),f[2]..(f[3]~="" and " · "..f[3] or "")
    elseif r.kind=="EVENT" then
        local when=ns.Community.EventSummary(r)
        return f[1],when..(f[3]~="" and " · "..f[3] or "")
    elseif r.kind=="CRAFT" then
        local prefix=ns.RECIPE_PREFIX
        if f[2]:sub(1,#prefix)==prefix then return f[1],string.format(L["Recipes · %s"],f[2]:sub(#prefix+1)) end
        return f[1],f[2]
    elseif r.kind=="GAME" then return gameSummary(f) end
    return f[1] or "",""
end
function F:ExportCSV(kind)
    local function quote(value)
        value=tostring(value or "");if value:match("^%s*[=+@%-]") then value="'"..value end
        return '"'..value:gsub('"','""')..'"'
    end
    local out={L["\"Type\",\"ID\",\"Author\",\"Guild\",\"Time\",\"Source\",\"Content\""]}
    for _,r in ipairs(self:List(kind)) do
        local title,detail=self:FormatRecord(r)
        local row={r.kind,r.id,r.owner,r.guild,r.updated,r.source,title.." "..detail}
        for i,v in ipairs(row) do row[i]=quote(v) end
        out[#out+1]=table.concat(row,",")
    end
    return table.concat(out,"\n")
end
