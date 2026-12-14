local ADDON_NAME, ns = ...

-- =========================================================
-- "Send a book" in the game's own player right-click menu (1.0). Right-
-- click a player (their portrait, a name in chat, a friend) and pick one
-- of your books: it goes the usual way (ns.ShareStoryWith: a ping first,
-- then the offer they accept or decline). The game can't tell whether a
-- stranger has Retold before asking, so the entry is on every
-- player; "has Retold" shows when their version was heard this
-- session, and when nobody answers the chat says so.
-- Its own switch (shareMenu); like "Add as companion" it is left out in
-- dungeons and raids (ns.CompanionMenuAllowed).
-- =========================================================
local MOST = 12              -- books listed, newest first
local MENUS = { "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_FRIEND",
    "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS" }

local function Say(msg) print("|cffffd100Retold|r " .. msg) end

-- The whisper name of the clicked player, or nil for yourself, an NPC or
-- a name the game keeps secret. 1.1.0: Forever's full name ("Tavish
-- Ironbrook"); UnitName's second return is the surname there, not a realm.
-- A chat name with a second part keeps it as the link form
-- ("Tavish-Ironbrook"); ns.ShareStoryWith tries each spelling in turn.
function ns.ShareMenuTarget(ctx)
    if type(ctx) ~= "table" then return nil end
    local name
    local unit = ctx.unit
    if unit and UnitExists and UnitExists(unit) then
        if not (UnitIsPlayer and ns.SafeBool(UnitIsPlayer(unit))) then return nil end
        if UnitIsUnit and ns.SafeBool(UnitIsUnit(unit, "player")) then return nil end
        name = ns.ShareUnitName and ns.ShareUnitName(unit)
    end
    if not name or name == "" then
        name = ns.SafeStr(ctx.name)
        local second = ns.SafeStr(ctx.server)
        if not name or name == "" then return nil end
        local myRealm = GetRealmName and ns.SafeStr(GetRealmName()) or nil
        myRealm = myRealm and myRealm:gsub("%s", "") or nil
        second = second and second:gsub("%s", "") or ""
        if second ~= "" and second ~= myRealm and not name:find("[%s%-]") then name = name .. "-" .. second end
    end
    if not name or name == "" then return nil end
    if ns.ShareIsMe and ns.ShareIsMe(name) then return nil end
    return name
end

-- Your books to pick from: { id, name }, newest first (your own and
-- gifts, which go on with their first author; never the guide's example)
function ns.ShareMenuBooks()
    local list = {}
    for _, st in ipairs(ns.GetStories and ns.GetStories() or {}) do
        if not st.example and #list < MOST then
            local info = ns.GetBookInfo and ns.GetBookInfo(st) or {}
            local name = ns.StripColors(info.name or st.title or "Story")
            if #name > 40 then name = name:sub(1, 38) .. ".." end
            list[#list + 1] = { id = st.id, name = name }
        end
    end
    return list
end

function ns.ShareMenuSend(storyId, target)
    local ok, why = ns.ShareStoryWith(storyId, target)
    if not ok then Say(why or "Could not send the book.") end
    return ok
end

local function Note(what) if ns.MenuNote then ns.MenuNote("send a book", what) end end
local function Add(owner, root, ctx)
    if not ns.Get("shareMenu") then return Note("switched off") end
    if type(root) ~= "table" or not root.CreateButton then return Note("no menu to add to") end
    if ns.CompanionMenuAllowed then
        local allowed, why = ns.CompanionMenuAllowed()
        if not allowed then return Note("left out, " .. tostring(why)) end
    end
    local target = ns.ShareMenuTarget(ctx)
    if not target then return Note("no player to send to") end
    local books = ns.ShareMenuBooks()
    if #books == 0 then return Note("no books yet") end
    local label = "|cffffd100Send a book|r"
    if ns.KnownVersion and ns.KnownVersion(target) then label = label .. " |cff8f9ba8(has Retold)|r" end
    local sub = root:CreateButton(label)
    if type(sub) ~= "table" or not sub.CreateButton then return end
    for _, b in ipairs(books) do
        local id = b.id
        sub:CreateButton(b.name, function() ns.ShareMenuSend(id, target) end)
    end
    return true
end

if Menu and Menu.ModifyMenu then
    for _, tag in ipairs(MENUS) do
        pcall(Menu.ModifyMenu, tag, function(owner, root, ctx)
            local ok, added = pcall(Add, owner, root, ctx)
            if not ok then Note("failed: " .. tostring(added)) elseif added then Note("shown (" .. tag .. ")") end
        end)
    end
    ns.shareMenuReady = true
end
ns.ShareMenuAdd = Add
