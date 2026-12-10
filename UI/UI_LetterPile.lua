local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- Letters on the Companions book (1.0): one letter for each person from
-- your travels who waits to be remembered (Features/People/NearFriends.lua
-- says who). One to four letters lie fanned on the purple book; five or
-- more are a tied bundle. A small wax seal on the pile says how many
-- (+1 .. +7, then 8+). No glow, no motion: they lie in the room's light
-- with a soft shadow. Pointing at them names who wrote ("Letters from
-- Brakka, Seylin and 7 more"); a click opens the letters window
-- (UI_LetterWindow.lua).
-- They hide while the first visit's letter waits, while the guide shows
-- the study, and while the book itself is put away. While you read by the
-- fire the pile stays off the book and ONE envelope stands on the
-- mantel instead (UI_FireLetter.lua; Hidden(true) is its question).
-- =========================================================
local R, T = UI.room, UI.ROOM_THEME
local O = T.objects.letters
local L = {}
UI.letterPile = L

local function Names(keys, most)
    local names = {}
    for i = 1, math.min(#keys, most) do names[i] = (keys[i]:match("^(%S+)") or keys[i]) end
    local more = #keys - #names
    if more > 0 then return table.concat(names, ", ") .. " and " .. more .. " more" end
    if #names <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

L.spot = R.AddSpot("letters", {
    label = "Letters",
    tip = function()
        local keys = ns.WaitingLetters and ns.WaitingLetters() or {}
        return { "Letters from " .. Names(keys, 2) .. ".", "|cff8f9ba8Click to read them.|r" }
    end,
    onClick = function() UI.OpenLetters() end,
})

if L.spot then
    -- (no glow and no hint light: they lie there quietly)
    if R.Unlit then R.Unlit(L.spot, true) end
    -- 1.0 (the author 4 Dec): how many wait, on a small wax seal at the pile's
    -- top corner: +1 to +7, then 8+
    local C = O.count
    L.seal = L.spot:CreateTexture(nil, "OVERLAY", nil, 6)
    L.seal:SetTexture(C.seal)
    L.number = L.spot:CreateFontString(nil, "OVERLAY", nil)
    pcall(L.number.SetFont, L.number, "Interface\\AddOns\\Retold\\Media\\Fonts\\Cinzel-Bold.ttf", C.font, "")
    L.number:SetTextColor(C.ink[1], C.ink[2], C.ink[3])
    L.number:SetShadowColor(0.25, 0.04, 0.02, 0.9)
    L.number:SetShadowOffset(0, -1)
    L.number:SetPoint("CENTER", L.seal, "CENTER", 0, 0)
    L.seal:Hide()
    L.number:Hide()
    function L.PlaceCount(pile)
        local w, h = L.spot:GetWidth() or 0, L.spot:GetHeight() or 0
        local at = C.at[pile] or C.at[#C.at]
        local size = math.max(10, math.floor(w * C.size + 0.5))
        L.seal:SetSize(size, size)
        L.seal:ClearAllPoints()
        L.seal:SetPoint("CENTER", L.spot, "TOPLEFT", at[1] * w, -at[2] * h)
    end
    L.spot:HookScript("OnSizeChanged", function() L.PlaceCount(L.pile or 1) end)
    L.spot:Hide()
end

-- What the seal says: +1 .. +7, then 8+
function L.CountText(n)
    n = tonumber(n) or 0
    if n <= 0 then return "" end
    if n > O.count.most then return (O.count.most + 1) .. "+" end
    return "+" .. n
end

-- Why the letters are not on the book now (nil: they are)
function L.Hidden(byTheFire)
    if not ns.Get("suggestFriends") then return "suggest off" end
    if UI.setup and UI.setup.Pending and UI.setup.Pending() then return "setup" end
    if UI.guide and UI.guide.active then return "guide" end
    -- (1.1.0: reading by the fire does not hide the letters from the fire's own envelope)
    if byTheFire then return nil end
    -- (the book is put away while a reader sits in its place: the letters go with it)
    local book = UI.reader and UI.reader.register
    if book and book.day and not book.day:IsShown() then return "book away" end
    -- (the pile on the book waits: the envelope by the fire speaks for it)
    if UI.away and UI.away.scene and UI.away.scene:IsShown() then return "reading by the fire" end
    return nil
end

-- Lays the right pile on the book (or takes it away)
function L.Sync()
    if not L.spot then return end
    local keys = ns.WaitingLetters and ns.WaitingLetters() or {}
    local n, why = #keys, L.Hidden()
    if n == 0 or why then
        L.spot:Hide()
    else
        local pile = math.min(n, #O.piles)
        L.pile = pile
        L.spot.picture:SetTexture(O.piles[pile])
        if L.spot.catch and L.spot.catch.SetPicture then L.spot.catch:SetPicture(O.piles[pile]) end
        L.PlaceCount(pile)
        L.number:SetText(L.CountText(n))
        L.seal:Show()
        L.number:Show()
        L.spot:Show()
    end
    local note = (n == 0 and "none") or (why and (n .. " waiting, hidden: " .. why)) or (n .. " on the book")
    if note ~= L.note then
        L.note = note
        ns.Debug("ui", "letters on the Companions book: " .. note)
        if n > 0 and not why and ns.SelfCheckSeen then ns.SelfCheckSeen("letters on the book", L.CountText(n)) end
    end
end

ns.Listen("lettersChanged", function() if UI.frame:IsShown() then L.Sync() end end)
ns.Listen("setting", function(key) if key == "suggestFriends" and UI.frame:IsShown() then L.Sync() end end)
ns.Listen("section", function() L.Sync() end)
UI.frame:HookScript("OnShow", function() L.Sync() end)

