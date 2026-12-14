local ADDON_NAME, ns = ...

-- =========================================================
-- Tell it anew (1.3): a dungeon book written before the chronicler can be
-- told again by the 1.3 writer while the book is open, and put back.
--   ns.MayRetell(st)         -> yes, reason  (the one question the button asks)
--   ns.RetellBook(id, opts)  -> ok, storyId  (the one rebuild: wraps SaveBuiltBook)
--   ns.RevertRetell(id)      -> ok           (every field back, byte for byte)
--   ns.ClearRetell(id, why)  -> true if a snapshot was dropped ("close" | "load")
-- The mark: st.voice = 2 is a book the chronicler wrote (set in
-- ns.SaveBuiltBook). No mark = written before 1.3. st.prevTell holds the
-- book as it was (a whole copy) only while its spread is open.
-- =========================================================
local function Copy(v, depth)
    if type(v) ~= "table" then return v end
    depth = depth or 0
    if depth > 8 then return nil end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x, depth + 1) end
    return t
end

local function Words(s)
    local n = 0
    for _ in tostring(s or ""):gmatch("%S+") do n = n + 1 end
    return n
end

-- Is the button on this book? Answers yes/no and why, so the log says it.
function ns.MayRetell(st)
    if not ns.CHRONICLER then return false, "switch off" end
    if type(st) ~= "table" then return false, "no book" end
    if st.example then return false, "example book" end
    if ns.IsGift and ns.IsGift(st) then return false, "shared copy" end
    if st.seasonId or not st.runId then return false, "season or farm book" end
    if st.quick ~= true then return false, "AI telling" end
    local run = ns.StoryRun and ns.StoryRun(st)
    if not run then return false, "run not on this PC" end
    local okKind, kind = pcall(ns.StoryKindOf, run)
    -- (1.3) an open-road book too: its kinds, open and close lines, errand batching
    -- and elites are the chronicler's, so an older road book can be told anew
    if not okKind or (kind ~= "dungeon" and kind ~= "world") then return false, "not a dungeon or road run (" .. tostring(kind) .. ")" end
    if st.voice == 2 and not st.prevTell then return false, "already told by the 1.3 writer (" .. kind .. ")" end
    if ns.BookWorthy and not ns.BookWorthy(run) then return false, "run has too little (" .. kind .. ")" end
    return true, (st.prevTell and "told anew, can revert" or "written before 1.3") .. " (" .. kind .. ")"
end

-- The built-in telling written again. opts.keep: the book does not look new
-- (title, import time, read and told marks stay) and nothing says "added".
function ns.RetellBook(advId, opts)
    local run = advId and ns.FindAdventure(advId)
    if not run then return false end
    opts = type(opts) == "table" and opts or {}
    local old = ns.StoryForRun(run.id)
    local snap
    if opts.keep and old then
        if old.prevTell then snap = old.prevTell
        else
            old.prevTell = nil
            snap = Copy(old)
        end
    end
    local oldWords = old and Words(old.story) or 0
    local ok, id = ns.SaveBuiltBook(run)
    if not ok then return false end
    local st = ns.FindStory(id)
    if opts.keep and st and snap then
        local ob = type(snap.book) == "table" and snap.book or {}
        if ob.title and st.book and st.book.title ~= ob.title then
            st.story = ns.ReplaceBookTitle(st.story, st.book.title, ob.title)
            st.book.title = ob.title
        end
        st.importedAt, st.taleRead, st.taleTold = snap.importedAt, snap.taleRead, snap.taleTold
        st.prevTell = snap
    elseif st then
        st.prevTell = nil   -- (a plain "write it again" is meant to stay)
    end
    if st then ns.Debug("ui", string.format("retell: rewrote %s words %d/%d", tostring(id), oldWords, Words(st.story))) end
    return ok, id
end


-- every field back exactly as it was; the snapshot goes
function ns.RevertRetell(advIdOrStoryId)
    local st = ns.FindStory(advIdOrStoryId) or ns.StoryForRun(advIdOrStoryId)
    if not st or type(st.prevTell) ~= "table" then return false end
    local snap = st.prevTell
    for k in pairs(st) do st[k] = nil end
    for k, v in pairs(snap) do st[k] = v end
    st.prevTell = nil
    ns.Debug("ui", "retell: reverted " .. tostring(st.id))
    return true, st.id
end

function ns.ClearRetell(storyId, why)
    local st = ns.FindStory(storyId)
    if not st or st.prevTell == nil then return false end
    st.prevTell = nil
    ns.Debug("ui", "retell: prevTell cleared (" .. tostring(why or "close") .. ")")
    return true
end

-- a crash or a logout with the book open leaves a snapshot behind: the new
-- telling stays
ns.On("PLAYER_LOGIN", function()
    if type(RetoldDB) ~= "table" or type(RetoldDB.stories) ~= "table" then return end
    for _, st in ipairs(RetoldDB.stories) do
        if type(st) == "table" and st.prevTell ~= nil then ns.ClearRetell(st.id, "load") end
    end
end)
