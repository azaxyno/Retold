local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE NATIVE ART DOOR (1.4 UI overhaul, package 0). The game's own art
-- (Blizzard's atlases, frame templates, spell and item icons) is asked
-- for only through UI.Native, and always with a fallback that is known to
-- work on Forever, so no screen ever depends on a guess:
--   UI.Native.Atlas(tex, name, fallbackFile, l, r, t, b)
--       the atlas when the game knows it, else the file (with its coords);
--       returns "atlas" or "file"
--   UI.Native.Template(name, fallback, kind)
--       the template's name when the game can build it (asked once,
--       remembered), else the fallback
--   UI.Native.SpellIcon(spellId, fallbackFile), UI.Native.ItemIcon(itemId)
--   UI.Native.CampfireIcon(), UI.Native.FlightIcon(faction), UI.Native.FriendsIcon(tex)
--       (the three small pictures of Latest Thoughts)
-- What Forever really has is not known from here: the probe below asks
-- every candidate once per session after entering the world and writes
-- "native yes" / "native no" into the self-check. The list of candidates
-- is groups 2 and 3 of Retold-1.4/ui-overhaul-package0/NATIVE_ATLAS_INVENTORY.txt,
-- plus group M (2G): names from Blizzard's live code, which Forever loads.
--   UI.Native.Pick(tex, key, fallbackFile, ...), UI.Native.ClassIcon(tex, class),
--   UI.Native.TemplateFor(key): a control's art in the one ORDER table
--   (modern name, then the 1.15.9 name, then today's file or template)
-- Nothing in this file shows anything.
-- =========================================================
local N = {}
UI.Native = N

local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
N.QUESTION = QUESTION

-- ---- the candidates (group 2: named in Blizzard's 1.15.9 code; group 3: unknown) ----
local CLASSES = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }
local function Expand(list, pattern, words)
    for _, w in ipairs(words) do list[#list + 1] = pattern:format(w) end
    return list
end

local ATLAS_2 = {
    -- scrollbars
    "minimal-scrollbar-track-top", "!minimal-scrollbar-track-middle", "minimal-scrollbar-track-bottom",
    "minimal-scrollbar-small-thumb-top", "minimal-scrollbar-small-thumb-middle", "minimal-scrollbar-small-thumb-bottom",
    -- tick boxes, dropdowns, search
    "checkbox-minimal",
    "common-dropdown-classic-bg", "common-dropdown-classic-b-button", "common-dropdown-classic-textholder",
    "common-dropdown-icon-checkmark-yellow-classic", "common-dropdown-tickradial-classic",
    "common-dropdown-ticksquare-classic",
    "common-search-border-left", "common-search-border-middle", "common-search-border-right",
    "common-search-magnifyingglass", "common-search-clearbutton",
    -- close, back, arrows
    "common-icon-backarrow", "common-icon-forwardarrow", "common-icon-undo", "common-icon-checkmark",
    "hud-MainMenuBar-arrowup-up", "hud-MainMenuBar-arrowup-down", "hud-MainMenuBar-arrowup-highlight",
    "hud-MainMenuBar-arrowup-disabled", "hud-MainMenuBar-arrowdown-up", "hud-MainMenuBar-arrowdown-down",
    "hud-MainMenuBar-arrowdown-highlight", "hud-MainMenuBar-arrowdown-disabled",
    "friendslist-categorybutton-arrow-right", "friendslist-categorybutton-arrow-down", "auctionhouse-ui-sortarrow",
    -- buttons
    "common-button-tertiary-normal", "common-button-tertiary-hover", "common-button-tertiary-pressed",
    "common-button-tertiary-selected", "common-button-tertiary-disabled",
    "common-button-tertiary-normal-small", "common-button-tertiary-hover-small", "common-button-tertiary-pressed-small",
    "common-button-tertiary-selected-small", "common-button-tertiary-disabled-small",
    "common-button-square-gray-up", "common-button-square-gray-down", "RedButton-Highlight",
    -- tabs (popups only)
    "uiframe-tab-left", "_uiframe-tab-center", "uiframe-tab-right",
    "uiframe-activetab-left", "_uiframe-activetab-center", "uiframe-activetab-right",
    -- popup frames
    "parchmentpopup-background", "parchmentpopup-top", "parchmentpopup-bottom", "parchmentpopup-left",
    "parchmentpopup-right", "parchmentpopup-topleft", "parchmentpopup-topright", "parchmentpopup-bottomleft",
    "parchmentpopup-bottomright", "parchmentpopup-filigree",
    "UI-Frame-DiamondMetal-CornerTopLeft", "UI-Frame-DiamondMetal-CornerTopRight",
    "UI-Frame-DiamondMetal-CornerBottomLeft", "UI-Frame-DiamondMetal-CornerBottomRight",
    "_UI-Frame-DiamondMetal-EdgeTop", "_UI-Frame-DiamondMetal-EdgeBottom",
    "!UI-Frame-DiamondMetal-EdgeLeft", "!UI-Frame-DiamondMetal-EdgeRight",
    "UI-DialogBox-Background-Dark", "UI-Frame-DialogBox-BackgroundTile",
    "Tooltip-NineSlice-Center", "Tooltip-NineSlice-CornerTopLeft", "Tooltip-NineSlice-CornerTopRight",
    "Tooltip-NineSlice-CornerBottomLeft", "Tooltip-NineSlice-CornerBottomRight", "Tooltip-NineSlice-EdgeTop",
    "Tooltip-NineSlice-EdgeBottom", "Tooltip-NineSlice-EdgeLeft", "Tooltip-NineSlice-EdgeRight",
    "QuestBG-Parchment-Accessibility3", "QuestBG-Parchment-Accessibility4", "QuestBG-Alliance", "QuestBG-Horde",
    "photosensitivitywarning-parchment-background",
    -- small icons
    "communities-icon-faction-alliance", "communities-icon-faction-horde",
    "groupfinder-icon-role-large-tank", "groupfinder-icon-role-large-heal", "groupfinder-icon-role-large-dps",
    "UI-LFG-RoleIcon-Tank", "UI-LFG-RoleIcon-Healer", "UI-LFG-RoleIcon-DPS", "UI-LFG-RoleIcon-Generic",
    "auctionhouse-icon-favorite", "auctionhouse-icon-favorite-off", "PetJournal-FavoritesIcon",
    "collections-icon-favorites", "communities-icon-invitemail", "communities-icon-notification",
    "groupfinder-icon-friend", "groupfinder-icon-lock", "groupfinder-icon-greencheckmark", "groupfinder-icon-redx",
    "worldquest-icon-dungeon", "worldquest-icon-raid", "worldquest-icon-clock", "communities-icon-addgroupplus",
    "common-loadingspinnercircle", "search-highlight", "search-select",
}
Expand(ATLAS_2, "groupfinder-icon-class-%s", CLASSES)

local ATLAS_3 = {
    "128-RedButton-UP", "128-RedButton-Pressed", "128-RedButton-Highlight",
    "Waypoint-MapPin-Untracked", "Waypoint-MapPin-Tracked", "TaxiNode_Neutral", "TaxiNode_Alliance", "TaxiNode_Horde",
    "poi-town", "poi-door", "Dungeon", "Raid",
    "UI-HUD-MicroMenu-GameMenu-Up", "UI-HUD-MicroMenu-Questlog-Up", "UI-HUD-MicroMenu-SpellbookAbilities-Up",
    "CharacterCreate-Faction-Alliance", "CharacterCreate-Faction-Horde", "glues-characterSelect-icon-faction-alliance",
    "glues-characterSelect-icon-faction-horde",
}

-- group M (2G, 19 Dec): named in Blizzard's live (modern) code, read from
-- Gethe/wow-ui-source branch live. Forever (16001) loads the modern
-- interface, not the Classic 1.15.9 set, so these are asked first.
local ATLAS_M = {
    -- dropdown
    "common-dropdown-bg", "common-dropdown-c-bg", "common-dropdown-textholder",
    "common-dropdown-icon-checkmark-yellow", "common-dropdown-icon-radialtick-yellow",
    "common-dropdown-tickradial", "common-dropdown-ticksquare",
    "common-dropdown-icon-back", "common-dropdown-icon-next",
    "common-dropdown-b-button",
    -- tick box
    "checkbox-minimal", "checkmark-minimal", "checkmark-minimal-disabled",
    -- close
    "RedButton-Exit", "RedButton-exit-pressed", "RedButton-Exit-Disabled",
    "RedButton-Highlight", "RedButton-Condense", "RedButton-Expand",
}
Expand(ATLAS_M, "common-dropdown-a-button%s", { "", "-hover", "-pressed", "-pressedhover", "-open", "-disabled" })
Expand(ATLAS_M, "common-dropdown-c-button%s", { "", "-hover-1", "-pressed-1", "-open", "-disabled" })
Expand(ATLAS_M, "classicon-%s", CLASSES)

-- The order art is asked in, one table for every control that has a modern
-- and an older name: the modern name, then the 1.15.9 one; after both the
-- caller's file (the piece used today) is the last fallback. "%s" is the
-- class for the class icons.
local ORDER = {
    dropdownBg      = { "common-dropdown-bg", "common-dropdown-classic-bg" },
    dropdownButton  = { "common-dropdown-a-button", "common-dropdown-classic-b-button" },
    dropdownHover   = { "common-dropdown-a-button-hover" },
    dropdownPressed = { "common-dropdown-a-button-pressed" },
    dropdownOpen    = { "common-dropdown-a-button-open" },
    dropdownOff     = { "common-dropdown-a-button-disabled" },
    dropdownText    = { "common-dropdown-textholder", "common-dropdown-classic-textholder" },
    dropdownCheck   = { "common-dropdown-icon-checkmark-yellow", "common-dropdown-icon-checkmark-yellow-classic" },
    dropdownRadial  = { "common-dropdown-tickradial", "common-dropdown-tickradial-classic" },
    dropdownSquare  = { "common-dropdown-ticksquare", "common-dropdown-ticksquare-classic" },
    tickBox         = { "checkbox-minimal" },
    tickMark        = { "checkmark-minimal", "common-icon-checkmark" },
    tickMarkOff     = { "checkmark-minimal-disabled" },
    close           = { "RedButton-Exit" },
    closePressed    = { "RedButton-exit-pressed", "RedButton-Exit-Pressed" },
    closeOff        = { "RedButton-Exit-Disabled" },
    closeHighlight  = { "RedButton-Highlight" },
    class           = { "classicon-%s", "groupfinder-icon-class-%s" },
}
-- the same for templates: the modern one first, today's proven one last
local TEMPLATE_ORDER = {
    dropdown = { "WowStyle1DropdownTemplate", "WowStyle2DropdownTemplate", "UIDropDownMenuTemplate", kind = "DropdownButton" },
    tickBox  = { "MinimalCheckboxArtTemplate", "UICheckButtonTemplate", kind = "CheckButton" },
    close    = { "UIPanelCloseButton", "UIPanelCloseButtonNoScripts", "UIPanelButtonTemplate", kind = "Button" },
}

-- template -> the kind of frame it is built on (a button template on a plain frame throws)
local TEMPLATE_2 = {
    MinimalScrollBar = "EventFrame", WowTrimScrollBar = "EventFrame", WowScrollBoxList = "Frame",
    MinimalCheckboxArtTemplate = "CheckButton", WowStyle2DropdownTemplate = "DropdownButton",
    SearchBoxTemplate = "EditBox", UIPanelCloseButton = "Button", UIPanelCloseButtonNoScripts = "Button",
    UIMenuButtonStretchTemplate = "Button", ThreeSliceButtonTemplate = "Button",
    BigRedThreeSliceButtonTemplate = "Button", SharedButtonSmallTemplate = "Button",
    PanelResizeButtonTemplate = "Button", PanelTopTabButtonTemplate = "Button", PanelTabButtonTemplate = "Button",
    TabSystemTemplate = "Frame",
}
-- group 1 (proven): asked too, so the probe's yes list can be read against them
local TEMPLATE_1 = {
    UIPanelScrollFrameTemplate = "ScrollFrame", UICheckButtonTemplate = "CheckButton", InputBoxTemplate = "EditBox",
    UIPanelButtonTemplate = "Button", WowStyle1DropdownTemplate = "DropdownButton", UIDropDownMenuTemplate = "Frame",
    BackdropTemplate = "Frame", InsetFrameTemplate = "Frame", ButtonFrameTemplate = "Frame",
    DialogBorderTemplate = "Frame", DialogBorderDarkTemplate = "Frame",
}
local NINESLICE = { "parchmentpopup", "ParchmentPopup", "Dialog", "ButtonFrameTemplateNoPortrait", "InsetFrameTemplate", "TooltipDefaultLayout",
    "UniqueCornersLayout", "IdenticalCornersLayout" }

N.ATLAS_2, N.ATLAS_3, N.TEMPLATE_1, N.TEMPLATE_2, N.NINESLICE = ATLAS_2, ATLAS_3, TEMPLATE_1, TEMPLATE_2, NINESLICE
N.ATLAS_M, N.ORDER, N.TEMPLATE_ORDER = ATLAS_M, ORDER, TEMPLATE_ORDER

-- ---- the answers (asked once each, remembered for the session) ----
local atlasKnown, templateKnown = {}, {}

-- (forgets every answer: a changed client in the harness, never the game)
function N.ForgetAnswers() atlasKnown, templateKnown = {}, {} end

function N.HasAtlas(name)
    if type(name) ~= "string" then return false end
    local known = atlasKnown[name]
    if known ~= nil then return known end
    local okG, get = pcall(function() return C_Texture and C_Texture.GetAtlasInfo end)
    local ok, info = false, nil
    if okG and type(get) == "function" then ok, info = pcall(get, name) end
    known = (ok and info ~= nil) and true or false
    atlasKnown[name] = known
    return known
end

local holder
local function Holder()
    if holder then return holder end
    local ok, f = pcall(CreateFrame, "Frame", nil, UIParent)
    if not ok or not f then return nil end
    f:SetSize(1, 1)
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 100, -100)
    f:Hide()
    holder = f
    return f
end

function N.HasTemplate(name, kind)
    if type(name) ~= "string" then return false end
    local known = templateKnown[name]
    if known ~= nil then return known end
    local info = C_XMLUtil and C_XMLUtil.GetTemplateInfo
    if info then
        local ok, res = pcall(info, name)
        known = (ok and res ~= nil) and true or false
    else
        -- (no global name, on the one hidden holder, hidden at once, and any event
        -- the template's OnLoad registered is let go, so nothing is left listening)
        local h = Holder()
        local ok, f = false, nil
        if h then ok, f = pcall(CreateFrame, kind or TEMPLATE_2[name] or TEMPLATE_1[name] or "Frame", nil, h, name) end
        known = (ok and f) and true or false
        if ok and f then
            if f.Hide then pcall(f.Hide, f) end
            if f.UnregisterAllEvents then pcall(f.UnregisterAllEvents, f) end
            if f.SetScript then
                pcall(f.SetScript, f, "OnEvent", nil)
                pcall(f.SetScript, f, "OnUpdate", nil)
            end
        end
    end
    templateKnown[name] = known
    return known
end

-- The templates whose OnLoad may start listening to the game: built once by the
-- probe on the hidden holder, then let go of every event
local WATCHED = { SearchBoxTemplate = "EditBox", WowStyle1DropdownTemplate = "DropdownButton" }
N.WATCHED = WATCHED
local WATCH_EVENTS = { "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP", "MODIFIER_STATE_CHANGED", "UI_SCALE_CHANGED",
    "DISPLAY_SIZE_CHANGED", "PLAYER_ENTERING_WORLD", "ADDON_LOADED", "CVAR_UPDATE", "MENU_CLOSED" }
N.WATCH_EVENTS = WATCH_EVENTS

-- Builds a template with no global name under the hidden holder, hides it, notes
-- which watched events it was registered for, then unregisters everything and
-- clears its OnEvent and OnUpdate. Returns built (bool), "event, event" (or "").
function N.BuildAndClean(name, kind)
    local h = Holder()
    if not h then return false, "" end
    local ok, f = pcall(CreateFrame, kind or "Frame", nil, h, name)
    if not (ok and f) then return false, "" end
    if f.Hide then pcall(f.Hide, f) end
    local had = {}
    if f.IsEventRegistered then
        for _, ev in ipairs(WATCH_EVENTS) do
            local okE, on = pcall(f.IsEventRegistered, f, ev)
            if okE and on then had[#had + 1] = ev end
        end
    end
    if f.UnregisterAllEvents then pcall(f.UnregisterAllEvents, f) end
    if f.SetScript then
        pcall(f.SetScript, f, "OnEvent", nil)
        pcall(f.SetScript, f, "OnUpdate", nil)
    end
    return true, table.concat(had, ", ")
end

-- ---- the door ----
function N.Atlas(tex, name, fallbackFile, l, r, t, b)
    if not tex then return nil end
    if tex.SetAtlas and N.HasAtlas(name) then
        local ok = pcall(tex.SetAtlas, tex, name)
        if ok then return "atlas" end
    end
    if fallbackFile and tex.SetTexture then
        pcall(tex.SetTexture, tex, fallbackFile)
        if tex.SetTexCoord then
            if l then pcall(tex.SetTexCoord, tex, l, r, t, b) else pcall(tex.SetTexCoord, tex, 0, 1, 0, 1) end
        end
        return "file"
    end
    return nil
end

function N.Template(name, fallback, kind)
    if N.HasTemplate(name, kind) then return name end
    return fallback
end

-- The first name of ORDER[key] the game knows (class: the class word fills
-- "%s"), or nil
function N.FirstAtlas(key, class)
    local list = ORDER[key]
    if not list then return nil end
    for _, name in ipairs(list) do
        if name:find("%s", 1, true) then
            name = (type(class) == "string" and class ~= "") and name:format(class:lower()) or nil
        end
        if name and N.HasAtlas(name) then return name end
    end
    return nil
end

-- A control's art in ORDER: the modern atlas, then the 1.15.9 one, then the
-- caller's file (with its coords). Returns "atlas" or "file" (or nil).
function N.Pick(tex, key, fallbackFile, l, r, t, b)
    if not tex then return nil end
    local name = N.FirstAtlas(key)
    if name then return N.Atlas(tex, name, fallbackFile, l, r, t, b) end
    return N.Atlas(tex, nil, fallbackFile, l, r, t, b)
end

-- A class's icon: classicon-, then groupfinder-icon-class-, then the round
-- class picture of the character screen cut by the game's own coords
N.CLASS_FALLBACK = "Interface\\TargetingFrame\\UI-Classes-Circles"
function N.ClassIcon(tex, class)
    if not tex then return nil end
    class = ns.SafeStr and ns.SafeStr(class) or (type(class) == "string" and class or nil)
    if type(class) ~= "string" or class == "" then return nil end
    local name = N.FirstAtlas("class", class)
    if name then return N.Atlas(tex, name) end
    local c = type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[class:upper()]
    if c then return N.Atlas(tex, nil, N.CLASS_FALLBACK, c[1], c[2], c[3], c[4]) end
    return N.Atlas(tex, nil, N.CLASS_FALLBACK)
end

-- A template in TEMPLATE_ORDER: the first the game can build (asked once),
-- else the last of the list, which is today's proven one
function N.TemplateFor(key)
    local list = TEMPLATE_ORDER[key]
    if not list then return nil end
    for i = 1, #list - 1 do
        if N.HasTemplate(list[i], list.kind) then return list[i] end
    end
    return list[#list]
end

function N.SpellIcon(spellId, fallbackFile)
    local id = ns.SafeNum and ns.SafeNum(spellId) or tonumber(spellId)
    local icon
    if id then
        -- the modern call first (its first answer is the icon), the older spelling after
        for _, get in ipairs({ C_Spell and C_Spell.GetSpellTexture or false, GetSpellTexture or false }) do
            if get and icon == nil then
                local ok, r = pcall(get, id)
                if ok and r ~= nil and r ~= "" and r ~= 0 then icon = r end
            end
        end
    end
    if icon == nil then
        if fallbackFile == nil then return QUESTION end
        return fallbackFile
    end
    return icon
end

-- The three small pictures of Latest Thoughts. Forever is the 1-60 game: nobody
-- has a flying mount spell, so the flight picture is a fixed mount icon of the
-- player's faction (a taxi's gryphon or wyvern), never a spell asked for.
N.CAMPFIRE_SPELL = 818     -- Basic Campfire
N.CAMPFIRE_FALLBACK = "Interface\\Icons\\Spell_Fire_Fire"
N.FLIGHT_ICON = {
    Alliance = "Interface\\Icons\\Ability_Mount_Gryphon_01",
    Horde = "Interface\\Icons\\Ability_Mount_Wyvern_01",
}
function N.CampfireIcon()
    return N.SpellIcon(N.CAMPFIRE_SPELL, N.CAMPFIRE_FALLBACK)
end
function N.FlightIcon(faction)
    if faction == nil and UnitFactionGroup then
        local ok, f = pcall(UnitFactionGroup, "player")
        faction = ok and ns.SafeStr and ns.SafeStr(f) or (ok and f) or nil
    end
    return N.FLIGHT_ICON[faction] or N.FLIGHT_ICON.Alliance
end

N.FRIENDS_ATLAS = "groupfinder-icon-friend"
N.FRIENDS_FALLBACK = "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon"
-- The "with friends" picture on a texture: the atlas where the game has it, else the file
function N.FriendsIcon(tex)
    return N.Atlas(tex, N.FRIENDS_ATLAS, N.FRIENDS_FALLBACK)
end

-- (Pass 1: the bookmark tabs carry their names only, no game icons; the
-- rail's icon list of fix round 1 is gone)

function N.ItemIcon(itemId)
    local id = ns.SafeNum and ns.SafeNum(itemId) or tonumber(itemId)
    local icon
    if id then
        local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
        if get then
            local ok, r = pcall(get, id)
            if ok then icon = r end
        end
    end
    if icon == nil or icon == "" or icon == 0 then return QUESTION end
    return icon
end

-- ---- the probe: once per session, after entering the world ----
local function Sorted(t) table.sort(t) return t end

function N.Probe()
    local yes, no = {}, {}
    local function Put(ok, label) if ok then yes[#yes + 1] = label else no[#no + 1] = label end end
    for _, name in ipairs(ATLAS_2) do Put(N.HasAtlas(name), "atlas2 " .. name) end
    for _, name in ipairs(ATLAS_3) do Put(N.HasAtlas(name), "atlas3 " .. name) end
    for _, name in ipairs(ATLAS_M) do Put(N.HasAtlas(name), "atlasM " .. name) end
    for name, kind in pairs(TEMPLATE_2) do Put(N.HasTemplate(name, kind), "template2 " .. name) end
    for name, kind in pairs(TEMPLATE_1) do Put(N.HasTemplate(name, kind), "template1 " .. name) end
    -- the two templates to watch are really built (hidden, no name), and what they
    -- were listening to before the clean-up is written down
    for name, kind in pairs(WATCHED) do
        local okB, built, events = pcall(N.BuildAndClean, name, kind)
        Put(okB and built, "built " .. name)
        if okB and built then Put(events == "", "quiet " .. name .. (events ~= "" and (" (had " .. events .. ")") or "")) end
    end
    local layouts = type(NineSliceLayouts) == "table" and NineSliceLayouts or nil
    Put(NineSliceUtil and NineSliceUtil.ApplyLayoutByName and true or false, "fn NineSliceUtil.ApplyLayoutByName")
    Put(NineSliceUtil and NineSliceUtil.ApplyLayout and true or false, "fn NineSliceUtil.ApplyLayout")
    for _, name in ipairs(NINESLICE) do Put(layouts and layouts[name] ~= nil, "nineslice " .. name) end
    Put(ScrollUtil and ScrollUtil.InitScrollBoxListWithScrollBar and true or false,
        "fn ScrollUtil.InitScrollBoxListWithScrollBar")
    Put(NineSliceUtil ~= nil, "fn NineSliceUtil")
    Put(layouts ~= nil, "fn NineSliceLayouts")
    Put(C_Spell and C_Spell.GetSpellTexture and true or false, "fn C_Spell.GetSpellTexture")
    Put(N.SpellIcon(N.CAMPFIRE_SPELL, false) ~= false, "icon campfire spell 818")
    Put(GetSpellTexture and true or false, "fn GetSpellTexture")
    Put(C_Item and C_Item.GetItemIconByID and true or false, "fn C_Item.GetItemIconByID")
    Put(GetItemIcon and true or false, "fn GetItemIcon")
    Put(C_Texture and C_Texture.GetAtlasInfo and true or false, "fn C_Texture.GetAtlasInfo")
    local h = Holder()
    local tex = h and h.CreateTexture and h:CreateTexture(nil, "ARTWORK")
    Put(tex and tex.SetAtlas and true or false, "fn Texture:SetAtlas")
    local fs = h and h.CreateFontString and UI.BookText(h, "OVERLAY", "body", 12)
    Put(fs and fs.SetRotation and true or false, "fn FontString:SetRotation")
    Put(h and h.SetClipsChildren and true or false, "fn Frame:SetClipsChildren")
    -- the fixed flight icons are files: a texture given one says whether it loaded
    if tex and tex.SetTexture then
        for faction, file in pairs(N.FLIGHT_ICON) do
            local okS, res = pcall(tex.SetTexture, tex, file)
            local id = tex.GetTextureFileID and select(2, pcall(tex.GetTextureFileID, tex)) or nil
            Put(okS and res ~= false and (id == nil or (tonumber(id) or 0) > 0), "file flight " .. faction)
        end
    end
    return Sorted(yes), Sorted(no)
end

-- The probe's answers into the self-check: every name, then the modern ones
-- on their own lines, then what each control picked in ORDER
function N.NoteProbe(yes, no)
    if ns.SelfCheckNote then
        ns.SelfCheckNote("native yes", table.concat(yes, ", "))
        ns.SelfCheckNote("native no", table.concat(no, ", "))
        ns.SelfCheckNote("native count", string.format("%d yes, %d no", #yes, #no))
        -- the modern names on their own lines, so they read against the 1.15.9 ones
        local my, mn = {}, {}
        for _, l in ipairs(yes) do if l:find("^atlasM ") then my[#my + 1] = l:sub(8) end end
        for _, l in ipairs(no) do if l:find("^atlasM ") then mn[#mn + 1] = l:sub(8) end end
        ns.SelfCheckNote("native modern yes", table.concat(my, ", "))
        ns.SelfCheckNote("native modern no", table.concat(mn, ", "))
        ns.SelfCheckNote("native modern count", string.format("%d yes, %d no", #my, #mn))
        -- and what each control picked, in ORDER
        local picks = {}
        for key in pairs(ORDER) do
            if key ~= "class" then picks[#picks + 1] = key .. "=" .. tostring(N.FirstAtlas(key) or "file") end
        end
        picks[#picks + 1] = "class(warrior)=" .. tostring(N.FirstAtlas("class", "warrior") or "file")
        for key in pairs(TEMPLATE_ORDER) do picks[#picks + 1] = "template " .. key .. "=" .. tostring(N.TemplateFor(key)) end
        table.sort(picks)
        ns.SelfCheckNote("native picks", table.concat(picks, ", "))
    end
end

local probed = false
ns.On("PLAYER_ENTERING_WORLD", function()
    if probed then return end
    probed = true
    local function Go()
        local ok, yes, no = pcall(N.Probe)
        if not ok then
            if ns.Debug then ns.Debug("info", "native probe failed: " .. tostring(yes)) end
            return
        end
        N.NoteProbe(yes, no)
        if ns.Debug then
            ns.Debug("info", string.format("native probe: %d yes, %d no; no: %s", #yes, #no,
                #no > 0 and table.concat(no, ", ") or "none"))
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(4, Go) else Go() end
end)
