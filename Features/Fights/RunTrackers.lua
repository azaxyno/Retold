local ADDON_NAME, ns = ...

-- =========================================================
-- Extra run telemetry, still without the combat log (0.3.1):
--  * [SPELL]      spells your party casts in combat (UNIT_SPELLCAST_SUCCEEDED)
--  * [BOSS CAST]  what a boss casts (boss1-5, target, focus, nameplates)
--  * [CC]         party members charmed, feared, stunned, polymorphed ...
--  * [PET]        pets badly hurt, dying and coming back
--  * [INTERRUPT]  a party member cuts off a boss's or an elite's cast (0.8.0)
-- Only while a run records inside a dungeon or raid. Every tracker is
-- throttled, wrapped in pcall, and skips values the client hides as secret.
-- =========================================================
ns.RegisterLogCat("combat", "interrupts")
do
    local reported = false

    local T = {
        GROUP = { player = true, party1 = true, party2 = true, party3 = true, party4 = true },
        PETS = { pet = "player", partypet1 = "party1", partypet2 = "party2", partypet3 = "party3", partypet4 = "party4" },
        SKIP_SPELLS = { ["Auto Shot"] = true, ["Shoot"] = true, ["Attack"] = true, ["Auto Attack"] = true },
        SPELL_UNIT_CD = 30, SPELL_GAP = 1.0, WORLD_SPELL_CD = 60, WORLD_SPELL_GAP = 3.0,
        BOSS_CAST_CD = 12,
        -- 0.8.0: spells that cut off a cast, and the last one each person used
        KICKS = { ["kick"] = true, ["pummel"] = true, ["shield bash"] = true, ["counterspell"] = true,
            ["earth shock"] = true, ["wind shear"] = true, ["spell lock"] = true, ["silence"] = true,
            ["feral charge"] = true, ["skull bash"] = true, ["rebuke"] = true, ["mind freeze"] = true,
            ["muzzle"] = true, ["counter shot"] = true, ["silencing shot"] = true, ["arcane torrent"] = true,
            ["spear hand strike"] = true, ["solar beam"] = true, ["deadly throw"] = true },
        kick = nil, kickLineAt = {},
        BIG_CD = { ["bestial wrath"] = true, ["rapid fire"] = true, ["recklessness"] = true, ["shield wall"] = true,
            ["last stand"] = true, ["avenging wrath"] = true, ["divine shield"] = true, ["lay on hands"] = true,
            ["divine intervention"] = true, ["icy veins"] = true, ["arcane power"] = true, ["combustion"] = true,
            ["evocation"] = true, ["ice block"] = true, ["innervate"] = true, ["tranquility"] = true, ["rebirth"] = true,
            ["bloodlust"] = true, ["heroism"] = true, ["power infusion"] = true, ["adrenaline rush"] = true,
            ["blade flurry"] = true, ["evasion"] = true, ["vanish"] = true, ["feign death"] = true, ["death wish"] = true,
            ["barkskin"] = true, ["metamorphosis"] = true, ["soulstone resurrection"] = true, ["fear ward"] = true,
            ["mana tide totem"] = true, ["reincarnation"] = true, ["shadowfiend"] = true, ["guardian spirit"] = true },
        spellAt = {}, lastSpell = 0, bossCastAt = {}, bossStartAt = {},
        cc = {}, charmed = {}, auraScanAt = {}, pets = {},
        CC_WORDS = { "polymorph", "fear", "psychic scream", "intimidating shout", "howl of terror", "death coil",
            "sap", "gouge", "blind", "kidney shot", "cheap shot", "hammer of justice", "repentance", "hibernate",
            "entangling roots", "frost nova", "freezing trap", "scatter shot", "wyvern sting", "seduction",
            "banish", "mind control", "hex", "cyclone", "bash", "war stomp", "concussion blow", "stun",
            "sleep", "knockdown", "terrify", "horror", "petrify", "silence", "shackle", "charm", "dominat",
            "paralyz", "frozen", "freeze", "web", "net", "trance", "sheep" },
    }

    -- 0.4.0: open-world runs are tracked too, with stricter throttles.
    -- Returns the run and whether it is inside a dungeon or raid.
    local function Recording()
        local run = ns.GetActiveAdventure()
        if not run or run.paused then return nil end
        local _, inInstance = ns.InstanceKind()
        return run, inInstance
    end

    local function ShortName(unit)
        local n = ns.StripRealm(UnitName(unit))
        if not n or n == "" then return nil end
        return (ns.ResolveCanonicalPlayerName(n)) or n
    end

    local function SpellName(spellID)
        return ns.SpellName(ns.SafeNum(spellID))
    end

    local function GroupInCombat()
        if UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat("player")) == true then return true end
        for i = 1, 4 do
            local u = "party" .. i
            if UnitExists(u) and UnitAffectingCombat and ns.SafeBool(UnitAffectingCombat(u)) == true then return true end
        end
        return false
    end

    local function TargetSuffix(unit, word)
        local tu = unit .. "target"
        if not UnitExists(tu) or (UnitIsUnit and ns.SafeBool(UnitIsUnit(tu, unit)) == true) then return "" end
        local n = ns.SafeStr(UnitName(tu))
        return n and (" " .. word .. " " .. ns.StripRealm(n)) or ""
    end

    -- 0.8.0: a spell cast on a party member (a heal, a shield), so a save
    -- names who pulled them back; and an interrupt waiting for its foe's cast to stop
    local function NoteHelp(unit, who, spell)
        local tu = unit .. "target"
        if not UnitExists(tu) or ns.SafeBool(UnitIsPlayer(tu)) ~= true or ns.SafeBool(UnitCanAttack("player", tu)) == true then return end
        local target = ShortName(tu)
        if target then ns.NoteHelpCast(target, who, spell) end
    end

    -- [SPELL] party casts, pets included
    local function OnPartySpell(run, unit, spellID, inInstance)
        if not GroupInCombat() then return end
        if not T.PETS[unit] then
            local who0, spell0 = ShortName(unit), SpellName(spellID)
            if who0 and spell0 then
                NoteHelp(unit, who0, spell0)
                if T.KICKS[spell0:lower()] then T.kick = { who = who0, spell = spell0, at = GetTime() } end
            end
        end
        if not ns.LogOn("spells") then return end
        local who, short
        if T.PETS[unit] then
            local petName, owner = ns.SafeStr(UnitName(unit)), ShortName(T.PETS[unit])
            who = petName and owner and string.format("%s's pet %s", owner, ns.FormatPet(petName, ns.GetPetSpecies(unit)))
            short = petName
        else
            who = ShortName(unit)
            short = who
        end
        local spell = SpellName(spellID)
        if not who or not spell or T.SKIP_SPELLS[spell] then return end
        -- 0.7.1: health is hidden in dungeons, so a near death shows as the
        -- last-ditch move someone makes to live (a potion, a shield...)
        if ns.IsSaveSpell(spell) and not T.PETS[unit] then
            ns.RecordAdventureSave(who, spell)
        end
        -- 0.5.0: abilities fold into the [FIGHT] line ("used Arcane Shot;
        -- Snips: Claw"). Only crowd control and big cooldowns stand alone.
        local low = spell:lower()
        local notable = T.BIG_CD[low] or false
        if not notable then
            for _, w in ipairs(T.CC_WORDS) do
                if low:find("%f[%a]" .. w) then notable = true break end
            end
        end
        local folded = ns.FightNoteSpell(unit == "player" and "you" or short, spell)
        if folded and not notable then return end
        local now = GetTime()
        local key = who .. ":" .. spell
        local cd = inInstance and T.SPELL_UNIT_CD or T.WORLD_SPELL_CD
        local gap = inInstance and T.SPELL_GAP or T.WORLD_SPELL_GAP
        if (now - (T.spellAt[key] or 0)) < cd or (now - T.lastSpell) < gap then return end
        run.spellLines = run.spellLines or 0
        if run.spellLines >= ns.Limit("spellCap") then return end
        run.spellLines = run.spellLines + 1
        T.spellAt[key] = now
        T.lastSpell = now
        ns.RecordAdventureLine(string.format("[SPELL] %s casts %s%s", who, spell, TargetSuffix(unit, "on")))
    end

    -- [BOSS CAST]
    local function OnBossCast(unit, spellID, started)
        if not ns.LogOn("bossCasts") then return end
        if ns.SafeBool(UnitIsPlayer(unit)) ~= false or ns.SafeBool(UnitCanAttack("player", unit)) ~= true then return end
        local bName = ns.SafeStr(UnitName(unit))
        if not bName then return end
        local activeBoss = ns.GetActiveBossName()
        if bName ~= activeBoss and not (ns.IsBossUnit(unit)) then return end
        local spell = SpellName(spellID)
        if not spell or T.SKIP_SPELLS[spell] then return end
        local now = GetTime()
        local key = bName .. ":" .. spell
        if not started and (now - (T.bossStartAt[key] or 0)) < 6 then return end -- its START was logged
        if (now - (T.bossCastAt[key] or 0)) < T.BOSS_CAST_CD then return end
        T.bossCastAt[key] = now
        if started then T.bossStartAt[key] = now end
        local verb = started and "begins casting" or "casts"
        ns.RecordAdventureLine(string.format("[BOSS CAST] %s %s %s%s", bName, verb, spell, TargetSuffix(unit, "at")))
    end

    -- [INTERRUPT] a boss or elite's cast stops right after a party
    -- member's interrupt. Names hidden by the client: the boss's name from
    -- its encounter, else no line.
    local function OnInterrupted(unit, spellID)
        local k = T.kick
        if not k or (GetTime() - k.at) > 1.5 or not ns.LogOn("interrupts") then return end
        if ns.SafeBool(UnitIsPlayer(unit)) ~= false then return end
        local boss = ns.IsBossUnit(unit)
        local cls = ns.SafeStr(UnitClassification(unit))
        if not boss and cls ~= "elite" and cls ~= "rareelite" and cls ~= "worldboss" then return end
        local foe = ns.SafeStr(UnitName(unit))
        if not foe and boss then foe = ns.GetActiveBossName() end
        if not foe then return end
        T.kick = nil
        if (GetTime() - (T.kickLineAt[k.who] or 0)) < 1 then return end
        T.kickLineAt[k.who] = GetTime()
        local spell = SpellName(spellID)
        ns.FightNoteKick(k.who)
        ns.RecordAdventureLine(string.format("[INTERRUPT] %s cut off %s's %s with %s", k.who, foe, spell or "cast", k.spell))
    end

    local function IsCC(name)
        local low = name:lower()
        for _, w in ipairs(T.CC_WORDS) do
            if low:find("%f[%a]" .. w) then return true end
        end
        return false
    end

    local function HarmfulAuraName(unit, i)
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
            if not ok or not d then return nil end
            return ns.SafeStr(ns.SafeField(d, "name")) or false
        end
        return nil
    end

    -- [CC] on a party member: new crowd control auras and mind control
    local function OnGroupAura(unit)
        if not ns.LogOn("cc") then return end
        local who = ShortName(unit)
        if not who then return end
        local now = GetTime()
        if (now - (T.auraScanAt[unit] or 0)) < 0.3 then return end
        T.auraScanAt[unit] = now

        local charmed = UnitIsCharmed and ns.SafeBool(UnitIsCharmed(unit)) == true
        if charmed and not T.charmed[who] then
            ns.RecordAdventureLine(string.format("[CC] %s is mind controlled!", who))
        elseif not charmed and T.charmed[who] then
            ns.RecordAdventureLine(string.format("[CC] %s breaks free", who))
        end
        T.charmed[who] = charmed or nil

        local now_cc = {}
        for i = 1, 40 do
            local n = HarmfulAuraName(unit, i)
            if n == nil then break end
            if n and IsCC(n) then now_cc[n] = true end
        end
        local had = T.cc[who] or {}
        for n in pairs(now_cc) do
            if not had[n] then
                ns.FightNoteCC(who, n)
                ns.RecordAdventureLine(string.format("[CC] %s is hit by %s", who, n))
            end
        end
        T.cc[who] = now_cc
    end

    -- [PET] badly hurt, died, back again
    local function OnPet(unit)
        if not ns.LogOn("pets") then return end
        local ownerUnit = T.PETS[unit]
        local owner = ownerUnit and ShortName(ownerUnit)
        if not owner then return end
        local st = T.pets[owner] or {}
        T.pets[owner] = st
        if not UnitExists(unit) then return end
        local petName = ns.SafeStr(UnitName(unit))
        if not petName then return end
        -- 0.6.3: "Anna's pet Snips (Crab)", so "Crab" is never just a word
        local label = string.format("%s's pet %s", owner, ns.FormatPet(petName, ns.GetPetSpecies(unit)))
        local dead = ns.SafeBool(UnitIsDead(unit)) == true
        if dead and not st.dead then
            ns.RecordAdventureLine(string.format("[PET DEATH] %s died", label))
        elseif not dead and st.dead and st.name == petName then
            ns.RecordAdventureLine(string.format("[PET] %s is back on its feet", label))
        elseif not dead and GroupInCombat() then
            local pct = ns.HealthPct(unit)
            local now = GetTime()
            if pct and pct > 0 and pct <= 25 and (now - (st.lowAt or 0)) > 30 then
                st.lowAt = now
                ns.RecordAdventureLine(string.format("[PET] %s is badly hurt (%d%% HP)", label, pct))
            end
        end
        st.dead, st.name = dead, petName
    end

    local function Handle(event, unit, a2, a3)
        if type(unit) ~= "string" then return end
        local run, inInstance = Recording()
        if not run then return end
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if T.GROUP[unit] or T.PETS[unit] then
                OnPartySpell(run, unit, a3, inInstance)
            else
                OnBossCast(unit, a3, false)
            end
        elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
            if not T.GROUP[unit] and not T.PETS[unit] then OnInterrupted(unit, a3) end
        elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
            if not T.GROUP[unit] and not T.PETS[unit] then OnBossCast(unit, a3, true) end
        elseif event == "UNIT_AURA" then
            if T.GROUP[unit] then OnGroupAura(unit) end
        elseif event == "UNIT_HEALTH" then
            if T.PETS[unit] then OnPet(unit) end
        elseif event == "UNIT_PET" then
            local petUnit = (unit == "player") and "pet" or (unit:match("^party(%d)$") and ("partypet" .. unit:match("^party(%d)$")))
            if petUnit then OnPet(petUnit) end
        end
    end

    ns.On({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_AURA", "UNIT_PET", "UNIT_HEALTH" }, function(event, unit, a2, a3)
        local ok, err = pcall(Handle, event, unit, a2, a3)
        if not ok and not reported then
            reported = true
            ns.Debug("error", "run tracker: " .. tostring(err))
            print("|cffffd100Retold|r |cffff6b6brun tracker error:|r " .. tostring(err))
        end
    end)

    -- A new run starts with clean tracker state
    function ns.ResetRunTrackers()
        T.spellAt, T.bossCastAt, T.bossStartAt = {}, {}, {}
        T.cc, T.charmed, T.pets = {}, {}, {}
        T.lastSpell = 0
        T.kick, T.kickLineAt = nil, {}
    end
    ns.OnRun("started", ns.ResetRunTrackers)
    ns.OnRun("resumed", ns.ResetRunTrackers)
end
