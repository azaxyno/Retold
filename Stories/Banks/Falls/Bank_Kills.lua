-- Retold - Banks/Falls/Bank_Kills.lua (1.3, pass 2a: a lord's end)
-- How a lord falls, never "went down" (it read like a friend's fall). The
-- group with the most needs that all hold wins (ns.BankBest), from the
-- kill's own facts (NarratorFalls.lua F.Kill):
--   kill           a plain kill
--   kill.next      soon after another lord's
--   kill.swift     a short fight that cost nobody
--   kill.long      a long fight
--   kill.costly    someone fell in it
--   kill.grudge    it had thrown them back before ({nth}: second, third)
--   kill.last      the last lord of the place
-- A lord with kill lines of his own (Falls.lua) speaks with those. Slot
-- {foe} only, never at a sentence's start. No game word, no figure, no
-- long dash, plain ASCII, nothing felt; the narrator does not swear.
local _, ns = ...

ns.NARRATOR_BANKS = ns.NARRATOR_BANKS or {}

local enUS = {
    ["kill"] = { need = { "kill" }, lines = {
        "That was the end of {foe}.",
        "And then {foe} was finished.",
        "In the end {foe} stayed down.",
        "Not long after, {foe} was no more.",
        "So much for {foe}." } },
    ["kill.next"] = { need = { "kill", "another" }, lines = {
        "Soon after, {foe} was finished too.",
        "Before long it was the turn of {foe}, and that did not last either.",
        "Next in line was {foe}, who did not stay in it long.",
        "Then came {foe}, but only briefly." } },
    ["kill.swift"] = { need = { "kill", "swift" }, lines = {
        "The fight with {foe} was over almost before it started.",
        "It was quick: in no time at all, {foe} lay still.",
        "Hardly had the fight with {foe} begun than it was won.",
        "The fight with {foe} was short, and nobody complained.",
        "There was barely time to learn the name of {foe} before it no longer mattered." } },
    ["kill.long"] = { need = { "kill", "long" }, lines = {
        "The fight with {foe} took its time, and was won all the same.",
        "It was a long fight, but in the end it was the last of {foe}.",
        "The fight with {foe} dragged on and on, and then, at last, it did not.",
        "Holding out a good while did not save {foe} in the end.",
        "It took patience, but the fight with {foe} was finally won." } },
    ["kill.costly"] = { need = { "kill", "costly" }, lines = {
        "In the end {foe} was finished, though not for free.",
        "The fight with {foe} was won, and paid for on the floor.",
        "So ended {foe}, at a price.",
        "That was the end of {foe}, and it had not come cheap." } },
    ["kill.grudge"] = { need = { "kill", "grudge" }, lines = {
        "On the {nth} try, {foe} finally stayed down.",
        "At the {nth} attempt the fight with {foe} was won, and that settled it.",
        "It took until the {nth} try, but the fight with {foe} was won at last.",
        "The {nth} time they went at {foe}, the fight went their way." } },
    ["kill.last"] = { need = { "kill", "last" }, lines = {
        "Last of all, {foe} fell, and the place was theirs.",
        "With the end of {foe}, there was nobody left in there to answer to.",
        "And at the last, {foe} was finished, and the place went quiet.",
        "That was the end of {foe}, and of the place's last word on the matter." },
        claims = { [1] = "theirs" } },
}

ns.NARRATOR_BANKS.kills = { enUS = enUS }
