local ADDON_NAME, ns = ...

-- =========================================================
-- Slice tabs (0.8.0: split out of Core.lua): the saved tabs of the Copy
-- view. What a tab can hold is defined in Core.lua (ns.TAB_SECTIONS,
-- ns.CHAT_SOURCES, ns.DEFAULT_TABS).
-- =========================================================

local function CloneDefaultTabs()
    local copy = {}
    for _, t in ipairs(ns.DEFAULT_TABS) do
        local item = {}
        for k, v in pairs(t) do item[k] = v end
        table.insert(copy, item)
    end
    return copy
end
ns.CloneDefaultTabs = CloneDefaultTabs

function ns.ResetDefaultTabs()
    RetoldDB.tabs = CloneDefaultTabs()
    ns.state.selectedOptionTabId = RetoldDB.tabs[1].id
    ns.state.activeFilter = RetoldDB.tabs[1].id
    RetoldDB.lastSliceId = RetoldDB.tabs[1].id
end

function ns.GetTabConfig(tabId)
    ns.EnsureDB()
    for _, t in ipairs(RetoldDB.tabs) do
        if t.id == tabId then return t end
    end
    return RetoldDB.tabs[1]
end

-- =========================================================
-- Slice tab data (0.6.1): the Slice Tabs page changes tabs only through
-- these. Tabs and everything in them stay fully editable.
-- =========================================================
local function TabIndex(tabId)
    for idx, t in ipairs(RetoldDB.tabs) do
        if t.id == tabId then return idx, t end
    end
    return nil
end

-- A new custom tab (chat and the line to you, like the Chat tab). Returns its id.
function ns.AddTab()
    ns.EnsureDB()
    local t = { id = "CUSTOM_" .. tostring(time()) .. "_" .. tostring(math.random(10, 99)),
        label = "Custom " .. tostring(#RetoldDB.tabs + 1), prefix = ns.DEFAULT_TRIGGER }
    for _, k in ipairs(ns.TAB_FLAGS) do t[k] = false end
    t.incDirect, t.incTarget, t.incSocial, t.incJournal = true, true, true, true
    table.insert(RetoldDB.tabs, t)
    return t.id
end

-- Saves a tab's name, Skill Call and flags. fields: label, prefix, and flag = true/false
function ns.SaveTab(tabId, fields)
    local _, t = TabIndex(tabId)
    if not t then return nil end
    local lbl = ((fields.label or ""):gsub("||", "|")):match("^%s*(.-)%s*$")
    if lbl ~= "" then t.label = lbl end
    if fields.prefix ~= nil then t.prefix = ((fields.prefix or ""):gsub("||", "|")):match("^%s*(.-)%s*$") end
    for _, k in ipairs(ns.TAB_FLAGS) do
        if fields[k] ~= nil then t[k] = fields[k] and true or false end
    end
    return t
end

-- Moves a tab up (-1) or down (+1)
function ns.MoveTab(tabId, delta)
    local idx = TabIndex(tabId)
    local to = idx and idx + delta
    local tabs = RetoldDB.tabs
    if not idx or to < 1 or to > #tabs then return false end
    tabs[idx], tabs[to] = tabs[to], tabs[idx]
    return true
end

-- Deletes a tab (one always stays). Returns the removed tab, or nil and why.
function ns.DeleteTab(tabId)
    local tabs = RetoldDB.tabs
    if #tabs <= 1 then return nil, "Keep at least one slice tab." end
    local idx = TabIndex(tabId)
    if not idx then return nil, "Pick a tab first." end
    local removed = table.remove(tabs, idx)
    if ns.state.activeFilter == removed.id then ns.state.activeFilter = tabs[1].id end
    if RetoldDB.lastSliceId == removed.id then RetoldDB.lastSliceId = tabs[1].id end
    if ns.state.selectedOptionTabId == removed.id then ns.state.selectedOptionTabId = tabs[1].id end
    return removed
end
