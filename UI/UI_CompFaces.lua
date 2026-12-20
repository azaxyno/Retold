local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- NEW FACES (1.4 window, wave 3, package 3D): the letters, in the
-- Companions place (UI_CompPlace.lua). Left page: one row per waiting
-- letter (the wall's round ink face, who, where you met, the day), the
-- newest letter first, a red dot on one not opened yet this time, and
-- "Keep all N" at the foot.
-- Right page: the whole letter as the letters window shows it
-- (UI_LetterWindow.lua and UI_LetterStory.lua: the portrait, who they
-- are, why they wrote, the facts strip, the moments, a line they said,
-- the books; Keep in Company with the four stamps, Next letter), lent to
-- this page while it shows and dressed in parchment and ink (Build 4: no
-- red wax on the open book), and under it "Dismiss" (put aside for now,
-- right-click for its menu) and the real No in plain sight: "Never
-- suggest again". After a choice the row
-- leaves and the next letter opens. Opening them counts as read, as the
-- window did.
--   UI.OpenNewFaces(personKey)   the door (the away envelope and the desk's
--                                letters come here through UI.OpenLetters)
-- Nothing here is saved.
-- =========================================================
local C, LW = UI.compPlace, UI.letterWindow
local N, MUTED = TL.N, TL.MUTED
local P = UI.companions
local CF = { lent = false }
UI.compFaces = CF

CF.PAPER = { x = math.floor((TL.RIGHT.w - LW.PAPER_W) / 2), y = 6, h = 612 }

-- the letters, newest first: when each letter came (RetoldDB.metLetters.ready),
-- then the name; read only
local function CameAt(key)
    local l = type(RetoldDB) == "table" and type(RetoldDB.metLetters) == "table" and RetoldDB.metLetters.ready
    return type(l) == "table" and tonumber(l[key]) or 0
end
function CF.Sort(keys)
    table.sort(keys, function(a, b)
        local ta, tb = CameAt(a), CameAt(b)
        if ta ~= tb then return ta > tb end
        return tostring(a) < tostring(b)
    end)
end

function CF.Keys()
    local keys = ns.WaitingLetters()
    CF.Sort(keys)
    return keys
end

-- ---------------------------------------------------------
-- The letter, lent to the right page
-- ---------------------------------------------------------
CF.never = TL.WordLink(C.right, 200, 22, "Never suggest again", function() CF.Never() end)
CF.never:SetPoint("TOPRIGHT", C.right, "TOPLEFT", CF.PAPER.x + LW.PAPER_W, -(CF.PAPER.y + CF.PAPER.h + 10))
CF.never:Hide()
TL.WatchClick(CF.never, "new faces never")

-- Dismiss in parchment under the letter (the letter's own wax one hides
-- while the letter is lent)
CF.dismiss = LW.WaxButton(C.right, 96, 26)
CF.dismiss:SetText("Dismiss")
LW.PaperLook(CF.dismiss, true)
UI.BookFont(CF.dismiss.label, "strong", 14)
CF.dismiss:RegisterForClicks("LeftButtonUp", "RightButtonUp")
CF.dismiss:SetPoint("TOPLEFT", C.right, "TOPLEFT", CF.PAPER.x, -(CF.PAPER.y + CF.PAPER.h + 8))
CF.dismiss.tipTitle = "Dismiss"
CF.dismiss:SetScript("OnClick", function(self, button)
    if not CF.Current() then return end
    if button == "RightButton" then LW.PassMenu(self) else LW.Pass() end
end)
CF.dismiss:Hide()
TL.WatchClick(CF.dismiss, "new faces dismiss")
CF.never:ClearAllPoints()
CF.never:SetPoint("RIGHT", C.right, "TOPLEFT", CF.PAPER.x + LW.PAPER_W, -(CF.PAPER.y + CF.PAPER.h + 8 + 13))

-- (1.4 polish, noticed 893) "Next letter >" as the same parchment button,
-- beside Dismiss (the letter's own ink word hides while the letter is lent)
CF.next = LW.WaxButton(C.right, 118, 26)
CF.next:SetText("Next letter >")
LW.PaperLook(CF.next, true)
UI.BookFont(CF.next.label, "strong", 14)
CF.next:SetPoint("LEFT", CF.dismiss, "RIGHT", 8, 0)
CF.next.tipTitle = "Next letter"
CF.next:SetScript("OnClick", function() if CF.Current() then LW.Step(1) end end)
CF.next:Hide()
TL.WatchClick(CF.next, "new faces next")
function CF.NextLabel()
    local n = #(LW.keys or {})
    local word = (LW.at or 1) >= n and "First letter >" or "Next letter >"
    CF.next:SetText(word)
    local w = math.ceil(TL.Unbounded(CF.next.label) or 0) + 28
    CF.next:SetWidth(math.max(96, w))
    return word
end

-- the letter's own buttons in parchment while lent; red wax back on release
function CF.Dress(on)
    LW.PaperLook(LW.accept, on)
    if on then
        CF.acceptFont = CF.acceptFont or { LW.accept.label:GetFont() }
        UI.BookFont(LW.accept.label, "strong", 14)
    elseif CF.acceptFont and CF.acceptFont[1] then
        LW.accept.label:SetFont(CF.acceptFont[1], CF.acceptFont[2], CF.acceptFont[3])
    end
    LW.nextBtn:ClearAllPoints()
    LW.nextBtn:SetPoint("BOTTOMRIGHT", -20, 40)
    if on then LW.nextBtn:Hide() else CF.next:Hide() end
    LW.pass:SetShown(not on)
    CF.paperButtons = on and true or false
end

function CF.Lend()
    local paper = LW.paper
    if not CF.lent then
        CF.lent = true
        paper:SetParent(C.right)
        C.Lift(paper, C.Base(C.right))
        LW.Sort = CF.Sort
        LW.onFill = CF.AfterFill
        CF.Dress(true)
    end
    paper:ClearAllPoints()
    paper:SetPoint("TOPLEFT", C.right, "TOPLEFT", CF.PAPER.x, -CF.PAPER.y)
    paper:SetWidth(LW.PAPER_W)
    paper:SetHeight(CF.PAPER.h)
end

-- the letter goes back to its window (the old study's way to read letters)
function CF.Release()
    CF.read = nil
    CF.letterShown = false
    CF.never:Hide()
    CF.dismiss:Hide()
    CF.next:Hide()
    if not CF.lent then return end
    CF.lent = false
    LW.Sort, LW.onFill = nil, nil
    CF.Dress(false)
    local paper = LW.paper
    paper:SetParent(LW.frame)
    C.Lift(paper, C.Base(LW.frame))
    paper:ClearAllPoints()
    paper:SetPoint("TOPLEFT", LW.frame, "TOPLEFT", 16, -18)
    paper:SetPoint("BOTTOMLEFT", LW.frame, "BOTTOMLEFT", 16, 16)
    paper:SetWidth(LW.PAPER_W)
    paper:Show()
end

function CF.HideLetter()
    if CF.lent then LW.paper:Hide() end
    CF.never:Hide()
    CF.dismiss:Hide()
    CF.next:Hide()
    CF.letterShown = false
end

-- Draws the chosen letter (or the quiet line when none waits)
function CF.DrawLetter()
    CF.Lend()
    if not CF.read then
        -- (opening them counts as read, as the window did; stamps and the
        -- red dots start afresh)
        CF.read = true
        LW.seen, LW.stamped, LW.touched = {}, {}, {}
        LW.at, LW.offset = 1, 0
        pcall(ns.ReadLetters)
    end
    local keys = CF.Keys()
    local want = CF.want
    CF.want = nil
    if want then
        for i, k in ipairs(keys) do if k == want then LW.at = i end end
    end
    local n = LW.Fill()
    CF.Show(n)
end

function CF.Show(n)
    local any = (n or 0) > 0
    LW.paper:SetShown(any)
    CF.never:SetShown(any)
    CF.dismiss:SetShown(any)
    local more = any and #(LW.keys or {}) > 1
    CF.next:SetShown(more and true or false)
    if CF.lent then LW.pass:Hide() LW.nextBtn:Hide() end
    CF.letterShown = any
    if any then
        CF.never:SetWidth(math.max(60, math.floor(TL.Unbounded(CF.never.text) + 12)))
    end
    if more then
        local word = CF.NextLabel()
        if ns.SelfCheckSeen then
            ns.SelfCheckSeen("new faces look", string.format("next button parchment %dx%d, %s", math.floor((CF.next:GetWidth() or 0) + 0.5),
                math.floor((CF.next:GetHeight() or 0) + 0.5), CF.next.paperOn and "paper on" or "PAPER OFF"))
        end
        CF.nextWord = word
    end
end

-- after the letters window drew (a choice, the next letter): the rows follow
function CF.AfterFill(n)
    if not (CF.lent and C.Shown() and C.tab == "faces") then return end
    CF.Show(n)
    C.LayHead()
    CF.DrawRows()
end

function CF.Current() return LW.keys and LW.keys[LW.at] end

-- the No in plain sight (Dismiss puts aside for now)
function CF.Never()
    if not CF.Current() then return end
    LW.Pass(true)
end

function CF.Pick(key)
    for i, k in ipairs(LW.keys or {}) do
        if k == key then
            LW.at = i
            LW.Fill()
            return true
        end
    end
    return false
end

-- ---------------------------------------------------------
-- The rows, on the left page
-- ---------------------------------------------------------
local facts = {}
local function FillLetterRow(r, e)
    local f = facts[e.key]
    if f == nil then
        f = ns.LetterFacts and ns.LetterFacts(e.key) or false
        facts[e.key] = f
    end
    f = f or { key = e.key }
    local cf = ns.SafeStr(f.classFile)
    -- the wall's own round ink face (no monogram, no square class icon)
    local look = { race = tonumber(f.raceId) or tonumber(f.race), sex = tonumber(f.sex) }
    if not (look.race and look.sex) then look = ns.LookFromRuns and ns.LookFromRuns(e.key) or look end
    pcall(P.list.DrawFace, r, e.key, C.IsNear(e.key), look)
    local hex = cf and UI.ClassInk and UI.ClassInk(cf)
    r.name:SetText(hex and ("|cff" .. hex .. e.key .. "|r") or ("|cff2a1d15" .. e.key .. "|r"))
    local bits = {}
    local who = LW.WhoText(f)
    if who ~= "" then bits[#bits + 1] = who end
    local zone = (f.firstZone or "") ~= "" and f.firstZone or f.lastZone
    local day = C.Day(f.firstAt) or C.Day(f.lastAt)
    if zone and zone ~= "" then bits[#bits + 1] = "met in " .. zone end
    if day then bits[#bits + 1] = day end
    r.sub:SetText("|cff" .. MUTED .. table.concat(bits, ", ") .. "|r")
    r.pin:Hide()
    r.dot:SetShown(not (LW.seen and LW.seen[e.key]))
end

function CF.DrawRows()
    facts = {}
    local keys = (CF.lent and LW.keys) or CF.Keys()
    local entries = {}
    for _, k in ipairs(keys) do entries[#entries + 1] = { key = k, letter = true } end
    C.entries = entries
    local cur = CF.Current()
    C.LayRows(entries, FillLetterRow, cur)
    C.ShowQuiet(#entries == 0 and C.EMPTY.faces or nil)
    C.rowCount = #entries
    C.SetFoot(C.footA, #entries > 1 and ("Keep all " .. #entries) or nil, function() LW.AcceptAll() end)
end

-- ---------------------------------------------------------
-- The door
-- ---------------------------------------------------------
function UI.OpenNewFaces(personKey)
    return UI.OpenCompanionsPlace("faces", personKey)
end

-- (the old letters window, opened meanwhile by another way, takes its letter back)
LW.frame:HookScript("OnShow", function() if CF.lent then CF.Release() end end)

-- What the game really shows, for the self-check at logout
function CF.LogLooks()
    local n = #(LW.keys or {})
    local size = CF.letterShown and C.Px(LW.paper) or "none"
    local line = string.format("%d waiting, letter shown %s, %d moments", n, size, N(LW.shownMoments, 0))
    if ns.SelfCheckNote then ns.SelfCheckNote("new faces", line) end
    if ns.Debug then ns.Debug("ui", "new faces: " .. line) end
end
