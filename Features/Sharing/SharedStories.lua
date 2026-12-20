local ADDON_NAME, ns = ...

local Stories, NewStoryId, ApplyBook = ns.storyStore.List, ns.storyStore.NewId, ns.storyStore.ApplyBook

-- =========================================================
-- Shared stories (0.7.0): a book a friend sent (Share.lua) or a pasted
-- share code. Saved in one go as a new story on the Gifts shelf, never
-- linked to a run of yours and never written into an existing story,
-- except "Replace" of the same book from the same author.
--   st.shared = { author (who wrote it), giver (who passed it on, when
--   not the author), at, version, via ("whisper" / "code"), srcId }
-- 0.8.2 plan, part 8: st.trust.from = what the sender's book said
-- (StoryTrust.lua); st.format = the sender's story format, so an old
-- text is upgraded when the book opens (StoryFormat.lua)
-- =========================================================
function ns.FindSharedStory(author, srcId)
    if not author or not srcId then return nil end
    for _, st in ipairs(Stories()) do
        local sh = type(st) == "table" and st.shared
        if type(sh) == "table" and sh.srcId == srcId then
            -- (the one who wrote it, or the friend who passed it on; 1.1.0:
            -- by the full name, a first name alone still finds an old gift)
            for _, who in ipairs({ sh.author, sh.giver }) do
                if ns.ShareSameName(who, author) then return st end
            end
        end
    end
    return nil
end

-- d: the book from ns.ReadSharePayload. o = { author, via, mode = "replace" | "both" }
-- Returns ok, storyId.
function ns.AddSharedStory(d, o)
    if type(d) ~= "table" or type(d.story) ~= "string" then return false end
    ns.EnsureDB()
    o = o or {}
    -- (1.0, the author: a book given on keeps the one who wrote it; the friend who
    -- passed it to you is only its giver)
    local author = d.from or o.author or "Unknown"
    local st = { id = NewStoryId() }
    local old = (o.mode ~= "both") and ns.FindSharedStory(author, d.src) or nil
    local parts = {}
    for _, p in ipairs(d.parts or {}) do
        p.gear = d.gear and d.gear[p.idx] or nil
        p.look = d.looks and d.looks[p.idx] or nil
        p.idx = nil
        table.insert(parts, p)
    end
    -- the author stands where the reader would on their own books: their
    -- gear and look go into their party entry
    -- (1.1.0: by the full name; a party entry kept as a first name alone
    -- is taken only when no entry has the whole name)
    local who
    if d.char then
        for _, p in ipairs(parts) do if not who and p.name and ns.ShareExactName(p.name, d.char) then who = p end end
        for _, p in ipairs(parts) do if not who and p.name and ns.ShareSameName(p.name, d.char) then who = p end end
    end
    if not who and d.char then
        who = { name = d.char }
        table.insert(parts, 1, who)
    end
    if who then
        who.gear = (d.gear and d.gear[0]) or who.gear
        who.look = (d.looks and d.looks[0]) or who.look
        who.face = d.face
        who.author = true
    end
    st.participants = parts
    st.title, st.kind, st.zone, st.instanceName, st.ejInstance = d.title, d.kind, d.zone, d.instanceName, d.ejInstance
    st.startDate, st.endDate, st.startTime, st.endTime, st.duration = d.startDate, d.endDate, d.startTime, d.endTime, d.duration
    st.char = d.char
    st.bossKills, st.bossInfo = {}, {}
    for _, b in ipairs(d.bosses or {}) do
        table.insert(st.bossKills, b.name)
        st.bossInfo[b.name] = { encounter = b.encounter, cls = b.cls ~= "" and b.cls or nil, level = b.level, kind = "skull" }
    end
    st.places = d.places
    -- 1.1.0: a raid night's facts, so the book is told as one here too (ShareRaid.lua)
    if ns.shareRaid then pcall(ns.shareRaid.Keep, st, d) end
    -- 1.4: a solo volume's cards and their detail, read-only (ShareVolume.lua)
    if ns.shareVolume then pcall(ns.shareVolume.Keep, st, d) end
    -- 1.0.1: the map that came with it (ShareMap.lua)
    st.map = ns.shareMap and ns.shareMap.Keep(d) or nil
    local giver = o.author and not ns.ShareSameName(o.author, author) and o.author or nil
    st.shared = { author = author, giver = giver, at = time(), version = d.app, via = o.via or "code", srcId = d.src,
        signature = d.signature, signDrawn = d.signDrawn }
    -- (0.8.3: a gift goes on the shelf of the character who took it)
    st.owner = ns.Me() or st.owner
    st.shelf = ns.GIFT_SHELF.id
    local cleaned = ns.NormalizeStoryText(d.story)
    st.story = cleaned
    st.importedAt = time()
    st.importedWith = ns.VERSION
    ApplyBook(st, cleaned)
    if d.title and d.title ~= "" then
        st.book.title = d.title
        st.book.edited.title = true
    end
    -- 0.8.2 plan, part 8: what the sender's book said (recorded, edited),
    -- and whether the words that came are the words that were sent. A
    -- book from an older version says nothing, and nothing is claimed.
    if type(d.trust) == "table" then
        local sent = d.trust.words ~= nil and d.trust.words ~= st.trust.words
        st.trust.from = { rec = d.trust.rec, edited = (d.trust.edited or sent) or nil, sent = (sent and not d.trust.edited) or nil,
            free = d.trust.free }
        st.format = d.trust.format or 0
    else
        st.format = 0
    end
    if old then
        st.id = old.id
        st.shelf = old.shelf or st.shelf
        for k in pairs(old) do old[k] = nil end
        for k, v in pairs(st) do old[k] = v end
        st = old
    else
        table.insert(Stories(), 1, st)
    end
    if ns.EnsureGiftShelf then ns.EnsureGiftShelf() end
    ns.Debug("run", string.format("shared story saved (%d chars, via %s)", #cleaned, tostring(st.shared.via)))
    ns.Notify("shelfChanged", st.shelf)
    return true, st.id
end
