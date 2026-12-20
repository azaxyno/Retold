local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- The letters window (1.0, the author 4 Dec): the letters from your travels in
-- their own small window over the study. On the left one letter, read
-- like a real one: their portrait, who they are, why they wrote (the
-- strongest thing you shared), a strip of plain facts, a few true
-- moments, a line they really said and the books they are in; under it
-- the one red button, Keep in Company (was Accept), with four small
-- ink-stamp tags beside it (Friend, Guild, Rival, Kin); "Dismiss" (was
-- "Not this one": put aside for now) and "Next letter >" sit at the right.
-- On the right everyone waiting, each with their portrait and
-- one line, so they can be skimmed without opening each letter; a quiet
-- "Keep all N" link under them. Escape or the x closes it and decides nothing.
-- Who and in what order: Features/People/NearFriends.lua and Bonds.lua.
-- Every line is worded here from plain facts (a later in-character
-- telling only changes these words). The group finder's "tank" and
-- "healer" are never written: "held the front", "kept the party
-- standing".
--   UI.letterWindow.Open(key)   opens it (on key's letter, or the first)
-- =========================================================
local LW = { at = 1, offset = 0, rows = {}, moments = {} }
UI.letterWindow = LW

local ART = "Interface\\AddOns\\Retold\\Media\\Paper\\"
local FONTS = "Interface\\AddOns\\Retold\\Media\\Fonts\\"
local NAME_FONT = FONTS .. "Cinzel-Bold.ttf"
local BODY_FONT = FONTS .. "CrimsonPro-Medium.ttf"
local ITALIC_FONT = FONTS .. "CrimsonPro-MediumItalic.ttf"
-- (1.4 Build 4, the font wall: the engraved face is for brass plates only;
-- the letter's small line is Crimson Pro)
local SMALL_FONT = FONTS .. "CrimsonPro-SemiBold.ttf"
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local DISC = "Interface\\AddOns\\Retold\\Media\\Book\\mask-round.png"
local WAX = { 0.56, 0.12, 0.10 }
local GOLD = { 0.80, 0.64, 0.30 }
local CREAM = { 0.95, 0.90, 0.80 }
local SOFT = { 0.79, 0.72, 0.60 }
local ROW_H, ROWS = 48, 7
LW.ROW_H, LW.ROWS = ROW_H, ROWS

local function Hex(c) return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local function SetFont(fs, file, size)
    if not pcall(fs.SetFont, fs, file, size, "") then pcall(fs.SetFont, fs, "Fonts\\FRIZQT__.TTF", size, "") end
end

-- =========================================================
-- The words (facts in, a reader's lines out)
-- =========================================================
local function W() return ns.NarratorWords and ns.NarratorWords() or nil end
local function Num(n)
    local w = W()
    return w and w.Number(n) or tostring(n)
end
local function Cap(s) return s and (s:sub(1, 1):upper() .. s:sub(2)) or s end
local function Obj(f)
    if f.sex == 2 then return "him" elseif f.sex == 3 then return "her" end
    return "them"
end
local function Pron(f)
    if f.sex == 2 then return "He" elseif f.sex == 3 then return "She" end
    return "They"
end
local function PART(role) return UI.companions and UI.companions.near and UI.companions.near.Part(role) or nil end
local function WORLD_PART(role)
    local N = UI.companions and UI.companions.near
    return N and N.WorldPart and N.WorldPart(role) or nil
end
local function Plural(n, one, many) return (n == 1) and one or many end

local function JoinAnd(list)
    if #list == 0 then return "" end
    if #list == 1 then return list[1] end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

local function Day(t)
    t = tonumber(t)
    if not t or t <= 0 or not date then return nil end
    return tostring(tonumber(date("%d", t))) .. " " .. date("%B", t)
end

local function ClassWord(cf)
    if type(cf) ~= "string" or cf == "" then return nil end
    local w = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cf]) or cf:sub(1, 1) .. cf:sub(2):lower()
    return w:lower()
end

-- "Windshaper Skyborne druid"
function LW.WhoText(f)
    local bits = {}
    if (f.race or "") ~= "" then bits[#bits + 1] = f.race end
    local cw = ClassWord(f.classFile)
    if cw then bits[#bits + 1] = cw end
    return Cap(table.concat(bits, " "))
end

-- The dungeon you went through most with them (the latest on a tie)
local function MainDungeon(b)
    local best, most
    for _, d in ipairs(b and b.dungeons or {}) do
        local n = b.visits[d.name] or 1
        if not most or n >= most then best, most = d.name, n end
    end
    return best
end

-- 1.0: a dungeon inside a sentence: "the Hall of Thanes", "the Ruins of
-- Lordaeron" (a name made of "X of Y" takes "the"; others stay as they are)
local function The(name)
    name = tostring(name or "")
    if name:find("^The ") then return (name:gsub("^The ", "the ")) end
    if name:find("^%u[%a']+ of %u") then return "the " .. name end
    return name
end

-- An open-world place by its zone ("Dun Morogh", not its corner)
local function Zone(s) return s and (s:match("^(.-)%s+%-%s+") or s) or nil end

-- Times as words: "twice", "three times"
local function Times(n)
    if n == 2 then return " twice" elseif n > 2 then return " " .. Num(n) .. " times" end
    return ""
end

LW.The, LW.Num, LW.Cap, LW.Pron, LW.Obj = The, Num, Cap, Pron, Obj

-- What a letter says: { why, short, facts = { { n, word } }, moments,
-- quote, quoteFrom, books, foot }. Every line is worded here from the
-- plain facts the books and runs keep (Bonds.lua); a "deed" is a
-- sentence one of your books already tells about them.
function LW.Words(f)
    local b = f.bond
    local out = { facts = {}, moments = {} }
    local pron = Pron(f)
    local main = MainDungeon(b)
    local place = b and b.places and b.places[#b.places] and b.places[#b.places].name
    -- (in the open world only a tank's or a healer's part is told)
    local part
    if b and not main then part = WORLD_PART(f.role) else part = PART(f.role) end
    local lead = part and (pron .. " " .. part)
    local used = {}
    if b and (b.books or 0) >= 2 and not main and place and not part then
        out.why = pron .. " is in " .. Num(b.books) .. " of your books, out in " .. place .. "."
        out.short = Cap(Num(b.books)) .. " books in " .. place
    elseif b and (b.books or 0) >= 2 then
        out.why = lead and (lead .. " through " .. Num(b.books) .. " of your books.")
            or (Cap(Num(b.books)) .. " of your books, together.")
        out.short = part and (Cap(part) .. " in " .. Num(b.books) .. " books") or (Cap(Num(b.books)) .. " books together")
    elseif b and (b.runs or 0) > 0 and main then
        used[main] = true
        if b.clean[main] and (b.visits[main] or 1) == 1 then
            out.why = "All of " .. The(main) .. " with you, and nobody fell."
            out.short = Cap(The(main)) .. ", nobody fell"
        elseif lead then
            out.why = lead .. " through " .. ((b.visits[main] or 1) > 1 and "" or "all of ") .. The(main) .. Times(b.visits[main] or 1) .. "."
            out.short = Cap(part) .. " in " .. The(main)
        else
            out.why = pron .. " went through " .. The(main) .. Times(b.visits[main] or 1) .. " with you."
            out.short = Cap(The(main)) .. " together"
        end
    elseif b and place then
        if (b.errands or 0) > 0 then
            out.why = pron .. " ran errands with you in " .. place .. "."
            out.short = "Errands together in " .. place
            used.errands = true
        else
            out.why = pron .. " travelled " .. place .. " with you."
            out.short = "On the road in " .. place
        end
    elseif b and (b.books or 0) == 1 and b.titles[1] then
        out.why = pron .. " is in your book " .. b.titles[1].t .. "."
        out.short = "In " .. b.titles[1].t
    end
    -- 1.4: someone the solo road brought (a reason line; the words are UI.deskLetters.RoadReason, UI_StudyRegister.lua)
    local roadText, roadShort
    if f.road and UI.deskLetters and UI.deskLetters.RoadReason then roadText, roadShort = UI.deskLetters.RoadReason(f.road.reasons) end
    if roadText then
        if not out.why then out.why, out.short = roadText, roadShort
        else out.moments[#out.moments + 1] = roadText end
    end
    -- the strip of plain facts
    if b then
        if (b.books or 0) > 0 then out.facts[#out.facts + 1] = { b.books, Plural(b.books, "book together", "books together") } end
        if #b.dungeons > 0 then out.facts[#out.facts + 1] = { #b.dungeons, Plural(#b.dungeons, "dungeon", "dungeons") } end
        if (b.bosses or 0) > 0 then out.facts[#out.facts + 1] = { b.bosses, Plural(b.bosses, "boss fell", "bosses fell") } end
        if (b.errands or 0) > 0 then out.facts[#out.facts + 1] = { b.errands, Plural(b.errands, "errand", "errands") } end
        if (b.evenings or 0) > 1 then out.facts[#out.facts + 1] = { b.evenings, "evenings" } end
        while #out.facts > 4 do table.remove(out.facts) end
        -- the moments, best first
        local deeds = b.deeds or {}
        if #b.dungeons >= 2 then
            local names = {}
            for i, d in ipairs(b.dungeons) do
                if i > 5 then break end
                names[#names + 1] = The(d.name) .. Times(b.visits[d.name] or 1)
            end
            local more = #b.dungeons - #names
            if more > 0 then names[#names + 1] = Num(more) .. " more" end
            out.moments[#out.moments + 1] = lead and (lead .. " through " .. JoinAnd(names) .. ".")
                or ("You went through " .. JoinAnd(names) .. " together.")
        end
        if deeds[1] then out.moments[#out.moments + 1] = deeds[1].text end
        -- 1.0 (the author, 4 Dec): what happened between you, before any
        -- count; a boss by name means nothing to most, so none is named
        -- here (a book's sentence above may), and an item only when it
        -- mattered (rare or better)
        local obj = Obj(f)
        local function Each(map, fn)
            for place in pairs(map or {}) do out.moments[#out.moments + 1] = fn(The(place), map[place]) return end
        end
        Each(b.raisedYou, function(p) return pron .. " brought you back when you fell in " .. p .. "." end)
        Each(b.savedYou, function(p) return pron .. " pulled you back from the brink in " .. p .. "." end)
        Each(b.youSaved, function(p) return "You pulled " .. obj .. " back from the brink in " .. p .. "." end)
        Each(b.wipedCleared, function(p, n) return Cap(p) .. " beat you " .. (n == 2 and "twice" or (Num(n) .. " times")) .. ", and you went back in together until it was done." end)
        Each(b.longRun, function(p) return "You spent a long night in " .. p .. " together." end)
        Each(b.talked, function(p) return pron .. " had plenty to say in " .. p .. "." end)
        if b.item and (tonumber(b.item.quality) or 0) >= 3 then
            out.moments[#out.moments + 1] = pron .. " came home" .. (b.item.where and (" from " .. Zone(b.item.where)) or "")
                .. " with " .. b.item.name .. "."
        end
        local said = false
        for _, d in ipairs(b.dungeons) do
            if not said and b.fell[d.name] and not used[d.name] then
                out.moments[#out.moments + 1] = Cap(The(d.name)) .. " cost you a fall, and you finished it together."
                said = true
            end
        end
        for _, d in ipairs(b.dungeons) do
            if not said and b.clean[d.name] and not used[d.name] then
                out.moments[#out.moments + 1] = "Nobody fell in " .. The(d.name) .. "."
                said = true
            end
        end
        if (b.errands or 0) > 0 and not used.errands then
            out.moments[#out.moments + 1] = "You ran errands together in " .. (place or "the open world") .. "."
        end
        if b.places and #b.places >= 2 then
            local names = {}
            for i, p in ipairs(b.places) do if i <= 4 then names[#names + 1] = p.name end end
            out.moments[#out.moments + 1] = "The road took you through " .. JoinAnd(names) .. " together."
        end
        for i = 2, #deeds do out.moments[#out.moments + 1] = deeds[i].text end
        if b.quote then
            out.quote = b.quote.text
            local day = Day(b.quote.at)
            local where = Zone(b.quote.where)
            out.quoteFrom = (where or "") .. ((where and day) and ", " or "") .. (day or "")
        end
        if b.titles[1] then
            local t = {}
            for i = 1, math.min(2, #b.titles) do t[i] = b.titles[i].t end
            local more = #b.titles - #t
            out.books = "In your books: " .. table.concat(t, ", ") .. (more > 0 and (" and " .. Num(more) .. " more") or "")
        end
        local first, last = Day(b.first), Day(b.last)
        if first then
            out.foot = (first ~= last and last) and ("Together since " .. first .. ", last on " .. last .. ".")
                or ("Together on " .. first .. ".")
        end
    end
    -- what the met record knows (talks, gifts, a duel, a trade)
    local function Often(n) return (n or 0) > 1 and " more than once" or "" end
    local extra = {}
    if (f.talks or 0) > 0 then extra[#extra + 1] = "You talked a long while" .. Often(f.talks) .. "." end
    if (f.gifts or 0) > 0 then extra[#extra + 1] = "A gift changed hands" .. Often(f.gifts) .. "." end
    if (f.duels or 0) > 0 then extra[#extra + 1] = "You crossed blades in a duel" .. Often(f.duels) .. "." end
    if (f.trades or 0) > 0 then extra[#extra + 1] = "You traded" .. Often(f.trades) .. "." end
    if (f.crafts or 0) > 0 then extra[#extra + 1] = "You crafted for each other" .. Often(f.crafts) .. "." end
    -- someone only the met record knows: its own true lines
    if not out.why then
        local m = f.moments and f.moments[1]
        if m and m.where and m.kind == "dungeon" then
            out.why = part and (pron .. " " .. part .. " in " .. The(m.where) .. ".") or ("You ran " .. The(m.where) .. " together.")
            out.short = part and (Cap(part) .. " in " .. The(m.where)) or (Cap(The(m.where)) .. " together")
        elseif extra[1] then
            out.why = table.remove(extra, 1)
            out.short = out.why:gsub("%.$", "")
        else
            local where = (f.lastZone or "") ~= "" and Zone(f.lastZone) or nil
            out.why = "You travelled together" .. (where and (" in " .. where) or "") .. "."
            out.short = where and ("Travelled with you in " .. where) or "Travelled with you"
        end
    end
    for i, x in ipairs(extra) do table.insert(out.moments, math.min(#out.moments + 1, 2 + i), x) end
    while #out.moments > LW.MOST_MOMENTS do table.remove(out.moments) end
    if not out.foot and (f.firstZone or "") ~= "" then
        local first = ns.AgoText and ns.AgoText(f.firstAt)
        out.foot = "First met in " .. Zone(f.firstZone) .. (first and (", " .. first) or "") .. "."
    end
    out.short = out.short or out.why
    -- 1.1.0 (companions overhaul): a quiet note when another of your
    -- characters keeps them (COMPANION_COPY_1.10.md, section 5)
    if type(f.knownTo) == "table" and f.knownTo[1] then
        out.known = "Known to " .. f.knownTo[1] .. (f.knownTo[2] and (" and " .. f.knownTo[2]) or "") .. "."
    end
    -- 1.0 (the author 4 Dec): the story of you two, when your runs tell one
    -- (UI_LetterStory.lua): it takes the place of the facts and the list
    local story = b and LW.Story and LW.Story(f)
    if story then
        out.why, out.short = story.text, story.short
        out.facts, out.moments, out.books = {}, {}, nil
    end
    return out
end
LW.MOST_MOMENTS = 5

-- =========================================================
-- The window
-- =========================================================
local base = UI.frame:GetFrameLevel() or 40
local win = CreateFrame("Frame", "RetoldLetters", UI.frame, UI.BACKDROP)
win:SetFrameLevel(base + 130)
win:SetSize(760, 600)
win:SetPoint("CENTER", UI.frame, "CENTER", 0, 10)
win:EnableMouse(true)
win:Hide()
UI.ApplyDarkGlass(win, 0.24, 0.15, 0.08, 0.98, 0.55, 0.38, 0.19, 1)
ns.WatchFrame(win, "letters window")
LW.frame = win
-- (Escape closes it, and only it)
if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "RetoldLetters") end

win.close = UI.CloseButton(win)
win.close:SetFrameLevel(win:GetFrameLevel() + 20)
win.close:SetPoint("TOPRIGHT", -6, -6)
win.close:SetScript("OnClick", function() win:Hide() end)

-- ---------------------------------------------------------
-- The letter
-- ---------------------------------------------------------
LW.PAPER_W = 470
local paper = CreateFrame("Frame", nil, win, UI.BACKDROP)
paper:SetPoint("TOPLEFT", 16, -18)
paper:SetPoint("BOTTOMLEFT", 16, 16)
paper:SetWidth(LW.PAPER_W)
UI.Sheet(paper)
LW.paper = paper
local INK = UI.ROOM_THEME.sheet.ink
local MUTED = UI.ROOM_THEME.sheet.muted

local seal = paper:CreateTexture(nil, "OVERLAY")
seal:SetTexture(UI.ROOM_THEME.seal)
seal:SetSize(42, 42)
seal:SetPoint("TOPRIGHT", -20, 14)

-- their portrait: the ink drawing of their race, in a ring of their class
local ring = paper:CreateTexture(nil, "ARTWORK", nil, 1)
ring:SetTexture(CIRCLE)
ring:SetSize(66, 66)
ring:SetPoint("TOPLEFT", 20, -20)
local disc = paper:CreateTexture(nil, "ARTWORK", nil, 2)
disc:SetTexture(CIRCLE)
disc:SetVertexColor(0.91, 0.86, 0.74)
disc:SetSize(60, 60)
disc:SetPoint("CENTER", ring, "CENTER")
local face = paper:CreateTexture(nil, "ARTWORK", nil, 3)
face:SetSize(60, 60)
face:SetPoint("CENTER", ring, "CENTER")
if paper.CreateMaskTexture and face.AddMaskTexture then
    local ok, m = pcall(paper.CreateMaskTexture, paper)
    if ok and m and pcall(m.SetTexture, m, DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then
        m:SetAllPoints(face)
        pcall(face.AddMaskTexture, face, m)
    end
end
LW.ring, LW.face = ring, face

-- Draws someone's portrait into a texture: the head and shoulders of
-- their race's ink figure (UI_Figures.lua), or the blurred one
function LW.Portrait(tex, rim, f)
    local F = UI.figures
    local file, unknown = ns.ShadowTexture(f.raceId, f.sex)
    tex:SetTexture(file)
    local name = tostring(file):match("([%w_]+)%.png$") or "unknown"
    local top = (F and F.SHADOW_TOP and F.SHADOW_TOP[name]) or 0.15
    local feet = (F and F.SHADOW_FEET) or 0.955
    local s = math.min(1, (feet - top) * 0.36 + 10 / 256)
    local y0 = math.max(0, top - 6 / 256)
    tex:SetTexCoord(0.5 - s / 2, 0.5 + s / 2, y0, math.min(1, y0 + s))
    -- (Round B2: soft only while the letter lies on the Companions book)
    if F and F.InkFigure then F.InkFigure(tex, unknown, LW.accept and LW.accept.paperOn and true or nil) end
    local rgb = F and F.ClassRGB and F.ClassRGB(f) or { 0.6, 0.5, 0.4 }
    rim:SetVertexColor(rgb[1] * 0.85, rgb[2] * 0.85, rgb[3] * 0.85, 1)
end

local function Text(parent, file, size, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    SetFont(fs, file, size)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetShadowOffset(0, 0)
    fs:SetTextColor(INK[1], INK[2], INK[3])
    return fs
end

LW.name = Text(paper, NAME_FONT, 19)
LW.name:SetPoint("TOPLEFT", ring, "TOPRIGHT", 12, -10)
LW.name:SetPoint("RIGHT", paper, "RIGHT", -64, 0)
LW.name:SetWordWrap(false)
LW.who = Text(paper, BODY_FONT, 13)
LW.who:SetPoint("TOPLEFT", LW.name, "BOTTOMLEFT", 0, -4)
LW.who:SetPoint("RIGHT", paper, "RIGHT", -20, 0)

LW.why = Text(paper, BODY_FONT, 17)
LW.why:SetPoint("TOPLEFT", ring, "BOTTOMLEFT", 0, -10)
LW.why:SetPoint("RIGHT", paper, "RIGHT", -22, 0)

local function Rule(parent, a)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(UI.SOLID_TEX)
    t:SetVertexColor(0.36, 0.23, 0.10, a or 0.30)
    t:SetHeight(1)
    return t
end
LW.ruleA, LW.ruleB = Rule(paper), Rule(paper)
LW.facts = Text(paper, SMALL_FONT, 13)
LW.facts:SetWordWrap(false)

-- a moment: a small wax dot and its line
local function Moment(i)
    local m = LW.moments[i]
    if m then return m end
    m = { dot = paper:CreateTexture(nil, "ARTWORK"), text = Text(paper, BODY_FONT, 14) }
    m.dot:SetTexture(CIRCLE)
    m.dot:SetVertexColor(WAX[1], WAX[2], WAX[3], 0.95)
    m.dot:SetSize(6, 6)
    m.text:SetPoint("RIGHT", paper, "RIGHT", -22, 0)
    m.dot:SetPoint("TOPRIGHT", m.text, "TOPLEFT", -6, -6)
    LW.moments[i] = m
    return m
end

LW.quoteBar = paper:CreateTexture(nil, "ARTWORK")
LW.quoteBar:SetTexture(UI.SOLID_TEX)
LW.quoteBar:SetVertexColor(WAX[1], WAX[2], WAX[3], 0.55)
LW.quoteBar:SetWidth(2)
LW.quote = Text(paper, ITALIC_FONT, 16)
LW.quote:SetPoint("RIGHT", paper, "RIGHT", -22, 0)
LW.quoteFrom = Text(paper, BODY_FONT, 12)

LW.books = Text(paper, BODY_FONT, 12)
LW.books:SetPoint("BOTTOMLEFT", 22, 58)
LW.books:SetWidth(LW.PAPER_W - 44)
if LW.books.SetMaxLines then pcall(LW.books.SetMaxLines, LW.books, 3) end

-- the one red button
local function WaxButton(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local cap = 0.125
    local l, m, r = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BACKGROUND")
    local capW = math.floor(h * 0.5)
    for _, t in ipairs({ l, m, r }) do t:SetTexture(ART .. "wax-button.png") end
    l:SetTexCoord(0, cap, 0, 1) l:SetPoint("TOPLEFT") l:SetPoint("BOTTOMLEFT") l:SetWidth(capW)
    r:SetTexCoord(1 - cap, 1, 0, 1) r:SetPoint("TOPRIGHT") r:SetPoint("BOTTOMRIGHT") r:SetWidth(capW)
    m:SetTexCoord(cap, 1 - cap, 0, 1) m:SetPoint("TOPLEFT", l, "TOPRIGHT") m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
    b.parts = { l, m, r }
    b.label = b:CreateFontString(nil, "OVERLAY")
    SetFont(b.label, NAME_FONT, 14)
    b.label:SetTextColor(0.98, 0.92, 0.80)
    b.label:SetShadowColor(0.25, 0.04, 0.02, 0.9)
    b.label:SetShadowOffset(0, -1)
    b.label:SetPoint("CENTER", 0, 1)
    function b:SetText(s) self.label:SetText(s or "") end
    function b:GetText() return self.label:GetText() end
    b:SetScript("OnEnter", function(self)
        for _, t in ipairs(self.parts) do t:SetVertexColor(1.12, 1.08, 1.05) end
        if self.paperOn then self.paper.fill:SetVertexColor(0.86, 0.78, 0.62, 1) end
        if self.tipTitle and UI.Tooltip then UI.Tooltip(self, self.tipTitle) end
    end)
    b:SetScript("OnLeave", function(self)
        for _, t in ipairs(self.parts) do t:SetVertexColor(1, 1, 1) end
        if self.paperOn then self.paper.fill:SetVertexColor(0.95, 0.90, 0.80, 0.96) end
        if UI.HideTooltip then UI.HideTooltip() end
    end)
    b:SetScript("OnMouseDown", function(self) self.label:SetPoint("CENTER", 0, -1) end)
    b:SetScript("OnMouseUp", function(self) self.label:SetPoint("CENTER", 0, 1) end)
    return b
end
LW.WaxButton = WaxButton

-- (1.4 Build 4) The same button in parchment and ink, for the Companions
-- place on the open book: cream paper, a sepia 1-pixel edge, dark ink, and
-- darker under the pointer. on = false gives the red wax back (the old
-- letters window keeps it). Works on any button made by WaxButton.
-- (Round B2, noticed 863) fill #e8d5b2, edge #6e5438, ink #2a1d15; darker
-- under the pointer (#d4bc93) and darker still while pressed (#c2a679)
LW.PAPER_INK = { fill = { 0.910, 0.835, 0.698 }, hover = { 0.831, 0.737, 0.576 }, down = { 0.761, 0.651, 0.475 },
    edge = { 0.431, 0.329, 0.220 }, ink = { 0.165, 0.114, 0.082 } }
local function PaperFill(b, state)
    if not (b.paper and b.paperOn) then return end
    local c = LW.PAPER_INK[state] or LW.PAPER_INK.fill
    b.paper.fill:SetVertexColor(c[1], c[2], c[3], 1)
    b.paper.state = state
end
LW.PaperFill = PaperFill
function LW.PaperLook(b, on)
    if not b then return end
    local PI = LW.PAPER_INK
    if on and not b.paper then
        local p = { edge = {} }
        p.fill = b:CreateTexture(nil, "BACKGROUND", nil, 2)
        p.fill:SetAllPoints()
        p.fill:SetTexture(UI.SOLID_TEX)
        for k = 1, 4 do
            local t = b:CreateTexture(nil, "BORDER")
            t:SetTexture(UI.SOLID_TEX)
            t:SetVertexColor(PI.edge[1], PI.edge[2], PI.edge[3], 1)
            p.edge[k] = t
        end
        p.edge[1]:SetPoint("TOPLEFT") p.edge[1]:SetPoint("TOPRIGHT") p.edge[1]:SetHeight(1)
        p.edge[2]:SetPoint("BOTTOMLEFT") p.edge[2]:SetPoint("BOTTOMRIGHT") p.edge[2]:SetHeight(1)
        p.edge[3]:SetPoint("TOPLEFT") p.edge[3]:SetPoint("BOTTOMLEFT") p.edge[3]:SetWidth(1)
        p.edge[4]:SetPoint("TOPRIGHT") p.edge[4]:SetPoint("BOTTOMRIGHT") p.edge[4]:SetWidth(1)
        b.paper = p
        b:HookScript("OnEnter", function(self) PaperFill(self, "hover") end)
        b:HookScript("OnLeave", function(self) PaperFill(self, "fill") end)
        b:HookScript("OnMouseDown", function(self) PaperFill(self, "down") end)
        b:HookScript("OnMouseUp", function(self) PaperFill(self, self:IsMouseOver() and "hover" or "fill") end)
    end
    b.paperOn = on and true or nil
    for _, t in ipairs(b.parts or {}) do t:SetShown(not on) end
    if b.paper then
        b.paper.fill:SetVertexColor(PI.fill[1], PI.fill[2], PI.fill[3], 1)
        b.paper.fill:SetShown(on and true or false)
        for _, t in ipairs(b.paper.edge) do t:SetShown(on and true or false) end
    end
    if on then
        b.label:SetTextColor(PI.ink[1], PI.ink[2], PI.ink[3])
        b.label:SetShadowOffset(0, 0)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("new faces look", "button fill e8d5b2, edge 6e5438, ink 2a1d15, hover d4bc93, pressed c2a679") end
    else
        b.label:SetTextColor(0.98, 0.92, 0.80)
        b.label:SetShadowColor(0.25, 0.04, 0.02, 0.9)
        b.label:SetShadowOffset(0, -1)
    end
end

local A = UI.adventures
LW.accept = WaxButton(paper, 140, 32)
LW.accept:SetText("Keep in Company")
LW.accept:SetPoint("BOTTOMLEFT", 20, 16)
LW.accept.tipTitle = "|cffffd100Keep in Company|r"
LW.accept.tipText = "They become a companion and their portrait hangs on your wall, with what you went through together."
LW.accept:SetScript("OnClick", function() LW.Accept() end)
-- 1.1.0: four small muted ink-stamp tags beside Keep in Company (Friend,
-- Guild, Rival, Kin; Guild starts on for a guildmate). It stays one click and
-- keeps whatever is stamped: no second window.
LW.tagBtns = {}
LW.stamped, LW.touched = {}, {}
local TAG_W, TAG_GAP = 44, 4
-- (1.4 polish, noticed 894 and 863) stamped = a dark inked fill (#5e4328)
-- with cream words (#f2e6cf) and the dark edge; not stamped = light
-- parchment (#f3e8d2) with muted sepia words (#6b5236) and a 1-pixel
-- #9e8462 edge, so on and off read at a glance. The tags are kept out of
-- the paper window's ink sweep (rpcNoInk), which darkened every colour
-- set on their words.
LW.TAG_INK = { on = { fill = { 0.369, 0.263, 0.157, 1 }, ink = { 0.949, 0.902, 0.812 }, edge = { 0.243, 0.169, 0.098, 1 } },
    off = { fill = { 0.953, 0.910, 0.824, 1 }, ink = { 0.420, 0.322, 0.212 }, edge = { 0.620, 0.518, 0.384, 1 } } }
function LW.TagLook(b)
    local on = LW.stamped[LW.tagKey or ""] and LW.stamped[LW.tagKey][b.tag.key]
    local look = LW.TAG_INK[on and "on" or "off"]
    local E = look.edge
    if b.SetBackdrop then
        b:SetBackdrop({ bgFile = UI.SOLID_TEX, edgeFile = UI.SOLID_TEX, tile = false, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
        b:SetBackdropColor(look.fill[1], look.fill[2], look.fill[3], look.fill[4])
        b:SetBackdropBorderColor(E[1], E[2], E[3], E[4])
    end
    b.label:SetTextColor(look.ink[1], look.ink[2], look.ink[3])
    b.look = on and "stamped" or "plain"
    if ns.SelfCheckSeen then
        local r, g, bl = b.label:GetTextColor()
        ns.SelfCheckSeen("new faces look", string.format("%s: fill %s, words drawn %02x%02x%02x", on and "stamp on" or "stamp off",
            on and "5e4328" or "f3e8d2", math.floor((r or 0) * 255 + 0.5), math.floor((g or 0) * 255 + 0.5), math.floor((bl or 0) * 255 + 0.5)))
    end
end
for i, t in ipairs(ns.COMPANION_TAGS) do
    local b = CreateFrame("Button", nil, paper, UI.BACKDROP)
    b.rpcNoInk = true
    b:SetSize(TAG_W, 20)
    b:SetPoint("LEFT", LW.accept, "RIGHT", 12 + (i - 1) * (TAG_W + TAG_GAP), 0)
    b.label = b:CreateFontString(nil, "OVERLAY")
    SetFont(b.label, BODY_FONT, 12)
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(t.label)
    b.tag = t
    b:SetScript("OnClick", function(self)
        local key = LW.tagKey
        if not key then return end
        LW.stamped[key] = LW.stamped[key] or {}
        LW.stamped[key][t.key] = not LW.stamped[key][t.key] or nil
        LW.touched[key] = true
        for _, x in ipairs(LW.tagBtns) do LW.TagLook(x) end
    end)
    b:SetScript("OnEnter", function(self)
        if UI.Tooltip then UI.Tooltip(self, "|cffffd100" .. t.label .. "|r") end
    end)
    b:SetScript("OnLeave", function() if UI.HideTooltip then UI.HideTooltip() end end)
    LW.tagBtns[i] = b
end

-- The stamps for a letter: Guild already on for a guildmate
function LW.ShowTags(key)
    LW.tagKey = key
    if key and not LW.stamped[key] then
        LW.stamped[key] = {}
        if ns.LetterGuildmate and ns.LetterGuildmate(key) then LW.stamped[key].guild = true end
    end
    for _, x in ipairs(LW.tagBtns) do LW.TagLook(x) end
end

-- the tags to hand to Keep in Company: nil when never touched and nothing stamped
function LW.TagList(key)
    local on, out = LW.stamped[key], {}
    for _, t in ipairs(ns.COMPANION_TAGS) do if on and on[t.key] then out[#out + 1] = t.key end end
    if #out == 0 and not LW.touched[key] then return nil end
    return out
end

LW.nextBtn = A.Link(paper, "Next letter >", function() LW.Step(1) end)
LW.nextBtn:SetPoint("BOTTOMRIGHT", -20, 40)
LW.pass = A.Link(paper, "Dismiss", function(self, button)
    if button == "RightButton" then LW.PassMenu(self) else LW.Pass() end
end)
LW.pass:RegisterForClicks("LeftButtonUp", "RightButtonUp")
LW.pass:SetPoint("BOTTOMRIGHT", -20, 18)
LW.pass.tipTitle = "|cffffd100Dismiss|r"
LW.pass.tipText = "Put aside for now. Right-click to never suggest again."

-- ---------------------------------------------------------
-- Everyone waiting
-- ---------------------------------------------------------
local side = CreateFrame("Frame", nil, win)
side:SetPoint("TOPLEFT", paper, "TOPRIGHT", 14, 0)
side:SetPoint("BOTTOMRIGHT", -14, 16)
LW.side = side
LW.head = side:CreateFontString(nil, "OVERLAY")
SetFont(LW.head, NAME_FONT, 15)
LW.head:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
LW.head:SetPoint("TOPLEFT", 2, -6)
LW.head:SetJustifyH("LEFT")

local function Row(i)
    local r = LW.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, side, UI.BACKDROP)
    r:SetHeight(ROW_H - 5)
    r:SetPoint("TOPLEFT", 0, -(30 + (i - 1) * ROW_H))
    r:SetPoint("RIGHT", side, "RIGHT", 0, 0)
    r.ring = r:CreateTexture(nil, "ARTWORK", nil, 1)
    r.ring:SetTexture(CIRCLE)
    r.ring:SetSize(36, 36)
    r.ring:SetPoint("LEFT", 5, 0)
    r.disc = r:CreateTexture(nil, "ARTWORK", nil, 2)
    r.disc:SetTexture(CIRCLE)
    r.disc:SetVertexColor(0.91, 0.86, 0.74)
    r.disc:SetSize(32, 32)
    r.disc:SetPoint("CENTER", r.ring, "CENTER")
    r.face = r:CreateTexture(nil, "ARTWORK", nil, 3)
    r.face:SetSize(32, 32)
    r.face:SetPoint("CENTER", r.ring, "CENTER")
    if r.CreateMaskTexture and r.face.AddMaskTexture then
        local ok, m = pcall(r.CreateMaskTexture, r)
        if ok and m and pcall(m.SetTexture, m, DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then
            m:SetAllPoints(r.face)
            pcall(r.face.AddMaskTexture, r.face, m)
        end
    end
    r.dot = r:CreateTexture(nil, "OVERLAY")
    r.dot:SetTexture(CIRCLE)
    r.dot:SetVertexColor(WAX[1] + 0.1, WAX[2], WAX[3], 1)
    r.dot:SetSize(8, 8)
    r.dot:SetPoint("TOPLEFT", r.ring, "TOPRIGHT", 6, -6)
    r.name = r:CreateFontString(nil, "OVERLAY")
    SetFont(r.name, NAME_FONT, 12)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.name:SetShadowOffset(0, 0)
    r.name:SetPoint("RIGHT", r, "RIGHT", -6, 0)
    r.line = r:CreateFontString(nil, "OVERLAY")
    SetFont(r.line, BODY_FONT, 12)
    r.line:SetJustifyH("LEFT")
    r.line:SetWordWrap(false)
    r.line:SetShadowOffset(0, 0)
    r.line:SetPoint("TOPLEFT", r.ring, "RIGHT", 6, -1)
    r.line:SetPoint("RIGHT", r, "RIGHT", -6, 0)
    r:SetScript("OnClick", function(self) LW.at = self.index LW.Fill() end)
    r:SetScript("OnEnter", function(self) if not self.on then self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1) end end)
    r:SetScript("OnLeave", function(self) LW.RowLook(self) end)
    LW.rows[i] = r
    return r
end

function LW.RowLook(r)
    if r.on then
        UI.ApplyDarkGlass(r, 0.94, 0.89, 0.78, 1, GOLD[1], GOLD[2], GOLD[3], 1)
    else
        UI.ApplyDarkGlass(r, 0.17, 0.11, 0.06, 0.95, 0.36, 0.24, 0.13, 1)
    end
end

LW.moreUp = A.Link(side, "^ more", function() LW.offset = math.max(0, LW.offset - ROWS) LW.Fill() end)
LW.moreUp:SetPoint("TOPRIGHT", -2, -6)
LW.moreDown = side:CreateFontString(nil, "OVERLAY")
SetFont(LW.moreDown, BODY_FONT, 12)
LW.moreDown:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
LW.moreDown:SetPoint("BOTTOMRIGHT", 0, 26)
side:EnableMouseWheel(true)
side:SetScript("OnMouseWheel", function(_, delta)
    local n = #LW.keys
    LW.offset = math.max(0, math.min(math.max(0, n - ROWS), LW.offset - delta))
    LW.Fill()
end)

-- 1.1.0: a quiet text link under the list, so each companion is chosen
LW.all = A.Link(side, "Keep all", function() LW.AcceptAll() end)
LW.all:SetPoint("BOTTOMLEFT", 2, 4)
LW.all.tipTitle = "|cffffd100Keep all|r"
LW.all.tipText = "Everyone waiting becomes a companion at once, with the tags they start with."

-- =========================================================
-- Doing
-- =========================================================
local function Current() return LW.keys and LW.keys[LW.at] end

-- (a test letter, /retold test letter in a test build, decides nothing)
local function TestOnlyLetter()
    if not ns.testLetterKeys then return false end
    if UI.SetStatus then UI.SetStatus("A test letter: nothing is kept, and no companion changes.", "warn") end
    return true
end

function LW.Accept()
    if TestOnlyLetter() then return end
    local key = Current()
    if not key then return end
    local k = ns.HangPortrait(key, LW.TagList(key))
    if k and UI.SetStatus then UI.SetStatus(k .. " is one of your companions now.", "good") end
    LW.Fill()
end

function LW.Pass(forever)
    if TestOnlyLetter() then return end
    local key = Current()
    if not key then return end
    ns.PassOver(key, forever)
    if UI.SetStatus then
        local first = key:match("^(%S+)") or key
        UI.SetStatus(first .. (forever and " will never be suggested again." or " is put aside for now.")
            .. " Options > Companions & People brings them back.", "good")
    end
    LW.Fill()
end

-- The right-click on Dismiss: for now, or for good
function LW.PassMenu(anchor)
    if not (UI.OpenMenu and Current()) then return end
    UI.OpenMenu(anchor or LW.pass, {
        { text = "Dismiss", fn = function() LW.Pass() end,
          tip = "Put away for now. More evenings together, or a new meeting a month on, may bring a new letter." },
        { text = "Never suggest again", fn = function() LW.Pass(true) end,
          tip = "They never write again. Options > Companions & People brings them back." },
    }, { width = 200, up = true })
end

function LW.AcceptAll()
    if TestOnlyLetter() then return end
    local added = ns.HangAllLetters()
    if UI.SetStatus then
        UI.SetStatus(#added .. (#added == 1 and " new companion" or " new companions") .. " on your wall.", "good")
    end
    LW.Fill()
end

function LW.Step(d)
    local n = #(LW.keys or {})
    if n == 0 then return end
    LW.at = ((LW.at - 1 + d) % n) + 1
    LW.Fill()
end

-- =========================================================
-- Drawing
-- =========================================================
-- The letter's text, top to bottom: the reason, the facts strip, the
-- moments, the quote. What does not fit above the books line is left out
-- (the last moments first, then the quote).
local TEXT_W = LW.PAPER_W - 42
local MOMENT_W = TEXT_W - 14
local function Height(fs) return tonumber(fs:GetStringHeight()) or 0 end

local function Layout(w, moments, withQuote)
    local below = LW.why
    local used = 20 + 66 + 10 + Height(LW.why)
    if #w.facts > 0 then
        local bits = {}
        for _, x in ipairs(w.facts) do
            bits[#bits + 1] = "|cff" .. UI.ROOM_THEME.sheet.inkHex .. tostring(x[1]) .. "|r |cff" .. MUTED .. x[2] .. "|r"
        end
        LW.facts:SetText(table.concat(bits, "     "))
        LW.ruleA:ClearAllPoints()
        LW.ruleA:SetPoint("TOPLEFT", LW.why, "BOTTOMLEFT", 0, -8)
        LW.ruleA:SetWidth(TEXT_W)
        LW.facts:ClearAllPoints()
        LW.facts:SetPoint("TOPLEFT", LW.ruleA, "BOTTOMLEFT", 0, -5)
        LW.ruleB:ClearAllPoints()
        LW.ruleB:SetPoint("TOPLEFT", LW.facts, "BOTTOMLEFT", 0, -5)
        LW.ruleB:SetWidth(TEXT_W)
        for _, x in ipairs({ LW.ruleA, LW.facts, LW.ruleB }) do x:Show() end
        below = LW.ruleB
        used = used + 8 + 5 + Height(LW.facts) + 5 + 2
    else
        for _, x in ipairs({ LW.ruleA, LW.facts, LW.ruleB }) do x:Hide() end
    end
    for _, m in ipairs(LW.moments) do m.text:Hide() m.dot:Hide() end
    for i = 1, moments do
        local m = Moment(i)
        m.text:ClearAllPoints()
        m.text:SetPoint("TOPLEFT", below, "BOTTOMLEFT", (below == LW.ruleB or below == LW.why) and 14 or 0, -8)
        m.text:SetWidth(MOMENT_W)
        m.text:SetText(w.moments[i])
        m.text:Show()
        m.dot:Show()
        below = m.text
        used = used + 8 + Height(m.text)
    end
    if w.quote and withQuote then
        LW.quote:ClearAllPoints()
        LW.quote:SetPoint("TOPLEFT", below, "BOTTOMLEFT", (below == LW.ruleB or below == LW.why) and 14 or 0, -12)
        LW.quote:SetWidth(MOMENT_W)
        LW.quote:SetText('"' .. w.quote .. '"')
        LW.quoteBar:ClearAllPoints()
        LW.quoteBar:SetPoint("TOPRIGHT", LW.quote, "TOPLEFT", -8, 2)
        LW.quoteBar:SetPoint("BOTTOMRIGHT", LW.quote, "BOTTOMLEFT", -8, -2)
        LW.quoteFrom:ClearAllPoints()
        LW.quoteFrom:SetPoint("TOPLEFT", LW.quote, "BOTTOMLEFT", 0, -4)
        LW.quoteFrom:SetText("|cff" .. MUTED .. (w.quoteFrom or "") .. "|r")
        LW.quote:Show() LW.quoteBar:Show() LW.quoteFrom:SetShown(w.quoteFrom ~= nil and w.quoteFrom ~= "")
        used = used + 12 + Height(LW.quote) + 4 + Height(LW.quoteFrom)
    else
        LW.quote:Hide() LW.quoteBar:Hide() LW.quoteFrom:Hide()
    end
    return used
end

local function DrawLetter(key, n)
    local f = ns.LetterFacts(key) or { key = key, moments = {} }
    local w = LW.Words(f)
    LW.Portrait(face, ring, f)
    local hex = UI.ClassInk and UI.ClassInk(f.classFile)
    LW.name:SetText(hex and ("|cff" .. hex .. key .. "|r") or key)
    local who = LW.WhoText(f)
    LW.who:SetText("|cff" .. MUTED .. (who ~= "" and (who .. ". ") or "") .. "Letter " .. LW.at .. " of " .. n .. ".|r")
    LW.why:SetWidth(TEXT_W)
    LW.why:SetText(w.why or "")
    -- the foot: when you were together, then the books
    local foot = {}
    if w.foot then foot[#foot + 1] = w.foot end
    if w.books then foot[#foot + 1] = w.books end
    if w.known then foot[#foot + 1] = w.known end
    LW.books:SetText("|cff" .. MUTED .. table.concat(foot, "\n") .. "|r")
    local room = (tonumber(paper:GetHeight()) or 0) - 58 - Height(LW.books) - 14
    local moments, withQuote = #w.moments, true
    while true do
        local used = Layout(w, moments, withQuote)
        if room <= 100 or used <= room then break end
        if moments > 1 then moments = moments - 1
        elseif withQuote and w.quote then withQuote = false
        elseif moments > 0 then moments = 0
        else break end
    end
    LW.shownMoments = moments
    LW.accept:Show()
    LW.pass:Show()
    LW.nextBtn:SetShown(n > 1)
    A.Relabel(LW.nextBtn, LW.at >= n and "First letter >" or "Next letter >")
    LW.words = w
    return w
end

local function DrawRows()
    local n = #LW.keys
    LW.head:SetText("Letters waiting: " .. n)
    LW.offset = math.max(0, math.min(LW.offset, math.max(0, n - ROWS)))
    -- (the letter being read stays in sight)
    if LW.at <= LW.offset then LW.offset = LW.at - 1 end
    if LW.at > LW.offset + ROWS then LW.offset = LW.at - ROWS end
    local F = UI.figures
    for i = 1, ROWS do
        local r = Row(i)
        local idx = LW.offset + i
        local key = LW.keys[idx]
        if key then
            local f = ns.LetterFacts(key) or { key = key }
            local w = (idx == LW.at and LW.words) or LW.Words(f)
            r.index = idx
            r.on = idx == LW.at
            LW.RowLook(r)
            LW.Portrait(r.face, r.ring, f)
            local rgb = F and F.ClassRGB and F.ClassRGB(f) or CREAM
            if r.on then
                local hex = UI.ClassInk and UI.ClassInk(f.classFile)
                r.name:SetText(hex and ("|cff" .. hex .. key .. "|r") or key)
                r.line:SetTextColor(0.35, 0.23, 0.10)
            else
                r.name:SetText("|cff" .. Hex(rgb) .. key .. "|r")
                r.line:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
            end
            r.line:SetText(w.short or "")
            local unread = not (LW.seen[key])
            r.dot:SetShown(unread)
            r.name:ClearAllPoints()
            r.name:SetPoint("BOTTOMLEFT", r.ring, "RIGHT", unread and 20 or 6, 1)
            r.name:SetPoint("RIGHT", r, "RIGHT", -6, 0)
            r:Show()
        else
            r:Hide()
        end
    end
    LW.moreUp:SetShown(LW.offset > 0)
    local below = n - LW.offset - ROWS
    LW.moreDown:SetText(below > 0 and ("and " .. below .. " more below") or "")
    LW.all:SetText("Keep all " .. n)
    LW.all:SetWidth(UI.ButtonWidth(LW.all))
    LW.all:SetShown(n > 1)
end

function LW.Fill()
    LW.keys = ns.WaitingLetters()
    -- (1.4: New Faces reads the letters newest first; LW.Sort is its order)
    if LW.Sort then pcall(LW.Sort, LW.keys) end
    local n = #LW.keys
    if n == 0 then
        win:Hide()
        if LW.onFill then pcall(LW.onFill, 0) end
        return 0
    end
    LW.at = math.max(1, math.min(LW.at, n))
    LW.seen[LW.keys[LW.at]] = true
    DrawLetter(LW.keys[LW.at], n)
    LW.ShowTags(LW.keys[LW.at])
    DrawRows()
    if LW.onFill then pcall(LW.onFill, n) end
    return n
end

-- Opens the letters (on key's letter, or the first). Opening them counts
-- as read (the reminder waits on it).
function LW.Open(key)
    local keys = ns.WaitingLetters()
    if #keys == 0 then
        if UI.companions and UI.companions.near then UI.companions.near.Open("FACES") end
        return false
    end
    ns.ReadLetters()
    if not UI.frame:IsShown() and Retold_Open then Retold_Open() end
    LW.at, LW.offset, LW.seen = 1, 0, {}
    LW.stamped, LW.touched = {}, {}
    for i, k in ipairs(keys) do if key and k == key then LW.at = i end end
    win:Show()
    win:Raise()
    LW.Fill()
    if ns.SelfCheckSeen then ns.SelfCheckSeen("letters window", tostring(#keys)) end
    ns.Debug("ui", "letters window: " .. #keys .. " waiting, open on " .. tostring(LW.keys[LW.at]))
    return true
end
LW.seen = {}

-- (1.4: with the new study, the letters are read in the Companions place's
-- New Faces, UI_CompFaces.lua; the window stays for the old study)
function UI.OpenLetters(key)
    if UI.OpenNewFaces then return UI.OpenNewFaces(key) end
    return LW.Open(key)
end

ns.Listen("lettersChanged", function() if win:IsShown() then LW.Fill() end end)
ns.Listen("metChanged", function() if win:IsShown() then LW.Fill() end end)
UI.frame:HookScript("OnHide", function() win:Hide() end)
-- (closing a test letter ends the test: the real letters come back)
win:HookScript("OnHide", function() ns.testLetterKeys = nil end)
