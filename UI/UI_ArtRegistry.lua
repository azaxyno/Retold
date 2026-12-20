-- The art registry of the solo volumes (1.4, milestone 4, package R).
-- One table of keys to the custom pictures under Media\Volumes\, and the
-- readers the pages use (ns.Art.Biome, Moment, Seal, Stamp, Figure). Data only:
-- the pages draw, this file answers "which picture, and how sure".
--
-- A picture is listed in the registry the day it is planned and is "pending"
-- until its file is shipped. Only a key flipped to true in SHIPPED is ever
-- handed out, so the game never shows a missing square. The art drop changes
-- SHIPPED and nothing else; a scenario fails if SHIPPED names a file that is
-- not in Media/. The asset list for the author is Retold-1.4/art/ASSET_MANIFEST.
--
-- Plates (moments and foes) are 512x256, wide, shown without cropping; banners 512x256; icons 128x128.
-- The ladder for a moment, first answer wins (the level says which):
--   "foe"       the foe's own plate (overrides[lower foe name])
--   "moment"    the moment's plate (moments[kind_how], then moments[kind]);
--               an epilogue's own plate (moments.epilogue) after those
--   "biome"     the zone's banner
--   "parchment" the built-in plain paper (a flat texture, tinted by the page)
local ADDON, ns = ...

local A = {}
ns.Art = A

local BASE = "Interface\\AddOns\\Retold\\Media\\Volumes\\"

-- Namespace -> list of keys. The file of a key is <folder>\<key>.png.
-- achievements is declared for later and stays empty.
local KEYS = {
    biomes = { "forest", "haunted_forest", "farmland", "snow", "mountains", "desert", "savanna", "jungle",
        "swamp", "coast", "plaguelands", "volcanic", "badlands", "canyon", "felwood", "endgame_chronicle" },
    moments = { "arrive", "death", "grudge", "revenge", "elite", "rare", "level", "quest_turn", "close_call",
        "gear", "milestone_mount", "milestone_tame", "milestone_mark", "dungeon_link", "stranger_friend",
        "stranger_pug", "stranger_talk", "stranger_duel", "stranger_trade", "stranger_gift", "stranger_craft",
        "stranger_buff", "stranger_save", "stranger_res", "epilogue" },
    -- a foe's own plate, keyed by its name as a file name (see Norm): "Mor'Ladim" -> morladim
    overrides = { "hogger", "morladim", "stitches", "son_of_arugal", "king_bangalash", "echeyakee",
        "lord_kazzak", "azuregos", "devilsaur", "defias_pillager", "old_murk_eye", "vagash", "bellygrub",
        "fizzle_darkstorm", "mazzranache", "humar_the_pridelord", "serena_bloodfeather", "besseleth",
        "sharptalon", "fozruk", "cyclonian", "broken_tooth", "somnus", "old_cliff_jumper", "volchan",
        "teremus_the_devourer", "araj_the_summoner", "crimson_courier", "frostmaul_giant", "deathclasp" },
    seals = { "bound", "revenge", "achievement" },
    stamps = { "settled", "unfinished", "marked", "first" },
    -- the small hand-inked picture of a card or a map pin, 128x128 (one per kind of moment)
    icons = { "arrive", "level", "death", "grudge", "revenge", "elite", "rare", "close_call", "quest_turn", "gear",
        "mount", "tame", "mark", "dungeon_link", "stranger_talk", "stranger_buff", "stranger_save", "stranger_duel",
        "stranger_pug", "stranger_friend", "stranger_gift", "stranger_res", "epilogue" },
    -- two small utilities: a soft glow behind an open grudge, and a plain warm paper to fall back on
    effects = { "ember_glow", "parchment_base" },
    achievements = {},
}
A.KEYS = KEYS

-- Foes known by their kind, not one name: any foe whose name holds these words as whole
-- words takes the plate ("Ironhide Devilsaur", "Tyrant Devilsaur" -> devilsaur)
local BY_KIND = { "devilsaur", "defias_pillager", "frostmaul_giant" }
A.BY_KIND = BY_KIND

-- The shipped files: "namespace.key" = true. The whole 1.4 art pack has landed (18 Dec): 16
-- banners, 25 moment plates, 30 foe plates, 3 seals, 4 stamps, 23 icons and the 2 effects.
-- A key planned later goes in PENDING ("space.key" = true) until its file is in Media.
local PENDING = {}
local SHIPPED = {}
for _, space in ipairs({ "icons", "moments", "overrides", "seals", "stamps", "biomes", "effects" }) do
    for _, k in ipairs(KEYS[space]) do
        local id = space .. "." .. k
        if not PENDING[id] then SHIPPED[id] = true end
    end
end
A.shipped = SHIPPED

-- The built-in answers when nothing custom is shipped (all files already in Media/)
A.PARCHMENT = "Interface\\Buttons\\WHITE8X8"        -- a flat plate: the page tints it
A.PARCHMENT_COLOR = { 0.93, 0.87, 0.72 }
A.SEAL_FALLBACK = "Interface\\AddOns\\Retold\\Media\\Book\\seal.png"
A.STAMP_FALLBACK = "Interface\\AddOns\\Retold\\Media\\Book\\stamp-rim.png"

-- The bottom of every ladder: the drawn warm paper once it is shipped, else the flat plate
-- (the second answer says which: "paper" or "flat")
function A.Parchment()
    local p = A.Path("effects", "parchment_base")
    if p then return p, "paper" end
    return A.PARCHMENT, "flat"
end

-- The soft glow behind an open grudge, or nil while it is pending
function A.EmberGlow() return A.Path("effects", "ember_glow") end

-- In-game proof: what the game made of a picture it was handed. Call right after
-- SetTexture with what it returned; one line per file per session, and the self-check
-- keeps "art loaded" / "art not loaded" so the next logout shows which files drew.
-- (1.4 UI overhaul, package 0) every folder of custom art is proven, not only the
-- volumes: Media\Volumes\ (short name from the space down) and the three new spaces'
-- folders (short name from the folder down: "StudyV2\room-day.png")
local PROBED_FOLDERS = { "Volumes", "StudyV2", "UI", "AwayV2" }
A.PROBED_FOLDERS = PROBED_FOLDERS
local function ShortOf(path)
    for _, folder in ipairs(PROBED_FOLDERS) do
        local rest = path:match("\\Media\\" .. folder .. "\\(.+)$")
        if rest then return folder == "Volumes" and rest or (folder .. "\\" .. rest) end
    end
    return nil
end
A.ProbeShort = ShortOf
local probed = {}
function A.Probe(tex, ok, path, where)
    if type(path) ~= "string" or probed[path] then return end
    local short = ShortOf(path)
    if not short then return end
    probed[path] = true
    local fid, got
    pcall(function()
        if tex and tex.GetTextureFileID then fid = tex:GetTextureFileID() end
        if tex and tex.GetTexture then got = tex:GetTexture() end
    end)
    local loaded = ok ~= false and (got ~= nil or fid ~= nil)
    if ns.Debug then
        ns.Debug("ui", string.format("art file %s at %s: SetTexture %s, file id %s, texture %s -> %s", short,
            tostring(where), tostring(ok), tostring(fid), tostring(got), loaded and "loaded" or "NOT loaded"))
    end
    -- the folders that drew (a short list), and every file that did not (the one to read)
    if ns.SelfCheckSeen then
        if loaded then ns.SelfCheckSeen("art loaded from", short:match("^([^\\]+)") or short)
        else ns.SelfCheckSeen("art not loaded", short) end
    end
end

-- SetTexture with the probe: returns what SetTexture returned
function A.SetTex(tex, path, where)
    if not (tex and tex.SetTexture) then return false end
    local ok, r = pcall(tex.SetTexture, tex, path)
    A.Probe(tex, ok and r, path, where)
    return ok and r
end

local SEAL_ALIAS = { crimson_revenge = "revenge", gold_bound = "bound", achievement_gold = "achievement" }

-- A name as a key: lower case, spaces and hyphens become "_", every other mark (an
-- apostrophe, a dot) is dropped: "Mor'Ladim" -> morladim, "Old Murk-Eye" -> old_murk_eye
local function Norm(name)
    local f = tostring(name):lower():gsub("[%s%-]+", "_"):gsub("[^%w_]", ""):gsub("^_+", ""):gsub("_+$", "")
    return f
end
A.Norm = Norm

-- File name of a key
local function FileOf(space, key)
    return BASE .. space .. "\\" .. Norm(key) .. ".png"
end
A.FileOf = FileOf

local known = {}        -- "space.key" -> true, built from KEYS
for space, list in pairs(KEYS) do
    for _, k in ipairs(list) do known[space .. "." .. k] = true end
end

-- The path of a shipped key, or nil (pending or unknown)
function A.Path(space, key)
    if type(key) ~= "string" then return nil end
    local id = space .. "." .. key
    if known[id] and SHIPPED[id] then return FileOf(space, key) end
    return nil
end

-- Which keys are pending, for the self-check and the manifest: list of "space.key"
function A.Pending()
    local out = {}
    for id in pairs(known) do if not SHIPPED[id] then out[#out + 1] = id end end
    table.sort(out)
    return out
end

-- One debug line per key per session: which step answered
local told = {}
local function Told(id, level)
    if told[id] then return end
    told[id] = true
    if ns.Debug then ns.Debug("info", "art " .. id .. ": " .. tostring(level)) end
end

local function Low(s)
    s = ns.SafeStr and ns.SafeStr(s) or (type(s) == "string" and s or nil)
    return s and s ~= "" and s:lower() or nil
end

-- The banner key of a volume: "endgame_chronicle" for a month, else its zone's biome
function A.BiomeKey(vol)
    if type(vol) ~= "table" then return nil end
    if vol.mode == "endgame" or (type(vol.key) == "string" and vol.key:sub(1, 8) == "endgame:") then
        return "endgame_chronicle"
    end
    return A.BiomeOfMap(vol.mapId)
end

function A.BiomeOfMap(mapId)
    local row = ns.SoloZone and ns.SoloZone(mapId)
    return row and row.biome or nil
end

-- path, level for a volume's banner: "biome" or "parchment"
function A.Biome(vol)
    local key = A.BiomeKey(vol)
    local p = key and A.Path("biomes", key)
    if p then Told("biomes." .. key, "biome") return p, "biome" end
    Told("biomes." .. tostring(key), "parchment")
    return A.Parchment(), "parchment"
end

-- The foe plate key of a foe's name: its own name first, then a kind its name holds, or nil.
-- Never throws (a secret name reads as none).
function A.FoeKey(name)
    local low = Low(name)
    if not low then return nil end
    local n = Norm(low)
    if n == "" then return nil end
    if known["overrides." .. n] then return n end
    local wrapped = "_" .. n .. "_"
    for _, k in ipairs(BY_KIND) do
        if wrapped:find("_" .. k .. "_", 1, true) then return k end
    end
    return nil
end

-- The key a beat's plate is looked up under, first the specific one
function A.MomentKeys(beat)
    if type(beat) ~= "table" then return {} end
    local kind = type(beat.kind) == "string" and beat.kind or nil
    local out = {}
    if kind and type(beat.how) == "string" then out[#out + 1] = kind .. "_" .. beat.how end
    if kind then out[#out + 1] = kind end
    if beat.isEpilogue then out[#out + 1] = "epilogue" end
    return out
end

-- path, level for a moment's plate (beat, and its volume when the biome is wanted).
-- A beat in a zone the volume does not know still takes the biome of its own map.
function A.Moment(beat, vol)
    if type(beat) ~= "table" then return A.Parchment(), "parchment" end
    local foeKey = A.FoeKey(beat.foe)
    local p = foeKey and A.Path("overrides", foeKey)
    if p then Told("overrides." .. foeKey, "foe") return p, "foe" end
    for _, k in ipairs(A.MomentKeys(beat)) do
        p = A.Path("moments", k)
        if p then Told("moments." .. k, "moment") return p, "moment" end
    end
    local bk = A.BiomeKey(vol) or A.BiomeOfMap(beat.mapId)
    p = bk and A.Path("biomes", bk)
    if p then Told("biomes." .. bk, "biome") return p, "biome" end
    Told("moments." .. tostring(beat.kind), "parchment")
    return A.Parchment(), "parchment"
end

-- What a page needs to draw the foe's 3D figure when no plate answered.
-- Data only: the creature id, or nil (a player, an unknown or a secret id).
function A.Figure(beat)
    if type(beat) ~= "table" or beat.isPlayer then return nil end
    local id = ns.SafeNum and ns.SafeNum(beat.creatureId) or tonumber(beat.creatureId)
    if type(id) == "number" and id > 0 then return id end
    return nil
end

-- path, level for a wax seal: "seal" (the custom one) or "builtin" (the plain ring seal)
function A.Seal(style)
    style = SEAL_ALIAS[style] or style
    local p = A.Path("seals", style)
    if p then Told("seals." .. tostring(style), "seal") return p, "seal" end
    Told("seals." .. tostring(style), "builtin")
    return A.SEAL_FALLBACK, "builtin"
end

-- path, level for an ink stamp (a ledger mark)
function A.Stamp(style)
    local p = A.Path("stamps", style)
    if p then Told("stamps." .. tostring(style), "stamp") return p, "stamp" end
    Told("stamps." .. tostring(style), "builtin")
    return A.STAMP_FALLBACK, "builtin"
end

-- ---- card and pin icons (the 23 hand-inked 128x128 pictures) ----
-- The old ink icons stand in for a key whose file is not shipped yet.
local TALE = "Interface\\AddOns\\Retold\\Media\\Tale\\"
local INK = { arrive = "ink-door", level = "ink-up", death = "ink-death", grudge = "ink-fight",
    revenge = "ink-boss-comeback", elite = "ink-boss-fall", rare = "ink-boss-fall", close_call = "ink-down",
    quest_turn = "ink-letter", gear = "ink-loot", mount = "ink-loot", tame = "ink-loot", mark = "ink-quill",
    dungeon_link = "ink-letter", stranger_talk = "ink-people", stranger_buff = "ink-people",
    stranger_save = "ink-people", stranger_duel = "ink-fight", stranger_pug = "ink-bond",
    stranger_friend = "ink-bond", stranger_gift = "ink-people", stranger_res = "ink-people", epilogue = "ink-time" }
A.INK_ICON = INK

local HOW = { talk = "stranger_talk", buff = "stranger_buff", save = "stranger_save", duel = "stranger_duel",
    pug = "stranger_pug", friend = "stranger_friend", gift = "stranger_gift", trade = "stranger_gift",
    craft = "stranger_gift", res = "stranger_res" }
-- a card's arc, when no beat of it is at hand
local ARC = { arrival = "arrive", ["return"] = "arrive", fall = "death", debt = "grudge", settled = "revenge",
    named = "elite", stranger = "stranger_talk", company = "stranger_friend", road = "level", edge = "close_call",
    errand = "quest_turn", kept = "gear", mark = "mark", tale = "dungeon_link", later = "epilogue" }

local function IconOfBeat(b)
    if b.isEpilogue then return "epilogue" end
    local kind, how = b.kind, b.how
    if kind == "stranger" then return HOW[how] or "stranger_talk" end
    if kind == "milestone" then return (how == "mount" or how == "tame" or how == "mark") and how or "mark" end
    if kind and known["icons." .. kind] then return kind end
    return nil
end

-- The icon key of a beat or of a card (a card's own beats first, then its arc and art). Never throws.
function A.IconKey(x)
    if type(x) ~= "table" then return nil end
    -- the second value says where a card's key came from: "art" (its lead beat), "how", "arc" (the fallback) or "beat"
    local ok, key, from = pcall(function()
        if x.isEpilogue or x.epilogue then return "epilogue" end
        if type(x.beats) == "table" and type(x.beats[1]) == "table" then
            local lead = x.arc == "debt" and nil or x.beats[1]
            if x.arc == "debt" then
                for _, b in ipairs(x.beats) do if b.kind == "grudge" then lead = b break end end
                lead = lead or x.beats[1]
            end
            return IconOfBeat(lead)
        end
        if x.kind then return IconOfBeat(x) end
        -- a card (ns.VolumeCards): its lead beat's kind first, then how a stranger or a milestone came, the arc last
        local art = x.art
        if type(art) == "string" and known["icons." .. art] then return art, "art" end
        if art == "stranger" then return HOW[x.how] or "stranger_talk", "how" end
        if art == "milestone" then return (x.how == "mount" or x.how == "tame" or x.how == "mark") and x.how or "mark", "how" end
        if x.how and HOW[x.how] and (x.arc == "stranger" or x.arc == "company") then return HOW[x.how], "how" end
        return ARC[x.arc or ""], "arc"
    end)
    if not ok or not key then return nil end
    from = from or "beat"
    if from ~= "beat" and x.id ~= nil then A.TellCardIcon(x.id, key, from) end
    return key, from or "beat"
end

-- The self-check's "volume icons" line: cards drawn this session by icon name, and how many fell back to the arc
local cardIcon, iconCount, iconFell = {}, {}, 0
function A.TellCardIcon(id, key, from)
    local k = tostring(id)
    if cardIcon[k] == key then return end
    if cardIcon[k] then iconCount[cardIcon[k]] = (iconCount[cardIcon[k]] or 1) - 1 end
    cardIcon[k] = key
    iconCount[key] = (iconCount[key] or 0) + 1
    if from == "arc" then iconFell = iconFell + 1 end
    if not ns.SelfCheckNote then return end
    local parts = {}
    for name, n in pairs(iconCount) do if n > 0 then parts[#parts + 1] = name .. " " .. n end end
    table.sort(parts)
    ns.SelfCheckNote("volume icons", table.concat(parts, ", ") .. "; fell back to the arc " .. iconFell)
end

-- path, level for an icon: "icon" (the hand-inked one) or "ink" (the old stand-in; the plain star when no key)
function A.Icon(key)
    local p = type(key) == "string" and A.Path("icons", key)
    if p then Told("icons." .. key, "icon") return p, "icon" end
    Told("icons." .. tostring(key), "ink")
    return TALE .. ((type(key) == "string" and INK[key]) or "ink-star") .. ".png", "ink"
end

-- The self-check line: how many pictures are shipped of how many planned
function A.Count()
    local total, shipped = 0, 0
    for id in pairs(known) do
        total = total + 1
        if SHIPPED[id] then shipped = shipped + 1 end
    end
    return shipped, total
end

if ns.Debug then
    local s, t = A.Count()
    ns.Debug("info", string.format("art registry: %d of %d volume pictures shipped", s, t))
end
