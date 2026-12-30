local ADDON, ns = ...
local F = { MAX_PER_KIND=1000, sequence=0 }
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
local categories={OFFICE="other",APPLICATION="local",DECISION="local",LEDGER="local",NOTICE="notices",EVENT="events",CRAFT="craft",GAME="other",GROUP="groups",REQUEST="groups",RSVP="events",POLL="polls",VOTE="polls"}
function F:Category(kind) return (ns.RecordCategory and ns:RecordCategory(kind)) or categories[kind] end
function F:CanUse(kind)
    return not ns.Access or (ns.Access:Active() and ns.Access:Can(self:Category(kind)))
end
local function nativeGuild()
    local guild=GetGuildInfo and GetGuildInfo("player")
    return plain(guild) and ns:GuildName(guild) or nil
end
function F:Self()
    local name,realm
    if UnitFullName then name,realm=UnitFullName("player") end
    if not name and UnitName then name,realm=UnitName("player") end
    local guild
    if ns.Access then guild=ns.Access:Active() and ns.Access:Home() or nil
    else guild=GetGuildInfo and GetGuildInfo("player") end
    if not plain(name) or not plain(realm) or not plain(guild) then return nil end
    return name and ns:CanonicalName(realm and realm~="" and (name.."-"..realm) or name),ns:GuildName(guild)
end
function F:CanManage(guild)
    if ns.Access and (not ns.Access:Active() or not ns.Access:Can("manage")) then return false end
    local own=nativeGuild()
    if not own or (guild and ns:GuildName(guild)~=own) then return false end
    local _,_,rank=GetGuildInfo("player")
    return plain(rank) and rank==0
end
function F:CanInvite(targetGuild)
    if ns.Access and (not ns.Access:Active() or not ns.Access:Can("invite")) then return false end
    local guild=nativeGuild();if not guild or (targetGuild and ns:GuildName(targetGuild)~=guild) then return false end
    if CanGuildInvite then return CanGuildInvite()==true end
    if C_GuildInfo and C_GuildInfo.CanInvite then return C_GuildInfo.CanInvite()==true end
    return self:CanManage(guild)
end
function F:CanBook(targetGuild)
    if ns.Access and (not ns.Access:Active() or not ns.Access:Can("local")) then return false end
    local guild=nativeGuild();if not guild or (targetGuild and ns:GuildName(targetGuild)~=guild) then return false end
    local _,_,rank=GetGuildInfo("player")
    return plain(rank) and type(rank)=="number" and (rank==0 or rank==1)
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
        or type(r.fields)~="table" or #r.fields>12 or (r.deleted~=nil and type(r.deleted)~="boolean") then return nil,"Ungültiger Datensatz." end
    if not validFields(r,stored) then return nil,"Ungültiger Inhalt." end
    local bytes=#r.owner+#r.guild+#r.id+80
    for k,v in pairs(r.fields) do
        if type(k)~="number" or k<1 or k>#r.fields or k~=math.floor(k) then return nil,"Ungültige Felder." end
        bytes=bytes+#v
    end
    if bytes>4096 then return nil,"Datensatz zu groß." end
    return {kind=r.kind,id=r.id,owner=r.owner,guild=ns:GuildName(r.guild) or r.guild,created=r.created,
        updated=r.updated,revision=r.revision,fields=ns.Copy(r.fields),deleted=r.deleted==true,
        audience=type(r.audience)=="string" and #r.audience<=2200 and r.audience or nil}
end
function F:Start()
    if self.started then return true end
    if type(GuildLoomData)~="table" then GuildLoomData={schema=1,networks={}} end
    if GuildLoomData.schema~=1 then self.problem="Neuere Suite-Daten: bitte Addon aktualisieren.";return false end
    if type(GuildLoomData.networks)~="table" then GuildLoomData.networks={} end
    self.started=true
    return self:Reconfigure()
end
function F:Reconfigure()
    if not self.started then return self:Start() end
    local faction=UnitFactionGroup and UnitFactionGroup("player") or "Faction"
    local realm=GetNormalizedRealmName and GetNormalizedRealmName() or "Realm"
    self.scope=tostring(realm)..":"..tostring(faction)..":"..ns.db.network
    local saved=GuildLoomData.networks[self.scope]
    if type(saved)~="table" then saved={records={}};GuildLoomData.networks[self.scope]=saved end
    self.store={};self.isolated=type(saved.isolated)=="table" and saved.isolated or {};local counts={}
    local name=self:Self()
    for _,r in pairs(type(saved.records)=="table" and saved.records or {}) do
        local valid=self:Validate(r,true)
        if valid and (counts[valid.kind] or 0)<self.MAX_PER_KIND then
            valid.source=r.source=="local" and "local" or r.source=="guild" and "guild" or "reported"
            if localKinds[valid.kind] and ((ns.Access and valid.source~="local")
                or ((ns.Access or valid.source~="local") and (not name or valid.owner:lower()~=name:lower()))) then
                self.isolated[valid.id]=valid
            else
                self.store[valid.id]=valid;counts[valid.kind]=(counts[valid.kind] or 0)+1
            end
        end
    end
    -- Isolation is reversible: signing back into the original character
    -- restores its own private history without exposing it to an alt.
    if ns.Access and name then
        for id,r in pairs(self.isolated) do
            local valid=self:Validate(r,true)
            if valid and r.source=="local" and localKinds[valid.kind] and same(valid.owner,name) and not self.store[id]
                and (counts[valid.kind] or 0)<self.MAX_PER_KIND then
                valid.source=r.source=="local" and "local" or "reported"
                self.store[id]=valid;self.isolated[id]=nil;counts[valid.kind]=(counts[valid.kind] or 0)+1
            end
        end
    end
    saved.records=self.store;saved.isolated=self.isolated;self.saved=saved
    self.changeSerial=(self.changeSerial or 0)+1
    return true
end
function F:Receive(r,source,sender)
    if not self.started and not self:Start() then return nil,self.problem end
    local valid,err=self:Validate(r);if not valid then return nil,err end
    if source~="local" and localKinds[valid.kind] then return nil,"Bewerbungen, Entscheidungen und Kasse bleiben ausschließlich lokal." end
    if ns.Access then
        if not self:CanUse(valid.kind) then return nil,"Für diesen Bereich fehlt die Verbundberechtigung." end
        local name,home=self:Self()
        if source=="local" then
            if not same(valid.owner,name) or not same(valid.guild,home) then return nil,"Datensatz gehört nicht zu diesem Charakter und seiner Heimat." end
        else
            local peer=type(sender)=="string" and ns.Access:Peer(sender)
            if not peer or not same(valid.owner,sender) or not same(valid.guild,peer.home)
                or not ns.Access:PeerCan(sender,self:Category(valid.kind)) then return nil,"Unbestätigte Datenquelle." end
            if valid.kind=="OFFICE" and not ns.Access:PeerCan(sender,"manage") then return nil,"Die Quelle darf keine Ämter melden." end
        end
    end
    if source~="local" and ns.RecordCategory and ns.Allows then
        local category=ns:RecordCategory(valid.kind)
        if category and not ns:Allows(valid.guild,category,"receive") then return nil,"Empfang dieser Datenart ist nicht freigegeben." end
    end
    local name=self:Self()
    if source~="local" and name and valid.owner:lower()==name:lower() then return nil,"Eigene Daten werden nicht aus Fremdmeldungen überschrieben." end
    local old=self.store[valid.id]
    if old and (old.owner:lower()~=valid.owner:lower() or old.kind~=valid.kind or old.guild~=valid.guild
        or old.created~=valid.created or old.revision>=valid.revision or old.updated>valid.updated) then return false,"Bereits bekannt oder widersprüchlich." end
    if not old then
        local count=0;for _,record in pairs(self.store) do if record.kind==valid.kind then count=count+1 end end
        if count>=self.MAX_PER_KIND then return nil,"Speichergrenze für "..valid.kind.." erreicht. Vorhandene Daten bleiben erhalten." end
    end
    valid.source=source=="local" and "local" or source=="guild" and "guild" or "reported"
    self.store[valid.id]=valid;self.changeSerial=(self.changeSerial or 0)+1;ns:Changed();return true
end
function F:AllRecords()
    local result={}
    local name=self:Self()
    for _,r in pairs(self.store or {}) do
        local mine=(not ns.Access and r.source=="local") or (name and r.owner:lower()==name:lower())
        local visible=not localKinds[r.kind] or mine
        if ns.Access and not self:Visible(r) then visible=false end
        local category=ns.RecordCategory and ns:RecordCategory(r.kind)
        if visible and not mine and category and ns.Allows and not ns:Allows(r.guild,category,"receive") then visible=false end
        if visible and ns:IsMemberGuild(r.guild) then result[#result+1]=ns.Copy(r) end
    end
    table.sort(result,function(a,b) if a.updated~=b.updated then return a.updated>b.updated end return a.id<b.id end)
    return result
end
function F:OwnRecords()
    local name=self:Self();local result={}
    for _,r in ipairs(self:AllRecords()) do if name and r.owner:lower()==name:lower() then result[#result+1]=r end end
    return result
end
function F:List(kind,search)
    local rows={};search=ns.Trim(search):lower()
    for _,r in ipairs(self:AllRecords()) do
        if r.kind==kind and not r.deleted then
            local haystack=r.owner.." "..r.guild.." "..table.concat(r.fields," ")
            if search=="" or haystack:lower():find(search,1,true) then rows[#rows+1]=r end
        end
    end
    return rows
end
function F:Visible(r)
    if not ns.Access then return true end
    if not r or not self:CanUse(r.kind) then return false end
    local name,home=self:Self()
    if same(r.owner,name) then return same(r.guild,home) and (not localKinds[r.kind] or r.source=="local") end
    if localKinds[r.kind] then return false end
    local peer=ns.Access:Peer(r.owner)
    local category=self:Category(r.kind)
    return peer and same(peer.home,r.guild) and ns.Access:PeerCan(r.owner,category)
        and (r.kind~="OFFICE" or ns.Access:PeerCan(r.owner,"manage"))
        and (not ns.Allows or ns:Allows(r.guild,category,"receive")) or false
end
function F:Find(id)
    local r=self.store and self.store[id]
    return r and self:Visible(r) and ns.Copy(r) or nil
end
function F:Allowed(kind,fields,recordGuild)
    if not self:CanUse(kind) then return nil,"Für diesen Bereich fehlt die Verbundberechtigung." end
    local name,guild=self:Self()
    if not name or not guild then return nil,"Deine Gilde gehört nicht zum Verbund." end
    if kind=="OFFICE" and not self:CanManage(recordGuild or guild) then return nil,"Ämter vergibt der native Gildenleiter der betroffenen Gilde." end
    if kind=="LEDGER" and not self:CanBook(recordGuild or guild) then return nil,"Kassenbuch: Gildenleitung oder nativer Rang 1 der betroffenen Gilde erforderlich." end
    if kind=="APPLICATION" and (ns:CanonicalName(fields[1]) or ""):lower()~=name:lower()
        and (not self:CanInvite() or ns:GuildName(fields[2])~=guild) then return nil,"Fremde Bewerber erfasst ein einladungsberechtigtes Mitglied ihrer Zielgilde." end
    if kind=="DECISION" then
        local a=self:Find(fields[1])
        if not a or a.kind~="APPLICATION" or a.deleted then return nil,"Bewerbung nicht gefunden." end
        if fields[2]=="withdrawn" then
            if a.owner:lower()~=name:lower() then return nil,"Nur die eigene Bewerbung kann zurückgezogen werden." end
        elseif not self:CanInvite() or ns:GuildName(a.fields[2])~=guild then return nil,"Entscheidungen trifft ein einladungsberechtigtes Mitglied der Zielgilde." end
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
    if type(fields)~="table" or not kinds[kind] then return nil,"Unbekannter Datentyp." end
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
    if not old or old.deleted or not name or old.owner:lower()~=name:lower() then return nil,"Nur eigene aktive Einträge lassen sich ändern." end
    if type(fields)~="table" then return nil,"Ungültige Felder." end
    if old.kind=="POLL" then
        for _,vote in ipairs(self:List("VOTE")) do if vote.fields[1]==old.id then return nil,"Eine Umfrage mit abgegebenen Stimmen wird nicht nachträglich verändert." end end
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
    if not old or old.deleted or not name or old.owner:lower()~=name:lower() then return nil,"Nur eigene Einträge lassen sich entfernen." end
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
    if not self:CanInvite() then return nil,"Keine native Einladungsberechtigung." end
    return self:Create("APPLICATION",{ns:CanonicalName(name) or "",ns:GuildName(guild) or "",ns.Trim(note),ns.Trim(role)})
end
function F:Decide(id,status,note) return self:Create("DECISION",{id,status,ns.Trim(note)}) end
function F:Invite(name)
    name=ns:CanonicalName(name)
    if not name or not self:CanInvite() then return nil,"Keine native Einladungsberechtigung oder ungültiger Name." end
    if InCombatLockdown and InCombatLockdown() then return nil,"Einladung bitte außerhalb des Kampfes auslösen." end
    local invite=C_GuildInfo and C_GuildInfo.Invite or GuildInvite
    if not invite then return nil,"Einladungs-API nicht verfügbar." end
    local ok=pcall(invite,name)
    if not ok then return nil,"WoW hat die Einladungsaktion blockiert." end
    return true
end
function F:ParseMoney(value)
    value=ns.Trim(value):lower()
    local sign=1;if value:sub(1,1)=="-" then sign=-1;value=value:sub(2) elseif value:sub(1,1)=="+" then value=value:sub(2) end
    local gold,decimal=value:match("^(%d+)[.,](%d+)$");local amount
    if gold then
        if #decimal>4 then return nil,"Goldbeträge erlauben höchstens vier Nachkommastellen." end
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
        if not found or seen.bad or remaining:find("%S") then return nil,"Betrag z. B. 12,3456 oder 12g 34s 56c." end
    end
    amount=amount*sign
    if not integer(amount,-9999999999,9999999999) or amount==0 then return nil,"Betrag muss ungleich null und innerhalb der Grenze sein." end
    return amount
end
function F:FormatMoney(amount)
    amount=tonumber(amount) or 0;local sign=amount<0 and "-" or "";amount=math.abs(math.floor(amount))
    return string.format("%s%dg %02ds %02dc",sign,math.floor(amount/10000),math.floor(amount/100)%100,amount%100)
end
function F:Book(amount,reason,reference)
    amount=tonumber(amount)
    if not integer(amount,-9999999999,9999999999) or amount==0 then return nil,"Ungültiger Kupferbetrag." end
    return self:Create("LEDGER",{string.format("%.0f",amount),ns.Trim(reason),ns.Trim(reference)})
end
function F:LedgerBalance(guild)
    local total=0;for _,r in ipairs(self:List("LEDGER")) do if not guild or r.guild==guild then total=total+tonumber(r.fields[1]) end end
    return total
end
function F:PostNotice(value) return self:Create("NOTICE",{ns.Trim(value)}) end
function F:AddEvent(title,whenText,place) return self:Create("EVENT",{ns.Trim(title),ns.Trim(whenText),ns.Trim(place)}) end
function F:OfferCraft(profession,value) return self:Create("CRAFT",{ns.Trim(profession),ns.Trim(value)}) end
function F:FormatRecord(r)
    local f=r.fields
    if ns.Community and ns.Community.FormatRecord then
        local title,detail=ns.Community:FormatRecord(r)
        if title then return title,detail end
    end
    if r.kind=="OFFICE" then return f[1],f[2]
    elseif r.kind=="APPLICATION" then return f[1].." → "..f[2],(f[4]~="" and f[4].." · " or "")..f[3]
    elseif r.kind=="DECISION" then return ({accepted="Angenommen",rejected="Abgelehnt",withdrawn="Zurückgezogen"})[f[2]] or f[2],f[1].." · "..f[3]
    elseif r.kind=="LEDGER" then return self:FormatMoney(f[1]),f[2]..(f[3]~="" and " · "..f[3] or "")
    elseif r.kind=="EVENT" then return f[1],f[2].." · "..f[3]
    elseif r.kind=="CRAFT" then return f[1],f[2]
    elseif r.kind=="GAME" then return f[1],f[2].." · "..f[3] end
    return f[1] or "",""
end
function F:ExportCSV(kind)
    local function quote(value)
        value=tostring(value or "");if value:match("^%s*[=+@%-]") then value="'"..value end
        return '"'..value:gsub('"','""')..'"'
    end
    local out={'"Typ","ID","Autor","Gilde","Zeit","Quelle","Inhalt"'}
    for _,r in ipairs(self:List(kind)) do
        local title,detail=self:FormatRecord(r)
        local row={r.kind,r.id,r.owner,r.guild,r.updated,r.source,title.." "..detail}
        for i,v in ipairs(row) do row[i]=quote(v) end
        out[#out+1]=table.concat(row,",")
    end
    return table.concat(out,"\n")
end
