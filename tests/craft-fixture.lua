-- Isolated tests do not install the rest of the bundled plugin registry.
return function(ns)
    local env=setmetatable({GuildLoom_BundledPlugin=function() return ns,{} end},{__index=_G})
    local path="GuildLoom_Crafting/Directory.lua"
    local read=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
    read("GuildLoom_Crafting",{})
end
