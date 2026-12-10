local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- A COMPANION'S PAGE, the keepsake (1.1.0, companions overhaul 2.1).
-- The right page of the Companions book, written straight on the paper
-- the moment someone is accepted: nothing to fill in by hand. Top to
-- bottom: the corner marks (Pin, Edit: no "x" here, it reads as closing
-- the book; Remove is in Edit and on the right-click menu), the head
-- (portrait, name, epithet, tags), their best saying, "Our story", "Last
-- chapter and the road", "Shared books", a folded Margin note, who else
-- of yours knows them, and for someone who came by a letter the stamp on
-- the portrait and "Read original letter" in a slip of its own.
-- The words come from UI_CompanionWords.lua (the story, the epithet and
-- the figures). The wall that opens it is UI_CompanionWall.lua.
-- =========================================================
local P, F = UI.companions, UI.figures
local side = P.side
local Link = P.Link

P.bookLinks = {}

local page = CreateFrame("Frame", nil, side, UI.BACKDROP)
page:SetAllPoints(side)
P.page = page
page.bg = page:CreateTexture(nil, "BACKGROUND")
page.bg:SetPoint("TOPLEFT", 3, -3)
page.bg:SetPoint("BOTTOMRIGHT", -3, 3)

local PAD = 16
local PORTRAIT = 58
local STAMP = "Interface\\AddOns\\Retold\\Media\\Tale\\ink-letter.png"
local QUILL = "Interface\\AddOns\\Retold\\Media\\Book\\quill.png"

local function Line(parent, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end

-- ---- the head (stays in view; the rest scrolls under it)
page.name = Line(page, "GameFontNormalLarge")
pcall(page.name.SetFont, page.name, UI.GOLD_FONT, 17, "")
page.name:SetWordWrap(false)
page.epithet = Line(page, "GameFontHighlight")
page.who = Line(page)
page.rule = page:CreateTexture(nil, "ARTWORK")
page.rule:SetTexture(UI.SOLID_TEX)
page.rule:SetHeight(1)

page.portrait = CreateFrame("Frame", nil, page, UI.BACKDROP)
page.portrait:SetSize(PORTRAIT, PORTRAIT)
if page.portrait.SetClipsChildren then page.portrait:SetClipsChildren(true) end
page.portrait.shadow = page.portrait:CreateTexture(nil, "ARTWORK")
page.portrait.shadow:SetPoint("TOPLEFT", 2, -2)
page.portrait.shadow:SetPoint("BOTTOMRIGHT", -2, 2)
-- the brown ink stamp of someone who came by a letter (never wax)
page.stamp = page:CreateTexture(nil, "OVERLAY")
page.stamp:SetTexture(STAMP)
page.stamp:SetSize(26, 26)
page.stamp:SetPoint("BOTTOMRIGHT", page.portrait, "BOTTOMRIGHT", 7, -7)
page.stamp:Hide()
page.stampHit = CreateFrame("Frame", nil, page)
page.stampHit:SetAllPoints(page.stamp)
page.stampHit:EnableMouse(true)
page.stampHit:SetScript("OnEnter", function(self)
    if page.stamp:IsShown() then UI.Tooltip(self, "|cffffd100Came by a letter|r", "They reached your journal through a letter, not by your hand.") end
end)
page.stampHit:SetScript("OnLeave", function() UI.HideTooltip() end)

-- the empty page's note and quill (nobody picked yet)
page.body = Line(page, "GameFontHighlight")
page.body:SetSpacing(3)
page.quill = page:CreateTexture(nil, "ARTWORK")
page.quill:SetTexture(QUILL)
page.quill:SetSize(84, 84)
if page.quill.SetDesaturated then page.quill:SetDesaturated(true) end
page.quill:SetVertexColor(0.42, 0.28, 0.14, 0.55)
page.quill:Hide()

-- ---- the corner: Pin and Edit only
local function Corner(tex, tipTitle, tipText, onClick)
    local b = CreateFrame("Button", nil, page)
    b:SetSize(22, 22)
    b.tex = b:CreateTexture(nil, "OVERLAY")
    b.tex:SetAllPoints(b)
    b.tex:SetTexture(tex)
    b.tipTitle, b.tipText = tipTitle, tipText
    b:SetScript("OnEnter", function(self)
        self.tex:SetAlpha(0.75)
        UI.Tooltip(self, "|cffffd100" .. tostring(self.tipTitle) .. "|r", self.tipText)
    end)
    b:SetScript("OnLeave", function(self) self.tex:SetAlpha(1) UI.HideTooltip() end)
    b:SetScript("OnClick", onClick)
    b:Hide()
    return b
end
page.editBtn = Corner(QUILL, "Edit", "Their name, relationship, tone, epithet, tags and your note. Remove is there too.",
    function() P.Edit(ns.state.selectedPlayerKey) end)
page.editBtn:SetPoint("TOPRIGHT", -PAD + 4, -PAD + 2)
page.pinBtn = Corner(P.PIN_TEX, "Pin to the top", "Pinned companions stay above everyone else on the wall, in every sort.",
    function() P.TogglePin(ns.state.selectedPlayerKey) end)
page.pinBtn:SetPoint("RIGHT", page.editBtn, "LEFT", -6, 0)
function page.pinBtn:GetText() return self.tipTitle end

-- ---- what scrolls: everything under the head
page.scroll = CreateFrame("ScrollFrame", nil, page)
page.content = CreateFrame("Frame", nil, page.scroll)
page.scroll:SetScrollChild(page.content)
page.scroll:EnableMouseWheel(true)
page.scroll:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, (page.content:GetHeight() or 0) - (self:GetHeight() or 0))
    local cur = self:GetVerticalScroll() or 0
    self:SetVerticalScroll(math.max(0, math.min(max, cur - delta * 32)))
end)
local C = page.content

local function Head(text)
    local fs = Line(C, "GameFontNormal")
    fs.text = text
    return fs
end
page.hStory, page.hLast, page.hBooks = Head(), Head(), Head()
page.epigraph = Line(C, "GameFontHighlight")
page.epigraphSrc = Line(C)
page.ornament = C:CreateTexture(nil, "ARTWORK")
page.ornament:SetTexture("Interface\\AddOns\\Retold\\Media\\Tale\\ink-orn-flourish-short.png")
page.ornament:SetSize(90, 14)
page.story = Line(C, "GameFontHighlight")
page.story:SetSpacing(3)
page.lastTitle = Link(C, "", nil)
page.lastTitle.tipAnchor = "ANCHOR_RIGHT"
page.lastWhere = Line(C)
page.road = Line(C)
page.roadText = Line(C)
page.booksMore = Line(C)
page.noteText = Line(C, "GameFontHighlight")
page.noteText:SetSpacing(2)
page.noteLink = Link(C, "Margin note...", nil)
page.noteEdit = Link(C, "Edit note", nil)
page.known = Line(C)
page.rpText = Line(C)
page.rpBtn = Link(C, "RP profile", function(self) if self.open then self.open() end end,
    "RP profile", "Opens their profile in Total RP 3. What it says is theirs: Retold only reads it.")
page.letterLink = Link(C, "Read original letter", nil)

-- the note's own little editor, opened from "Margin note..."
page.noteBox = CreateFrame("Frame", nil, C, UI.BACKDROP)
UI.Skin(page.noteBox, "field", { bg = { 0.97, 0.92, 0.80, 0.55 }, edge = { 0.42, 0.28, 0.14, 0.8 } })
page.noteInput = CreateFrame("EditBox", nil, page.noteBox)
page.noteInput:SetMultiLine(true)
page.noteInput:SetFontObject(ChatFontNormal)
page.noteInput:SetMaxLetters(ns.COMPANION_NOTE_MAX or 2000)
page.noteInput:SetAutoFocus(false)
page.noteInput:SetPoint("TOPLEFT", 6, -5)
page.noteInput:SetPoint("BOTTOMRIGHT", -6, 5)
page.noteInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
page.noteBox:Hide()
page.noteLabel = Line(C)

-- the original letter, in a slip of its own over the page
local slip = CreateFrame("Frame", nil, page, UI.BACKDROP)
page.slip = slip
slip:SetFrameStrata("DIALOG")
slip:Hide()
slip.text = Line(slip, "GameFontHighlight")
slip.text:SetSpacing(3)
slip.date = Line(slip)
slip.close = Link(slip, "Put the letter away", function() P.CloseSlip() end)
ns.WatchFrame(slip, "companion letter slip")
function P.CloseSlip()
    P.slipOpen = nil
    slip:Hide()
end
page:HookScript("OnHide", P.CloseSlip)

local function BookLink(i)
    local b = P.bookLinks[i]
    if not b then
        b = Link(C, "", nil)
        b.tipAnchor = "ANCHOR_RIGHT"
        P.bookLinks[i] = b
    end
    return b
end

function P.RpProfileText(p, head, muted, opts)
    if type(p) ~= "table" then return nil end
    opts = opts or {}
    local lines = { "|cff" .. head .. "From " .. tostring(p.source or "their RP profile") .. "|r" }
    if p.rpName then lines[#lines + 1] = "|cff" .. muted .. "Plays as|r " .. p.rpName end
    if p.title then lines[#lines + 1] = p.title end
    local looks = {}
    for _, k in ipairs(opts.looks and { "age", "height", "build" } or {}) do
        if p[k] then looks[#looks + 1] = k:sub(1, 1):upper() .. k:sub(2) .. " " .. p[k] end
    end
    if #looks > 0 then lines[#lines + 1] = "|cff" .. muted .. table.concat(looks, ", ") .. "|r" end
    if p.currently then lines[#lines + 1] = "|cff" .. muted .. "Currently:|r " .. p.currently end
    if p.about then lines[#lines + 1] = ns.ClipWords(p.about, opts.aboutMax or 200) end
    if opts.notes and p.notes then lines[#lines + 1] = "|cff" .. muted .. "Your note there:|r " .. ns.ClipWords(p.notes, 160) end
    return table.concat(lines, "\n")
end

-- ---------------------------------------------------------
-- The head: a portrait of their race in ink, as on the wall
-- ---------------------------------------------------------
local function FillPortrait(key, look)
    local rgb = F.ClassRGB(look)
    UI.Skin(page.portrait, "leaf", { bg = { 0.86, 0.78, 0.60, 0.55 }, edge = { rgb[1], rgb[2], rgb[3], 0.95 } })
    local tex, unknown = ns.ShadowTexture(look.race, look.sex)
    local inkTop = F.SHADOW_TOP[tostring(tex):match("([%w_]+)%.png$") or ""] or F.SHADOW_TOP.unknown
    page.portrait.shadow:SetTexture(tex)
    F.InkFigure(page.portrait.shadow, unknown)
    -- (strictly inside the frame: a tall drawing is cropped, never spilled)
    P.InkCrop(page.portrait.shadow, inkTop)
    page.portrait.shadow:Show()
end

-- ---------------------------------------------------------
-- Pieces of the right page
-- ---------------------------------------------------------
local function LastChapter(key, b, shared)
    local id = b and b.lastBookId
    local sa
    for _, s in ipairs(shared) do
        if id and (s.runId == id or s.storyId == id) then sa = s break end
    end
    if not sa then
        for i = #shared, 1, -1 do if shared[i].storyId then sa = shared[i] break end end
    end
    local at = b and tonumber(b.lastBookAt)
    local place
    if b then
        local last
        for _, list in ipairs({ b.dungeons or {}, b.places or {} }) do
            for _, x in ipairs(list) do if not last or (x.at or 0) >= (last.at or 0) then last = x end end
        end
        place = last and last.name
    end
    return sa, place, at
end

local function Plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

function P.ShowPage(key)
    local K = UI.book
    local PA = UI.PAPER
    local ink, head = PA.ink, PA.headHex
    local muted = string.format("%02x%02x%02x", PA.muted[1] * 255, PA.muted[2] * 255, PA.muted[3] * 255)
    page.bg:Hide()
    UI.Skin(page, "leaf", { bg = { 0, 0, 0, 0 }, edge = { 0, 0, 0, 0 } })
    for _, fs in ipairs({ page.epithet, page.who, page.body, page.story, page.road, page.epigraph, page.epigraphSrc, page.noteText,
        page.known, page.rpText, page.lastWhere, page.booksMore, page.noteLabel, page.roadText }) do
        fs:SetTextColor(ink[1], ink[2], ink[3])
    end
    local mr, mg, mb = tonumber(muted:sub(1, 2), 16) / 255, tonumber(muted:sub(3, 4), 16) / 255, tonumber(muted:sub(5, 6), 16) / 255
    page.rule:SetVertexColor(mr, mg, mb, 0.6)
    for _, fs in ipairs({ page.known, page.lastWhere, page.booksMore, page.epigraphSrc, page.noteLabel }) do fs:SetTextColor(mr, mg, mb) end
    page.ornament:SetVertexColor(mr, mg, mb, 0.7)
    for _, b in ipairs(P.bookLinks) do b:Hide() end
    local W = page:GetWidth() or 320
    if W < 60 then W = 320 end
    local textW = math.max(120, W - 2 * PAD)
    local data = key and RetoldDB.players[key]
    P.CloseSlip()
    local content = { page.hStory, page.hLast, page.hBooks, page.epigraph, page.epigraphSrc, page.ornament, page.story, page.lastTitle,
        page.lastWhere, page.road, page.roadText, page.booksMore, page.noteText, page.noteLink, page.noteEdit, page.known, page.rpText, page.rpBtn,
        page.letterLink, page.noteBox, page.noteLabel }
    for _, el in ipairs(content) do el:Hide() end

    if not data then
        page.scroll:Hide()
        page.portrait:Hide()
        page.stamp:Hide()
        page.epithet:SetText("")
        page.who:SetText("")
        page.rule:Hide()
        page.editBtn:Hide()
        page.pinBtn:Hide()
        local any = next(RetoldDB.players) ~= nil
        page.name:ClearAllPoints()
        page.name:SetPoint("TOPLEFT", PAD, -PAD)
        page.name:SetWidth(textW)
        page.name:SetText("|cff" .. head .. (any and "Their page" or "Nobody yet") .. "|r")
        page.body:ClearAllPoints()
        page.body:SetPoint("TOPLEFT", PAD, -PAD - 30)
        page.body:SetWidth(textW)
        page.body:Show()
        page.body:SetText(any and "Pick a portrait on the wall to read their page: how you met, your story together and the books they are in."
            or "The people you travel with hang here. Add the whole party you are in, or add someone by name. Your note on them goes along whenever they are with you.")
        page.quill:ClearAllPoints()
        page.quill:SetPoint("TOP", page.body, "BOTTOM", 0, -22)
        page.quill:Show()
        if P.pageNote ~= "empty" then
            P.pageNote = "empty"
            ns.Debug("ui", "companions page: empty, the note and the quill drawing shown (" .. (any and "pick someone" or "nobody yet") .. ")")
            if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "empty with quill") end
        end
        return
    end

    page.quill:Hide()
    page.body:Hide()
    if P.pageNote ~= "person" then
        P.pageNote = "person"
        if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "a companion's page") end
    end
    local look = ns.CompanionLook(key)
    local b = ns.Bond and ns.Bond(key) or nil
    local story = ns.BuildCompanionStory and ns.BuildCompanionStory(key) or nil

    -- 1. the corner
    page.editBtn:Show()
    page.pinBtn.tipTitle = data.pinned and "Unpin" or "Pin to the top"
    page.pinBtn.tex:SetDesaturated(not data.pinned)
    page.pinBtn:Show()

    -- 2. the head: portrait, name, epithet, tags
    FillPortrait(key, look)
    page.portrait:ClearAllPoints()
    page.portrait:SetPoint("TOPLEFT", PAD, -PAD)
    page.portrait:Show()
    page.stamp:SetShown(data.added == "letter")
    local nameW = math.max(80, textW - PORTRAIT - 10 - 60)
    page.name:ClearAllPoints()
    page.name:SetPoint("TOPLEFT", page.portrait, "TOPRIGHT", 10, -1)
    page.name:SetWidth(nameW)
    page.name:SetText("|cff" .. head .. key .. "|r")
    -- (the player's own epithet stands upright in quotes; Retold's own,
    -- from your best moment together, is soft and unquoted)
    local own = P.Trim(data.epithet)
    local epi = own ~= "" and ("\"" .. own .. "\"") or (ns.DefaultEpithet and ns.DefaultEpithet(key)) or ""
    page.epithet:ClearAllPoints()
    page.epithet:SetPoint("TOPLEFT", page.name, "BOTTOMLEFT", 0, -2)
    page.epithet:SetWidth(textW - PORTRAIT - 10)
    page.epithet:SetText(epi ~= "" and ("|cff" .. muted .. epi .. "|r") or "")
    local who = P.WhoLine(data)
    local tags = ns.CompanionTagText(data, true)
    local crest = ns.ClassIconText(look.classFile, 14)
    local line = (crest ~= "" and (crest .. " ") or "") .. who
    if tags ~= "" then line = line .. (who ~= "" and "   " or "") .. tags end
    if (data.guild or "") ~= "" then line = line .. "\n|cff" .. muted .. "Guild:|r " .. data.guild end
    page.who:ClearAllPoints()
    page.who:SetPoint("TOPLEFT", page.epithet, "BOTTOMLEFT", 0, -3)
    page.who:SetWidth(textW - PORTRAIT - 10)
    page.who:SetText(K.Inked(line))
    local headH = math.max(PORTRAIT, 24 + math.ceil(page.epithet:GetStringHeight() or 0) + math.ceil(page.who:GetStringHeight() or 13) + 8)
    page.rule:ClearAllPoints()
    page.rule:SetPoint("TOPLEFT", PAD, -PAD - headH - 6)
    page.rule:SetWidth(textW)
    page.rule:Show()

    -- the scroll area under the head
    page.scroll:ClearAllPoints()
    page.scroll:SetPoint("TOPLEFT", PAD, -PAD - headH - 12)
    page.scroll:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    page.scroll:Show()
    C:SetWidth(textW)
    page.scroll:SetVerticalScroll(0)

    local y = 0
    local function Put(el, gap, w, x)
        local text = el.GetObjectType and el:GetObjectType() == "FontString"
        el:ClearAllPoints()
        el:SetPoint("TOPLEFT", C, "TOPLEFT", x or 0, -y)
        if text and w ~= false then el:SetWidth(w or textW) end
        el:Show()
        local h = text and math.ceil(el:GetStringHeight() or 13) or (el:GetHeight() or 16)
        y = y + h + (gap or 0)
        return h
    end
    local function Heading(fs, text)
        fs:SetText("|cff" .. head .. text .. "|r")
        Put(fs, 3)
    end

    -- 3. the epigraph: their best saying, or a small ornament
    local quote = b and b.quote
    if type(quote) == "table" and (quote.text or "") ~= "" then
        page.epigraph:SetText("\"" .. quote.text .. "\"")
        Put(page.epigraph, 1)
        local src = {}
        if (quote.where or "") ~= "" then src[#src + 1] = quote.where end
        local day = ns.CompanionCopy.Day(quote.at)
        if day then src[#src + 1] = day end
        page.epigraphSrc:SetText(table.concat(src, ", "))
        Put(page.epigraphSrc, 8)
    else
        page.ornament:ClearAllPoints()
        page.ornament:SetPoint("TOPLEFT", C, "TOPLEFT", 0, -y)
        page.ornament:Show()
        y = y + 20
    end

    -- 4. our story
    Heading(page.hStory, "Our story")
    if story and story.state == "story" then
        page.story:SetText(story.text)
    else
        page.story:SetText("|cff" .. muted .. (story and story.text or "") .. "|r")
    end
    Put(page.story, 10)

    -- 5. last chapter and the road
    local shared = ns.CompanionSharedAdventures and ns.CompanionSharedAdventures(key) or {}
    Heading(page.hLast, "Last chapter and the road")
    local sa, place, at = LastChapter(key, b, shared)
    if sa then
        local title = ns.StripColors(tostring(sa.title or "Adventure"))
        if #title > 34 then title = title:sub(1, 32) .. "..." end
        page.lastTitle:SetLabel(title, sa.storyId and head or muted)
        page.lastTitle:SetScript("OnClick", function()
            if sa.storyId then UI.OpenChronicle(sa.storyId) elseif sa.runId then UI.OpenRecording(sa.runId) end
        end)
        Put(page.lastTitle, 0, false)
        local bits = {}
        if place and place ~= "" then bits[#bits + 1] = place end
        local day = ns.CompanionCopy.Day(at)
        if day then bits[#bits + 1] = day end
        if #bits > 0 then
            -- (a dot between the title and where it was: no run-on)
            page.lastWhere:SetText("- " .. table.concat(bits, ", "))
            page.lastWhere:ClearAllPoints()
            page.lastWhere:SetPoint("LEFT", page.lastTitle, "RIGHT", 6, 0)
            page.lastWhere:SetWidth(math.max(40, textW - (page.lastTitle:GetWidth() or 0) - 6))
            page.lastWhere:SetWordWrap(false)
            page.lastWhere:Show()
        end
        y = y + 4
    else
        page.lastWhere:SetText("No book together yet.")
        Put(page.lastWhere, 2)
    end
    local seen = ns.MetLastSeenText and ns.CompanionCopy.Seen(ns.MetLastSeenText(key))
    local mine = UnitLevel and tonumber(UnitLevel("player")) or nil
    local lvl = ns.CompanionCopy.Level(data.level, mine)
    local roadBits = {}
    if lvl then roadBits[#roadBits + 1] = lvl end
    if seen then roadBits[#roadBits + 1] = seen end
    page.road:SetText("|cff" .. muted .. table.concat(roadBits, ". ") .. (#roadBits > 0 and "." or "") .. "|r")
    if #roadBits > 0 then Put(page.road, 6) else y = y + 4 end
    -- their road, the latest steps they took (UI_Road.lua)
    local road = P.RoadText and P.RoadText(key, head, 3)
    if road then
        page.roadText:SetText(K.Inked(road))
        Put(page.roadText, 8)
    else
        y = y + 2
    end

    -- 6. shared books
    if #shared > 0 then
        Heading(page.hBooks, "Shared books - " .. #shared)
        local shown = math.min(#shared, 3)
        for i = 1, shown do
            local s = shared[#shared - i + 1]
            local bl = BookLink(i)
            local title = ns.StripColors(tostring(s.title or "Adventure"))
            if #title > 38 then title = title:sub(1, 36) .. "..." end
            bl:SetLabel(title .. ((s.storyId and "") or (s.live and "  (recording)") or "  (no story yet)"), s.storyId and head or muted)
            bl:SetScript("OnClick", function()
                if s.storyId then UI.OpenChronicle(s.storyId) elseif s.runId then UI.OpenRecording(s.runId) end
            end)
            Put(bl, 1, false, 8)
        end
        if #shared > shown then
            page.booksMore:SetText("and " .. (#shared - shown) .. " more")
            Put(page.booksMore, 0, nil, 8)
        end
        y = y + 8
    end

    -- 7. the margin note, folded until it is wanted
    local note = P.Trim(data.note)
    if P.noteOpen == key then
        page.noteLabel:SetText("Margin note")
        Put(page.noteLabel, 2)
        page.noteBox:ClearAllPoints()
        page.noteBox:SetPoint("TOPLEFT", C, "TOPLEFT", 0, -y)
        page.noteBox:SetSize(textW, 84)
        page.noteBox:Show()
        page.noteInput:SetWidth(textW - 12)
        page.noteInput:SetText(note)
        y = y + 90
    elseif note ~= "" then
        page.noteText:SetText(K.Inked(note))
        Put(page.noteText, 2)
        page.noteEdit:SetLabel("Edit note", head)
        Put(page.noteEdit, 6, false)
    else
        page.noteLink:SetLabel("Margin note...", head)
        Put(page.noteLink, 6, false)
    end

    -- 8. who else of yours knows them
    local known = ns.KnownByOtherChars and ns.KnownByOtherChars(key)
    if known and known[1] then
        page.known:SetText("Known to " .. known[1] .. (known[2] and (" and " .. known[2]) or "") .. ".")
        Put(page.known, 6)
    end

    -- their RP profile, read only
    local rp = ns.RpProfile and P.RpProfileText(ns.RpProfile(key), head, muted, { notes = true })
    if rp then
        page.rpText:SetText(K.Inked(rp))
        Put(page.rpText, 4)
    end
    page.rpBtn.open = ns.RpProfileOpener and ns.RpProfilesOn() and ns.RpProfileOpener(key) or nil
    if page.rpBtn.open then page.rpBtn:SetLabel("RP profile", head) Put(page.rpBtn, 6, false) end

    -- 9. the original letter, in a slip
    if data.added == "letter" then
        page.letterLink:SetLabel("Read original letter", head)
        page.letterLink:SetScript("OnClick", function() P.OpenSlip(key) end)
        Put(page.letterLink, 6, false)
    end
    C:SetHeight(math.max(y, 20))
end

-- The letter as it was told when they joined, in a slip over the page
function P.OpenSlip(key)
    local data = key and RetoldDB.players[key]
    if not data then return end
    local story = ns.BuildCompanionStory and ns.BuildCompanionStory(key)
    local PA = UI.PAPER
    local W = (page:GetWidth() or 320)
    if W < 60 then W = 320 end
    local textW = math.max(120, W - 2 * PAD - 24)
    UI.Skin(slip, "leaf", { bg = { 0.94, 0.88, 0.70, 1 }, edge = { 0.42, 0.28, 0.14, 1 } })
    slip.text:SetTextColor(PA.ink[1], PA.ink[2], PA.ink[3])
    slip.date:SetTextColor(PA.muted[1], PA.muted[2], PA.muted[3])
    slip.text:ClearAllPoints()
    slip.text:SetPoint("TOPLEFT", 12, -12)
    slip.text:SetWidth(textW)
    slip.text:SetText(story and (story.base or story.text) or "")
    local day = ns.CompanionCopy.Day(data.addedAt)
    slip.date:ClearAllPoints()
    slip.date:SetPoint("TOPLEFT", slip.text, "BOTTOMLEFT", 0, -8)
    slip.date:SetText(day and ("Accepted " .. day .. ".") or "")
    slip.close:ClearAllPoints()
    slip.close:SetPoint("TOPLEFT", slip.date, "BOTTOMLEFT", 0, -8)
    slip:SetWidth(textW + 24)
    slip:SetHeight(12 + math.ceil(slip.text:GetStringHeight() or 30) + 8 + 14 + 8 + 16 + 12)
    slip:ClearAllPoints()
    slip:SetPoint("CENTER", page, "CENTER", 0, 10)
    slip:Show()
    P.slipOpen = key
    if ns.SelfCheckSeen then ns.SelfCheckSeen("companions page", "the original letter slip") end
end

-- ---- the Margin note: opens on a click, saves when you leave it
page.noteLink:SetScript("OnClick", function()
    P.noteOpen = ns.state.selectedPlayerKey
    P.ShowPage(P.noteOpen)
    page.noteInput:SetFocus()
end)
page.noteEdit:SetScript("OnClick", function()
    P.noteOpen = ns.state.selectedPlayerKey
    P.ShowPage(P.noteOpen)
    page.noteInput:SetFocus()
end)
function P.SaveMarginNote()
    local key = P.noteOpen
    if not key or not RetoldDB.players[key] then P.noteOpen = nil return end
    local text = (page.noteInput:GetText() or ""):gsub("||", "|")
    P.noteOpen = nil
    if P.Trim(text) ~= P.Trim(RetoldDB.players[key].note) then
        ns.UpdateCompanion(key, { note = text })
        -- (a note's own signal draws the page again)
    end
    if ns.state.selectedPlayerKey == key and page:IsShown() then P.ShowPage(key) end
end
page.noteInput:SetScript("OnEditFocusLost", function() P.SaveMarginNote() end)
page:HookScript("OnHide", function() P.noteOpen = nil end)
