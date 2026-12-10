local ADDON_NAME, ns = ...

-- =========================================================
-- RP PROFILES, THE READER (0.8.3): what Total RP 3, or an addon using the
-- shared MSP data (MyRolePlay, XRP, Kinship), already knows about a
-- character: their title, what they are doing now ("currently") and the
-- start of their description. Read only and local:
--   * nothing is ever requested or sent (no msp:Request, no Total RP 3
--     exchange, no addon messages); we only read what the RP addon already
--     fetched by itself;
--   * nothing is ever written into their tables (the MSP table is read
--     with rawget and walked with pairs, so its "dataload" callbacks never
--     run);
--   * people are looked up by the names we already keep, never by a unit
--     token (names inside instances can be secret).
-- Every call into another addon is in a pcall: without one, or with
-- Options > Privacy > Read RP profiles off, everything here returns nil.
--
-- A profile is one plain table, cleaned to plain ASCII (no colour codes,
-- Total RP 3 tags or Markdown):
--   { title = "Knight of the Silver Hand", currently = "...",
--     about = "the start of the description", rpName = "only when it
--     differs from the game name", notes = "your own Total RP 3 notes on
--     them", source = "Total RP 3", ver = "what changes when they edit it" }
-- Your own profile adds age, height and build (ns.ReadMyRpProfile).
-- ProfileKeep.lua keeps short copies of them; the UI shows them.
-- =========================================================

ns.RP_ABOUT_MAX = 200      -- letters of someone's description
ns.RP_MY_ABOUT_MAX = 300   -- letters of your own
ns.RP_FIELD_MAX = 120      -- title, currently, age and the like
ns.RP_NOTES_MAX = 300      -- your own Total RP 3 notes on someone

function ns.RpProfilesOn()
    return ns.Get("readRpProfiles") ~= false and not ns.Dormant()
end

-- ---------------------------------------------------------
-- The cleaner: RP text is full of colour codes, Total RP 3 tags
-- ({col:..}, {icon:..}, {link*url*text}, {h1}), textures, links, Markdown
-- headings and letters outside ASCII. One plain line comes out.
-- ---------------------------------------------------------
local ACCENTS = {}
do
    -- the Latin-1 letters as UTF-8 (0xC3 0x80 .. 0xC3 0xBF), by their
    -- second byte, folded to the plain letter
    local map = {
        [0x80] = "A", [0x81] = "A", [0x82] = "A", [0x83] = "A", [0x84] = "A", [0x85] = "A", [0x86] = "AE", [0x87] = "C",
        [0x88] = "E", [0x89] = "E", [0x8A] = "E", [0x8B] = "E", [0x8C] = "I", [0x8D] = "I", [0x8E] = "I", [0x8F] = "I",
        [0x90] = "D", [0x91] = "N", [0x92] = "O", [0x93] = "O", [0x94] = "O", [0x95] = "O", [0x96] = "O", [0x98] = "O",
        [0x99] = "U", [0x9A] = "U", [0x9B] = "U", [0x9C] = "U", [0x9D] = "Y", [0x9F] = "ss",
        [0xA0] = "a", [0xA1] = "a", [0xA2] = "a", [0xA3] = "a", [0xA4] = "a", [0xA5] = "a", [0xA6] = "ae", [0xA7] = "c",
        [0xA8] = "e", [0xA9] = "e", [0xAA] = "e", [0xAB] = "e", [0xAC] = "i", [0xAD] = "i", [0xAE] = "i", [0xAF] = "i",
        [0xB0] = "d", [0xB1] = "n", [0xB2] = "o", [0xB3] = "o", [0xB4] = "o", [0xB5] = "o", [0xB6] = "o", [0xB8] = "o",
        [0xB9] = "u", [0xBA] = "u", [0xBB] = "u", [0xBC] = "u", [0xBD] = "y", [0xBF] = "y",
    }
    for b, s in pairs(map) do ACCENTS["\195" .. string.char(b)] = s end
end

local function Ascii(s)
    s = ns.NormalizeGlyphs and ns.NormalizeGlyphs(s) or s
    s = s:gsub("\195[\128-\191]", function(c) return ACCENTS[c] or "" end)
    -- anything else outside ASCII is dropped, whole sequences at a time
    s = s:gsub("[\192-\255][\128-\191]*", ""):gsub("[\128-\191]", "")
    return s
end

-- Cuts at a word end, at most `max` letters (adds "..." when cut)
function ns.ClipWords(s, max)
    s = tostring(s or "")
    if not max or #s <= max then return s end
    local cut = s:sub(1, math.max(1, max - 3))
    local at = cut:match("^.*()%s")
    if at and at > max * 0.6 then cut = cut:sub(1, at - 1) end
    return (cut:gsub("[%s,;:%-]+$", "")) .. "..."
end

function ns.CleanRpText(text, max)
    if type(text) ~= "string" or text == "" then return nil end
    local s = text:gsub("||", "|")
    s = s:gsub("{link%*[^*]*%*([^}]*)}", "%1")         -- {link*url*text}
    s = s:gsub("{[^}]*}", "")                           -- every other tag
    s = s:gsub("|T.-|t", ""):gsub("|A.-|a", "")         -- textures, atlases
    s = s:gsub("|H.-|h(.-)|h", "%1")                    -- links: their text
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("|n", "\n"):gsub("|", "")
    s = Ascii(s)
    s = s:gsub("\r", "")
    s = s:gsub("\n%s*%-%-%-+%s*", "\n"):gsub("^%s*%-%-%-+%s*", "")  -- --- rules
    s = s:gsub("\n[ \t]*#[^\n]*", "\n"):gsub("^[ \t]*#[^\n]*", "")      -- # heading lines
    s = s:gsub("%*%*(.-)%*%*", "%1"):gsub("__(.-)__", "%1")
    s = s:gsub("[%c%s]+", " ")
    s = s:match("^%s*(.-)%s*$")
    if s == "" then return nil end
    return max and ns.ClipWords(s, max) or s
end
local Clean = ns.CleanRpText

local function Same(a, b)
    return type(a) == "string" and type(b) == "string" and a:lower() == b:lower()
end

-- ---------------------------------------------------------
-- Total RP 3: its directory (TRP3_Register) knows every profile it has
-- received, also from earlier sessions.
-- ---------------------------------------------------------
local function Trp3()
    local api = rawget(_G, "AddOn_TotalRP3")
    if type(api) ~= "table" or type(api.Player) ~= "table" then return nil end
    return api
end

local function Register()
    local reg = rawget(_G, "TRP3_Register")
    if type(reg) == "table" and type(reg.character) == "table" and type(reg.profiles) == "table" then return reg end
    return nil
end

-- "Aloria Sunwhisper" -> Total RP 3's character ID. On Forever that is the
-- given and family name with a space; elsewhere "Name-Realm". Asked of
-- Total RP 3 itself first, then the plain spellings, then a walk of its
-- directory by the name before any realm (kept for the session).
local trpIndex, trpIndexAt = nil, 0
local function TrpIndex(reg)
    local now = (GetTime and GetTime()) or 0
    if trpIndex and now - trpIndexAt < 60 then return trpIndex end
    trpIndex, trpIndexAt = {}, now
    for id in pairs(reg.character) do
        if type(id) == "string" then
            local plain = (id:match("^(.-)%-[^%-]*$") or id):lower()
            if trpIndex[plain] == nil then trpIndex[plain] = id end
            trpIndex[id:lower()] = id
        end
    end
    return trpIndex
end

local function TrpCharacterID(name)
    local reg = Register()
    if not reg or type(name) ~= "string" or name == "" then return nil end
    local util = rawget(_G, "TRP3_NameUtil")
    if type(util) == "table" and type(util.GetQualifiedNameFromString) == "function" then
        local ok, id = pcall(util.GetQualifiedNameFromString, name)
        if ok and type(id) == "string" and reg.character[id] then return id end
    end
    if reg.character[name] then return name end
    local realm = GetRealmName and ns.SafeStr(GetRealmName()) or nil
    if realm and realm ~= "" then
        local id = name .. "-" .. realm:gsub("%s", "")
        if reg.character[id] then return id end
    end
    local id = TrpIndex(reg)[name:lower()]
    if id and reg.character[id] then return id end
    return nil
end

-- About, flattened the way Total RP 3 hands it to MyRolePlay: one text,
-- several blocks, or Physical / Personality / History
local function TrpAbout(about)
    if type(about) ~= "table" then return nil end
    local parts = {}
    local function Add(block) if type(block) == "table" and type(block.TX) == "string" then parts[#parts + 1] = block.TX end end
    if about.TE == 1 then
        Add(about.T1)
    elseif about.TE == 2 and type(about.T2) == "table" then
        for _, b in ipairs(about.T2) do Add(b) end
    elseif about.TE == 3 and type(about.T3) == "table" then
        Add(about.T3.PH)
        Add(about.T3.PS)
    end
    return #parts > 0 and table.concat(parts, "\n") or nil
end

local function TrpVersion(profile)
    local v = {}
    for _, part in ipairs({ "characteristics", "character", "about", "misc" }) do
        v[#v + 1] = tostring(type(profile[part]) == "table" and profile[part].v or "-")
    end
    return table.concat(v, ".")
end

-- A profile table (Total RP 3's own shape) into ours
local function FromTrp(profile, name, aboutMax, notes)
    if type(profile) ~= "table" then return nil end
    local ch = type(profile.characteristics) == "table" and profile.characteristics or {}
    local cu = type(profile.character) == "table" and profile.character or {}
    local p = {
        title = Clean(ch.FT, ns.RP_FIELD_MAX) or Clean(ch.TI, ns.RP_FIELD_MAX),
        currently = Clean(cu.CU, ns.RP_FIELD_MAX),
        about = Clean(TrpAbout(profile.about), aboutMax),
        notes = Clean(notes, ns.RP_NOTES_MAX),
        source = "Total RP 3",
        ver = TrpVersion(profile),
        age = Clean(ch.AG, 40), height = Clean(ch.HE, 40), build = Clean(ch.WE, 40),
    }
    local rp = Clean(table.concat({ ch.FN or "", ch.LN or "" }, " "), 60)
    if rp and name and not Same(rp, name) and not Same(rp, (name:match("^(%S+)"))) then p.rpName = rp end
    if not (p.title or p.currently or p.about or p.notes) then return nil end
    return p
end

local function TrpNotes(player)
    local out = {}
    for _, fn in ipairs({ "GetCharacterSpecificNotes", "GetAccountWideNotes" }) do
        if type(player[fn]) == "function" then
            local ok, n = pcall(player[fn], player)
            if ok and type(n) == "string" and n:match("%S") then out[#out + 1] = n end
        end
    end
    return #out > 0 and table.concat(out, "\n") or nil
end

local function ReadTrp(name)
    local api = Trp3()
    local id = api and TrpCharacterID(name)
    if not id then return nil end
    local ok, player = pcall(api.Player.CreateFromCharacterID, id)
    if not ok or type(player) ~= "table" or type(player.GetProfile) ~= "function" then return nil end
    local ok2, profile = pcall(player.GetProfile, player)
    if not ok2 then return nil end
    local p = FromTrp(profile, name, ns.RP_ABOUT_MAX, TrpNotes(player))
    if p then p.trpID = id end
    return p
end

-- ---------------------------------------------------------
-- MSP (LibMSP's global `msp`): msp.char[name].field.XX. Read with rawget
-- and pairs only: a plain msp.char[x] makes an empty entry and runs other
-- addons' callbacks.
-- ---------------------------------------------------------
local function Msp()
    local m = rawget(_G, "msp")
    if type(m) ~= "table" then return nil end
    return m
end

local function MspFields(name)
    local m = Msp()
    local chars = m and rawget(m, "char")
    if type(chars) ~= "table" or type(name) ~= "string" or name == "" then return nil end
    local entry = rawget(chars, name)
    if type(entry) ~= "table" then
        local low = name:lower()
        for key, e in pairs(chars) do
            if type(key) == "string" and type(e) == "table" then
                local plain = key:match("^(.-)%-[^%-]*$") or key
                if plain:lower() == low or key:lower() == low then entry = e break end
            end
        end
    end
    local f = type(entry) == "table" and rawget(entry, "field")
    return type(f) == "table" and f or nil
end

local function FromMsp(f, name, aboutMax)
    if type(f) ~= "table" then return nil end
    local function F(k) return type(rawget(f, k)) == "string" and rawget(f, k) or nil end
    local p = {
        title = Clean(F("NT"), ns.RP_FIELD_MAX),
        currently = Clean(F("CU"), ns.RP_FIELD_MAX),
        about = Clean(F("DE"), aboutMax),
        source = ns.RpSourceName() or "RP profile",
        age = Clean(F("AG"), 40), height = Clean(F("AH"), 40), build = Clean(F("AW"), 40),
    }
    p.ver = table.concat({ F("NT") or "", F("CU") or "", F("DE") or "" }, "|"):len() .. ":" .. (p.title or "") .. (p.currently or "")
    local rp = Clean(F("NA"), 60)
    if rp and name and not Same(rp, name) and not Same(rp, (name:match("^(%S+)"))) then p.rpName = rp end
    if not (p.title or p.currently or p.about) then return nil end
    return p
end

-- ---------------------------------------------------------
-- The public reads
-- ---------------------------------------------------------
-- The RP addon that is there, by its shown name (nil when none)
function ns.RpSourceName()
    if Trp3() then return "Total RP 3" end
    if Msp() then
        local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or rawget(_G, "IsAddOnLoaded")
        if type(loaded) == "function" then
            for _, a in ipairs({ { "MyRolePlay", "MyRolePlay" }, { "XRP", "XRP" }, { "KinshipRP", "Kinship RP" }, { "Kinship", "Kinship RP" } }) do
                local ok, on = pcall(loaded, a[1])
                if ok and on then return a[2] end
            end
        end
        return "your RP profile addon"
    end
    return nil
end

-- Someone's profile as the RP addon holds it right now (nil when there is
-- none, no RP addon, or reading is switched off)
function ns.ReadRpProfile(name)
    if not ns.RpProfilesOn() or type(name) ~= "string" or name == "" then return nil end
    local ok, p = pcall(ReadTrp, name)
    if ok and p then return p end
    local ok2, f = pcall(MspFields, name)
    if ok2 and f then
        local ok3, q = pcall(FromMsp, f, name, ns.RP_ABOUT_MAX)
        if ok3 then return q end
    end
    return nil
end

-- Your own profile, with a little more of it (it is the AI's picture of
-- you): also age, height and build, and more of the description
function ns.ReadMyRpProfile()
    if not ns.RpProfilesOn() then return nil end
    local me = ns.PlayerName and ns.PlayerName() or nil
    local api = Trp3()
    if api and type(api.Player.GetCurrentUser) == "function" then
        local ok, user = pcall(api.Player.GetCurrentUser)
        if ok and type(user) == "table" and type(user.GetProfile) == "function" then
            local ok2, profile = pcall(user.GetProfile, user)
            local p = ok2 and FromTrp(profile, me, ns.RP_MY_ABOUT_MAX, nil)
            if p then p.notes = nil return p end
        end
    end
    local m = Msp()
    local my = m and rawget(m, "my")
    if type(my) == "table" then
        local ok, p = pcall(FromMsp, my, me, ns.RP_MY_ABOUT_MAX)
        if ok and p then return p end
    end
    return nil
end

-- Can the RP addon open its own window on this person? (Total RP 3 only)
-- `me`: your own profile, to edit it there.
function ns.RpProfileOpener(name, me)
    local api = rawget(_G, "TRP3_API")
    if not Trp3() or type(api) ~= "table" or type(api.register) ~= "table"
        or type(api.register.openPageByUnitID) ~= "function" then return nil end
    local id
    if me then
        local g = type(api.globals) == "table" and api.globals.player_id or nil
        id = type(g) == "string" and g or nil
    else
        id = TrpCharacterID(name)
    end
    if not id then return nil end
    return function()
        local nav = type(api.navigation) == "table" and api.navigation or nil
        if nav and type(nav.openMainFrame) == "function" then pcall(nav.openMainFrame) end
        return pcall(api.register.openPageByUnitID, id)
    end
end

-- For the self-check: which reader found what, once a session
function ns.RpReaderReport()
    local reg = Register()
    local n = 0
    if reg then for _ in pairs(reg.character) do n = n + 1 if n > 9999 then break end end end
    return string.format("source %s, Total RP 3 directory %s (%d characters), MSP %s",
        tostring(ns.RpSourceName() or "none"), reg and "found" or "not found", n, Msp() and "found" or "not found")
end
