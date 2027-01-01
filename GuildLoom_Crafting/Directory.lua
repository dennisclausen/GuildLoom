local addon=...
if not GuildLoom_BundledPlugin then return end
local ns=GuildLoom_BundledPlugin(addon)
if not ns then return end
local A,F=ns.Network,ns.Features
local D={}
ns.CraftDirectory=D

-- WoW's Lua 5.1 string.lower only handles ASCII consistently. Treat common
-- German keyboard substitutions as equivalent without changing player names.
local function lower(s) return (s:gsub("[A-Z]",string.lower)) end
local function fold(s)
    if not s:find("[\128-\255]") then return s:lower() end
    return (lower(s):gsub("Ä","ae"):gsub("ä","ae"):gsub("Ö","oe"):gsub("ö","oe")
        :gsub("Ü","ue"):gsub("ü","ue"):gsub("ß","ss"):gsub("ẞ","ss"))
end
local function decode(part)
    local flag,name=part:match("^%[Q([034])%] (.+)$")
    if not name then return part end
    return (name:gsub("~([~s])",{s="/",["~"]="~"})),flag~="0" and tonumber(flag) or nil
end
local function sameSource(cache,records,localData,profiles)
    if not cache or #records~=#cache.records then return false end
    for i,r in ipairs(records) do
        local old=cache.records[i]
        if old.id~=r.id or old.revision~=r.revision or old.owner~=r.owner or old.guild~=r.guild
            or old.fields[1]~=r.fields[1] or old.fields[2]~=r.fields[2] then return false end
    end
    for k,t in pairs(localData) do
        local old=cache.scans[k]
        if not old or old.list~=t.list or old.quality~=t.quality then return false end
    end
    for k in pairs(cache.scans) do if not localData[k] then return false end end
    for k,profile in pairs(profiles) do if cache.profiles[k]~=profile then return false end end
    return true
end
local function index()
    -- Always re-evaluate the authorized view. The cached index stores no
    -- permission decisions. Peer expiration can change it without a write.
    local records=F:CraftSources()
    local self,home=F:Self()
    local scans,profiles={},{}
    local function profile(owner)
        if profiles[owner] then return end
        local alias,main
        if ns.Access.Profile then alias,main=ns.Access:Profile(owner) end
        profiles[owner]=(alias or "").." "..(main or "")
    end
    for _,r in ipairs(records) do profile(r.owner) end
    if self and home then
        profile(self)
        for profession,list in pairs(A.recipes) do
            scans[profession]={list=list,quality=A.recipeQualities and A.recipeQualities[profession]}
        end
    end
    local old=D.cache
    if old and (old.me~=self or old.home~=home or old.network~=ns.db.network) then old=nil end
    if sameSource(old,records,scans,profiles) then return old end
    local cache={me=self,home=home,network=ns.db.network,records=records,scans=scans,profiles=profiles,
        rows={},professions={},shared={},batches={}}
    local seen,professionKeys,owners,terms={},{},{},{}
    local function remember(profession,key)
        if not professionKeys[profession] then
            professionKeys[profession]=key or fold(profession)
            cache.professions[#cache.professions+1]=profession
        end
        return professionKeys[profession]
    end
    local function include(row)
        if seen[row.key] then return end
        seen[row.key]=row
        cache.rows[#cache.rows+1]=row
    end
    local batch
    local function add(owner,guild,profession,name,q,offer,isLocal)
        if not name or ns.Trim(name)=="" then return end
        local term=terms[name]
        if not term then
            term={key=lower(name),text=fold(name)}
            terms[name]=term
        end
        local key=lower(owner).."\031"..lower(profession).."\031"..(offer and "o" or "r")..term.key
        if isLocal and seen[key] then
            -- A new personal scan is a private preview until explicitly shared.
            seen[key].quality=q;seen[key].inScan=true
            return
        end
        local meta=owners[owner]
        if not meta then
            meta={player=fold(owner),guild=fold(guild),search=fold(owner.." "..profiles[owner].." "..guild)}
            owners[owner]=meta
        end
        local row={owner=owner,guild=guild,profession=profession,text=name,quality=q,
            isLocal=isLocal,inScan=isLocal,own=owner==self,offer=offer,playerKey=meta.player,guildKey=meta.guild,
            key=key,profKey=remember(profession),textKey=term.text,person=meta.search}
        if batch then batch[#batch+1]=row end
        include(row)
    end
    local prefix=ns.RECIPE_PREFIX
    for _,r in ipairs(records) do
        local prof,body=r.fields[1],r.fields[2]
        -- Receive replaces a record on revision. Reuse immutable remote
        -- batches only while this query still authorizes their owner.
        local prior=old and old.profiles[r.owner]==profiles[r.owner] and old.batches[r]
        if prior then
            cache.batches[r]=prior
            for _,row in ipairs(prior) do remember(prof,row.profKey);include(row) end
        else
            batch=r.owner~=self and {} or nil
            cache.batches[r]=batch
            if body:sub(1,#prefix)==prefix then
                if r.owner==self then cache.shared[prof]=true end
                for part in (body:sub(#prefix+1).." / "):gmatch("(.-) / ") do
                    local name,q=decode(part)
                    add(r.owner,r.guild,prof,name,q,false,false)
                end
            else
                add(r.owner,r.guild,prof,body,nil,true,false)
            end
        end
    end
    batch=nil
    for prof,scan in pairs(scans) do
        for _,name in ipairs(scan.list) do
            add(self,home,prof,name,scan.quality and scan.quality[name],false,true)
        end
    end
    table.sort(cache.professions,function(a,b)
        if professionKeys[a]==professionKeys[b] then return a<b end
        return professionKeys[a]<professionKeys[b]
    end)
    -- Retain the order of surviving rows without keeping expired records.
    if old and old.order then
        cache.order,cache.sorted={},old.sorted
        for _,r in ipairs(old.order) do
            if seen[r.key]==r then
                cache.order[#cache.order+1]=r
                seen[r.key]=nil
            end
        end
        cache.added={}
        for _,r in pairs(seen) do cache.added[#cache.added+1]=r end
    end
    D.cache=cache
    return cache
end
local function matches(row,words)
    for _,word in ipairs(words) do
        if not (row.textKey:find(word,1,true) or row.profKey:find(word,1,true)
            or row.person:find(word,1,true)) then return false end
    end
    return true
end
local function before(a,b,sort)
    if sort=="count" and a.count~=b.count then return a.count>b.count end
    if sort=="quality" and a.quality~=b.quality then return (a.quality or 0)>(b.quality or 0) end
    if sort=="guild" and a.guildKey~=b.guildKey then return a.guildKey<b.guildKey end
    if sort=="profession" and a.profKey~=b.profKey then return a.profKey<b.profKey end
    if sort=="crafter" and a.playerKey~=b.playerKey then return a.playerKey<b.playerKey end
    if a.textKey~=b.textKey then return a.textKey<b.textKey end
    if a.profKey~=b.profKey then return a.profKey<b.profKey end
    if a.playerKey~=b.playerKey then return a.playerKey<b.playerKey end
    if a.owner~=b.owner then return a.owner<b.owner end
    if a.text~=b.text then return a.text<b.text end
    if a.profession~=b.profession then return a.profession<b.profession end
    return not a.offer and b.offer
end
local function ordered(cache,sort)
    if cache.sorted==sort and not cache.added then return cache.order end
    local function less(a,b) return before(a,b,sort) end
    if cache.sorted~=sort then
        cache.order=cache.rows
        table.sort(cache.order,less)
    elseif #cache.added>0 then
        -- Merge new batches into the existing order from the end. During
        -- sync only the newly received rows need to be sorted.
        local order,added=cache.order,cache.added
        table.sort(added,less)
        local i,j=#order,#added
        while j>0 do
            if i>0 and less(added[j],order[i]) then order[i+j]=order[i];i=i-1
            else order[i+j]=added[j];j=j-1 end
        end
    end
    cache.added,cache.sorted=nil,sort
    return cache.order
end
-- Defer harmless additions while the mouse is over a row, but drop
-- removed or newly unauthorized sources even before the pointer moves.
function D:CanDefer()
    if not F.store then return true end
    local cache=self.cache
    if not cache or not F:CanUse("CRAFT") then return false end
    local me,home=F:Self()
    if me~=cache.me or home~=cache.home then return false end
    local visible={}
    for _,r in ipairs(F:CraftSources()) do visible[r]=true end
    for _,r in ipairs(cache.records) do if not visible[r] then return false end end
    return true
end
function D:Find(query,opt)
    if F.CanUse and not F:CanUse("CRAFT") then self.cache=nil;return {},{},{} end
    opt=opt or {}
    local cache=index()
    local mode=opt.mode or "recipes"
    local sort=opt.sort or (mode=="crafters" and "crafter" or mode=="special" and "quality" or "recipe")
    query=fold(ns.Trim(query))
    local id=table.concat({mode,sort,query,opt.guild or "",opt.profession or "",opt.owner or "",opt.quality or 0,opt.preview and "preview" or ""},"\031")
    if cache.id==id then return cache.result,cache.professions,cache.shared end
    local words,rows,people={},{},{}
    for word in query:gmatch("%S+") do words[#words+1]=word end
    local source=mode=="crafters" and cache.rows or ordered(cache,sort)
    for _,r in ipairs(source) do
        if (not opt.guild or opt.guild==r.guild) and (not opt.profession or opt.profession==r.profession)
            and (not opt.owner or opt.owner==r.owner)
            and (not opt.preview or r.inScan)
            and (mode~="special" or ((r.quality==3 or r.quality==4) and (not opt.quality or r.quality==opt.quality)))
            and matches(r,words) then
            if mode~="crafters" then rows[#rows+1]=r
            else
                local person=people[r.owner]
                if not person then
                    person={owner=r.owner,own=r.own,guild=r.guild,playerKey=r.playerKey,guildKey=r.guildKey,
                        textKey=r.playerKey,text=r.owner,professions={},seen={},count=0,offers=0,special=0}
                    people[r.owner]=person
                    rows[#rows+1]=person
                end
                if not person.seen[r.profession] then
                    person.seen[r.profession]=true
                    person.professions[#person.professions+1]=r.profession
                end
                if r.offer then person.offers=person.offers+1 else person.count=person.count+1 end
                if r.quality then person.special=person.special+1 end
            end
        end
    end
    for _,person in pairs(people) do
        table.sort(person.professions,function(a,b) return fold(a)<fold(b) end)
        person.profession=table.concat(person.professions,", ")
        person.profKey=fold(person.profession)
        person.seen=nil
    end
    if mode=="crafters" then table.sort(rows,function(a,b) return before(a,b,sort) end) end
    cache.id,cache.result=id,rows
    return rows,cache.professions,cache.shared
end
