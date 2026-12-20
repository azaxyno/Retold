local _, ns = ...

-- =========================================================
-- All zones (1.4 window, package 1C): the moment cards of every living
-- volume of the character in one list, for My Journey's "All zones" view.
-- Read-only. The cards are ns.VolumeCards' own, unchanged, so a card reads
-- the same here as on its volume's own pages; nothing is numbered across
-- zones (each card keeps its place in its own volume).
--
--   ns.VolumeCardsAll(opts) -> a list, newest volume first, of
--       { vol = volume, title = "Duskwood" | "The month of Frost", cards = { ... } }
--   opts.mode      "zone" or "endgame": only volumes of that kind
--   opts.withEmpty a volume with no card yet stays in the list
--   opts.withPreview a test build's preview volume stays in the list (My
--                  Journey's picker and All zones show the preview as if
--                  real; 1.4 fix round 1)
--   A deleted volume, and a test build's preview volume unless asked for,
--   are left out.
-- In character the title is the volume's own name on its spine.
-- =========================================================

local function Title(vol)
    if vol.mode == "endgame" then
        local TV = ns.taleVolume
        local word = TV and TV.MonthWord and TV.MonthWord(vol.month) or nil
        return word or tostring(vol.month or "")
    end
    return tostring(vol.place or "")
end

local function Newest(vol) return tonumber(vol.lastAt) or tonumber(vol.firstAt) or 0 end

function ns.VolumeCardsAll(opts)
    opts = type(opts) == "table" and opts or {}
    local out = {}
    if not (ns.VolumesOf and ns.VolumeCards) then return out end
    local okL, vols = pcall(ns.VolumesOf)
    if not okL or type(vols) ~= "table" then return out end
    local V = ns.soloVol
    local list = {}
    for _, vol in ipairs(vols) do
        if type(vol) == "table" and not vol.deleted and not (V and V.Preview and V.Preview(vol) and not opts.withPreview)
            and (not opts.mode or vol.mode == opts.mode) then
            list[#list + 1] = vol
        end
    end
    table.sort(list, function(a, b)
        if Newest(a) ~= Newest(b) then return Newest(a) > Newest(b) end
        return tostring(a.id) > tostring(b.id)
    end)
    for _, vol in ipairs(list) do
        local ok, cards = pcall(ns.VolumeCards, vol)
        if not ok then ns.Debug("error", "all zones, " .. tostring(vol.id) .. ": " .. tostring(cards)) end
        cards = ok and type(cards) == "table" and cards or {}
        if #cards > 0 or opts.withEmpty then
            out[#out + 1] = { vol = vol, title = Title(vol), cards = cards }
        end
    end
    return out
end
