local ADDON_NAME, ns = ...

-- =========================================================
-- A solo volume given to a friend (1.4). The friend gets the living volume,
-- not only its prose: the cards with their titles and lines, the detail of
-- each card (where, the facts, the words that were said), the scores of the
-- road and its counts. It goes the way every book goes (Share.lua: a ping,
-- an offer the friend accepts, the pieces, a share code), as lines an older
-- reader skips, so an older Retold takes the same gift as an ordinary book.
-- The raw beats never leave: only what the writer made of them.
--
-- Other players (privacy):
--   * By default a shared volume names nobody but its teller. It is written
--     as if "Name other players in volumes" were off: every stranger, every
--     companion met on the road and every enemy player becomes "a stranger",
--     and their typed lines stay home. The friend you send it to keeps their
--     own lines, and their own name on the card that is about them.
--   * names = true (one box, for that send only): the volume goes as your
--     own books show it.
--   * Whispers never exist in a volume; a whisper line is dropped anyway.
--   * Your own telling of a volume goes as it is, unless it names someone
--     the volume met: then the built-in telling goes instead, and you hear so.
-- The friend's copy is a gift on the Gifts shelf (SharedStories.lua) with
-- st.giftVolume: read-only, never a volume of theirs, never a score of theirs.
--   ns.ShareVolumeWith(id, target, opts)  send (id: a volume or its book)
--   ns.VolumeShareCode(id, opts)          a share code for it
--   ns.GiftVolume(st)                     what the pages show for a gift
--   ns.GiftVolumeMoment(st, card)         one card's detail of a gift
-- =========================================================
local SV = {}
ns.shareVolume = SV

local STRANGER = "a stranger"
local CAP = { cards = 40, lines = 3, voices = 6, facts = 10, pins = 80, grudges = 20, company = 40, tales = 12, subs = 12,
    title = 80, line = 300, voice = 255, label = 40, value = 120, name = 60 }
SV.CAP = CAP
local MAX_PAYLOAD = 65536

local function Say(msg) print("|cffffd100Retold|r " .. msg) end
local function Plain(v, cap)
    local s = ns.ShareClean(v == nil and "" or tostring(v)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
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
local function Str(v) return type(v) == "string" and v ~= "" and v or nil end
local function Copy(v, seen)
    if type(v) ~= "table" then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local t = {}
    seen[v] = t
    for k, x in pairs(v) do t[k] = Copy(x, seen) end
    return t
end
local function Line(key, ...)
    local t = { ... }
    for i = 1, select("#", ...) do
        local v = t[i]
        if v == nil then v = "" elseif v == true then v = 1 elseif v == false then v = 0 end
        t[i] = Plain(v, 400)
    end
    return "@" .. key .. " " .. table.concat(t, "\t")
end
local function Same(a, b) return a and b and ns.ShareSameName and ns.ShareSameName(a, b) or false end

-- =========================================================
-- The sender's side
-- =========================================================
-- The volume behind a story or an id, and its story
function SV.Find(id)
    local st = ns.FindStory and ns.FindStory(id)
    local vol
    if type(st) == "table" and st.volumeId then vol = ns.VolumeOf and ns.VolumeOf(st.volumeId) end
    if not st and ns.VolumeOf then
        vol = ns.VolumeOf(id)
        if vol then
            local sid = ns.VolumeBookFresh and ns.VolumeBookFresh(vol) or vol.storyId
            st = sid and ns.FindStory and ns.FindStory(sid) or nil
        end
    end
    if type(vol) == "table" and vol.deleted then vol = nil end
    return st, vol
end

local function Whisper(l) return type(l) == "table" and type(l.ch) == "string" and l.ch:upper():find("WHISPER") ~= nil end
-- (1.4) your own built-in emote is the game's sentence and names the one you
-- aimed it at ("You wave at Maelis."): without names it stays home, unless
-- it was aimed at the friend it goes to
local function AimedAtOther(l, b, to)
    if not (l.mine and l.ch == "Emote" and l.emoteKind == "standard") then return false end
    local full = Str(b.who)
    if full and Same(full, to) then return false end
    for w in tostring(l.text or ""):gmatch("%a[%w']*") do
        if w ~= "You" and w ~= "I" and w:match("^%u") then return true end
    end
    return false
end
local function EnemyPlayer(b) return b.isPlayer or b.foeKind == "pvp" or b.kind == "pvp" end

-- The volume as it may leave: a copy with no whisper, no stranger's typed
-- line (but the friend's own), no enemy player's name and no link to a book
-- of yours. Names on the copy stay only while the writer counts them; the
-- writer is told not to name them (With, below).
function SV.Scrub(vol, to, names)
    local c = Copy(vol)
    c.kept = Copy(vol.kept)   -- (the same wordings, so the friend reads what you read)
    for _, b in ipairs(type(c.beats) == "table" and c.beats or {}) do
        if type(b.lines) == "table" then
            local keep = {}
            for _, l in ipairs(b.lines) do
                if type(l) == "table" and not Whisper(l) and (names or l.mine or Same(l.who, to)) and (names or not AimedAtOther(l, b, to)) then
                    keep[#keep + 1] = l
                end
            end
            b.lines = keep
        end
        if not names and EnemyPlayer(b) and Str(b.foe) then b.foe = STRANGER end
        b.storyId = nil
    end
    return c
end

-- Runs fn with the writer reading `copy` as `vol` (its owner and their
-- grudges) and, unless names, with other players unnamed. Both are put
-- back however fn ends.
local function With(vol, copy, names, fn)
    local VN = ns.narratorVolume
    local realOwner, realGet = VN and VN.Owner, ns.Get
    if VN and realOwner then
        VN.Owner = function(v, ...) if v == copy then return realOwner(vol, ...) end return realOwner(v, ...) end
    end
    if not names then
        ns.Get = function(k, ...) if k == "volumeStrangers" then return false end return realGet(k, ...) end
    end
    local ok, a, b, c = pcall(fn)
    if VN and realOwner then VN.Owner = realOwner end
    ns.Get = realGet
    if not ok then ns.Debug("error", "volume share: " .. tostring(a)) return nil end
    return a, b, c
end

-- The scores this volume opened, as the friend may read them
local function Grudges(vol, names)
    local out = {}
    local VN = ns.narratorVolume
    local c = VN and VN.Owner and select(1, VN.Owner(vol)) or nil
    for _, g in pairs(type(c) == "table" and type(c.grudges) == "table" and c.grudges or {}) do
        if type(g) == "table" and g.volumeId == vol.id and (g.status == "open" or g.status == "unfinished" or g.status == "settled")
            and #out < CAP.grudges then
            local pvp = EnemyPlayer(g)
            out[#out + 1] = { foe = (pvp and not names) and STRANGER or g.foe, kind = g.kind or "mob", status = g.status,
                deaths = g.deaths, settledAt = g.settledAt, lvGap = g.settledLvDiff, isPlayer = g.isPlayer, openedAt = g.openedAt or g.firstAt }
        end
    end
    table.sort(out, function(a, b) return (tonumber(a.openedAt) or 0) < (tonumber(b.openedAt) or 0) end)
    return out
end

-- The friend's own words and name on the detail of the card about them
local function Own(m, beats, to)
    if not to or type(m) ~= "table" then return end
    local mine, who = {}, nil
    for _, b in ipairs(beats) do
        for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do
            if type(l) == "table" and not l.mine and Same(l.who, to) and type(l.text) == "string" then mine[l.text] = l.who end
        end
        if b.kind == "stranger" and Same(b.who, to) then who = b.who end
    end
    for _, v in ipairs(m.voices or {}) do
        if not v.mine and v.who == nil and mine[v.text] then v.who = ns.StripRealm and ns.StripRealm(mine[v.text]) or mine[v.text] end
    end
    if who then
        for _, r in ipairs(m.facts or {}) do
            if r.label == "Who" then r.value = ns.StripRealm and ns.StripRealm(who) or who end
        end
    end
end

-- Everything the friend gets: the prose, the cards and their detail, the
-- road. nil when the writer could not make it.
function SV.Make(vol, to, names)
    local VN = ns.narratorVolume
    if not (VN and VN.Build and ns.VolumeOverview and ns.VolumeMoment) then return nil end
    local copy = SV.Scrub(vol, to, names)
    return With(vol, copy, names, function()
        local text, cards = VN.Build(copy)
        if not text then return nil end
        local view = { cards = {}, moments = {}, grudges = Grudges(vol, names), names = names and true or nil }
        local ov = ns.VolumeOverview(copy) or {}
        view.head = ov.head or {}
        local byBeat, byId = {}, {}
        for _, b in ipairs(copy.beats or {}) do byId[b.id] = b end
        for i, card in ipairs(cards or {}) do
            if i > CAP.cards then break end
            view.cards[i] = card
            for _, id in ipairs(card.beatIds or {}) do byBeat[id] = i end
            local m = ns.VolumeMoment(copy, card.beatIds or {})
            local beats = {}
            for _, id in ipairs(card.beatIds or {}) do if byId[id] then beats[#beats + 1] = byId[id] end end
            Own(m, beats, to)
            view.moments[i] = m
        end
        view.pins = {}
        for _, p in ipairs(ov.pins or {}) do
            if byBeat[p.beatId] and #view.pins < CAP.pins then
                view.pins[#view.pins + 1] = { card = byBeat[p.beatId], kind = p.kind, art = p.art, x = p.x, y = p.y, mapId = p.mapId }
            end
        end
        local co = ov.company or {}
        view.company = {}
        for _, s in ipairs(co.strangers or {}) do
            view.company[#view.company + 1] = { kind = "s", card = byBeat[s.beatId], how = s.how, class = s.class, won = s.won,
                name = (byId[s.beatId] and Same(byId[s.beatId].who, to)) and byId[s.beatId].who or s.name }
        end
        for _, f in ipairs(co.friends or {}) do
            view.company[#view.company + 1] = { kind = "f", card = byBeat[f.beatId], class = f.class,
                name = (byId[f.beatId] and Same(byId[f.beatId].who, to)) and byId[f.beatId].who or f.name }
        end
        for _, p in ipairs(co.parties or {}) do
            view.company[#view.company + 1] = { kind = "p", card = byBeat[p.beatId], members = #(p.members or {}), secs = p.secs }
        end
        view.roads = ov.roads or {}
        view.tales = {}
        for _, b in ipairs(vol.beats or {}) do
            if b.kind == "dungeon_link" and Str(b.place) and #view.tales < CAP.tales then
                view.tales[#view.tales + 1] = { place = b.place, runKind = b.runKind }
            end
        end
        return text, view
    end)
end

-- The volume's lines for the book text. lean: the cards alone (no detail)
function SV.Lines(view, lean)
    local L = {}
    local h = view.head or {}
    L[#L + 1] = Line("vol", 1, h.mode, h.place, h.month, h.lvFrom, h.lvTo, h.visits, h.evenings, h.state, h.why, h.firstAt, h.lastAt,
        view.names, h.reopened)
    for i, s in ipairs(h.subzones or {}) do if i <= CAP.subs then L[#L + 1] = Line("vz", s) end end
    for i, c in ipairs(view.cards) do
        local flags = (c.quote and "q" or "") .. (c.ember and "e" or "") .. (c.epilogue and "p" or "") .. (c.first and "f" or "")
        L[#L + 1] = Line("vc", i, c.arc, c.visit, c.at, c.sub, c.lv, c.art, flags, Plain(c.title, CAP.title))
        for k, l in ipairs(c.lines or {}) do if k <= CAP.lines then L[#L + 1] = Line("vl", i, Plain(l, CAP.line)) end end
        local m = not lean and view.moments[i]
        if type(m) == "table" then
            local w, pin, foe = m.where or {}, m.pin or {}, m.foe or {}
            L[#L + 1] = Line("vw", i, w.visit, w.lv, w.sub, w.at, w.mapId, pin.x, pin.y, pin.mapId, foe.name, foe.kind, foe.isPlayer)
            for k, v in ipairs(m.voices or {}) do
                if k <= CAP.voices then L[#L + 1] = Line("vv", i, v.mine, v.ch, v.who, v.class, Plain(v.text, CAP.voice), v.emoteKind) end
            end
            for k, r in ipairs(m.facts or {}) do
                if k <= CAP.facts then L[#L + 1] = Line("vf", i, Plain(r.label, CAP.label), Plain(r.value, CAP.value), r.n) end
            end
        end
    end
    for _, p in ipairs(view.pins or {}) do L[#L + 1] = Line("vp", p.card, p.kind, p.art, p.x, p.y, p.mapId) end
    for _, g in ipairs(view.grudges or {}) do
        L[#L + 1] = Line("vg", g.foe, g.kind, g.status, g.deaths, g.settledAt, g.lvGap, g.isPlayer, g.openedAt)
    end
    for i, c in ipairs(view.company or {}) do
        if i <= CAP.company then L[#L + 1] = Line("vm", c.kind, c.card, c.how, c.class, c.won, c.name, c.members, c.secs) end
    end
    local r = view.roads or {}
    L[#L + 1] = Line("vr", r.levels, r.errands, r.gear, r.closeCalls, r.mounts, r.pets, r.marks, r.elites, r.rares, r.levelsGained)
    for _, t in ipairs(view.tales or {}) do L[#L + 1] = Line("vt", t.place, t.runKind) end
    return L
end

-- The names the volume met (to tell whether your own telling says one)
local function Met(vol)
    local out = {}
    local function Put(n)
        if type(n) == "table" then n = n.name end
        if Str(n) then out[#out + 1] = n end
    end
    for _, b in ipairs(vol.beats or {}) do
        Put(b.who)
        for _, x in ipairs(type(b.names) == "table" and b.names or {}) do Put(x) end
        for _, x in ipairs(type(b.with) == "table" and b.with or {}) do Put(x) end
        for _, l in ipairs(type(b.lines) == "table" and b.lines or {}) do if type(l) == "table" and not l.mine then Put(l.who) end end
        if EnemyPlayer(b) then Put(b.foe) end
        -- (1.4: the party of a dungeon book this road links to; a telling, or
        -- the AI log it came from, may name them)
        local WM = ns.WorldMemory
        if b.storyId ~= nil and WM and WM.LinkedStorySummary then
            local ok, t = pcall(WM.LinkedStorySummary, b.storyId, { names = true })
            if ok and type(t) == "table" then for _, n in ipairs(t.companions or {}) do Put(n) end end
        end
    end
    return out
end
local function Says(text, name)
    local a, z = 1, nil
    while true do
        a, z = text:find(name, a, true)
        if not a then return false end
        if not text:sub(a - 1, a - 1):match("[%w']") and not text:sub(z + 1, z + 1):match("%w") then return true end
        a = z + 1
    end
end
function SV.NamesOthers(text, vol, to)
    text = ns.StripColors and ns.StripColors(tostring(text or "")) or tostring(text or "")
    local me = select(2, ns.narratorVolume.Owner(vol))
    for _, n in ipairs(Met(vol)) do
        if not Same(n, me) and not Same(n, to) then
            local full = ns.StripRealm and ns.StripRealm(n) or n
            local first = full:match("^(%S+)")
            if Says(text, full) or (first and #first > 2 and not Same(first, me) and Says(text, first)) then return true end
        end
    end
    return false
end

-- The book text of a volume's story (Share.lua asks here first).
-- opts: to (the friend's name, nil for a share code), names (the box).
-- Returns raw or nil, why.
function SV.Payload(st, opts)
    opts = opts or {}
    -- the privacy switch wins over the box: with it off nobody else is named
    local namesOff = ns.Get("volumeStrangers") == false
    if namesOff and opts.names then
        local o2 = {}
        for k, v in pairs(opts) do o2[k] = v end
        o2.names = nil
        opts = o2
        ns.Debug("info", "volume share: names box ignored, the privacy switch is off")
    end
    local vol = st.volumeId and ns.VolumeOf and ns.VolumeOf(st.volumeId) or nil
    if type(vol) == "table" and vol.deleted then vol = nil end
    local pass = {}
    for k, v in pairs(opts) do pass[k] = v end
    pass.asBook = true
    if not vol then
        -- the notes are gone: nobody can say who else the book names
        if opts.names then return ns.BuildSharePayload(st, pass) end
        return nil, "volgone"
    end
    local names = opts.names and true or false
    local text, view = SV.Make(vol, opts.to, names)
    if not text then return nil, "volume" end
    local own = st.quick ~= true and Str(st.story)
    local tmp = {}
    for k, v in pairs(st) do tmp[k] = v end
    if own and (names or not SV.NamesOthers(st.story, vol, opts.to)) then
        -- your own telling goes as it is
    else
        if own then Say("Your own telling of this volume names other players, so the built-in telling goes with it.") end
        local cleaned = ns.CleanStoryHeader(ns.NormalizeStoryText(text))
        local okC, colored = pcall(ns.AutoColorStory, cleaned, tmp)
        if okC and type(colored) == "string" then cleaned = colored end
        tmp.story, tmp.trust = cleaned, nil
        ns.storyStore.ApplyBook(tmp, cleaned)
        if ns.SealStory then ns.SealStory(tmp) end
    end
    local raw, why = ns.BuildSharePayload(tmp, pass)
    if not raw then return nil, why end
    local cut = raw:find("\n@story\n", 1, true)
    if not cut then return nil, "nostory" end
    for _, lean in ipairs({ false, true }) do
        local lines = table.concat(SV.Lines(view, lean), "\n")
        local out = raw:sub(1, cut) .. lines .. raw:sub(cut)
        if #out <= MAX_PAYLOAD then
            ns.Debug("info", string.format("volume share: %d cards, %s, %d bytes, names %s", #view.cards, lean and "cards only" or "with detail",
                #out, names and "on" or "off"))
            return out
        end
    end
    return nil, "big"
end

local WHY = { volgone = "This volume's notes are gone, so Retold can't tell who else it names. Tick the box to send it as it stands.",
    volume = "Could not write this volume out." }
for k, v in pairs(WHY) do ns.SHARE_WHY[k] = ns.SHARE_WHY[k] or v end

-- The pages' button: send a volume (by its id or its book's id) to a friend.
-- opts.names: the one box ("Name the other players in this copy").
function ns.ShareVolumeWith(id, target, opts)
    local st = SV.Find(id)
    if not st then return false, "No volume." end
    return ns.ShareStoryWith(st.id, target, { names = opts and opts.names and true or nil })
end
function ns.VolumeShareCode(id, opts)
    local st = SV.Find(id)
    if not st then return nil, "nostory" end
    return ns.BuildShareCode(st, { names = opts and opts.names and true or nil })
end

-- =========================================================
-- The friend's side: each line checked, kept on the gift
-- =========================================================
local ARCS = { arrival = 1, ["return"] = 1, fall = 1, debt = 1, settled = 1, named = 1, stranger = 1, company = 1, road = 1,
    errand = 1, edge = 1, kept = 1, mark = 1, tale = 1, later = 1 }
local function Word(v, cap) v = Plain(v, cap or 20) return v:match("^[%w_]+$") and v or nil end
local function Flag(v) return Num(v, 0, 1) == 1 or nil end
local function V(d) d.vol = d.vol or { cards = {}, moments = {}, pins = {}, grudges = {}, company = {}, tales = {}, head = { subzones = {} } } return d.vol end
local function Card(d, i)
    i = Num(i, 1, CAP.cards)
    return i and V(d).cards[i] and i or nil
end

local READ = {}
READ.vol = function(d, f)
    if Num(f[1]) ~= 1 then return end
    local h = V(d).head
    h.mode = f[2] == "endgame" and "endgame" or "zone"
    h.place = Plain(f[3], CAP.name)
    h.month = Plain(f[4], 7):match("^%d%d%d%d%-%d%d$")
    h.lvFrom, h.lvTo = Num(f[5], 0, 200), Num(f[6], 0, 200)
    h.visits, h.evenings = Num(f[7], 0, 9999), Num(f[8], 0, 9999)
    h.state = f[9] == "bound" and "bound" or "active"
    h.why = Word(f[10])
    h.firstAt, h.lastAt = Num(f[11], 0), Num(f[12], 0)
    d.vol.names = Flag(f[13])
    h.reopened = Flag(f[14])
    d.vol.ok = true
end
READ.vz = function(d, f)
    local subs = V(d).head.subzones
    local s = Plain(f[1], CAP.name)
    if s ~= "" and #subs < CAP.subs then subs[#subs + 1] = s end
end
READ.vc = function(d, f)
    local i = Num(f[1], 1, CAP.cards)
    if not i or not ARCS[f[2]] then return end
    local fl = tostring(f[8] or "")
    V(d).cards[i] = { id = i, beatIds = { i }, arc = f[2], visit = Num(f[3], 0, 9999) or 1, at = Num(f[4], 0) or 0,
        sub = Str(Plain(f[5], CAP.name)), lv = Num(f[6], 0, 200), art = Word(f[7], 30), title = Plain(f[9], CAP.title), lines = {},
        quote = fl:find("q", 1, true) and true or nil, ember = fl:find("e", 1, true) and true or nil,
        epilogue = fl:find("p", 1, true) and true or nil, first = fl:find("f", 1, true) and true or nil }
end
READ.vl = function(d, f)
    local i = Card(d, f[1])
    local s = Plain(f[2], CAP.line)
    if i and s ~= "" and #d.vol.cards[i].lines < CAP.lines then table.insert(d.vol.cards[i].lines, s) end
end
local function Moment(d, i)
    local m = d.vol.moments[i]
    if not m then m = { beatIds = { i }, where = {}, voices = {}, facts = {} } d.vol.moments[i] = m end
    return m
end
READ.vw = function(d, f)
    local i = Card(d, f[1])
    if not i then return end
    local m = Moment(d, i)
    m.where = { visit = Num(f[2], 0, 9999), lv = Num(f[3], 0, 200), sub = Str(Plain(f[4], CAP.name)), at = Num(f[5], 0), mapId = Num(f[6], 0, 1e7) }
    local x, y = Num(f[7], 0, 1), Num(f[8], 0, 1)
    if x and y then m.pin = { x = x, y = y, mapId = Num(f[9], 0, 1e7) } end
    local foe = Str(Plain(f[10], CAP.name))
    if foe then m.foe = { name = foe, kind = Word(f[11]), isPlayer = Flag(f[12]) } end
end
READ.vv = function(d, f)
    local i = Card(d, f[1])
    local text = Plain(f[6], CAP.voice)
    if not i or text == "" then return end
    local m = Moment(d, i)
    if #m.voices >= CAP.voices then return end
    -- (1.4: f[7] the kind of an emote; an older reader stops at f[6])
    local kind = Word(f[7])
    m.voices[#m.voices + 1] = { mine = Flag(f[2]), ch = Word(f[3]), who = Str(Plain(f[4], CAP.name)), class = Word(f[5]), text = text,
        emoteKind = (kind == "standard" or kind == "custom") and kind or nil }
end
READ.vf = function(d, f)
    local i = Card(d, f[1])
    local label, value = Plain(f[2], CAP.label), Plain(f[3], CAP.value)
    if not i or label == "" or value == "" then return end
    local m = Moment(d, i)
    if #m.facts < CAP.facts then m.facts[#m.facts + 1] = { label = label, value = value, n = Num(f[4]) } end
end
READ.vp = function(d, f)
    local pins = V(d).pins
    local x, y = Num(f[4], 0, 1), Num(f[5], 0, 1)
    if not x or not y or #pins >= CAP.pins then return end
    pins[#pins + 1] = { card = Num(f[1], 1, CAP.cards), kind = Word(f[2]), art = Word(f[3], 30), x = x, y = y, mapId = Num(f[6], 0, 1e7) }
end
local STATUS = { open = true, unfinished = true, settled = true }
READ.vg = function(d, f)
    local list = V(d).grudges
    local foe = Plain(f[1], CAP.name)
    if foe == "" or not STATUS[f[3]] or #list >= CAP.grudges then return end
    list[#list + 1] = { foe = foe, kind = Word(f[2]) or "mob", status = f[3], deaths = Num(f[4], 0, 9999) or 0, settledAt = Num(f[5], 0),
        lvGap = Num(f[6], -200, 200), isPlayer = Flag(f[7]), openedAt = Num(f[8], 0) }
end
READ.vm = function(d, f)
    local list = V(d).company
    if #list >= CAP.company then return end
    local kind = (f[1] == "s" or f[1] == "f" or f[1] == "p") and f[1] or nil
    if not kind then return end
    list[#list + 1] = { kind = kind, card = Num(f[2], 1, CAP.cards), how = Word(f[3]), class = Word(f[4]), won = Num(f[5], 0, 1) and Flag(f[5]) or nil,
        lost = Num(f[5], 0, 1) == 0 or nil, name = Str(Plain(f[6], CAP.name)), members = Num(f[7], 0, 40), secs = Num(f[8], 0, 1e6) }
end
local ROADS = { "levels", "errands", "gear", "closeCalls", "mounts", "pets", "marks", "elites", "rares", "levelsGained" }
READ.vr = function(d, f)
    local r = {}
    for k, key in ipairs(ROADS) do r[key] = Num(f[k], 0, 9999) or 0 end
    V(d).roads = r
end
READ.vt = function(d, f)
    local list = V(d).tales
    local place = Plain(f[1], CAP.name)
    if place ~= "" and #list < CAP.tales then list[#list + 1] = { place = place, runKind = Word(f[2]) } end
end
SV.KEYS = {}
for key, fn in pairs(READ) do
    SV.KEYS[#SV.KEYS + 1] = key
    if ns.ShareReadKey then ns.ShareReadKey(key, fn) end
end

-- What was read, laid on the new gift (SharedStories.lua). Cards with no
-- line and holes are left out; a volume with no card is no volume.
function SV.Keep(st, d)
    local v = type(d) == "table" and d.vol
    if type(v) ~= "table" or not v.ok then return end
    local cards, moments, map = {}, {}, {}
    for i = 1, CAP.cards do
        local c = v.cards[i]
        if c and #c.lines > 0 then
            cards[#cards + 1] = c
            map[i] = #cards
            c.id, c.beatIds = #cards, { #cards }
            local m = v.moments[i]
            if m then m.beatIds = { #cards } moments[#cards] = m end
        end
    end
    if #cards == 0 then return end
    for _, p in ipairs(v.pins) do p.card = p.card and map[p.card] or nil end
    for _, c in ipairs(v.company) do c.card = c.card and map[c.card] or nil end
    st.giftVolume = { v = 1, head = v.head, cards = cards, moments = moments, pins = v.pins, grudges = v.grudges,
        company = v.company, roads = v.roads or {}, tales = v.tales, names = v.names }
    ns.Debug("info", string.format("volume gift kept: %d cards, %d with detail", #cards, (function() local n = 0 for _ in pairs(moments) do n = n + 1 end return n end)()))
end

-- =========================================================
-- What the pages read for a gift (the shapes of ns.VolumeOverview and
-- ns.VolumeMoment, with the labels of this copy of Retold). nil when the
-- book is not a volume someone gave you.
-- =========================================================
local function TV() return ns.taleVolume or {} end
function ns.GiftVolume(st)
    local g = type(st) == "table" and st.shared and type(st.giftVolume) == "table" and st.giftVolume or nil
    if not g then return nil end
    local T = TV()
    local h = Copy(g.head or {})
    h.gift = true
    h.monthWord = h.mode == "endgame" and T.MonthWord and T.MonthWord(h.month) or nil
    if h.mode == "endgame" and h.monthWord then h.place = h.monthWord end
    h.stateLabel = T.STATE and T.STATE[h.state or "active"] or nil
    h.whyLabel = h.why and T.WHY and (T.WHY[h.why] or h.why) or nil
    local out = { head = h, cards = Copy(g.cards or {}), pins = Copy(g.pins or {}), roads = Copy(g.roads or {}), grudges = {},
        company = { strangers = {}, friends = {}, parties = {} }, tales = {}, names = g.names, from = st.shared.author }
    for _, r in ipairs(g.grudges or {}) do
        local row = Copy(r)
        row.kindLabel = T.FOEKIND and T.FOEKIND[row.kind or "mob"] or nil
        out.grudges[#out.grudges + 1] = row
    end
    for _, c in ipairs(g.company or {}) do
        if c.kind == "s" then
            out.company.strangers[#out.company.strangers + 1] = { card = c.card, name = c.name, unnamed = c.name == nil or nil, how = c.how,
                howLabel = T.HOW and c.how and T.HOW[c.how] or nil, class = c.class, won = c.won }
        elseif c.kind == "f" then
            out.company.friends[#out.company.friends + 1] = { card = c.card, name = c.name, class = c.class }
        else
            out.company.parties[#out.company.parties + 1] = { card = c.card, members = c.members, secs = c.secs }
        end
    end
    for _, t in ipairs(g.tales or {}) do
        out.tales[#out.tales + 1] = { place = t.place, runKind = t.runKind, kindLabel = T.RUNKIND and T.RUNKIND[t.runKind or "dungeon"] or nil }
    end
    return out
end

-- card: the card's number (or its beatIds, as the gift's cards carry them)
function ns.GiftVolumeMoment(st, card)
    local g = type(st) == "table" and st.shared and type(st.giftVolume) == "table" and st.giftVolume or nil
    if type(card) == "table" then card = card[1] end
    local m = g and type(g.moments) == "table" and g.moments[tonumber(card) or 0] or nil
    return m and Copy(m) or nil
end
