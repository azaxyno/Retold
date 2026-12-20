-- Retold - Banks/Bank_Recall2.lua (1.4.0, Recall 2.0)
-- More words of a memory from an old book, kept apart from Bank_Recall.lua
-- (which holds the rules for every line, the headings, the time words and
-- the book line under a memory) so neither file grows past a thousand
-- lines. Same bank, same rules: these groups join ns.NARRATOR_BANKS.recall.
-- Here: the one-run stranger by class, the banter, the milestone of the
-- climb, a step up in a lord's fight, the closest call, the reunion's
-- ladder, and (1.4.0) the solo road's own memories.
local _, ns = ...

local bank = ns.NARRATOR_BANKS and ns.NARRATOR_BANKS.recall
local enUS = bank and bank.enUS
if not enUS then return end

local groups = {
    -- (1.4, Recall 2.0) a one-run stranger, by class: {class} is a slot
    -- (the book's own class word), never written into a line. Neon's
    -- wordings (18 Dec); the name has faded, the moment has not.
    ["quote.stranger.class"] = { need = { "quote", "class" }, lines = {
        "A {class} you walked with once in {place}, {when}.",
        "Some {class} along for the road in {place}, {when}. {Their} name has faded.",
        "A {class} whose face you barely recall, in {place}, {when}.",
        "One passing {class} in {place}, {when}, and never seen again.",
        "A {class} who fell in with your company for one night in {place}, {when}.",
        "Some {class} in {place}, {when}. The line lasted longer than the name.",
        "A {class} from a single crossing in {place}, {when}.",
    } },
    ["quote.stranger.class.short"] = { need = { "quote", "class" }, lines = {
        "A {class} you walked with once, in {place}.",
        "Some passing {class}, in {place}.",
        "A {class} whose name faded, in {place}.",
    } },
    ["fell.stranger.hook"] = { need = { "class", "foe", "hook" }, lines = {
        "Some {class} whose name escapes you caught the worst of {foe}'s {hook} in {place}, {when}.",
        "A {class} you walked with only that night fell to {foe}'s {hook} in {place}, {when}.",
        "You could not name that {class} now, only how {foe}'s {hook} laid {them} flat in {place}, {when}.",
        "A passing {class} took the full weight of {foe}'s {hook} in {place}, {when}.",
        "The name is gone, but a {class} dropped to {foe}'s {hook} beside you in {place}, {when}.",
        "You walked {place} once with a {class} who learned the hard way about {foe}'s {hook}, {when}.",
        "A {class} from one brief road fell to {foe}'s {hook} in {place}, {when}.",
    } },
    ["fell.stranger.hook.short"] = { need = { "class", "foe", "hook" }, lines = {
        "Some {class} fell to {foe}'s {hook} in {place}.",
        "A passing {class} dropped to {foe}'s {hook} in {place}.",
        "Name forgotten, but a {class} fell to {foe}'s {hook} in {place}.",
    } },

    -- (1.4, Recall 2.0, A-Q3) a banter: two quotes, one voice a line, and
    -- this under them. {who} began it, {replier} answered; either may be
    -- "you" (so no line needs a verb that changes with it). Never on a flight.
    ["banter"] = { need = { "quote", "banter" }, lines = {
        "{who} and {replier}, in {place}, {when}.",
        "{who} said it and {replier} answered, in {place}, {when}.",
        "Back and forth between {who} and {replier} in {place}, {when}.",
        "{who} and {replier}, trading lines in {place}, {when}.",
        "That was {who} and {replier}, that night in {place}, {when}.",
    } },

    -- (1.4, Round C) a quote told with what was happening around it
    -- (RecallTalk.lua Talk.Anchor): a lord's fall, a friend's fall, the
    -- whole party down, a named item won. Only a logged fact within the
    -- anchor's window; the narrator never says the party's word for it.
    -- {who} said it; ".own" is the player's own words; ".before" when the
    -- line came first; ".short" for a flight and the desk journal (no
    -- "when"). In character: "Mira, right after the Warden fell."
    ["quote.anchor.bosskill"] = { need = { "quote", "anchor", "foe" }, lines = {
        "{who}, right after {foe} fell in {place}, {when}.",
        "{who}, with {foe} just fallen in {place}, {when}.",
        "{who}, as {foe} went down in {place}, {when}.",
        "{who}, the moment {foe} lay still in {place}, {when}.",
        "{who}, once {foe} had fallen in {place}, {when}.",
    } },
    ["quote.anchor.bosskill.short"] = { need = { "quote", "anchor", "foe" }, lines = { "{who}, right after {foe} fell.", "{who}, with {foe} just fallen." } },
    ["quote.anchor.bosskill.own"] = { need = { "quote", "anchor", "foe" }, lines = {
        "You said it yourself, right after {foe} fell in {place}, {when}.",
        "Your own words, with {foe} just fallen in {place}, {when}.",
        "You said it, as {foe} went down in {place}, {when}.",
        "Words of your own, the moment {foe} lay still in {place}, {when}.",
        "You were the one who said it, once {foe} had fallen in {place}, {when}.",
    } },
    ["quote.anchor.bosskill.own.short"] = { need = { "quote", "anchor", "foe" }, lines = { "You, right after {foe} fell.", "Your words, with {foe} just fallen." } },
    ["banter.anchor.bosskill"] = { need = { "quote", "banter", "anchor", "foe" }, lines = {
        "{who} and {replier}, right after {foe} fell in {place}, {when}.",
        "{who} and {replier}, with {foe} just fallen in {place}, {when}.",
        "{who} and {replier}, as {foe} went down in {place}, {when}.",
        "{who} and {replier}, the moment {foe} lay still in {place}, {when}.",
        "{who} and {replier}, once {foe} had fallen in {place}, {when}.",
    } },
    ["quote.anchor.bosskill.before"] = { need = { "quote", "anchor", "foe" }, lines = {
        "{who}, just before {foe} fell in {place}, {when}.",
        "{who}, moments before {foe} went down in {place}, {when}.",
        "{who}, with {foe} about to fall in {place}, {when}.",
        "{who}, as {foe} was nearly done in {place}, {when}.",
        "{who}, right before {foe} fell in {place}, {when}.",
    } },
    ["quote.anchor.bosskill.before.short"] = { need = { "quote", "anchor", "foe" }, lines = { "{who}, just before {foe} fell.", "{who}, moments before {foe} went down." } },
    ["quote.anchor.bosskill.before.own"] = { need = { "quote", "anchor", "foe" }, lines = {
        "You said it yourself, just before {foe} fell in {place}, {when}.",
        "Your own words, moments before {foe} went down in {place}, {when}.",
        "You said it, with {foe} about to fall in {place}, {when}.",
        "Words of your own, as {foe} was nearly done in {place}, {when}.",
        "You were the one who said it, right before {foe} fell in {place}, {when}.",
    } },
    ["quote.anchor.bosskill.before.own.short"] = { need = { "quote", "anchor", "foe" }, lines = { "You, just before {foe} fell.", "Your words, moments before {foe} went down." } },
    ["banter.anchor.bosskill.before"] = { need = { "quote", "banter", "anchor", "foe" }, lines = {
        "{who} and {replier}, just before {foe} fell in {place}, {when}.",
        "{who} and {replier}, moments before {foe} went down in {place}, {when}.",
        "{who} and {replier}, with {foe} about to fall in {place}, {when}.",
        "{who} and {replier}, as {foe} was nearly done in {place}, {when}.",
        "{who} and {replier}, right before {foe} fell in {place}, {when}.",
    } },
    ["quote.anchor.fall"] = { need = { "quote", "anchor", "fallen" }, lines = {
        "{who}, as {fallen} went down in {place}, {when}.",
        "{who}, with {fallen} on the ground in {place}, {when}.",
        "{who}, just as {fallen} fell in {place}, {when}.",
        "{who}, right after {fallen} fell in {place}, {when}.",
        "{who}, while {fallen} lay on the ground in {place}, {when}.",
    } },
    ["quote.anchor.fall.short"] = { need = { "quote", "anchor", "fallen" }, lines = { "{who}, as {fallen} went down.", "{who}, with {fallen} on the ground." } },
    ["quote.anchor.fall.own"] = { need = { "quote", "anchor", "fallen" }, lines = {
        "You said it yourself, as {fallen} went down in {place}, {when}.",
        "Your own words, with {fallen} on the ground in {place}, {when}.",
        "You said it, just as {fallen} fell in {place}, {when}.",
        "Words of your own, right after {fallen} fell in {place}, {when}.",
        "You were the one who said it, while {fallen} lay on the ground in {place}, {when}.",
    } },
    ["quote.anchor.fall.own.short"] = { need = { "quote", "anchor", "fallen" }, lines = { "You, as {fallen} went down.", "Your words, with {fallen} on the ground." } },
    ["banter.anchor.fall"] = { need = { "quote", "banter", "anchor", "fallen" }, lines = {
        "{who} and {replier}, as {fallen} went down in {place}, {when}.",
        "{who} and {replier}, with {fallen} on the ground in {place}, {when}.",
        "{who} and {replier}, just as {fallen} fell in {place}, {when}.",
        "{who} and {replier}, right after {fallen} fell in {place}, {when}.",
        "{who} and {replier}, while {fallen} lay on the ground in {place}, {when}.",
    } },
    ["quote.anchor.fall.before"] = { need = { "quote", "anchor", "fallen" }, lines = {
        "{who}, just before {fallen} went down in {place}, {when}.",
        "{who}, moments before {fallen} fell in {place}, {when}.",
        "{who}, right before {fallen} fell in {place}, {when}.",
        "{who}, a breath before {fallen} went down in {place}, {when}.",
        "{who}, just ahead of the fall of {fallen} in {place}, {when}.",
    } },
    ["quote.anchor.fall.before.short"] = { need = { "quote", "anchor", "fallen" }, lines = { "{who}, just before {fallen} went down.", "{who}, moments before {fallen} fell." } },
    ["quote.anchor.fall.before.own"] = { need = { "quote", "anchor", "fallen" }, lines = {
        "You said it yourself, just before {fallen} went down in {place}, {when}.",
        "Your own words, moments before {fallen} fell in {place}, {when}.",
        "You said it, right before {fallen} fell in {place}, {when}.",
        "Words of your own, a breath before {fallen} went down in {place}, {when}.",
        "You were the one who said it, just ahead of the fall of {fallen} in {place}, {when}.",
    } },
    ["quote.anchor.fall.before.own.short"] = { need = { "quote", "anchor", "fallen" }, lines = { "You, just before {fallen} went down.", "Your words, moments before {fallen} fell." } },
    ["banter.anchor.fall.before"] = { need = { "quote", "banter", "anchor", "fallen" }, lines = {
        "{who} and {replier}, just before {fallen} went down in {place}, {when}.",
        "{who} and {replier}, moments before {fallen} fell in {place}, {when}.",
        "{who} and {replier}, right before {fallen} fell in {place}, {when}.",
        "{who} and {replier}, a breath before {fallen} went down in {place}, {when}.",
        "{who} and {replier}, just ahead of the fall of {fallen} in {place}, {when}.",
    } },
    ["quote.anchor.wipe"] = { need = { "quote", "anchor" }, lines = {
        "{who}, when all of you lay still in {place}, {when}.",
        "{who}, with the whole company on the ground in {place}, {when}.",
        "{who}, as the last of you went down in {place}, {when}.",
        "{who}, with every one of you fallen in {place}, {when}.",
        "{who}, when no one was left standing in {place}, {when}.",
    } },
    ["quote.anchor.wipe.short"] = { need = { "quote", "anchor" }, lines = { "{who}, when all of you lay still.", "{who}, with the whole company on the ground." } },
    ["quote.anchor.wipe.own"] = { need = { "quote", "anchor" }, lines = {
        "You said it yourself, when all of you lay still in {place}, {when}.",
        "Your own words, with the whole company on the ground in {place}, {when}.",
        "You said it, as the last of you went down in {place}, {when}.",
        "Words of your own, with every one of you fallen in {place}, {when}.",
        "You were the one who said it, when no one was left standing in {place}, {when}.",
    } },
    ["quote.anchor.wipe.own.short"] = { need = { "quote", "anchor" }, lines = { "You, when all of you lay still.", "Your words, with the whole company on the ground." } },
    ["banter.anchor.wipe"] = { need = { "quote", "banter", "anchor" }, lines = {
        "{who} and {replier}, when all of you lay still in {place}, {when}.",
        "{who} and {replier}, with the whole company on the ground in {place}, {when}.",
        "{who} and {replier}, as the last of you went down in {place}, {when}.",
        "{who} and {replier}, with every one of you fallen in {place}, {when}.",
        "{who} and {replier}, when no one was left standing in {place}, {when}.",
    } },
    ["quote.anchor.wipe.before"] = { need = { "quote", "anchor" }, lines = {
        "{who}, just before all of you went down in {place}, {when}.",
        "{who}, moments before the whole company fell in {place}, {when}.",
        "{who}, right before the company fell in {place}, {when}.",
        "{who}, a breath before all of you went down in {place}, {when}.",
        "{who}, just ahead of the fall of the whole company in {place}, {when}.",
    } },
    ["quote.anchor.wipe.before.short"] = { need = { "quote", "anchor" }, lines = { "{who}, just before all of you went down.", "{who}, moments before the whole company fell." } },
    ["quote.anchor.wipe.before.own"] = { need = { "quote", "anchor" }, lines = {
        "You said it yourself, just before all of you went down in {place}, {when}.",
        "Your own words, moments before the whole company fell in {place}, {when}.",
        "You said it, right before the company fell in {place}, {when}.",
        "Words of your own, a breath before all of you went down in {place}, {when}.",
        "You were the one who said it, just ahead of the fall of the whole company in {place}, {when}.",
    } },
    ["quote.anchor.wipe.before.own.short"] = { need = { "quote", "anchor" }, lines = { "You, just before all of you went down.", "Your words, moments before the whole company fell." } },
    ["banter.anchor.wipe.before"] = { need = { "quote", "banter", "anchor" }, lines = {
        "{who} and {replier}, just before all of you went down in {place}, {when}.",
        "{who} and {replier}, moments before the whole company fell in {place}, {when}.",
        "{who} and {replier}, right before the company fell in {place}, {when}.",
        "{who} and {replier}, a breath before all of you went down in {place}, {when}.",
        "{who} and {replier}, just ahead of the fall of the whole company in {place}, {when}.",
    } },
    ["quote.anchor.loot"] = { need = { "quote", "anchor", "item" }, lines = {
        "{who}, the moment {item} came out in {place}, {when}.",
        "{who}, as {item} came to light in {place}, {when}.",
        "{who}, just as {item} turned up in {place}, {when}.",
        "{who}, right after {item} came out in {place}, {when}.",
        "{who}, with {item} newly found in {place}, {when}.",
    } },
    ["quote.anchor.loot.short"] = { need = { "quote", "anchor", "item" }, lines = { "{who}, the moment {item} came out.", "{who}, as {item} came to light." } },
    ["quote.anchor.loot.own"] = { need = { "quote", "anchor", "item" }, lines = {
        "You said it yourself, the moment {item} came out in {place}, {when}.",
        "Your own words, as {item} came to light in {place}, {when}.",
        "You said it, just as {item} turned up in {place}, {when}.",
        "Words of your own, right after {item} came out in {place}, {when}.",
        "You were the one who said it, with {item} newly found in {place}, {when}.",
    } },
    ["quote.anchor.loot.own.short"] = { need = { "quote", "anchor", "item" }, lines = { "You, the moment {item} came out.", "Your words, as {item} came to light." } },
    ["banter.anchor.loot"] = { need = { "quote", "banter", "anchor", "item" }, lines = {
        "{who} and {replier}, the moment {item} came out in {place}, {when}.",
        "{who} and {replier}, as {item} came to light in {place}, {when}.",
        "{who} and {replier}, just as {item} turned up in {place}, {when}.",
        "{who} and {replier}, right after {item} came out in {place}, {when}.",
        "{who} and {replier}, with {item} newly found in {place}, {when}.",
    } },
    ["quote.anchor.loot.before"] = { need = { "quote", "anchor", "item" }, lines = {
        "{who}, just before {item} came out in {place}, {when}.",
        "{who}, moments before {item} came to light in {place}, {when}.",
        "{who}, right before {item} turned up in {place}, {when}.",
        "{who}, a breath before {item} came out in {place}, {when}.",
        "{who}, just ahead of {item} turning up in {place}, {when}.",
    } },
    ["quote.anchor.loot.before.short"] = { need = { "quote", "anchor", "item" }, lines = { "{who}, just before {item} came out.", "{who}, moments before {item} came to light." } },
    ["quote.anchor.loot.before.own"] = { need = { "quote", "anchor", "item" }, lines = {
        "You said it yourself, just before {item} came out in {place}, {when}.",
        "Your own words, moments before {item} came to light in {place}, {when}.",
        "You said it, right before {item} turned up in {place}, {when}.",
        "Words of your own, a breath before {item} came out in {place}, {when}.",
        "You were the one who said it, just ahead of {item} turning up in {place}, {when}.",
    } },
    ["quote.anchor.loot.before.own.short"] = { need = { "quote", "anchor", "item" }, lines = { "You, just before {item} came out.", "Your words, moments before {item} came to light." } },
    ["banter.anchor.loot.before"] = { need = { "quote", "banter", "anchor", "item" }, lines = {
        "{who} and {replier}, just before {item} came out in {place}, {when}.",
        "{who} and {replier}, moments before {item} came to light in {place}, {when}.",
        "{who} and {replier}, right before {item} turned up in {place}, {when}.",
        "{who} and {replier}, a breath before {item} came out in {place}, {when}.",
        "{who} and {replier}, just ahead of {item} turning up in {place}, {when}.",
    } },

    -- (1.4, Round C) memories of plain fact: what a friend did for you, or
    -- you for them. No typed words.
    ["deed.raised"] = { need = { "deed", "raised" }, lines = {
        "{who} brought you back to your feet in {place}, {when}.",
        "In {place}, {when}, {who} raised you where you had fallen.",
        "{who} would not leave you on the ground in {place}, {when}.",
        "You were down in {place}, {when}, and {who} brought you back.",
        "{who} stood over you and called you back in {place}, {when}.",
    } },
    ["deed.raised.short"] = { need = { "deed", "raised" }, lines = { "{who} raised you in {place}.", "{who} brought you back in {place}." } },
    ["deed.saved"] = { need = { "deed", "saved" }, lines = {
        "{who} caught you at the edge in {place}, {when}.",
        "In {place}, {when}, {who} pulled you back from the brink.",
        "You were nearly gone in {place}, {when}, until {who} caught you.",
        "{who} would not let you fall in {place}, {when}.",
        "It was {who} who kept you standing in {place}, {when}.",
    } },
    ["deed.saved.short"] = { need = { "deed", "saved" }, lines = { "{who} caught you at the edge in {place}.", "{who} pulled you back in {place}." } },
    ["deed.rescued"] = { need = { "deed", "rescued" }, lines = {
        "You caught {who} at the edge in {place}, {when}.",
        "In {place}, {when}, you pulled {who} back from the brink.",
        "{who} was nearly gone in {place}, {when}, until you caught {them}.",
        "You would not let {who} fall in {place}, {when}.",
        "It was you who kept {who} standing in {place}, {when}.",
    } },
    ["deed.rescued.short"] = { need = { "deed", "rescued" }, lines = { "You caught {who} at the edge in {place}.", "You pulled {who} back in {place}." } },

    -- (1.4, A-Q7) a book that crossed a milestone of the climb (no number said)
    ["first.mark"] = { need = { "step", "mark" }, lines = {
        "You passed a mark you had long walked toward in {place}, {when}.",
        "{Place} is where a long climb reached a new height, {when}.",
        "In {place}, {when}, you crossed into a new stretch of the road.",
        "You came into a new strength in {place}, {when}.",
        "A milestone of your own came in {place}, {when}.",
    } },
    ["first.mark.short"] = { need = { "step", "mark" }, lines = {
        "A milestone of your own came in {place}.",
        "In {place}, a long climb reached a new height.",
    } },
    -- (1.4, A-Q7) a step up between a lord's pull and his fall
    ["step.during"] = { need = { "step", "who", "foe" }, lines = {
        "{who} grew stronger in the middle of the fight with {foe} in {place}, {when}.",
        "Halfway through the fight with {foe}, {who} took a step up, in {place}, {when}.",
        "{who} took a step up with {foe} still standing, in {place}, {when}.",
        "In {place}, {when}, {who} grew stronger right in the thick of the fight with {foe}.",
        "That night in {place}, {when}, {who} found a new stride while {foe} still fought.",
    } },
    ["step.during.short"] = { need = { "step", "who", "foe" }, lines = {
        "{who} grew stronger mid-fight with {foe} in {place}.",
        "{who} stepped up with {foe} still standing.",
    } },
    ["step.during.own"] = { need = { "step", "foe" }, lines = {
        "You grew stronger in the middle of the fight with {foe} in {place}, {when}.",
        "Halfway through the fight with {foe}, you took a step up, in {place}, {when}.",
        "You took a step up with {foe} still standing, in {place}, {when}.",
        "In {place}, {when}, you grew stronger right in the thick of the fight with {foe}.",
        "That night in {place}, {when}, you found a new stride while {foe} still fought.",
    } },
    ["step.during.own.short"] = { need = { "step", "foe" }, lines = {
        "You grew stronger mid-fight with {foe} in {place}.",
        "You stepped up with {foe} still standing.",
    } },

    -- (1.4, A-Q8) the closest call against a lord, and who kept them standing.
    -- {saver} the healer's first name, {who} the one who nearly fell.
    ["closest.saved"] = { need = { "foe", "closest", "saver", "who" }, lines = {
        "{saver} pulled {who} back from the edge against {foe} in {place}, {when}.",
        "In {place}, {when}, {who} was a breath from falling to {foe} until {saver} stepped in.",
        "{who} had almost nothing left against {foe} in {place}, {when}, and {saver} kept {them} standing.",
        "Back in {place}, {when}, {saver} would not let {foe} have {who}.",
        "{Foe} nearly had {who} in {place}, {when}. {saver} said no.",
    } },
    ["closest.saved.short"] = { need = { "foe", "closest", "saver", "who" }, lines = {
        "{saver} pulled {who} back from {foe} in {place}.",
        "{Foe} nearly had {who}. {saver} said no.",
        "In {place}, {saver} kept {who} standing against {foe}.",
    } },
    ["closest.savedYou"] = { need = { "foe", "closest", "saver" }, lines = {
        "{saver} pulled you back from the edge against {foe} in {place}, {when}.",
        "In {place}, {when}, you were a breath from falling to {foe} until {saver} stepped in.",
        "You had almost nothing left against {foe} in {place}, {when}, and {saver} kept you standing.",
        "Back in {place}, {when}, {saver} would not let {foe} have you.",
        "{Foe} nearly had you in {place}, {when}. {saver} said no.",
    } },
    ["closest.savedYou.short"] = { need = { "foe", "closest", "saver" }, lines = {
        "{saver} pulled you back from {foe} in {place}.",
        "{Foe} nearly had you. {saver} said no.",
        "In {place}, {saver} kept you standing against {foe}.",
    } },
    ["closest.youSaved"] = { need = { "foe", "closest", "who" }, lines = {
        "You pulled {who} back from the edge against {foe} in {place}, {when}.",
        "In {place}, {when}, {who} was a breath from falling to {foe} until you stepped in.",
        "{who} had almost nothing left against {foe} in {place}, {when}, and you kept {them} standing.",
        "Back in {place}, {when}, you would not let {foe} have {who}.",
        "{Foe} nearly had {who} in {place}, {when}. You said no.",
    } },
    ["closest.youSaved.short"] = { need = { "foe", "closest", "who" }, lines = {
        "You pulled {who} back from {foe} in {place}.",
        "{Foe} nearly had {who}. You said no.",
        "In {place}, you kept {who} standing against {foe}.",
    } },
    ["closest.plain"] = { need = { "foe", "closest", "who" }, lines = {
        "{who} stood with almost nothing left against {foe} in {place}, {when}.",
        "In {place}, {when}, {foe} brought {who} within a breath of falling, and {they} stood.",
        "{who} came closer to falling against {foe} than anyone in {place}, {when}, and did not fall.",
        "Back in {place}, {when}, {foe} nearly had {who}. Nearly.",
        "{who} held on by a thread against {foe} in {place}, {when}.",
    } },
    ["closest.plain.short"] = { need = { "foe", "closest", "who" }, lines = {
        "{who} held on by a thread against {foe} in {place}.",
        "{Foe} nearly had {who} in {place}. Nearly.",
    } },
    ["closest.own"] = { need = { "foe", "closest" }, lines = {
        "You stood with almost nothing left against {foe} in {place}, {when}.",
        "In {place}, {when}, {foe} brought you within a breath of falling, and you stood.",
        "You came closer to falling against {foe} than anyone in {place}, {when}, and did not fall.",
        "Back in {place}, {when}, {foe} nearly had you. Nearly.",
        "You held on by a thread against {foe} in {place}, {when}.",
    } },
    ["closest.own.short"] = { need = { "foe", "closest" }, lines = {
        "You held on by a thread against {foe} in {place}.",
        "{Foe} nearly had you in {place}. Nearly.",
    } },

    -- (1.4, A-Q9) the reunion's ladder: the rungs that have words of their own
    ["person.lostRoll"] = { need = { "person", "item", "lostRoll" }, lines = {
        "{who} took {item} home from {place}, {when}, the one you had chosen too.",
        "In {place}, {when}, {item} went to {who}, though you wanted it as well.",
        "You and {who} both reached for {item} in {place}, {when}. {who} won it.",
        "Last time with {who}, {place}, {when}: {item} went {their} way, not yours.",
        "{Item} went to {who} in {place}, {when}, and you had chosen it too.",
    } },
    ["person.lostRoll.short"] = { need = { "person", "item", "lostRoll" }, lines = {
        "{Item} went to {who} in {place}, not you.",
        "You and {who} both wanted {item}. {who} won.",
    } },
    ["person.marathon"] = { need = { "person", "long", "foe" }, lines = {
        "{who} saw the long night through with you in {place}, {when}, all the way to {foe}.",
        "A long road with {who}: {place}, {when}, until {foe} finally fell.",
        "In {place}, {when}, {who} stayed for every hour of it, right up to {foe}.",
        "You and {who} took the slow road through {place}, {when}, and saw {foe} fall at the end.",
        "{who} did not leave the long night in {place}, {when}, before {foe} fell.",
    } },
    ["person.marathon.short"] = { need = { "person", "long", "foe" }, lines = {
        "{who} saw the long night in {place} through to {foe}.",
        "A long road with {who} in {place}, all the way to {foe}.",
    } },
    ["person.roads"] = { need = { "person", "n" }, lines = {
        "{who} has been on {n} of your roads now, the last of them {place}, {when}.",
        "{n} roads with {who} so far, most lately {place}, {when}.",
        "You and {who} have walked {n} roads together, {place} the latest, {when}.",
        "From road to road, {who} keeps turning up: {n} of them now, the last in {place}, {when}.",
        "{who} is in {n} of your books, the newest from {place}, {when}.",
    } },
    ["person.roads.short"] = { need = { "person", "n" }, lines = {
        "{n} roads with {who} now, the last in {place}.",
        "You and {who}: {n} roads, the last in {place}.",
    } },
    -- the solo road: a grudge they helped settle, a raise, a save
    ["person.road.revenge"] = { need = { "person", "road" }, lines = {
        "{who} stood with you when you settled an old score in {place}, {when}.",
        "In {place}, {when}, {who} helped you finish what had been left open.",
        "An old score came due in {place}, {when}, and {who} was there for it.",
        "You did not settle that old score in {place} alone, {when}. {who} was with you.",
        "{who} saw an old score of yours closed in {place}, {when}.",
    } },
    ["person.road.revenge.short"] = { need = { "person", "road" }, lines = {
        "{who} helped you settle an old score in {place}.",
        "{who} was there when the score came due in {place}.",
    } },
    ["person.road.revenge.foe"] = { need = { "person", "road", "foe" }, lines = {
        "{who} stood with you when {foe} finally fell in {place}, {when}.",
        "In {place}, {when}, {who} helped you settle things with {foe}.",
        "{Foe} had beaten you once, and in {place}, {when}, {who} helped you answer it.",
        "You did not face {foe} alone in {place}, {when}. {who} was with you.",
        "{who} was there when you settled the score with {foe} in {place}, {when}.",
    } },
    ["person.road.revenge.foe.short"] = { need = { "person", "road", "foe" }, lines = {
        "{who} helped you settle things with {foe} in {place}.",
        "{who} stood with you against {foe} in {place}.",
    } },
    ["person.road.res"] = { need = { "person", "road" }, lines = {
        "{who} raised you from the ground in {place}, {when}.",
        "In {place}, {when}, you were down, and {who} brought you back.",
        "You owe {who} a rising, in {place}, {when}.",
        "Back in {place}, {when}, {who} would not leave you lying there.",
        "{who} brought you back to your feet in {place}, {when}.",
    } },
    ["person.road.res.short"] = { need = { "person", "road" }, lines = {
        "{who} raised you in {place}.",
        "{who} brought you back in {place}.",
    } },
    ["person.road.save"] = { need = { "person", "road" }, lines = {
        "{who} stepped in for you in {place}, {when}, before it was too late.",
        "In {place}, {when}, {who} pulled you out of a fight you were losing.",
        "Back in {place}, {when}, {who} came between you and the end of it.",
        "You were nearly done in {place}, {when}, and {who} saw that you were not.",
        "{who} kept you standing in {place}, {when}.",
    } },
    ["person.road.save.short"] = { need = { "person", "road" }, lines = {
        "{who} pulled you out of it in {place}.",
        "{who} kept you standing in {place}.",
    } },

    -- (1.4.0, Recall 2.0, A-Q1) the solo road's own memories (RecallRoad.lua),
    -- read from a living volume's moments. {place} the volume's zone, {when}
    -- the moment's age. {who} a person's first name, or "a stranger" when
    -- other players may not be named (so no line leans on a name being one).
    -- {foe} a foe as a line says it, {item} a piece of gear with its "the",
    -- {from} where that piece was first worn, {mount} the mount's own name.
    -- Only what was logged: a potion only when one was, a mend only when it
    -- was your own, a piece "first worn" where it was put on. No feeling.
    ["road.grudge"] = { need = { "road", "grudge" }, lines = {
        "You went back to {place}, {when}, and what had laid you low there fell to you at last.",
        "{Place} had cost you a fall. {When}, you settled it.",
        "An old score in {place}, settled {when}.",
        "{When}, in {place}, the thing that had brought you down was brought down in turn.",
        "Back in {place}, {when}, you finished what that first fall had started.",
    } },
    ["road.grudge.short"] = { need = { "road", "grudge" }, lines = {
        "An old score, settled in {place}.",
        "{Place} had laid you low once. Not twice.",
    } },
    ["road.grudge.foe"] = { need = { "road", "grudge", "foe" }, lines = {
        "{Foe} had laid you low in {place}. {When}, you went back, and {foe} fell.",
        "In {place}, {when}, you settled things with {foe} at last.",
        "You owed {foe} for a fall in {place}. {When}, you paid it back.",
        "{When}, in {place}, it was {foe} who stayed down this time.",
        "You came back for {foe} in {place}, {when}, and {foe} did not get up.",
    } },
    ["road.grudge.foe.short"] = { need = { "road", "grudge", "foe" }, lines = {
        "{Foe} laid you low in {place}. Then you went back.",
        "You settled things with {foe} in {place}.",
    } },
    ["road.grudge.many"] = { need = { "road", "grudge", "many" }, lines = {
        "{Place} brought you down more than once before you had the better of it, {when}.",
        "It took you more than one fall in {place}, but {when} the old score was settled.",
        "More than once, {place} sent you to the ground. {When}, it did not.",
        "{When}, in {place}, after more than one fall, you were the one left standing.",
        "You had fallen in {place} more than once. {When}, you came back and won.",
    } },
    ["road.grudge.many.short"] = { need = { "road", "grudge", "many" }, lines = {
        "More than one fall in {place}, then the score was settled.",
        "{Place} had you down more than once. Not the last time.",
    } },
    ["road.grudge.many.foe"] = { need = { "road", "grudge", "many", "foe" }, lines = {
        "{Foe} brought you down more than once in {place}. {When}, it went the other way.",
        "More than one fall to {foe} in {place}, and then, {when}, the last word was yours.",
        "{When}, in {place}, you finished it with {foe}, after more than one fall.",
        "{Foe} had your measure in {place}, more than once. {When}, you had the better of it.",
        "You fell to {foe} in {place} more than once, and {when} you came back and won.",
    } },
    ["road.grudge.many.foe.short"] = { need = { "road", "grudge", "many", "foe" }, lines = {
        "{Foe} had you down more than once in {place}. Not the last time.",
        "More than one fall to {foe} in {place}. Not the last one.",
    } },
    ["road.grudge.with"] = { need = { "road", "grudge", "who" }, lines = {
        "{who} stood with you in {place}, {when}, the day an old score was settled.",
        "With {who} at your side, you went back into {place}, {when}, and this time you won.",
        "{When}, in {place}, you settled an old score, and {who} was there for it.",
        "{When}, in {place}, {who} saw you settle an old score.",
        "Back in {place}, {when}, {who} was with you the day you went back and won.",
    } },
    ["road.grudge.with.short"] = { need = { "road", "grudge", "who" }, lines = {
        "With {who} beside you, an old score settled in {place}.",
        "{who} was there when you settled it in {place}.",
    } },
    ["road.grudge.with.foe"] = { need = { "road", "grudge", "who", "foe" }, lines = {
        "With {who} at your side, {foe} fell in {place}, {when}, and the old score was settled.",
        "{Foe} had laid you low in {place}. {When}, you went back with {who}, and {foe} fell.",
        "{who} stood with you against {foe} in {place}, {when}. This time it was {foe} who fell.",
        "You went back for {foe} in {place}, {when}, and {who} came with you.",
        "{When}, in {place}, {foe} fell, and {who} was there to see it.",
    } },
    ["road.grudge.with.foe.short"] = { need = { "road", "grudge", "who", "foe" }, lines = {
        "{Foe} fell in {place}, with {who} beside you.",
        "You and {who} settled things with {foe} in {place}.",
    } },
    ["road.raise"] = { need = { "road", "raise", "who" }, lines = {
        "You lay fallen in {place}, {when}, until {who} raised you where you lay.",
        "{who} called you back from death in {place}, {when}.",
        "In {place}, {when}, it was {who} who raised you from where you had fallen.",
        "{When}, in {place}, you fell, and {who} brought you back to your feet.",
        "Back in {place}, {when}, {who} would not leave you lying there.",
    } },
    ["road.raise.short"] = { need = { "road", "raise", "who" }, lines = {
        "{who} raised you where you fell in {place}.",
        "In {place}, {who} brought you back from death.",
    } },
    ["road.save"] = { need = { "road", "save", "who" }, lines = {
        "{who} pulled you back from the edge in {place}, {when}.",
        "You were nearly done for in {place}, {when}, until {who} stepped in.",
        "In {place}, {when}, {who}'s help came just in time.",
        "{When}, in {place}, {who} kept you standing when you were nearly gone.",
        "You owe {who} for {place}, {when}, when you were nearly gone.",
    } },
    ["road.save.short"] = { need = { "road", "save", "who" }, lines = {
        "{who} pulled you back from the edge in {place}.",
        "Nearly gone in {place}, until {who} stepped in.",
    } },
    ["road.duel"] = { need = { "road", "duel", "who" }, lines = {
        "You and {who} crossed blades in {place}, {when}.",
        "{When}, in {place}, you and {who} met in a duel.",
        "In {place}, {when}, you met {who} blade to blade.",
        "{who} tested you blade to blade in {place}, {when}.",
        "Back in {place}, {when}, there was a duel between you and {who}.",
    } },
    ["road.duel.short"] = { need = { "road", "duel", "who" }, lines = {
        "You and {who} crossed blades in {place}.",
        "A duel with {who}, in {place}.",
    } },
    ["road.duel.won"] = { need = { "road", "duel", "who", "won" }, lines = {
        "You bested {who} in a duel in {place}, {when}.",
        "{who} crossed blades with you in {place}, {when}, and you came out on top.",
        "In {place}, {when}, the duel with {who} was yours.",
        "{When}, in {place}, you and {who} met in a duel, and you won it.",
        "You won the duel with {who} in {place}, {when}.",
    } },
    ["road.duel.won.short"] = { need = { "road", "duel", "who", "won" }, lines = {
        "You bested {who} in a duel in {place}.",
        "The duel with {who} in {place} was yours.",
    } },
    ["road.duel.lost"] = { need = { "road", "duel", "who", "lost" }, lines = {
        "{who} bested you in a duel in {place}, {when}.",
        "You crossed blades with {who} in {place}, {when}, and the duel went to {who}.",
        "In {place}, {when}, {who} had the better of you, blade to blade.",
        "{When}, in {place}, you met {who} in a duel and lost it.",
        "You lost the duel with {who} in {place}, {when}.",
    } },
    ["road.duel.lost.short"] = { need = { "road", "duel", "who", "lost" }, lines = {
        "{who} bested you in a duel in {place}.",
        "The duel in {place} went to {who}.",
    } },
    ["road.emote"] = { need = { "road", "emote", "who", "deed" }, lines = {
        "{who} {deed} when you fell in {place}, {when}.",
        "You fell in {place}, {when}, and {who} {deed}.",
        "{When}, in {place}, you fell, and {who} {deed}.",
        "When you fell in {place}, {when}, {who} {deed}.",
        "Back in {place}, {when}, you fell, and {who} {deed}.",
    } },
    ["road.emote.short"] = { need = { "road", "emote", "who", "deed" }, lines = {
        "You fell in {place}, and {who} {deed}.",
        "{who} {deed} when you fell in {place}.",
    } },
    ["road.gear"] = { need = { "road", "item" }, lines = {
        "{Item} served you a long while before you set it aside in {place}, {when}.",
        "In {place}, {when}, you put away {item} after long service.",
        "{When}, in {place}, {item} came off for the last time.",
        "You set {item} aside in {place}, {when}, after a long road together.",
        "Back in {place}, {when}, {item} was put away at last.",
    } },
    ["road.gear.short"] = { need = { "road", "item" }, lines = {
        "{Item} was put away in {place}, after long service.",
        "In {place}, you set {item} aside at last.",
    } },
    ["road.gear.from"] = { need = { "road", "item", "from" }, lines = {
        "You first wore {item} in {from}. In {place}, {when}, you set it aside at last.",
        "{Item} was first worn in {from}, and it served until {place}, {when}.",
        "{When}, in {place}, you put away {item}, first worn back in {from}.",
        "Back in {place}, {when}, you set aside {item}. You had first worn it in {from}.",
        "{Item} came on in {from} and came off in {place}, {when}.",
    } },
    ["road.gear.from.short"] = { need = { "road", "item", "from" }, lines = {
        "{Item}, first worn in {from}, put away in {place}.",
        "First worn in {from}, set aside in {place}: {item}.",
    } },
    ["road.mount"] = { need = { "road", "mount" }, lines = {
        "Your first ride began in {place}, {when}.",
        "In {place}, {when}, you rode for the first time.",
        "{When}, in {place}, you had a mount of your own at last.",
        "Back in {place}, {when}, you rode out for the first time.",
        "{Place} was where your first ride began, {when}.",
    } },
    ["road.mount.short"] = { need = { "road", "mount" }, lines = {
        "Your first ride began in {place}.",
        "In {place}, you rode for the first time.",
    } },
    ["road.mount.named"] = { need = { "road", "mount", "named" }, lines = {
        "Your first ride began in {place}, {when}, on your {mount}.",
        "In {place}, {when}, you rode your {mount} for the first time.",
        "{When}, in {place}, the {mount} became your first mount.",
        "Back in {place}, {when}, you rode out on your {mount} for the first time.",
        "{Place} was where your first ride began, {when}, on your {mount}.",
    } },
    ["road.mount.named.short"] = { need = { "road", "mount", "named" }, lines = {
        "Your first ride, on your {mount}, began in {place}.",
        "In {place}, you first rode your {mount}.",
    } },

    -- (1.4, after Round C) a friend's help in a dungeon (RecallHelp.lua) and a
    -- stranger's blessing, gift or trade on the road (RecallRoad.lua)
    ["help.food.me.asked"] = { need = { "help", "food", "me", "asked" }, lines = {
        "You asked, and {who} handed you {item} in {place}, {when}.",
        "In {place}, {when}, {who} passed you {item} when you asked for it.",
        "{who} answered your ask with {item} in {place}, {when}.",
        "{When}, in {place}, you asked, and {item} came from {who}.",
        "You were asking in {place}, {when}, and {who} gave you {item}.",
    } },
    ["help.food.me.asked.short"] = { need = { "help", "food", "me", "asked" }, lines = {
        "{who} handed you {item} when you asked, in {place}.",
        "You asked, and {who} gave you {item} in {place}.",
    } },
    ["help.food.me.low"] = { need = { "help", "food", "me", "low" }, lines = {
        "You were nearly gone in {place}, {when}, and {who} handed you {item}.",
        "In {place}, {when}, {who} passed you {item} after you had nearly fallen.",
        "{who} gave you {item} in {place}, {when}, not long after you had nearly fallen.",
        "{When}, in {place}, you had nearly fallen, and {who} handed you {item}.",
        "Nearly down in {place}, {when}, you got {item} from {who}.",
    } },
    ["help.food.me.low.short"] = { need = { "help", "food", "me", "low" }, lines = {
        "Nearly gone in {place}, you got {item} from {who}.",
        "{who} handed you {item} after you nearly fell in {place}.",
    } },
    ["help.food.me.friend"] = { need = { "help", "food", "me", "friend" }, lines = {
        "{who} handed you {item} in {place}, {when}.",
        "In {place}, {when}, {who} passed you {item}.",
        "{When}, in {place}, {item} came to you from {who}.",
        "You had {item} from {who} in {place}, {when}.",
        "{who} shared {item} with you in {place}, {when}.",
    } },
    ["help.food.me.friend.short"] = { need = { "help", "food", "me", "friend" }, lines = {
        "{who} handed you {item} in {place}.",
        "In {place}, {who} passed you {item}.",
    } },
    ["help.food.them.asked"] = { need = { "help", "food", "them", "asked" }, lines = {
        "{who} asked, and you handed over {item} in {place}, {when}.",
        "In {place}, {when}, you passed {who} {item} when it was asked for.",
        "You answered {who} with {item} in {place}, {when}.",
        "{When}, in {place}, {who} asked, and {item} came from you.",
        "{who} was asking in {place}, {when}, and you gave {item}.",
    } },
    ["help.food.them.asked.short"] = { need = { "help", "food", "them", "asked" }, lines = {
        "{who} asked, and you handed over {item} in {place}.",
        "You passed {who} {item} when asked, in {place}.",
    } },
    ["help.food.them.low"] = { need = { "help", "food", "them", "low" }, lines = {
        "{who} was nearly gone in {place}, {when}, and you handed over {item}.",
        "In {place}, {when}, you passed {who} {item} after a near fall.",
        "You gave {who} {item} in {place}, {when}, not long after {who} had nearly fallen.",
        "{When}, in {place}, {who} had nearly fallen, and you handed over {item}.",
        "Nearly down in {place}, {when}, {who} got {item} from you.",
    } },
    ["help.food.them.low.short"] = { need = { "help", "food", "them", "low" }, lines = {
        "{who} nearly fell in {place}, and got {item} from you.",
        "You handed {who} {item} after a near fall in {place}.",
    } },
    ["help.food.them.friend"] = { need = { "help", "food", "them", "friend" }, lines = {
        "You handed {who} {item} in {place}, {when}.",
        "In {place}, {when}, you passed {who} {item}.",
        "{When}, in {place}, {item} went from you to {who}.",
        "{who} had {item} from you in {place}, {when}.",
        "You shared {item} with {who} in {place}, {when}.",
    } },
    ["help.food.them.friend.short"] = { need = { "help", "food", "them", "friend" }, lines = {
        "You handed {who} {item} in {place}.",
        "In {place}, you passed {who} {item}.",
    } },
    ["help.bless.me.asked"] = { need = { "help", "bless", "me", "asked" }, lines = {
        "You asked, and {who} laid {spell} on you in {place}, {when}.",
        "In {place}, {when}, {who} gave you {spell} when you asked for it.",
        "{who} answered your ask with {spell} in {place}, {when}.",
        "{When}, in {place}, you asked, and {spell} came from {who}.",
        "You were asking in {place}, {when}, and {who} laid {spell} on you.",
    } },
    ["help.bless.me.asked.short"] = { need = { "help", "bless", "me", "asked" }, lines = {
        "{who} laid {spell} on you when you asked, in {place}.",
        "You asked, and {who} gave you {spell} in {place}.",
    } },
    ["help.bless.me.low"] = { need = { "help", "bless", "me", "low" }, lines = {
        "You were nearly gone in {place}, {when}, and {who} laid {spell} on you.",
        "In {place}, {when}, {who} gave you {spell} after you had nearly fallen.",
        "{who} laid {spell} on you in {place}, {when}, not long after you had nearly fallen.",
        "{When}, in {place}, you had nearly fallen, and {who} gave you {spell}.",
        "Nearly down in {place}, {when}, you got {spell} from {who}.",
    } },
    ["help.bless.me.low.short"] = { need = { "help", "bless", "me", "low" }, lines = {
        "Nearly gone in {place}, you got {spell} from {who}.",
        "{who} laid {spell} on you after you nearly fell in {place}.",
    } },
    ["road.buff"] = { need = { "road", "buff", "who" }, lines = {
        "{who} laid a blessing on you in {place}, {when}.",
        "In {place}, {when}, a blessing settled on you from {who}.",
        "{When}, in {place}, {who} blessed you in passing.",
        "{who} blessed you in passing in {place}, {when}.",
        "Back in {place}, {when}, {who} laid a blessing on you.",
    } },
    ["road.buff.short"] = { need = { "road", "buff", "who" }, lines = {
        "{who} blessed you in passing in {place}.",
        "A blessing from {who}, in {place}.",
    } },
    ["road.buff.spell"] = { need = { "road", "buff", "who", "spell" }, lines = {
        "{who} laid {spell} on you in {place}, {when}.",
        "In {place}, {when}, {spell} settled on you from {who}.",
        "{When}, in {place}, {who} gave you {spell} in passing.",
        "{who} gave you {spell} in passing in {place}, {when}.",
        "Back in {place}, {when}, {who} laid {spell} on you.",
    } },
    ["road.buff.spell.short"] = { need = { "road", "buff", "who", "spell" }, lines = {
        "{who} gave you {spell} in passing in {place}.",
        "{spell} from {who}, in {place}.",
    } },
    ["road.gift"] = { need = { "road", "gift", "who" }, lines = {
        "{who} gave you a gift in {place}, {when}, and asked nothing back.",
        "In {place}, {when}, {who} handed you a gift.",
        "{When}, in {place}, a gift came to you from {who}.",
        "{who} put a gift in your hands in {place}, {when}.",
        "Back in {place}, {when}, {who} gave you something for nothing.",
    } },
    ["road.gift.short"] = { need = { "road", "gift", "who" }, lines = {
        "A gift from {who}, in {place}.",
        "{who} handed you a gift in {place}.",
    } },
    ["road.trade"] = { need = { "road", "trade", "who" }, lines = {
        "You and {who} struck a trade in {place}, {when}.",
        "In {place}, {when}, you traded with {who}.",
        "{When}, in {place}, you and {who} made a trade.",
        "{who} traded with you in {place}, {when}.",
        "Back in {place}, {when}, there was a trade between you and {who}.",
    } },
    ["road.trade.short"] = { need = { "road", "trade", "who" }, lines = {
        "A trade with {who}, in {place}.",
        "You and {who} traded in {place}.",
    } },
}

for k, v in pairs(groups) do enUS[k] = v end
