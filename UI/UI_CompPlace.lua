local ADDON_NAME, ns = ...
local UI = ns.UI
local TL = UI.tale

-- =========================================================
-- THE COMPANIONS PLACE (1.4 window; wave 3, package 3D; Build 4): the
-- old two-page Companions book on the 1.4 open book (UI.spread host
-- "companions", rail key "companions"), one open book with no ribbon and
-- no close of its own.
--   Row 1, on the cream head strip (y 52 to 80): three ink words, My
--   Company | New Faces (N) | Everyone Met, the chosen one crimson and
--   underlined, and at the right "Import from addons" (today's Ready to
--   Pull, UI_CompanionImport.lua, on the right page), shown when today's
--   bookmark would be (an addon it reads is on, or somebody waits).
--   My Company    left page: the old portrait wall itself (P.wall,
--                 UI_CompanionWall.lua), LENT here the way its right page
--                 is: portrait cards (3D while near, else the sepia ink
--                 drawing of their race), the round class badge, pins
--                 first, the teal frame, Large | Small | List, Sort,
--                 search, "Add the whole party" and "Add someone", the
--                 right-click menu. Its second row and its fit to the
--                 page are UI_CompanionWallFit.lua. Right page: the
--                 chosen person's page (UI_CompanionPage.lua), lent.
--   New Faces (N) the letters (UI_CompFaces.lua). N equals the rail's seal
--                 (ns.UnreadCounts().companions). Passers-by are never
--                 here (Features/People), only in Everyone Met.
--   Everyone Met  the same wall with the faces from the road after the
--                 people you keep; the picker adds "From the road". A
--                 face not kept shows a short card with "Keep as
--                 companion" on the right page.
-- A person near you now: every unit read passes ns.SafeStr / ns.SafeNum /
-- ns.SafeBool, and a unit the game hides (a secret name or class, in an
-- instance or a restricted party) is skipped quietly and only counted.
-- The old Companions window and the letters window stay for the old
-- study: the wall, the right page and the letter are lent to this place
-- while it shows and given back when it hides.
--   UI.OpenCompanionsPlace(tabKey, personKey)   "company" | "faces" | "met"
--   UI.OpenNewFaces(personKey)                  (UI_CompFaces.lua)
-- A book opened from a person's Shared chronicle comes back here, to the
-- same tab and person (TL.ReturnTo, UI_TaleDesk.lua). Nothing here is saved.
-- =========================================================
local S, P = UI.spread, UI.companions
local WF = P.fit
local C = { tab = "company", sel = {}, pageNo = { faces = 1 }, rows = {} }
UI.compPlace = C

C.KEY = "companions"
C.TABS = {
    { key = "company", word = "My Company" },
    { key = "faces", word = "New Faces" },
    { key = "met", word = "Everyone Met" },
}
C.ALIASES = { company = "company", mine = "company", kept = "company", faces = "faces", newfaces = "faces",
    letters = "faces", ["new faces"] = "faces", met = "met", everyone = "met", ["everyone met"] = "met" }
-- the New Faces rows: the wall's own row pieces, this tall, under a head gap
C.ROW = { h = 46, face = 34, pad = 10 }
C.TOP = 12
C.FOOT = 44
C.MARK = { 0.10, 0.42, 0.40 }   -- the Nearby mark, a deep teal ink
C.EMPTY = {
    faces = "No one waits to be remembered.",
}

local N = TL.N
local MUTED = TL.MUTED
local function Hex(c) return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local function Low(s) return tostring(s or ""):lower() end

-- ---------------------------------------------------------
-- The host and its two pages
-- ---------------------------------------------------------
local host = S.Host(C.KEY)
C.host = host

local function PageFrame(rect, name)
    local p = CreateFrame("Frame", nil, host)
    p:SetPoint("TOPLEFT", host, "TOPLEFT", rect.x, -rect.y)
    p:SetSize(rect.w, TL.RIGHT.h)
    ns.WatchFrame(p, name)
    return p
end
C.left = PageFrame(TL.LEFT, "companions place left")
C.right = PageFrame(TL.RIGHT, "companions place right")

-- (a lent frame is moved to stand above the book's canvas, with all it
-- holds: every level shifts by the same step, so what stood above what
-- inside it still does)
-- (every level is read first and set after, parents before children: a
-- client that moves children along with their parent ends the same)
local function Gather(frame, out, depth)
    if not frame or depth > 14 then return end
    out[#out + 1] = { frame, N(frame:GetFrameLevel(), 0) }
    if not frame.GetChildren then return end
    for _, k in ipairs({ frame:GetChildren() }) do
        if type(k) == "table" then Gather(k, out, depth + 1) end
    end
end
function C.Lift(frame, base)
    if not frame then return end
    local delta = base - N(frame:GetFrameLevel(), 0)
    if delta == 0 then return end
    local all = {}
    Gather(frame, all, 0)
    for _, e in ipairs(all) do pcall(e[1].SetFrameLevel, e[1], math.max(0, e[2] + delta)) end
end
function C.Base(frame) return (N(frame:GetFrameLevel(), 0)) + 2 end

-- ---------------------------------------------------------
-- Row 1: three ink words on the head strip, and the import link
-- ---------------------------------------------------------
local head = CreateFrame("Frame", nil, host)
head:SetPoint("TOPLEFT", host, "TOPLEFT", TL.LEFT.x, -TL.HEADSTRIP.y)
head:SetSize(TL.HEAD_W, TL.HEADSTRIP.h)
C.head = head
C.tabBtns = {}
for i, def in ipairs(C.TABS) do
    local b = TL.TabButton(head, def.word, nil, "ink")
    -- (no hover words on navigation: the tab names itself)
    b:SetScript("OnEnter", nil)
    b:SetScript("OnLeave", nil)
    b:SetScript("OnClick", function() C.SetTab(def.key) end)
    b.tabKey = def.key
    C.tabBtns[i] = b
    TL.WatchClick(b, "companions tab " .. def.key)
end
C.importLink = TL.WordLink(head, 190, TL.HEADSTRIP.h, "Import from addons", function() C.OpenImport() end)
C.importLink:SetPoint("RIGHT", head, "RIGHT", 0, 0)
TL.WatchClick(C.importLink, "companions import")

-- the waiting letters: the same count as the rail's seal
function C.Waiting()
    local ok, u = pcall(ns.UnreadCounts)
    return ok and type(u) == "table" and tonumber(u.companions) or 0
end

-- (the font wall: everything read on Companions is Cinzel or Crimson Pro;
-- the reader's ink tab is made in the engraved face, so its words are set
-- again in Cinzel and the tab measured again)
function C.LayHead()
    local x, gap = 0, TL.INK_TAB.gap
    local n = C.Waiting()
    for _, b in ipairs(C.tabBtns) do
        if b.tabKey == "faces" then b.label = n > 0 and ("New Faces (" .. n .. ")") or "New Faces" end
        b.Refresh()
        TL.Font(b.text, "label", b.fontSize)
        b.SetActive(b.tabKey == C.tab)
        b:ClearAllPoints()
        b:SetPoint("LEFT", head, "LEFT", x, 0)
        x = x + N(b:GetWidth(), 120) + gap
    end
    local avail = P.import and P.import.Available and P.import.Available() or false
    C.importLink:SetShown(avail and true or false)
end

-- ---------------------------------------------------------
-- New Faces' left page: the wall's own rows, a pager, "Keep all N"
-- ---------------------------------------------------------
local L = C.left
C.quiet = TL.Text(L, "italic", 15, "CENTER")
C.quiet:SetPoint("TOP", L, "TOP", 0, -C.TOP - 60)
C.quiet:SetWidth(TL.LEFT.w - 60)
C.quiet:Hide()

-- a row: the list's round ink face, the name in class ink and a line under it
local function NewRow(i)
    local r = P.list.NewRow()
    r:SetParent(L)
    r:ClearAllPoints()
    r:SetSize(TL.LEFT.w - 2 * C.ROW.pad, C.ROW.h - 4)
    r:SetPoint("TOPLEFT", L, "TOPLEFT", C.ROW.pad, -(C.TOP + (i - 1) * C.ROW.h))
    r.ring:SetSize(C.ROW.face, C.ROW.face)
    r.paper:SetSize(C.ROW.face - 3, C.ROW.face - 3)
    r.face:SetSize(C.ROW.face - 3, C.ROW.face - 3)
    r.ring:ClearAllPoints()
    r.ring:SetPoint("LEFT", r, "LEFT", 6, 0)
    r.sub = r.epithet
    UI.BookFont(r.name, "label", 13)
    UI.BookFont(r.epithet, "italic", 14)
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", r, "LEFT", 6 + C.ROW.face + 10, 7)
    r.name:SetWidth(TL.LEFT.w - 2 * C.ROW.pad - C.ROW.face - 40)
    r.epithet:ClearAllPoints()
    r.epithet:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.epithet:SetWidth(TL.LEFT.w - 2 * C.ROW.pad - C.ROW.face - 30)
    r.fact:Hide()
    r.dot = r:CreateTexture(nil, "OVERLAY")
    r.dot:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    r.dot:SetVertexColor(0.56, 0.12, 0.10, 1)
    r.dot:SetSize(8, 8)
    r.dot:SetPoint("TOPLEFT", r.ring, "TOPRIGHT", -4, 0)
    r.dot:Hide()
    r.pin:Hide()
    r.Look = function(self) self.wash:SetShown((self.over or self.on) and true or false) end
    r:SetScript("OnEnter", function(self) self.over = true self:Look() end)
    r:SetScript("OnLeave", function(self) self.over = nil self:Look() end)
    r:SetScript("OnClick", function(self) if self.key and UI.compFaces then UI.compFaces.Pick(self.key) end end)
    if i == 1 then TL.WatchClick(r, "companions row 1") end
    return r
end
function C.Row(i)
    C.rows[i] = C.rows[i] or NewRow(i)
    return C.rows[i]
end
function C.PerPage() return math.max(1, math.floor((TL.RIGHT.h - C.TOP - C.FOOT) / C.ROW.h)) end

-- the pager at the foot: arrows and "2 of 5"
C.prev = TL.WordLink(L, 34, 22, "<", function() C.Turn(-1) end)
C.next = TL.WordLink(L, 34, 22, ">", function() C.Turn(1) end)
C.pageText = TL.Text(L, "body", 13, "CENTER")
C.pageText:SetPoint("BOTTOM", L, "BOTTOM", 0, 14)
C.prev:SetPoint("RIGHT", C.pageText, "LEFT", -6, 0)
C.next:SetPoint("LEFT", C.pageText, "RIGHT", 6, 0)
-- the foot link (New Faces: Keep all N)
C.footA = TL.WordLink(L, 170, 22, "", nil)
C.footA:SetPoint("BOTTOMLEFT", L, "BOTTOMLEFT", C.ROW.pad, 12)

function C.Turn(d)
    C.pageNo.faces = (C.pageNo.faces or 1) + d
    if UI.compFaces then UI.compFaces.DrawRows() end
end

local function SetFoot(link, label, fn)
    if not label then link:Hide() return end
    link.SetLabel(label)
    link:SetScript("OnClick", fn)
    link:SetWidth(math.max(60, math.floor(TL.Unbounded(link.text) + 12)))
    link:Show()
end
C.SetFoot = SetFoot

function C.HideRows()
    for _, r in ipairs(C.rows) do r.key, r.entry, r.on = nil, nil, false r.wash:Hide() r:Hide() end
end

-- entries: { { key, ... } }; fill(row, entry) words a row; returns the page's first index
function C.LayRows(entries, fill, selKey)
    local per = C.PerPage()
    local pages = math.max(1, math.ceil(#entries / per))
    local pn = C.pageNo.faces or 1
    if C.reveal then
        for i, e in ipairs(entries) do if e.key == C.reveal then pn = math.ceil(i / per) end end
        C.reveal = nil
    end
    pn = math.max(1, math.min(pages, pn))
    C.pageNo.faces = pn
    C.HideRows()
    local first = (pn - 1) * per
    for i = 1, per do
        local e = entries[first + i]
        if not e then break end
        local r = C.Row(i)
        r.entry, r.key = e, e.key
        fill(r, e)
        r.on = selKey ~= nil and e.key == selKey
        r:Look()
        r:Show()
    end
    local many = pages > 1
    C.pageText:SetText(many and ("|cff" .. MUTED .. pn .. " of " .. pages .. "|r") or "")
    C.pageText:SetShown(many)
    C.prev:SetShown(many and pn > 1)
    C.next:SetShown(many and pn < pages)
    return first
end

function C.ShowQuiet(words)
    C.quiet:SetText(words and ("|cff" .. MUTED .. words .. "|r") or "")
    C.quiet:SetShown(words ~= nil)
end

-- ---------------------------------------------------------
-- Who is near you now (the teal frame on the wall)
-- ---------------------------------------------------------
-- Every unit is read through the guards; a unit whose name, class or
-- presence the game keeps secret is skipped and counted, never compared.
C.nearby = { set = {}, marks = 0, skipped = 0 }
local NEAR_EVENTS = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED", "GROUP_ROSTER_UPDATE" }

local function ReadUnit(u)
    local ok, ex = pcall(UnitExists, u)
    if not ok then return nil, true end
    if ex == nil or ex == false then return nil, false end
    if ns.SafeBool(ex) == nil then return nil, true end
    if UnitIsPlayer then
        local okP, isP = pcall(UnitIsPlayer, u)
        local pl = okP and ns.SafeBool(isP)
        if pl == nil then return nil, true end
        if pl == false then return nil, false end
    end
    if UnitIsVisible then
        local okV, vis = pcall(UnitIsVisible, u)
        local v = okV and ns.SafeBool(vis)
        if v == nil then return nil, true end
        if v == false then return nil, false end
    end
    local full
    if UnitFullName then
        local okF, raw = pcall(UnitFullName, u)
        full = okF and ns.SafeStr(raw) or nil
    end
    local okN, rawShort = pcall(UnitName, u)
    local short = okN and ns.SafeStr(rawShort) or nil
    if not short and not full then return nil, true end
    -- (the class is read only to know it is no secret; it is never kept)
    if UnitClass then
        local okC, _, token = pcall(UnitClass, u)
        if not okC or (token ~= nil and ns.SafeStr(token) == nil) then return nil, true end
    end
    local name = full or short
    if ns.StripRealm then
        local okR, n = pcall(ns.StripRealm, name)
        name = okR and type(n) == "string" and n or name
    end
    if ns.StripHonorRank then
        local okH, n = pcall(ns.StripHonorRank, name)
        name = okH and type(n) == "string" and n or name
    end
    return name, false
end
C.ReadUnit = ReadUnit

function C.ReadNearby()
    local set, skipped, seen = {}, 0, {}
    local function Try(u)
        if seen[u] then return end
        seen[u] = true
        local name, hidden = ReadUnit(u)
        if hidden then skipped = skipped + 1 return end
        if name and name ~= "" then
            set[Low(name)] = true
            -- (a companion is kept under their full name; the game may give only the first)
            local k = ns.CompanionByName and ns.CompanionByName(name)
            if k then set[Low(k)] = true end
        end
    end
    for _, u in ipairs({ "target", "mouseover", "focus" }) do Try(u) end
    if ns.ForEachGroupUnit then pcall(ns.ForEachGroupUnit, Try) end
    for i = 1, 40 do Try("nameplate" .. i) end
    C.nearby.set, C.nearby.skipped = set, skipped
    C.nearby.dirty = false
    return set, skipped
end
function C.IsNear(key)
    if C.nearby.dirty ~= false then C.ReadNearby() end
    return key ~= nil and C.nearby.set[Low(key)] == true
end
ns.On(NEAR_EVENTS, function() C.nearby.dirty = true end)

-- how many near people the wall marks now (for the self-check)
function C.SyncMarks()
    if C.nearby.dirty ~= false then pcall(C.ReadNearby) end
    local n = 0
    for _, c in ipairs(P.cells) do if c:IsShown() and c.near then n = n + 1 end end
    for _, r in ipairs(P.list and P.list.rows or {}) do if r:IsShown() and r.near then n = n + 1 end end
    C.nearby.marks = n
    return n
end

-- ---------------------------------------------------------
-- The left page
-- ---------------------------------------------------------
-- the wall lent to the left page (My Company, Everyone Met)
function C.HostWall()
    P.HostWall(C.left, C.Base(C.left))
    C.HideRows()
    C.quiet:Hide()
    C.footA:Hide()
    C.pageText:Hide()
    C.prev:Hide()
    C.next:Hide()
end

function C.DrawList()
    if not C.Shown() then return end
    if C.tab == "faces" then
        if P.wallHost then P.wall:Hide() end
        if UI.compFaces then UI.compFaces.DrawRows() end
        return
    end
    C.HostWall()
    -- "From the road" is offered on Everyone Met only: nobody kept is a face from the road
    if C.tab == "company" and P.TabOf() == "ROAD" then ns.state.companionTab = "ALL" end
    local keys = P.Sorted()
    -- the chosen one stays chosen; else the first on the wall
    local sel = C.sel[C.tab]
    local found = false
    for _, k in ipairs(keys) do if k == sel then found = true end end
    if not found and P.mode ~= "EDIT" and P.mode ~= "IMPORT" then
        sel = keys[1]
        C.sel[C.tab] = sel
    end
    P.pickedKey = sel
    P.reveal = sel
    if P.mode ~= "EDIT" and P.mode ~= "IMPORT" then
        P.mode = "PAGE"
        ns.state.selectedPlayerKey = sel and RetoldDB.players[sel] and sel or nil
    end
    C.rowCount = #keys
    -- (the wall draws itself and its right page, then asks C.AfterWall)
    UI.RefreshPlayersTab()
end

-- ---------------------------------------------------------
-- The right page
-- ---------------------------------------------------------
-- today's right page of the Companions window, lent while the place shows
function C.HostSide()
    if not P.side then return end
    if P.hosted ~= C.right then
        P.side:SetParent(C.right)
        P.hosted = C.right
        C.Lift(P.side, C.Base(C.right))
    end
    P.side:ClearAllPoints()
    P.side:SetAllPoints(C.right)
    P.side:Show()
end

function C.ReleaseSide()
    if P.hosted == nil then return end
    P.hosted = nil
    P.side:SetParent(P.view)
    C.Lift(P.side, C.Base(P.view))
    P.side:Show()
    if P.mode == "EDIT" or P.mode == "IMPORT" then P.mode = "PAGE" end
    P.PlacePages()
end

-- the short card for someone not kept
local card = CreateFrame("Frame", nil, C.right)
card:SetAllPoints(C.right)
card:Hide()
C.card = card
ns.WatchFrame(card, "companions place card")
card.name = TL.Text(card, "label", 20)
card.name:SetPoint("TOPLEFT", card, "TOPLEFT", 30, -24)
card.name:SetPoint("RIGHT", card, "RIGHT", -30, 0)
card.who = TL.Text(card, "body", 15)
card.who:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -8)
card.who:SetPoint("RIGHT", card, "RIGHT", -30, 0)
card.lines = TL.Text(card, "body", 15)
card.lines:SetPoint("TOPLEFT", card.who, "BOTTOMLEFT", 0, -16)
card.lines:SetPoint("RIGHT", card, "RIGHT", -30, 0)
card.lines:SetSpacing(4)
card.keep = UI.letterWindow.WaxButton(card, 200, 32)
UI.letterWindow.PaperLook(card.keep, true)
card.keep:SetText("Keep as companion")
card.keep:SetPoint("TOPLEFT", card.lines, "BOTTOMLEFT", 0, -22)
card.keep:SetScript("OnClick", function() C.KeepShown() end)
TL.WatchClick(card.keep, "companions keep as companion")
card.letter = TL.WordLink(card, 200, 22, "Read their letter", function() UI.OpenNewFaces(card.key) end)
card.letter:SetPoint("TOPLEFT", card.keep, "BOTTOMLEFT", 0, -14)

local function Day(t)
    t = tonumber(t)
    if not t or t <= 0 or not date then return nil end
    return tostring(tonumber(date("%d", t))) .. " " .. date("%B", t)
end
C.Day = Day

function C.ShowCard(entry)
    local key = entry.key
    local f = ns.LetterFacts and ns.LetterFacts(key) or { key = key }
    card.key = key
    local cf = ns.SafeStr(f and f.classFile)
    local hex = cf and UI.ClassInk and UI.ClassInk(cf)
    card.name:SetText(hex and ("|cff" .. hex .. key .. "|r") or key)
    local who = UI.letterWindow.WhoText(f or {})
    card.who:SetText("|cff" .. MUTED .. (who ~= "" and who or "Met on the road") .. "|r")
    local lines = {}
    if f and (f.firstZone or "") ~= "" then
        lines[#lines + 1] = "First met in " .. f.firstZone .. (Day(f.firstAt) and (", " .. Day(f.firstAt)) or "") .. "."
    end
    if f and (f.lastZone or "") ~= "" and (tonumber(f.lastAt) or 0) ~= (tonumber(f.firstAt) or 0) then
        lines[#lines + 1] = "Last seen in " .. f.lastZone .. (Day(f.lastAt) and (", " .. Day(f.lastAt)) or "") .. "."
    end
    if C.IsNear(key) then lines[#lines + 1] = "|cff" .. Hex(C.MARK) .. "Near you now.|r" end
    lines[#lines + 1] = "|cff" .. MUTED .. "Not one of your companions yet.|r"
    card.lines:SetText(table.concat(lines, "\n"))
    card.keep:Show()
    card.letter:SetShown(entry.letter and true or false)
    card.letter:SetWidth(math.max(80, math.floor(TL.Unbounded(card.letter.text) + 12)))
    card:Show()
end

function C.KeepShown()
    local key = card.key
    if not key then return end
    local k = ns.HangPortrait and ns.HangPortrait(key)
    if not k then return end
    if UI.SetStatus then UI.SetStatus(k .. " is one of your companions now.", "good") end
    C.sel.met = k
    C.Refresh()
end

-- (the font wall on the lent right page: what the old page wrote in the
-- game's faces is set in the book's, while it is here; given back after)
local SIDE_FACES = {}
local function FaceFor(fs)
    local obj = fs.GetFontObject and fs:GetFontObject()
    local name = obj and obj.GetName and obj:GetName() or ""
    local file, size = fs:GetFont()
    size = N(size, 12)
    if tostring(file or ""):lower():find("italic", 1, true) then return "italic", math.max(13, size + 2) end
    if name:find("^GameFontNormal") or name:find("Large") or tostring(file or ""):find("MORPHEUS") then
        return "label", math.max(13, size)
    end
    return "body", math.max(13, size + 2)
end
function C.Refont(frame, on, depth)
    if not frame or (depth or 0) > 10 then return end
    -- (1.4 polish) the walk's time and how many texts it set or kept
    local PF = ns.perf
    if not depth and PF and PF.cur and PF.Time then
        local set0, kept0 = C.refontSet or 0, C.refontKept or 0
        PF.Time("Refont", C.Refont, frame, on, 0)
        local p = PF.cur and PF.cur.parts and PF.cur.parts.Refont
        if p then p.texts = ((C.refontSet or 0) - set0) .. " set, " .. ((C.refontKept or 0) - kept0) .. " kept" end
        return
    end
    for _, r in ipairs({ frame:GetRegions() }) do
        if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "FontString" then
            if on then
                if not SIDE_FACES[r] then
                    local file, size, flags = r:GetFont()
                    SIDE_FACES[r] = { obj = r.GetFontObject and r:GetFontObject(), file = file, size = size, flags = flags }
                    SIDE_FACES[r].kind, SIDE_FACES[r].bsize = FaceFor(r)
                end
                local s = SIDE_FACES[r]
                -- (1.4 polish) a text already in the face we gave it is left
                -- alone: a tab switch set every one again
                local f, z = r:GetFont()
                if s.setFile and f == s.setFile and z == s.setSize then
                    C.refontKept = (C.refontKept or 0) + 1
                else
                    UI.BookFont(r, s.kind, s.bsize)
                    s.setFile, s.setSize = r:GetFont()
                    C.refontSet = (C.refontSet or 0) + 1
                end
            elseif SIDE_FACES[r] then
                local s = SIDE_FACES[r]
                if s.obj and r.SetFontObject then pcall(r.SetFontObject, r, s.obj) end
                if s.file then pcall(r.SetFont, r, s.file, s.size, s.flags) end
                SIDE_FACES[r] = nil
            end
        end
    end
    for _, k in ipairs({ frame:GetChildren() }) do
        if type(k) == "table" then C.Refont(k, on, (depth or 0) + 1) end
    end
end

function C.DrawRight()
    if not C.Shown() then return end
    card:Hide()
    if C.tab == "faces" then
        if P.side and P.hosted then P.side:Hide() end
        if UI.compFaces then UI.compFaces.DrawLetter() end
        return
    end
    if UI.compFaces then UI.compFaces.HideLetter() end
    local sel = C.sel[C.tab]
    if sel and not RetoldDB.players[sel] then
        if P.side then P.side:Hide() end
        local e = WF.road[sel] or {}
        C.ShowCard({ key = sel, letter = e.letter, rec = e.rec, bond = e.bond })
        C.personShown = true
        return
    end
    C.HostSide()
    if P.mode ~= "EDIT" and P.mode ~= "IMPORT" then
        P.mode = "PAGE"
        ns.state.selectedPlayerKey = sel and RetoldDB.players[sel] and sel or nil
    end
    P.Layout()
    P.RefreshSide()
    C.Refont(P.side, true)
    C.personShown = ns.state.selectedPlayerKey ~= nil and P.page and P.page:IsShown() or false
    -- (back from a shared book: the page stands where it was read)
    if C.wantScroll and P.page and P.page.scroll then
        local y = C.wantScroll
        C.wantScroll = nil
        pcall(P.page.scroll.SetVerticalScroll, P.page.scroll, y)
        if P.page.scroll.warmBar then pcall(P.page.scroll.warmBar.Sync, P.page.scroll.warmBar) end
    end
end

-- the wall drew itself (a click, a pin, a search, a data change): the
-- place follows with its chosen person and its right page
P.onHostedRefresh = function()
    if not C.Shown() then return end
    local sel = ns.state.selectedPlayerKey
    if C.tab ~= "faces" and sel and RetoldDB.players[sel] then
        C.sel[C.tab] = sel
        P.pickedKey = sel
    end
    C.LayHead()
    C.DrawRight()
    if WF and WF.CheckCover then WF.CheckCover() end
    if WF and WF.Relook then WF.Relook() end
    C.SyncMarks()
end

-- ---------------------------------------------------------
-- Doing
-- ---------------------------------------------------------
-- (1.4, package 5B-1) Someone met on the road who is not a kept companion:
-- the right-click offers "Forget this person", asked again with a real No
-- (the old list's own ask, UI_NearFriends.lua N.ForgetAsk, through
-- ns.ForgetPerson). Closing the menu or Escape forgets nobody.
function C.ForgetMenu(anchor, key)
    local NF = P.near
    if not (UI.OpenMenu and NF and NF.ForgetAsk and key) then return false end
    UI.OpenMenu(anchor, {
        { text = key:match("^(%S+)") or key, head = true },
        { text = "Forget this person", fn = function() NF.ForgetAsk(anchor, key) end },
    }, { width = 200, right = true })
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companions place menu", "forget offered") end
    return true
end

function C.OpenImport()
    if C.tab ~= "company" then C.SetTab("company") end
    C.HostSide()
    if P.import and P.mode ~= "IMPORT" then P.import.Open() end
end

function C.SetTab(key, personKey)
    key = C.ALIASES[Low(key)] or C.tab or "company"
    if C.tab ~= key and P.mode == "EDIT" then P.mode = "PAGE" end
    if key ~= "company" and P.mode == "IMPORT" then P.mode = "PAGE" end
    if C.tab ~= key then P.pageNo = 1 end
    C.tab = key
    if personKey then
        C.sel[key] = personKey
        C.reveal = personKey
        if key == "faces" and UI.compFaces then UI.compFaces.want = personKey end
    end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companions place tab", key) end
    C.Refresh()
end

-- the whole place again (a tab, a change in the data)
function C.Refresh()
    if not C.Shown() then return end
    C.LayHead()
    C.DrawList()
    if C.tab == "faces" then C.DrawRight() end
    C.Note()
end

-- (a change while the place shows comes back once, a frame later)
local queued
function C.Queue()
    if queued or not C.Shown() then return end
    queued = true
    local function Run() queued = nil C.Refresh() end
    if C_Timer and C_Timer.After then C_Timer.After(0, Run) else Run() end
end

function C.Shown() return S.OpenKey() == C.KEY and host:IsShown() end

-- ---------------------------------------------------------
-- A shared book, and the way back to the same person
-- ---------------------------------------------------------
-- asked by a row of the Shared chronicle (UI_CompanionChronicle.lua) just
-- before it opens the book
P.BeforeBook = function()
    if not (P.hosted and C.Shown()) then return end
    local tab, person = C.tab, C.sel[C.tab]
    local sc = P.page and P.page.scroll
    C.away = { tab = tab, person = person, scroll = sc and N(sc:GetVerticalScroll(), 0) or 0 }
    if TL.ReturnTo then
        TL.ReturnTo("<- Companions", function() C.Return() end)
    end
end

-- back from the book: the same tab, the same person, the page where it was
function C.Return()
    local a = C.away
    C.away = nil
    if not a then
        C.backTo = "top"
        return UI.OpenCompanionsPlace()
    end
    C.wantScroll = a.scroll
    UI.OpenCompanionsPlace(a.tab, a.person)
    C.backTo = (C.tab == a.tab and C.sel[a.tab] == a.person and a.person ~= nil) and "person" or "top"
    if ns.Debug then ns.Debug("ui", "companions place: back from a shared book to " .. C.backTo) end
    C.Note()
end

-- ---------------------------------------------------------
-- The door
-- ---------------------------------------------------------
function UI.OpenCompanionsPlace(tabKey, personKey)
    C.opening = true
    local ok = S.Open(C.KEY)
    C.opening = nil
    if not ok then return false end
    pcall(TL.Refont)
    C.nearby.dirty = true
    -- (each way in is a new reading of the letters: opened counts as read)
    if UI.compFaces then UI.compFaces.read = nil end
    if tabKey == nil and personKey == nil and C.tab == "faces" and C.Waiting() == 0 then tabKey = "company" end
    C.SetTab(tabKey or C.tab, personKey)
    ns.Notify("placeShown", C.KEY)
    if ns.Debug then ns.Debug("ui", "companions place opened: " .. tostring(C.tab)) end
    return true
end

-- (the book shown again by the reader's step back, Escape after a shared
-- book: the place draws itself again on the tab and person it was on)
host:HookScript("OnShow", function()
    if C.opening then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            if not C.Shown() or C.opening then return end
            if C.away then
                local a = C.away
                C.away = nil
                C.wantScroll = a.scroll
                C.tab = a.tab
                if a.person then C.sel[a.tab] = a.person end
                C.backTo = "person"
            end
            if TL.returnTo then TL.returnTo = nil end
            C.Refresh()
        end)
    end
end)

-- giving the lent pages back when the book closes or turns to another place
host:HookScript("OnHide", function()
    if P.search then P.search:ClearFocus() end
    if UI.compFaces then UI.compFaces.Release() end
    P.ReleaseWall()
    C.ReleaseSide()
    C.Refont(P.side, false)
    card:Hide()
    C.HideRows()
end)
-- (the old Companions leaf takes its pages back if it is opened meanwhile)
P.view:HookScript("OnShow", function()
    if P.wallHost then P.ReleaseWall() end
    if P.hosted then C.ReleaseSide() C.Refont(P.side, false) end
end)

-- Escape and the book's x: the innermost first (the search, the editor,
-- Ready to Pull), then the book closes. An open menu or picker list is
-- closed by Escape before any of this (the menu is one of the window's
-- popups), and the 3D figures come back only once that close is told.
local function Back()
    if not C.Shown() then return false end
    if P.search and P.search:HasFocus() then P.search:ClearFocus() return true end
    if P.hosted and P.mode == "EDIT" then
        P.mode = "PAGE"
        C.DrawRight()
        if WF.CheckCover then WF.CheckCover() end
        return true
    end
    if P.hosted and P.mode == "IMPORT" and P.import then
        P.import.Close()
        return true
    end
    return false
end
C.Back = Back
UI.OnEscape(Back)
S.OnBack(Back)

for _, ev in ipairs({ "lettersChanged", "metChanged", "companionChanged", "companionAdded", "rpProfilesChanged", "importStaged" }) do
    ns.Listen(ev, function() C.Queue() end)
end
ns.Listen("setting", function(key)
    if key == "companionSort" or key == "suggestFriends" or key == "companionView" then C.Queue() end
end)

-- ---------------------------------------------------------
-- What the game really shows, for the self-check at logout
-- ---------------------------------------------------------
local function Px(fr)
    if not (fr and fr.GetWidth) then return "none" end
    local ok, w, h, es = pcall(function() return fr:GetWidth(), fr:GetHeight(), fr:GetEffectiveScale() end)
    if not ok then return "unread" end
    es = N(es, 1)
    return string.format("%dx%d", math.floor(N(w, 0) * es + 0.5), math.floor(N(h, 0) * es + 0.5))
end
C.Px = Px

-- the parts of the dossier that show, by their headings
function C.DossierParts()
    local pg = P.page
    if not (pg and pg:IsShown() and P.side:IsShown()) then return "none" end
    local out = {}
    local function Has(name, ...)
        for _, fr in ipairs({ ... }) do if fr and fr:IsShown() then out[#out + 1] = name return end end
    end
    Has("portrait", pg.portrait)
    Has("epithet", pg.epithet)
    Has("their best saying", pg.epigraph)
    Has("Our story", pg.hStory)
    Has("The road", pg.hLast)
    Has("Shared chronicle", P.chronicle and P.chronicle.frame)
    Has("Margin note", pg.noteText, pg.noteLink, pg.noteBox)
    Has("known to", pg.known)
    Has("original letter", pg.letterLink)
    return #out > 0 and table.concat(out, ", ") or "none"
end

function C.LogLooks()
    if not C.Shown() then return end
    local line
    if C.tab == "faces" then
        local shown = 0
        for _, r in ipairs(C.rows) do if r:IsShown() then shown = shown + 1 end end
        local CF = UI.compFaces
        line = string.format("tab faces, %d rows, letter shown %s, letter buttons parchment %s, header rows %d (left %s, right %s)",
            shown, (CF and CF.letterShown) and "yes" or "no", (CF and CF.paperButtons) and "yes" or "no",
            WF.HeaderRows(true), Px(C.left), Px(C.right))
    else
        local cards = 0
        for _, c in ipairs(P.cells) do if c:IsShown() and c.key then cards = cards + 1 end end
        for _, r in ipairs(P.list and P.list.rows or {}) do if r:IsShown() and r.key then cards = cards + 1 end end
        local f = WF.last or {}
        line = string.format("tab %s, view %s, cards %d (%s across, %s down), 3D shown %d, hidden for %s, dossier parts shown [%s], letter buttons parchment %s, header rows %d (must be 2 or fewer), wall pages %s (scroll frame no), 3D hidden under the picker's list %s, back from a shared book to %s, second row fits %s (left %s, right %s)",
            C.tab, tostring(f.view or P.ViewOf()), cards, tostring(f.cols or "?"), tostring(f.rows or "?"),
            WF.Shown3D(), tostring(WF.hiddenFor), C.DossierParts(),
            (UI.compFaces and UI.compFaces.paperButtons) and "yes" or "no", WF.HeaderRows(true),
            tostring(f.pages or 1), tostring(WF.pickerTest), tostring(C.backTo or "not opened"),
            WF.fits == false and "NO" or "yes", Px(C.left), Px(C.right))
    end
    if ns.SelfCheckNote then
        ns.SelfCheckNote("companions place", line)
        ns.SelfCheckNote("nearby marks", string.format("%d, skipped %d hidden units", C.nearby.marks or 0, C.nearby.skipped or 0))
    end
    if ns.Debug then ns.Debug("ui", "companions place: " .. line) end
    if C.tab == "faces" and UI.compFaces then UI.compFaces.LogLooks() end
end

function C.Note()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() pcall(C.LogLooks) end)
    else
        pcall(C.LogLooks)
    end
end
