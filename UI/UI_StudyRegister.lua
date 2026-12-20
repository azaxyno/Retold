local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE LETTERS ON THE DESK (1.4 UI overhaul, wave 3, package 3B; fix round
-- 1; Build 3b).
-- Build 3b (the author's ruling of 19 Dec): there is no register book on the
-- desk any more. With no letter waiting the spot is bare oak: no frame, no
-- click, no hover glow there. The letters lie on their own measured place,
-- RG.PLACE (the desk-letters-1 row: the three letter paintings share one
-- rect); nothing reads the old register's row (Build 6A, noticed 867).
-- Letters waiting (ns.WaitingLetters, Features/People/NearFriends.lua, the
-- ones the old letter pile reads): one shows desk-letters-1, two
-- desk-letters-2, three or more desk-letters-3, lying on the oak at the
-- register's old place, with a crimson wax seal (wax-blank) at the pile's
-- corner and the number in the book's bold face, cream #fff8ec (1 to 9,
-- then 9+). Pointing names who wrote; a click on the letters opens New
-- Faces (UI.OpenNewFaces when there, else UI.OpenLetters). The letters take
-- clicks only where they lie.
-- The pile hides only while Suggest new companions is off (Build 5, item
-- 845: no longer during the setup card or a tour, so it matches the seals).
-- Self-check: "desk letters: N, picture K" and "desk register" ("no
-- register book, letters N, seal drawn yes|no, count face F").
-- =========================================================
-- ---------------------------------------------------------
-- The letters' words and their one rule for hiding (moved here from the old
-- room's letter pile, UI_LetterPile.lua, in Build 6A): read by the letters
-- window (RoadReason) and the envelope by the fire (Hidden).
-- ---------------------------------------------------------
local DL = {}
UI.deskLetters = DL

-- 1.4, letters from the road: why someone from the solo road is waiting, worded
-- from ns.WorldMemory's plain reasons ({ how, place, foe, at }, weightiest
-- first): "Raised you in Saltmarsh Reach and stood beside you in Greywatch
-- Vale." Returns the sentence and a short line for the list, or nil.
local ROAD_DEED = { res = "raised you", save = "pulled you back from the edge", revenge = "stood beside you against {foe}",
    duel = "crossed blades with you", gift = "gave you something for the road", trade = "traded with you",
    craft = "made you something", friend = "crossed your road again", buff = "blessed you", pug = "shared a short party with you",
    talk = "stopped to talk with you" }
function DL.RoadReason(reasons)
    local parts, seen = {}, {}
    for _, x in ipairs(type(reasons) == "table" and reasons or {}) do
        local deed = ROAD_DEED[x.how]
        if deed and #parts < 2 then
            local place = type(x.place) == "string" and x.place ~= "" and x.place or nil
            if x.foe and deed:find("{foe}", 1, true) then deed = deed:gsub("{foe}", (tostring(x.foe):gsub("%%", "%%%%")))
            else deed = deed:gsub(" against {foe}", "") end
            local line = deed .. (place and (" in " .. place) or "")
            if not seen[line] then
                seen[line] = true
                parts[#parts + 1] = line
            end
        end
    end
    if #parts == 0 then return nil end
    local first = parts[1]:gsub("^%l", string.upper)
    local text = first .. (parts[2] and (" and " .. parts[2]) or "") .. "."
    return text, first
end

-- Why the letters do not show now, or nil. byTheFire: asked for the
-- envelope while you read by the fire (that never hides it).
function DL.Hidden(byTheFire)
    if not ns.Get("suggestFriends") then return "suggest off" end
    if byTheFire then return nil end
    if UI.away and UI.away.scene and UI.away.scene:IsShown() then return "reading by the fire" end
    return nil
end

local ST = UI.study
local D = ST and ST.desk_
if not D then return end
local A = ns.Art

local RG = {}
D.register = RG
local FILE = "UI_StudyRegister.lua"

-- ---------------------------------------------------------
-- The letters, on the oak at the register's old place
-- ---------------------------------------------------------
-- where the letters lie on each picture (shares of the register's rect,
-- read from desk-letters-1..3): the pile takes clicks only there
RG.PILE_CUT = {
    { 122 / 512, 95 / 384, 269 / 512, 192 / 384 },
    { 112 / 512, 86 / 384, 289 / 512, 210 / 384 },
    { 102 / 512, 77 / 384, 309 / 512, 228 / 384 },
}
RG.PLACE = "desk-letters-1"
local pile = D.Station("letters", RG.PLACE, "Button")
pile:SetFrameLevel(D.OVER)
pile:RegisterForClicks("LeftButtonUp")
RG.pile = pile
RG.pics = {}
for k = 1, 3 do
    D.Try(FILE, "letters " .. k, function() RG.pics[k] = D.Paint(pile, "desk-letters-" .. k, k - 1) end)
end
-- (hover: the pile showing now, laid over itself, warmed; Pass 1e)
pile.warm = ST.Warm(pile, function() return RG.pics[RG.picture or 0] or RG.pics[1] end, "letters",
    ST.WarmArt(function() return "desk-letters-" .. math.max(1, RG.picture or 1) end))
pile:Hide()

-- the wax seal with the number, at the pile's top right corner
local seal = CreateFrame("Frame", nil, pile)
seal:SetFrameLevel(D.TOP)
if seal.EnableMouse then seal:EnableMouse(false) end
seal.dot = seal:CreateTexture(nil, "BACKGROUND")
seal.dot:SetAllPoints(seal)
seal.wax = seal:CreateTexture(nil, "ARTWORK")
seal.wax:SetAllPoints(seal)
D.Try(FILE, "seal art", function()
    local _, level = A.Place(seal.wax, "ui", "wax-blank")
    seal.artLevel = level
    seal.dot:SetTexture(UI.ICONS and UI.ICONS.DOT or UI.SOLID_TEX)
    seal.dot:SetVertexColor(0.44, 0.09, 0.07, 1)
    seal.dot:SetShown(level ~= "art")
    local ph = A.PlaceholderOf and A.PlaceholderOf(seal.wax)
    if ph and ph.label then ph.label:Hide() end
end)
-- (Build 2c: the count in the book's bold face, cream #fff8ec)
RG.SEAL_FACE, RG.SEAL_INK = "bold", { 1.000, 0.973, 0.925 }
seal.num = seal:CreateFontString(nil, "OVERLAY")
UI.BookFont(seal.num, RG.SEAL_FACE, 12)
seal.num:SetPoint("CENTER", seal, "CENTER", 0, 0)
seal.num:SetJustifyH("CENTER")
seal.num:SetWordWrap(false)
seal.num:SetTextColor(RG.SEAL_INK[1], RG.SEAL_INK[2], RG.SEAL_INK[3])
seal.num:SetShadowColor(0.25, 0.04, 0.02, 0.9)
seal.num:SetShadowOffset(0, -1)
seal:Show()
ns.WatchFrame(seal, "desk letters seal")
RG.seal = seal

-- what the seal says: 1 to 9, then 9+ (the rail's own words when there)
function RG.CountText(n)
    local R = UI.rail
    if R and R.SealText then return R.SealText(n) end
    n = tonumber(n) or 0
    if n <= 0 then return nil end
    return n > 9 and "9+" or tostring(math.floor(n))
end

function RG.PlaceSeal()
    local W, H = ST.Size()
    local r = D.Rect(RG.PLACE)
    if not r then return end
    local size = math.max(22, math.floor(H * 0.040 + 0.5))
    seal:ClearAllPoints()
    seal:SetSize(size, size)
    seal:SetPoint("CENTER", pile, "TOPRIGHT", -size * 0.75, -size * 0.75)
    UI.BookFont(seal.num, RG.SEAL_FACE, math.max(12, math.floor(size * 0.5 + 0.5)))
end

-- who wrote: "Letters from Brakka, Seylin and 7 more"
function RG.Names(keys, most)
    local names = {}
    for i = 1, math.min(#keys, most or 2) do names[i] = (tostring(keys[i]):match("^(%S+)") or tostring(keys[i])) end
    local more = #keys - #names
    if more > 0 then return table.concat(names, ", ") .. " and " .. more .. " more" end
    if #names <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

pile:SetScript("OnEnter", function(self)
    local keys = ns.WaitingLetters and ns.WaitingLetters() or {}
    if #keys > 0 and UI.Tooltip then UI.Tooltip(self, "Letters from " .. RG.Names(keys, 2)) end
end)
pile:SetScript("OnLeave", function() if UI.HideTooltip then UI.HideTooltip() end end)

function RG.OpenLetters()
    if UI.HideTooltip then UI.HideTooltip() end
    local door = UI.OpenNewFaces or UI.OpenLetters
    if not door then return false end
    local ok, err = pcall(door)
    if not ok then ns.Debug("error", "desk letters: " .. tostring(err)) return false end
    RG.opened = UI.OpenNewFaces and "new faces" or "letters"
    return true
end
pile:SetScript("OnClick", function() RG.OpenLetters() end)
if UI.WatchClick then UI.WatchClick(pile, "desk letters") end

-- why the letters are not on the register now (nil: they are)
-- (Build 5, open item 845: the letters hide only while "Suggest new
-- companions" is off. The setup card and the tours no longer hide them,
-- so the desk always shows the same letters the Companions tab's seal and
-- the launcher's seal count.)
function RG.Hidden()
    if ns.Get and not ns.Get("suggestFriends") then return "suggest off" end
    return nil
end

function RG.Sync()
    local keys = ns.WaitingLetters and ns.WaitingLetters() or {}
    local n = type(keys) == "table" and #keys or 0
    local why = RG.Hidden()
    RG.count, RG.why = n, why
    if n == 0 or why then
        pile:Hide()
        RG.picture = 0
    else
        local k = math.min(n, 3)
        for i = 1, 3 do
            local t = RG.pics[i]
            if not t then
            elseif i == k then
                A.Place(t, "study", "desk-letters-" .. i)
            else
                t:Hide()
                if t.rtPlaceholder then t.rtPlaceholder:Hide() end
            end
        end
        RG.picture = k
        local r, c = D.Rect(RG.PLACE), RG.PILE_CUT[k]
        if r and c then ST.Place(pile, r[1] + r[3] * c[1], r[2] + r[4] * c[2], r[3] * c[3], r[4] * c[4]) end
        seal.num:SetText(RG.CountText(n) or "")
        RG.PlaceSeal()
        pile:Show()
    end
    local line = string.format("%d, picture %d", n, RG.picture or 0) .. (why and n > 0 and (", hidden: " .. why) or "")
    if line ~= RG.line then
        RG.line = line
        ns.Debug("ui", "desk letters: " .. line)
    end
end

D.OnSync(function() RG.Sync() end)

-- (Build 3b) what the register's spot shows, read from the game: no book,
-- the letters, the seal and the file its count really carries
-- (a loud word in a test build when that is one of the game's fonts)
RG.GAME_FONTS = { "FRIZQT", "ARIALN", "MORPHEUS", "SKURRI" }
function RG.CountFace()
    local ok, file = pcall(seal.num.GetFont, seal.num)
    local face = (ok and type(file) == "string" and file:match("([^\\/]+)%.[tToO][tT][fF]$")) or "unread"
    for _, g in ipairs(RG.GAME_FONTS) do
        if face:upper():find(g, 1, true) then
            D.Loud("register: the letter count is in the game's font " .. face .. " (" .. FILE .. ")")
            return face .. " (GAME FONT)"
        end
    end
    return face
end
function RG.Proof()
    local okV, vis = pcall(seal.IsVisible, seal)
    return string.format("no register book, letters %d, seal drawn %s, count face %s",
        RG.count or 0, (okV and vis) and "yes" or "no", RG.CountFace())
end
D.OnLog(function()
    if ns.SelfCheckNote then ns.SelfCheckNote("desk letters", RG.line or "not laid") end
    RG.proof = RG.Proof()
    if ns.SelfCheckNote then ns.SelfCheckNote("desk register", RG.proof) end
    ns.Debug("ui", "desk register: " .. RG.proof)
end)

-- (the setup's last line: a file stopped half-way never says this)
RG.built = true
D.Built("register")
