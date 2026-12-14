local ADDON_NAME, ns = ...

-- =========================================================
-- MEMORIES (1.1.0): which spoken lines are worth remembering
-- A book's recording holds hundreds of chat lines and a handful are
-- worth showing again. This file judges one line among its neighbours:
--
--   Talk.Judge(u, ctx) -> { drop = word }                  never shown, and why
--                      or { score, parts, tier, text, chant, owned, tied, tiedFoe, marked }
--
--   u: a chat line as the writer reads it (NarratorRead.lua): { who, text,
--      t = seconds into the run, channel, combat }
--   ctx: what RecallKinds.lua knows of the run: { chats, events, marks,
--      party = { [name] = true }, me, known = fn(name) }
--
-- L0 never: out of character, an addon's own chatter, a stranger's /say.
-- L1 drops, each with its word: noise, short, long, arranging,
--    manners (a thank-you for the run), link (a line that holds a link).
--    Game words alone never drop a line.
-- L2 the score; 3 and more may be shown (silver), 5 and more is gold.
--    Someone laughing at their own line is no sign of anything; a line
--    spoken in character is.
-- Every list and number is in RECALL.talk, so tuning is data only.
-- A line is shown as it was said: a capital, an end stop, and a trailing
-- smiley or "lol" off. Nothing else is touched.
-- =========================================================
local RECALL = ns.RECALL
local Rc = ns.recall
local Talk = {}
Rc.talk = Talk

local function Set(words)
    local s = {}
    for w in tostring(words):gmatch("%S+") do s[w] = true end
    return s
end

RECALL.talk = {
    silver = 3, gold = 5,
    minWords = 4, maxLetters = 120,
    laughWithin = 30,       -- someone laughed or cheered this soon after ...
    laughLines = 3,         -- ... and no more than this many lines later (a later laugh is at something else)
    afterDeed = 60,         -- said this soon after a boss kill, a wipe or a fall
    ownedLong = 6,          -- an owning-up of this many words counts fully for its wipe or fall
    ownedGold = 5,          -- and a wipe or a fall makes it gold only from this many words
    ownedWithin = 120,      -- an owning-up this soon after a wipe or a fall is tied to it
    panicWithin = 15,       -- (1.3) a shout in capitals this close to a fall (either side) is a cry for help
    panicLetters = 3,       -- (1.3) and holds at least this many letters (a "RUN" counts, a "K" does not)
    echoWithin = 20,        -- (1.3) a second voice takes a chant up within this long
    beforeWithin = 60,      -- (1.3) a lord's fight began within this long after a chant
    noise = Set("r rdy ready inv ty thx thanks np brb afk gg gz grats ok okay k kk yes no ya yep nope lol lmao rofl haha hah hehe xd omw oom sec sorry sry hi hey yo bye cya nice ah oh hm hmm 1 2 3 123 go wait back re done"),
    arranging = { "summon", "invite", "%f[%a]inv%f[%A]", "%f[%a]lfm%f[%A]", "%f[%a]lfg%f[%A]", "%f[%a]roll%f[%A]", "%f[%a]need%f[%A]", "%f[%a]greed%f[%A]",
        "key ?bind", "keybind", "%f[%a]ping%f[%A]", "addon", "%f[%a]lag", "%f[%a]layer", "%d+%s*[%+%-%*/x=]%s*%d+" },
    -- a line that holds a link (an item, an errand) is about the link
    link = { "%[.-%]", "|h" },
    -- good manners at the door: kind, and the same in every book
    manners = { "^than[kx]", "^well than[kx]", "^ty%f[%A]", "^thx", "^tnx", "^cheers", "^welcome", "^you'?re welcome", "^good ?bye", "^bye",
        "^good night", "^gn%f[%A]", "keep you waiting", "for the wait",
        "%f[%a]great run", "%f[%a]good run", "%f[%a]nice run", "%f[%a]fun run", "%f[%a]smooth run", "%f[%a]good group", "%f[%a]great group",
        "%f[%a]nice group", "than[kx]s? for the", "than[kx]s? all", "than[kx]s? guys", "than[kx]s? everyone", "%f[%a]good job", "%f[%a]well played",
        "%f[%a]have a good", "%f[%a]take care" },
    -- small words that are no chant however often they come
    chantSkip = Set("the and for you are that this with just get got not but can was were have has had its it's they them then than to of in on at is it we be so do if or as me my he she his her our your i a an"),
    -- a party member owning up to a slip
    owned = { "forgot", "forget", "my bad", "my fault", "oops", "i still need to", "should have", "shouldn't have", "shouldnt have",
        "didn't see", "didnt see", "did not see", "i thought", "wrong way", "wrong button", "wrong pull", "wrong one" },
    -- (1.3) an owning-up that follows no fall (owned.plain) must say the slip
    -- outright: an errand still to run ("sorry I still need to do the quest")
    -- or a guess ("I thought it was left") owns up only right after a fall
    -- of someone or of the whole party (ownedWithin)
    ownedOutright = { "forgot", "my bad", "my fault", "%f[%a]mb%f[%A]", "oops", "should have", "shouldn't have", "shouldnt have",
        "didn't see", "didnt see", "did not see", "wrong way", "wrong button", "wrong pull", "wrong one" },
    -- (1.3) the one noise word that is a cry when it is shouted in capitals
    -- beside a fall (panicWithin): everywhere else it stays noise
    panicPass = Set("oom"),
    -- words after which "need" is an owning-up, not a roll
    emphasis = { "!", "%f[%u]%u%u%u+%f[%U]" },
    tails = { "lol", "lmao", "rofl", "haha", "hah", "hehe", "xd" },
    -- a line spoken in character is what a book is for: any of these words
    -- (or openings) lifts it (+2: with one more good sign it reaches the bar)
    storied = Set([[behold glorious glory heavens bless blessed blessing ancestors witness mercy bathe ascent hungers thee thou thy
        thine nay hail lads 'tis tis vengeance destiny honour oath sworn valor valour perish elune earthmother sunwell
        brethren sistah brudda milady m'lady fiend fiends wretch wretched triumph onward farewell]]),
    storiedOpen = { "^by the ", "^for the horde", "^for the alliance", "^may the ", "^da " },
}
local K = RECALL.talk

local function Words(low)
    local t = {}
    for w in low:gmatch("[%w']+") do t[#t + 1] = w end
    return t
end

local function Speech() return ns.narratorSpeech end

-- Does the line own up to a slip?
function Talk.Owns(low)
    for _, p in ipairs(K.owned) do
        if low:find(p, 1, true) then return true end
    end
    return false
end

-- (1.3) Does it say the slip outright (no fall needed beside it)?
function Talk.OwnsOutright(low)
    for _, p in ipairs(K.ownedOutright) do
        if low:find(p) then return true end
    end
    return false
end

-- A chant: a word said three times ("pow pow pow"). Stretched letters
-- ("nooooo") lift a line the same way but it stays a plain quote.
function Talk.Chant(text)
    local count = {}
    for _, w in ipairs(Words(tostring(text or ""):lower())) do
        if #w >= 2 and not K.noise[w] and not K.chantSkip[w] then
            count[w] = (count[w] or 0) + 1
            if count[w] >= 3 then return true end
        end
    end
    return false
end
local DEEDS = { bosskill = true, wipe = true, death = true }
local FALLS = { wipe = true, death = true }

-- (1.3) the word a chant repeats
function Talk.ChantWord(text)
    local count = {}
    for _, w in ipairs(Words(tostring(text or ""):lower())) do
        if #w >= 2 and not K.noise[w] and not K.chantSkip[w] then
            count[w] = (count[w] or 0) + 1
            if count[w] >= 3 then return w end
        end
    end
    return nil
end
function Talk.Says(text, word)
    for _, w in ipairs(Words(tostring(text or ""):lower())) do
        if w == word then return true end
    end
    return false
end

-- (1.3) a line in capitals: no small letter in it and enough letters
function Talk.Caps(text)
    text = tostring(text or "")
    if text:find("%l") then return false end
    local _, n = text:gsub("%u", "")
    return n >= K.panicLetters
end

-- (1.3) the nearest fall (a death or a wipe) to the second t, or nil
function Talk.NearFall(ctx, t)
    if not t then return nil end
    local best, gap
    for _, e in ipairs(ctx.events or {}) do
        if FALLS[e.kind] and e.t and math.abs(e.t - t) <= K.panicWithin and (not gap or math.abs(e.t - t) < gap) then
            best, gap = e, math.abs(e.t - t)
        end
    end
    return best
end

-- (1.3) on the walk back: after a fall of the whole party (a wipe) and before
-- the fight that follows it, with nobody raised on the spot in between.
-- Returns whether it was a long way (the writer's own bound) or nil.
function Talk.WalkBack(ctx, t)
    if not t then return nil end
    local wipe
    for _, e in ipairs(ctx.events or {}) do
        if e.kind == "wipe" and e.t and e.t <= t then wipe = e end
    end
    if not wipe then return nil end
    local nextT
    for _, e in ipairs(ctx.events or {}) do
        if e.t and e.t > wipe.t then
            local at = (e.kind == "engage" and e.t) or (e.kind == "fight" and e.t - (tonumber(e.dur) or 0)) or nil
            if at and at > wipe.t and (not nextT or at < nextT) then nextT = at end
        end
    end
    if not nextT or t >= nextT then return nil end
    for _, e in ipairs(ctx.events or {}) do
        if e.kind == "rez" and e.t and e.t >= wipe.t and e.t <= nextT then return nil end
    end
    local bound = ns.narratorPlan and ns.narratorPlan.WAYBACK_LONG or 240
    return (nextT - wipe.t) >= bound and "long" or "short", nextT
end

function Talk.Stretched(text)
    return tostring(text or ""):lower():find("(%a)%1%1%1") ~= nil
end

local function Laughs(text)
    local S = Speech()
    if not S then return false end
    if S.HasLaugh(text) then return true end
    local kind = S.Kind(text)
    return kind == "laugh" or kind == "praise"
end

-- The line as it is shown
function Talk.Tidy(text)
    local S = Speech()
    text = S and S.Clean(text) or tostring(text or "")
    text = S and S.NoSmileys(text) or text
    for _ = 1, 2 do
        local rest, last = text:match("^(.-)[,%s]+([%a]+)[%.!%?]*$")
        local isTail = false
        for _, w in ipairs(K.tails) do if last and last:lower() == w then isTail = true end end
        if isTail and rest ~= "" then text = rest else break end
    end
    text = text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^%l", string.upper)
    if text ~= "" and not text:find("[%.!%?]$") then text = text .. "." end
    return text
end

local function Near(ctx, kinds, from, to)
    for _, e in ipairs(ctx.events or {}) do
        if kinds[e.kind] and e.t and e.t >= from and e.t <= to then return e end
    end
    return nil
end

function Talk.Judge(u, ctx)
    local S = Speech()
    local raw = tostring(u.text or "")
    local who = tostring(u.who or "")
    -- L0
    if ns.IsOocText(raw) or ns.IsAddonChat(raw) or (ns.IsAddonChatMessage and ns.IsAddonChatMessage(raw)) then return { drop = "ooc" } end
    local inParty = ctx.party and (ctx.party[who] or ctx.party[Rc.First(who)])
    if not inParty then return { drop = "stranger" } end
    local text = S and S.Clean(raw) or raw
    local low = text:lower()
    local words = Words(low)
    local own = ctx.me and ns.SameCharacter(who, ctx.me) or false

    local marked = u.marked and true or false
    for _, mk in ipairs(ctx.marks or {}) do
        if u.t and u.t >= (mk.fromT or mk.t) - 1 and u.t <= mk.t + 1 then marked = true break end
    end
    local chant = Talk.Chant(text)
    local softOwned = false
    local owned = #words >= K.minWords and (Talk.Owns(low) or (Rc.On and Rc.On() and Talk.OwnsOutright(low)))
    -- (1.3) with no fall just before it, only a slip said outright owns up
    if owned and Rc.On and Rc.On() and not Talk.OwnsOutright(low) and not (u.t and Near(ctx, FALLS, u.t - K.ownedWithin, u.t)) then
        owned = false
        softOwned = true
    end
    -- who laughed at it: the next few lines only, and soon
    local laughed = 0
    local voices = {}
    local after = 0
    for _, c in ipairs(ctx.chats or {}) do
        if c ~= u and c.t and u.t and c.t > u.t then
            after = after + 1
            if after > K.laughLines or c.t - u.t > K.laughWithin then break end
            if c.who ~= u.who and not voices[c.who] and Laughs(c.text) then
                voices[c.who] = true
                laughed = laughed + 1
            end
        end
    end
    -- spoken in character
    local storied = false
    for _, w in ipairs(words) do
        if K.storied[w] then storied = true break end
    end
    for _, p in ipairs(K.storiedOpen) do
        if not storied and low:find(p) then storied = true end
    end
    -- (the words that count: a "lol" at the end is not one)
    local said = #words
    for i = #words, 1, -1 do
        local tail = false
        for _, w in ipairs(K.tails) do if words[i] == w then tail = true end end
        if tail then said = said - 1 else break end
    end

    -- (1.3) a cry in capitals beside a fall: a fact, no word list. Only
    -- while the chronicler is on; off, the line is judged as ever. (363,
    -- the author 13 Dec: only a line said in combat, the log's "In Combat";
    -- one said after the fight ended is judged as any other line)
    local panicFall
    if Rc.On and Rc.On() and u.combat and Talk.Caps(text) then panicFall = Talk.NearFall(ctx, u.t) end

    -- L1
    local noise = #words > 0
    for _, w in ipairs(words) do
        if not K.noise[w] then noise = false break end
    end
    -- (1.3) "OOM" shouted beside a fall is the cry itself
    local cry = false
    if panicFall then
        for _, w in ipairs(words) do
            if K.panicPass[w] then cry = true break end
        end
    end
    if cry then noise = false end
    if #words == 0 or noise or (S and select(2, S.Kind(text)) and not chant) then return { drop = "noise" } end
    if #text > K.maxLetters then return { drop = "long" } end
    if said < K.minWords and not (chant or marked or panicFall) then return { drop = "short" } end
    if not marked then
        for _, p in ipairs(K.link) do
            if raw:find(p) or text:find(p) then return { drop = "link" } end
        end
        if not owned and not softOwned then
            for _, p in ipairs(K.manners) do
                if low:find(p) then return { drop = "manners" } end
            end
        end
    end
    if not (owned or softOwned or marked or laughed > 0) then
        for _, p in ipairs(K.arranging) do
            if low:find(p) then return { drop = "arranging" } end
        end
    end

    -- L2
    local parts, score = {}, 0
    local function Add(n, why)
        score = score + n
        parts[#parts + 1] = (n > 0 and "+" or "") .. n .. " " .. why
    end
    if marked then Add(3, "marked") end
    if u.card and not marked then Add(2, "kept by the short tale") end
    if laughed >= 1 then Add(2, "laughed at") end
    if laughed >= 2 then Add(2, "by two") end
    if chant then Add(2, "chant") elseif Talk.Stretched(text) then Add(2, "stretched") end
    local tied, tiedFoe, tiedWho, tiedFall
    if owned then
        Add(2, "owns up")
        local e = u.t and Near(ctx, FALLS, u.t - K.ownedWithin, u.t)
        if e then
            tied = e.kind == "wipe" and "wipe" or "fall"
            tiedFoe = e.kind == "wipe" and e.foe or nil
            -- (1.3: the fall it follows, who fell and the foe the log ties it to)
            if e.kind == "death" then tiedWho, tiedFall = e.who, e end
            -- (a short owning-up right after a fall counts for less)
            Add(said >= K.ownedLong and 3 or 2, "after a " .. tied)
        end
    end
    if u.t and Near(ctx, DEEDS, u.t - K.afterDeed, u.t) then Add(2, "after a deed") end
    -- (1.3) a slip-like line that follows no fall is no owning-up, but it is still a line worth keeping
    if softOwned then Add(2, "a slip said plain") end
    if storied then Add(2, "in character") end
    for _, p in ipairs(K.emphasis) do
        if text:find(p) then Add(1, "emphasis") break end
    end
    for name in pairs(ctx.party or {}) do
        local first = Rc.First(name):lower()
        if #first >= 3 and first ~= Rc.First(who):lower() and low:find("%f[%a]" .. first:gsub("%p", "%%%0") .. "%f[%A]") then
            Add(1, "names a friend")
            break
        end
    end
    if not own and ctx.known and ctx.known(who) then Add(1, "a known companion") end
    if panicFall then Add(2, "cries out at a fall") end
    if u.combat and not storied and not panicFall then Add(-1, "mid-fight") end
    if text:find("%?%s*$") then Add(-1, "a question") end
    if own and not (marked or chant or storied) then Add(-1, "own line") end
    if not owned and not softOwned then
        local jargon = S and S.GameWord and S.GameWord(text)
        local J = ns.narrator and ns.narrator.JARGON
        if not jargon and J then
            for _, w in ipairs(words) do if J[w] then jargon = true break end end
        end
        if jargon and not cry then Add(-1, "game talk") end
    end

    local tier = (score >= K.gold and "gold") or (score >= K.silver and "silver") or nil
    return { score = score, parts = parts, tier = tier, text = Talk.Tidy(text), chant = chant, owned = owned, tied = tied, tiedFoe = tiedFoe, tiedWho = tiedWho, tiedFall = tiedFall,
        marked = marked, own = own, laughed = laughed, storied = storied, said = said, panicFall = panicFall,
        walk = (Rc.On and Rc.On()) and select(1, Talk.WalkBack(ctx, u.t)) or nil }
end
