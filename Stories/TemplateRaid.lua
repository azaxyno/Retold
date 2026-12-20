-- Retold - TemplateRaid.lua (1.1.0)
-- The third story template: WOW RAID STORYTELLER. A raid night is told
-- from a crowd of ten, twenty or forty, so the dungeon rules ("every
-- companion is a person", "name a spell at most twice") do not fit it:
-- the template names only the Inner Circle, treats the rest as a host,
-- cuts the night into 3 or 4 acts and never counts in words.
--   * the rules: reading + header/footer + colors come from the shared
--     story rules (Templates.lua), the craft is the raid's own;
--   * the raid "Story plan:" header for the Full Log (ns.RaidPlanHints,
--     registered through M.PlanHints in StoryNotes.lua): Inner Circle vs
--     the Company, acts, first kills, walls, set milestones, spoils.
-- It reads the saved run's raid facts (the frozen contract, Dev/
-- RAID_CONTRACT.md) and, when the raid planner exists, its plan. It
-- stores nothing and never sends anything.
local _, ns = ...

local P = ns.STORY_TEMPLATE_PARTS or {}

-- ---- the rules -------------------------------------------------------

local RULES = ns.STORY_SHARED_RULES or ""
-- reading rules (1-7) stay as they are; the dungeon craft and the level
-- rules are replaced; the book header, footer, colors and format stay
local function Cut(text, from)
    local a = text:find(from, 1, true)
    return a and a or nil
end
local craftAt = Cut(RULES, "THE CRAFT (A STORY, NOT A REPORT)")
local formatAt = Cut(RULES, "STORY BOOK HEADER AND FOOTER (REQUIRED")
local READING = craftAt and RULES:sub(1, craftAt - 1) or ""
local BOOK_FORMAT = formatAt and RULES:sub(formatAt) or ""

local RAID_RULES = [[
THE RAID NIGHT (THESE RULES WIN OVER THE READING RULES ABOVE)

1. The Inner Circle is the cast: the few people the "Story plan:" names (friends, companions, old party mates). They are people with voices, notes and moments. Everyone else is "the Company", a host: it has no names, no faces and no lines. Tell it as a chorus ("the host held the stair", "a hush ran through the company"). Never invent a name, a spell, a deed or a word for anyone in the Company, and never name a Company member from the roster, the loot or the chat. The only exception: a Raid Leader's call listed under "Calls" may be told once, in the background, as "the raid leader called"; never give that person a portrait, an introduction or a second mention.
2. Size in words, never a figure: a small raid is "a small company" or "the band", a middling one "a company" or "the warband", a big one "a host" or "the many". Never "ten", "twenty" or "forty" for the crowd, and never a count of tries, wipes, deaths or bosses in the prose: "again and again" for a wall, "the whole night" for hours. Counts live in the header and footer only.
3. Shape the night in 3 or 4 acts, one chapter each, never one chapter per lord. Cut by the acts the plan lists (the wings of the place, a long break, the wall and what came after). Name acts by what they were (the climb, the wall, the breakthrough, the final push), never "Act 1", and never by an hour of the night the log does not show. Routine lords inside an act are one montage sentence. A first kill, a wall that held, a friend's save and a set piece worn at last each get their moment, slowed down.
4. A wall is endurance, not failure: the same lord beaten back again and again is one rising beat ("again and again they threw themselves at the line"), told with respect, and the night may end on it ("the hall held this time; they would return"). A first kill after many tries is the breakthrough: let the long wait weigh on it. Never write a try-by-try account.
5. The fight is told from the Inner Circle's side: who fell, who was lifted, who held a place. The log has no other player's spells, so never choose a spell for anyone, and never invent a crowd's deeds. Facts the plan gives (how long, how many of the Company fell, which friend was saved) are told as the size of the thing ("a long fight", "half the host lay still"), never as numbers.
6. Spoils: tell at most the three or four items the plan lists, in its order. A piece of a set the recorder is gathering is a quiet, proud moment; a set bonus or a full set is one paragraph of its own (an ember at rest, an old promise kept). Never list loot, never name a stranger's drop, never write a full item name: describe it as the characters see it, and mark the few that matter with [item: <exact name from the log> = <your words>].
7. GROWING STRONGER in a raid: a [LEVEL] line is a small moment, never a number, and only a milestone (every tenth) is told, solemn and brief, wrapped in its level mark; the rest is left out. A raid has no weather to invent. Never say "raid", "boss", "pull", "wipe", "lockout", "tier" or "set bonus" in the prose: say the hall, the lord, the stand, the long fall, the return, the gathered pieces.
8. A "Returned:" or "Previously:" line means this night follows an earlier one: open on what changed in plain words (a lord that fell at last, a further hall, a friend who joined or left), never a retelling.
9. Names: the Inner Circle only. <NAME_RULE>
10. Name the inner circle when they fall, save a friend, or speak, while keeping the rest of the raid as a collective band, warband, or host. A [DEATH] line that ends "(a player)" means the friend fell to another player, not to a creature: say so plainly and never name a creature for it. Tell a friend's fall in one sentence using the lord's own blow or element where the log shows it, never 'went down' or death-for-good.
11. A quote keeps the player's exact words, swearing included: never soften or bleep it. End a chapter on a hook or a quiet image, never a summary. Retold adds its own last page.

]]

local DESCRIPTION = "description: Turn a Retold raid Full Log (a night in a ten, twenty or forty player raid) into a vivid colored chronicle told in acts, naming only the friends who were there and treating the rest of the raid as a host, formatted with WoW color codes (|cffRRGGBB...|r) for Retold's Story Book. Use when the user pastes a Retold log that starts with \"use "

local STRUCTURE = [[
WOW RAID STORYTELLER (RETOLD STORY BOOK)

Turn a Retold raid Full Log into a faithful chronicle of one night in the great halls, colored for Retold's in-game Story Book. Its shape comes from the log's "Story plan:" header.

STRUCTURE

- 3 or 4 chapters, one per act the plan names, in the log's order: the climb, the wall, the breakthrough or the return, the ending. Never one chapter per lord.
- Start where the company gathered; the Inner Circle arrive as friends, the rest as one crowd.
- Name each lord as the log gives it, and describe what it is once if known. Never invent lore, and give a lord no gear the log does not show.
- The ending follows the plan's shape: a lord falls and the spoils are shared, or the night ends on the wall with the way home, never a victory the log does not hold.
]]

local TALE_SIZE_RAID = "A full raid night: 3 to 4 scenes, one per act, about 240 to 320 words (floor 150). A short visit or a single great foe: 2 to 3 scenes, about 160 to 240 words."

local function Build()
    local skill = ns.STORY_SKILLS.raid
    local head = "---\nname: " .. skill .. "\n" .. DESCRIPTION .. skill .. "\" (or says \"Run type: Raid\"), or asks for a raid story.\n---\n\n"
    local tpl = head .. STRUCTURE .. "\n" .. READING .. RAID_RULES .. BOOK_FORMAT .. (P.versionRule or "")
    local nameRule = (P.nameRule and P.nameRule.on) or ""
    -- (plain-text swaps: a rule's own "%" must not be read as a capture)
    local function Swap(text, tag, with)
        local a, b = text:find(tag, 1, true)
        if not a then return text end
        return text:sub(1, a - 1) .. with .. text:sub(b + 1)
    end
    tpl = Swap(tpl, "<NAME_RULE>", nameRule)
    tpl = Swap(tpl, "<TALE_SIZE>", TALE_SIZE_RAID)
    return tpl
end
ns.RAID_STORY_TEMPLATE = Build()

-- ---- the "Story plan:" header of a raid ---------------------------------

local RAID_SHAPE_HINT = {
    the_breakthrough = "the_breakthrough (a lord fell at last after more than one try: the climax is that first kill, the long wait weighs on it, end warm)",
    the_long_night = "the_long_night (one lord held them all night and did not fall: tell the endurance with respect, end on their return to come, never as a failure)",
    the_short_wing = "the_short_wing (a short visit, a wing or a few lords, no last lord and no wall: crisp and purposeful, end where they stopped)",
    the_clean_clear = "the_clean_clear (the hall cleared with little trouble: smooth and veteran, routine lords in montage, one or two moments told in full)",
    the_single_foe = "the_single_foe (one great foe in phases: cut the acts by tries and phases, not by wings)",
    the_steady_road = "the_steady_road (a long night of several lords with little trouble, in a place whose number of lords is not known: steady and unhurried, never called short and never the whole place)",
}
local RAID_HARD_HINT = "the_hard_visit (a short visit, a wing or a few lords, that lost at least one try: not crisp and not easy, tell the lost try with weight and end on the effort, never as a failure)"
local CROWD_WORD = { [10] = "a small company (the band)", [20] = "a company (the warband)", [40] = "a host (the many)" }
local GUARD = "Never invent names, spells or dialogue for the unnamed company: treat them as a chorus, a host, and keep every character moment on the Inner Circle named above. "
    .. "Keep the exact \"Short tale:\", \"Line:\", \"Scene:\" and \"End of short tale\" lines and the footer Retold reads."

local function First(full) return (tostring(full or ""):match("^(%S+)") or tostring(full or "")) end
local function Num(v) return tonumber(v) or 0 end

-- the people of the run, as saved: an array (participants) or a table
-- keyed by id (roster), each with a tier ("inner" or, once, "company")
local function People(adv)
    local src = type(adv.roster) == "table" and next(adv.roster) and adv.roster or adv.participants
    local inner = {}
    if type(src) ~= "table" then return inner end
    local list = {}
    for _, p in pairs(src) do if type(p) == "table" then list[#list + 1] = p end end
    table.sort(list, function(a, b) return tostring(a.name) < tostring(b.name) end)
    for _, p in ipairs(list) do
        if p.tier == "inner" or (p.tier == nil and #list <= 8) then inner[#inner + 1] = p end
    end
    return inner
end

-- a lord's name: the saved boss record, the log's own name, else a plain word
local function LordName(b, id, adv)
    local n = b.name or b.foe
    -- the encounter's own name the run kept (bossInfo is keyed by it)
    if not n and type(adv) == "table" and type(adv.bossInfo) == "table" then
        for name, info in pairs(adv.bossInfo) do
            if type(info) == "table" and tonumber(info.encounter) == tonumber(id) then n = name break end
        end
    end
    if not n and ns.BossNameById then n = ns.BossNameById(id) end
    if not n and ns.narratorBossWords and ns.narratorBossWords.NameOf then n = ns.narratorBossWords.NameOf(id) end
    return ns.SafeStr and ns.SafeStr(n) or n
end

local function SortedBosses(adv)
    local out = {}
    if type(adv.bosses) ~= "table" then return out end
    for id, b in pairs(adv.bosses) do
        if type(b) == "table" then out[#out + 1] = { id = b.encId or id, b = b } end
    end
    -- (the order they were met where the run kept one, else by id; firstKill
    -- is a yes or no in the contract, never an order)
    table.sort(out, function(x, y)
        local a, b = Num(x.b.order or x.b.firstT or x.b.t), Num(y.b.order or y.b.firstT or y.b.t)
        if a ~= b then return a < b end
        return tostring(x.id) < tostring(y.id)
    end)
    return out
end

local function ItemName(h)
    local n = h.name
    if not n and h.itemId and C_Item and C_Item.GetItemNameByID then
        local ok, got = pcall(C_Item.GetItemNameByID, h.itemId)
        if ok then n = ns.SafeStr and ns.SafeStr(got) or got end
    end
    return n
end

-- adv: the saved raid run; plan: the raid planner's plan when it exists
-- (archetype, acts), else nil. Returns the header lines, or nil.
function ns.RaidPlanHints(adv, plan)
    if type(adv) ~= "table" or not adv.isRaid or adv.legacyRaid then return nil end
    local out = { "Story plan (how the built-in book shapes this raid night: tell the Inner Circle, treat the Company as a host, sum up the rest):" }
    local arch = plan and plan.archetype
    if arch then
        local hint = RAID_SHAPE_HINT[arch] or tostring(arch)
        -- a short wing that lost a try is a hard visit: not crisp, told with weight
        if plan and plan.hard and arch == "the_short_wing" then hint = RAID_HARD_HINT end
        out[#out + 1] = "- Shape: " .. hint
    end
    out[#out + 1] = "- Crowd: " .. (CROWD_WORD[Num(adv.raidSize)] or "a company") .. "; never a figure in the prose"

    local inner = People(adv)
    local names = {}
    for _, p in ipairs(inner) do
        local bits = { tostring(p.name or "?") }
        local what = {}
        if p.class and p.class ~= "" then what[#what + 1] = tostring(p.class) end
        if p.role and p.role ~= "" then what[#what + 1] = tostring(p.role) end
        local rel = type(p.relationship) == "string" and p.relationship ~= "" and p.relationship or nil
        if #what > 0 then bits[#bits + 1] = "(" .. table.concat(what, ", ") .. ")" end
        if rel then bits[#bits + 1] = "- " .. rel end
        names[#names + 1] = table.concat(bits, " ")
    end
    out[#out + 1] = "- Inner Circle (the only named people): " .. (#names > 0 and table.concat(names, "; ") or "only the player's character")
    local company = Num(adv.companyCount)
    if company > 0 then out[#out + 1] = "- The Company: " .. company .. " more, headcount only (a host, no names, no lines)" end

    -- the acts, from the planner when it has them
    if plan and type(plan.acts) == "table" and #plan.acts > 0 then
        local acts = {}
        for i, a in ipairs(plan.acts) do
            local t = a.title
            local label = type(t) == "table" and (t.title or t.place or t.boss or t.key) or t or a.key
            acts[#acts + 1] = i .. ". " .. tostring(label or "an act")
        end
        out[#out + 1] = "- Acts (" .. #plan.acts .. "), one chapter each: " .. table.concat(acts, "; ")
    end

    -- first kills and walls (tries are for you; the prose says "again and again")
    local firsts, walls, muted = {}, {}, {}
    for _, e in ipairs(SortedBosses(adv)) do
        local b, nm = e.b, LordName(e.b, e.id, adv) or "a lord of the place"
        local tries = Num(b.tries)
        if b.locked then
            muted[#muted + 1] = nm
        elseif b.killed and b.firstKill and tries >= 2 then
            firsts[#firsts + 1] = nm .. " (first fall after " .. tries .. " tries)"
        elseif b.killed and b.firstKill then
            firsts[#firsts + 1] = nm .. " (first fall)"
        elseif not b.killed and tries >= 4 then
            walls[#walls + 1] = nm .. " (held them through " .. tries .. " tries)"
        elseif b.killed and tries >= 5 then
            walls[#walls + 1] = nm .. " (fell only after " .. tries .. " tries)"
        end
    end
    if #firsts > 0 then out[#out + 1] = "- First kills: " .. table.concat(firsts, "; ") end
    if #walls > 0 then out[#out + 1] = "- Wall: " .. table.concat(walls, "; ") end
    if #muted > 0 then out[#out + 1] = "- Not yet open to them (never a failure): " .. table.concat(muted, ", ") end

    for _, m in ipairs(type(adv.setMilestones) == "table" and adv.setMilestones or {}) do
        if type(m) == "table" and m.kind then
            local how = m.source == "craft" and "crafted, not dropped" or "won in the hall"
            out[#out + 1] = "- Set milestone: " .. tostring(m.kind) .. " of the set " .. tostring(m.setName or "?")
                .. " (" .. how .. ")" .. ((m.kind == "bonus" or m.kind == "full") and ": its own paragraph" or ": a quiet line")
        end
    end
    -- (1.1.0: set steps reached away from a raid since the last raid night)
    for _, m in ipairs(type(adv.pendingMilestones) == "table" and adv.pendingMilestones or {}) do
        if type(m) == "table" and (m.kind == "bonus" or m.kind == "full") then
            out[#out + 1] = "- Set milestone since the last raid night, away from the raid: " .. tostring(m.kind) .. " of the set "
                .. tostring(m.setName or "?") .. ": at most one opening sentence, never told as won tonight"
        end
    end

    local spoils = {}
    for i, h in ipairs(type(adv.lootHighlight) == "table" and adv.lootHighlight or {}) do
        if i > 4 then break end
        local nm = type(h) == "table" and ItemName(h)
        if nm then
            local tag = {}
            if h.isSet then tag[#tag + 1] = "a piece of a set" end
            if h.worn then tag[#tag + 1] = "put on at once" end
            if h.contested then tag[#tag + 1] = "rolled for and lost to a friend" end
            spoils[#spoils + 1] = First(h.who) .. ": " .. nm .. (#tag > 0 and (" (" .. table.concat(tag, ", ") .. ")") or "")
        end
    end
    if #spoils > 0 then out[#out + 1] = "- Spoils worth a line, in this order (nothing else): " .. table.concat(spoils, "; ") end

    local calls = {}
    for _, q in ipairs(type(adv.companyQuotes) == "table" and adv.companyQuotes or {}) do
        if #calls < 2 and type(q) == "table" and q.text then
            local S = ns.narratorSpeech
            local line = S and S.Tidy and S.Tidy(q.text, nil) or tostring(q.text)
            if line and line ~= "" then
                if #line > 90 then line = line:sub(1, 87) .. "..." end
                calls[#calls + 1] = "\"" .. line .. "\""
            end
        end
    end
    if #calls > 0 then out[#out + 1] = "- Calls (the raid leader's, told once in the background, never named): " .. table.concat(calls, "; ") end

    -- a night that follows an earlier one: what changed, as plain facts
    -- (NarratorRaidReturn.lua); a later visit in the same week says so too
    local back = ns.narratorRaidReturn and ns.narratorRaidReturn.Hints and ns.narratorRaidReturn.Hints(adv)
    local lockout = type(adv.lockout) == "table" and adv.lockout or nil
    if back then
        for _, line in ipairs(back) do out[#out + 1] = line end
    elseif lockout and Num(lockout.visitNum) > 1 then
        out[#out + 1] = "- Returned: this is the same place again in the same week; open on what changed (a further hall, a lord that fell, a friend joined or left), never a retelling"
    end
    if type(adv.breaks) == "table" and #adv.breaks > 0 then
        out[#out + 1] = "- The night had a long break: a natural place to end an act"
    end
    out[#out + 1] = "- " .. GUARD
    return out
end
