local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- A raid's Page 2 middle block and map (1.1.0; approved mockup
-- mockups/raids-alpha.html, the author's newer wishes win): where a dungeon has
-- its lords of the place, a raid night has a ledger that is never a wall
-- of lords:
--   * a badge: the shape of the night, in one inked stamp;
--   * a tally: how many lords fell and how often the company was driven back;
--   * one or two spotlight lords, each a stamp with what became of it;
--   * the full ledger by wing, on hover (UI.raidLedger.Text, also what the
--     Journal shows for a raid night);
--   * the tucked "raids are in Alpha" slip, until it is put away.
-- The map drawer keeps only the road up to the door: inside, it goes dark
-- (the lords are in the ledger). The facts come from tale.raid
-- (Stories/TaleRaidWire.lua, TaleRaid.lua); nothing here is saved except
-- that the slip was put away (RetoldDB.raidEarlyNote).
-- In character: the stamp is the clerk's mark on the night, a lord's line
-- is a name on the wall of the hall.
-- (1.4, wave 2, package 2C) Every piece lies on the book's right column
-- (TL.right, a child of TL.pageR, 512 wide): the rows take its width, the
-- words are a size larger, the head and captions never under 12.
-- =========================================================
local R = UI.raidLedger or {}
UI.raidLedger = R
local N, Text, Tex = TL.N, TL.Text, TL.Tex
local W = TL.RIGHT.w
local right = TL.right
local G = TL.LEDGER

R.ARCH = { the_breakthrough = "A breakthrough night", the_long_night = "A long night", the_short_wing = "A short visit",
    the_clean_clear = "A clean sweep", the_single_foe = "One foe, all night", the_steady_road = "A long, steady night" }
R.STATE = { fell = "Fell", first = "Fell at last", stands = "Still stands", locked = "Not yet open to you" }
R.ALPHA = "Raids are in Alpha: their pages may shift as the raids are learned."

local function Times(n)
    n = N(n, 0)
    return n == 1 and "once" or (n .. " tries")
end

-- the whole ledger as text lines, a wing at a time
function R.Text(ledger)
    local out = {}
    for _, w in ipairs(type(ledger) == "table" and ledger.wings or {}) do
        out[#out + 1] = "|cffffd100" .. (w.wing and tostring(w.wing) or "The raid") .. "|r"
        for _, b in ipairs(w.bosses or {}) do
            local line = "  " .. tostring(b.name or "A lord") .. ": " .. (R.STATE[b.state] or "")
            if b.state ~= "locked" and N(b.tries, 0) > 1 then line = line .. ", " .. Times(b.tries) end
            out[#out + 1] = line
        end
    end
    return table.concat(out, "\n")
end

-- one line for the night: "5 of 9 lords fell, driven back 4 times"
function R.TallyLine(tally)
    if type(tally) ~= "table" then return "" end
    local line = (N(tally.total, 0) > 0)
        and (N(tally.killed, 0) .. " of " .. N(tally.total, 0) .. " lords fell")
        or (N(tally.killed, 0) .. (N(tally.killed, 0) == 1 and " lord fell" or " lords fell"))
    if N(tally.wipes, 0) > 0 then line = line .. ", driven back " .. (N(tally.wipes, 0) == 1 and "once" or (N(tally.wipes, 0) .. " times")) end
    return line
end

-- a spotlight lord's stamp (Tale.STAMP): the last lord of the place, one
-- still standing, one beaten after it drove them back, or a clean fight
function R.Outcome(s)
    if type(s) ~= "table" then return "clean" end
    if s.state == "stands" or s.state == "locked" then return "unfinished" end
    if s.kind == "finalLord" then return "final" end
    if N(s.tries, 0) > 1 then return "comeback" end
    return "clean"
end
R.OUTCOME_TIP = { final = "The last lord of the place.", unfinished = "Still standing when the night ended.",
    comeback = "Beaten after it drove them back.", clean = "Beaten on the first try." }
-- what the stamp says under the mouse (not the line under the name again)
function R.StampTip(s, outcome)
    local tip = R.OUTCOME_TIP[outcome] or ""
    if outcome ~= "clean" and N(s.tries, 0) > 1 then tip = tip .. " " .. N(s.tries, 0) .. " tries in all." end
    if s.state == "first" then tip = tip .. " The first time it fell to you." end
    return tip
end

-- ---------------------------------------------------------
-- The block
-- ---------------------------------------------------------
TL.raidHead = Text(right, "label", 12, "CENTER")
TL.raidHead:SetWidth(W)
TL.raidHead:SetText("|cff" .. TL.RED .. "~ THE NIGHT'S LEDGER ~|r")
TL.raidHead:Hide()

local LORD_W = math.floor((W - 10) / 2)
local rows = {}
local function Row(i)
    local l = rows[i]
    if l then return l end
    l = CreateFrame("Frame", nil, right)
    l:SetSize(i == 1 and W or LORD_W, G.lordH)
    l.ring = Tex(l, "rim-small.png", "OVERLAY")
    l.ring:SetSize(44, 44)
    l.ring:SetPoint("LEFT", 0, 0)
    l.ring:SetVertexColor(0.85, 0.52, 0.30)
    l.mark = Tex(l, "ink-crown.png", "ARTWORK")
    l.mark:SetSize(24, 24)
    l.mark:SetPoint("CENTER", l.ring, "CENTER", 0, 0)
    l.name = Text(l, "title", 15.5)
    l.name:SetPoint("TOPLEFT", 50, -3)
    l.name:SetWordWrap(false)
    l.sub = Text(l, "italic", 14)
    l.sub:SetPoint("TOPLEFT", l.name, "BOTTOMLEFT", 0, -1)
    if l.sub.SetMaxLines then l.sub:SetMaxLines(2) end
    l:EnableMouse(true)
    l:SetScript("OnEnter", function(self) if self.tip then TL.Tip("raidrow:" .. i, self.tip[1], self.tip[2]) end end)
    l:SetScript("OnLeave", function() TL.LeavePerson("raidrow:" .. i) end)
    rows[i] = l
    return l
end

-- the tucked slip: shown until it is put away
local slip = CreateFrame("Frame", nil, right)
slip:SetSize(W, 34)
slip.text = Text(slip, "italic", 14)
slip.text:SetPoint("TOPLEFT", 0, 0)
slip.text:SetWidth(W - 110)
slip.text:SetText("|cff" .. TL.MUTED .. R.ALPHA .. "|r")
slip.away = TL.WordLink(slip, 100, 18, "Put it away", function()
    RetoldDB.raidEarlyNote = true
    slip:Hide()
end)
slip.away:SetPoint("TOPRIGHT", 0, 0)
slip:Hide()
ns.WatchFrame(slip, "raid alpha slip")

-- (1.1.0 wrap-up) a set made stronger or whole away from the halls since
-- the last raid night: one quiet line under the lords
R.AWAY = { full = "Made whole away from the halls: %s.", bonus = "Grown stronger away from the halls: %s." }
R.AWAY_NONAME = { full = "A matched harness, made whole away from the halls.", bonus = "A matched harness, grown stronger away from the halls." }
local awayNote = Text(right, "italic", 14)
awayNote:SetWidth(W)
awayNote:Hide()
R.awayNote = awayNote
function R.AwayText(away)
    if type(away) ~= "table" or not R.AWAY[away.kind] then return nil end
    if away.setName then return string.format(R.AWAY[away.kind], away.setName) end
    return R.AWAY_NONAME[away.kind]
end
function R.LayAway(page, y)
    local text = R.AwayText(page and page.away)
    if not text then awayNote:Hide() return 0 end
    awayNote:ClearAllPoints()
    awayNote:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -y)
    awayNote:SetText("|cff" .. TL.MUTED .. text .. "|r")
    awayNote:Show()
    return 22
end

function R.HideSlip() slip:Hide() end
function R.LaySlip(y)
    if RetoldDB and RetoldDB.raidEarlyNote == true then slip:Hide() return 0 end
    slip:ClearAllPoints()
    slip:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -y)
    slip:Show()
    return 36
end

local function LayRaid(tale, y)
    for _, l in ipairs(rows) do l:Hide() end
    slip:Hide()
    awayNote:Hide()
    local page = tale.raid
    if type(page) ~= "table" then TL.raidHead:Hide() return 0 end
    TL.raidHead:ClearAllPoints()
    TL.raidHead:SetPoint("TOP", right, "TOP", 0, -y)
    TL.raidHead:Show()
    local top = y + 16
    local tally = page.tally or {}
    -- the badge row: the shape of the night, and its tally
    local b = Row(1)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -top)
    b.name:SetWidth(W - 54)
    b.sub:SetWidth(W - 54)
    b.name:SetText(R.ARCH[tally.badge] or "A night in the raid")
    b.sub:SetText("|cff" .. TL.MUTED .. R.TallyLine(tally) .. "|r")
    b.ring:SetAlpha(1)
    b.ring:Show()
    b.mark:SetTexture(TL.ART .. "ink-crown.png")
    b.mark:SetSize(24, 24)
    b.mark:SetAlpha(0.92)
    b.tip = { "The lords of this raid", R.Text(page.ledger) }
    b:Show()
    -- one or two spotlight lords, side by side
    local h = G.lordH
    for i, s in ipairs(tally.stamps or {}) do
        local l = Row(i + 1)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", right, "TOPLEFT", (i - 1) * (LORD_W + 10), -(top + G.lordH))
        l.name:SetWidth(LORD_W - 54)
        l.sub:SetWidth(LORD_W - 54)
        l.name:SetText(tostring(s.name or "A lord"))
        local word = R.STATE[s.state] or ""
        if N(s.tries, 0) > 1 then word = word .. ", " .. Times(s.tries) end
        l.sub:SetText("|cff" .. TL.MUTED .. word .. "|r")
        -- (1.1.0 polish: each lord its outcome stamp, never the crown for all)
        local outcome = R.Outcome(s)
        l.mark:SetTexture(TL.ART .. (ns.tale.STAMP[outcome] or "ink-boss-clean.png"))
        l.mark:SetSize(TL.LORD_STAMP or 40, TL.LORD_STAMP or 40)
        l.mark:SetAlpha(1)
        l.ring:Hide()
        l.tip = { tostring(s.name or "A lord"), R.StampTip(s, outcome) }
        l:Show()
        h = G.lordH * 2
    end
    local used = 16 + h
    used = used + R.LayAway(page, top + h + 6)
    used = used + R.LaySlip(top + used - 16 + 6)
    return used
end
TL.Middle.raid = LayRaid

-- ---------------------------------------------------------
-- The map: only the road up to the door. Inside, it goes dark.
-- ---------------------------------------------------------
TL.MapFilter = TL.MapFilter or {}
TL.darkNote = Text(TL.drawer, "italic", 14, "CENTER")
TL.darkNote:SetPoint("BOTTOM", TL.drawer, "BOTTOM", 0, 30)
TL.darkNote:SetWidth(TL.DRAWER.w - 80)
TL.darkNote:SetText("|cff" .. TL.MUTED .. "Inside, the map goes dark. The lords are kept in the ledger.|r")
TL.darkNote:Hide()

-- a raid whose land or door the map does not know yet (any raid may be
-- recorded, drawn or not): the map stays rolled, and says why
TL.NoMapText = TL.NoMapText or {}
TL.NoMapText.raid = "The map stays rolled: where the door stands is not drawn yet. Inside, the map goes dark."

TL.MapFilter.raid = function(way, Mp)
    if type(way) ~= "table" or type(way.tabs) ~= "table" then return false end
    local keep = {}
    for _, t in ipairs(way.tabs) do if t.kind ~= "floor" then keep[#keep + 1] = t end end
    way.tabs = keep
    if #keep == 0 then return false end
    if Mp then
        if Mp.Tabs then pcall(Mp.Tabs) end
        if Mp.SetTab then pcall(Mp.SetTab, keep[1]) end
    end
    return true
end
