local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- A LEVEL UP IN THE BOOK (1.0). The writer (and the AI) wraps each
-- level-up beat in a level mark, [level: Exact Name 20 = the words]. The
-- book shows the words in a dark ember ink after a small gold star, as a
-- link; under the mouse the link shows this card: the step, where and
-- when, what happened since the step before (the recorded runs between
-- them, from the Road: ns.LevelSummary), what came with it, and a small
-- portrait of how they looked then (the look kept with the step).
-- The book never says "level"; the card's title is worded by ns.Say.
--
--   UI.levelCard.Look(name, level, words)  the mark as the book shows it
--   UI.levelCard.Parse(link)               name, level of a "rpclevel:" link
--   UI.levelCard.Milestone(text)           the step of a paragraph that is
--                                          one tenth-step beat alone, or nil
--   UI.levelCard.Show(owner, name, level, story, anchor)  the card
--   UI.levelCard.Hide()
-- Its look is the book theme's `level` (UI_BookTheme.lua). The map can
-- show the same card for its stars.
-- =========================================================
local LC = {}
UI.levelCard = LC

local BT = UI.BOOK_THEME
local L = BT.level
local C = L.card

-- =========================================================
-- The mark's look: star, ember words, the link the card reads
-- =========================================================
function LC.Star(size)
    return "|T" .. UI.BookArt(L.star) .. ":" .. (size or 0) .. ":" .. (size or 0) .. ":0:-1|t"
end

-- A name with no colour in it, also one whose pipes were already turned
-- into "_" or spaces by an older book's link ("cff69ccf0Elaini ... r")
function LC.Bare(name)
    local s = ns.StripColors and ns.StripColors(tostring(name or "")) or tostring(name or "")
    s = s:gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|[rR]", "")
    s = s:gsub("^[%s_]*[cC][fF][fF]%x%x%x%x%x%x(%a)", "%1"):gsub("[%s_]+[rR]$", "")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

function LC.Look(name, level, words)
    words = tostring(words or "")
    if words == "" then return words end
    level = tonumber(level) or 0
    -- (a colour inside the words ends with |r: the ember goes on after it)
    local inner = words:gsub("|r", "|r|cff" .. L.ember)
    -- (1.0, seen in game: a name the colouring had already wrapped in
    -- its class colour came out on the card as "cff69ccf0Elaini ... r")
    local key = LC.Bare(name):gsub("[|:%s]", "_")
    return "|Hrpclevel:" .. level .. ":" .. key .. "|h" .. LC.Star() .. " |cff" .. L.ember .. inner .. "|r|h"
end

function LC.Parse(link)
    local level, key = tostring(link or ""):match("^rpclevel:(%d+):(.*)$")
    if not level then return nil end
    return LC.Bare((key:gsub("_", " "))), tonumber(level)
end

-- A paragraph that is one tenth step's beat and nothing else: its step,
-- and the words without the star (the emblem stands over it instead)
function LC.Milestone(text)
    if type(text) ~= "string" then return nil end
    local level, rest = text:match("^%s*|Hrpclevel:(%d+):[^|]*|h(.*)$")
    level = tonumber(level)
    if not (level and ns.IsMilestone and ns.IsMilestone(level)) then return nil end
    -- (only one mark, and nothing after it but space)
    if rest:find("|Hrpclevel:", 1, true) then return nil end
    local words, after = rest:match("^(.-)|h(.*)$")
    if not words or not after:match("^%s*$") then return nil end
    words = words:gsub("^|T.-|t%s*", "")
    return level, words
end

-- =========================================================
-- The facts for the card, worded here (the Road keeps plain facts)
-- =========================================================
local function Number(n)
    local W = ns.NarratorWords and ns.NarratorWords()
    if W and W.Number then
        local ok, s = pcall(W.Number, n)
        if ok and type(s) == "string" then return s end
    end
    return tostring(n)
end

local function Cap(s) return (tostring(s or ""):gsub("^%l", string.upper)) end

local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August",
    "September", "October", "November", "December" }
function LC.When(t)
    t = tonumber(t)
    if not (t and date) then return nil end
    local ok, d = pcall(date, "*t", t)
    if not ok or type(d) ~= "table" then return nil end
    local h = d.hour or 12
    local part = (h < 5 and "after midnight") or (h < 12 and "in the morning") or (h < 18 and "in the afternoon")
        or (h < 22 and "in the evening") or "at night"
    return d.day .. " " .. (MONTHS[d.month] or "") .. ", " .. part
end

-- Whose road a mark's name is: as written, your own character, or a
-- kept companion
local function RoadAsk(fn, name, level)
    if not fn then return nil end
    local s = fn(name, level)
    if s then return s end
    local me = ns.Me and ns.Me()
    if me and ns.SameCharacter and ns.SameCharacter(me, name) then
        s = fn(me, level)
        if s then return s end
    end
    local key = ns.CompanionByName and ns.CompanionByName(name)
    return key and fn(key, level) or nil
end
local function RoadSummary(name, level) return RoadAsk(ns.LevelSummary, name, level) end

local function DayOf(t)
    local ok, d = pcall(date, "*t", t)
    if not ok or type(d) ~= "table" then return nil end
    return d.day .. " " .. (MONTHS[d.month] or "")
end

local function List(items, most)
    local shown = {}
    for i, x in ipairs(items) do
        if i > most then break end
        shown[#shown + 1] = x
    end
    local more = #items - #shown
    if more > 0 then return table.concat(shown, ", ") .. " and " .. Number(more) .. (more == 1 and " other" or " others") end
    if #shown <= 1 then return shown[1] end
    return table.concat(shown, ", ", 1, #shown - 1) .. " and " .. shown[#shown]
end

-- (1.1.0, the author: the card under "had come a long way" only said the
-- sentence again) The steps taken while nothing was recording, as the
-- Road kept them (ns.RoadStretch): how far, over which days, where, and
-- with whom. Plain facts of the Road; the book's own words stay as they
-- are. Sets out.heading and out.lines; true when it had something.
local function Stretch(out, name, level)
    local st = RoadAsk(ns.RoadStretch, name, level)
    if not st then return false end
    local L2 = out.lines
    out.heading = st.apart and "While apart" or "Since the last book"
    local span = ns.Say and ns.Say("levels", { from = st.from, to = st.to }, { who = name }) or ""
    if span ~= "" then L2[#L2 + 1] = span end
    local a, b = date and DayOf(st.first), date and DayOf(st.last)
    if a and b then
        if st.days <= 1 or a == b then L2[#L2 + 1] = "On " .. b
        else L2[#L2 + 1] = Cap(Number(st.days)) .. " days, from " .. a .. " to " .. b end
    end
    if #st.places > 0 then L2[#L2 + 1] = "In " .. List(st.places, 4) end
    local people = {}
    for _, p in ipairs(st.with) do people[#people + 1] = ns.ShortName and ns.ShortName(p) or p end
    if #people > 0 then L2[#L2 + 1] = "With " .. List(people, 3) end
    for _, l in ipairs(st.learned or {}) do
        if #out.came < 4 then out.came[#out.came + 1] = "Learned " .. tostring(l.what) end
    end
    return #L2 > 0
end

-- What the card says: { title, sub, since = { heading, lines }, came =
-- { lines }, look }. Plain words, no colours.
function LC.Facts(name, level, story)
    level = tonumber(level) or 0
    name = LC.Bare(name)
    local first = name:match("^(%S+)") or name
    local out = { title = ns.Say and ns.Say("level", level, { who = name }) or ("Level " .. level), lines = {}, came = {} }
    local s = RoadSummary(name, level)
    local e = s and s.entry
    local where
    if e then
        where = (e.sub and e.zone and (e.sub .. ", " .. e.zone)) or e.zone
    elseif type(story) == "table" and ns.GetBookInfo then
        local info = ns.GetBookInfo(story)
        where = ns.BookPlace and ns.BookPlace(info) or info.zone
    end
    local when = e and LC.When(e.t)
    -- (1.0, the author: it read like a raw list) one short line: who, where,
    -- then when: "Isolde, in Auberdine, Darkshore - 3 Dec, in the evening"
    local line = first
    if where and where ~= "" then line = line .. ", in " .. where end
    if when then line = line .. " - " .. when end
    out.sub = line
    if not s then return out end
    out.look = type(e.look) == "table" and e.look or nil
    local since = s.since or {}
    if Stretch(out, name, level) then
        -- (a step off the record: the stretch is its story)
    elseif (since.runs or 0) > 0 then
        out.heading = "Since " .. (s.prev and ns.Say and ns.Say("step", s.prev, { who = name }) or "the step before")
        local L2 = out.lines
        local ev = since.evenings or 0
        if ev > 0 then L2[#L2 + 1] = Cap(Number(ev)) .. (ev == 1 and " evening" or " evenings") .. " on the road" end
        local people = {}
        for i, p in ipairs(since.people or {}) do
            if i > 3 then break end
            people[#people + 1] = ns.ShortName and ns.ShortName(p) or p
        end
        if #people > 0 then
            local more = #(since.people or {}) - #people
            local list = #people == 1 and people[1] or (table.concat(people, ", ", 1, #people - 1) .. " and " .. people[#people])
            if more > 0 then list = table.concat(people, ", ") .. " and " .. Number(more) .. (more == 1 and " other" or " others") end
            L2[#L2 + 1] = "With " .. list
        end
        local er = since.errands or 0
        if er > 0 then L2[#L2 + 1] = Cap(Number(er)) .. (er == 1 and " errand" or " errands") end
        local foes, bosses = since.foes or 0, since.bosses or {}
        if foes > 0 or #bosses > 0 then
            local t = foes > 0 and (Cap(Number(foes)) .. (foes == 1 and " foe" or " foes")) or nil
            if #bosses > 0 then
                local b = (#bosses == 1 and "one boss: " or (Number(#bosses) .. " bosses: ")) .. table.concat(bosses, ", ", 1, math.min(2, #bosses))
                t = t and (t .. ", " .. b) or Cap(b)
            end
            L2[#L2 + 1] = t
        end
        local falls = since.falls or 0
        if falls > 0 then
            L2[#L2 + 1] = falls == 1 and "Fell once" or falls == 2 and "Fell twice" or ("Fell " .. Number(falls) .. " times")
        end
    end
    for _, l in ipairs(s.learned or {}) do
        if #out.came >= 4 then break end
        out.came[#out.came + 1] = "Learned " .. tostring(l.what)
    end
    return out
end

-- =========================================================
-- The card
-- =========================================================
local function Hex(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end

local function Card()
    if LC.frame then return LC.frame end
    local f = CreateFrame("Frame", "RetoldLevelCard", UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "level card")
    f:SetFrameStrata("TOOLTIP")
    f:SetWidth(C.width)
    f:EnableMouse(false)
    f:Hide()
    UI.ApplyStoryTomeLook(f)
    f.star = f:CreateTexture(nil, "ARTWORK")
    f.star:SetTexture(UI.BookArt(L.star))
    f.star:SetSize(C.star, C.star)
    f.star:SetPoint("TOP", 0, -12)
    local function Text(font, size, r, g, b, justify)
        local fs = f:CreateFontString(nil, "OVERLAY")
        UI.BookFont(fs, font, size)
        fs:SetTextColor(r, g, b)
        fs:SetShadowOffset(0, 0)
        fs:SetJustifyH(justify or "LEFT")
        fs:SetWordWrap(true)
        return fs
    end
    local hr, hg, hb = Hex(C.head)
    local ir, ig, ib = Hex(C.ink)
    local mr, mg, mb = Hex(C.muted)
    f.title = Text("title", 20, hr, hg, hb, "CENTER")
    f.sub = Text("italic", 13, mr, mg, mb, "CENTER")
    f.rule = f:CreateTexture(nil, "ARTWORK")
    f.rule:SetTexture(UI.BookArt("flourish"))
    f.rule:SetVertexColor(0.75, 0.55, 0.30)
    f.rule:SetSize(140, 10)
    f.heading = Text("label", 11, mr, mg, mb)
    f.body = Text("body", 14, ir, ig, ib)
    f.body:SetSpacing(C.gap)
    f.came = Text("label", 11, mr, mg, mb)
    f.cameBody = Text("body", 14, ir, ig, ib)
    f.cameBody:SetSpacing(C.gap)
    -- the portrait: a small figure dressed as they were (a client that
    -- can't dress a model shows the race's ink shadow)
    f.frameP = f:CreateTexture(nil, "BORDER")
    f.frameP:SetTexture(UI.SOLID_TEX)
    f.frameP:SetVertexColor(0.72, 0.58, 0.36, 0.35)
    f.frameP:SetSize(C.portrait[1], C.portrait[2])
    f.shadow = f:CreateTexture(nil, "ARTWORK")
    f.shadow:SetAllPoints(f.frameP)
    local ok, m = pcall(CreateFrame, "DressUpModel", nil, f)
    if ok and m then
        m:SetAllPoints(f.frameP)
        m:Hide()
        f.model = m
    end
    LC.frame = f
    return f
end

-- Dresses the portrait; true when the model shows
local function Portrait(f, look)
    local m = f.model
    if m then m:Hide() end
    f.shadow:Hide()
    if not look then return false end
    local mine = ns.SafeNum and UnitRace and ns.SafeNum(select(3, pcall(UnitRace, "player")))
    local sameBody = m and mine and tonumber(look.race) == mine
    if sameBody and m.SetUnit and pcall(m.SetUnit, m, "player") then
        if m.Undress then pcall(m.Undress, m) end
        local dressed = false
        if type(look.slots) == "table" and m.SetItemTransmogInfo and ItemUtil and ItemUtil.CreateItemTransmogInfo then
            for slot, v in pairs(look.slots) do
                if type(v) == "table" and (v.a or 0) > 0 then
                    local okI, info = pcall(ItemUtil.CreateItemTransmogInfo, v.a, v.s or 0, v.i or 0)
                    if okI and info and pcall(m.SetItemTransmogInfo, m, info, slot) then dressed = true end
                end
            end
        end
        if dressed then
            if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 0.35) end
            m:Show()
            return true
        end
    end
    if ns.ShadowTexture and look.race then
        local tex, unknown = ns.ShadowTexture(look.race, look.sex)
        f.shadow:SetTexture(tex)
        if UI.figures and UI.figures.InkFigure then
            f.shadow:SetTexCoord(UI.figures.TEX_L or 0, UI.figures.TEX_R or 1, 0, 1)
            -- (1.4 polish) the raceless figure is cream ink now: it takes its tint
            pcall(UI.figures.InkFigure, f.shadow, unknown and true or false)
        end
        f.shadow:Show()
    end
    return false
end

-- Lays the card out for these facts; returns its height
local function Fill(f, facts)
    local pad = 16
    local W = C.width
    local hasLook = facts.look ~= nil
    local textW = W - 2 * pad - (hasLook and (C.portrait[1] + 10) or 0)
    f.title:SetWidth(W - 2 * pad)
    f.sub:SetWidth(W - 2 * pad)
    f.title:SetText(facts.title or "")
    f.sub:SetText(facts.sub or "")
    f.title:ClearAllPoints()
    f.title:SetPoint("TOP", f.star, "BOTTOM", 0, -2)
    f.sub:ClearAllPoints()
    f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -2)
    f.rule:ClearAllPoints()
    f.rule:SetPoint("TOP", f.sub, "BOTTOM", 0, -4)
    local y = 12 + C.star + 2 + (f.title:GetStringHeight() or 20) + 2 + (f.sub:GetStringHeight() or 14) + 4 + 10 + 8
    local top = y
    local function Block(head, body, text, lines)
        if #lines == 0 then head:Hide() body:Hide() return end
        head:SetWidth(textW)
        body:SetWidth(textW)
        head:SetText(string.upper(text))
        body:SetText(table.concat(lines, "\n"))
        head:ClearAllPoints()
        head:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
        y = y + (head:GetStringHeight() or 12) + 4
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
        y = y + (body:GetStringHeight() or 14) + 8
        head:Show()
        body:Show()
    end
    Block(f.heading, f.body, facts.heading or "", facts.heading and facts.lines or {})
    Block(f.came, f.cameBody, "Came with it", facts.came or {})
    f.frameP:ClearAllPoints()
    f.frameP:SetPoint("TOPRIGHT", f, "TOPRIGHT", -pad, -top)
    f.frameP:SetShown(hasLook)
    if hasLook then
        Portrait(f, facts.look)
        y = math.max(y, top + C.portrait[2] + 10)
    else
        Portrait(f, nil)
    end
    local h = math.floor(y + 6)
    f:SetHeight(h)
    return h
end

-- Shows the card for `name`'s step `level`. anchor: { point, frame,
-- relPoint, x, y }, else beside `owner`.
function LC.Show(owner, name, level, story, anchor)
    local f = Card()
    local ok, facts = pcall(LC.Facts, name, level, story)
    if not ok or type(facts) ~= "table" then
        ns.Debug("error", "level card: " .. tostring(facts))
        return
    end
    Fill(f, facts)
    f:ClearAllPoints()
    if anchor then
        f:SetPoint(anchor[1], anchor[2], anchor[3], anchor[4] or 0, anchor[5] or 0)
    else
        f:SetPoint("BOTTOMLEFT", owner or UIParent, "TOPRIGHT", 4, 4)
    end
    f:Show()
    if not LC.told then
        LC.told = true
        ns.Debug("ui", string.format("level card: %s, %s, %d lines%s", tostring(facts.title), tostring(facts.sub),
            #facts.lines + #facts.came, facts.look and ", portrait" or ""))
    end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("level card", tostring(facts.title)) end
    return f
end

function LC.Hide()
    if LC.frame then LC.frame:Hide() end
end
