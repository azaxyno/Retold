local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES OF A FRIEND'S HELP (1.4.0, after Round C)
-- The run's [HELP] lines (Features/People/PartyHelp.lua: a blessing laid on
-- you, food or drink handed over in a trade) become a memory only when the
-- help meant something, read from logged facts alone:
--   asked   the one who got it asked for it shortly before, in words the
--           two-tier table knows as asking for water or a blessing
--   low     the one who got it had dropped near to falling shortly before
--   friend  food or drink from or to a companion you pinned or gave a
--           title: a low filler (small shelves only, Rc.LowFiller)
-- A blessing at the start of a run that nobody asked for is never a
-- memory, and a blessing never comes back on the friend path. No typed
-- word is shown: the item and the spell are the game's own names. One
-- memory a person a book. In character:
--   "Thal handed you Conjured Water when you asked for it in the Deadmines."
--   "Mira laid Arcane Intellect on you when you asked, in Wailing Caverns."
-- Only while the chronicler is on (Rc.On()). Words: Bank_Recall2, help.*.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall

RECALL.help = {
    askWithin = 180,   -- seconds an ask may stand before the help that answers it
    lowWithin = 60,    -- seconds a drop near to falling may stand before the help
    ask = { food = "water", bless = "blessing" },   -- the two-tier keys of an ask
}

local function First(full) return Rc.First(full) end
local function Same(a, b) return a and b and First(a) == First(b) or false end
local function IsMe(ctx, name)
    return ctx.me and name and (ns.SameCharacter(name, ctx.me) or Same(name, ctx.me)) or false
end
local function InParty(ctx, name)
    if type(name) ~= "string" or name == "" then return nil end
    if ctx.party[name] then return name end
    for full in pairs(ctx.party) do
        if Same(full, name) then return full end
    end
    return nil
end

-- the one who got the help asked for it, in words the two-tier table knows
local function Asked(ctx, e, key)
    local T1 = ns.narratorTier1
    if not (T1 and T1.Match and e.t) then return false end
    for _, u in ipairs(ctx.chats) do
        if u.t and u.t <= e.t and e.t - u.t <= RECALL.help.askWithin and Same(u.who, e.target) then
            local ok, k = pcall(T1.Match, { kind = "chat", party = true, text = u.text }, {}, { raw = true })
            if ok and k == key then return true end
        end
    end
    return false
end

-- the one who got it had dropped near to falling (or was pulled back) shortly before
local function Low(ctx, e)
    if not e.t then return false end
    for _, d in ipairs(ctx.events) do
        if (d.kind == "danger" or d.kind == "saved") and d.t and d.t <= e.t and e.t - d.t <= RECALL.help.lowWithin and Same(d.who, e.target) then
            return true
        end
    end
    return false
end

-- a companion you pinned or gave a title to
local function Dear(name)
    local key = ns.CompanionByName and ns.CompanionByName(name)
    local entry = key and RetoldDB and RetoldDB.players and RetoldDB.players[key]
    if type(entry) ~= "table" then return false end
    return entry.pinned and true or ((entry.epithet or "") ~= "")
end

ns.RegisterRecallKind("help", { read = function(story, run, ctx)
    local out, had = {}, {}
    if not (Rc.On and Rc.On()) or (ctx.size or 0) < 2 then return out end
    for _, e in ipairs(ctx.events) do
        if e.kind == "help" and e.who and e.target then
            local what = e.food and "food" or "bless"
            -- you got it from a friend, or a friend got it from you
            local dir, friend
            if IsMe(ctx, e.target) and not IsMe(ctx, e.who) then dir, friend = "me", InParty(ctx, e.who)
            elseif IsMe(ctx, e.who) and not IsMe(ctx, e.target) then dir, friend = "them", InParty(ctx, e.target) end
            local thing = what == "food" and e.item or e.spell
            if friend and thing and thing ~= "" and not had[what .. "|" .. First(friend)] then
                local why
                if Asked(ctx, e, RECALL.help.ask[what]) then why = "asked"
                elseif Low(ctx, e) then why = "low"
                elseif what == "food" and Dear(friend) then why = "friend" end
                if why and not (what == "bless" and dir ~= "me") then
                    had[what .. "|" .. First(friend)] = true
                    local m = { tier = "silver", id = "help|" .. what .. "|" .. First(friend):lower(), who = friend, person = friend,
                        group = "help." .. what .. "." .. dir .. "." .. why,
                        facts = { help = true, [what] = true, [dir] = true, [why] = true },
                        slots = { who = First(friend) }, moment = { words = { First(friend) } } }
                    if what == "food" then m.slots.item = thing else m.slots.spell = thing end
                    out[#out + 1] = m
                    ns.Debug("recall", "help memory: " .. what .. ", " .. dir .. ", " .. why)
                end
            end
        end
    end
    return out
end })
