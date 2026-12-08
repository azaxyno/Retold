local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- A FACE UNDER THE MOUSE (1.0). On "Faces from the road" a person under
-- the mouse shows a small card: their portrait, their name in their
-- class's ink, who they are and what you did together.
-- The portrait is honest about what the game allows: someone near you
-- now is shown as they are (the game draws only players it can see);
-- someone a recorded run kept is the ink drawing of their race; anyone
-- else has no portrait, only their class crest.
--   N.ShowFace(owner, key)   the card beside a row
--   N.HideFace()
-- =========================================================
local P = UI.companions
local N = P and P.near
if not N then return end

local FC = { width = 320, portrait = { 78, 104 }, pad = 14 }
N.faceCard = FC

local function Hex(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end
local C = UI.BOOK_THEME and UI.BOOK_THEME.level and UI.BOOK_THEME.level.card
    or { ink = "2a1a0c", head = "4e0e06", muted = "6a5030" }

local function Card()
    if FC.frame then return FC.frame end
    -- (1.0.0a: a small paper card of its own, with its edge; without the
    -- backdrop template it had no paper and lay loose over the page)
    local f = CreateFrame("Frame", nil, UIParent, UI.BACKDROP)
    ns.WatchFrame(f, "face card")
    f:SetFrameStrata("TOOLTIP")
    f:SetWidth(FC.width)
    f:EnableMouse(false)
    f:Hide()
    UI.ApplyStoryTomeLook(f)
    local function Text(font, size, hex)
        local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        UI.BookFont(fs, font, size)
        fs:SetTextColor(Hex(hex))
        fs:SetShadowOffset(0, 0)
        fs:SetJustifyH("LEFT")
        fs:SetJustifyV("TOP")
        fs:SetWordWrap(true)
        return fs
    end
    f.name = Text("title", 18, C.head)
    f.who = Text("italic", 13, C.muted)
    f.body = Text("body", 13, C.ink)
    f.body:SetSpacing(3)
    f.note = Text("italic", 11, C.muted)
    -- the portrait: a soft frame, the race's ink drawing or the live figure
    f.frameP = f:CreateTexture(nil, "BORDER")
    f.frameP:SetTexture(UI.SOLID_TEX)
    f.frameP:SetVertexColor(0.72, 0.58, 0.36, 0.35)
    f.frameP:SetSize(FC.portrait[1], FC.portrait[2])
    f.frameP:SetPoint("TOPLEFT", FC.pad, -FC.pad)
    f.shadow = f:CreateTexture(nil, "ARTWORK")
    f.shadow:SetAllPoints(f.frameP)
    f.shadow:Hide()
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, f)
    if ok and m then
        m:SetAllPoints(f.frameP)
        m:Hide()
        f.model = m
    end
    -- (out of the paper ink: the class ink of the name is already for paper)
    f.rpcNoInk = true
    FC.frame = f
    return f
end

-- What the card says about someone met: plain facts worded here
function FC.Facts(key)
    local rec = ns.MetRecord and ns.MetRecord(key)
    if not rec then return nil end
    local seen = ns.LookFromRuns and ns.LookFromRuns(key) or nil
    local cf = (rec.classFile ~= "" and rec.classFile) or (seen and seen.classFile) or nil
    local facts = { key = key, classFile = cf, look = seen }
    facts.name = cf and UI.ClassName(key, cf, 16) or key
    facts.who = N.WhoLine({ level = rec.level, race = rec.race, classFile = cf })
    local lines = {}
    local hist = ns.MetHistoryText and ns.MetHistoryText(key) or ""
    if hist ~= "" then lines[#lines + 1] = hist end
    -- (in a dungeon: what they did there, in the book's words)
    local part = N.Part and N.Part(rec.role)
    local d = type(rec.dungeons) == "table" and rec.dungeons[#rec.dungeons]
    if part and d and (rec.runs or 0) > 0 then
        lines[#lines + 1] = N.PartIcon(rec.role) .. "In " .. d .. ", they " .. part .. "."
    elseif N.WorldPart and N.WorldPart(rec.role) and (rec.lastZone or "") ~= "" then
        -- (the open world: only a tank's or a healer's part)
        lines[#lines + 1] = N.PartIcon(rec.role) .. "In " .. rec.lastZone .. ", they " .. N.WorldPart(rec.role) .. "."
    end
    local last = ns.MetLastSeenText and ns.MetLastSeenText(key)
    if last then lines[#lines + 1] = (last:gsub("^%l", string.upper)) .. "." end
    facts.body = table.concat(lines, "\n\n")
    local F = UI.figures
    facts.unit = F and F.NearUnit and F.NearUnit(key, true) or nil
    if facts.unit then
        facts.note = "Shown as they are: they are near you now."
    elseif F and F.NearUnit and F.NearUnit(key) then
        facts.note = "Near you now. Point at them or target them once to see them as they are."
    elseif seen then
        facts.note = "An ink drawing of their race. You see them as they are while they stand near you."
    else
        facts.note = "You see them as they are while they stand near you."
    end
    return facts
end

-- The portrait for these facts; true when one shows
local function Portrait(f, facts)
    if f.model then f.model:Hide() end
    f.shadow:Hide()
    if facts.unit and f.model and pcall(f.model.SetUnit, f.model, facts.unit) then
        if f.model.SetPortraitZoom then pcall(f.model.SetPortraitZoom, f.model, 0.3) end
        f.model:Show()
        return true
    end
    if facts.look and ns.ShadowTexture then
        local tex, unknown = ns.ShadowTexture(facts.look.race, facts.look.sex)
        f.shadow:SetTexture(tex)
        local F = UI.figures
        if F then
            f.shadow:SetTexCoord(F.TEX_L or 0, F.TEX_R or 1, 0, 1)
            if F.InkFigure then pcall(F.InkFigure, f.shadow, unknown) end
        end
        f.shadow:Show()
        return true
    end
    return false
end

local function Fill(f, facts)
    local pad = FC.pad
    local hasP = Portrait(f, facts)
    f.frameP:SetShown(hasP)
    local left = hasP and (pad + FC.portrait[1] + 12) or pad
    local textW = FC.width - left - pad
    local y = pad
    local function Put(fs, text, gap)
        if not text or text == "" then fs:Hide() return end
        fs:SetWidth(textW)
        fs:SetText(text)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", left, -y)
        fs:Show()
        y = y + (fs:GetStringHeight() or 14) + (gap or 6)
    end
    Put(f.name, facts.name, 2)
    Put(f.who, facts.who, 8)
    Put(f.body, facts.body, 8)
    Put(f.note, facts.note, 0)
    y = math.max(y, hasP and (pad + FC.portrait[2]) or 0) + pad
    f:SetHeight(math.floor(y))
end

function N.ShowFace(owner, key)
    local ok, facts = pcall(FC.Facts, key)
    if not ok or type(facts) ~= "table" then
        if not ok then ns.Debug("error", "face card: " .. tostring(facts)) end
        return
    end
    local f = Card()
    Fill(f, facts)
    f:ClearAllPoints()
    -- (over the left page: the right page is at the edge of the screen)
    f:SetPoint("TOPRIGHT", owner or UIParent, "TOPLEFT", -16, 0)
    f:Show()
    FC.shown = facts
    if ns.SelfCheckSeen then
        ns.SelfCheckSeen("face card", facts.unit and "live" or (facts.look and "ink drawing" or "crest only"))
    end
    return f
end

function N.HideFace()
    if FC.frame then FC.frame:Hide() end
end
