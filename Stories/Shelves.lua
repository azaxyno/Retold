local ADDON_NAME, ns = ...

-- =========================================================
-- Chronicles (0.6.6): volumes of stories on the Story Book's shelf,
-- for example the whole road of an alt you level with a friend.
-- RetoldDB.chronicles = { { id, title, color, cover, stories = { story ids } } }
-- A story sits in at most one chronicle; the rest stand loose on the
-- shelf. Deleting a chronicle never deletes its stories. Changed only
-- through these functions, which say so with ns.Notify("chronicleChanged").
-- =========================================================
ns.CHRONICLE_TITLE_MAX = 32
-- 0.8.3: the most letters (spaces counted) a book's title has to stand
-- whole on its cover's plate on the Library shelf (measured in the
-- plate's own type, two lines). The story template asks for it and the
-- built-in writer keeps to it; a longer title (an older book, a friend's
-- gift) is kept whole inside the book and only shortened on the cover.
ns.BOOK_TITLE_MAX = 24

-- A title as a small cover shows it: whole when it fits, else its first
-- whole words and "..."
function ns.CoverTitle(title)
    return ns.ShortWords(title, ns.BOOK_TITLE_MAX)
end
-- cover colors (r, g, b), picked in turn for new volumes
ns.CHRONICLE_COLORS = {
    { 0.50, 0.12, 0.12 }, { 0.12, 0.26, 0.48 }, { 0.14, 0.38, 0.18 }, { 0.46, 0.32, 0.10 },
    { 0.34, 0.16, 0.44 }, { 0.10, 0.38, 0.40 }, { 0.28, 0.28, 0.30 }, { 0.52, 0.24, 0.08 },
}

local function Chronicles()
    RetoldDB.chronicles = type(RetoldDB.chronicles) == "table" and RetoldDB.chronicles or {}
    return RetoldDB.chronicles
end

local function CleanTitle(title)
    local t = tostring(title or ""):gsub("||", "|"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%c|]", " ")
    t = t:match("^%s*(.-)%s*$") or ""
    if #t > ns.CHRONICLE_TITLE_MAX then t = t:sub(1, ns.CHRONICLE_TITLE_MAX):match("^(.-)%s*$") end
    return t
end

local function Changed(id)
    ns.Notify("chronicleChanged", id)
end

-- Every chronicle in shelf order; story ids whose story is gone are dropped
function ns.GetChronicles()
    if not RetoldDB then return {} end
    local list = Chronicles()
    for _, c in ipairs(list) do
        c.stories = type(c.stories) == "table" and c.stories or {}
        for i = #c.stories, 1, -1 do
            if not ns.FindStory(c.stories[i]) then table.remove(c.stories, i) end
        end
        if c.cover and not ns.FindStory(c.cover) then c.cover = nil end
    end
    return list
end

function ns.FindChronicle(id)
    for _, c in ipairs(ns.GetChronicles()) do
        if c.id == id then return c end
    end
    return nil
end

-- The chronicle a story is in, and its place there
function ns.ChronicleOf(storyId)
    for _, c in ipairs(ns.GetChronicles()) do
        for i, sid in ipairs(c.stories) do
            if sid == storyId then return c, i end
        end
    end
    return nil
end

-- The chronicle's stories, in its order
function ns.ChronicleStories(c)
    local out = {}
    for _, sid in ipairs((c and c.stories) or {}) do
        local st = ns.FindStory(sid)
        if st then out[#out + 1] = st end
    end
    return out
end

-- Stories in no chronicle, oldest first (they stand at the shelf's end)
function ns.LooseStories()
    local inBook = {}
    for _, c in ipairs(ns.GetChronicles()) do
        for _, sid in ipairs(c.stories) do inBook[sid] = true end
    end
    local out = {}
    for _, st in ipairs(ns.GetStories()) do
        if not inBook[st.id] then table.insert(out, 1, st) end
    end
    return out
end

-- The story whose party scene is on the cover: the chosen one, else the first
function ns.ChronicleCover(c)
    if not c then return nil end
    return (c.cover and ns.FindStory(c.cover)) or ns.ChronicleStories(c)[1]
end

function ns.CreateChronicle(title)
    if not RetoldDB then return nil end
    local list = Chronicles()
    local t = CleanTitle(title)
    if t == "" then t = "Chronicle " .. (#list + 1) end
    RetoldDB.chronicleSeq = (tonumber(RetoldDB.chronicleSeq) or 0) + 1
    local c = { id = "C" .. RetoldDB.chronicleSeq .. "-" .. tostring(time and time() or 0), title = t,
        color = ((#list) % #ns.CHRONICLE_COLORS) + 1, stories = {} }
    table.insert(list, c)
    Changed(c.id)
    return c
end

function ns.RenameChronicle(id, title)
    local c = ns.FindChronicle(id)
    local t = CleanTitle(title)
    if not c or t == "" then return false end
    c.title = t
    Changed(id)
    return true
end

-- Next cover color
function ns.CycleChronicleColor(id)
    local c = ns.FindChronicle(id)
    if not c then return end
    c.color = ((tonumber(c.color) or 1) % #ns.CHRONICLE_COLORS) + 1
    Changed(id)
end

function ns.SetChronicleCover(id, storyId)
    local c = ns.FindChronicle(id)
    if not c then return end
    c.cover = storyId
    Changed(id)
end

-- Removes the volume; its stories go back to the loose pile
function ns.DeleteChronicle(id)
    local list = Chronicles()
    for i = #list, 1, -1 do
        if list[i].id == id then table.remove(list, i) end
    end
    Changed(id)
end

-- Moves a volume left (-1) or right (+1) on the shelf
function ns.MoveChronicle(id, delta)
    local list = Chronicles()
    for i, c in ipairs(list) do
        if c.id == id then
            local j = i + delta
            if j >= 1 and j <= #list then list[i], list[j] = list[j], list[i]; Changed(id) end
            return
        end
    end
end

-- A story leaves any other chronicle and joins this one at the end
function ns.AddStoryToChronicle(storyId, id)
    local c, st = ns.FindChronicle(id), ns.FindStory(storyId)
    if not c or not st or st.example then return false end
    local old = ns.ChronicleOf(storyId)
    if old == c then return true end
    if old then ns.RemoveStoryFromChronicle(storyId) end
    table.insert(c.stories, storyId)
    Changed(id)
    return true
end

function ns.RemoveStoryFromChronicle(storyId)
    local c, i = ns.ChronicleOf(storyId)
    if not c then return end
    table.remove(c.stories, i)
    if c.cover == storyId then c.cover = nil end
    Changed(c.id)
end

-- Moves a story up (-1) or down (+1) in its chronicle's contents
function ns.MoveChronicleStory(storyId, delta)
    local c, i = ns.ChronicleOf(storyId)
    if not c then return end
    local j = i + delta
    if j < 1 or j > #c.stories then return end
    c.stories[i], c.stories[j] = c.stories[j], c.stories[i]
    Changed(c.id)
end

-- The story before (-1) or after (+1) this one in its chronicle
function ns.ChronicleNeighbor(storyId, delta)
    local c, i = ns.ChronicleOf(storyId)
    if not c then return nil end
    local sid = c.stories[i + delta]
    return sid and ns.FindStory(sid) or nil
end

-- Stories whose title, place, party or date holds every word of the search
function ns.SearchStories(text)
    -- 0.8.3: the same search as the close-up shelf's (Stories/ShelfFind.lua):
    -- titles, places, friends, bosses and days
    return (ns.FindBooks(ns.GetStories(), text))
end

-- =========================================================
-- 0.7.0 SHELVES: the Library's planks. "Finished tales" and
-- "Unfinished books" (the recordings with no story yet, drawn as books
-- tied with a cord; 0.8.1, it was "Waiting for their story") are the
-- defaults; players rename them, add their own,
-- and move stories between story shelves. Deleting a shelf puts its
-- stories back on Finished tales, so nothing is lost. Gifts (stories
-- friends shared) is made the first time one arrives.
-- RetoldDB.shelves = { { id, name, runs = true? } ... } in order,
-- st.shelf = shelf id. Changes say ns.Notify("shelfChanged").
-- =========================================================
do
    ns.SHELF_NAME_MAX = 32
    ns.DEFAULT_SHELVES = {
        { id = "tales", name = "Finished tales" },
        { id = "waiting", name = "Unfinished books", runs = true },
    }
    ns.GIFT_SHELF = { id = "gifts", name = "Gifts" }
    local FIXED = { tales = true, waiting = true }

    local function Clean(name)
        local t = tostring(name or ""):gsub("||", "|"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%c|]", " ")
        t = t:match("^%s*(.-)%s*$") or ""
        if #t > ns.SHELF_NAME_MAX then t = t:sub(1, ns.SHELF_NAME_MAX):match("^(.-)%s*$") end
        return t
    end

    -- Every shelf in order; the two defaults are always there
    function ns.GetShelves()
        if not RetoldDB then return {} end
        local list = type(RetoldDB.shelves) == "table" and RetoldDB.shelves or {}
        RetoldDB.shelves = list
        for _, d in ipairs(ns.DEFAULT_SHELVES) do
            local have = false
            for _, s in ipairs(list) do if s.id == d.id then have = true end end
            if not have then table.insert(list, { id = d.id, name = d.name, runs = d.runs }) end
        end
        return list
    end

    function ns.FindShelf(id)
        for _, s in ipairs(ns.GetShelves()) do
            if s.id == id then return s end
        end
        return nil
    end

    -- The story shelf a story stands on (an unknown or missing one: tales)
    function ns.StoryShelf(st)
        local s = st and st.shelf and ns.FindShelf(st.shelf)
        if s and not s.runs then return s.id end
        return "tales"
    end

    function ns.CreateShelf(name)
        local n = Clean(name)
        if n == "" then return nil, "Give the shelf a name." end
        local list = ns.GetShelves()
        if #list >= 12 then return nil, "The Library holds 12 shelves at most." end
        local s = { id = "sh" .. tostring(time()) .. tostring(math.random(100, 999)), name = n }
        table.insert(list, s)
        ns.Notify("shelfChanged", s.id)
        return s
    end

    -- The gifts shelf, made when the first gift arrives (renamable and
    -- deletable like any shelf of the player's)
    function ns.EnsureGiftShelf()
        local s = ns.FindShelf(ns.GIFT_SHELF.id)
        if s then return s end
        s = { id = ns.GIFT_SHELF.id, name = ns.GIFT_SHELF.name }
        table.insert(ns.GetShelves(), s)
        ns.Notify("shelfChanged", s.id)
        return s
    end

    function ns.RenameShelf(id, name)
        local s = ns.FindShelf(id)
        local n = Clean(name)
        if not s or n == "" then return false end
        s.name = n
        ns.Notify("shelfChanged", id)
        return true
    end

    function ns.CanDeleteShelf(id)
        return ns.FindShelf(id) ~= nil and not FIXED[id]
    end

    -- Its stories go back to Finished tales
    function ns.DeleteShelf(id)
        if not ns.CanDeleteShelf(id) then return false end
        local list = ns.GetShelves()
        for i = #list, 1, -1 do
            if list[i].id == id then table.remove(list, i) end
        end
        for _, st in ipairs(ns.GetStories()) do
            if st.shelf == id then st.shelf = nil end
        end
        ns.Notify("shelfChanged", id)
        return true
    end

    function ns.MoveShelf(id, delta)
        local list = ns.GetShelves()
        for i, s in ipairs(list) do
            if s.id == id then
                local j = i + delta
                if j < 1 or j > #list then return false end
                list[i], list[j] = list[j], list[i]
                ns.Notify("shelfChanged", id)
                return true
            end
        end
        return false
    end

    function ns.MoveStoryToShelf(storyId, shelfId)
        local st = ns.FindStory(storyId)
        local s = ns.FindShelf(shelfId)
        if not st or not s or s.runs or st.example then return false end
        st.shelf = (shelfId ~= "tales") and shelfId or nil
        ns.Notify("shelfChanged", shelfId)
        return true
    end

    -- 0.8.0: the shelf order (newest first inside each). 0.8.3: "Where"
    -- puts dungeons first, then raids, then the open world; "Who was
    -- there" and "When" stand newest first on the room's bookcase (the
    -- close-up shelf groups them, Stories/ShelfFind.lua)
    local function When(st) return tostring(st.startDate or "") end
    local RANK = { dungeon = "1", raid = "2" }
    local function Place(st) return (RANK[st.kind] or "3") .. tostring(st.instanceName or st.zone or ""):lower() end
    local SORTS = {
        DATE = function(a, b) return nil end,
        PLACE = function(a, b) if Place(a) ~= Place(b) then return Place(a) < Place(b) end end,
        -- your own order (a book you dragged); a book that has no place
        -- yet stands first, newest first
        MANUAL = function(a, b)
            local pa, pb = tonumber(a.shelfPos) or 0, tonumber(b.shelfPos) or 0
            if pa ~= pb then return pa < pb end
        end,
    }
    function ns.SortStories(list, mode)
        local first = SORTS[mode or ns.Get("shelfSort")] or SORTS.DATE
        table.sort(list, function(a, b)
            local r = first(a, b)
            if r ~= nil then return r end
            if When(a) ~= When(b) then return When(a) > When(b) end
            if (a.importedAt or 0) ~= (b.importedAt or 0) then return (a.importedAt or 0) > (b.importedAt or 0) end
            return tostring(a.id) < tostring(b.id)
        end)
        return list
    end

    -- The stories on one story shelf, in the shelf order
    function ns.ShelfStories(shelfId)
        local out = {}
        for _, st in ipairs(ns.GetStories()) do
            if ns.StoryShelf(st) == shelfId then out[#out + 1] = st end
        end
        return ns.SortStories(out)
    end

    -- 0.8.0, part 7: a book put down by hand. It goes on `shelfId` as the
    -- `index`-th book there, and from then on the shelves keep "Your
    -- order" (st.shelfPos, a number per story). The first time, every
    -- shelf's order as it shows now is kept, so nothing else moves.
    function ns.PlaceStory(storyId, shelfId, index)
        local st, s = ns.FindStory(storyId), ns.FindShelf(shelfId)
        if not st or not s or s.runs or st.example then return false end
        -- (0.8.3: a book moved to another shelf only moves; the order
        -- changes to "My own order" only when a book is put somewhere on
        -- its own shelf, and the second answer says it did)
        local switched = false
        if ns.StoryShelf(st) ~= shelfId and ns.Get("shelfSort") ~= "MANUAL" then
            st.shelf = (shelfId ~= "tales") and shelfId or nil
            ns.Notify("shelfChanged", shelfId)
            return true, false
        end
        if ns.Get("shelfSort") ~= "MANUAL" then
            switched = true
            for _, sh in ipairs(ns.GetShelves()) do
                if not sh.runs then
                    for i, x in ipairs(ns.ShelfStories(sh.id)) do x.shelfPos = i end
                end
            end
            ns.Set("shelfSort", "MANUAL")
        end
        st.shelf = (shelfId ~= "tales") and shelfId or nil
        local list = {}
        for _, x in ipairs(ns.ShelfStories(shelfId)) do
            if x ~= st then list[#list + 1] = x end
        end
        index = math.max(1, math.min(tonumber(index) or (#list + 1), #list + 1))
        table.insert(list, index, st)
        for i, x in ipairs(list) do x.shelfPos = i end
        ns.Notify("shelfChanged", shelfId)
        return true, switched
    end

    -- This character's saved recordings with no story yet (the unbound
    -- pages), newest first
    function ns.RunsWithoutStory()
        local out = {}
        for _, adv in ipairs(ns.MyRuns()) do
            if adv ~= ns.GetActiveAdventure() and not ns.RunHasStory(adv) then out[#out + 1] = adv end
        end
        return out
    end
end
