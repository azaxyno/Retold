-- Solo living volumes (1.4, milestone 2, package V): the life of a volume.
-- The store and the door are Features/Solo/SoloVolumes.lua (shared table
-- ns.soloVol). Here:
--  * arrivals and visits: an arrival is only noted in memory and becomes an
--    "arrive" beat when ten minutes have passed in the zone or a second beat
--    comes there, judged when the next event comes (no timer). Never on a
--    flight or as a ghost. A return after another zone or twelve hours is a
--    new visit;
--  * binding: by hand, at level 60, twelve levels above the volume's top,
--    and at level 60 the month's turn (a month of fewer than three beats
--    folds into the next). A bound zone volume can be opened again; it is
--    then bound like any other, its twelve levels counted from the level it
--    was opened again at (vol.reopenLv, data step 51);
--  * the book hook: milestone 3 brings ns.BuildVolumeBook; at logout it is
--    called for every volume that changed, when it exists;
--  * a deleted volume book takes its volume and that volume's grudges along;
--  * whether the quiet note "a new volume opened" would be due.
--   ns.BindVolume(id, why), ns.ReopenVolume(id), ns.VolumeNeedsBook(vol),
--   ns.VolumeNoteDue(vol), ns.VolumeNoteTold(), ns.VolumeNewMoments(vol), ns.VolumeSeen(vol)
--   signals: volumeBound(vol, why), volumeChanged(vol), volumeSeen(vol)
local ADDON, ns = ...

local V = ns.soloVol

local ARRIVE_AFTER = 600        -- s in a zone before an arrival is a beat
local NEW_VISIT_GAP = 12 * 3600 -- s away before a return is a new visit
local OUTLEVELED = 12           -- levels above a volume's top that bind it
local THIN_MONTH = 3            -- a month with fewer beats folds into the next

local function Now() return time and time() or 0 end

-- =========================================================
-- Arrivals and visits (memory only)
-- =========================================================
local here = nil      -- { zmap, since, sub, pinMap, x, y, newVisit, made }
local lastZone = nil  -- the last zone (not a city) you stood in

-- What the door would refuse anyway for an arrival: judge it again later
local AGAIN = { instance = true, flight = true, ghost = true, ["no character yet"] = true }

local function MakeArrive()
    local h = here
    local beat, why = ns.VolumeBeat("arrive", { at = h.since, sub = h.sub, mapId = h.pinMap, x = h.x, y = h.y },
        { mapId = h.zmap, noArrival = true, newVisit = h.newVisit })
    if beat or not AGAIN[why] then h.made = true end
    -- an arrival left untold while a recording runs is still a new visit
    if not beat and why == "recording" and h.newVisit then
        local vol = V.ByKey("zone:" .. h.zmap)
        if vol and vol.state == "active" then
            vol.visits = (vol.visits or 0) + 1
            vol.currentVisit = vol.visits
        end
    end
end

-- Turn the noted arrival into a beat when it has earned one: ten minutes in
-- the zone, or a second beat (`kind`) for the same zone (`zmap`)
function V.Judge(now, kind, zmap)
    local h = here
    if not h or h.made then return end
    if now - h.since >= ARRIVE_AFTER or (kind and kind ~= "arrive" and zmap == h.zmap) then MakeArrive() end
end

local function NoteArrival(now)
    if V.OnTaxi() or V.Dead() then return end
    local zmap, row = V.ZoneOf(V.CurrentMap())
    if not row or row.kind ~= "zone" then return end   -- a city, an instance, a map with no row: the arrival stands
    if here and here.zmap == zmap then return end
    local vol = V.ByKey("zone:" .. zmap)
    local newVisit = not vol or (lastZone ~= nil and lastZone ~= zmap) or (now - (tonumber(vol.lastAt) or 0) >= NEW_VISIT_GAP)
    lastZone = zmap
    local pinMap, x, y = V.Pin()
    here = { zmap = zmap, since = now, sub = V.SubZone(), pinMap = pinMap, x = x, y = y, newVisit = newVisit,
        made = not newVisit }
    ns.Debug("verbose", string.format("volume arrival noted: map %d (%s)", zmap, newVisit and "new visit" or "same visit"))
end

local function Moved()
    local now = Now()
    V.Judge(now)
    NoteArrival(now)
end
ns.On({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_CONTROL_GAINED",
    "PLAYER_UNGHOST", "PLAYER_ALIVE" }, Moved)

-- (for the harness: the arrival held in memory)
function V.Arrival() return here end
function V.ForgetArrival() here, lastZone = nil, nil end

-- =========================================================
-- Binding
-- =========================================================
function ns.BindVolume(id, why)
    local vol = type(id) == "table" and id or ns.VolumeOf(id)
    if type(vol) ~= "table" or vol.state == "bound" then return false end
    why = why or "manual"
    vol.state = "bound"
    vol.boundAt = Now()
    vol.boundReason = why
    vol.reopened, vol.reopenLv = nil, nil
    local dropped = V.Prune(vol, V.BOUND_KEEP)
    vol.dirty = true
    ns.Debug("info", string.format("volume bound: %s (%s, %d beats kept, %d trimmed)", tostring(vol.id), why, #vol.beats, dropped))
    if ns.SelfCheckSeen then ns.SelfCheckSeen("volume bound", why) end
    ns.Notify("volumeBound", vol, why)
    ns.Notify("volumeChanged", vol)
    return true
end

-- A bound zone volume takes every beat again. It is bound again like any
-- other: at level 60, or twelve levels above the level it was opened again at
-- (counted from the reopening, not from its top, or levels gained there while
-- it is open would push its binding on).
function ns.ReopenVolume(id)
    local vol = type(id) == "table" and id or ns.VolumeOf(id)
    if type(vol) ~= "table" or vol.state ~= "bound" or vol.mode ~= "zone" then return false end
    vol.state = "active"
    vol.boundAt, vol.boundReason = nil, nil
    vol.reopened = true
    local lv = V.Level()
    vol.reopenLv = lv > 0 and lv or nil
    vol.dirty = true
    ns.Debug("info", string.format("volume reopened: %s at level %s", tostring(vol.id), tostring(vol.reopenLv or "?")))
    ns.Notify("volumeChanged", vol)
    return true
end

-- At level 60 the month's turn: last month's volume is bound, or folds into
-- this month's when it holds fewer than three beats
function V.MonthCheck(now)
    local cur = V.Month(now)
    for _, vol in ipairs(ns.VolumesOf()) do
        if vol.mode == "endgame" and vol.state == "active" and type(vol.month) == "string" and vol.month < cur and not V.Preview(vol) then
            if #vol.beats >= THIN_MONTH then
                ns.BindVolume(vol, "month")
            else
                local into = V.ByKey("endgame:" .. cur)
                if not into then
                    -- the thin month becomes this month's volume (its book goes on)
                    ns.Debug("info", string.format("volume folded: %s (%d beats) carries on as %s", tostring(vol.id), #vol.beats, cur))
                    vol.month, vol.key = cur, "endgame:" .. cur
                    vol.dirty = true
                    ns.Notify("volumeChanged", vol)
                else
                    for _, b in ipairs(vol.beats) do V.AddBeat(into, b, { merged = true }) end
                    -- what the thin month had already let go of stays counted
                    local held, was = V.CountOf(vol.beats), V.TotalsOf(vol)
                    into.totals = type(into.totals) == "table" and into.totals or {}
                    for k, n in pairs(was) do
                        into.totals[k] = (tonumber(into.totals[k]) or 0) + math.max(n - held[k], 0)
                    end
                    table.sort(into.beats, function(a, b) return (tonumber(a.at) or 0) < (tonumber(b.at) or 0) end)
                    for _, g in pairs(ns.CharState().grudges or {}) do
                        if type(g) == "table" and g.volumeId == vol.id then g.volumeId = into.id end
                    end
                    local mine = V.Mine()
                    if mine then mine[vol.id] = nil end
                    ns.Debug("info", string.format("volume folded: %s into %s", tostring(vol.id), tostring(into.id)))
                    if vol.storyId and ns.DeleteStory then ns.DeleteStory(vol.storyId) end
                end
            end
        end
    end
end

-- Level 60 binds every leveling volume; twelve levels above a volume's top
-- bind that one. A volume opened again counts its twelve levels from the
-- level it was opened again at (a book opened again by an older build that
-- has none yet counts from the level the character has now).
function V.CheckBinds(lv)
    lv = tonumber(lv) or V.Level()
    if lv <= 0 or not V.Mine() then return end
    for _, vol in ipairs(ns.VolumesOf()) do
        if vol.mode == "zone" and vol.state == "active" and not V.Preview(vol) then
            local top = tonumber(vol.lvTo)
            if vol.reopened then
                if not tonumber(vol.reopenLv) then vol.reopenLv = lv end
                top = vol.reopenLv
            end
            if lv >= 60 then
                ns.BindVolume(vol, "level60")
            elseif top and lv >= top + OUTLEVELED then
                ns.BindVolume(vol, "outleveled")
            end
        end
    end
    if lv >= 60 then V.MonthCheck(Now()) end
end

ns.On("PLAYER_LEVEL_UP", function(_, level) V.CheckBinds(ns.SafeNum(level)) end)
local checked = false
ns.On("PLAYER_ENTERING_WORLD", function()
    if not checked and V.Mine() then
        checked = true
        V.CheckBinds()
    end
    Moved()
end)

-- =========================================================
-- The book hook, the size line, a deleted book
-- =========================================================
function ns.VolumeNeedsBook(vol)
    return type(vol) == "table" and type(vol.beats) == "table" and #vol.beats > 0 and (vol.dirty == true or vol.storyId == nil)
end

-- About how many bytes a table takes in the saved file
local function Bytes(v, depth)
    if type(v) == "string" then return #v + 3 end
    if type(v) ~= "table" then return 6 end
    if depth > 6 then return 0 end
    local n = 4
    for k, x in pairs(v) do n = n + Bytes(k, depth + 1) + Bytes(x, depth + 1) + 2 end
    return n
end
V.Bytes = function(v) return Bytes(v, 1) end

ns.On("PLAYER_LOGOUT", function()
    V.Judge(Now())
    if not V.Mine() then return end
    local shown = 0
    for _, vol in ipairs(ns.VolumesOf()) do
        if ns.VolumeNeedsBook(vol) and ns.BuildVolumeBook then
            local ok, err = pcall(ns.BuildVolumeBook, vol)
            if not ok then ns.Debug("error", "volume book: " .. tostring(err)) end
        end
        if shown < 12 then
            shown = shown + 1
            ns.Debug("info", string.format("volume size: %s %s, %d beats, about %d bytes", tostring(vol.id), tostring(vol.state),
                #vol.beats, V.Bytes(vol)))
        end
    end

    -- (a forgotten memory marks books of every character; each one that
    -- already has a telling is told anew now, not at that character's next logout)
    if ns.BuildVolumeBook then
        local mine, retold = V.Mine() or {}, 0
        V.EachVolume(function(vol)
            if mine[vol.id] ~= vol and vol.dirty == true and vol.storyId ~= nil and not vol.deleted
                and type(vol.beats) == "table" and #vol.beats > 0 then
                local ok, err = pcall(ns.BuildVolumeBook, vol)
                if ok then retold = retold + 1 else ns.Debug("error", "volume book of another character: " .. tostring(err)) end
            end
        end)
        if retold > 0 then ns.Debug("info", "volume books of other characters told anew at logout: " .. retold) end
    end
end)

-- A deleted volume book takes its volume and that volume's grudges along
ns.Listen("storyDeleted", function(gone)
    if type(gone) ~= "table" then return end
    -- (1.4: a telling that recalled this book, its volume, its moments or its
    -- scores is told anew without them)
    local cited = {}
    if gone.id ~= nil then cited["s:" .. tostring(gone.id)] = true end
    local id = gone.volumeId
    if id == nil then
        if next(cited) and ns.VolumeRetellCiting then ns.VolumeRetellCiting(function(k) return cited[k] end) end
        return
    end
    cited["v:" .. tostring(id)] = true
    local nGrudges, found = 0, nil
    V.EachVolume(function(vol, c, vid)
        if vid == id then
            found = vol
            c.volumes[vid] = nil
            for k, g in pairs(type(c.grudges) == "table" and c.grudges or {}) do
                if type(g) == "table" and g.volumeId == id then
                    c.grudges[k] = nil nGrudges = nGrudges + 1
                    if g.id ~= nil then cited["g:" .. tostring(g.id)] = true end
                end
            end
        end
    end)
    local prefix = "m:" .. tostring(id) .. "#"
    if ns.VolumeRetellCiting then
        ns.VolumeRetellCiting(function(k) return cited[k] or k:sub(1, #prefix) == prefix end)
    end
    if not found then return end
    found.deleted = true
    ns.Debug("info", string.format("volume deleted with its book: %s (%d grudges with it)", tostring(id), nGrudges))
    ns.Notify("volumeChanged", found)
end)

-- =========================================================
-- The quiet note (built with the book in milestone 4): once per account
-- =========================================================
function ns.VolumeNoteDue(vol)
    if type(vol) ~= "table" or type(RetoldDB) ~= "table" then return false end
    if ns.Get("volumeNotes") == false then return false end
    return RetoldDB.volumeNoteAt == nil
end

function ns.VolumeNoteTold()
    if type(RetoldDB) == "table" then RetoldDB.volumeNoteAt = Now() end
end

-- =========================================================
-- What the writer may keep in a volume (milestone 3, Stories/NarratorVolume.lua)
-- =========================================================
-- The kept line (ruling 4): the wording picked for a card's first sentence,
-- { group = "<bank>/<group>", n = its number, beats = the card's beat ids
-- "3,4,7", at = the lead-in of its spot, 0 for none }, so the card reads
-- the same while later cards come. A group of
-- nil forgets the card's entry. No signal: the words of the cards are the
-- same either way.
function ns.VolumeKeepLine(vol, cardId, group, n, beats, at)
    if type(vol) ~= "table" or cardId == nil then return false end
    cardId = tostring(cardId)
    if group == nil then
        if type(vol.kept) == "table" then vol.kept[cardId] = nil end
        return true
    end
    if type(vol.kept) ~= "table" then vol.kept = {} end
    vol.kept[cardId] = { group = tostring(group), n = tonumber(n) or 1, beats = beats and tostring(beats) or nil, at = tonumber(at) }
    return true
end

-- The book was written from the volume as it stands now
function ns.VolumeBookMade(vol)
    if type(vol) ~= "table" then return false end
    vol.dirty = false
    return true
end

-- The owner put a telling of their own in: the moments counted after it
-- start here (the last beat id given so far)
function ns.VolumeToldAt(vol)
    if type(vol) ~= "table" then return false end
    vol.toldBeat = (tonumber(vol.nextBeatId) or 1) - 1
    return true
end

-- =========================================================
-- The wax seals the pages brought down (milestone 4, package P): a seal
-- comes down once per bound book and once per settled score, then stays
-- still. Kept per volume as { [key] = true }, or the binding's time for
-- "bound" (a book bound again after it was opened again seals anew).
--   ns.VolumeSealSeen(vol, key) -> true when it came down already
--   ns.VolumeSealDown(vol, key)  -> remembers that it did
-- =========================================================
local function SealValue(vol, key)
    if key == "bound" then return tonumber(vol.boundAt) or true end
    return true
end
function ns.VolumeSealSeen(vol, key)
    if type(vol) ~= "table" or key == nil or type(vol.sealsSeen) ~= "table" then return false end
    local had = vol.sealsSeen[tostring(key)]
    return had ~= nil and had == SealValue(vol, tostring(key))
end
function ns.VolumeSealDown(vol, key)
    if type(vol) ~= "table" or key == nil then return false end
    if type(vol.sealsSeen) ~= "table" then vol.sealsSeen = {} end
    vol.sealsSeen[tostring(key)] = SealValue(vol, tostring(key))
    return true
end

-- =========================================================
-- What is new in a volume since it was last opened (milestone 5, package C,
-- ruling W6): growing never marks a book unread; the reading stand shows a
-- quiet "N new moments" instead. Kept as one plain number on the volume
-- (`seenBeat`, the last beat id given when it was opened), no data step.
--   ns.VolumeNewMoments(vol) -> the moments added since it was last opened
--                               (all of them while it was never opened)
--   ns.VolumeSeen(vol)       -> opened now: the count starts again from here
-- =========================================================
function ns.VolumeNewMoments(vol)
    if type(vol) ~= "table" or type(vol.beats) ~= "table" then return 0 end
    local seen = tonumber(vol.seenBeat) or 0
    local n = 0
    for _, b in ipairs(vol.beats) do
        if (tonumber(b.id) or 0) > seen then n = n + 1 end
    end
    return n
end

function ns.VolumeSeen(vol)
    if type(vol) ~= "table" then return false end
    local last = (tonumber(vol.nextBeatId) or 1) - 1
    if vol.seenBeat == last then return true end
    vol.seenBeat = last
    ns.Notify("volumeSeen", vol)
    return true
end
