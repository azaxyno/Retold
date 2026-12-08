local _, ns = ...
local UI = ns.UI

-- =========================================================
-- THE BOOKCASE'S MENUS (UI.OpenMenu; split from UI_Shelf.lua in 0.8.1):
-- the sort knob, a shelf's tag, a book, and who to send a book to.
-- B.popups: what closes when the book turns a page.
-- =========================================================
local B = UI.storyBook
local S = UI.shelf
local Cut = B.Cut
local GOLD = "|cffffd100"
local SORT_NAMES = S.SORT_NAMES

B.popups = B.popups or {}
table.insert(B.popups, UI.menu)
function B.ClosePopups()
    for _, m in ipairs(B.popups) do m:Hide() end
end

function S.Find(text)
    text = tostring(text or ""):gsub("||", "|")
    if not text:match("%S") then return end
    local found = ns.SearchStories(text)
    if #found == 0 then
        UI.SetStatus("No story matches \"" .. text .. "\".", "error")
        return
    end
    local items = { { text = #found .. (#found == 1 and " book found" or " books found"), head = true } }
    for i, st in ipairs(found) do
        if i > 14 then break end
        local info = ns.GetBookInfo(st)
        local place = (info.instance ~= "" and info.instance) or info.zone or ""
        table.insert(items, { text = "|cfff5e6c8" .. Cut(ns.StripColors(info.name or info.title or ""), 30) .. "|r" ..
            (place ~= "" and ("  |cff8f9ba8" .. Cut(place, 16) .. "|r") or ""),
            fn = function() UI.OpenStoryBook(st.id) end })
    end
    UI.OpenMenu(S.sortBtn, items, { width = 300 })
end

function S.OpenSortMenu(anchor)
    local cur = ns.Get("shelfSort")
    local items = { { text = "Books on a shelf", head = true } }
    for _, key in ipairs(S.SORT_KEYS) do
        table.insert(items, { text = (key == cur and "|cff5cb85c> |r" or "   ") .. SORT_NAMES[key],
            fn = function() ns.Set("shelfSort", key) end })
    end
    table.insert(items, { text = GOLD .. "Find a book...|r", fn = function()
        UI.AskLine({
            title = "Find a book",
            sub = "A word from its title, its place, someone in the party, or its date.",
            placeholder = "Deadmines",
            okText = "Find",
            onAccept = function(text) S.Find(text) end,
        })
    end })
    UI.OpenMenu(anchor or S.sortBtn, items, { width = 170 })
end

local function NewShelf(storyId, after)
    UI.AskLine({
        title = GOLD .. "New shelf|r",
        sub = "|cffb0bac5A name for the shelf (up to " .. ns.SHELF_NAME_MAX .. " letters)." .. (storyId and " This book goes on it." or "") .. "|r",
        placeholder = "Tales of the road",
        okText = "Create",
        onAccept = function(text)
            local sh, why = ns.CreateShelf(text)
            if not sh then UI.SetStatus(why or "", "error") return end
            if storyId then ns.MoveStoryToShelf(storyId, sh.id) end
            if after then after(sh) end
        end,
    })
end
-- (1.0, the author: the Library's "+" tab asks the same)
S.NewShelf = NewShelf

-- shelfId: that shelf's menu. storyId: that book's menu, or { st = story }
-- for the list of people to send it to.
function S.OpenShelfMenu(anchor, shelfId, storyId)
    local items = {}
    local function Add(text, fn, disabled) table.insert(items, { text = text, fn = fn, disabled = disabled }) end
    local right = anchor == (UI.book and UI.book.menuBtn)
    if type(storyId) == "table" then
        -- who gets the book: people online now, or a typed name
        local st = storyId.st
        table.insert(items, { text = "Send this book to:", head = true })
        for _, p in ipairs(ns.SharePeople()) do
            Add("|cfff5e6c8" .. Cut(p.show, 28) .. "|r", function() B.SendShare(st, p.send) end)
        end
        if #items == 1 then Add("|cff8f9ba8Nobody online in your target, group, friends or guild|r", nil, true) end
        Add(GOLD .. "Type a name...|r", function() B.AskShareName(st) end)
    elseif storyId then
        local st = ns.FindStory(storyId)
        if not st then return end
        local cur = ns.StoryShelf(st)
        table.insert(items, { text = Cut(ns.StripColors(ns.GetBookInfo(st).name or ""), 28), head = true })
        Add("|cfff5e6c8Open|r", function() if B.OpenFromShelf then B.OpenFromShelf({ kind = "story", id = st.id }) end end)
        Add(GOLD .. "Share with a friend...|r", function() B.ShareWithFriend(st, anchor) end)
        Add("|cfff5e6c8Copy share code|r", function() B.CopyShareCode(st) end)
        for _, sh in ipairs(ns.GetShelves()) do
            if not sh.runs and sh.id ~= cur then
                Add("|cfff5e6c8Move to " .. Cut(sh.name, 22) .. "|r", function() ns.MoveStoryToShelf(storyId, sh.id) end)
            end
        end
        Add(GOLD .. "+ New shelf...|r", function() NewShelf(storyId) end)
        Add("|cffff8a8aDelete book...|r", function() B.DeleteStory(st) end)
    else
        local sh = ns.FindShelf(shelfId)
        if not sh then return end
        local list = ns.GetShelves()
        table.insert(items, { text = Cut(sh.name, 28), head = true })
        Add("|cfff5e6c8Rename...|r", function()
            UI.AskLine({
                title = GOLD .. "Rename shelf|r",
                sub = "|cffb0bac5Now: " .. sh.name .. " (up to " .. ns.SHELF_NAME_MAX .. " letters).|r",
                placeholder = sh.name,
                okText = "Rename",
                onAccept = function(text) ns.RenameShelf(sh.id, text) end,
            })
        end)
        if not sh.runs then
            -- (the close-up's tabs stand side by side; the bookcase's boards
            -- one above the other)
            local side = type(anchor) == "table" and anchor.isTab
            Add(side and "Move left" or "Move up", function() ns.MoveShelf(sh.id, -1) end, list[1] == sh)
            Add(side and "Move right" or "Move down", function() ns.MoveShelf(sh.id, 1) end, list[#list] == sh)
        end
        Add(GOLD .. "+ New shelf...|r", function() NewShelf(nil) end)
        if ns.CanDeleteShelf(sh.id) then
            Add("|cffff8a8aDelete shelf...|r", function()
                UI.ShowPrompt("|cffffd100Delete the shelf \"" .. sh.name .. "\"?|r\n|cffd7c4a3Its books go back to " .. (ns.FindShelf("tales") or {}).name .. ". Nothing is lost.|r",
                    "|cffff6b6bDelete shelf|r", function() ns.DeleteShelf(sh.id) end, "Keep it", nil)
            end)
        end
    end
    UI.OpenMenu(anchor, items, { width = 220, right = right })
end
function S.OpenPeople(anchor, st) S.OpenShelfMenu(anchor, nil, { st = st }) end

-- Chronicles are hidden for now (B.CHRONICLES); their menu is kept so
-- they can come back
function S.NewChronicle(storyId)
    UI.AskLine({
        title = GOLD .. "New chronicle|r",
        sub = "|cffb0bac5A name for the volume (up to " .. ns.CHRONICLE_TITLE_MAX .. " letters)." ..
            (storyId and " This story goes in first." or "") .. "|r",
        placeholder = "The Road of Two Heroes",
        okText = "Create",
        onAccept = function(text)
            local c = ns.CreateChronicle(text)
            if not c then return end
            if storyId then
                ns.AddStoryToChronicle(storyId, c.id)
            elseif B.OpenBook then
                B.OpenBook({ kind = "chronicle", id = c.id })
            end
        end,
    })
end

function S.OpenChronicleMenu(anchor, sid)
    if not sid then return end
    local cur = ns.ChronicleOf(sid)
    local items = {}
    for _, c in ipairs(ns.GetChronicles()) do
        table.insert(items, { text = ((c == cur) and "|cff5cb85c(in it)|r " or "") .. "|cfff5e6c8" .. Cut(c.title, 26) .. "|r",
            fn = function() ns.AddStoryToChronicle(sid, c.id) end })
    end
    table.insert(items, { text = GOLD .. "+ New chronicle...|r", fn = function() S.NewChronicle(sid) end })
    if cur then
        table.insert(items, { text = "|cffff8a8aTake out of " .. Cut(cur.title, 18) .. "|r", fn = function() ns.RemoveStoryFromChronicle(sid) end })
    end
    UI.OpenMenu(anchor, items, { width = 200, right = true })
end
