local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES OF THE SOLO ROAD (1.4.0, Recall 2.0, A-Q1 part 2)
-- A living volume's book stands on the memory shelf only for these kinds
-- (RecallBooks.lua lets it on, RecallKinds.lua reads it with nothing else),
-- and these kinds read nothing but a volume. They ask the world memory
-- (Stories/WorldMemory.lua, W.SoloMoments) for the volume's moments as
-- plain facts, never the book's text:
--   road_grudge  a grudge settled          road_raise  someone raised you
--   road_save    someone pulled you back   road_duel   a duel
--   road_emote   a passer-by's built-in emote when you fell (its verb known)
--   road_gear    a piece put away after long service (where it was first worn)
--   road_mount   your first mount
--   road_buff    a stranger's blessing on you (low filler: small shelves only)
--   road_gift    a stranger's gift          road_trade  a trade with a stranger
-- (a close call you got out of alone stays in the volume's cards only)
-- A memory is keyed by the volume's id and the beat's id, so the same
-- moment is the same memory however the book is rewritten. Its Open goes
-- to the volume at that moment (UI.OpenVolume(volId, beatId); the
-- volume's overview when the moment is no longer kept).
-- Other players are named only while "Name other players in volumes" is
-- on (the world memory follows it); off, a person is "a stranger".
-- A moment younger than RECALL.minAge is not remembered yet, as a book.
-- Every rest, tier and pace of the shelf holds as for any book: a volume
-- is one book on the shelf. Only while the chronicler is on (Rc.On()).
-- Words: Stories/Banks/Bank_Recall2.lua, groups road.*.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall

RECALL.road = {
    stranger = "a stranger",    -- (a slot value, not prose: who, when no name may be said)
    tier = { grudge = "silver", raise = "gold", save = "gold", mount = "gold", duel = "silver", emote = "silver", gear = "silver",
        buff = "silver", gift = "silver", trade = "silver" },
}
-- (A-Q5) a settled grudge, a raise and a save are the moments a player remembers
for _, k in ipairs({ "road_grudge", "road_raise", "road_save" }) do RECALL.prio.high[k] = true end

local function First(full) return Rc.First(full) end

-- a foe as a line says it: one of its own by name ("the Ravager",
-- "Mor'Ladim"), one of many with its article ("a Murloc Tidehunter")
local ONE = { elite = true, rare = true, rareelite = true, worldboss = true, pvp = true }
function Rc.RoadFoe(x)
    local foe = tostring(x.foe or "")
    if foe == "" then return nil end
    if x.isPlayer then return foe end
    local W = ns.NarratorWords and ns.NarratorWords()
    local lord = ns.narratorFalls and ns.narratorFalls.Lord and ns.narratorFalls.Lord(foe)
    if W and (ONE[x.foeKind] or lord) and W.Article then
        local a, bare = W.Article(foe)
        return tostring(a or "") .. tostring(bare or foe)
    end
    return W and W.A and W.A(foe) or foe
end

local function ItemWord(name)
    local W = ns.NarratorWords and ns.NarratorWords()
    local item = W and W.The and W.The(name) or name
    return item, (item:gsub("^%l", string.upper))
end

-- (Neon sign-off A3) what a passer-by did when you fell, in the past:
-- only a built-in emote whose verb the volume's table knows ("Maelis
-- laughs at you." reads "laughed at you"); the sender is taken off the
-- front, the rest kept to its first sentence. A /emote of the player's
-- own words, a verb outside the table, or (names off) a line that names
-- someone else: nil, and the moment is not remembered.
function Rc.RoadDeed(l, names)
    local VN = ns.narratorVolume
    if type(l) ~= "table" or l.emoteKind ~= "standard" or type(l.text) ~= "string" or not (VN and VN.EmotePast) then return nil end
    local text = l.text
    if ns.narratorSpeech and ns.narratorSpeech.Clean then text = ns.narratorSpeech.Clean(text) end
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local full = tostring(l.who or "")
    full = ns.StripRealm and ns.StripRealm(full) or full
    local rest
    for _, n in ipairs({ full, full:match("^(%S+)") or "" }) do
        if n ~= "" and text:sub(1, #n + 1) == n .. " " then rest = text:sub(#n + 2) break end
    end
    if not rest then return nil end
    rest = (rest:match("^(.-)[%.!%?]") or rest):gsub("%s+$", "")
    local verb, tail = rest:match("^([%a']+)(.*)$")
    local past = verb and VN.EmotePast(verb)
    if not past then return nil end
    tail = tail or ""
    if tail:find("%d") then return nil end
    if not names then
        for w in tail:gmatch("%a[%w']*") do if w:match("^%u") and w ~= "I" then return nil end end
    end
    return past .. tail
end

-- One fact of the road as a memory (nil when it cannot be told)
function Rc.RoadMemory(x, now)
    local tag = x.tag
    local m = { tier = RECALL.road.tier[tag] or "silver", id = tostring(x.volId) .. ":" .. tostring(x.beatId),
        facts = { road = true }, slots = {}, at = x.at, placeName = x.place,
        volume = { volId = x.volId, cardId = x.beatId } }
    -- a person: their first name while names may be said, else "a stranger"
    local function Who(f)
        if x.who then
            m.who, m.person = x.who, x.who
            m.fam = Rc.Familiar(x.who)
        else
            m.slots.who = RECALL.road.stranger
            m.fam = 3
        end
        m.facts[f], m.facts.who = true, true
    end
    if tag == "grudge" then
        -- (Neon sign-off B6) a grudge against one of a kind (an elite, a rare,
        -- a lord, a player) is gold; against a common creature it is silver
        -- and told only when it took more than one fall
        local notable = x.isPlayer or ONE[x.foeKind] or (ns.narratorFalls and ns.narratorFalls.Lord and x.foe and ns.narratorFalls.Lord(x.foe))
        if not notable and not x.many then return nil end
        m.tier = notable and "gold" or "silver"
        m.facts.grudge = true
        local foe = Rc.RoadFoe(x)
        if foe then m.facts.foe, m.slots.foe = true, foe end
        if x.who then
            m.who, m.person, m.fam = x.who, x.who, Rc.Familiar(x.who)
            m.facts.with, m.facts.who = true, true
            m.group = "road.grudge.with"
        elseif x.many then
            m.facts.many = true
            m.group = "road.grudge.many"
        else
            m.group = "road.grudge"
        end
    elseif tag == "raise" then
        Who("raise")
        m.group = "road.raise"
    elseif tag == "save" then
        Who("save")
        m.group = "road.save"
    elseif tag == "duel" then
        Who("duel")
        if x.won == true then m.facts.won, m.group = true, "road.duel.won"
        elseif x.won == false then m.facts.lost, m.group = true, "road.duel.lost"
        else m.group = "road.duel" end
    elseif tag == "emote" then
        local deed = Rc.RoadDeed(x.line, x.who ~= nil)
        if not deed then return nil end
        Who("emote")
        m.facts.deed, m.slots.deed = true, deed
        m.group = "road.emote"
    elseif tag == "gear" then
        m.facts.item = true
        m.slots.item, m.slots.Item = ItemWord(x.item)
        if x.from and tostring(x.from):lower() ~= tostring(x.place):lower() then
            m.facts.from = true
            m.slots.from = Rc.Place({ zone = x.from, kind = "world" })
            m.group = "road.gear.from"
        else
            m.group = "road.gear"
        end
    elseif tag == "buff" then
        -- (1.4, Round C) a blessing from someone on the road: the plainest of
        -- care, so a low filler (Rc.LowFiller), told with the spell's own name
        Who("buff")
        local spell = x.spellId and ns.SpellName and ns.SpellName(x.spellId)
        if spell and spell ~= "" then
            m.facts.spell, m.slots.spell = true, spell
            m.group = "road.buff.spell"
        else
            m.group = "road.buff"
        end
    elseif tag == "gift" then
        Who("gift")
        m.group = "road.gift"
    elseif tag == "trade" then
        Who("trade")
        m.group = "road.trade"
    elseif tag == "mount" then
        m.facts.mount = true
        if x.mount then
            m.facts.named = true
            m.slots.mount = x.mount
            m.group = "road.mount.named"
        else
            m.group = "road.mount"
        end
    end
    if not m.group then return nil end
    return m
end

-- The moments of one volume, read once a book (the shelf's cache holds them)
local function ReadRoad(story, tag, kind)
    if story.volumeId == nil or not Rc.On() then return {} end
    local Wm = ns.WorldMemory
    if not (Wm and Wm.SoloMoments) then return {} end
    Rc.roadRead = Rc.roadRead or {}
    local now = time()
    -- (the names switch is part of the key: turned off, the next read names nobody)
    local namesOn = not (ns.Get and ns.Get("volumeStrangers") == false)
    local key = tostring(story.volumeId) .. (namesOn and "|names" or "|nameless")
    local list = Rc.roadRead[key]
    if not list or list.at ~= now then
        local ok, got = pcall(Wm.SoloMoments, nil, story.volumeId, now - RECALL.minAge, nil)
        list = { at = now, items = ok and type(got) == "table" and got or {} }
        Rc.roadRead[key] = list
        if not ok then ns.Debug("error", "memories of the road: " .. tostring(got)) end
        local counts = {}
        for _, x in ipairs(list.items) do counts[x.tag] = (counts[x.tag] or 0) + 1 end
        local parts = {}
        for _, t in ipairs(Wm.SOLO_TAGS or {}) do if counts[t] then parts[#parts + 1] = t .. " " .. counts[t] end end
        ns.Debug("recall", string.format("memories of the road: volume %s, %d moments old enough (%s), names %s", tostring(story.volumeId), #list.items,
            #parts > 0 and table.concat(parts, ", ") or "none", namesOn and "on" or "off"))
        if ns.SelfCheckSeen then ns.SelfCheckSeen("memory road moments read", #list.items > 0 and "some" or "none") end
    end
    local out = {}
    for _, x in ipairs(list.items) do
        if x.tag == tag then
            local m = Rc.RoadMemory(x, now)
            if m then out[#out + 1] = m end
        end
    end
    return out
end

-- (Neon sign-off B7) a close call you got yourself out of stays in the
-- volume's cards and is no memory: only what another player did for you is
for _, tag in ipairs({ "grudge", "raise", "save", "duel", "emote", "gear", "mount", "buff", "gift", "trade" }) do
    local kind = "road_" .. tag
    ns.RegisterRecallKind(kind, { volume = true, read = function(story) return ReadRoad(story, tag, kind) end })
end

-- What is read anew after the shelf changes
ns.Listen("shelfChanged", function() Rc.roadRead = {} end)
ns.Listen("storyAdded", function() Rc.roadRead = {} end)
ns.Listen("volumeBeat", function() Rc.roadRead = {} end)
-- Name other players in volumes turned on or off: every book is read anew
ns.Listen("setting", function(key)
    if key == "volumeStrangers" then
        Rc.roadRead = {}
        if Rc.Reset then Rc.Reset() end
    end
end)
