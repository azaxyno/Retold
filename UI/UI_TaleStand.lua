local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- New tales (1.0.1, SHORT-TALE-DESIGN.txt sections 9 and 10):
--  * The reading stand in the Study, on the floor left of the rug. It
--    holds the newest unread tale's book (in its cover colour), a tag on
--    a twine with its title and "1 of N new", the letters' count badge
--    (+1 .. +5) and two brass arrows that step through the newest five.
--    A click opens the two pages (UI_Tale.lua); that tale is read and
--    leaves the stand. No gifts ever; nothing on it, no stand at all.
--    Never in the away-reading view (the author).
--  * The day-after notice: the first time you play at least a day after a
--    dungeon became a book whose tale you have not read, one small note
--    under the minimap says so; "Read it" opens the two pages, the close
--    (or waiting) is a real no and the tale stays on the stand. Never in
--    combat or inside an instance; Options > Notifications turns it off.
-- =========================================================
local R, T = UI.room, UI.ROOM_THEME
local O = T.objects.taleStand
local S = { at = 1 }
UI.taleStand = S
S.MOST = (O and O.count and O.count.most) or 3
local TALE_ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Tale\\"
local COLOURS = {
    red = true, brown = true, green = true, navy = true, black = true, plum = true, purple = true,
    vellum = true, tan = true, chestnut = true, umber = true,
}
local SPINE_COVER = {
    ["spine-01.png"] = "umber",
    ["spine-02.png"] = "red",
    ["spine-03.png"] = "tan",
    ["spine-04.png"] = "black",
    ["spine-05.png"] = "tan",
    ["spine-06.png"] = "green",
    ["spine-07.png"] = "vellum",
    ["spine-08.png"] = "chestnut",
    ["spine-09.png"] = "navy",
    ["spine-10.png"] = "red",
    ["spine-11.png"] = "black",
    ["spine-12.png"] = "tan",
    ["spine-13.png"] = "green",
    ["spine-14.png"] = "tan",
    ["spine-15.png"] = "navy",
    ["spine-16.png"] = "umber",
}

-- The tales the stand shows: the newest unread, at most five
-- (the author: the stand and the newest tale always stay; only the badge goes)
function S.List()
    return ns.StandTales and ns.StandTales(S.MOST) or {}
end
function S.Unread()
    local n = 0
    for _, st in ipairs(S.List()) do if not st.taleRead then n = n + 1 end end
    return n
end

local function Leather(st)
    local SB = UI.storyBook
    if st and SB and SB.SpineOf then
        local ok, sp = pcall(SB.SpineOf, st)
        local file = ok and sp and sp.file and tostring(sp.file):match("([^\\/]+)$")
        if file and SPINE_COVER[file] then return SPINE_COVER[file] end
    end
    local RD = UI.reader
    local c = RD and RD.LeatherOf and RD.LeatherOf(st)
    return COLOURS[c] and c or "red"
end
S.CoverOf = Leather

local function StandSummary(text)
    local s = (ns.StripColors and ns.StripColors(tostring(text or "")) or tostring(text or "")):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
    if s == "" then return nil end
    local TP = T.tip or { width = 260, pad = { 12, 9 }, body = { "journal", 12 } }
    local innerW = TP.width - 2 * TP.pad[1]
    local probe = S.tipProbe
    if not probe and S.spot and S.spot.CreateFontString then
        probe = S.spot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        probe:Hide()
        S.tipProbe = probe
    end
    local function Fits(candidate)
        if #candidate > 88 then return false end
        if probe and UI.BookFont then
            UI.BookFont(probe, TP.body[1], TP.body[2])
            probe:SetWidth(innerW)
            probe:SetWordWrap(true)
            probe:SetText(candidate)
            local h = tonumber(probe:GetStringHeight()) or 0
            if h > 0 then
                probe:SetText("Ag")
                local one = math.max(10, tonumber(probe:GetStringHeight()) or 12)
                return h <= one * 2.2
            end
        end
        return #candidate <= 78
    end
    if Fits(s) then return s end
    local words = {}
    for w in s:gmatch("%S+") do words[#words + 1] = w end
    for keep = #words - 1, 1, -1 do
        local prefix = (table.concat(words, " ", 1, keep):gsub("[%s,;:%-]+$", "")) .. "..."
        if Fits(prefix) then return prefix end
    end
    return (s:sub(1, 75):gsub("[%s,;:%-]+$", "")) .. "..."
end

S.spot = O and R.AddSpot("taleStand", {
    label = function() local st = S.Current() return st and S.Title(st) or "A new tale" end,
    tip = function()
        local st = S.Current()
        local tale = st and ns.BuildTale(st)
        local lines = {}
        if tale and tale.top then lines[#lines + 1] = tale.top end
        local summary = tale and StandSummary(tale.fact)
        if summary then lines[#lines + 1] = summary end
        lines[#lines + 1] = "|cff8f9ba8Click to take up the book and its short tale.|r"
        return lines
    end,
    onClick = function() S.Open() end,
})

function S.Title(st)
    local info = ns.GetBookInfo and ns.GetBookInfo(st) or {}
    return ns.StripColors(info.name or (st.book and st.book.title) or st.title or "A tale")
end
function S.Current()
    local list = S.List()
    return list[math.max(1, math.min(S.at, #list))], list
end

if S.spot then
    if R.Unlit then R.Unlit(S.spot, true) end
    local spot = S.spot
    -- the tag on its twine, hanging from under the lip
    local tw = O.twine
    S.tag = CreateFrame("Button", nil, spot)
    S.tag:SetFrameLevel(spot:GetFrameLevel() + 2)
    -- (the author 5 Dec: the tag flew across the screen when it turned about an
    -- offset origin. Now the picture is drawn on a sheet whose centre IS
    -- the twine's top, so it turns about its own centre, the plain way)
    S.tag.picture = S.tag:CreateTexture(nil, "ARTWORK")
    S.tag.picture:SetTexture(TALE_ART .. "tag-swing.png")
    S.SWING_ART = { w = 1384 / 824, h = 2 }
    R.Shade(S.tag.picture, O.shade)
    S.tag:SetScript("OnClick", function() S.Open() end)
    S.tag:SetScript("OnEnter", function()
        if S.Nudge then S.Nudge() end
        local fn = spot:GetScript("OnEnter") if fn then fn(spot) end
    end)
    S.tag:SetScript("OnLeave", function()
        local fn = spot:GetScript("OnLeave") if fn then fn(spot) end
    end)
    spot.extraOver = function()
        return (S.tag and S.tag:IsShown() and S.tag:IsMouseOver())
            or (S.prev and S.prev:IsShown() and S.prev:IsMouseOver())
            or (S.next and S.next:IsShown() and S.next:IsMouseOver())
    end
    -- (words can not turn: they ride the swing sideways in their own frame)
    S.words = CreateFrame("Frame", nil, S.tag)
    S.words:SetAllPoints()
    S.title = S.words:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    S.new = S.words:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    S.title:SetJustifyH("CENTER")
    S.new:SetJustifyH("CENTER")
    -- the count: the letters' badge, +1 .. +5
    local LC = T.objects.letters and T.objects.letters.count
    S.seal = spot:CreateTexture(nil, "OVERLAY", nil, 6)
    S.seal:SetTexture(LC and LC.seal or (T.ART or "") .. "count-seal.png")
    S.number = spot:CreateFontString(nil, "OVERLAY")
    pcall(S.number.SetFont, S.number, "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Fonts\\Cinzel-Bold.ttf", O.count.font, "")
    S.number:SetTextColor(O.count.ink[1], O.count.ink[2], O.count.ink[3])
    S.number:SetShadowColor(0.25, 0.04, 0.02, 0.9)
    S.number:SetShadowOffset(0, -1)
    S.number:SetPoint("CENTER", S.seal, "CENTER", 0, 0)
    -- Clearer left/right book-switching arrows flanking the book on the tray
    local function Arrow(file, step)
        local b = CreateFrame("Button", nil, spot)
        b:SetFrameLevel(spot:GetFrameLevel() + 4)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.bg:SetTexture(T.ground and T.ground.file or ("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\glow.png"))
        b.bg:SetVertexColor(0.08, 0.05, 0.03, 0.72)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetPoint("TOPLEFT", 2, -2)
        b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
        b.tex:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\" .. file)
        b.tex:SetVertexColor(1, 0.90, 0.64)
        b.glow = b:CreateTexture(nil, "OVERLAY")
        b.glow:SetAllPoints(b.tex)
        b.glow:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\" .. file)
        b.glow:SetBlendMode("ADD")
        b.glow:SetVertexColor(1, 0.86, 0.44, 0.55)
        b.glow:Hide()
        b:SetScript("OnClick", function()
            if UI.HideTooltip then UI.HideTooltip() end
            local n = #S.List()
            if n < 2 then return end
            S.at = ((S.at - 1 + step) % n) + 1
            S.Sync()
            if S.Nudge then S.Nudge() end
        end)
        b:SetScript("OnEnter", function(self)
            if spot.catch and not spot.catch.dark then spot.catch:To(T.catch.hover, T.catch.fadeIn) end
            self.tex:SetVertexColor(1, 0.98, 0.80)
            self.glow:Show()
            if SetCursor then pcall(SetCursor, "POINT_CURSOR") end
            local list = S.List()
            local pos = string.format(" (%d of %d)", S.at or 1, math.max(1, #list))
            UI.Tooltip(self, "|cffffd100" .. (step < 0 and "Previous tale" or "Next tale") .. "|r",
                (step < 0 and "Switch to the newer tale" or "Switch to the older tale") .. pos)
        end)
        b:SetScript("OnLeave", function(self)
            self.tex:SetVertexColor(1, 0.90, 0.64)
            self.glow:Hide()
            UI.HideTooltip()
            if spot:IsMouseOver() or (S.tag and S.tag:IsShown() and S.tag:IsMouseOver()) then
                local fn = spot:GetScript("OnEnter") if fn then fn(spot) end
            else
                local fn = spot:GetScript("OnLeave") if fn then fn(spot) end
            end
        end)
        return b
    end
    S.prev = Arrow("arrow-prev.png", -1)
    S.next = Arrow("arrow-next.png", 1)

    -- Lays the tag, the badge and the arrows on the stand at its size
    function S.Place()
        local w, h = spot:GetWidth() or 0, spot:GetHeight() or 0
        local tagW = w * tw.width
        local tagH = tagW * 1058 / 824
        S.tag:SetSize(tagW, tagH)
        S.tag:ClearAllPoints()
        S.tag:SetPoint("TOPLEFT", spot, "TOPLEFT", w * tw.at[1] - tagW * tw.from, -h * tw.at[2])
        S.tag.picture:ClearAllPoints()
        S.tag.picture:SetSize(tagW * S.SWING_ART.w, tagH * S.SWING_ART.h)
        S.tag.picture:SetPoint("CENTER", S.tag, "TOPLEFT", tagW * tw.from, 0)
        local ta = tw.text
        local tx0, ty0, tx1, ty1 = ta[1] * tagW, ta[2] * tagH, ta[3] * tagW, ta[4] * tagH
        S.textW, S.textH = tx1 - tx0, ty1 - ty0
        S.title:ClearAllPoints()
        S.title:SetPoint("BOTTOM", S.tag, "TOPLEFT", (tx0 + tx1) / 2, -(ty0 + S.textH * 0.55))
        S.title:SetWidth(S.textW)
        S.new:ClearAllPoints()
        S.new:SetPoint("TOP", S.tag, "TOPLEFT", (tx0 + tx1) / 2, -(ty0 + S.textH * 0.58))
        local size = math.max(10, math.floor(w * O.count.size + 0.5))
        S.seal:SetSize(size, size)
        S.seal:ClearAllPoints()
        S.seal:SetPoint("CENTER", spot, "TOPLEFT", O.count.at[1] * w, -O.count.at[2] * h)
        local a = math.max(18, w * (O.arrows.size or 0.17))
        local inset = (O.arrows.inset or 0.09) * w
        for i, b in ipairs({ S.prev, S.next }) do
            b:SetSize(a, a)
            b:ClearAllPoints()
            b:SetPoint("CENTER", spot, i == 1 and "TOPLEFT" or "TOPRIGHT", i == 1 and inset or -inset, -O.arrows.y * h)
        end
        S.FitTitle()
        if S.Pivot then S.Pivot() end
    end
    spot:HookScript("OnSizeChanged", function() S.Place() end)

    -- (the author 5 Dec) the tag dangles. (third look: "the font dangles
    -- different, like it's not part of it": words cannot turn with a
    -- picture, so nothing turns now) The whole tag, twine, paper and words
    -- as one piece, sways a little sideways, slowly, and a little more
    -- under the mouse.
    S.SWAY = { idle = 1.6, period = 3.6, nudge = 4, nudgeSecs = 1.4 }
    local function Steps(owner, steps)
        local group = owner:CreateAnimationGroup()
        group.parts = {}
        for i, st in ipairs(steps) do
            local a = group:CreateAnimation("Translation")
            a:SetOrder(i)
            a:SetDuration(st[1])
            if a.SetSmoothing then a:SetSmoothing(st[3]) end
            a.degrees = st[2]
            group.parts[i] = a
        end
        return group
    end
    local W = S.SWAY
    local q, n = W.period / 4, W.nudgeSecs / 6
    local SWAY_STEPS = { { q, W.idle, "OUT" }, { 2 * q, -2 * W.idle, "IN_OUT" }, { q, W.idle, "IN" } }
    local NUDGE_STEPS = { { n, W.nudge, "OUT" }, { 2 * n, -1.7 * W.nudge, "IN_OUT" }, { 2 * n, 1.1 * W.nudge, "IN_OUT" }, { n, -0.4 * W.nudge, "IN" } }
    if S.tag.CreateAnimationGroup and pcall(function()
        S.sway = { turn = Steps(S.tag, SWAY_STEPS) }
        S.nudge = { turn = Steps(S.tag, NUDGE_STEPS) }
        S.sway.turn:SetLooping("REPEAT")
        S.nudge.turn:SetScript("OnFinished", function() if S.spot:IsShown() then S.Swing(S.sway) end end)
    end) then
        ns.WatchAnim(S.sway.turn, "tale stand tag sway")
        ns.WatchAnim(S.nudge.turn, "tale stand tag nudge")
    else
        S.sway, S.nudge = nil, nil
    end
    function S.Swing(g) if g then g.turn:Play() end end
    function S.Still(g) if g then g.turn:Stop() end end
    function S.Swinging(g) return g and g.turn:IsPlaying() end
    -- how far the swing carries the tag: as far as its middle would move
    -- turning by those degrees about the twine's top
    function S.Pivot()
        local hang = (S.tag:GetHeight() or 0) * 0.5
        for _, g in ipairs({ S.sway, S.nudge }) do
            for _, m in ipairs(g and g.turn.parts or {}) do
                m:SetOffset(hang * math.sin(math.rad(m.degrees)), 0)
            end
        end
    end
    function S.Nudge()
        if not (S.nudge and S.sway) or S.Swinging(S.nudge) then return end
        S.Still(S.sway)
        S.Swing(S.nudge)
    end
    spot:HookScript("OnShow", function() if S.sway and not S.Swinging(S.sway) then S.Swing(S.sway) end end)
    spot:HookScript("OnHide", function() S.Still(S.sway) S.Still(S.nudge) end)

    -- the author's title rule: one line at full size if it fits; else two lines
    -- broken where they are most even; only then smaller; never more than
    -- two lines. (the author 5 Dec: "The Tasks of Darkshore" wrapped to three and
    -- rose out of the tag) Each line is measured unwrapped, and the title
    -- and "N of M" are centred together inside the paper.
    S.TITLE_SIZE, S.TITLE_MIN = 14, 9
    local function Wide(fs, t)
        fs:SetText(t)
        if fs.GetUnboundedStringWidth then
            local ok, v = pcall(fs.GetUnboundedStringWidth, fs)
            if ok and tonumber(v) then return tonumber(v) end
        end
        return tonumber(fs:GetStringWidth()) or 0
    end
    function S.FitTitle()
        local st = S.Current()
        if not st then return end
        local text = S.Title(st)
        local w = (S.textW or 80) - 4
        if S.title.SetMaxLines then S.title:SetMaxLines(2) end
        local function Widest(size, t)
            UI.BookFont(S.title, "title", size)
            local widest = 0
            for line in (t .. "\n"):gmatch("([^\n]*)\n") do widest = math.max(widest, Wide(S.title, line)) end
            return widest
        end
        local size = math.max(S.TITLE_MIN, math.floor(S.TITLE_SIZE * (S.textW or 80) / 90))
        local t = text
        if Widest(size, text) > w then
            -- two lines, broken where they are most even (by their width)
            local best, bestW
            UI.BookFont(S.title, "title", size)
            for i in text:gmatch("() ") do
                local two = text:sub(1, i - 1) .. "\n" .. text:sub(i + 1)
                local widest = Widest(size, two)
                if not bestW or widest < bestW then best, bestW = two, widest end
            end
            t = best or text
            while size > S.TITLE_MIN and Widest(size, t) > w do size = size - 1 end
        end
        UI.BookFont(S.title, "title", size)
        S.title:SetText(t)
        S.Center()
    end
    -- the title and the count as one block, centred in the paper
    function S.Center()
        if not S.textH then return end
        local tagW = S.tag:GetWidth() or 0
        local ta = tw.text
        local cx, ty0 = (ta[1] + ta[3]) / 2 * tagW, ta[2] * (S.tag:GetHeight() or 0)
        local th = tonumber(S.title:GetStringHeight()) or 14
        local nh = (S.new:IsShown() and (S.new:GetText() or "") ~= "") and ((tonumber(S.new:GetStringHeight()) or 11) + 2) or 0
        local top = ty0 + math.max(0, (S.textH - th - nh) / 2)
        S.title:ClearAllPoints()
        S.title:SetPoint("TOP", S.tag, "TOPLEFT", cx, -top)
        S.new:ClearAllPoints()
        S.new:SetPoint("TOP", S.tag, "TOPLEFT", cx, -(top + th + 2))
    end
    spot:Hide()
end

-- Why the stand is not in the Study now (nil: it is)
function S.Hidden()
    if UI.setup and UI.setup.Pending and UI.setup.Pending() then return "setup" end
    if UI.guide and UI.guide.active then return "guide" end
    -- (the author: never in the away-reading view)
    if UI.away and UI.away.scene and UI.away.scene:IsShown() then return "reading by the fire" end
    return nil
end

function S.Sync()
    if not S.spot then return end
    local list, why = S.List(), S.Hidden()
    S.at = math.max(1, math.min(S.at, #list))
    if #list == 0 or why then
        S.spot:Hide()
    else
        local st = list[S.at]
        local tex = TALE_ART .. "lectern-" .. Leather(st) .. ".png"
        S.spot.picture:SetTexture(tex)
        if S.spot.catch and S.spot.catch.SetPicture then S.spot.catch:SetPicture(tex) end
        UI.BookFont(S.new, "italic", 11)
        local unread = S.Unread()
        S.new:SetText(not st.taleRead and ("|cff8a2a1a" .. (unread > 1 and (S.at .. " of " .. unread .. " new") or "new") .. "|r")
            or (#list > 1 and ("|cff6b5236" .. S.at .. " of " .. #list .. "|r") or ""))
        S.title:SetTextColor(0.18, 0.12, 0.08)
        S.number:SetText("+" .. unread)
        S.seal:SetShown(unread > 0)
        S.number:SetShown(unread > 0)
        S.prev:SetShown(#list > 1)
        S.next:SetShown(#list > 1)
        S.spot:Show()
        S.Place()
    end
    local unread = S.Unread()
    local note = (#list == 0 and "empty") or (why and (unread .. " new, hidden: " .. why)) or (#list .. " tales, " .. unread .. " new")
    if note ~= S.note then
        S.note = note
        ns.Debug("ui", "tale stand: " .. note)
        if unread > 0 and not why and ns.SelfCheckSeen then ns.SelfCheckSeen("stand count", "+" .. unread) end
    end
end

function S.Open()
    if UI.HideTooltip then UI.HideTooltip() end
    if UI.HideItemTip then UI.HideItemTip() end
    local st = S.Current()
    if not st then return end
    -- (the author 5 Dec: the stand gives the book, closed, with the short tale's
    -- card beside its cover; the card opens the two pages)
    if UI.OpenStoryBook then
        UI.OpenStoryBook(st.id)
        if ns.MarkTaleRead then ns.MarkTaleRead(st.id) end
        S.Sync()
    elseif UI.OpenTale and UI.OpenTale(st.id) then
        S.Sync()
    end
end

ns.Listen("talesChanged", function() if UI.frame:IsShown() then S.Sync() end end)
ns.Listen("shelfChanged", function() if UI.frame:IsShown() then S.Sync() end end)
ns.Listen("section", function() S.Sync() end)
if UI.frame then UI.frame:HookScript("OnShow", function() S.Sync() end) end

-- =========================================================
-- The day-after notice
-- =========================================================
local N = CreateFrame("Button", "RetoldTaleNotice", UIParent)
N:SetSize(300, 92)
N:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -230)
N:SetFrameStrata("MEDIUM")
N:Hide()
ns.WatchFrame(N, "tale notice")
S.notice = N
N.card = N:CreateTexture(nil, "BACKGROUND")
N.card:SetAllPoints()
N.card:SetTexture(TALE_ART .. "note-card.png")
N.rim = N:CreateTexture(nil, "OVERLAY")
N.rim:SetTexture(TALE_ART .. "rim-small.png")
N.rim:SetSize(40, 40)
N.rim:SetPoint("LEFT", 16, -4)
N.emblem = N:CreateTexture(nil, "ARTWORK")
N.emblem:SetSize(26, 26)
N.emblem:SetPoint("CENTER", N.rim, "CENTER")
N.head = N:CreateFontString(nil, "OVERLAY", "GameFontNormal")
UI.BookFont(N.head, "title", 17)
N.head:SetTextColor(0.18, 0.12, 0.08)
N.head:SetPoint("TOPLEFT", 64, -22)
N.head:SetWidth(200)
N.head:SetJustifyH("LEFT")
N.line = N:CreateFontString(nil, "OVERLAY", "GameFontNormal")
UI.BookFont(N.line, "italic", 13)
N.line:SetTextColor(0.42, 0.32, 0.21)
N.line:SetPoint("TOPLEFT", N.head, "BOTTOMLEFT", 0, -2)
N.line:SetWidth(200)
N.line:SetJustifyH("LEFT")
N.read = UI.CreateSleekButton(N, 70, 20, "Read it", "gold")
N.read:SetPoint("BOTTOMRIGHT", -18, 12)
N.close = CreateFrame("Button", nil, N)
N.close:SetSize(18, 18)
N.close:SetPoint("TOPRIGHT", -10, -12)
N.close:SetNormalTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Book\\icon-close.png")
N.seal = N:CreateTexture(nil, "OVERLAY", nil, 6)
N.seal:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Room\\count-seal.png")
N.seal:SetSize(24, 24)
N.seal:SetPoint("CENTER", N.rim, "TOPRIGHT", -2, -2)
N.count = N:CreateFontString(nil, "OVERLAY")
pcall(N.count.SetFont, N.count, "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Fonts\\Cinzel-Bold.ttf", 9, "")
N.count:SetTextColor(0.98, 0.92, 0.80)
N.count:SetPoint("CENTER", N.seal, "CENTER")
N.fade = N:CreateAnimationGroup()
do
    local a = N.fade:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0)
    a:SetDuration(1.2)
    a:SetStartDelay(20)
    N.fade:SetScript("OnFinished", function() N:Hide() N:SetAlpha(1) end)
end
ns.WatchAnim(N.fade, "tale notice fade")
N.close:SetScript("OnClick", function() N.fade:Stop() N:Hide() end)
N.read:SetScript("OnClick", function()
    N.fade:Stop()
    N:Hide()
    if N.storyId and UI.OpenTale then UI.OpenTale(N.storyId) end
end)
N:SetScript("OnClick", function() N.read:Click() end)
N:SetScript("OnEnter", function() N.fade:Stop() N:SetAlpha(1) end)
N:SetScript("OnLeave", function() N.fade:Play() end)

-- A safe moment: not in combat, not inside an instance
function S.SafeNow()
    if InCombatLockdown and InCombatLockdown() then return false end
    if IsInInstance then
        local ok, inside = pcall(IsInInstance)
        if ok and inside then return false end
    end
    return true
end

-- Tells of the dungeon tales waiting since yesterday, once; true when shown
function S.TellNews(now)
    if not ns.Get("taleNotice") or not S.SafeNow() then return false end
    local list = ns.TalesToTell and ns.TalesToTell(now) or {}
    if #list == 0 then return false end
    local st = list[1]
    N.storyId = st.id
    N.head:SetText((st.instanceName or st.zone or "A dungeon") .. ", last night")
    local tale = ns.BuildTale(st)
    N.line:SetText(tale and tale.fact or "")
    local icon = ns.GetAdventureIcon and ns.GetAdventureIcon(st)
    N.emblem:SetTexture(icon)
    N.seal:SetShown(#list > 1)
    N.count:SetText(#list > 1 and ("+" .. (#list - 1)) or "")
    N.count:SetShown(#list > 1)
    ns.MarkTalesTold(list)
    N:SetAlpha(1)
    N:Show()
    N.fade:Stop()
    N.fade:Play()
    ns.Debug("ui", "tale notice: " .. #list .. " waiting")
    return true
end

ns.On({ "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA" }, function(event)
    if event == "PLAYER_LOGIN" then
        S.loginAt = GetTime and GetTime() or 0
        if C_Timer and C_Timer.After then C_Timer.After(20, function() S.TellNews() end) end
    elseif S.loginAt then
        S.TellNews()
    end
end)

-- =========================================================
-- 1.0.1 (the author): a book's closed front cover offers its two-page tale on a
-- card at its left. (the author 5 Dec, third look: the card bigger, no "whole
-- book" card: the book itself opens as it always did.)
-- =========================================================
do
    local K = UI.book
    if K and K.frame then
        local C = CreateFrame("Frame", nil, K.frame)
        C:SetAllPoints(K.frame)
        C:SetFrameLevel((K.frame:GetFrameLevel() or 1) + 60)
        S.choice = C
        -- (the author 5 Dec: the short tale's card a little bigger; the whole
        -- book's has no badge and lies further right)
        local function Choice(file, title, line, big)
            local k = big and 1.8 or 1
            local b = CreateFrame("Button", nil, C)
            b:SetSize(150 * k, 120 * k)
            b.paper = b:CreateTexture(nil, "ARTWORK")
            b.paper:SetAllPoints()
            b.paper:SetTexture(TALE_ART .. "note-card.png")
            b.mark = b:CreateTexture(nil, "OVERLAY")
            b.mark:SetSize(34 * k, 34 * k)
            b.mark:SetPoint("TOP", 0, -16 * k)
            if file then b.mark:SetTexture(TALE_ART .. file) else b.mark:SetHeight(1) b.mark:SetPoint("TOP", 0, -36) b.mark:Hide() end
            b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            UI.BookFont(b.title, "title", math.floor(16 * k))
            b.title:SetTextColor(0.54, 0.16, 0.10)
            b.title:SetPoint("TOP", b.mark, "BOTTOM", 0, -4)
            b.title:SetText(title)
            b.line = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            UI.BookFont(b.line, "italic", math.floor(13 * k))
            b.line:SetTextColor(0.42, 0.32, 0.21)
            b.line:SetPoint("TOP", b.title, "BOTTOM", 0, -2)
            b.line:SetWidth(126 * k)
            b.line:SetText(line)
            b:SetScript("OnEnter", function(self) self.paper:SetVertexColor(1, 0.96, 0.86) end)
            b:SetScript("OnLeave", function(self) self.paper:SetVertexColor(1, 1, 1) end)
            return b
        end
        C.tale = Choice("ink-orn-leaf.png", "The short tale", "two pages, with its map", true)
        C.tale.more = C.tale:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        UI.BookFont(C.tale.more, "italic", 15)
        C.tale.more:SetTextColor(0.42, 0.32, 0.21, 0.8)
        C.tale.more:SetPoint("TOP", C.tale.line, "BOTTOM", 0, -10)
        C.tale.more:SetWidth(220)
        C.tale.more:SetText("or open the book itself for every page")
        C.tale:SetScript("OnClick", function()
            local o = ns.state.bookOpen
            if o and o.kind == "story" and UI.OpenTale then UI.OpenTale(o.id) end
        end)
        ns.WatchFrame(C.tale, "tale or book choice")
        -- (shown while the front cover lies closed and still, for a book with a tale)
        -- (does the open book have a short tale)
        function S.HasTale()
            local o = ns.state.bookOpen
            local id = o and o.kind == "story" and o.id
            if not id then return false end
            if S.choiceId ~= id then
                local st = ns.FindStory(id)
                S.choiceId, S.choiceOk = id, (st and not st.example and ns.BuildTale and ns.BuildTale(st) ~= nil) and true or false
            end
            return S.choiceOk
        end
        function S.ChoiceWanted()
            if not (K.state == "FRONT" and not K.sliding and K.front and K.front:IsVisible()) then return false end
            return S.HasTale()
        end
        -- (the author 5 Dec: the closed book lies further right when its tale's
        -- card is beside it, so the two don't crowd; K.CoverSpot asks)
        S.FRONT_NUDGE = 110
        K.FrontNudge = function() return S.HasTale() and S.FRONT_NUDGE or 0 end
        function S.SyncChoice()
            local want = S.ChoiceWanted()
            if want and C.tale then
                local F = K.front
                C.tale:ClearAllPoints()
                C.tale:SetPoint("RIGHT", F, "LEFT", -24, 0)
            end
            if C.tale then C.tale:SetShown(want) end
        end
        C.wait = 0
        C:SetScript("OnUpdate", function(self, dt)
            self.wait = self.wait - (dt or 0)
            if self.wait > 0 then return end
            self.wait = 0.2
            S.SyncChoice()
        end)
        C.tale:Hide()
    end
end
