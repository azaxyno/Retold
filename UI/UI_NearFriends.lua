local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Faces from the road (1.0): the near-friends on the Companions book's
-- right page (Features/People/NearFriends.lua says who; nothing here
-- decides it). Two views on the same ledger page (P.mode):
--   FACES    the empty "Their page": the people you met lately who are
--            not companions, letters first (a small wax dot), each with
--            Add, "Not this one" and one true line
--   PASSED   the people passed over, each with Bring back
-- The letters themselves open in their own window (UI_LetterWindow.lua,
-- the author 4 Dec); "LETTER" and "QUICK" open it. Every line
-- is worded here from plain facts: names, places, days and what you did
-- together; never how close someone came to a letter. A level shows
-- through ns.Say (in a Full RP telling it reads as a rank).
-- =========================================================
local P, A = UI.companions, UI.adventures
local N = { rows = {}, pageNo = 1, at = 1 }
P.near = N
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local WAX = { 0.50, 0.09, 0.07 }
N.BUTTON_ROW = 20    -- px: the row of the name and its Add / Not this one
N.ROW_H = 62         -- px: a face on the list (name row, two lines, a gap)
local NEAR_MODES = { FACES = true, PASSED = true }
P.NEAR_MODES = NEAR_MODES

local function Hex(c) return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local MUTED = Hex(UI.PAPER.muted)

-- ---------------------------------------------------------
-- The words (facts in, a reader's line out)
-- ---------------------------------------------------------
local function Cap(s) return s and (s:sub(1, 1):upper() .. s:sub(2)) or s end

local function LevelWords(n)
    n = tonumber(n)
    if not n or n <= 0 then return nil end
    if ns.FullRp and ns.FullRp() then return ns.Say("rank", n) end
    return ns.Say("level", n)
end

local function When(t)
    local a = ns.AgoText(t)
    if a == "yesterday" then return "last night" end
    return a
end

local function ClassWord(cf)
    if type(cf) ~= "string" or cf == "" then return nil end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cf]) or Cap(cf:lower())
end

-- 1.0: what someone did in a dungeon, in the book's words (never the
-- group finder's "tank", "healer" or "damage dealer")
N.PART = { TANK = "held the front", HEALER = "kept the party standing", DAMAGER = "fought beside you" }
function N.Part(role) return N.PART[role or ""] end
-- (and the role's small icon before it, the author 4 Dec: in a dungeon or a
-- raid any part; in the open world only a tank's or a healer's, as that
-- is the rare one there)
N.WORLD_PART = { TANK = true, HEALER = true }
function N.WorldPart(role) return N.WORLD_PART[role or ""] and N.PART[role] or nil end
function N.PartIcon(role)
    if not N.PART[role or ""] or not ns.RoleIconText then return "" end
    return ns.RoleIconText({ role = role }, 13)
end

local function Short(key) return key:match("^(%S+)") or key end

-- 1.0: a name in its class's ink on paper, after the class crest
local function Named(key, cf)
    if cf and cf ~= "" then return UI.ClassName(key, cf, 14) end
    return key
end
N.Named = Named

-- "Level 24 warrior. Held the front in the Deadmines, last night."
-- (1.0: the class, never a role word: "tank" and "damage dealer" are the
-- group finder's words, not the book's)
function N.RowLine(rec)
    if type(rec) ~= "table" then return "" end
    local lv, cw = LevelWords(rec.level), ClassWord(rec.classFile)
    cw = cw and cw:lower()
    local who = lv and (cw and (lv .. " " .. cw) or lv) or (cw and Cap(cw)) or nil
    local when = When(rec.last)
    local tail = when and (", " .. when) or ""
    local dungeons = type(rec.dungeons) == "table" and rec.dungeons or {}
    local place = rec.lastZone ~= "" and rec.lastZone or nil
    local line
    if (rec.runs or 0) > 0 and #dungeons > 0 then
        local d = dungeons[#dungeons]
        local part = N.Part(rec.role)
        line = part and (N.PartIcon(rec.role) .. Cap(part) .. " in " .. d) or ("Ran " .. d .. " with you")
    elseif (rec.gifts or 0) > 0 then line = "Left you a gift" .. (place and (" in " .. place) or "")
    elseif (rec.talks or 0) > 0 then line = "You talked a long while" .. (place and (" in " .. place) or "")
    elseif (rec.duels or 0) > 0 then line = "Crossed blades with you" .. (place and (" in " .. place) or "")
    elseif (rec.trades or 0) > 0 then line = "Traded with you" .. (place and (" in " .. place) or "")
    elseif (rec.crafts or 0) > 0 then line = "Crafted for you" .. (place and (" in " .. place) or "")
    elseif N.WorldPart(rec.role) and place then
        line = N.PartIcon(rec.role) .. Cap(N.WorldPart(rec.role)) .. " in " .. place
    else line = "Travelled with you" .. (place and (" in " .. place) or "") end
    return (who and (who .. ". ") or "") .. line .. tail .. "."
end

-- "Level 24 Orc Warrior."
function N.WhoLine(f)
    local bits = {}
    local lv = LevelWords(f.level)
    if lv then bits[#bits + 1] = lv end
    if (f.race or "") ~= "" then bits[#bits + 1] = f.race end
    local cw = ClassWord(f.classFile)
    if cw then bits[#bits + 1] = cw end
    local s = table.concat(bits, " ")
    return s ~= "" and (s .. ".") or ""
end

-- ---------------------------------------------------------
-- The page
-- ---------------------------------------------------------
local f = CreateFrame("Frame", nil, P.side)
f:SetAllPoints(P.side)
f:Hide()
N.frame = f
ns.WatchFrame(f, "faces from the road")

local function Line(template, parent)
    local fs = UI.BookTextFor(parent or f, "OVERLAY", template)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end

N.head = Line("GameFontNormalLarge")
N.head:SetPoint("TOPLEFT", 0, -2)
N.head:SetPoint("RIGHT", f, "RIGHT", -40, 0)
N.head:SetWordWrap(false)
N.sub = Line("GameFontHighlightSmall")
N.sub:SetPoint("TOPLEFT", N.head, "BOTTOMLEFT", 0, -4)
N.sub:SetPoint("RIGHT", f, "RIGHT", 0, 0)
N.rule = f:CreateTexture(nil, "ARTWORK")
N.rule:SetTexture(UI.SOLID_TEX)
N.rule:SetVertexColor(0.36, 0.23, 0.10, 0.45)
N.rule:SetHeight(1)

-- back to the faces (from the passed over)
N.back = A.Link(f, "< Back", function() N.Open("FACES") end)

-- the foot: the pager and the links
N.prev = A.Link(f, "<", function() N.pageNo = N.pageNo - 1 N.Fill() end)
N.next = A.Link(f, ">", function() N.pageNo = N.pageNo + 1 N.Fill() end)
N.pageText = Line("GameFontHighlightSmall")
N.footA = A.Link(f, "", nil)
N.footB = A.Link(f, "", nil)
N.footC = A.Link(f, "", nil)

-- A row of the list: the wax dot, the name, Add, Not this one, one line
local function Row(i)
    local r = N.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, f)
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetTexture(CIRCLE)
    r.dot:SetVertexColor(WAX[1], WAX[2], WAX[3], 0.95)
    r.dot:SetSize(8, 8)
    r.dot:SetPoint("TOPLEFT", 0, -4)
    r.name = Line("GameFontNormal", r)
    r.name:SetPoint("TOPLEFT", 12, -2)
    r.name:SetWordWrap(false)
    -- (1.0: the line starts under the buttons' row, so Add and Not this
    -- one never stand on it; two lines at most)
    r.line = Line("GameFontHighlightSmall", r)
    r.line:SetPoint("TOPLEFT", 12, -(N.BUTTON_ROW + 2))
    r.line:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    if r.line.SetMaxLines then pcall(r.line.SetMaxLines, r.line, 2) end
    -- under the mouse: who they are (UI_FaceCard.lua)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self) if N.ShowFace and self.key then N.ShowFace(self, self.key) end end)
    r:SetScript("OnLeave", function() if N.HideFace then N.HideFace() end end)
    -- (1.1.0: a right-click on a face offers Never suggest again)
    r:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" and self.passKey then N.PassMenu(self, self.passKey) end
    end)
    r.b = A.Link(r, "Not this one", nil)
    r.b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.b.tipTitle = "|cffffd100Not this one|r"
    r.b.tipText = "Put aside for now. Right-click to never suggest again."
    r.b:SetPoint("TOPRIGHT", 0, 0)
    r.a = A.Link(r, "Add", nil)
    r.a:SetPoint("RIGHT", r.b, "LEFT", -10, 0)
    r.name:SetPoint("RIGHT", r.a, "LEFT", -6, 0)
    r.rule = r:CreateTexture(nil, "ARTWORK")
    r.rule:SetTexture(UI.SOLID_TEX)
    r.rule:SetVertexColor(0.36, 0.23, 0.10, 0.25)
    r.rule:SetHeight(1)
    r.rule:SetPoint("BOTTOMLEFT", 0, 0)
    r.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    N.rows[i] = r
    return r
end

local function Relabel(b, text, onClick)
    A.Relabel(b, text)
    b:SetScript("OnClick", onClick)
    b:Show()
end

local function HideAll()
    for _, r in ipairs(N.rows) do r:Hide() end
    for _, x in ipairs({ N.back, N.prev, N.next, N.pageText, N.footA, N.footB, N.footC }) do x:Hide() end
end

-- What a list shows: { { key, rec, letter, line, a = { label, fn }, b = { label, fn } } }
local function Entries(mode)
    local out = {}
    if mode == "PASSED" then
        for _, p in ipairs(ns.PassedOver()) do
            local rec = ns.MetRecord(p.key)
            local when = When(p.at)
            out[#out + 1] = { key = p.key, rec = rec,
                line = (p.never and "Never to be suggested, since" or "Put aside") .. (when and (" " .. when) or "") .. ".",
                a = { "Bring back", function() ns.BringBack(p.key) N.Fill() end } }
        end
        return out
    end
    for _, nf in ipairs(ns.NearFriends()) do
        out[#out + 1] = { key = nf.key, rec = nf.rec, letter = nf.letter, line = N.RowLine(nf.rec),
            a = { "Add", function() N.Hang(nf.key) end },
            pass = nf.key,
            b = { "Not this one", function(self, button)
                if button == "RightButton" then N.PassMenu(self, nf.key) else N.Pass(nf.key) end
            end } }
    end
    return out
end
N.Entries = Entries

-- ---------------------------------------------------------
-- Doing
-- ---------------------------------------------------------
function N.Hang(key)
    local k = ns.HangPortrait(key)
    if k then UI.SetStatus(k .. "'s portrait hangs on your wall.", "good") end
    UI.RefreshPlayersTab()
end

function N.Pass(key)
    ns.PassOver(key)
    UI.SetStatus(Short(key) .. " is put aside for now. Passed over brings them back.", "good")
    UI.RefreshPlayersTab()
end

function N.Never(key)
    ns.NeverSuggest(key)
    UI.SetStatus(Short(key) .. " will never be suggested again. Passed over brings them back.", "good")
    UI.RefreshPlayersTab()
end

-- The right-click on a face or its Not this one
function N.PassMenu(anchor, key)
    if not (UI.OpenMenu and key) then return end
    UI.OpenMenu(anchor, {
        { text = Short(key), head = true },
        { text = "Not this one", fn = function() N.Pass(key) end,
          tip = "Put aside for now. More evenings together, or a new meeting a month on, may bring them back." },
        { text = "Never suggest again", fn = function() N.Never(key) end,
          tip = "They are never suggested again. Options > Companions & People brings them back." },
        { text = "Forget this person", fn = function() N.ForgetAsk(anchor, key) end },
    }, { width = 200, right = true })
end

-- Forgetting asks first, with a real No (closing or Escape is a No)
function N.ForgetAsk(anchor, key)
    if not (UI.OpenMenu and key) then return end
    UI.OpenMenu(anchor, {
        { text = "Forget " .. Short(key) .. "?", head = true },
        { text = "Yes, forget them", fn = function() N.Forget(key) end,
          tip = "Their record and every line of theirs in your volumes go. Nothing else changes." },
        { text = "No, keep them", fn = function() end },
    }, { width = 200, right = true })
end

function N.Forget(key)
    local name = Short(key)
    if ns.ForgetPerson(key) then
        UI.SetStatus(name .. " is forgotten.", "good")
    end
    UI.RefreshPlayersTab()
end

-- Opens a view on the right page (the leaf opens first when it is shut);
-- "LETTER" and "QUICK" open the letters window
function N.Open(mode)
    if mode == "LETTER" or mode == "QUICK" then
        if #(ns.WaitingLetters()) > 0 and UI.letterWindow then return UI.letterWindow.Open() end
        mode = "FACES"
    end
    N.pageNo = 1
    P.mode = mode
    ns.state.selectedPlayerKey = nil
    if P.hosted then
        -- (1.4: the Companions place holds the right page: it opens there)
        UI.RefreshPlayersTab()
    elseif ns.state.section ~= "PLAYERS" or not UI.frame:IsShown() then
        P.openAs = mode
        if not UI.frame:IsShown() and Retold_Open then Retold_Open() end
        UI.ShowSection("PLAYERS")
    else
        UI.RefreshPlayersTab()
    end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "faces from the road: " .. mode:lower()) end
end

-- (the letters on the book, and the reminder's Open, open the letters
-- window: UI.OpenLetters, UI_LetterWindow.lua)
ns.Listen("openLetters", function() if UI.OpenLetters then UI.OpenLetters() end end)

-- Is there anyone for the empty page?
function N.Any() return #(ns.NearFriends()) > 0 end

-- ---------------------------------------------------------
-- Drawing the page
-- ---------------------------------------------------------
local function PlaceTop(title, sub)
    N.head:SetText(UI.HeadText(title))
    N.sub:SetText(sub and ("|cff" .. MUTED .. sub .. "|r") or "")
    N.rule:ClearAllPoints()
    N.rule:SetPoint("TOPLEFT", sub and N.sub or N.head, "BOTTOMLEFT", 0, -8)
    N.rule:SetPoint("RIGHT", f, "RIGHT", 0, 0)
end

local function ShowList(mode)
    local W, H = f:GetWidth() or 0, f:GetHeight() or 0
    if W < 60 or H < 60 then W, H = 320, 380 end
    local list = Entries(mode)
    local letters = #(ns.WaitingLetters())
    local passed = #ns.PassedOver()
    if mode == "FACES" then
        local any = next(RetoldDB.players) ~= nil
        PlaceTop("Faces from the road", any and "Pick a portrait to read their page, or add someone you travelled with lately."
            or "Nobody hangs on your wall yet. Add someone you travelled with lately to hang their portrait.")
    else
        PlaceTop("Passed over", "People you said no to. Bring one back and they can write again.")
        N.back:Show()
    end
    N.back:ClearAllPoints()
    N.back:SetPoint("TOPRIGHT", 0, -2)
    local top = math.floor((f:GetTop() or 0) - (N.rule:GetTop() or 0)) + 8
    if top < 40 or top > 140 then top = 70 end
    local rowW = W
    local rowH = N.ROW_H
    local foot = 30
    local per = math.max(3, math.min(7, math.floor((H - top - foot) / rowH)))
    local pages = math.max(1, math.ceil(#list / per))
    N.pageNo = math.max(1, math.min(pages, N.pageNo))
    local first = (N.pageNo - 1) * per
    for i = 1, per do
        local e = list[first + i]
        local r = Row(i)
        if e then
            r:ClearAllPoints()
            r:SetSize(rowW, rowH - 4)
            r:SetPoint("TOPLEFT", 0, -(top + (i - 1) * rowH))
            local cf = e.rec and e.rec.classFile or nil
            r.key = e.key
            r.passKey = e.pass
            r.name:SetText(Named(e.key, cf))
            r.line:SetText("|cff" .. MUTED .. (e.line or "") .. "|r")
            r.dot:SetShown(e.letter and true or false)
            Relabel(r.a, e.a[1], e.a[2])
            if e.b then Relabel(r.b, e.b[1], e.b[2]) else r.b:Hide() end
            r.a:ClearAllPoints()
            if e.b then r.a:SetPoint("RIGHT", r.b, "LEFT", -10, 0) else r.a:SetPoint("TOPRIGHT", 0, 0) end
            r:Show()
        else
            r:Hide()
        end
    end
    for i = per + 1, #N.rows do N.rows[i]:Hide() end
    -- the foot: the pager on the right, the links on the left
    if pages > 1 then
        N.pageText:SetText("|cff" .. MUTED .. N.pageNo .. " / " .. pages .. "|r")
        N.next:ClearAllPoints()
        N.next:SetPoint("BOTTOMRIGHT", 0, 4)
        N.pageText:ClearAllPoints()
        N.pageText:SetPoint("RIGHT", N.next, "LEFT", -6, 0)
        N.prev:ClearAllPoints()
        N.prev:SetPoint("RIGHT", N.pageText, "LEFT", -6, 0)
        N.pageText:Show()
        N.prev:SetShown(N.pageNo > 1)
        N.next:SetShown(N.pageNo < pages)
    end
    local links = {}
    if mode == "FACES" then
        if letters > 0 then
            links[#links + 1] = { "Read the letters (" .. letters .. ")", function() UI.OpenLetters() end }
        end
        if passed > 0 then links[#links + 1] = { "Passed over (" .. passed .. ")", function() N.Open("PASSED") end } end
    elseif mode == "PASSED" and passed > 1 then
        links[#links + 1] = { "Bring them all back", function() ns.BringBack() N.Fill() end }
    end
    local prev
    for i, b in ipairs({ N.footA, N.footB, N.footC }) do
        local l = links[i]
        if l then
            Relabel(b, l[1], l[2])
            b:ClearAllPoints()
            if prev then b:SetPoint("LEFT", prev, "RIGHT", 14, 0) else b:SetPoint("BOTTOMLEFT", 0, 4) end
            prev = b
        end
    end
    if #list == 0 then
        N.sub:SetText("|cff" .. MUTED .. ((mode == "PASSED") and "Nobody is passed over." or "Nobody is waiting.") .. "|r")
    end
    return #list
end

-- Fills the page for P.mode
function N.Fill()
    HideAll()
    local mode = P.mode
    if not NEAR_MODES[mode] then return end
    local n = ShowList(mode)
    local note = mode .. " " .. tostring(n)
    if note ~= N.note then
        N.note = note
        ns.Debug("ui", "companions page: " .. mode:lower() .. ", " .. tostring(n) .. " shown")
    end
end

function N.Show()
    f:Show()
    N.Fill()
end

function N.Hide()
    f:Hide()
    if N.HideFace then N.HideFace() end
end

ns.Listen("lettersChanged", function()
    if f:IsVisible() then N.Fill() end
end)
ns.Listen("metChanged", function()
    if f:IsVisible() then N.Fill() end
end)
