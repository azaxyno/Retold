local ADDON_NAME, ns = ...
-- Story sharing, the text side (split from Share.lua, 1.4.0 Wave 0, no change):
-- who a name is (First Last), the cleaning of everything a sender gives, the
-- checksum and the packing. Share.lua reads them back through ns.shareText.
local K_ = {}
ns.shareText = K_

local CAP = { title = 80, value = 120, party = 9, partyOut = 5, bosses = 40, items = 300, places = 200, looks = 6 }

-- =========================================================
-- Names (1.1.0). Forever: "First Last", where a first name alone can
-- name two people. A realm form ("First-Realm") still works where one
-- is given.
-- =========================================================
local function NameKey(n) return (tostring(n or ""):lower():gsub("[%s%-]", "")) end
local function FirstOf(n) return (tostring(n or ""):match("^%s*([^%s%-]+)") or ""):lower() end
local function HasSecond(n) return tostring(n or ""):find("[^%s%-][%s%-]+[^%s%-]") ~= nil end
-- The shape of a name, for the debug log (never the name itself)
local function Shape(n)
    n = tostring(n or "")
    if n:find("%s") then return "First Last" elseif n:find("%-") then return "First-Last" end
    return "First"
end

-- A name as "First Last" (1.1.0). Forever gives the surname where a realm
-- would stand, so "Bob-Redfen" is "Bob Redfen"; only your own realm's
-- name after the dash ("Bob-Realm", "Bob Redfen-Realm") is a realm and is
-- left off. nil when there is no name.
function ns.ShareFullName(n)
    n = ns.SafeStr(n)
    n = n and n:match("^%s*(.-)%s*$") or nil
    if not n or n == "" then return nil end
    local head, tail = n:match("^(.-)%-([^%-%s]+)$")
    if not head or head == "" then return n end
    local realm = GetRealmName and ns.SafeStr(GetRealmName()) or nil
    realm = realm and realm:gsub("%s", ""):lower() or nil
    if head:find("%s") or (realm and tail:lower() == realm) then return head end
    return head .. " " .. tail
end
local Full = ns.ShareFullName

-- One name for one person, whole: both full names agree exactly (no first
-- name alone standing in for a full one)
function ns.ShareExactName(a, b)
    a, b = Full(a), Full(b)
    return a ~= nil and b ~= nil and NameKey(a) == NameKey(b)
end

-- Same person? Both full names must agree; a first name alone matches a
-- full name with that first name (an old record, or the game naming only
-- the first name). loose: the first names alone decide (an answer that
-- carries our transfer id).
function ns.ShareSameName(a, b, loose)
    a, b = Full(a), Full(b)
    if not a or not b then return false end
    if NameKey(a) == NameKey(b) then return true end
    local fa = FirstOf(a)
    if fa == "" or fa ~= FirstOf(b) then return false end
    if loose then return true end
    return not HasSecond(a) or not HasSecond(b)
end

local function IsMe(name)
    local me = ns.PlayerName and ns.PlayerName()
    if not me or me == "You" then me = ns.StripRealm(UnitName and UnitName("player")) end
    return me and ns.ShareSameName(name, me) or false
end
ns.ShareIsMe = IsMe

-- The name to whisper a player unit by: their full name ("Tavish
-- Ironbrook"). UnitName's second return is the surname on Forever; one
-- that is your own realm's name is a realm and is left off.
function ns.ShareUnitName(unit)
    if not (UnitExists and UnitExists(unit)) then return nil end
    local ok, n, r = pcall(UnitName, unit)
    n, r = ok and ns.SafeStr(n) or nil, ok and ns.SafeStr(r) or nil
    if not n or n == "" then return nil end
    local full = ns.GetUnitFullName and ns.SafeStr(ns.GetUnitFullName(unit)) or nil
    if full and full:find("%s") then return full end
    local myRealm = GetRealmName and ns.SafeStr(GetRealmName()) or nil
    if r and r ~= "" and not n:find("[%s%-]") and (not myRealm or r:gsub("%s", "") ~= myRealm:gsub("%s", "")) then
        return n .. " " .. r
    end
    return full or n
end

-- =========================================================
-- Cleaning (the receiver trusts nothing it is sent)
-- =========================================================
-- Every escape is removed except colors (|cffXXXXXX) and |r: no icons
-- (|T |A), no links (|H, the shown text is kept), no |K, no grammar codes.
function ns.ShareClean(s, keepLines)
    s = tostring(s or ""):gsub("||", "|")
    s = s:gsub("|[Tt].-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "")
    s = s:gsub("|H.-|h(.-)|h", "%1")
    local outp, i, len = {}, 1, #s
    while i <= len do
        local c = s:sub(i, i)
        if c == "|" then
            local nx = s:sub(i + 1, i + 1)
            if (nx == "c" or nx == "C") and s:sub(i + 2, i + 9):match("^%x%x%x%x%x%x%x%x$") then
                outp[#outp + 1] = "|c" .. s:sub(i + 2, i + 9)
                i = i + 10
            elseif nx == "r" or nx == "R" then
                outp[#outp + 1] = "|r"
                i = i + 2
            elseif nx == " " or nx == "\n" or nx == "\r" or nx == "" then
                -- part 7: a bar standing alone ("Place | 1h 27m | Zone",
                -- "Date: ... | Party: ...") is no escape: it stays, so
                -- the header lines of a shared story still read as one
                outp[#outp + 1] = "|"
                i = i + 1
            else
                i = i + 1          -- an unknown escape: drop the bar
            end
        else
            outp[#outp + 1] = c
            i = i + 1
        end
    end
    s = table.concat(outp)
    s = s:gsub("\r\n", "\n"):gsub("[%z\1-\9\11-\31\127]", "")
    if not keepLines then s = s:gsub("\n", " ") end
    return s
end

-- A plain one-line value: no escapes at all, capped
local function Plain(v, cap)
    local s = ns.ShareClean(v):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    if #s > (cap or CAP.value) then s = s:sub(1, cap or CAP.value) end
    return s
end
local function Num(v, lo, hi)
    local n = tonumber(v)
    if not n or n ~= n then return nil end
    if lo and n < lo then return nil end
    if hi and n > hi then return nil end
    return n
end

-- Adler-32, as 8 hex digits
function ns.Adler32(s)
    local a, b = 1, 0
    for i = 1, #s do
        a = (a + s:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return string.format("%08x", b * 65536 + a)
end

-- =========================================================
-- Packing: LibDeflate (embedded, zlib License) when present, else the
-- text with %XX escapes. "Z..." compressed, "U..." uncompressed.
-- =========================================================
local function LD()
    if ns.LibDeflate then return ns.LibDeflate end
    if LibStub and LibStub.GetLibrary then
        local ok, lib = pcall(LibStub.GetLibrary, LibStub, "LibDeflate", true)
        if ok then return lib end
    end
    return nil
end

function ns.SharePack(raw, forPrint)
    local L = not ns._shareNoDeflate and LD() or nil
    if L then
        local ok, z = pcall(L.CompressDeflate, L, raw, { level = 6 })
        if ok and z then
            local ok2, enc = pcall(forPrint and L.EncodeForPrint or L.EncodeForWoWAddonChannel, L, z)
            if ok2 and enc then return "Z" .. enc end
        end
    end
    return "U" .. raw:gsub("[%%%c|%s\128-\255]", function(c) return string.format("%%%02X", c:byte()) end)
end

function ns.ShareUnpack(data, forPrint)
    if type(data) ~= "string" then return nil end
    local tag, body = data:sub(1, 1), data:sub(2)
    if tag == "U" then
        return (body:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
    elseif tag == "Z" then
        local L = LD()
        if not L then return nil end
        local ok, z = pcall(forPrint and L.DecodeForPrint or L.DecodeForWoWAddonChannel, L, body)
        if not ok or not z then return nil end
        local ok2, raw = pcall(L.DecompressDeflate, L, z)
        if ok2 and type(raw) == "string" then return raw end
    end
    return nil
end


K_.CAP = CAP
K_.Full = Full
K_.IsMe = IsMe
K_.NameKey = NameKey
K_.Num = Num
K_.Plain = Plain
K_.Shape = Shape
