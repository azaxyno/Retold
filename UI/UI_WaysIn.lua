local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- EVERY WAY IN (1.4, package 5B-1): with the new study on (every build
-- since wave 5), a way into Retold lands in the new study and its places,
-- never in an old screen by itself. The doors it ends in:
--   study       UI.study.Show
--   journey     UI.journey.Open (My Journey)
--   adventures  UI.OpenAdventuresPlace(filter)
--   run         the Adventures place on one recording's page
--   companions  UI.OpenCompanionsPlace(tab, person)
--   newfaces    UI.OpenNewFaces(person)
--   import      UI.OpenImportPlace(storyId)
--   options     UI.OpenOptionsPlace(page)
--   book        the open book: a story's Full Book on the spread
--               (TL.OpenFull), at a page when asked
--
--   UI.WayIn(from, door, ...)  opens the door; true when it showed. false
--                              with the switch off (the caller then takes
--                              its old way), or when the door failed.
--   W.Landed(from, where)      notes it (self-check "ways in": where each
--                              way used this session landed)
--
-- The ways that took an old screen before are turned here, around their
-- own functions, so the old screens keep working while the switch is off
-- (until package 5B-2 deletes them): Retold_Open with a page (Adventures,
-- Companions, Options), UI.OpenStoryBook, UI.OpenRecording,
-- UI.OpenCompanion from outside the place, and the old faces page's opener.
-- =========================================================
local W = { log = {} }
UI.waysIn = W

function W.Landed(from, where)
    local line = tostring(from or "?") .. " > " .. tostring(where or "?")
    W.last = line
    W.log[#W.log + 1] = line
    if #W.log > 40 then table.remove(W.log, 1) end
    if ns.SelfCheckSeen then ns.SelfCheckSeen("ways in", line) end
    if ns.Debug then ns.Debug("ui", "way in: " .. line) end
end

-- a run of the Adventures place, on one recording's page
local function OpenRun(advId)
    local adv = advId and ns.FindAdventure and ns.FindAdventure(advId) or nil
    if not (UI.OpenAdventuresPlace and UI.OpenAdventuresPlace(adv and "drafts" or nil)) then return false end
    local D = UI.advDrafts
    if adv and D and D.Open then
        local live = ns.GetActiveAdventure and ns.GetActiveAdventure()
        D.Open(adv, live ~= nil and live.id == adv.id)
    end
    return true
end

-- the open book: the story's Full Book on the spread (atPages: true, or a
-- function(pages) giving the page to open at, as a memory's Open asks)
local function OpenBook(storyId, atPages)
    local TL = UI.tale
    if not (TL and TL.OpenFull and storyId and ns.FindStory and ns.FindStory(storyId)) then return false end
    local taleShown = TL.frame and TL.frame:IsShown() and TL.id == storyId
    TL.OpenFull(storyId, atPages)
    -- (straight to the book with no tale open: its back step is its own tale)
    if TL.fullOpen == storyId and not taleShown then TL.fullReturn = storyId end
    return (TL.fullOpen == storyId or TL.FULL_PATH == "room") and true or false
end

-- whether a person is a kept companion (else Everyone Met)
local function TabOf(person)
    if person and RetoldDB and type(RetoldDB.players) == "table" and RetoldDB.players[person] then return "company" end
    return person and "met" or nil
end
W.TabOf = TabOf

W.DOORS = {
    study = function() return UI.study and UI.study.Show and UI.study.Show() end,
    journey = function() local J = UI.journey return J and J.Open and J.Open() and true or false end,
    adventures = function(filter) return UI.OpenAdventuresPlace and UI.OpenAdventuresPlace(filter) end,
    run = OpenRun,
    companions = function(tab, person)
        return UI.OpenCompanionsPlace and UI.OpenCompanionsPlace(tab or TabOf(person), person)
    end,
    newfaces = function(person) return UI.OpenNewFaces and UI.OpenNewFaces(person) end,
    import = function(storyId) return UI.OpenImportPlace and UI.OpenImportPlace(storyId) end,
    options = function(page)
        -- (Options stay reachable while the account is dormant: the window
        -- opens under them without the welcome card, UI_Window.lua)
        W.passDormant = true
        local ok, shown = pcall(function() return UI.OpenOptionsPlace and UI.OpenOptionsPlace(page) end)
        W.passDormant = nil
        if not ok then ns.Debug("error", "options place: " .. tostring(shown)) return false end
        return shown
    end,
    book = OpenBook,
}

function UI.WayIn(from, door, ...)
    local fn = W.DOORS[door]
    if not fn then return false end
    -- (while dormant only Options open; every other way asks for the card)
    if door ~= "options" and ns.Dormant and ns.Dormant() then return false end
    local ok, shown = pcall(fn, ...)
    if not ok then ns.Debug("error", "way in " .. tostring(from) .. " > " .. door .. ": " .. tostring(shown)) end
    local landed = ok and shown and true or false
    W.Landed(from, landed and door or (door .. " (did not open)"))
    return landed
end

-- ---------------------------------------------------------
-- The old ways, turned
-- ---------------------------------------------------------
-- The window opened on a page (/retold adventures, companions, options, a
-- note's button, the game's Options > AddOns button through Options)
W.SECTION = { ADVENTURES = "adventures", PLAYERS = "companions", OPTIONS = "options" }
do
    local open = Retold_Open
    function Retold_Open(note, section)
        local door = section and W.SECTION[section]
        if door and UI.WayIn("the window on " .. tostring(section):lower(), door) then return end
        return open(note, section)
    end
end

-- A story's book. With no story: the books (Adventures). Inside the open
-- book (the Full Book already on the spread) it is the book's own turn.
do
    local book = UI.OpenStoryBook
    local routing = false
    function UI.OpenStoryBook(storyId, atPages)
        local TL = UI.tale
        if not routing and not (TL and TL.bookMounted) then
            routing = true
            local ok, landed = pcall(function()
                if storyId and ns.FindStory(storyId) then return UI.WayIn("a book", "book", storyId, atPages) end
                if storyId == nil then return UI.WayIn("the books", "adventures") end
                return false
            end)
            routing = false
            if ok and landed then return end
        end
        return book(storyId, atPages)
    end
end

-- A recording's page (a book's "its recording", a companion's runs)
do
    local rec = UI.OpenRecording
    function UI.OpenRecording(advId, ...)
        if UI.WayIn("a recording", "run", advId) then return end
        return rec(advId, ...)
    end
end

-- A companion from outside the Companions place (a note, a figure, a
-- letter): the place opens on them. Inside the place it is the page's own.
do
    local person = UI.OpenCompanion
    function UI.OpenCompanion(key)
        local C = UI.compPlace
        if key and not (C and C.Shown and C.Shown()) then
            if UI.WayIn("a companion", "companions", nil, key) then return end
        end
        return person(key)
    end
end

-- The window opened at a companion: the place with them, else the old
-- Companions page (used by the met-again note and the figure window)
function UI.ShowCompanion(key, from)
    if UI.WayIn(from or "a companion", "companions", nil, key) then return true end
    if UI.frame:IsShown() then UI.ShowSection("PLAYERS") else Retold_Open("", "PLAYERS") end
    if key then UI.OpenCompanion(key) end
    return true
end

-- The old faces page (Faces from the road, the letters): Everyone Met and
-- New Faces of the place
do
    local P = UI.companions
    local N = P and P.near
    if N and N.Open then
        local faces = N.Open
        function N.Open(mode)
            if not P.hosted then
                if mode == "LETTER" or mode == "QUICK" then
                    if UI.WayIn("the letters", "newfaces") then return end
                elseif UI.WayIn("faces from the road", "companions", "met") then
                    return
                end
            end
            return faces(mode)
        end
    end
end

-- Bring in a story by name (/retold import): the place, else the old page
function UI.OpenImport(storyId)
    if UI.WayIn("/retold import", "import", storyId) then return true end
    if UI.OpenStoryImportModal then UI.OpenStoryImportModal(nil) return true end
    return false
end

-- ONE WINDOW (Build 6A): the old study is gone. At login the self-check says
-- how many parts of the one window loaded, that none of the old room's
-- frames, tables or switch exist, and that no watched frame carries an old
-- name. The line starts "one window: OK" or "one window: OLD LEFT".
W.PARTS = {
    "study", "spread", "reader", "deskLetters", "room", "roomMotion",
    "OpenAdventuresPlace", "OpenCompanionsPlace", "OpenImportPlace", "OpenOptionsPlace", "WayIn",
}
W.OLD_TABLES = { "advGrid", "deskQuill", "letterPile", "taleStand", "trophies", "welcomeLetter", "NewStudyOn", "SetNewStudy" }
W.OLD_FRAMES = { "RetoldWelcomeLetter", "RetoldWelcomeTaleEsc", "RetoldTaleNotice" }
W.OLD_WATCHES = {
    "adventures page arrows", "inkwell without its quill", "leaf", "keepsake on the mantel",
    "tale or book choice", "welcome study beats", "welcome quill", "welcome party line",
    "welcome tale caption", "welcome memory by the fire", "welcome letter",
}
function W.OneWindow()
    local have, old = 0, {}
    for _, k in ipairs(W.PARTS) do if UI[k] ~= nil then have = have + 1 end end
    for _, k in ipairs(W.OLD_TABLES) do if UI[k] ~= nil then old[#old + 1] = "UI." .. k end end
    if UI.room and UI.room.AddSpot ~= nil then old[#old + 1] = "UI.room.AddSpot" end
    for _, k in ipairs(W.OLD_FRAMES) do if _G[k] ~= nil then old[#old + 1] = k end end
    local names = ns.watchNames or {}
    local seen = 0
    for _ in pairs(names) do seen = seen + 1 end
    for _, k in ipairs(W.OLD_WATCHES) do if names[k] then old[#old + 1] = "watch '" .. k .. "'" end end
    local line = string.format("one window: %s, %d of %d window parts loaded, %d old frames or tables, %d watched names checked%s",
        #old == 0 and "OK" or "OLD LEFT", have, #W.PARTS, #old, seen,
        #old > 0 and (" (" .. table.concat(old, ", ") .. ")") or "")
    W.oneWindow = line
    if ns.SelfCheckNote then ns.SelfCheckNote("one window", line) end
    if ns.Debug then ns.Debug("ui", line) end
    return line, #old == 0
end
ns.On("PLAYER_ENTERING_WORLD", function()
    if W.oneDone then return end
    W.oneDone = true
    if C_Timer and C_Timer.After then C_Timer.After(3, function() pcall(W.OneWindow) end) else pcall(W.OneWindow) end
end)
