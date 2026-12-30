local ADDON, ns = ...
local P = { MAX_PACKET = 240, MAX_FIELDS = 12 }
ns.Protocol = P
local kinds = { H=true, B=true, R=true, E=true, D=true, Q=true }
local function escape(value)
    return tostring(value):gsub("[%%|%c]", function(c) return string.format("%%%02X", string.byte(c)) end)
end
local function unescape(value)
    -- Reject malformed escapes instead of accepting ambiguous alternate encodings.
    if value:gsub("%%[0-9A-Fa-f][0-9A-Fa-f]", ""):find("%%") then return nil end
    return value:gsub("%%(%x%x)", function(h) return string.char(tonumber(h,16)) end)
end
function P.Encode(network, kind, fields)
    if type(network) ~= "string" or not network:match("^[%w_-]+$") or #network > 32 then return nil, "network" end
    if not kinds[kind] or type(fields) ~= "table" or #fields > P.MAX_FIELDS then return nil, "fields" end
    local parts = { "1", network, kind }
    for _, field in ipairs(fields) do
        if (type(field) ~= "string" and type(field) ~= "number") or #tostring(field) > 160
            or tostring(field):find("%z") then return nil, "field" end
        parts[#parts+1] = escape(field)
    end
    local packet = table.concat(parts, "|")
    if #packet > P.MAX_PACKET then return nil, "size" end
    return packet
end
function P.Decode(packet)
    if type(packet) ~= "string" or #packet > P.MAX_PACKET or packet:find("[%c]") then return nil, "packet" end
    local parts = {}
    for part in (packet .. "|"):gmatch("(.-)|") do parts[#parts+1] = part end
    if #parts < 3 or #parts > P.MAX_FIELDS + 3 or parts[1] ~= "1" then return nil, "version" end
    if not parts[2]:match("^[%w_-]+$") or #parts[2] > 32 or not kinds[parts[3]] then return nil, "header" end
    local fields = {}
    for i=4,#parts do
        local value = unescape(parts[i])
        if not value or #value > 160 or value:find("%z") then return nil, "escape" end
        fields[#fields+1] = value
    end
    return { network=parts[2], kind=parts[3], fields=fields }
end
