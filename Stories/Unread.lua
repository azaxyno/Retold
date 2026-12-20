local _, ns = ...

-- =========================================================
-- What waits unread (1.4 window, package 1C): one read-only door for the
-- count seals on the rail and the launcher.
--
--   ns.UnreadCounts() -> { journey = n, adventures = n, companions = n, total = n }
--     adventures  books of this character's runs whose tale was never opened
--                 (the same test the reading stand makes: st.taleRead), gifts,
--                 the example and solo volumes left out, and no cap: the stand
--                 shows at most its own three, the seal counts them all
--     journey     moments added to the active volume since it was last looked
--                 at (ns.VolumeNewMoments); 0 while living volumes are off
--     companions  letters waiting (the count the letter pile shows)
--     total       the sum. The screen words a seal "1" to "9", then "9+".
-- Never throws: a part that cannot be read counts 0. Nothing is written.
-- In character each count is a seal on a book's edge: "three letters wait".
-- =========================================================

local function Count(fn)
    local ok, n = pcall(fn)
    n = ok and tonumber(n) or 0
    if n ~= n or n < 0 then return 0 end
    return math.floor(n)
end

local function Adventures()
    if not ns.NewTales then return 0 end
    local n = 0
    for _, st in ipairs(ns.NewTales() or {}) do
        if type(st) == "table" and (not ns.BookIsNews or ns.BookIsNews(st)) and not st.isSimulated then n = n + 1 end
    end
    return n
end

local function Journey()
    if ns.Get and ns.Get("soloVolumes") == false then return 0 end
    if not (ns.ActiveVolume and ns.VolumeNewMoments) then return 0 end
    local vol = ns.ActiveVolume()
    if type(vol) ~= "table" or vol.deleted then return 0 end
    return ns.VolumeNewMoments(vol)
end

local function Companions()
    if not ns.WaitingLetters then return 0 end
    local keys = ns.WaitingLetters()
    return type(keys) == "table" and #keys or 0
end

function ns.UnreadCounts()
    local out = { journey = Count(Journey), adventures = Count(Adventures), companions = Count(Companions) }
    out.total = out.journey + out.adventures + out.companions
    return out
end
