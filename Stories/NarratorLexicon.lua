-- Retold - NarratorLexicon.lua (0.8.3)
-- The built-in writer's dictionary: what party talk means. Data only.
-- NarratorSpeech.lua reads a line with it (what kind of line it is, what
-- it means, how to retell it, whether it may be quoted); nothing here is
-- ever shown as it stands. One table per language the party may write
-- in (ns.NARRATOR_LEXICON.enUS today): another language adds a table
-- here and its sentences in NarratorWords.lua, not new code.
--  * kinds: one-word answers and throwaway lines, by what they mean
--  * laugh, filler, smiley: what a quote is cleaned of
--  * (1.1.0: there is no swear list. What a player said is never
--    filtered, bleeped or left out for its language.)
--  * chatspeak, apostrophe: shorthand written out for a retelling, and
--    the missing apostrophes a quote gets back
--  * report: how "I forgot my keys" becomes "she had forgotten her keys"
--  * tongues: phrases from other languages and from the world's own
--    tongues, each with what it means ("gomen nasai" = an apology in
--    Japanese), so the narrator can say what was meant and in which
--    tongue. Matching forgives a typo (NarratorSpeech.lua).
local _, ns = ...

local function Set(words)
    local t = {}
    for w in words:gmatch("%S+") do t[w] = true end
    return t
end

-- "a=b c=d" -> { a = "b", c = "d" } ("_" stands for a space in a value)
local function Map(pairs_)
    local t = {}
    for k, v in pairs_:gmatch("(%S+)=(%S+)") do t[k] = (v:gsub("_", " ")) end
    return t
end

local L = {}
ns.NARRATOR_LEXICON = { enUS = L }
-- The language the narrator reads and writes in (one today)
function ns.NarratorLanguage() return "enUS" end
function ns.NarratorLexicon() return ns.NARRATOR_LEXICON[ns.NarratorLanguage()] or L end

-- =========================================================
-- One-word lines, by what they mean. Never quoted: understood (an
-- agreement, a thank-you) or left out.
-- =========================================================
L.kinds = {
    agree = Set("yes yea yeah yep yup ye ya yas yess y aye sure ok okay okey oki k kk alright alrighty right true indeed agreed correct exactly ofc absolutely definitely totally same mhm affirmative coolio cool fine np good perfect"),
    deny = Set("no nope nah nay naw negative never n"),
    ready = Set("r rdy ready rdy! go gogo goo pull rr"),
    thanks = Set("ty thx thanks thank thanx tnx tyvm tysm cheers danke thankyou tyy thxx"),
    greet = Set("hi hello hey heya hiya hey! yo sup howdy greetings hallo ello o/ hai"),
    bye = Set("bye cya cu goodbye farewell gn bb byebye later laters seeya ciao o7"),
    back = Set("b bk back re here"),
    pause = Set("brb afk sec 1sec moment min 1min bio wait hold quick"),
    praise = Set("nice gj gz gratz grats grat congrats congratz wp gg ggs ggwp sweet neat great awesome noice n1 kudos bravo woo woot yay yaay"),
    sorry = Set("sorry sry srry soz mb oops whoops oopsie apologies"),
    unsure = Set("idk dunno donno maybe hmm hm mmm eh meh hmmm"),
    coming = Set("coming omw otw inc incoming"),
    noise = Set("a an i im i'm oh ah o uh um er erm so and or but the well a= x d p one all guys everyone folks team ppl then too"),
}
-- A line made only of these is a laugh
L.laugh = Set("lol lol! lmao lmfao rofl haha hahaha hahah ahaha ahah ahahha ahahah ahahaha hahaa hahah hehe hehehe hihi xd xdd xddd kek kekw lul lulz lolol lel jaja jajaja")
L.laughInside = { "%f[%a]lol%f[%A]", "haha", "hehe", "%f[%a]xd+%f[%A]", "%f[%a]lmao%f[%A]", "%f[%a]rofl%f[%A]", "jaja" }
-- Small words a quote loses at its start and at its end
L.fillerLead = Set("eh ah oh uh um er erm hm hmm lol lmao haha hehe xd ok okay ow")
L.fillerTail = Set("lol lmao haha hehe xd rofl hahaha")
-- Smileys and marks a quote loses
L.smiley = { ":%-?[%)%(DPpoO/\\|%]%[3]+", ";%-?[%)%(DPp]+", ":'%-?[%)%(]", "%f[%w][xX][dD]+%f[%W]", "%^%^+", "%._%.", "o_o", "O_O", "%-_%-", ">_<", "<3", "%f[%w][oO]/%f[%W]", "\\[oO]%f[%W]", ":[%*%$%@]", "=%)", "=D", "=%(" }

-- 1.1.0: what a line may name as the start of the trouble ("pulled by
-- pet") and how the book calls it. The book never says whose it was:
-- the line did not. In character these already read as the world's own
-- words (a pet, a foe that ran, guards on their round).
L.cause = { pet = "a pet", pets = "a pet", runner = "a foe that ran", runners = "foes that ran",
    pat = "a patrol", patrol = "a patrol", pats = "a patrol", patrols = "a patrol" }
L.causePet = { pet = true, pets = true }

-- =========================================================
-- 1.1.0: what one voice keeps doing through a run (NarratorVoices.lua),
-- one entry per kind, in the order a tie is settled:
--   orders  a line that opens on an order ("follow", "stack here")
--   acts    what NarratorSpeech.lua read the line as
--   cues    words of the line;  phrases: words in a row
--   floor   how many such lines make a thread
--   share   of all such lines the party gave (orders only); a tank
--           needs no share
--   moments how many spells of the run it was said in (lines three
--           minutes apart or more are different spells)
-- Quiet help is never painted as a trait: every kind has a floor.
-- =========================================================
L.voiceMax = 2              -- threads in one run
L.voiceGap = 180            -- seconds: lines this far apart are two moments
L.voiceAnswer = 20          -- seconds: an answer in character right after a thread's last line sets its joke up
L.voices = {
    { kind = "leading", orders = true, floor = 5, share = 0.4, tank = true },
    { kind = "lost", acts = { askway = true }, floor = 3, moments = 2 },
    { kind = "hurrying", cues = Set("fast faster asap hurry quick quickly"), phrases = { "hurry up", "get moving", "get going" },
        floor = 3, moments = 2 },
    { kind = "mana", acts = { mana = true }, cues = Set("mana oom"), floor = 4 },
}
-- a line that opens on one of these is an order (after a name or a class
-- it is spoken to: "priest follow")
L.voiceOrder = Set("follow stay stack focus pull kill go wait stop come hold spread run kite sheep trap interrupt kick stun taunt stand swim jump dont don't careful watch avoid move attack trust back")
L.voiceOrderPhrases = { "gonna pull", "going to pull", "will pull", "lets focus", "let's focus" }
L.voiceAddress = Set("all everyone guys ok okay and then so now please pls")
-- what a "routine buff request" is about (told as nothing at all)
L.buffTalk = Set("rebuff rebuffs buff buffs motw gotw int intellect spirit fort fortitude kings")
-- a question that opens on one of these, answered flatly, is a joke
L.qaOpen = Set("why how")
-- words that name nothing by themselves: a quote made of these is no back cover line
L.vague = Set("skill spell thing things stuff that this it yes no yeah nope okay one ones here there")
L.qaAnswerLead = Set("cuz because coz cos bc so well it")
-- 1.1.0: when a retelling would read rough. After one of L.takesThing a
-- thing is named; a bare word there that is none of L.bareOk (and no
-- name, no plural, no "-ing") is a dropped article ("get manuscript"),
-- and the line is quoted as it was said instead of retold.
L.takesThing = Set("get got gets getting grab grabbed find found finds kill killed loot looted open opened click clicked use used take took bring brought skip skipped pull pulled")
L.bareOk = Set([[a an the this that these those my your his her its our their some any more less all both each every no not another other
    it him them us me you he she they we there here up out in on off back away down over through past to for from with at by of and or but
    one two three four five six seven eight nine ten first last next
    water mana food drink help time aggro gold loot gear health healing damage threat rest home going ready done lost stuck
    what where when who why how if so as than too also just only still already again now then soon later
    everything something anything nothing everyone someone anyone nobody much many most enough rid hold care]])
-- =========================================================
-- Shorthand written out, for a retelling ("idr where he was" -> "I don't
-- remember where he was"). Not used in a quote: a quote keeps its words.
-- =========================================================
L.chatspeak = Map([[u=you ur=your urs=yours pls=please plz=please plox=please thx=thanks ty=thanks tnx=thanks
    sry=sorry srry=sorry soz=sorry mb=my_bad brb=be_right_back omw=on_my_way gg=good_game np=no_problem
    abt=about bc=because cuz=because cos=because coz=because cause=because tho=though thow=though altho=although
    idk=I_don't_know idr=I_don't_remember idc=I_don't_care ik=I_know dunno=don't_know donno=don't_know
    gonna=going_to wanna=want_to wanne=want_to gotta=have_to hafta=have_to lemme=let_me gimme=give_me kinda=kind_of sorta=sort_of
    ppl=people sb=somebody smth=something sth=something nth=nothing rn=right_now atm=at_the_moment asap=as_soon_as_possible
    dung=dungeon dugeon=dungeon inst=instance dmg=damage hp=health
    res=resurrect rez=resurrect ress=resurrect rezz=resurrect chasts=chests
    w/=with w/o=without b4=before &=and pt=party grp=group
    im=I_am ive=I_have ill=I_will id=I_would i'm=I_am i've=I_have i'll=I_will i'd=I_would
    dont=don't doesnt=doesn't didnt=didn't cant=can't wont=won't isnt=isn't wasnt=wasn't arent=aren't werent=weren't
    couldnt=couldn't wouldnt=wouldn't shouldnt=shouldn't havent=haven't hasnt=hasn't hadnt=hadn't
    thats=that_is whats=what_is theres=there_is heres=here_is hes=he_is shes=she_is its=it_is it's=it_is that's=that_is
    there's=there_is he's=he_is she's=she_is we're=we_are they're=they_are you're=you_are youre=you_are
    lets=let_us let's=let_us gotcha=got_it ofc=of_course prob=probably probs=probably probly=probably probablty=probably
    neeed=need neeeed=need sooo=so soooo=so sooooo=so noo=no nooo=no yess=yes heree=here]])
-- The apostrophes a quote gets back (the word stays the speaker's)
L.apostrophe = Map([[dont=don't doesnt=doesn't didnt=didn't cant=can't wont=won't isnt=isn't wasnt=wasn't arent=aren't
    couldnt=couldn't wouldnt=wouldn't shouldnt=shouldn't havent=haven't hasnt=hasn't thats=that's whats=what's theres=there's
    im=I'm ive=I've oclock=o'clock youre=you're theyre=they're]])
-- Slips of the keyboard a quote is spared
L.typo = Map([[arleady=already alredy=already allready=already teh=the thow=though tho=though tought=thought thier=their
    recieve=receive recieved=received wich=which becuase=because becasue=because definately=definitely seperate=separate
    wierd=weird untill=until tommorow=tomorrow tomorow=tomorrow alot=a_lot aswell=as_well ofcourse=of_course flamable=flammable
    danm=damn probaly=probably realy=really togheter=together freind=friend freinds=friends beleive=believe wanne=want_to
    saddly=sadly missclicked=misclicked lvd=levelled an_other=another]])
-- "its" before one of these is "it's" ("its fine", "its a trap")
L.itsIs = Set([[fine ok okay a an the not just one two three all so too been going gonna like only time over done good bad here there
    dead up down ours yours mine his hers him her me us them my your our no still now really very pretty that this what why how who
    probably likely gone coming on off in out right wrong true easy hard fun funny weird]])
-- A small number alone in a quote is written out
L.numberWord = { "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve" }

-- =========================================================
-- How a line in the first person is retold ("reported speech"). English
-- grammar as data: the pronouns to swap, and each verb's form one step
-- back in time. {sub} {obj} {pos} {posp} {refl} are the speaker's words (she, her,
-- her, hers, herself).
-- =========================================================
L.report = {
    -- first person -> the speaker
    first = { i = "{sub}", me = "{obj}", my = "{pos}", mine = "{posp}", myself = "{refl}",
        we = "they", us = "them", our = "their", ours = "theirs", ourselves = "themselves" },
    -- the one spoken to ("you need to walk back" told of her)
    second = { you = "{sub2}", your = "{pos2}", yours = "{posp2}", yourself = "{refl2}" },
    -- "you" before one of these is the one doing it; else the one it is done to
    youDoes = Set("are were need have had can could will would should must do did don't didn't can't won't got get go went know knew want think see said say might may managed"),
    -- helping verbs: these step back wherever they stand ("it is" -> "it was")
    aux = Set("am is are have has do does don't doesn't can can't cannot will won't isn't aren't haven't hasn't"),
    -- after one of these the next verb keeps its plain form ("could go", "did not know")
    modal = Set("can could will would shall should may might must to did do does don't doesn't didn't can't cannot won't couldn't wouldn't shouldn't"),
    -- "you are" told of one person is "she was"
    one = Map("are=was were=was aren't=was_not weren't=was_not have=had"),
    -- the words of a person, by the sex the game shows (2 he, 3 she)
    person = { [2] = { sub = "he", obj = "him", pos = "his", posp = "his", refl = "himself" },
        [3] = { sub = "she", obj = "her", pos = "her", posp = "hers", refl = "herself" } },
    group = { sub = "they", obj = "them", pos = "their", posp = "theirs", refl = "themselves" },
    -- a word the line may end on that the retelling leaves out
    tail = { thx = true, thanks = true, ty = true, tnx = true, sry = true, sorry = true, lol = true, haha = true, tho = true, though = true,
        btw = true, imo = true, tbh = true, ["i think"] = true, ["i guess"] = true },
    -- after "I" or "we", these are no verbs
    notVerb = Set("all both too each now then also not here there ok okay good ready done sure sorry back out off down the and but for with from into over under about again"),
    -- who can stand before a verb ("she was", "someone is")
    subject = Set("i we he she it they you that this there who someone somebody anyone anybody everyone everybody nobody one"),
    -- a word that may stand between the subject and its verb
    adverb = Set("still also just really never always only already probably actually even almost nearly kinda sorta totally definitely honestly literally simply"),
    -- a verb right after its subject, one step back ("I need" -> "she needed")
    back = Map([[am=was is=was are=were have=had has=had do=did does=did don't=did_not doesn't=did_not didn't=did_not
        can=could can't=could_not cannot=could_not will=would won't=would_not shall=should may=might
        isn't=was_not aren't=were_not wasn't=was_not weren't=were_not haven't=had_not hasn't=had_not couldn't=could_not wouldn't=would_not shouldn't=should_not
        need=needed needs=needed want=wanted wants=wanted think=thought thinks=thought know=knew knows=knew
        see=saw sees=saw hate=hated hates=hated love=loved loves=loved like=liked likes=liked
        hope=hoped hopes=hoped guess=guessed feel=felt feels=felt mean=meant means=meant
        get=got gets=got go=went goes=went come=came comes=came keep=kept keeps=kept
        look=looked looks=looked seem=seemed seems=seemed remember=remembered forget=forgot
        wonder=wondered believe=believed suppose=supposed doubt=doubted understand=understood
        wish=wished try=tried tries=tried use=used uses=used wait=waited work=worked works=worked
        take=took takes=took make=made makes=made say=said says=said tell=told find=found
        thought=had_thought forgot=had_forgotten got=had_got did=had_done was=had_been were=had_been had=had_had
        found=had_found missed=had_missed lost=had_lost saw=had_seen went=had_gone came=had_come took=had_taken
        made=had_made said=had_said told=had_told pulled=had_pulled died=had_died managed=had_managed
        tried=had_tried used=had_used knew=had_known meant=had_meant heard=had_heard read=had_read
        could=could would=would should=should might=might must=had_to
        bet=bet cut=cut put=put let=let set=set hit=hit hurt=hurt quit=quit run=ran win=won lose=lost buy=bought bring=brought
        pay=paid send=sent sell=sold hear=heard hold=held leave=left fall=fell stand=stood sit=sat eat=ate drink=drank
        give=gave swim=swam fight=fought break=broke catch=caught choose=chose draw=drew drive=drove fly=flew grow=grew
        hide=hid lead=led meet=met read=read ride=rode rise=rose sleep=slept speak=spoke spend=spent steal=stole
        teach=taught throw=threw wear=wore write=wrote]]),
    -- these never move ("to do", "can do")
    after = Set("to"),
    -- a line that opens on its verb: whose doing it was
    bareI = Set("found got missed pulled lost saw killed looted forgot died did tried used need needed have had want think thought know love hate"),
    bareIt = Set("felt was looked seemed went took sounds seems looks feels is works worked"),
    -- words a retelling may not keep (the line is quoted or left out)
    never = Set("lol lmao rofl haha xd tbh imo imho smh ikr irl omg af"),
}

-- =========================================================
-- What a line asks or says, by its words (patterns on the lowercased
-- line). The first that fits wins. NarratorSpeech.lua gives each its
-- retelling. "%s" in a pattern is a real space after trimming.
-- =========================================================
L.way = { "which way", "what way", "where to", "where now", "right way", "wrong way", "where do we go", "where are we going",
    "is this the way", "got lost", "am lost", "im lost", "i'm lost", "lost again", "where next", "how to go",
    -- (1.1.0: asking where the way is, and how to get out)
    "where is the way", "where's the way", "wheres the way", "where do w%a* go", "where do w%a* get out", "where to get out",
    "where is the exit", "where's the exit", "how do we get out" }
L.direction = Set("left right straight north south east west up down upstairs downstairs back forward ahead")
L.mana = { "%f[%a]oom%f[%A]", "low mana", "no mana", "out of mana", "need mana", "mana break", "let me drink", "need to drink",
    "need a drink", "drinking", "^mana%s*%??$", "%f[%a]drink%f[%A]", "out of water", "need water" }
L.resurrect = { "%f[%a]res+%f[%A]", "%f[%a]rez+%f[%A]", "resurrect", "revive", "raise me", "get me up" }
L.giveUp = { "^nvm", "never ?mind", "forget it", "^whatever", "^oh well", "i give up", "giving up", "^ok then", "^okay then", "^fine then",
    "screw it", "screw this", "fuck it", "fuck this", "fuck me", "nvm then", "too late now" }
-- a line that opens on one of these tells someone to do it
L.imperative = Set([[go wait stop stack kill focus pull follow swim come stay use touch loot drink jump look turn take click keep hold
    skip get move watch let roll open pick heal tank run stand be give bring put start try check kite sheep trap mark attack
    hit grab help summon switch swap save press read rest eat buff rebuff dispel cleanse interrupt kick stun taunt group spread
    hug walk ride mount dismount leave join invite inv trade sell buy repair hearth port tp res rez fight worry forget die
    panic release tell ask say shoot cast drop equip wear pass need greed bandage sit]])
-- asking for a moment
L.pauseSaid = { "%f[%a]sec%f[%A]", "%f[%a]brb%f[%A]", "%f[%a]afk%f[%A]", "a moment", "one moment", "a minute", "one minute", "%f[%a]bio%f[%A]", "be right back" }
-- giving the way, and one-phrase answers that mean yes
L.wayGiven = { "^on me", "over here", "this way", "follow me", "back here", "up here", "down here", "we turn %a+", "turn %a+ here",
    "^due %a+", "^just straight", "go %a+ here", "^back here$", "^up here$", "^its here$", "^it's here$", "^right here$", "^in here$", "north ?west", "north ?east", "south ?west", "south ?east" }
L.agreeSaid = { "^go for it", "^go ahead", "^all good", "^no worries", "^no problem", "^no probs", "^sounds good", "^good call",
    "^fair enough", "^got it", "^will do", "^on it", "^already on it", "^please do", "^works for me", "^fine by me", "^i think so",
    "^but sure", "^sure,", "^yeah sure", "^of course", "^np ", "^no prob" }
-- how a quoted line was said, read from its own words, so the lead is a
-- book's ("warned", "grumbled") and not "said" every time; first match wins
L.leadMood = {
    { mood = "sorry", cues = { "^sorry", "^so sorry", "^my bad", "^oops", "^whoops", "^my fault", "^apologies" } },
    { mood = "warn", cues = { "^wait", "^careful", "^be careful", "^watch out", "^watch ", "^hold on", "^hold up", "^stop", "^don't", "^do not", "^look out", "^incoming" } },
    { mood = "calm", cues = { "^it's fine", "^its fine", "^no worries", "^all good", "^it's ok", "^its ok", "^relax", "^easy", "^don't worry", "^no problem", "^we're fine", "^we got this" } },
    { mood = "grumble", cues = { "^ugh", "^again", "^not again", "^seriously", "^really%?", "^why ", "^oh no", "^great%.", "^come on", "^typical" } },
    { mood = "cry", cues = { "!$", "!\"?$" } },
}
-- class words as people say them, to tell who is spoken to ("shamen do
-- you have tremor totem?")
L.class = Map([[warrior=Warrior warr=Warrior war=Warrior paladin=Paladin pala=Paladin pally=Paladin hunter=Hunter hunt=Hunter
    rogue=Rogue priest=Priest shaman=Shaman shammy=Shaman sham=Shaman mage=Mage warlock=Warlock lock=Warlock druid=Druid]])
L.role = Map("tank=TANK healer=HEALER heals=HEALER heal=HEALER")

-- Words that name no thread: a thing counts as a thread only when it is
-- none of these and comes back in talk far apart
L.common = Set([[the a an and or but if so then than that this these those there here it its is are was were be been am do does did
    have has had will would can could should may might must not no yes i you he she we they me him her us them my your his our their
    what where when who why how which with for from into onto over under about after before again also just only very much more most
    some any all one two three first last next new old good bad nice great big little lot lots thing things stuff way ways time times
    boss bosses run runs group party dungeon quest quests fight fights pull pulls tank healer heal heals mana loot roll rolls need needs
    greed pass kill kills dead die died death level levels gear item items bag bags gold guy guys man dude people someone anyone everyone
    something anything nothing everything now later soon still already yet back here there right left up down out in on off
    sec min minute minutes moment wait ready go going gone come coming came get got getting give take took make made see saw look
    know think thought want wanted like love hate say said tell told try tried use used let lets please thanks thank sorry okay ok
    mob mobs adds add pack packs trash pet pets spell spells buff buffs hp dps aggro chat game wow classic everything side end start
    place door room water rest other others same different kind bit sure maybe probably really actually well oh ah haha lol
    idea find found though quite long far near away keep kept still even ever never always many few each every both such own]])

-- Quests as errands: the part of a foe a quest asks for, and the verbs a
-- goal done by hand opens on ("Shut off Main Control Valve")
L.trophy = Set("head heart gem skull claw fang horn tusk eye hand hide pelt scale tooth crown mane wing tail ear paw talon blood essence")
L.deedVerb = Set([[shut sit use talk speak find destroy light plant place activate open close escort defend protect deliver bring
    explore scout reach enter visit search free rescue burn ring read test lead follow summon defeat extinguish douse release
    signal fire sound set put pour drink eat feed heal cure cleanse bless inspect examine investigate check touch capture tame
    collect gather cross climb swim ride return go meet locate discover break smash seal unseal unlock lock plant water harvest]])

-- Words of a line that was sure of itself ("its fine, its 1 ad"): when
-- the fight starts right after it, the line spoke too soon
L.calm = Set("fine easy ez only just safe np nothing chill relax sure trust simple quick clear")

-- Words of the game table, not of the world: a line with one of them is
-- not said in character
L.jargon = Set([[pve pvp flagged flag npc npcs quest quests boss bosses loot looted lot roll rolls rolled reroll greed need mana oom
    tank tanks tanking healer healers heal heals healing dps dungeon dung instance raid lvl lvls level levels leveled lvd xp exp
    aggro aggrod mob mobs add adds ads pack packs pull pulls pulled trash spawn spawns respawn respawns mount mounts summon summons
    gear gearz trinket tooltip talent talents spec respec press click clicked missclicked key keybind macro addon addons ui chat
    hp mp cd cds cc buff buffs debuff nerf pug ffs tbh imo btw lfg lfm dmg kite kiting afk brb bio ilvl lag lagging dc gg gz gratz grats
    classic retail server realm alt alts main toon char rank spell spells totem ability abilities stats stat int spirit agi stam
    spellpower crit proc procs aoe dot dots hots tp teleport hearth hs res rez ress wipe wiped wiping escort linear mechs mechanic
    mechanics parkour bandage blues epics epic rares rare drop drops dropped set tier bis farm farming grind grinding rep
    pala pally shammy shamen feral enh enhc resto ret prot
    ok okay yeah yea yep yup nope nah lol haha xd sec mins min]])

-- =========================================================
-- Irregular verbs of an emote, in the past ("moos" -> "mooed" needs no
-- entry; "sits" -> "sat" does)
-- =========================================================
L.past = Map([[sits=sat says=said falls=fell runs=ran goes=went makes=made takes=took gives=gave has=had is=was are=were
    bursts=burst weeps=wept sings=sang drinks=drank eats=ate lies=lay stands=stood shakes=shook holds=held blows=blew
    kneels=knelt sleeps=slept thinks=thought feels=felt tells=told lets=let begins=began breaks=broke brings=brought
    catches=caught comes=came does=did draws=drew falls=fell feeds=fed fights=fought finds=found flies=flew gets=got
    grows=grew hangs=hung hears=heard hides=hid hits=hit keeps=kept knows=knew leads=led leaves=left loses=lost
    meets=met pays=paid puts=put reads=read rides=rode rings=rang rises=rose sees=saw seeks=sought sells=sold sends=sent
    sets=set shoots=shot shuts=shut sinks=sank slides=slid speaks=spoke spends=spent spins=spun spits=spat steals=stole
    sticks=stuck strikes=struck swears=swore sweeps=swept swims=swam swings=swung teaches=taught tears=tore
    throws=threw wakes=woke wears=wore wins=won writes=wrote bites=bit bows=bowed cries=cried tries=tried
    lays=laid grins=grinned nods=nodded hugs=hugged pats=patted claps=clapped shrugs=shrugged begs=begged
    slaps=slapped taps=tapped hops=hopped stops=stopped drops=dropped grabs=grabbed winks=winked spits=spat
    you=you]])

-- =========================================================
-- Tongues: phrases from other languages and from the world's own
-- tongues, with what each one means. { "phrase", "meaning" } or
-- { "phrase", "meaning", weak = true } for a phrase that is also an
-- everyday English word (it counts only beside a sure phrase of the
-- same tongue). Meanings: greet bye thanks sorry help yes no please
-- cheer insult curse love good friend toast night morning what go wait
-- battlecry blessing wow. A curse is never printed; it is told as a
-- curse in that tongue.
-- =========================================================
L.tongues = {
    { name = "Japanese", phrases = {
        { "tasukete kure", "help" }, { "tasukete", "help" }, { "gomen nasai", "sorry" }, { "gomenasai", "sorry" }, { "gomen", "sorry" },
        { "sumimasen", "sorry" }, { "arigato", "thanks" }, { "arigatou", "thanks" }, { "arigato gozaimasu", "thanks" },
        { "domo arigato", "thanks" }, { "konnichiwa", "greet" }, { "konbanwa", "greet" }, { "ohayo", "morning" }, { "ohayou", "morning" },
        { "oyasumi", "night" }, { "sayonara", "bye" }, { "mata ne", "bye" }, { "ja ne", "bye" }, { "baka", "insult" },
        { "baka yaro", "insult" }, { "bakayarou", "insult" }, { "bakayaro", "insult" }, { "aho", "insult", weak = true },
        { "kuso", "curse" }, { "chikusho", "curse" }, { "nani", "what" }, { "sugoi", "wow" }, { "kawaii", "wow" }, { "yatta", "cheer" },
        { "ganbatte", "cheer" }, { "ikuzo", "go" }, { "itadakimasu", "toast" }, { "kanpai", "toast" }, { "hai", "yes", weak = true },
        { "iie", "no" }, { "onegai", "please" }, { "onegaishimasu", "please" }, { "daijoubu", "good" }, { "daijobu", "good" },
        { "yoroshiku", "greet" }, { "otsukare", "thanks" }, { "moshi moshi", "greet" }, { "senpai", "friend" }, { "banzai", "battlecry" } } },
    { name = "Spanish", phrases = {
        { "hola", "greet" }, { "buenos dias", "morning" }, { "buenas noches", "night" }, { "buenas tardes", "greet" }, { "adios", "bye" },
        { "hasta luego", "bye" }, { "hasta la vista", "bye" }, { "gracias", "thanks" }, { "muchas gracias", "thanks" }, { "de nada", "good" },
        { "por favor", "please" }, { "lo siento", "sorry" }, { "perdon", "sorry" }, { "amigo", "friend" }, { "amigos", "friend" },
        { "vamos", "go" }, { "vamonos", "go" }, { "ayuda", "help" }, { "salud", "toast" }, { "ole", "cheer" }, { "si", "yes", weak = true },
        { "claro", "yes" }, { "muy bien", "good" }, { "que pasa", "what" }, { "mierda", "curse" }, { "joder", "curse" }, { "puta", "curse" },
        { "cabron", "curse" }, { "pendejo", "curse" }, { "dios mio", "wow" }, { "te quiero", "love" } } },
    { name = "French", phrases = {
        { "bonjour", "greet" }, { "bonsoir", "greet" }, { "salut", "greet" }, { "coucou", "greet" }, { "au revoir", "bye" }, { "a bientot", "bye" },
        { "bonne nuit", "night" }, { "merci", "thanks" }, { "merci beaucoup", "thanks" }, { "de rien", "good" }, { "s'il vous plait", "please" },
        { "sil vous plait", "please" }, { "desole", "sorry" }, { "pardon", "sorry", weak = true }, { "mon ami", "friend" }, { "mes amis", "friend" },
        { "allez", "go" }, { "allons-y", "go" }, { "on y va", "go" }, { "sante", "toast" }, { "oui", "yes" }, { "non", "no", weak = true },
        { "tres bien", "good" }, { "c'est la vie", "wow" }, { "cest la vie", "wow" }, { "sacre bleu", "wow" }, { "mon dieu", "wow" },
        { "oh la la", "wow" }, { "voila", "wow" }, { "merde", "curse" }, { "putain", "curse" }, { "je t'aime", "love" }, { "au secours", "help" } } },
    { name = "German", phrases = {
        { "guten tag", "greet" }, { "guten morgen", "morning" }, { "guten abend", "greet" }, { "gute nacht", "night" }, { "hallo", "greet", weak = true },
        { "moin", "greet" }, { "servus", "greet" }, { "tschuss", "bye" }, { "tschuess", "bye" }, { "auf wiedersehen", "bye" }, { "danke", "thanks" },
        { "danke schon", "thanks" }, { "danke schoen", "thanks" }, { "vielen dank", "thanks" }, { "bitte", "please" }, { "bitte schon", "good" },
        { "entschuldigung", "sorry" }, { "tut mir leid", "sorry" }, { "jawohl", "yes" }, { "ja", "yes", weak = true }, { "nein", "no" },
        { "genau", "yes" }, { "achtung", "wait" }, { "los", "go", weak = true }, { "prost", "toast" }, { "wunderbar", "wow" }, { "gut", "good", weak = true },
        { "sehr gut", "good" }, { "scheisse", "curse" }, { "scheise", "curse" }, { "verdammt", "curse" }, { "hilfe", "help" }, { "mein freund", "friend" },
        { "ich liebe dich", "love" }, { "gesundheit", "blessing" } } },
    { name = "Italian", phrases = {
        { "ciao", "greet" }, { "buongiorno", "morning" }, { "buonasera", "greet" }, { "buonanotte", "night" }, { "arrivederci", "bye" },
        { "grazie", "thanks" }, { "grazie mille", "thanks" }, { "prego", "good" }, { "per favore", "please" }, { "scusa", "sorry" },
        { "mi dispiace", "sorry" }, { "andiamo", "go" }, { "amico", "friend" }, { "salute", "toast", weak = true }, { "bene", "good" },
        { "molto bene", "good" }, { "mamma mia", "wow" }, { "bravissimo", "cheer" }, { "bravo", "cheer", weak = true }, { "cazzo", "curse" },
        { "aiuto", "help" }, { "ti amo", "love" } } },
    { name = "Portuguese", phrases = {
        { "ola", "greet", weak = true }, { "bom dia", "morning" }, { "boa noite", "night" }, { "boa tarde", "greet" }, { "tchau", "bye" },
        { "obrigado", "thanks" }, { "obrigada", "thanks" }, { "de nada", "good" }, { "desculpa", "sorry" }, { "por favor", "please" },
        { "vamos la", "go" }, { "saude", "toast" }, { "tudo bem", "good" }, { "valeu", "thanks" }, { "merda", "curse" }, { "caralho", "curse" },
        { "socorro", "help" } } },
    { name = "Russian", phrases = {
        { "privet", "greet" }, { "zdravstvuyte", "greet" }, { "poka", "bye" }, { "do svidaniya", "bye" }, { "dasvidaniya", "bye" },
        { "spasibo", "thanks" }, { "pozhaluysta", "please" }, { "izvini", "sorry" }, { "prosti", "sorry" }, { "davai", "go" }, { "davay", "go" },
        { "poehali", "go" }, { "na zdorovie", "toast" }, { "da", "yes", weak = true }, { "nyet", "no" }, { "net", "no", weak = true },
        { "horosho", "good" }, { "khorosho", "good" }, { "tovarisch", "friend" }, { "tovarish", "friend" }, { "blyat", "curse" }, { "blyad", "curse" },
        { "suka", "curse" }, { "cyka", "curse" }, { "cyka blyat", "curse" }, { "pizdec", "curse" }, { "ura", "cheer", weak = true },
        { "pomogite", "help" } } },
    { name = "Polish", phrases = {
        { "czesc", "greet" }, { "dzien dobry", "greet" }, { "dobranoc", "night" }, { "do widzenia", "bye" }, { "dzieki", "thanks" },
        { "dziekuje", "thanks" }, { "prosze", "please" }, { "przepraszam", "sorry" }, { "na zdrowie", "toast" }, { "tak", "yes", weak = true },
        { "dobrze", "good" }, { "kurwa", "curse" }, { "kurde", "curse" }, { "pomocy", "help" }, { "siema", "greet" }, { "nara", "bye" } } },
    { name = "Dutch", phrases = {
        { "goedemorgen", "morning" }, { "goedenavond", "greet" }, { "goedenacht", "night" }, { "welterusten", "night" }, { "tot ziens", "bye" },
        { "doei", "bye" }, { "dank je", "thanks" }, { "dankjewel", "thanks" }, { "bedankt", "thanks" }, { "alsjeblieft", "please" },
        { "proost", "toast" }, { "lekker", "good" }, { "gezellig", "good" }, { "godverdomme", "curse" }, { "kut", "curse" }, { "hoi", "greet" } } },
    { name = "Swedish", phrases = {
        { "hej", "greet" }, { "hejsan", "greet" }, { "god morgon", "morning" }, { "god natt", "night" }, { "hej da", "bye" }, { "tack", "thanks" },
        { "tack sa mycket", "thanks" }, { "forlat", "sorry" }, { "skal", "toast" }, { "jattebra", "good" }, { "fan", "curse", weak = true },
        { "helvete", "curse" } } },
    { name = "Finnish", phrases = {
        { "moi", "greet" }, { "terve", "greet" }, { "hei hei", "bye" }, { "kiitos", "thanks" }, { "anteeksi", "sorry" }, { "kippis", "toast" },
        { "hyva", "good" }, { "perkele", "curse" }, { "vittu", "curse" }, { "saatana", "curse" } } },
    { name = "Hebrew", phrases = {
        { "shalom", "greet" }, { "boker tov", "morning" }, { "erev tov", "greet" }, { "laila tov", "night" }, { "layla tov", "night" },
        { "lehitraot", "bye" }, { "toda", "thanks" }, { "toda raba", "thanks" }, { "bevakasha", "please" }, { "slicha", "sorry" },
        { "sababa", "good" }, { "yalla", "go" }, { "achi", "friend" }, { "chaver", "friend" }, { "lechaim", "toast" }, { "l'chaim", "toast" },
        { "mazal tov", "cheer" }, { "kol hakavod", "cheer" }, { "ma kore", "what" }, { "ma nishma", "greet" }, { "beseder", "good" },
        { "ken", "yes", weak = true }, { "lo", "no", weak = true }, { "walla", "wow" }, { "oy vey", "wow" }, { "hatzilu", "help" } } },
    { name = "Arabic", phrases = {
        { "salam", "greet" }, { "salam alaikum", "greet" }, { "marhaba", "greet" }, { "ahlan", "greet" }, { "shukran", "thanks" },
        { "habibi", "friend" }, { "inshallah", "blessing" }, { "mashallah", "cheer" }, { "yallah", "go" }, { "ma'a salama", "bye" },
        { "afwan", "good" }, { "aasif", "sorry" }, { "khalas", "wait" } } },
    { name = "Turkish", phrases = {
        { "merhaba", "greet" }, { "selam", "greet" }, { "gunaydin", "morning" }, { "iyi geceler", "night" }, { "gule gule", "bye" },
        { "tesekkurler", "thanks" }, { "tesekkur ederim", "thanks" }, { "sagol", "thanks" }, { "lutfen", "please" }, { "pardon", "sorry", weak = true },
        { "hadi", "go" }, { "serefe", "toast" }, { "evet", "yes" }, { "hayir", "no" }, { "kanka", "friend" }, { "tamam", "good" } } },
    { name = "Korean", phrases = {
        { "annyeong", "greet" }, { "annyeonghaseyo", "greet" }, { "kamsahamnida", "thanks" }, { "gamsahamnida", "thanks" }, { "gomawo", "thanks" },
        { "mianhae", "sorry" }, { "joesonghamnida", "sorry" }, { "saranghae", "love" }, { "hwaiting", "cheer" }, { "daebak", "wow" },
        { "aigoo", "wow" }, { "geonbae", "toast" } } },
    { name = "Chinese", phrases = {
        { "ni hao", "greet" }, { "nihao", "greet" }, { "xie xie", "thanks" }, { "xiexie", "thanks" }, { "zai jian", "bye" }, { "zaijian", "bye" },
        { "dui bu qi", "sorry" }, { "duibuqi", "sorry" }, { "jia you", "cheer" }, { "jiayou", "cheer" }, { "gan bei", "toast" }, { "ganbei", "toast" } } },
    { name = "Latin", phrases = {
        { "carpe diem", "cheer" }, { "veni vidi vici", "battlecry" }, { "ave", "greet", weak = true }, { "vale", "bye", weak = true },
        { "gratias", "thanks" }, { "mea culpa", "sorry" }, { "memento mori", "wow" }, { "alea iacta est", "battlecry" }, { "et tu brute", "wow" },
        { "salve", "greet" }, { "in vino veritas", "toast" } } },
    { name = "Hawaiian", phrases = { { "aloha", "greet" }, { "mahalo", "thanks" } } },
    -- the world's own tongues
    { name = "Orcish", world = true, phrases = {
        { "lok'tar ogar", "battlecry" }, { "loktar ogar", "battlecry" }, { "lok'tar", "battlecry" }, { "loktar", "battlecry" },
        { "zug zug", "yes" }, { "zugzug", "yes" }, { "dabu", "yes" }, { "swobu", "yes" }, { "throm-ka", "greet" }, { "thromka", "greet" },
        { "mok'ra", "greet" }, { "aka'magosh", "blessing" }, { "akamagosh", "blessing" }, { "gol'kosh", "wow" }, { "lo'gosh", "wow" } } },
    { name = "Darnassian", world = true, phrases = {
        { "ishnu-alah", "greet" }, { "ishnu alah", "greet" }, { "ishnu-dal-dieb", "greet" }, { "ishnu dal dieb", "greet" },
        { "elune-adore", "blessing" }, { "elune adore", "blessing" }, { "andu-falah-dor", "battlecry" }, { "andu falah dor", "battlecry" },
        { "ande'thoras-ethil", "bye" }, { "andethoras ethil", "bye" }, { "tor ilisar'thera'nal", "battlecry" }, { "fandu-dath-belore", "what" } } },
    { name = "Thalassian", world = true, phrases = {
        { "anu belore dela'na", "blessing" }, { "anu belore delana", "blessing" }, { "bal'a dash, malanore", "greet" }, { "bala dash malanore", "greet" },
        { "bal'a dash", "greet" }, { "shorel'aran", "bye" }, { "shorelaran", "bye" }, { "sinu a'manore", "greet" }, { "sinu amanore", "greet" },
        { "al diel shala", "bye" }, { "selama ashal'anore", "battlecry" }, { "selama ashalanore", "battlecry" }, { "anar'alah belore", "wow" },
        { "anaralah belore", "wow" }, { "anar'alah", "wow" }, { "belore", "wow" } } },
    { name = "Zandali", world = true, phrases = { { "taz'dingo", "cheer" }, { "tazdingo", "cheer" } } },
    { name = "Dwarven", world = true, phrases = { { "khaz modan", "battlecry" }, { "for khaz modan", "battlecry" } } },
}

-- =========================================================
-- People (0.8.3): what the player wrote about someone (relationship,
-- tone, epithet, tags, their note) read into a few plain families. The
-- writer never prints these words; it only lets them choose how a moment
-- is told. Every table here is meant to grow: a new word, a new family or
-- a new moment is one more row, nothing else changes.
-- =========================================================
L.people = {}

-- the relationship: how the book's owner sees them (first match wins, so
-- the longer phrases come first). word = how it reads in a sentence.
L.people.lens = {
    { lens = "childhood", cues = { "childhood", "grew up", "חבר ילדות", "חברת ילדות", "ילדות", "since we were kids", "since we were children", "since kids", "chilhood", "chilodhood", "childood" }, word = "childhood friend" },
    { lens = "best", cues = { "best friend", "bestie", "חבר הכי טוב", "חברה הכי טובה", "החבר הכי טוב", "החברה הכי טובה", "bff", "closest friend" }, word = "best friend" },
    { lens = "partner", cues = { "wife", "husband", "partner", "אישה", "אשתי", "בעל", "בעלי", "בן זוג", "בת זוג", "אהובה", "אהוב", "lover", "girlfriend", "boyfriend", "betrothed", "fiance", "fiancee", "spouse", "beloved", "sweetheart", "my love" } },
    { lens = "family", cues = { "brother", "sister", "twin", "אח", "אחות", "אחי", "אחותי", "בן דוד", "בת דודה", "אמא", "אבא", "בן", "בת", "משפחה", "cousin", "mother", "father", "mom", "mum", "dad", "son", "daughter", "aunt", "uncle", "niece", "nephew", "grandmother", "grandfather", "sibling", "family" } },
    { lens = "mentor", cues = { "mentor", "teacher", "master", "trainer", "מורה", "מנטור" } },
    { lens = "student", cues = { "student", "apprentice", "pupil", "protege" } },
    { lens = "rival", cues = { "rival", "nemesis", "frenemy", "יריב", "יריבה" } },
    { lens = "guild", cues = { "guildmate", "guildie", "גילדה", "guild mate", "guild" } },
    { lens = "comrade", cues = { "comrade", "brother in arms", "sister in arms", "sworn", "ally", "squadmate", "shieldmate" } },
    { lens = "friend", cues = { "friend", "buddy", "pal", "חבר", "חברה", "ידיד", "ידידה", "mate", "companion", "friendo" } },
}

-- traits: the words a player uses about someone, read into families
L.people.traits = {
    -- 1.0 (the author, 4 Dec): players describe friends in their own words,
    -- so each family takes many wordings, short phrases and other
    -- languages (Hebrew here; a word matches whole, a phrase as written)
    wild = { "verrückt", "verruckt", "loco", "loca", "fou", "folle", "псих", "безумный", "сумасшедший", "crazy", "kinda crazy", "reckless", "wild", "chaotic", "impulsive", "mad", "nuts", "unhinged", "hothead", "hot-headed", "daredevil",
        "troublemaker", "trouble", "menace", "maniac", "berserk", "rash", "loose cannon", "insane", "bonkers", "feral", "unpredictable", "hyper",
        "crazy one", "madman", "madwoman", "lunatic", "chaos", "goblin energy", "pyro", "pyromaniac", "never thinks", "acts first",
        "משוגע", "משוגעת", "מטורף", "מטורפת", "פרוע", "פרועה", "היפראקטיבי", "היפראקטיבית" },
    joker = { "lustig", "witzig", "gracioso", "chistoso", "drôle", "drole", "смешной", "шутник", "funny", "joker", "jokes", "joking", "prank", "pranks", "prankster", "teasing", "tease", "teases", "clown", "silly", "goofy",
        "playful", "witty", "sarcastic", "cheeky", "banter", "trickster", "comedian", "hilarious", "humor", "humour", "jester", "puns",
        "makes me laugh", "makes everyone laugh", "class clown", "trolling", "dork", "mischievous", "mischief",
        "מצחיק", "מצחיקה", "ליצן", "ליצנית", "קורע", "קורעת", "שובב", "שובבה", "ציני", "צינית" },
    caring = { "fürsorglich", "lieb", "cariñoso", "cariñosa", "gentil", "заботливый", "заботливая", "добрый", "добрая", "patches", "patches her up", "patches him up", "heals", "kind", "caring", "protective", "warm", "gentle", "sweet", "looks after",
        "takes care", "mother hen", "loyal", "always there", "big heart", "kindhearted", "kind hearted", "softie", "generous", "helpful",
        "nurturing", "selfless", "thoughtful", "considerate", "supportive", "devoted", "good heart", "watches over",
        "דואג", "דואגת", "אכפתי", "אכפתית", "חם", "חמה", "טוב לב", "טובת לב", "נדיב", "נדיבה", "מתוק", "מתוקה", "נאמן", "נאמנה" },
    grumpy = { "mürrisch", "gruñón", "gruñona", "grincheux", "ворчун", "ворчливый", "grumpy", "gruff", "grumbles", "cranky", "moody", "stern", "blunt", "grouchy", "salty", "complains", "bitter", "sour",
        "pessimist", "pessimistic", "cynic", "cynical", "short tempered", "short-tempered", "angry", "irritable", "tsundere", "old man",
        "grump", "harsh", "serious", "never smiles",
        "עצבני", "עצבנית", "קוטר", "קוטרת", "חמוץ", "חמוצה", "פסימי", "פסימית", "רציני", "רצינית" },
    clever = { "klug", "schlau", "listo", "lista", "inteligente", "intelligent", "умный", "умная", "smart", "clever", "wise", "know-it-all", "bookish", "scholar", "nerd", "studious", "brainy", "tactician", "planner",
        "strategist", "genius", "intelligent", "lore nerd", "loremaster", "knows everything", "knows the lore", "bookworm",
        "researcher", "sage", "thinker", "analytical", "theorycrafter", "min-maxer", "minmaxer",
        "חכם", "חכמה", "גאון", "גאונה", "חנון", "חנונית", "נבון", "נבונה", "חריף", "חריפה" },
    shy = { "schüchtern", "ruhig", "tímido", "tímida", "timide", "застенчивый", "тихий", "тихая", "shy", "quiet", "timid", "reserved", "calm", "silent", "soft-spoken", "introvert", "awkward", "mysterious", "loner", "lone wolf",
        "few words", "keeps to herself", "keeps to himself", "observer", "stoic", "nervous", "anxious", "gentle soul",
        "ביישן", "ביישנית", "שקט", "שקטה", "מופנם", "מופנמת", "מסתורי", "מסתורית", "רגוע", "רגועה" },
    brave = { "mutig", "valiente", "courageux", "храбрый", "смелый", "смелая", "brave", "bold", "fearless", "tough", "stubborn", "fierce", "heroic", "warrior heart", "never backs down", "courageous",
        "valiant", "gutsy", "unbreakable", "determined", "relentless", "never gives up", "tough as nails",
        "אמיץ", "אמיצה", "גיבור", "גיבורה", "עקשן", "עקשנית", "חזק", "חזקה", "נחוש", "נחושה" },
    scatter = { "forgetful", "clumsy", "scatterbrained", "absent-minded", "absentminded", "dizzy", "ditzy", "chaotic good", "always late",
        "distracted", "dreamy", "airhead", "head in the clouds", "oblivious", "careless", "messy", "disorganized",
        "always afk", "forgets everything", "butterfingers",
        "מפוזר", "מפוזרת", "שכחן", "שכחנית", "מבולבל", "מבולבלת", "חולמני", "חולמנית", "ראש בעננים" },
    lost = { "always lost", "gets lost", "never knows the way", "no sense of direction", "wanders off", "wanders", "takes the wrong way",
        "הולך לאיבוד", "הולכת לאיבוד", "מתברבר", "מתברברת" },
    greedy = { "greedy", "loot goblin", "merchant", "hoarder", "collector", "trader", "haggler", "cheap",
        "stingy", "miser", "ninja looter", "loves loot", "treasure hunter",
        "חמדן", "חמדנית", "קמצן", "קמצנית", "סוחר", "סוחרת", "אוהב כסף", "אוהבת כסף" },
    cheerful = { "fröhlich", "alegre", "joyeux", "весёлый", "веселый", "веселая", "cheerful", "happy", "bubbly", "sunny", "optimist", "optimistic", "upbeat", "energetic", "excited", "positive", "joyful",
        "smiley", "sunshine", "ray of sunshine", "enthusiastic", "lively", "friendly", "chatty", "talkative",
        "שמח", "שמחה", "אופטימי", "אופטימית", "עליז", "עליזה", "חייכן", "חייכנית", "פטפטן", "פטפטנית", "חברותי", "חברותית" },
    -- 1.0: the one who takes the lead ("yozma": initiative)
    leader = { "yozma", "yozmah", "yozem", "yozemet", "anführer", "anfuhrer", "líder", "lider", "chef", "лидер", "главный", "leader", "leads", "takes the lead", "takes initiative", "initiative", "takes charge", "in charge", "first to charge",
        "charges ahead", "charges in", "always pulls", "bossy", "commander", "captain", "organizer", "organiser", "plans everything",
        "shot caller", "calls the shots", "go-getter", "driven", "ambitious", "decisive", "proactive", "self-starter", "raid leader",
        "party leader", "guild master", "guildmaster", "natural leader", "leads the way",
        "יוזמה", "יוזם", "יוזמת", "יוצמה", "יוצמח", "מנהיג", "מנהיגה", "מוביל", "מובילה", "אחראי", "אחראית", "בוס", "דומיננטי", "דומיננטית" },
    -- 1.0: the charmer
    charmer = { "flirt", "flirty", "flirts", "charming", "charmer", "romantic", "casanova", "smooth talker", "seductive",
        "heartbreaker", "ladies man", "bard", "poet", "dramatic", "drama queen", "drama king", "diva", "vain", "fashionista",
        "מקסים", "מקסימה", "רומנטי", "רומנטית", "פלרטטן", "פלרטטנית", "דרמטי", "דרמטית" },
    -- 1.0: the believer
    devout = { "devout", "pious", "religious", "faithful", "believer", "priestly", "holy", "zealot", "spiritual", "prays", "praying",
        "blessed", "nature lover", "druidic", "shamanistic", "ancestors",
        "דתי", "דתייה", "מאמין", "מאמינה", "רוחני", "רוחנית", "קדוש", "קדושה" },
    -- 1.0: the one who takes it easy
    lazy = { "lazy", "sleepy", "slacker", "laid back", "laid-back", "relaxed", "easygoing", "easy going", "napping",
        "couch potato", "takes it easy", "slow poke", "slowpoke",
        "עצלן", "עצלנית", "ישנוני", "ישנונית", "זורם", "זורמת" },
}

-- which families a moment fits, best first. A moment is what the line did
-- (NarratorMoments' acts) or what happened to the person.
L.people.fits = {
    -- 1.0: leading the way, a plan, giving directions
    plan = { "leader", "clever" },
    way = { "leader" },
    request = { "leader", "charmer" },
    forgot = { "scatter", "wild", "lost", "lazy" },
    ownup = { "wild", "scatter", "shy", "caring" },
    joke = { "joker", "wild", "cheerful", "charmer" },
    comeback = { "joker", "grumpy", "wild" },
    askway = { "lost", "scatter" },
    mana = { "scatter", "grumpy", "lazy" },
    giveup = { "grumpy", "shy" },
    thanks = { "caring", "shy", "cheerful", "devout" },
    raised = { "caring" },
    firstfall = { "brave", "leader", "wild" },
    tell = { "leader", "clever", "brave", "grumpy", "devout" },
    praise = { "caring", "cheerful" },
    curse = { "grumpy", "wild" },
}

-- the moments a run can leave behind in someone's history, for "it was not
-- the first time" (what earlier runs together show about them)
L.people.habits = { "askway", "mana", "forgot", "firstfall", "joke" }

-- races and peoples that keep their capitals inside a sentence
L.people.properRace = { skyborne = true, windshaper = true, high = true, order = true, forsaken = true, draenei = true, worgen = true,
    pandaren = true, vulpera = true, nightborne = true, dracthyr = true, earthen = true }

-- =========================================================
-- 1.0: what makes a quest giver's words worth a quote (NarratorStakes.lua).
-- A sentence is weighed by its words: news, fear, loss, a threat, harm.
-- Filler (an offer of the next task, a greeting, a thank-you alone) and
-- a "you" that speaks to the player as a quest does ("are you prepared")
-- weigh nothing. Longer word families first: a cue matches at a word's
-- start ("sick" finds "sickness").
-- =========================================================
L.stakes = {
    { w = 3, cues = { "plague", "sickness", "sick", "disease", "poison", "taint", "corrupt", "curse", "undead", "scourge", "demon",
        "demonic", "fel", "death", "dead", "dying", "die", "slain", "murder", "slaughter", "massacre", "blood", "betray", "traitor",
        "doom", "ruin", "overrun", "invade", "invasion", "war", "siege", "attack", "raid", "kidnap", "missing", "vanish", "lost",
        "mad", "madness", "rabid", "feared", "fear", "afraid", "terrible", "horrible", "dreadful", "grim", "worst", "evil", "dark",
        "shadow", "threat", "danger", "beware", "warn", "inevitable", "atrocit", "saddens", "sorrow", "grief", "mourn", "tragic" } },
    { w = 2, cues = { "mystery", "secret", "strange", "ancient", "ruins", "ritual", "wreck", "sank", "drown", "beached", "washing ashore",
        "spreads", "spread", "growing", "worse", "hostile", "wild", "savage", "hunger", "starv", "trapped", "escaped", "stolen", "thief",
        "does not work", "did not work", "failed", "too late", "before it is", "news" } },
}
-- a sentence with one of these is filler, whatever else it says
L.stakesFiller = { "are you prepared", "are you ready", "next task", "another task", "a task i would ask", "would you help", "can you help",
    "will you help", "thank you", "thanks", "well done", "good work", "excellent", "wonderful", "splendid", "hello", "greetings",
    "well met", "ah,", "hope the", "did not give you much trouble", "let me know", "come back", "return to me", "speak with",
    "talk to", "bring me", "bring them", "bring it", "collect", "gather", "destroy %d", "kill %d", "slay %d" }

-- 1.0: a quest goal that ends on one of these is a deed done to a thing
-- ("Rabid Thistle Bear captured"), not a thing to find
L.doneWord = Set("captured caught freed rescued tamed cleansed purified destroyed burned burnt sealed opened closed lit extinguished activated planted placed found discovered explored scouted investigated examined inspected released subdued trapped tagged marked healed cured blessed calmed")

-- 1.0 (the author, 4 Dec): old jokes and memes friends throw at each other
-- (patterns on the line in lower case, letters and spaces only). A line
-- with one is told as banter, never quoted (some are crude) and never read
-- as a real plea; the answers that play along are part of the joke.
-- ("step" before a class or a party member's name is one too: "step druid")
L.banter = { " step ?bro ", " step ?sis ", "i'?m stuck step", "what are you doing step",
    "that'?s what she said", " ur mom ", " yo mama ", " leeroy ", " leroy jenkins", "at least i have chicken",
    "you shall not pass", "do a barrel roll", "the cake is a lie", "arrow to the knee", "it'?s a trap", "general kenobi",
    "i have the high ground", "you have no power here", "over 9000", " skill issue ", "touch grass", " git gud ",
    "nobody expects", "never gonna give you up", "i am once again asking" }

-- =========================================================
-- 1.2 (the author, 12 Dec): the first of two tiers of chat. Routine talk
-- in a few plain situations is told by the narrator from a fixed line
-- that holds none of the typed words (Stories/NarratorTier1.lua, the
-- words in Banks/Bank_Told.lua); the line as typed stays in the talk
-- card of the two pages and in the Full Log. Everything else is Tier 2:
-- quoted as typed, or left out, never retold by a new rule. This table
-- is English only: a line in another tongue is never Tier 1.
--   key    the situation, and the bank group that tells it
--   max    the most words the whole line may have
--   lines  whole lines that mean it (lower case, letters, digits and
--          apostrophes only, one space between words)
--   nouns + frames  more whole lines: every frame with %s the noun
--   pats   Lua patterns on the same normalized line, anchored
--   qlines whole lines that mean it only when typed as a question
--   roles  the classes that may say it (lower case); a speaker whose
--          class is not known is Tier 2
--   calm   told only outside a fight
-- A line is Tier 1 only when the WHOLE line is one situation and nothing
-- else; when unsure it is Tier 2. No situation is ever added for its
-- language (this is no filter: nothing a player typed is hidden).
-- =========================================================
L.tier1Strip = Set("pls plz please guys everyone everybody folks all")      -- a line loses these at its end
L.tier1Lead = Set("ok okay oh uh um hey")                                   -- ... and these at its start
local ASK = { "%s", "need %s", "need a %s", "can i get %s", "can i get a %s", "can i have %s", "can i have a %s", "any %s",
    "anyone have %s", "anyone got %s" }
local RAISE = { "%s", "%s me", "need %s", "need a %s", "can i get a %s", "can i get %s", "can i have a %s", "can someone %s me",
    "can anyone %s me", "can you %s me", "who can %s me" }
L.tier1 = {
    { key = "mana", max = 6, calm = false, asksNot = true,
      roles = { priest = true, mage = true, warlock = true, paladin = true, druid = true, shaman = true, hunter = true },
      lines = { "oom", "out of mana", "low mana", "no mana", "need mana", "mana", "mana break", "need a mana break", "drinking",
        "need to drink", "let me drink", "lemme drink", "gotta drink", "oom drinking", "low on mana", "oom need to drink" } },
    { key = "water", max = 6, nouns = { "water", "food", "a drink of water" }, frames = ASK, givers = { mage = true },
      lines = { "out of water", "out of food", "need some water", "need some food" } },
    { key = "blessing", max = 6, nouns = { "int", "intellect", "arcane intellect", "fort", "fortitude", "motw", "gotw", "mark of the wild",
        "kings", "blessing of kings", "buff", "buffs", "rebuff", "rebuffs" }, frames = ASK,
      giversOf = { int = "mage", intellect = "mage", ["arcane intellect"] = "mage", fort = "priest", fortitude = "priest", motw = "druid",
        gotw = "druid", ["mark of the wild"] = "druid", kings = "paladin", ["blessing of kings"] = "paladin",
        buff = "mage priest druid paladin", buffs = "mage priest druid paladin", rebuff = "mage priest druid paladin", rebuffs = "mage priest druid paladin" },
      lines = { "buff me", "rebuff me", "need buffs" } },
    { key = "poisons", max = 5, roles = { rogue = true },
      lines = { "forgot poisons", "forgot poison", "i forgot poisons", "i forgot my poisons", "forgot my poisons", "no poisons", "out of poisons",
        "need poisons", "poisons", "forgot to poison", "forgot my poison" } },
    { key = "arrows", max = 6, roles = { hunter = true },
      lines = { "out of arrows", "no arrows", "out of ammo", "no ammo", "need arrows", "need ammo", "out of bullets", "no bullets",
        "arrows", "ammo", "low on ammo", "low on arrows", "running low on arrows", "running low on ammo" } },
    { key = "shards", max = 6, roles = { warlock = true },
      lines = { "no shards", "no shard", "out of shards", "out of shard", "no soul shards", "out of soul shards", "need shards", "need a shard",
        "need soul shards", "low on shards", "shards", "low on soul shards" } },
    { key = "repair", max = 7, calm = true,
      lines = { "need repair", "need repairs", "need to repair", "repair", "repairs", "gear broken", "my gear is broken", "gear is broken",
        "broken gear", "gear broke", "gear is red", "armor broken", "my armor is broken", "low durability", "durability low",
        "need a repair", "i need to repair" } },
    { key = "pause", max = 6, calm = true,
      lines = { "brb", "afk", "sec", "one sec", "a sec", "1 sec", "1sec", "one moment", "a moment", "give me a sec", "gimme a sec",
        "gimme a moment", "give me a moment", "be right back", "bio", "bio brb", "brb bio", "afk bio", "just a sec", "just a moment",
        "hold a sec", "back in a sec", "brb one sec", "brb sec", "afk sec", "one minute", "a minute", "one min", "a min" },
      pats = { "^brb %d+ ?min%a*$", "^afk %d+ ?min%a*$", "^brb a min%a*$", "^afk a min%a*$" } },
    { key = "back", max = 4, calm = true, after = "pause",
      lines = { "back", "bk", "im back", "i'm back", "i am back", "back now", "and back", "back again", "im back now" } },
    { key = "pet", max = 6, roles = { hunter = true, warlock = true }, notAfterFall = true,
      lines = { "sorry my pet", "sorry pet pulled", "sorry my pet pulled", "pet pulled sorry",
        "my bad pet", "pet pulled my bad", "pet sorry", "my pet pulled sorry", "sry my pet", "sry pet pulled", "mb pet",
        "mb my pet", "pet pulled mb" } },
    { key = "way", max = 6,
      lines = { "which way", "what way", "where to", "where now", "where next", "where do we go", "where are we going", "where do we go now",
        "where to now", "im lost", "i'm lost", "i am lost", "im lost again", "where is the exit", "where's the exit",
        "wheres the exit", "how do we get out", "where is the way", "where's the way" } },
    { key = "ready", max = 5, calm = true,
      lines = { "everyone ready", "are we ready", "are you ready", "are we all ready", "is everyone ready", "everybody ready",
        "ready everyone" },
      qlines = { "all ready", "ready", "rdy", "r", "you ready", "ready to go", "all set", "everyone set" } },
    { key = "raise", max = 6, nouns = { "res", "rez", "ress", "resurrect", "revive" }, frames = RAISE, noGrant = true, mustBeDown = true,
      bareGivers = { priest = true, paladin = true, shaman = true, druid = true },
      lines = { "raise me", "get me up" } },
    { key = "summon", max = 6, nouns = { "summon", "sum", "summons", "summ" }, frames = RAISE, bareGivers = { warlock = true }, lines = {} },
    { key = "sorry", max = 3, notAfterFall = true,
      lines = { "sorry", "sry", "my bad", "mb", "soz", "sorry my bad", "my fault", "sorry my fault", "sry my bad" } },
    { key = "thanks", max = 4, noAnswer = true,
      lines = { "ty", "thx", "thanks", "thank you", "thank u", "tyvm", "thanks a lot", "thanks so much", "ty so much", "tysm", "thankyou",
        "thnx", "thanx", "thx all", "ty all" } },
    { key = "greeting", max = 4, calm = true,
      lines = { "hi", "hello", "hey", "heya", "hiya", "yo", "good evening", "evening", "good morning", "morning", "hi there",
        "hey there", "greetings" } },
}
