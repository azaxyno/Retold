local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- READY TO PULL (1.2): the Companions book's right page for the people
-- your other addons (Social Diary, Total RP 3, Road to Sixty) already
-- know. It opens from the separate "From other addons" bookmark at the end of
-- the wall's tab row (UI_CompanionTabs.lua), shows the Ready to Pull list
-- of ImportCore.lua (ns.ImportStaged) and does only what the player
-- clicks: Add, Hide, Add all shown. The wall on the left keeps its tab.
-- A companion clicked on the wall, or the X, brings the companion's page
-- back (P.mode "IMPORT" is simply left).
--
-- The page tells plainly what keeps up by itself: two real tick boxes
-- under the subtitle (Keep my companions updated = importEnrich, Add
-- people I marked by themselves = importAutoAdd; the same settings the
-- Options page holds, one fact in two places) and a "Source settings"
-- button, which opens Options > Companions & People where the sources
-- are (UI_OptionsImport.lua).
-- In character later: "people other hands have written down".
-- Nothing is drawn from any addon's pictures; the ring colour is the tag.
-- =========================================================
local P, A = UI.companions, UI.adventures
local I = { rows = {}, filterBtns = {}, filter = "ALL", offset = 0 }
P.import = I

local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local ROW_H = 58
local TAG_ORDER = { "friend", "rival", "family", "guild" }
local TAGS = {
    friend = { word = "Friend", hex = "4a7a2a", ring = { 0.29, 0.48, 0.16 } },
    rival = { word = "Rival", hex = "9b2f22", ring = { 0.61, 0.18, 0.13 } },
    family = { word = "Kin", hex = "8a5a1a", ring = { 0.54, 0.35, 0.10 } },
    guild = { word = "Guild", hex = "2a5f8a", ring = { 0.16, 0.37, 0.54 } },
}
local PLAIN_RING = { 0.45, 0.40, 0.33 }

local function Hex(c) return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local INK, MUTED, HEAD = Hex(UI.PAPER.ink), Hex(UI.PAPER.muted), UI.PAPER.headHex or "8a1f12"

local f = CreateFrame("Frame", nil, P.side)
f:SetAllPoints(P.side)
f:Hide()
I.frame = f
ns.WatchFrame(f, "ready to pull")

local function Line(template, parent)
    local fs = (parent or f):CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end

I.head = Line("GameFontNormalLarge")
I.head:SetText("|cff" .. HEAD .. "Ready to Pull|r")
I.sub = Line("GameFontHighlightSmall")
I.rule = f:CreateTexture(nil, "ARTWORK")
I.rule:SetTexture(UI.SOLID_TEX)
I.rule:SetVertexColor(0.36, 0.23, 0.10, 0.45)
I.rule:SetHeight(1)
I.count = Line("GameFontHighlightSmall")
I.empty = Line("GameFontHighlight")
I.empty:SetJustifyH("CENTER")
I.hint = Line("GameFontHighlightSmall")
I.hint:SetText("|cff" .. MUTED .. "Click a companion to go back.|r")
I.hint:SetPoint("BOTTOMLEFT", 0, 2)

-- the way back, and the way to Options
I.close = A.Link(f, "X", function() I.Close() end)
I.close:SetPoint("TOPRIGHT", 0, -2)
-- (UI.ShowOptionsPage only flips pages inside the Options view; from the
-- companion wall that view is hidden, so the window itself must be asked
-- to open it: UI.OpenOptionsPage)
local function ButtonState(b)
    local w, h = tonumber(b:GetWidth()) or 0, tonumber(b:GetHeight()) or 0
    return string.format("%dx%d, level %s, mouse %s, shown %s, parent level %s",
        math.floor(w), math.floor(h), tostring(b:GetFrameLevel()),
        tostring(b:IsMouseEnabled()), tostring(b:IsShown()), tostring(f:GetFrameLevel()))
end
local function OpenOptions(btn)
    local ok, err = pcall(function()
        if UI.OpenOptionsPage then UI.OpenOptionsPage("IMPORT") end
    end)
    local shown = UI.options and UI.options.pages and UI.options.pages.PEOPLE
        and UI.options.pages.PEOPLE:IsVisible() and "People page visible" or "People page not visible"
    local line = "source settings clicked (" .. ButtonState(btn or I.config) .. "): "
        .. (ok and shown or ("failed: " .. tostring(err)))
    ns.Debug("ui", "ready to pull: " .. line)
    if ns.SelfCheckSeen then ns.SelfCheckSeen("ready to pull", line) end
end
I.config = UI.CreateSleekButton(f, 110, 20, "Source settings")
I.config:SetScript("OnClick", OpenOptions)
I.config2 = UI.CreateSleekButton(f, 110, 20, "Source settings")
I.config2:SetScript("OnClick", OpenOptions)
for _, b in ipairs({ I.config, I.config2 }) do
    b:SetFrameLevel(f:GetFrameLevel() + 6)
    b:EnableMouse(true)
    b:RegisterForClicks("LeftButtonUp")
end
ns.WatchFrame(I.config, "ready to pull source settings")

-- The two switches: real tick boxes on the settings themselves
local BOXES = {
    { key = "importEnrich", word = "Keep my companions updated", seen = "enrich" },
    { key = "importAutoAdd", word = "Add people I marked by themselves", seen = "auto-add" },
}
local function MakeBox(def)
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetJustifyH("LEFT")
    cb.label:SetWordWrap(false)
    cb.label:SetText("|cff" .. INK .. def.word .. "|r")
    cb.def = def
    cb:SetScript("OnClick", function(self) I.Tick(self.def, self:GetChecked() and true or false) end)
    return cb
end
I.boxes = {}
for i, def in ipairs(BOXES) do I.boxes[i] = MakeBox(def) end

-- the list's own scrollbar: a thin track and a thumb (the wheel works too)
I.bar = CreateFrame("Frame", nil, f)
I.bar:SetWidth(8)
I.bar:EnableMouse(true)
I.bar.track = I.bar:CreateTexture(nil, "BACKGROUND")
I.bar.track:SetAllPoints(I.bar)
I.bar.track:SetTexture(UI.SOLID_TEX)
I.bar.track:SetVertexColor(0.36, 0.23, 0.10, 0.18)
I.bar.thumb = I.bar:CreateTexture(nil, "ARTWORK")
I.bar.thumb:SetTexture(UI.SOLID_TEX)
I.bar.thumb:SetVertexColor(0.36, 0.23, 0.10, 0.65)
I.bar.thumb:SetWidth(8)
I.bar:Hide()
ns.WatchFrame(I.bar, "ready to pull scrollbar")
I.addAll = A.Link(f, "Add all shown", function() I.AddShown() end)

-- ---------------------------------------------------------
-- What is on the page (all of it worked out from the core's list)
-- ---------------------------------------------------------
-- The strip: All, then every registered source in reading order. One that is
-- on (or still has somebody waiting) filters; one that is not loaded or
-- switched off stands muted and does nothing.
local function FilterList(staged)
    local out = { { id = "ALL", word = "All", state = "on" } }
    for _, def in ipairs(ns.ImportSources and ns.ImportSources() or {}) do
        local has = false
        for _, r in ipairs(staged) do if r.from and r.from[def.id] then has = true break end end
        local st = I.SourceState(def)
        local word = tostring(def.label or def.id)
        if st == "on" or has then
            out[#out + 1] = { id = def.id, word = word, state = "on" }
        else
            out[#out + 1] = { id = nil, word = word .. (st == "off" and " (off)" or " (not loaded)"), state = st, muted = true, src = def.id }
        end
    end
    return out
end

local function CountOf(staged, id)
    if id == "ALL" then return #staged end
    local n = 0
    for _, r in ipairs(staged) do if r.from and r.from[id] then n = n + 1 end end
    return n
end

function I.Shown(staged)
    staged = staged or ns.ImportStaged()
    if I.filter == "ALL" then return staged end
    local out = {}
    for _, r in ipairs(staged) do if r.from and r.from[I.filter] then out[#out + 1] = r end end
    return out
end

function I.Available()
    if (ns.ImportStagedCount and ns.ImportStagedCount() or 0) > 0 then return true end
    for _, def in ipairs(ns.ImportSources and ns.ImportSources() or {}) do
        if ns.ImportSourceOn(def.id) then return true end
    end
    return false
end

-- The subtitle never says nothing is added while Auto-add is on
function I.SubText()
    local s = "Bring in friends from Social Diary, Total RP 3 or Road to Sixty. Read only: nothing is changed in those addons."
    if ns.Get("importAutoAdd") then
        s = s .. " Auto-add is on: people you wrote in yourself come to the wall by themselves. Anyone else waits here for your say."
    end
    -- (the author's ruling: the red (Alpha) is the very last word of the
    -- intro, after the Auto-add sentence too)
    return s .. " |cffd03030(Alpha)|r"
end

-- The red (Alpha) at the end of the intro: a small hover frame is
-- laid over it (found by wrapping the words by hand with a hidden measuring
-- line), and the tip says the feature is in testing
I.ALPHA_TIP = "Ready to Pull is in testing right now and will be refined."
local measure
local function Measure(text)
    if not measure then
        measure = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        measure:Hide()
    end
    measure:SetText(text)
    return measure:GetStringWidth() or 0
end

function I.PlaceAlpha(W, y)
    if not I.alphaHit then
        local h = CreateFrame("Frame", nil, f)
        h:EnableMouse(true)
        h:SetFrameLevel(f:GetFrameLevel() + 5)
        h:SetScript("OnEnter", function(self)
            if GameTooltip and GameTooltip.SetOwner then
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(I.ALPHA_TIP, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end
            if ns.SelfCheckSeen then ns.SelfCheckSeen("ready to pull", "Alpha marker hovered") end
        end)
        h:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        I.alphaHit = h
    end
    local ok = pcall(function()
        local line, lineW, row = "", 0, 0
        local space = Measure("a a") - Measure("aa")
        local alphaW = Measure("(Alpha)")
        local before = I.SubText():gsub("|c%x%x%x%x%x%x%x%x%(Alpha%)|r.*$", "")
        for word in before:gmatch("%S+") do
            local w = Measure(word)
            if lineW > 0 and lineW + space + w > W then row = row + 1; lineW = w else lineW = lineW + (lineW > 0 and space or 0) + w end
        end
        if lineW > 0 and lineW + space + alphaW > W then row = row + 1; lineW = 0 else lineW = lineW + space end
        I.alphaHit:ClearAllPoints()
        I.alphaHit:SetSize(math.ceil(alphaW) + 2, 13)
        I.alphaHit:SetPoint("TOPLEFT", f, "TOPLEFT", math.floor(lineW), -(y + row * 12))
        I.alphaHit:Show()
    end)
    if not ok then I.alphaHit:Hide() end
    return ok
end

-- What the two boxes say, for the self-check ("enrich on, auto-add off")
function I.ControlText()
    return "enrich " .. (ns.Get("importEnrich") and "on" or "off") .. ", auto-add " .. (ns.Get("importAutoAdd") and "on" or "off")
end

-- A source's state for its pill: "on", "off" (switched off in Options) or
-- "notloaded" (its addon is not there)
function I.SourceState(def)
    if ns.ImportMode(def.id) then return "on" end
    local set = def.setting and ns.Get(def.setting) or nil
    if not set or set == "OFF" then return "off" end
    return "notloaded"
end

-- What each source gave at the last read, in plain words, so an empty
-- list never looks like a broken one (ns.ImportReport: counts only).
-- only: one source's id (its filter), or nil for all that are on.
local function People(n) return n == 1 and "1 person" or (n .. " people") end
function I.SourceLines(only)
    local out = {}
    for _, p in ipairs(ns.ImportReport and ns.ImportReport() or {}) do
        if not p.off and (not only or only == p.id) then
            local L = tostring(p.label) .. ": "
            if p.why then
                out[#out + 1] = L .. "could not be read this time."
            else
                local bits = {}
                if (p.known or 0) > 0 then bits[#bits + 1] = People(p.known) .. " already on your wall" end
                if (p.hidden or 0) > 0 then bits[#bits + 1] = People(p.hidden) .. " hidden or removed by you" end
                if (p.unnamed or 0) > 0 then bits[#bits + 1] = People(p.unnamed) .. " without a full name" end
                if (p.runsKept or 0) > 0 then
                    bits[#bits + 1] = (p.runsKept == 1 and "1 run" or (p.runsKept .. " runs")) .. " kept as times together"
                end
                if #bits == 0 and (p.waiting or 0) == 0 then
                    bits[1] = (p.id == "rts") and "no shared runs yet" or "nobody to offer yet"
                end
                if #bits > 0 then out[#out + 1] = L .. table.concat(bits, ", ") .. "." end
                if (p.more or 0) > 0 then
                    out[#out + 1] = L .. People(p.more) .. " you were often with " .. (p.more == 1 and "is" or "are")
                        .. " not offered. Source settings can offer them too."
                end
            end
        end
    end
    return out
end

-- ---------------------------------------------------------
-- A row
-- ---------------------------------------------------------
local function Row(i)
    local r = I.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, f)
    r:SetHeight(ROW_H)
    r.ring = r:CreateTexture(nil, "ARTWORK")
    r.ring:SetTexture(CIRCLE)
    r.ring:SetSize(36, 36)
    r.ring:SetPoint("TOPLEFT", 2, -8)
    r.paper = r:CreateTexture(nil, "OVERLAY")
    r.paper:SetTexture(CIRCLE)
    r.paper:SetVertexColor(0.93, 0.86, 0.68, 1)
    r.paper:SetSize(30, 30)
    r.paper:SetPoint("CENTER", r.ring, "CENTER", 0, 0)
    r.crest = Line("GameFontHighlightSmall", r)
    r.crest:SetJustifyH("CENTER")
    r.crest:SetPoint("CENTER", r.ring, "CENTER", 0, 0)
    r.name = Line("GameFontNormal", r)
    r.name:SetPoint("TOPLEFT", 48, -4)
    r.name:SetWordWrap(false)
    r.line = Line("GameFontHighlightSmall", r)
    r.line:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.line:SetWordWrap(false)
    r.runs = Line("GameFontHighlightSmall", r)
    r.runs:SetPoint("TOPLEFT", r.line, "BOTTOMLEFT", 0, -1)
    r.hide = A.Link(r, "Hide", nil)
    r.hide:SetPoint("TOPRIGHT", 0, -26)
    r.add = A.Link(r, "Add", nil)
    r.add:SetPoint("TOPRIGHT", 0, -4)
    r.rule = r:CreateTexture(nil, "ARTWORK")
    r.rule:SetTexture(UI.SOLID_TEX)
    r.rule:SetVertexColor(0.36, 0.23, 0.10, 0.25)
    r.rule:SetHeight(1)
    r.rule:SetPoint("BOTTOMLEFT", 0, 0)
    r.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    I.rows[i] = r
    return r
end

local function TagOf(row)
    for _, t in ipairs(TAG_ORDER) do if row.tags and row.tags[t] then return TAGS[t] end end
    return nil
end

local function Plural(n) return n .. (n == 1 and " run together" or " runs together") end

local function Draw(r, row, W)
    local tag = TagOf(row)
    local ring = tag and tag.ring or PLAIN_RING
    r.ring:SetVertexColor(ring[1], ring[2], ring[3], 1)
    local name = "|cff" .. (tag and tag.hex or HEAD) .. row.key .. "|r"
    local badges = table.concat(row.badges or {}, " ")
    local text = name
    if badges ~= "" then text = text .. "  |cff" .. MUTED .. badges .. "|r" end
    if tag then text = text .. "  |cff" .. tag.hex .. tag.word .. "|r" end
    r.name:SetText(text)
    -- a relation that only repeats the tag word beside the name is not said twice
    local shownLine = row.preview
    if tag and shownLine then
        local plain = ns.StripColors and ns.StripColors(shownLine) or shownLine
        plain = plain:gsub("^%s+", ""):gsub("%s+$", ""):lower()
        local key
        for _, k in ipairs(TAG_ORDER) do if TAGS[k] == tag then key = k end end
        if plain == tag.word:lower() or plain == key then
            shownLine = row.preview2
            I.repeatHidden = (I.repeatHidden or 0) + 1
        end
    end
    r.line:SetText(shownLine and ("|cff" .. INK .. shownLine .. "|r") or "")
    r.runs:SetText((row.runs or 0) > 0 and ("|cff" .. MUTED .. Plural(row.runs) .. "|r") or "")
    -- the class crest inside the ring, when anyone who knows them gave a class
    local crest = ""
    if row.classFile and ns.ClassIconText then crest = ns.ClassIconText(row.classFile, 18) or "" end
    r.crest:SetText(crest)
    r.hasCrest = crest ~= ""
    local textW = math.max(80, W - 48 - 54)
    r.name:SetWidth(textW)
    r.line:SetWidth(textW)
    r.runs:SetWidth(textW)
    r.key = row.key
    r.add:SetScript("OnClick", function() I.AddOne(row.key) end)
    r.hide:SetScript("OnClick", function() I.HideOne(row.key, row.source) end)
end

-- ---------------------------------------------------------
-- Doing (each click is the player's say)
-- ---------------------------------------------------------
-- A box ticked: the setting itself, then one read so the list and the wall
-- follow at once; the status bar says how many came by themselves
local function ImportedCount()
    local n = 0
    for _, e in pairs(type(RetoldDB) == "table" and RetoldDB.players or {}) do
        if type(e) == "table" and e.added == "import" then n = n + 1 end
    end
    return n
end
function I.Tick(def, on)
    local before = ImportedCount()
    ns.Set(def.key, on)
    pcall(ns.ImportRefresh, "open")
    if def.key == "importAutoAdd" and on then
        local came = ImportedCount() - before
        UI.SetStatus(came > 0 and (came == 1 and "1 person you marked is on your wall." or (came .. " people you marked are on your wall."))
            or "Nobody new to add.", "good")
    end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("ready to pull", "box clicked: " .. def.seen .. " " .. (on and "on" or "off")) end
    ns.Debug("ui", "ready to pull: box clicked, " .. def.seen .. " " .. (on and "on" or "off"))
    I.Fill()
end

-- The scrollbar: a click or drag at a fraction (0 top, 1 bottom) of the track
function I.BarTo(frac)
    local maxOffset = I.maxOffset or 0
    frac = math.max(0, math.min(1, tonumber(frac) or 0))
    I.offset = math.floor(frac * maxOffset + 0.5)
    I.Fill()
end
local function CursorFrac()
    local top, h = I.bar:GetTop(), I.bar:GetHeight() or 0
    if not (GetCursorPosition and top) or h <= 0 then return nil end
    local _, cy = GetCursorPosition()
    local sc = I.bar:GetEffectiveScale() or 1
    if sc <= 0 then sc = 1 end
    local th = I.barThumb or 16
    return ((top - cy / sc) - th / 2) / math.max(1, h - th)
end
I.bar:SetScript("OnMouseDown", function(self)
    local fr = CursorFrac()
    if fr then I.BarTo(fr) end
    self.drag = true
end)
I.bar:SetScript("OnMouseUp", function(self) self.drag = false end)
I.bar:SetScript("OnUpdate", function(self)
    if not self.drag then return end
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self.drag = false return end
    local fr = CursorFrac()
    if fr then I.BarTo(fr) end
end)

function I.AddOne(key)
    local k = ns.ImportAdd(key)
    if k then UI.SetStatus(k .. " is on your wall.", "good") end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("ready to pull", "add one") end
end

function I.HideOne(key, source)
    ns.ImportHide(key, source)
    UI.SetStatus((key:match("^(%S+)") or key) .. " is hidden. Options > Companions & People brings them back.", "good")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("ready to pull", "hide one") end
end

function I.AddShown()
    local shown = I.Shown()
    local n = 0
    if I.filter == "ALL" then
        n = ns.ImportAddAll()
    else
        local keys = {}
        for _, r in ipairs(shown) do keys[#keys + 1] = r.key end
        for _, k in ipairs(keys) do if ns.ImportAdd(k) then n = n + 1 end end
    end
    UI.SetStatus(n == 1 and "One person is on your wall." or (n .. " people are on your wall."), "good")
    if ns.SelfCheckSeen then ns.SelfCheckSeen("ready to pull", "add all shown") end
end

function I.Open()
    if P.mode == "IMPORT" then return I.Close() end   -- the tab again goes back
    pcall(ns.ImportRefresh, "open")
    I.offset = 0
    P.mode = "IMPORT"
    ns.state.selectedPlayerKey = nil
    if ns.SelfCheckSeen then ns.SelfCheckSeen("ready to pull", "opened from the tab") end
    UI.RefreshPlayersTab()
end

function I.Close()
    if P.mode ~= "IMPORT" then return end
    P.mode = "PAGE"
    UI.RefreshPlayersTab()
end

-- ---------------------------------------------------------
-- Drawing the page
-- ---------------------------------------------------------
local lastSig
function I.Fill()
    local staged = ns.ImportStaged()
    local filters = FilterList(staged)
    local ok = false
    for _, d in ipairs(filters) do if d.id == I.filter then ok = true end end
    if not ok then I.filter = "ALL" end

    local W, H = f:GetWidth() or 0, f:GetHeight() or 0
    if W < 120 then W = 340 end
    if H < 120 then H = 440 end
    local y = 2
    I.head:ClearAllPoints()
    I.head:SetPoint("TOPLEFT", 0, -y)
    y = y + 26

    I.sub:SetText("|cff" .. MUTED .. I.SubText() .. "|r")
    I.sub:SetWidth(W - 4)
    I.sub:ClearAllPoints()
    I.sub:SetPoint("TOPLEFT", 0, -y)
    I.alphaDrawn = I.PlaceAlpha(W - 4, y)
    y = y + math.ceil(I.sub:GetStringHeight() or 14) + 6

    -- the two tick boxes, and the button to the sources' own settings
    local boxW = 0
    for i, cb in ipairs(I.boxes) do
        cb:SetChecked(ns.Get(cb.def.key) and true or false)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", 0, -(y + (i - 1) * 22))
        cb:Show()
        boxW = math.max(boxW, 24 + math.ceil(cb.label:GetStringWidth() or 120))
    end
    I.config:SetText("Source settings")
    I.config:SetWidth(UI.ButtonWidth(I.config))
    I.config:ClearAllPoints()
    local dropped = boxW + I.config:GetWidth() + 14 > W
    if dropped then
        I.config:SetPoint("TOPLEFT", 0, -(y + #I.boxes * 22 + 2))
        y = y + #I.boxes * 22 + 26
    else
        I.config:SetPoint("TOPRIGHT", 0, -(y + 22))
        y = y + #I.boxes * 22 + 6
    end
    I.config:Show()

    -- the filters: counts in brackets so a number never runs into a name
    local x, fy = 0, y
    for i, d in ipairs(filters) do
        local b = I.filterBtns[i]
        if not b then
            b = CreateFrame("Button", nil, f)
            b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            b.fs:SetPoint("LEFT", 0, 0)
            b.line = b:CreateTexture(nil, "ARTWORK")
            b.line:SetTexture(UI.SOLID_TEX)
            b.line:SetHeight(2)
            b.line:SetVertexColor(0.54, 0.16, 0.10, 0.85)
            b.line:SetPoint("BOTTOMLEFT", 0, 0)
            b.line:SetPoint("BOTTOMRIGHT", 0, 0)
            b:SetScript("OnClick", function(self)
                if not self.id then return end   -- a muted pill does nothing
                I.filter = self.id
                I.offset = 0
                I.Fill()
            end)
            I.filterBtns[i] = b
        end
        b.id = d.id
        local cur = d.id ~= nil and d.id == I.filter
        if d.muted then
            b.fs:SetText("|cff" .. MUTED .. d.word .. "|r")
        else
            b.fs:SetText("|cff" .. (cur and HEAD or INK) .. d.word .. "|r |cff" .. MUTED .. "(" .. CountOf(staged, d.id) .. ")|r")
        end
        local w = math.ceil((b.fs:GetStringWidth() or 40) + 2)
        if x > 0 and x + w > W then x, fy = 0, fy + 22 end
        b:SetSize(w, 20)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x, -fy)
        b.line:SetShown(cur)
        b:Show()
        x = x + w + 18
    end
    for i = #filters + 1, #I.filterBtns do I.filterBtns[i]:Hide() end
    y = fy + 26

    I.rule:ClearAllPoints()
    I.rule:SetPoint("TOPLEFT", 0, -y)
    I.rule:SetPoint("TOPRIGHT", 0, -y)
    y = y + 8

    local shown = I.Shown(staged)
    local anyOn = false
    for _, def in ipairs(ns.ImportSources and ns.ImportSources() or {}) do
        if ns.ImportSourceOn(def.id) then anyOn = true end
    end
    local cap = math.max(1, math.floor((H - y - 44) / ROW_H))
    local maxOffset = math.max(0, #shown - cap)
    if I.offset > maxOffset then I.offset = maxOffset end
    I.maxOffset = maxOffset
    local drawn, crests, barOn, thumbH, thumbAt = 0, 0, false, 0, 0
    I.repeatHidden = 0
    I.bar:Hide()
    if #shown == 0 then
        I.count:Hide()
        I.addAll:Hide()
        local words
        if not anyOn then
            words = "None of your other addons is being read just now."
                .. "\nTurn one on under Source settings, and the people it knows are listed here."
        elseif I.filter ~= "ALL" then
            words = "Nobody from here is waiting."
        else
            words = "Nobody is waiting.\nWhen your other addons know someone you have not added, they will be listed here."
        end
        -- (what was read, so nobody waiting is not mistaken for nothing read)
        local lines = anyOn and I.SourceLines(I.filter ~= "ALL" and I.filter or nil) or {}
        I.sourceLines = lines
        if #lines > 0 then
            words = (I.filter ~= "ALL" and "Nobody from here is waiting." or "Nobody is waiting.") .. "\n\n" .. table.concat(lines, "\n")
        end
        I.empty:SetText("|cff" .. MUTED .. words .. "|r")
        I.empty:SetWidth(W - 40)
        I.empty:ClearAllPoints()
        I.empty:SetPoint("TOP", f, "TOP", 0, -(y + 28))
        I.empty:Show()
        -- the link stands right under the message
        I.config2:SetText("Source settings")
        I.config2:SetWidth(UI.ButtonWidth(I.config2))
        I.config2:ClearAllPoints()
        I.config2:SetPoint("TOP", I.empty, "BOTTOM", 0, -14)
        I.config2:Show()
        for _, r in ipairs(I.rows) do r:Hide() end
    else
        I.sourceLines = nil
        I.empty:Hide()
        I.config2:Hide()
        local first, last = I.offset + 1, math.min(#shown, I.offset + cap)
        local txt = (#shown == 1) and "1 person shown" or (#shown .. " people shown")
        if #shown > cap then txt = first .. " to " .. last .. " of " .. #shown .. " people shown" end
        I.count:SetText("|cff" .. MUTED .. txt .. "|r")
        I.count:ClearAllPoints()
        I.count:SetPoint("TOPLEFT", 0, -y)
        I.count:Show()
        I.addAll:ClearAllPoints()
        I.addAll:SetPoint("TOPRIGHT", 0, -y + 3)
        I.addAll:Show()
        y = y + 24
        local rowW = W
        if #shown > cap then
            rowW = W - 14
            barOn = true
            local trackH = cap * ROW_H
            thumbH = math.max(16, math.floor(trackH * cap / #shown))
            thumbAt = maxOffset > 0 and math.floor((trackH - thumbH) * I.offset / maxOffset + 0.5) or 0
            I.barThumb = thumbH
            I.bar:ClearAllPoints()
            I.bar:SetPoint("TOPRIGHT", 0, -y)
            I.bar:SetHeight(trackH)
            I.bar.thumb:ClearAllPoints()
            I.bar.thumb:SetPoint("TOPLEFT", 0, -thumbAt)
            I.bar.thumb:SetHeight(thumbH)
            I.bar:Show()
        end
        for i = 1, math.max(cap, #I.rows) do
            local row = shown[I.offset + i]
            if row and i <= cap then
                local r = Row(i)
                r:ClearAllPoints()
                r:SetSize(rowW, ROW_H)
                r:SetPoint("TOPLEFT", 0, -(y + (i - 1) * ROW_H))
                Draw(r, row, rowW)
                r:Show()
                drawn = drawn + 1
                if r.hasCrest then crests = crests + 1 end
            elseif I.rows[i] then
                I.rows[i]:Hide()
            end
        end
    end

    -- what the game really shows, for the logout check (counts and states, never a name)
    local parts, pills = {}, {}
    for _, d in ipairs(filters) do
        parts[#parts + 1] = d.word .. (d.muted and "" or (" " .. CountOf(staged, d.id)))
        if d.src then pills[#pills + 1] = d.state end
    end
    local states = {}
    for _, def in ipairs(ns.ImportSources and ns.ImportSources() or {}) do
        local st = I.SourceState(def)
        states[#states + 1] = def.id .. " " .. (st == "on" and ("on " .. CountOf(staged, def.id)) or (st == "off" and "off" or "not loaded"))
    end
    I.report = { tab = P.TabOf and P.TabOf() or "?", mode = P.mode, filter = I.filter, staged = #staged, shown = #shown,
        drawn = drawn, cap = cap, offset = I.offset, filters = table.concat(parts, ", "), sub = I.SubText(),
        controls = I.ControlText(), pills = table.concat(states, ", "), crests = crests,
        repeatsHidden = I.repeatHidden or 0, bar = barOn, thumb = thumbH, thumbAt = thumbAt, dropped = dropped and true or false,
        w = math.floor(W), h = math.floor(H), rowH = ROW_H, empty = #shown == 0,
        sources = table.concat(I.sourceLines or {}, " / ") }
    local sig = table.concat({ I.report.tab, I.report.filter, I.report.staged, I.report.shown, I.report.drawn, I.report.filters,
        I.report.sub, I.report.controls, I.report.pills, I.report.crests, tostring(I.report.bar), I.report.thumb, I.report.thumbAt,
        I.report.w, I.report.h, I.report.sources }, "|")
    if sig ~= lastSig then
        lastSig = sig
        local rp = I.report
        ns.Debug("ui", string.format("ready to pull: wall tab %s, filter %s, %d waiting, %d shown, %d drawn (room for %d), %d with a class crest, boxes [%s], sources [%s], strip [%s], scrollbar %s, subtitle [%s], page %dx%d, rows %d px, source button %s, %d repeated relations hidden%s",
            rp.tab, rp.filter, rp.staged, rp.shown, rp.drawn, rp.cap, rp.crests, rp.controls, rp.pills, rp.filters,
            rp.bar and string.format("shown (thumb %d px at %d, offset %d of %d)", rp.thumb, rp.thumbAt, rp.offset, I.maxOffset or 0) or "not shown",
            rp.sub, rp.w, rp.h, rp.rowH, (rp.dropped and "on its own line" or "beside the boxes") .. " (" .. ButtonState(I.config) .. ")", rp.repeatsHidden,
            rp.empty and (", empty message shown, source lines [" .. rp.sources .. "]") or ""))
        if ns.SelfCheckSeen then
            ns.SelfCheckSeen("ready to pull", string.format("%d shown, %d drawn, filter %s", rp.shown, rp.drawn, rp.filter:lower()))
            ns.SelfCheckSeen("ready to pull", "control strip: " .. rp.controls)
            if rp.bar then ns.SelfCheckSeen("ready to pull", "scrollbar shown") end
            ns.SelfCheckSeen("ready to pull", I.alphaDrawn and "red (Alpha) marker drawn with hover tip" or "red (Alpha) marker not placed")
            if rp.crests > 0 then ns.SelfCheckSeen("ready to pull", "class crests drawn") end
            if rp.empty then ns.SelfCheckSeen("ready to pull", "empty message with Source settings button") end
        end
    end
end

f:EnableMouseWheel(true)
f:SetScript("OnMouseWheel", function(_, delta)
    I.offset = math.max(0, I.offset - delta)
    I.Fill()
end)

function I.Show()
    f:Show()
    I.Fill()
end

function I.Hide()
    f:Hide()
end

ns.Listen("importStaged", function()
    if f:IsVisible() then I.Fill() end
    if P.view and P.view:IsVisible() and P.SyncTabs then UI.RefreshPlayersTab() end
end)
ns.Listen("setting", function(key)
    if type(key) == "string" and key:find("^import") and f:IsVisible() then I.Fill() end
end)
