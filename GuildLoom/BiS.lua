-- That's My BiS snapshots are local. Only the loot module can publish a selection.
local _, ns = ...
local L = ns.L
local B = {
    title=L["That's My BiS"],
    description=L["Import wishlists, priorities and item notes. Export awarded loot for That's My BiS."],
    Open=function() ns.LootUI:Open("bis") end,
}
local MAX_BYTES, MAX_ROWS, PAGE = 2097152, 10000, 150
local kinds = { prio=1, wishlist=2, received=3, note=4 }
local function active()
    return B.enabled and B.db and ns.Plugins:Active()
end
local function trim(s)
    -- An unanchored '%s+$' backtracks quadratically on long interior spaces.
    local first=s:find("%S")
    if not first then return "" end
    local last=#s
    while last>first and s:sub(last,last):find("%s") do last=last-1 end
    return s:sub(first,last)
end
local function fail(message) error(message,0) end
local function limit() fail(L["Import limit exceeded. Use a smaller export (2 MiB, 10,000 rows)."]) end
local function badCSV() fail(L["Invalid CSV. Check the quotes, headers and column counts."]) end
local function badJSON() fail(L["Invalid Gargul data. Choose Raw on the That's My BiS export page."]) end
local function formatError()
    fail(L["Paste a That's My BiS loot CSV, guild item notes CSV or Gargul Raw JSON."])
end
local function text(s, size)
    if s==nil then return "" end
    if type(s)~="string" and type(s)~="number" then return nil end
    -- Do not let pasted links, texture tags or escape sequences reach FontStrings.
    s=tostring(s)
    if #s>size then return nil end
    s=trim((s:gsub("[%c]"," "):gsub("|","/")))
    if #s<=size then return s end
end
local function number(s,max)
    if type(s)=="string" and #s<=10 and s:match("^%d+$") then s=tonumber(s) end
    if type(s)=="number" and s>0 and s<=max and s%1==0 then return s end
end
local function flag(s)
    s=type(s)=="string" and s:lower() or s
    return s==true or s=="1" or s=="true" or s=="yes" or s=="os"
end
local function lineError(i)
    fail(string.format(L["Invalid item, player or value in record %d. Check your export."],i))
end

-- A character may win the same item on multiple nights. A fulfilled wish is
-- still a wish, not evidence that an award happened.
local function key(r,byDate)
    local award=""
    if r.kind=="received" then
        award=not byDate and r.importID and r.importID~="" and r.importID or r.date or ""
    end
    return table.concat({r.kind,r.itemID,r.name:lower(),r.offspec and "OS" or "MS",award},"\031")
end
-- SavedVariables may have been edited outside WoW. Do not feed malformed
-- rows to the comparator, a tooltip or the sharing module.
local function usable(r)
    if type(r)~="table" or not kinds[r.kind] or type(r.itemID)~="number"
        or not number(r.itemID,100000000) or type(r.name)~="string" or #r.name>120
        or r.name:find("[%c|]") or (r.kind~="note" and r.name=="") then return false end
    if r.rank~=nil and (type(r.rank)~="number" or not number(r.rank,1000000)) then return false end
    if r.item~=nil and type(r.item)~="string" or r.class~=nil and type(r.class)~="string"
        or r.spec~=nil and type(r.spec)~="string" or r.note~=nil and type(r.note)~="string" then return false end
    if r.date~=nil and type(r.date)~="string" then return false end
    if r.importID~=nil and type(r.importID)~="string" then return false end
    return true
end
local function add(p,r)
    p.read=p.read+1
    if p.read>MAX_ROWS then limit() end
    if not kinds[r.kind] or not number(r.itemID,100000000) then lineError(p.read) end
    if r.kind~="note" and (not r.name or r.name=="" or r.name:find("[/|%c]")) then lineError(p.read) end
    if not r.item or not r.note or not r.name or not r.class or not r.spec or not r.date or not r.importID then
        lineError(p.read)
    end
    p.replace[r.kind]=true
    local k=key(r)
    if p.seen[k] then p.duplicates=p.duplicates+1;return end
    p.seen[k]=true
    p.rows[#p.rows+1]=r
end

-- Read records in one pass. Quoted cells may span lines and contain doubled
-- quotes. No evaluation, pattern expansion or per-character string building.
local function csv(data, consume)
    local delimiter=data:match("^[^,;\t\r\n]*([,;\t])")
    if not delimiter then formatError() end
    local specials="["..delimiter.."\"\r\n]"
    local i,n,fields=1,#data,{}
    while i<=n do
        local value
        if data:sub(i,i)=='"' then
            local start=i
            i=i+1
            local pieces={}
            repeat
                local j=data:find('"',i,true)
                if not j then badCSV() end
                if j-start>32770 then limit() end
                pieces[#pieces+1]=data:sub(i,j-1)
                i=j+1
                if data:sub(i,i)~='"' then break end
                i=i+1
            until false
            value=table.concat(pieces,'"')
            while data:sub(i,i)==" " do i=i+1 end
        else
            local j=data:find(specials,i) or n+1
            value=data:sub(i,j-1);i=j
        end
        if #value>16384 or #fields>=64 then limit() end
        fields[#fields+1]=trim(value)
        local c=data:sub(i,i)
        i=i+1
        if c==delimiter then
            if i>n then fields[#fields+1]="" end
        elseif c=="" or c=="\r" or c=="\n" then
            if c=="\r" and data:sub(i,i)=="\n" then i=i+1 end
            if #fields>1 or fields[1]~="" then consume(fields) end
            fields={}
        else badCSV() end
    end
    if #fields>0 then consume(fields) end
end
local function normalize(value) return (value:lower():gsub("[ _%-]","")) end
local function joinNotes(...)
    local parts={}
    for i=1,select("#",...) do
        local v=select(i,...)
        if v~=nil and v~="" then parts[#parts+1]=v end
    end
    return text(table.concat(parts," · "),2048)
end
local function parseCSV(data,p)
    local header,columns,notesOnly={},nil,false
    local types={wishlist="wishlist",prio="prio",priority="prio",received="received",
        lootreceived="received",note="note",itemnote="note"}
    csv(data,function(row)
        if not columns then
            columns=#row
            for i,v in ipairs(row) do
                local k=normalize(v)
                if k=="" or header[k] then badCSV() end
                header[k]=i
            end
            notesOnly=header.id and header.name and (header.guildnote or header.prionote) and not header.itemid
            if not notesOnly and not header.itemid then formatError() end
            return
        end
        local function get(...)
            for i=1,select("#",...) do
                local v=row[header[select(i,...)]]
                if v and v~="" then return v end
            end
            return ""
        end
        local raw=normalize(get("type","kind","recordtype"))
        local k=notesOnly and "note" or types[raw]
        if raw=="" and not k then
            if header.wishlist or header.wishlistrank then k="wishlist"
            elseif header.prio or header.priorank then k="prio"
            elseif header.player and header.id and header.response then k="received"
            elseif header.receivedat and not header.sortorder then k="received" end
        end
        if not k then formatError() end
        -- Historical combined exports omit the final two source columns on
        -- item_note rows. Do not silently accept truncated award records.
        if #row~=columns and not (k=="note" and #row==columns-2 and header.instancename==columns-1
            and header.sourcename==columns) then badCSV() end
        local id=number(get(notesOnly and "id" or "itemid"),999999999)
        local item=get(notesOnly and "name" or "itemname","item")
        local rank=get("sortorder","order","rank","priorank","wishlistrank","prio","wishlist")
        local receivedAt=get("receivedat")
        local name=k=="note" and "" or get("charactername","player","character","name","winner")
        local note=get("note","publicnote")
        if rank=="" or rank=="0" then rank=nil
        else rank=number(rank,99999);if not rank then lineError(p.read+1) end end
        if name:find("[%c|]") then lineError(p.read+1) end
        if k=="note" or get("itemnote","guildnote","itemprionote","prionote","itemtierlabel","tierlabel","itemtier","tier")~="" then
            note=joinNotes(note,get("itemnote","guildnote"),get("itemprionote","prionote"),
                get("itemtierlabel","tierlabel","itemtier","tier"))
        else note=text(note,2048) end
        -- Explicit allow-list. Account, officer and character notes stay out.
        add(p,{kind=k,itemID=id,item=text(item:match("%[([^%[%]]*)%]") or item,160),
            name=text(name,120),class=text(get("characterclass","class"),48),
            spec=text(get("characterspec","spec","specialization"),48),rank=rank,
            note=note,date=text(get("receivedat","date","createdat"),48),
            importID=text(get("importid","id"),128),offspec=flag(get("isoffspec","offspec","os"))
                or get("response"):lower():find("offspec",1,true)~=nil,
            received=k=="received" or receivedAt~="" or flag(get("received","isreceived"))})
    end)
end

-- TMB's Gargul "Raw" view is JSON. The compact copy button produces a
-- compressed payload, which is deliberately not decompressed in the client.
local function utf8(n)
    local f=math.floor
    if n<128 then return string.char(n) end
    if n<2048 then return string.char(192+f(n/64),128+n%64) end
    if n<65536 then return string.char(224+f(n/4096),128+f(n/64)%64,128+n%64) end
    return string.char(240+f(n/262144),128+f(n/4096)%64,128+f(n/64)%64,128+n%64)
end
local function json(data)
    local i,nodes=1,0
    local function skip() i=data:find("[^ \t\n\r]",i) or #data+1 end
    local function take(c)
        if data:sub(i,i)==c then i=i+1;return true end
    end
    local function hex()
        local h=data:sub(i,i+3)
        if not h:match("^%x%x%x%x$") then badJSON() end
        i=i+4;return tonumber(h,16)
    end
    local escape={['"']='"',["\\"]="\\",["/"]="/",n="\n",r="\r",t="\t",b="\b",f="\f"}
    local function str()
        if not take('"') then badJSON() end
        local parts={}
        while true do
            local j=data:find('["\\%c]',i)
            if not j then badJSON() end
            parts[#parts+1]=data:sub(i,j-1);i=j
            if take('"') then return table.concat(parts) end
            if not take("\\") then badJSON() end
            local c=data:sub(i,i);i=i+1
            if c=="u" then
                local u=hex()
                if u>=55296 and u<=56319 then
                    if not take("\\") or not take("u") then badJSON() end
                    local low=hex()
                    if low<56320 or low>57343 then badJSON() end
                    u=65536+(u-55296)*1024+low-56320
                elseif u>=56320 and u<=57343 then badJSON() end
                parts[#parts+1]=utf8(u)
            elseif escape[c] then parts[#parts+1]=escape[c] else badJSON() end
        end
    end
    -- This schema only uses object/array/string/unsigned integer values.
    local function read(depth)
        nodes=nodes+1;if nodes>60000 or depth>6 then limit() end
        skip()
        local c=data:sub(i,i)
        if c=='"' then return str() end
        if c=="{" or c=="[" then
            local object=c=="{"
            local closing=object and "}" or "]"
            i=i+1;skip()
            local t={}
            if take(closing) then return t end
            repeat
                local k=#t+1
                if object then
                    skip();k=str();skip()
                    if t[k]~=nil or not take(":") then badJSON() end
                end
                t[k]=read(depth+1);skip()
                if take(closing) then return t end
            until not take(",")
            badJSON()
        end
        local raw=data:match("^%d+",i)
        if not raw or #raw>10 or raw:match("^0%d") then badJSON() end
        i=i+#raw;return tonumber(raw)
    end
    local root=read(0);skip()
    if i<=#data or type(root)~="table" or type(root.wishlists)~="table" then badJSON() end
    return root
end
local function parseGargul(data,p)
    local root=json(data)
    for id,entries in pairs(root.wishlists) do
        if type(entries)~="table" or not number(id,999999999) then badJSON() end
        for index,value in pairs(entries) do
            if type(index)~="number" or type(value)~="string" or #value>200 then badJSON() end
            -- WoW edit boxes can double every vertical bar on paste.
            value=value:gsub("||","|")
            local name,rank,k=value:match("^([^|]+)|(%d+)|([12])|%d+$")
            if not name then name,rank,k=value:match("^([^|]+)|(%d+)|([12])$") end
            rank=number(rank,99999)
            if not name or not rank or name:find("%c") then badJSON() end
            local who,offspec=name:gsub("%([Oo][Ss]%)$","")
            add(p,{kind=k=="1" and "prio" or "wishlist",itemID=number(id,999999999),
                item="",name=text(who,120),class="",spec="",rank=rank,note="",date="",
                importID="",offspec=offspec>0,received=false})
        end
    end
    local notes={}
    local function put(id,field,value)
        id=number(id,999999999)
        if not id or not text(value,2048) then badJSON() end
        notes[id]=notes[id] or {}
        notes[id][field]=value
    end
    for _,field in ipairs({"notes","tiers"}) do
        if root[field] and type(root[field])~="table" then badJSON() end
        for id,value in pairs(root[field] or {}) do put(id,field,value) end
    end
    if root.loot and type(root.loot)~="string" then badJSON() end
    for line in (root.loot or ""):gmatch("[^\r\n]+") do
        local id,priority=line:match("^(%d+) *> *(.*)$")
        put(id,"priority",priority)
    end
    for id,v in pairs(notes) do
        add(p,{kind="note",itemID=id,item="",name="",class="",spec="",rank=nil,
            note=joinNotes(v.notes,v.priority,v.tiers),date="",importID="",offspec=false,received=false})
    end
    p.replace={prio=true,wishlist=true,note=true}
end

local function less(a,b)
    if a.itemID~=b.itemID then return a.itemID<b.itemID end
    if a.kind~=b.kind then return kinds[a.kind]<kinds[b.kind] end
    if (a.rank or 100000)~=(b.rank or 100000) then return (a.rank or 100000)<(b.rank or 100000) end
    if a.name~=b.name then return a.name<b.name end
    return (a.date or "")>(b.date or "")
end
local function preview(data)
    if type(data)~="string" then formatError() end
    if #data>MAX_BYTES then limit() end
    data=data:gsub("^\239\187\191",""):gsub("^%s+","")
    if data=="" or data:find("%z") then formatError() end
    local p={read=0,duplicates=0,seen={},rows={},warnings={},replace={}}
    if data:sub(1,1)=="{" then parseGargul(data,p) else parseCSV(data,p) end
    p.seen=nil;p.count=#p.rows
    if p.count==0 then fail(L["No items found. Your saved lists will stay unchanged."]) end
    local labels={wishlist=L["Wishlists"],prio=L["Priorities"],received=L["Received"],note=L["Item notes"]}
    local names={}
    for _,k in ipairs({"wishlist","prio","received","note"}) do
        if p.replace[k] then
            names[#names+1]=labels[k]
            p.kind=p.kind and "combined" or k
        end
    end
    p.summary=string.format(L["%d entries · Replaces %s"],p.count,table.concat(names,", "))
    if p.duplicates>0 then
        p.warnings[1]=string.format(L["%d duplicates ignored. The first entry wins."],p.duplicates)
    end
    table.sort(p.rows,less)
    return p
end
function B:Preview(data)
    self.pending=nil
    if not active() then return nil,L["Access restricted"] end
    local ok,p=pcall(preview,data)
    if not ok then return nil,p end
    self.pending=p
    return p
end
function B:Invalidate()
    self.all,self.items=nil,nil
end
local function changed()
    B.pending=nil
    B:Invalidate()
    if ns.Loot and ns.Loot.Changed then ns.Loot:Changed() end
end
function B:LocalRows()
    return active() and self.db.rows or {}
end
function B:Apply(p)
    if not active() or not p or p~=self.pending then
        return nil,L["Preview the current export again before applying it."]
    end
    local nextRows={}
    -- Single-list exports must not erase unrelated lists or award history.
    for _,r in ipairs(self:LocalRows()) do
        if not p.replace[r.kind] then nextRows[#nextRows+1]=r end
    end
    if #nextRows+#p.rows>MAX_ROWS then
        return nil,L["Too many stored entries. Clear old lists or import a smaller selection."]
    end
    for _,r in ipairs(p.rows) do nextRows[#nextRows+1]=r end
    self.db.rows=nextRows
    changed()
    return true
end
function B:Clear()
    if not active() then return nil,L["Access restricted"] end
    self.db.rows={}
    changed()
    return true
end

-- Rebuild once after an import or a sharing change, never scan the whole
-- network for every item tooltip or loot council candidate.
local function index()
    local all,items,seen={},{},{}
    local function collect(rows,shared)
        for _,r in ipairs(rows) do
            if not shared or usable(r) then
                local k=key(r,shared)
                if not seen[k] then
                    seen[k]=true
                    all[#all+1]=r
                end
                -- Public rows omit import IDs. Suppress the broadcast copy but
                -- retain multiple local awards that have distinct original IDs.
                if not shared and r.kind=="received" then seen[key(r,true)]=true end
            end
        end
    end
    collect(B:LocalRows())
    if ns.Loot and ns.Loot.SharedRows then collect(ns.Loot:SharedRows() or {},true) end
    table.sort(all,less)
    for _,r in ipairs(all) do
        local group=items[r.itemID] or {}
        group[#group+1]=r;items[r.itemID]=group
    end
    B.all,B.items=all,items
end
function B:Rows(itemID,kind)
    if not active() then return {} end
    if not self.all then index() end
    local rows=itemID==nil and self.all or self.items[tonumber(itemID)] or {}
    if not kind then return rows end
    local filtered={}
    for _,r in ipairs(rows) do
        if r.kind==kind then filtered[#filtered+1]=r end
    end
    return filtered
end
local function short(r)
    local label=r.kind=="prio" and L["Prio"] or L["Wish"]
    return label..(r.rank and " #"..r.rank or "")..(r.offspec and " (OS)" or "")
end
function B:Priority(name,itemID)
    if not active() or (issecretvalue and (issecretvalue(name) or issecretvalue(itemID)))
        or type(name)~="string" or not itemID then return end
    local who=name:lower()
    local canonical=ns:CanonicalName(name)
    for _,r in ipairs(self:Rows(itemID)) do
        if (r.kind=="prio" or r.kind=="wishlist") and not r.received then
            if who==r.name:lower() then return short(r) end
            local player=ns:CanonicalName(r.name)
            if canonical and player and canonical:lower()==player:lower() then return short(r) end
        end
    end
end

-- RCLootCouncil's importer checks all 23 column names, including order and
-- case. TMB uses the original award ID to identify repeat submissions.
local header="player,date,time,id,item,itemID,itemString,response,votes,class,instance,boss,difficultyID,mapID,groupSize,gear1,gear2,responseID,isAwardReason,subType,equipLoc,note,owner"
local function cell(v)
    local s=tostring(v or ""):gsub("[%c]"," "):gsub("|","/")
    -- CSV quoting does not by itself stop spreadsheets interpreting formulas.
    local prefix=s:gsub("\239\187\191",""):gsub("^%s+","")
    if prefix:match("^[=+@%-]") or prefix:match("^＝") or prefix:match("^＋")
        or prefix:match("^－") or prefix:match("^＠") then s="'"..s end
    if s:find('[,"]') then return '"'..s:gsub('"','""')..'"' end
    return s
end
local function exportLine(r)
    local stamp=tonumber(r.time) or tonumber(r.id:match("^(%d+)"))
    local clock=date or (os and os.date)
    local day,hour="",""
    if clock and stamp then
        local utc=clock("!*t",stamp)
        day=string.format("%04d/%02d/%02d",utc.year,utc.month,utc.day)
        hour=string.format("%02d:%02d:%02d",utc.hour,utc.min,utc.sec)
    end
    local link=r.item or ""
    local item=link:match("%[([^%[%]]*)%]") or link
    local itemString=link:match("(item:[%d:%-]+)") or "item:"..r.itemID
    local response=r.response or ""
    if r.offspec and not response:lower():find("offspec",1,true) then response="Offspec" end
    -- RCLC's owner is the previous item holder, not the player reporting it.
    -- Neither officer notes nor locally imported TMB fields are copied here.
    local values={r.name,day,hour,r.id,item,r.itemID,itemString,response,"",r.class or "",
        r.instance or "",r.boss or "","","","","","",r.responseID or (r.offspec and 2 or 1),
        r.isAwardReason and "true" or "false","","","",""}
    for i=1,#values do values[i]=cell(values[i]) end
    return table.concat(values,",")
end
function B:Export(history,page)
    if not active() then return nil,0,0 end
    history=history or (ns.Loot and ns.Loot:History()) or {}
    local seen,awards={},{}
    for _,r in ipairs(history) do
        if not r.shared and type(r.id)=="string" and r.id:match("^%d+%-%d+$") and not seen[r.id]
            and type(r.name)=="string" and r.name~="" and number(r.itemID,999999999) then
            seen[r.id]=true;awards[#awards+1]=r
        end
    end
    if #awards==0 then return nil,0,0 end
    local pages=math.ceil(#awards/PAGE)
    page=math.min(number(page,100000) or 1,pages)
    local lines={header}
    for i=(page-1)*PAGE+1,math.min(page*PAGE,#awards) do lines[#lines+1]=exportLine(awards[i]) end
    return table.concat(lines,"\r\n").."\r\n",pages,#awards
end

function B:Tooltips() return active() and self.db.tooltips~=false end
function B:SetTooltips(enabled)
    if not active() then return false end
    self.db.tooltips=enabled==true
    return true
end
local function append(tooltip,data)
    if not B:Tooltips() or not tooltip or not tooltip.AddLine or (issecretvalue and issecretvalue(data)) then return end
    local id=data and data.id
    if issecretvalue and issecretvalue(id) then return end
    if not id and tooltip.GetItem then
        local _,link=tooltip:GetItem()
        if issecretvalue and issecretvalue(link) then return end
        id=type(link)=="string" and link:match("item:(%d+)")
    end
    if not id then return end
    local rows=B:Rows(id)
    if #rows==0 then return end
    local count=0
    for _,r in ipairs(rows) do
        if not r.received and (r.kind=="prio" or r.kind=="wishlist") then
            count=count+1
            if count==1 then tooltip:AddLine(B.title,0.2,0.8,1) end
            if count<=5 then tooltip:AddLine(short(r).." · "..r.name,0.93,0.94,1) end
        end
    end
    if count>5 then tooltip:AddLine(string.format(L["+%d more"],count-5),0.7,0.75,0.8) end
end
local function hook(tooltip,data)
    -- Blizzard can restrict tooltip values during combat. Leave those alone.
    if B.enabled then pcall(append,tooltip,data) end
end
local function installHooks()
    if B.hooked then return end
    local post=TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    local item=Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if post and item and pcall(post,item,hook) then B.hooked=true;return end
    for _,tooltip in pairs({GameTooltip,ItemRefTooltip}) do
        if tooltip and tooltip.HookScript and pcall(tooltip.HookScript,tooltip,"OnTooltipSetItem",hook) then B.hooked=true end
    end
end
function B:Enable()
    self.pending=nil
    self:Invalidate()
    local rows={}
    for i,r in ipairs(type(self.db.rows)=="table" and self.db.rows or {}) do
        if i>MAX_ROWS then break end
        if usable(r) then rows[#rows+1]=r end
    end
    self.db.rows=rows
    installHooks()
end
function B:Disable()
    self.pending=nil
    self:Invalidate()
end
ns.BiS=ns.Plugins:Register("bis",B)
