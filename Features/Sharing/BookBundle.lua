local ADDON_NAME, ns = ...

-- =========================================================
-- Share my books for research (1.1.0). The player ticks adventures and
-- copies them as plain text, then pastes it themselves (for example into
-- an issue on the public feedback page). Nothing is sent: Retold has no
-- internet access and this file only builds text on demand. Nothing is
-- saved either.
--
-- One block per adventure:
--   A. the raw adventure (its Full Log, built again from the recording)
--   B. the built-in writer's book (made again now from the recording:
--      the writer gives the same book each time, and an AI book replaces
--      the saved one, so the saved copy is not always the built-in one)
--   C. the AI book, when the player has one saved
-- A book with no recording behind it (its run was deleted) gives only the
-- saved book.
--
-- Always left out: whispers, journal entries, signatures, notes on
-- companions, other players' RP profile lines, guild names, screenshots
-- (only the marker lines stay) and OOC chat (never recorded).
-- Names: "swap" (default) gives every other player a stand-in ("Friend A"),
-- the same in every block; your own character keeps its name. "keep" keeps
-- all names as played.
--
-- Parts: a GitHub issue or comment holds 65,536 characters at most, so the
-- text is cut into parts of PART_MAX characters or less. "pack" makes
-- each part smaller with the share code's packing (unreadable until
-- Dev/bundle_unpack.py reads it back).
--
-- How it would read in character: the text here is a hand-over of what
-- was recorded and written; it adds no shown fact of its own.
-- =========================================================
local PART_MAX = 60000
local HEAD_ROOM = 400         -- room for a part's own header and end line
local B = {}
ns.bundle = B
B.PART_MAX = PART_MAX

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Plain(s)
    s = tostring(s or "")
    if ns.ShareClean then local ok, c = pcall(ns.ShareClean, s, true) if ok and type(c) == "string" then s = c end end
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\r", ""))
end

-- =========================================================
-- Which adventures can be picked
-- =========================================================
local function OwnName(rec)
    local o = ns.OwnerOf and ns.OwnerOf(rec)
    if type(o) ~= "string" or o == "" then o = type(rec.char) == "string" and rec.char or nil end
    return o
end

local function MakeItem(adv, st)
    local rec = adv or st
    local item = { adv = adv, st = st, rec = rec }
    item.key = adv and ("run:" .. tostring(adv.id)) or ("story:" .. tostring(st.id))
    item.title = Trim((st and st.title) or (adv and adv.title) or "") ~= "" and Trim((st and st.title) or adv.title) or "An adventure"
    item.date = rec.startDate or (st and st.startDate) or ""
    item.zone = rec.zone or ""
    item.time = tonumber(rec.startTime) or tonumber(st and st.importedAt) or 0
    item.hasRun = adv ~= nil
    item.ai = st ~= nil and not st.quick and not st.example and type(st.story) == "string" and st.story ~= ""
    item.saved = st ~= nil and type(st.story) == "string" and st.story ~= ""
    item.built = adv ~= nil and ns.BookWorthy and ns.BookWorthy(adv) or false
    return item
end

-- Newest first. A book that was shared TO the player is not theirs to hand
-- over, and the live recording is not finished.
function B.Candidates()
    if ns.EnsureDB then ns.EnsureDB() end
    local live = ns.GetActiveAdventure and ns.GetActiveAdventure()
    local out, withRun = {}, {}
    for _, adv in ipairs((RetoldDB and RetoldDB.adventures) or {}) do
        if type(adv) == "table" and adv ~= live and not adv.example then
            local st = ns.StoryForRun and ns.StoryForRun(adv.id)
            if not (st and st.shared) then
                withRun[adv.id] = true
                out[#out + 1] = MakeItem(adv, st)
            end
        end
    end
    for _, st in ipairs(ns.GetStories and ns.GetStories() or {}) do
        if type(st) == "table" and not st.shared and not st.example and not (st.runId and withRun[st.runId]) then
            out[#out + 1] = MakeItem(nil, st)
        end
    end
    table.sort(out, function(a, b) return a.time > b.time end)
    return out
end

-- =========================================================
-- Cleaning a text
-- =========================================================
local function DropBlock(lines, startPat)
    -- removes a header line that matches startPat and the "- ..." lines under it
    local out, skipping = {}, false
    for _, l in ipairs(lines) do
        if l:find(startPat) then
            skipping = true
        elseif skipping and l:find("^%- ") then
            -- still the same block
        else
            skipping = false
            out[#out + 1] = l
        end
    end
    return out
end

-- Takes a text, returns it without what is never handed over
local function Clean(text, own)
    text = Plain(text)
    local lines = {}
    for l in (text .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = l end
    lines = DropBlock(lines, "^Journal %(")
    local out = {}
    local me = own and own:lower() or nil
    for _, l in ipairs(lines) do
        local drop = false
        if l:find("^%[[%d:]+%]%s*%[Whisper") or l:find("^%[Whisper") then drop = true end
        if l:find("^Guildmates in the party:") then drop = true end
        local who = l:match("^%[RP%]%s+([^:]+):")
        if who and (not me or who:lower() ~= me) then drop = true end
        if not drop then
            out[#out + 1] = (l:gsub(" <[^>]+> %(guildmate%)", ""))
        end
    end
    return table.concat(out, "\n")
end
B.Clean = Clean

-- =========================================================
-- Names
-- =========================================================
local function Esc(s) return (s:gsub("%p", "%%%0")) end

local function Swap(text, from, to)
    local left = from:find("^%w") and "%f[%w]" or ""
    local right = from:find("%w$") and "%f[%W]" or ""
    return (text:gsub(left .. Esc(from) .. right, (to:gsub("%%", "%%%%"))))
end

local function Letter(n)
    if n <= 26 then return string.char(64 + n) end
    return tostring(n)
end

-- One map for all the picked adventures, so one person has one stand-in
-- everywhere. Returns { { from, to }, ... } longest names first, and the
-- list "Friend A = a name" for the preview (not put in the text).
function B.NameMap(items)
    local byFull, order = {}, {}
    local firstOwners, ownFirst = {}, {}
    local function Add(name, own)
        local full = ns.StripRealm and ns.StripRealm(name) or name
        if type(full) ~= "string" or full == "" then return end
        local low = full:lower()
        if own then ownFirst[(full:match("^(%S+)") or full):lower()] = true; ownFirst[low] = true return end
        if byFull[low] then return end
        order[#order + 1] = full
        byFull[low] = { name = full, label = "Friend " .. Letter(#order) }
        local first = (full:match("^(%S+)") or full):lower()
        firstOwners[first] = (firstOwners[first] or 0) + 1
    end
    for _, item in ipairs(items) do
        local rec = item.rec
        local own = OwnName(rec)
        if own then Add(own, true) end
        local roster = ns.MergedRoster and ns.MergedRoster(rec.participants) or (rec.participants or {})
        for i, p in ipairs(roster) do
            if type(p) == "table" and type(p.name) == "string" then
                local isOwn = own and p.name:lower() == own:lower()
                if not own and i == 1 then isOwn = true end
                if not isOwn then Add(p.name) end
            end
        end
    end
    local map, seenFrom = {}, {}
    for _, name in ipairs(order) do
        local e = byFull[name:lower()]
        map[#map + 1] = { e.name, e.label }
        local first = name:match("^(%S+)")
        if first and first ~= name and #first >= 3 and firstOwners[first:lower()] == 1 and not ownFirst[first:lower()]
            and not seenFrom[first] then
            seenFrom[first] = true
            map[#map + 1] = { first, e.label }
        end
    end
    table.sort(map, function(a, b) return #a[1] > #b[1] end)
    return map, order
end

local function ApplyNames(text, map)
    for _, m in ipairs(map or {}) do text = Swap(text, m[1], m[2]) end
    return text
end

-- =========================================================
-- One adventure as text
-- =========================================================
local function Section(name, body)
    return "----- " .. name .. " -----\n" .. body .. "\n"
end

local function Telling(item)
    -- returns the texts { log, built, ai, savedBuilt } (nil when absent)
    local adv, st = item.adv, item.st
    local own = OwnName(item.rec)
    local t = {}
    if adv then
        local ok, log = pcall(ns.BuildAdventureFullLog, adv)
        if ok and type(log) == "string" then t.log = Clean(log, own) end
        if item.built then
            local okB, book = pcall(ns.BuildBook, adv)
            if okB and type(book) == "string" and book ~= "" then t.built = Clean(book, own) end
        end
    end
    if st and type(st.story) == "string" and st.story ~= "" then
        if st.quick then
            if not t.built then t.savedBuilt = Clean(st.story, own) end
        else
            t.ai = Clean(st.story, own)
        end
    end
    return t
end

-- The block of one adventure, names not swapped yet. Cached per window.
function B.Block(item, n)
    local t = item.text or Telling(item)
    item.text = t
    local rec = item.rec
    local older = ns.OlderRecording and ns.OlderRecording(item.adv or item.st)
    local head = { "===== ADVENTURE " .. tostring(n or 1) .. " =====" }
    head[#head + 1] = string.format("run: %s | kind: %s | zone: %s | date: %s | recorded with: %s | older recording: %s",
        tostring(item.adv and ns.RunCode and ns.RunCode(item.adv) or "none"), tostring(rec.kind or "?"), tostring(rec.zone or "?"),
        tostring(rec.startDate or "?"), tostring(rec.addonVersion or "?"), older and "yes" or "no")
    local has = {}
    if t.log then has[#has + 1] = "raw adventure" end
    if t.built then has[#has + 1] = "built-in book" end
    if t.savedBuilt then has[#has + 1] = "built-in book (saved copy only, no recording)" end
    if t.ai then has[#has + 1] = "AI book" end
    head[#head + 1] = "tellings: " .. (#has > 0 and table.concat(has, ", ") or "none")
    local out = { table.concat(head, "\n"), "" }
    if t.log then out[#out + 1] = Section("A. RAW ADVENTURE (Full Log)", t.log) end
    if t.built then out[#out + 1] = Section("B. BUILT-IN BOOK (the current writer, written again now from the recording)", t.built) end
    if t.savedBuilt then out[#out + 1] = Section("B. BUILT-IN BOOK (the saved copy)", t.savedBuilt) end
    if t.ai then out[#out + 1] = Section("C. AI BOOK (the saved book, told with the AI template)", t.ai) end
    out[#out + 1] = "===== END ADVENTURE " .. tostring(n or 1) .. " ====="
    return table.concat(out, "\n")
end

-- How many characters the picked items come to (for the window's size
-- line): readable, or packed when ns.SharePack can shrink it.
function B.Size(items, packed)
    local total = 0
    for i, item in ipairs(items) do
        local block = B.Block(item, i)
        if packed then
            item.packLen = item.packLen or #ns.SharePack(block, true)
            total = total + item.packLen
        else
            total = total + #block
        end
    end
    return total
end

function B.PartsFor(chars)
    return math.max(1, math.ceil(chars / (PART_MAX - HEAD_ROOM)))
end

-- =========================================================
-- Parts
-- =========================================================
local function Lines(text)
    local t = {}
    for l in (text .. "\n"):gmatch("([^\n]*)\n") do t[#t + 1] = l end
    return t
end

-- cuts one text into pieces of cap characters or less, at line ends
local function Cut(text, cap)
    local pieces, cur, len = {}, {}, 0
    local function Flush() if #cur > 0 then pieces[#pieces + 1] = table.concat(cur, "\n") cur, len = {}, 0 end end
    for _, l in ipairs(Lines(text)) do
        while #l > cap do      -- one enormous line is cut inside
            Flush()
            pieces[#pieces + 1] = l:sub(1, cap)
            l = l:sub(cap + 1)
        end
        if len + #l + 1 > cap then Flush() end
        cur[#cur + 1] = l
        len = len + #l + 1
    end
    Flush()
    return pieces
end

local function Pack(piece, cap, out)
    local z = ns.SharePack(piece, true)
    if #z <= cap or #piece < 200 then out[#out + 1] = z return end
    local half = Cut(piece, math.ceil(#piece / 2))
    if #half < 2 then half = { piece:sub(1, math.floor(#piece / 2)), piece:sub(math.floor(#piece / 2) + 1) } end
    for _, h in ipairs(half) do Pack(h, cap, out) end
end

-- items: picked items; opts.names "swap" (default) or "keep"; opts.pack;
-- opts.recall adds the memories log (numbers only) as a last block.
-- Returns the parts (each a ready text), and the names used (for the
-- preview).
function B.Build(items, opts)
    opts = opts or {}
    local keep = opts.names == "keep"
    local map, names = {}, {}
    if not keep then map, names = B.NameMap(items) end
    local cap = PART_MAX - HEAD_ROOM
    local blocks = {}
    for i, item in ipairs(items) do
        blocks[i] = keep and B.Block(item, i) or ApplyNames(B.Block(item, i), map)
    end
    if opts.recall and ns.RecallLogText then
        local ok, txt = pcall(ns.RecallLogText)
        if ok and type(txt) == "string" and txt ~= "" then blocks[#blocks + 1] = txt end
    end
    local bodies = {}
    if opts.pack then
        local all = table.concat(blocks, "\n\n")
        local rawCap = 200000
        for _, piece in ipairs(Cut(all, rawCap)) do Pack(piece, cap, bodies) end
    else
        local cur, len = {}, 0
        local function Flush() if #cur > 0 then bodies[#bodies + 1] = table.concat(cur, "\n\n") cur, len = {}, 0 end end
        for i, block in ipairs(blocks) do
            if #block > cap then
                Flush()
                for j, piece in ipairs(Cut(block, cap - 60)) do
                    bodies[#bodies + 1] = (j > 1 and ("[continues adventure " .. i .. "]\n") or "") .. piece
                end
            else
                if len + #block + 2 > cap then Flush() end
                cur[#cur + 1] = block
                len = len + #block + 2
            end
        end
        Flush()
    end
    local parts = {}
    local n = #bodies
    local mode = (keep and "names kept" or "other players swapped for stand-ins") .. (opts.pack and ", packed" or ", readable")
    for i, body in ipairs(bodies) do
        local sum = ns.Adler32 and ns.Adler32(body) or 0
        parts[i] = string.format("RETOLD RESEARCH BUNDLE\npart %d of %d | %d adventure(s) picked | %s | addon %s | check %s\n\n%s\n\nEND OF PART %d OF %d",
            i, n, #items, mode, tostring(ns.VERSION or "?"), tostring(sum), body, i, n)
    end
    return parts, names
end
