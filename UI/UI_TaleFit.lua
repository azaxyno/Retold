local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- Run Highlights never cut a value (Pass 1e, 19 Dec).
-- A highlight's row on the run ledger is its mark, its label, a dotted
-- leader and its value ("Name - 3 tries"). The value is laid whole first,
-- at its full measured width; the label takes what is left; the leader
-- takes the rest (it may be none). When the label still does not fit, it
-- takes its short wording, made where the label is made
-- (Tale.HIGHLIGHT_SHORT, Stories/TaleFailover.lua); if even that does
-- not fit, the label stands down. Nothing on the row ever ends in dots.
-- Proof for the next logout: "tale highlights" (each row's label, value,
-- the value's width against its room, cut yes or no).
-- =========================================================
local N = TL.N
local ICON = 23           -- the mark's room at the row's left
local GAP = 8             -- between the label and the value, leader or not

local function Width(fs) return math.ceil(N(TL.Unbounded(fs), 0)) end
local function Plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

TL.hlSeen = {}

-- c: the row (UI_TalePace.lua's Cell), h: the highlight, cw: the row's width
function TL.FitHighlight(c, h, cw, i)
    if i == 1 then TL.hlSeen = {} end
    cw = N(cw, 0)
    c.value:SetText(TL.HighlightValue(h))
    local vw = Width(c.value) + 2
    local room = cw - ICON - 2
    local cut = false
    if vw > room then
        -- (a value longer than the whole row: never on a real run; it is
        -- shown whole at the row's width and the proof says so)
        cut = true
        vw = room
    end
    c.value:SetWidth(vw)
    local labelRoom = cw - ICON - vw - GAP
    local label = tostring(h.label or "")
    local function Try(words)
        c.label:SetText("|cff" .. TL.MUTED .. words .. "|r")
        c.label:SetWidth(0)
        return Width(c.label) <= labelRoom, words
    end
    local fits, used = Try(label)
    if not fits and h.short then fits, used = Try(h.short) end
    if not fits then
        c.label:SetText("")
        used = ""
    end
    c.label:SetWidth(math.max(1, math.min(Width(c.label) + 1, math.max(1, labelRoom))))
    local rest = labelRoom - (used ~= "" and Width(c.label) or 0)
    c.leader:SetShown(rest > 10)
    TL.hlSeen[#TL.hlSeen + 1] = string.format("%s | %s | value %d of %d room | cut %s%s", used ~= "" and used or "(label stood down)",
        Plain(c.value:GetText()), vw, room, cut and "YES" or "no", used ~= label and (" (was " .. label .. ")") or "")
    local line = table.concat(TL.hlSeen, "; ")
    if ns.SelfCheckNote then ns.SelfCheckNote("tale highlights", line) end
end
