local ADDON_NAME, ns = ...

-- Text helpers (0.8.0: split out of Core.lua): the pasted-story normalizer,
-- time stamps and durations, class colors, role icons and short names.

-- =========================================================
-- Story / Pasted Text Normalizer (WoW font + EditBox safe)
-- Byte escapes keep this source file pure ASCII.
-- =========================================================
local GLYPH_MAP = {
    { "\226\152\133", "*" },   -- black star
    { "\226\152\134", "*" },   -- white star
    { "\226\128\148", "-" },   -- em dash
    { "\226\128\147", "-" },   -- en dash
    { "\226\128\152", "'" },   -- left single quote
    { "\226\128\153", "'" },   -- right single quote / apostrophe
    { "\226\128\156", "\"" },  -- left double quote
    { "\226\128\157", "\"" },  -- right double quote
    { "\226\128\166", "..." }, -- ellipsis
    { "\226\128\162", "-" },   -- bullet
    { "\226\134\146", "->" },  -- right arrow
    { "\194\160", " " },       -- non-breaking space
}

function ns.NormalizeGlyphs(text)
    local s = tostring(text or "")
    for _, pair in ipairs(GLYPH_MAP) do
        s = s:gsub(pair[1], pair[2])
    end
    return s
end

-- 1.4 Pass 1b (the author's rule, 19 Dec): no long dash in anything a
-- player reads. A book's own title, date and place lines (the title page,
-- the cover card) are the book's words, never a player's typed line: a long
-- dash there, or its two-hyphen stand-in, becomes a comma between words and
-- a plain hyphen inside one. Quotes are never passed through this.
function ns.NoLongDash(text)
    if type(text) ~= "string" then return text end
    local s = text
    s = s:gsub("%s*\226\128[\147\148]%s*$", "")
    s = s:gsub("%s+\226\128[\147\148]%s+", ", ")
    s = s:gsub("%s+%-%-+%s+", ", ")
    s = s:gsub("\226\128[\147\148]", "-")
    s = s:gsub("(%w)%-%-+(%w)", "%1-%2")
    return s
end

-- Cleans LLM output for display: || -> |, code fences, Markdown, glyphs,
-- and auto-closes dangling |cffRRGGBB escapes. Always returns one string.
function ns.NormalizeStoryText(raw)
    local s = (tostring(raw or "")):match("^%s*(.-)%s*$")

    -- WoW EditBox doubles pasted '|' into '||'
    s = s:gsub("||", "|")

    -- Surrounding Markdown code fences
    s = s:gsub("^```[%w_-]*%s*\n?", "")
    s = s:gsub("\n?```%s*$", "")

    -- Inline Markdown: **bold**, __bold__, `code`
    s = s:gsub("%*%*(.-)%*%*", "%1")
    s = s:gsub("__(.-)__", "%1")
    s = s:gsub("`([^`\n]*)`", "%1")
    s = s:gsub("%*%*", "")

    -- Line-start Markdown: # headers and > quotes
    s = s:gsub("^#+%s*", ""):gsub("\n#+%s*", "\n")
    s = s:gsub("^>%s?", ""):gsub("\n>%s?", "\n")

    s = ns.NormalizeGlyphs(s)
    s = s:match("^%s*(.-)%s*$")

    local openCount, closeCount = 0, 0
    for _ in s:gmatch("|c%x%x%x%x%x%x%x%x") do openCount = openCount + 1 end
    for _ in s:gmatch("|r") do closeCount = closeCount + 1 end
    if openCount > closeCount then
        s = s .. string.rep("|r", openCount - closeCount)
    end
    return s
end

-- A game format string ("%s receives loot: %s.", also numbered as in
-- "%1$s") as an anchored Lua pattern: each %s or %d becomes a capture and
-- every other character matches itself.
function ns.FormatToPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local out, i, n = { "^" }, 1, #fmt
    while i <= n do
        local c = fmt:sub(i, i)
        local num, conv = fmt:match("^%%(%d*%$?)([sd])", i)
        if conv then
            out[#out + 1] = (conv == "d") and "(%d+)" or "(.+)"
            i = i + #num + 2
        elseif fmt:sub(i, i + 1) == "%%" then
            out[#out + 1] = "%%"
            i = i + 2
        else
            if c:find("^[%^%$%(%)%%%.%[%]%*%+%-%?]") then c = "%" .. c end
            out[#out + 1] = c
            i = i + 1
        end
    end
    out[#out + 1] = "$"
    return table.concat(out)
end

-- The longest start of `text` in whole words that `fits` (a function of
-- the words, or a number of letters), never ending on a small word such
-- as "in" or "of" or on a comma, and never with "..." (the author: a
-- shorter line, never a cut one). Returns the whole text when it fits.
local SHORT_SKIP = { a = true, an = true, the = true, of = true, ["in"] = true, on = true, at = true,
    to = true, ["for"] = true, by = true, ["and"] = true, from = true, with = true }
function ns.ShortWords(text, fits)
    text = tostring(text or ""):match("^%s*(.-)%s*$") or ""
    local test = fits
    if type(fits) == "number" then test = function(t) return #t <= fits end end
    if test(text) then return text end
    local words = {}
    for w in text:gmatch("%S+") do words[#words + 1] = w end
    local function Cap(w) return w and w:match("^%u") ~= nil end
    -- (first without splitting a name: "A Day's Work in Dun Morogh"
    -- becomes "A Day's Work", not "A Day's Work in Dun"; a title in
    -- capitals throughout is shortened at any word)
    for pass = 1, 2 do
        for keep = #words - 1, pass == 1 and 2 or 1, -1 do
            local last = words[keep]:lower():gsub("[%p]+$", "")
            local name = pass == 1 and Cap(words[keep]) and Cap(words[keep + 1])
            if not SHORT_SKIP[last] and not name then
                local t = (table.concat(words, " ", 1, keep):gsub("[%s:;,%-]+$", ""))
                if test(t) then return t end
            end
        end
    end
    return words[1] or ""
end

function ns.NowStamp()
    return (date and date("%Y-%m-%d %H:%M")) or "Unknown"
end

function ns.TimeOnlyStamp()
    return (date and date("%H:%M")) or "--:--"
end

-- A day as people say it (0.8.0, part 7; the Journal's headings): "Tonight"
-- or "Today", "Yesterday", the weekday for the last week, then the date.
-- The second value is the day's key ("20261129"), the same for every
-- moment of that day. t and now are times in seconds (now: this moment).
local WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December" }
function ns.FriendlyDay(t, now)
    t = tonumber(t)
    now = tonumber(now) or time()
    if not t or not date then return "Earlier", "0" end
    local d, n = date("*t", t), date("*t", now)
    if type(d) ~= "table" or type(n) ~= "table" then return "Earlier", "0" end
    local key = string.format("%04d%02d%02d", d.year, d.month, d.day)
    local function Noon(x) return time({ year = x.year, month = x.month, day = x.day, hour = 12 }) end
    local days = math.floor((Noon(n) - Noon(d)) / 86400 + 0.5)
    if days <= 0 then return (d.hour >= 18) and "Tonight" or "Today", key end
    if days == 1 then return "Yesterday", key end
    if days < 7 then return WEEKDAYS[d.wday] or "This week", key end
    local s = d.day .. " " .. (MONTHS[d.month] or "")
    if d.year ~= n.year then s = s .. " " .. d.year end
    return s, key
end

-- A short day for a book's label (0.8.2): "2026-11-28 22:05" becomes
-- "28 Nov", with the year when it is not this year's. Text that is not a
-- stamp comes back as it is.
function ns.ShortDay(stamp, now)
    local s = tostring(stamp or "")
    local y, mo, d = s:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)")
    if not y then return s end
    local out = tonumber(d) .. " " .. string.sub(MONTHS[tonumber(mo)] or "", 1, 3)
    local thisYear = date and tonumber(date("%Y", tonumber(now) or time())) or nil
    if thisYear and tonumber(y) ~= thisYear then out = out .. " " .. y end
    return out
end

-- "2026-11-29 21:40" (ns.NowStamp) as a time in seconds, or nil
function ns.StampTime(stamp)
    local y, mo, d, h, mi = tostring(stamp or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)%s+(%d%d):(%d%d)")
    if not y then return nil end
    return time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi) })
end

function ns.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local mins = math.floor(seconds / 60)
    local secs = seconds % 60
    if mins >= 60 then
        return string.format("%dh %dm", math.floor(mins / 60), mins % 60)
    end
    return string.format("%dm %02ds", mins, secs)
end

function ns.ColorizeClass(text, classFile)
    if not text or text == "" then return "" end
    local key = ns.ClassToken(classFile) or ""
    local hex = ns.CLASS_COLORS[key]
    if hex then
        return "|cff" .. hex .. text .. "|r"
    end
    return text
end


-- 0.7.0: a small icon before a name in the party scene: the role
-- they had, else the one role their class can take, else their class's
-- icon, else nothing (never a broken square)
local ROLE_TEX = {
    TANK = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:%d:%d:0:0:64:64:0:19:22:41|t",
    HEALER = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:%d:%d:0:0:64:64:20:39:1:20|t",
    DAMAGER = "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:%d:%d:0:0:64:64:20:39:22:41|t",
}
function ns.RoleIconText(p, size)
    size = size or 11
    if type(p) ~= "table" then return "" end
    local role = ROLE_TEX[p.role or ""] and p.role
    local cf = tostring(p.classFile or ""):upper()
    if not role and ns.ClassRoles and cf ~= "" then
        local list = ns.ClassRoles(cf)
        if #list == 1 then role = list[1] end
    end
    if role then return string.format(ROLE_TEX[role], size, size) .. " " end
    local c = type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[cf]
    if c then
        return string.format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:%d:%d:0:0:256:256:%d:%d:%d:%d|t ",
            size, size, c[1] * 256, c[2] * 256, c[3] * 256, c[4] * 256)
    end
    return ""
end

-- 0.8.0: the game's own class and race icons, as text for a line (""
-- when this client has no such icon, never a broken square)
local RACE_ATLAS = {
    [1] = "human", [2] = "orc", [3] = "dwarf", [4] = "nightelf", [5] = "undead", [6] = "tauren",
    [7] = "gnome", [8] = "troll", [9] = "goblin", [10] = "bloodelf", [11] = "draenei", [22] = "worgen",
    [95] = "skyborne", [96] = "skyborne",
}
local atlasKnown = {}
local function AtlasText(atlas, size)
    if atlasKnown[atlas] == nil then
        local ok, info = false, nil
        if C_Texture and C_Texture.GetAtlasInfo then ok, info = pcall(C_Texture.GetAtlasInfo, atlas) end
        atlasKnown[atlas] = (ok and info) and true or false
    end
    if not atlasKnown[atlas] then return "" end
    return "|A:" .. atlas .. ":" .. size .. ":" .. size .. "|a"
end
function ns.ClassIconText(classFile, size)
    size = size or 13
    local cf = tostring(ns.ClassToken(classFile) or classFile or ""):upper()
    if cf == "" then return "" end
    -- part 7: the flat class crest first (the round class pictures read
    -- as small portraits), then the game's older class icons
    local a = AtlasText("groupfinder-icon-class-" .. cf:lower(), size)
    if a == "" then a = AtlasText("classicon-" .. cf:lower(), size) end
    if a ~= "" then return a end
    local c = type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[cf]
    if not c then return "" end
    return string.format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:%d:%d:0:0:256:256:%d:%d:%d:%d|t",
        size, size, c[1] * 256, c[2] * 256, c[3] * 256, c[4] * 256)
end
function ns.RaceIconText(race, sex, size)
    local key = RACE_ATLAS[tonumber(race) or 0]
    if not key then return "" end
    return AtlasText("raceicon-" .. key .. "-" .. ((tonumber(sex) == 3) and "female" or "male"), size or 13)
end
-- A party line ("Maren Ashvale, Tavish") with each name's class crest
-- before it, for the names the story's party list knows (part 7: no race
-- picture, it looked like a small portrait)
function ns.PartyWithIcons(st, party, size)
    party = tostring(party or "")
    local people = type(st) == "table" and type(st.participants) == "table" and st.participants or {}
    if party == "" or #people == 0 then return party end
    local out = {}
    for name in party:gmatch("[^,]+") do
        name = name:match("^%s*(.-)%s*$")
        -- 0.8.1: every name in its class colour, also a name written with a
        -- family name the roster doesn't have ("Mortodefame Astu"); a name
        -- whose class isn't known keeps the colour it was written in
        local plain = ns.StripColors(name)
        local who
        for _, p in ipairs(people) do
            local full = type(p) == "table" and type(p.name) == "string" and p.name or ""
            if full ~= "" and ns.SameMember and ns.SameMember(plain, full) then
                who = p
                break
            end
        end
        local icons = who and ns.ClassIconText(who.classFile or who.class, size) or ""
        local hex = who and ns.CLASS_COLORS[ns.ClassToken and (ns.ClassToken(who.classFile) or ns.ClassToken(who.class)) or ""]
        local shown = hex and ("|cff" .. hex .. plain .. "|r") or name
        if name ~= "" then table.insert(out, (icons ~= "" and (icons .. " ") or "") .. shown) end
    end
    return table.concat(out, ", ")
end

-- 0.7.0: a name without its realm ("Tavish-Realm" -> "Tavish")
function ns.ShortName(full)
    return (tostring(full or ""):gsub("%-[^%-]*$", ""))
end

function ns.GetRoleTag(role, useIcon)
    if role == "TANK" then
        return useIcon and "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:0:19:22:41|t |cff5bc0de[Tank]|r" or "[Tank]"
    elseif role == "HEALER" then
        return useIcon and "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:20:39:1:20|t |cff5cb85c[Healer]|r" or "[Healer]"
    elseif role == "DAMAGER" then
        return useIcon and "|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:20:39:22:41|t |cffff6b6b[DPS]|r" or "[DPS]"
    end
    return ""
end
