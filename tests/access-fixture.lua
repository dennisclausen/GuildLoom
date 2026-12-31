-- Isolated policy tests start from a GL4 account, just after the client
-- self-check. tests/access.lua covers startup, redemption and peer proofs
-- end to end. Here we control which verified peers the client can see.
local function loadIn(module,env,ns)
    if ns[module] then return end
    local path="GuildLoom/"..module..".lua"
    local chunk,err
    if setfenv then
        chunk,err=loadfile(path)
        if chunk then setfenv(chunk,env) end
    else
        chunk,err=loadfile(path,"t",env)
    end
    assert(chunk,err)("GuildLoom",ns)
end

return function(ns,options)
    options=options or {}
    local env=options.env or _G
    env.GetServerTime=env.GetServerTime or function() return 1700000000 end
    env.UnitFactionGroup=env.UnitFactionGroup or function() return "Horde" end
    local home=options.home or ns.db.guilds[1]
    env.GetGuildInfo=env.GetGuildInfo or function() return home,"Member",3 end
    loadIn("Crypto",env,ns)
    loadIn("Access",env,ns)
    loadIn("ChatGuard",env,ns)
    local a=ns.Access
    local role=options.role or "member"
    local me=assert(ns:CanonicalName(options.name or ns:PlayerName() or "Test Member"))
    local owner=role=="admin" and me or assert(ns:CanonicalName(options.owner or "Test Owner"))
    env.GuildLoomAccess={accounts={}}
    a.account=nil
    a.store,a.verified=env.GuildLoomAccess,true
    -- Create the shared account as its actual owner. Activate a separate
    -- copy for this character without starting a background network ticker.
    a.scope=assert(ns:RealmKey()):lower()..":"..env.UnitFactionGroup("player")
    a.name,a.session=owner,ns.Crypto.SHA256(owner):sub(1,24)
    local info=env.GetGuildInfo
    env.GetGuildInfo=function() return ns.db.guilds[1],"Guild Master",0 end
    local ok,err=a:Create(ns.db.label,ns.db.guilds,ns.Crypto.SHA256("GuildLoom offline policy fixture/"..owner))
    env.GetGuildInfo=info
    assert(ok,err)
    local account=ns.Copy(a.account)
    a.name=me
    account.main,account.home=role=="twink" and owner or me,home
    account.profile,account.known=nil,{}
    if role=="officer" then account.officers[me:lower()]=true end
    if role=="guest" then
        account.guest,account.flags=true,options.flags or "00"
        account.first,account.second=ns.Crypto.SHA256("offline guest/"..me),a.chat
    end
    assert(a:Activate(account))
    assert(a:Active(),"inactive fixture membership")
    return function(name,guild,peerRole,flags)
        name=assert(ns:CanonicalName(name))
        local p={name=name,main=name,home=guild or home,role=peerRole or "member",flags=flags or "11",
            last=env.GetTime and env.GetTime() or 0,expires=0,ready=true,native=peerRole~="guest" and peerRole~="twink"}
        a.online[name:lower()]=p
        return p
    end
end
