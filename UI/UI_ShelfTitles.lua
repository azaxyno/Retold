local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- FITTING TITLES (0.8.2: out of UI_Shelf.lua): a line in the room it
-- has, by smaller type first, then cut. 0.8.3: also a book's tooltip
-- (B.StoryTip), for the bookcase, the close-up shelf and the book's pages. Used by the close-up shelf
-- (UI_ShelfClose.lua), the shelves' name tags and the title tag over a
-- book (UI_Shelf.lua) and the titles stamped on the spines
-- (UI_SpineStamp.lua).
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local R = UI.room
local T = UI.ROOM_THEME

-- How wide a line of text is
local function TextWidth(fs, text)
    fs:SetText(text)
    local get = fs.GetUnboundedStringWidth or fs.GetStringWidth
    local ok, w = pcall(get, fs)
    return (ok and tonumber(w)) or (#text * 5)
end

-- The longest `text` (or its first whole words) no wider than `room`
-- at the sizes from `big` down to `small`. Returns the text and the size.
function S.FitLine(fs, text, room, big, small, face)
    local function Font(size)
        if face then UI.BookFont(fs, face, size) else pcall(fs.SetFont, fs, "Fonts\\FRIZQT__.TTF", size, "") end
    end
    fs:SetWordWrap(false)
    if fs.SetMaxLines then fs:SetMaxLines(1) end
    fs:SetWidth(0)
    big = math.max(small, big)
    for size = big, small, -1 do
        Font(size)
        if TextWidth(fs, text) <= room then return text, size end
    end
    -- (whole words that fit, never "...")
    return ns.ShortWords(text, function(t) return TextWidth(fs, t) <= room end), small
end

-- The words of a title a spine shows, no colon or comma left hanging at
-- a word's end. `short`: without the small words of the theme's `skip`
-- (only when the whole title can't fit).
function S.SpineWords(text, short)
    text = ns.StripColors(tostring(text or ""))
    local words, skip = {}, short and T.spineStamp.skip or {}
    for w in text:gmatch("%S+") do
        w = w:gsub("[:;,%.%-]+$", "")
        if w ~= "" and not skip[w:lower()] then words[#words + 1] = w end
    end
    return words
end

S.TextWidth = TextWidth

local GOLD = "|cffffd100"

-- Date, place, run type, party and length of a story, for tooltips
function B.StoryTip(owner, st)
    local info = ns.GetBookInfo(st)
    local words = 0
    for _ in ns.StripColors(st.story or ""):gmatch("%S+") do words = words + 1 end
    local place = (info.instance ~= "" and info.instance) or info.zone or ""
    -- 0.8.3: the bosses too, so a book is told apart without opening it
    local bosses = {}
    for i, b in ipairs(type(st.bossKills) == "table" and st.bossKills or {}) do
        if i > 4 then bosses[#bosses + 1] = "..." break end
        if type(b) == "string" and b ~= "" then bosses[#bosses + 1] = b end
    end
    UI.Tooltip(owner, GOLD .. ns.StripColors(info.name or info.title or "") .. "|r",
        (info.date or "") .. (place ~= "" and ("  -  " .. place) or ""),
        ns.GetRunKindLabel(st) .. "  -  " .. (info.duration or ""),
        "Party: " .. ((info.party ~= "" and ns.PartyWithIcons(st, info.party, 13)) or "solo"),
        #bosses > 0 and ("Bosses: " .. table.concat(bosses, ", ")) or nil,
        string.format("%d words, %d chapters", words, #(info.chapters or {})),
        st.example and "|cffffd100An example.|r |cff8f9ba8It leaves when the guide ends. Click to open it.|r" or "|cff8f9ba8Click to open the book.|r")
end

