local ADDON_NAME, ns = ...
local UI = ns.UI

-- =========================================================
-- THE QUILL in the inkwell on the table (0.8.2; it was a brass plaque
-- above the fire): "Chronicle a new adventure". A click starts a
-- recording; while one runs, a click (either button) opens its menu:
-- Pause, Mark this moment, Stop. Stopping asks first, and
-- then "Write this story now?" comes as it always did.
-- While a run records, the quill leaves the inkwell and writes on the
-- ledger (UI_DeskQuill.lua). Under the mouse the quill catches the light
-- like everything in the room (UI_RoomHints.lua), and its tooltip says
-- what a click does, and the place and the time of a recording.
-- =========================================================
local R = UI.room
local T = UI.ROOM_THEME

-- "Stonetalon Mountains" for a run: its dungeon, its zone, or its name
local function Place(run)
    local s = run.instanceName or run.zone or run.title or "Adventure"
    return tostring(s)
end

-- What the quill does now (also what the tests read)
function UI.QuillState()
    local run = ns.GetActiveAdventure()
    if not run then return "idle" end
    return run.paused and "paused" or "recording"
end

local function Elapsed(run)
    local secs = math.max(0, time() - (run.startTime or time()))
    return string.format("%d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60)
end

-- End this adventure? End (saved to the Journal), Discard (nothing of it
-- is kept, at once: one Discard is final) or Keep recording (also Escape)
local function AskStop(run)
    UI.ShowPrompt("|cffffd100End this adventure?|r\n|cffd7c4a3End saves " .. tostring(run.title or "it") ..
        " to your Journal, waiting for its story. Discard throws it away.|r",
        "End adventure", function() if Retold_EndRun then Retold_EndRun() end end,
        "|cffff8a8aDiscard|r", function()
            if ns.GetActiveAdventure() ~= run then return end
            local ok, msg = ns.DiscardActiveRun()
            UI.SetStatus(ok and ("Discarded " .. msg .. ".") or msg, ok and "info" or "error")
        end,
        "Keep recording", nil)
end

local quill
function UI.OpenQuillMenu()
    local run = ns.GetActiveAdventure()
    if not run or not quill then return end
    UI.OpenMenu(quill, {
        { text = tostring(run.title or "Adventure"), head = true },
        { text = run.paused and "|cff5cb85cResume|r" or "Pause", fn = function() Retold_ToggleRunPause() UI.RefreshQuill() end },
        { text = "Mark this moment", disabled = run.paused, fn = function()
            local ok, msg = ns.MarkOwnMoment(nil)
            UI.SetStatus(msg, ok and "good" or "error")
        end },
        { text = "|cffff8a8aStop...|r", fn = function() AskStop(run) end },
    }, { width = 190 })
end

quill = R.AddSpot("quill", {
    label = function()
        local run = ns.GetActiveAdventure()
        if not run then return "Chronicle a new adventure" end
        return run.paused and "Paused" or "Recording..."
    end,
    tip = function()
        local run = ns.GetActiveAdventure()
        if not run then
            return { "Click to start recording a solo tale. The quill writes down your deeds until you stop.",
                "Dungeons and outings with a party are written down by themselves (Options > Recording)." }
        end
        return { tostring(run.title or "Adventure"),
            Place(run) .. ", " .. Elapsed(run) .. (run.paused and ", paused" or ""),
            run.paused and "The quill rests. Recording paused." or "The quill is writing down your deeds.",
            "Click: pause, mark this moment, or stop (asks first)." }
    end,
    onClick = function()
        if not ns.GetActiveAdventure() then
            if Retold_StartRun then Retold_StartRun() end
        else
            UI.OpenQuillMenu()
        end
        UI.RefreshQuill()
    end,
})
UI.quill = quill

-- (shown while a run records, for the check below)
UI.quillWatch = CreateFrame("Frame", nil, R.stage)
UI.quillWatch:Hide()

function UI.RefreshQuill()
    local state = UI.QuillState()
    UI.quillWatch:SetShown(state ~= "idle")
    -- 0.8.3: the quill writes on the ledger while it records (UI_DeskQuill.lua)
    if UI.deskQuill then UI.deskQuill.Sync(state) end
    if state ~= UI.quillSaid then
        UI.quillSaid = state
        ns.Debug("ui", "quill: " .. state)
        if ns.SelfCheckSeen then ns.SelfCheckSeen("quill", state) end
    end
end

ns.Listen("runChanged", function() UI.RefreshQuill() end)
if ns.OnRun then ns.OnRun("ended", function() UI.RefreshQuill() end) end
-- (while a run records, it checks once a second that the run goes on)
do
    local acc = 0
    UI.quillWatch:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 1 then return end
        acc = 0
        UI.RefreshQuill()
    end)
end
ns.On("PLAYER_LOGIN", function() UI.RefreshQuill() end)
