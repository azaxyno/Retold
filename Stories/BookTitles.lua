local ADDON_NAME, ns = ...

-- =========================================================
-- Book titles (1.0, the author): no two of your books share a title, and every
-- title has a capital on each main word ("A Day in the Barrens").
-- Facts: the titles already on the shelves (each book's own, as saved).
-- The words for a second telling of the same place live here and in the
-- built-in writer's title wordings (NarratorWords.lua, "title.*").
-- Every story that comes in passes ns.UniqueBookTitle (Stories.lua,
-- ApplyBook): the built-in writer's books, an AI's story, a re-import.
-- A friend's gift keeps the title its friend gave it, and a title the
-- player wrote by hand is never changed.
-- (In character a second book of one place would read: "Ragefire
-- Chasm, Again", "Back to Ragefire Chasm".)
-- =========================================================

-- the small words that stay small inside a title (never first or last)
local SMALL = {}
for w in ("a an the and but or nor of in on at to for by from with into onto over as up"):gmatch("%S+") do SMALL[w] = true end

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- A capital on each main word of a plain title. Only first letters are
-- raised, never lowered ("McAllister" and "Sen'jin" stay as they are);
-- the small words stay small unless they begin or end the title.
function ns.TitleCase(s)
    s = tostring(s or "")
    local last = 0
    for _ in s:gmatch("[%a][%a']*") do last = last + 1 end
    local n = 0
    return (s:gsub("[%a][%a']*", function(w)
        n = n + 1
        if n > 1 and n < last and SMALL[w:lower()] then return w:lower() end
        return (w:gsub("^%l", string.upper))
    end))
end

-- how two titles are compared: no colors, no case, one space
local function Key(t)
    t = ns.StripColors and ns.StripColors(t or "") or tostring(t or "")
    return Trim(t):lower():gsub("%s+", " ")
end
ns.BookTitleKey = Key

-- The titles already used (as keys), every book but `exceptId`
function ns.TakenBookTitles(exceptId)
    local taken = {}
    local list = type(RetoldDB) == "table" and type(RetoldDB.stories) == "table" and RetoldDB.stories or {}
    for _, st in ipairs(list) do
        if type(st) == "table" and st.id ~= exceptId and not st.example then
            local t = type(st.book) == "table" and st.book.title or nil
            if not t and not st.runId then t = st.title end
            if type(t) == "string" and Trim(t) ~= "" then taken[Key(t)] = true end
        end
    end
    return taken
end

-- the second, third ... telling of one title (words, never numbers)
local AGAIN = { "Again", "a Third Time", "a Fourth Time", "a Fifth Time", "a Sixth Time", "a Seventh Time",
    "an Eighth Time", "a Ninth Time", "a Tenth Time", "an Eleventh Time", "a Twelfth Time" }

-- `title` in title case, or the first of `tries` that is free, or the
-- title told again ("Into Ragefire Chasm, Again"). `taken` is a set of
-- keys (ns.TakenBookTitles). A try longer than the cover's plate holds
-- (ns.BOOK_TITLE_MAX) is passed over.
function ns.UniqueBookTitle(title, taken, tries)
    title = ns.TitleCase(Trim(title))
    taken = taken or ns.TakenBookTitles()
    if title == "" or not taken[Key(title)] then return title end
    local most = ns.BOOK_TITLE_MAX or 24
    for _, t in ipairs(tries or {}) do
        t = ns.TitleCase(Trim(t))
        local plain = ns.StripColors and ns.StripColors(t) or t
        if t ~= "" and #plain <= most and not taken[Key(t)] then return t end
    end
    -- (told again: the shortest base whose "..., Again" still fits the
    -- plate, so the cover shows the whole difference)
    local bases = { title }
    for _, t in ipairs(tries or {}) do bases[#bases + 1] = ns.TitleCase(Trim(t)) end
    for _, w in ipairs(AGAIN) do
        local free
        for _, b in ipairs(bases) do
            local t = b .. ", " .. w
            local plain = ns.StripColors and ns.StripColors(t) or t
            if b ~= "" and not taken[Key(t)] then
                if #plain <= most then return t end
                free = free or t
            end
        end
        if free and w == AGAIN[#AGAIN] then return free end
        if free and not taken[Key(title .. ", " .. w)] then return title .. ", " .. w end
    end
    local n = #AGAIN + 2
    while taken[Key(title .. " (" .. n .. ")")] do n = n + 1 end
    return title .. " (" .. n .. ")"
end

-- The book's own title line in its text (the first of the first three
-- lines that says it) changed from `old` to `new`; colors are kept
function ns.ReplaceBookTitle(text, old, new)
    if type(text) ~= "string" or not old or not new or old == new then return text end
    local want = Key(old)
    local out, n, done = {}, 0, false
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        if not done and n < 3 and Trim(ns.StripColors and ns.StripColors(line) or line) ~= "" then
            n = n + 1
            local plain = Trim(ns.StripColors and ns.StripColors(line) or line)
            local label = plain:match("^[Tt]itle:%s*") or ""
            if Key(plain:sub(#label + 1)) == want then
                local color = line:match("^%s*(|c%x%x%x%x%x%x%x%x)")
                line = (color or "") .. label .. new .. (color and "|r" or "")
                done = true
            end
        end
        out[#out + 1] = line
    end
    return table.concat(out, "\n")
end

-- The Full Log's header names the titles your books of the same place
-- already have, so an AI gives this one another (the story template asks
-- it to). A run with no book of its place before says nothing.
ns.RegisterLogHeader(45, function(adv)
    if type(adv) ~= "table" or not ns.GetStories then return nil end
    local place, zone = adv.title, adv.zone
    local out, seen = {}, {}
    for _, st in ipairs(ns.GetStories(ns.OwnerOf and ns.OwnerOf(adv) or nil)) do
        if #out >= 8 then break end
        if type(st) == "table" and st.runId ~= adv.id and not st.example and not ns.IsGift(st)
            and ((place and st.title == place) or (zone and st.zone == zone)) then
            local t = type(st.book) == "table" and st.book.title or nil
            t = t and Trim(ns.StripColors and ns.StripColors(t) or t)
            if t and t ~= "" and not seen[Key(t)] then
                seen[Key(t)] = true
                out[#out + 1] = "\"" .. t .. "\""
            end
        end
    end
    if #out == 0 then return nil end
    return { "Titles taken: " .. table.concat(out, ", ") }
end)
