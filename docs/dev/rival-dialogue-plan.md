# Plan: Cap and Laser's dialogue, rewritten

Written 2026-11-18 from a brainstorm. I was not convinced by what Cap and Laser say: the two sounded alike, and the running joke of the score ("55 to 54. Me.") was the only thing they had. The brainstorm offered three directions; I chose **B, "two ways to battle", with some of C, "the battle they never finished"**. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at f5ec81c. It builds on `phase15-plan.md` (the rivals), `phase28-plan.md` (lifelong rivals, the finale), `rival-phone-plan.md` (the phone lines) and replaces the writing those plans put on top of my canon. **This is a text change only**: no battle, team, cell, window, prize or scene mechanic moves.

## What was wrong

- The score came up in about fourteen texts, always the same joke with a new number.
- Both were the same cocky voice ("the best there is", "rivals are so easy").
- They spoke about each other and about Silver and Lyra, rarely about the player, who was left as a referee.
- "Smell ya later" is Blue's line, and Laser said it at every exit.
- Lavender's story (Laser's first Pokémon) was seeded only in his last battle, so the ending jumped from a number gag to grief.

## The new writing

What stays, as my canon: both are from Lavender Town, rivals since they were six, both beat Red after the player, the summit's two fights in a row and the teasing heal question, Laser's first Pokémon resting in the tower and his ghosts.

**Two voices, and they match the teams.** My first pick in the brainstorm had Cap as the one who never plans; I turned it round the same day, because Cap's team is the patient one (Thunder Wave everywhere, Blissey with Toxic and Leftovers, since 2026-11-26 a rain-setting Vaporeon with Haze, Scizor with Roost) and Laser's the all-out one (three Dragon Dancers, Gengar with Nasty Plot).
- **Cap** is the cheerful strategist: energetic and defiant as ever, proud of thinking a battle through, happy to slow the foe down and outlast it. He keeps "See ya!". The word "plan" is not his catchphrase: he says tactic, strategy, trick, "I had you figured out", so no single word turns into the new running joke.
- **Laser** finishes fast: dry, few words, no patience, wants it over fast. "Three turns" is said once, in his first battle, not every time. His own goodbye is **"Don't fall behind."**; "Smell ya later" is gone.

**The player is the yardstick.** Each asks or guesses how the other fought the player, and each sees that the player does both things: plans and hits hard. Along the story each one borrows a little from the other (Cap thinks of trying Laser's "just attack" note on Route 26; Laser admires a set-up he did not see coming in Blackthorn; against Red, Cap's strategy falls apart and he just attacks, and Laser has to wait fifty turns), and neither admits it to the other.

**The battle they never finished (from C).** No score at all. Their first battle, at six in Lavender, stopped halfway when Laser's first Pokémon fell ill, and no battle of theirs has been finished since: Cap draws them out, Laser loses patience, and something always cuts them short (at Ecruteak's gate, forty turns in, the player walking in). It is seeded from Laser's first battle, shown at the gate, said again by Cap in Vermilion and by Laser in Lavender. The invitation is no longer "break the tie": they want a witness who has beaten both, so nobody walks off. At the summit, after the two fights, they finish it at last, each by the other's rules. In Lavender the old joke comes back exactly once: both say they won.

**Softer Lavender.** The Pokémon fell ill during the battle (it was not the battle that did it), the battle stopped, and Cap left for Johto a week later without a word. The scene keeps its quiet tone.

## The lines

Written as they go in the code: `\n` a new line, `\f` a new box, `\v` the text scrolls a line; 18 glyphs a line at most, `{PLAYER}` counted as 7 (all checked with a script).

## Cap's battles (`rivals/Cap.lua`)

### 1. Route 31 gate (start of the game)

```
before       "Hey! You there!\fYou're the new\ntrainer from New\vBark, right?\fI'm Cap. I never\nrush a battle.\fI slow you down,\nwear you out,\vthen I strike!\fMy rival Laser\njust hits things.\vNo patience.\fWe both grew up\nin Lavender Town.\fSome red-haired\nkid shoved past me\vback there.\fNo one shoves Cap.\nI'll warm up on\vyou instead!"
win          "Whoa! My tactic\ndidn't work!"
loss         "Ha! Worked like a\ncharm, rookie!"
after        "You've got some\nfire. I like that.\fI'll figure you\nout by next time!\fIf you meet a guy\ncalled Laser…\fPurple jacket.\nAlways in a hurry.\fTell him Cap says\nhi! See ya!"
afterLoss    "Told you! Brains\nbeat a rush!\fTrain up a bit\nmore, rookie.\fIf you meet a guy\ncalled Laser, tell\vhim Cap says hi!\fSee ya!"
```

### 2. Route 36 (after Whitney)

```
before       "Yo, {PLAYER}! Took\nyou long enough!\fThat red-haired\nguy says Pokémon\vare just tools.\fLaser says I'd\nwin more if I\vjust attacked.\fAttack first?\nWhere's the fun\vin that?\fWatch. First I\nslow you down.\vGo!"
win          "Tch! You got\nlucky!"
after        "I had you all\nfigured out! How\vdid you do that?\fBack to the\ndrawing board.\vSee ya!"
```

### 3. Olivine Lighthouse 6F

```
before       "{PLAYER}! So you\ncame up here too.\fAmphy looks awful.\nGood thing mine's\vin top shape.\fI've been reading\nyour battles. I\vknow your tricks.\fLet's see if I\nread you right.\vBring it!"
win          "No way… You're\nthe real deal."
after        "Fine. You win\nthis round.\fGo get Amphy's\nmedicine. I'll\vtrain while you\vrun errands!"
```

### 4. Mahogany Town (after Pryce)

```
before       "There you are!\fI've got the same\nbadges you do.\vStep for step!\fI tried Laser's\nway once. All\vout, no setup.\fLost in four\nturns. Never\vagain!\fMy team's all\nevolved now. No\vmore warm-ups!"
win          "Seriously?!\nAgain?"
after        "Okay. You're good.\nReally good.\fYou think AND you\nhit hard. That's\vcheating!\fI'll see you at\nthe League!"
```

### 5. Route 26 (before the League)

```
before       "Took your sweet\ntime, {PLAYER}!\fThat red-haired\nguy, Lyra, Laser…\vAll up ahead.\fLaser left me a\nnote. Three\vwords.\fIt says: just\nattack, Cap.\f…I might try\nit. Once. Don't\vtell him!\fYou and me. One\nmore time!"
win          "Argh! So close!"
after        "Go on. Win it all.\fIf you don't, I'll\nbe really mad!"
```

### 6. Vermilion City (after the Elite Four)

```
before       "Hey, Champion\n{PLAYER}!\fHa! Has a nice\nring to it.\fFirst time back in\nKanto since I was\va kid.\fLavender's just\nup the road.\fLaser's already\nthere. He went\vhome first.\fWe left a battle\nthere. Half done.\vA long time ago.\fThis is my best\nteam ever. No\vholding back!"
win          "That's it. You're\nthe best, Champ."
after        "Heh. I lost, but\nI'm not done.\fOne day I'll beat\nyou. Count on it!\fNow, Lavender.\nI've put it off\vlong enough.\fSee you around,\n{PLAYER}!"
```

## Laser's battles (`rivals/Laser.lua`)

### 1. Route 33 (out of Union Cave)

```
before       "You. Out of the\ncave at last.\fName's Laser.\nFrom Lavender\vTown, in Kanto.\fI don't do long\nbattles. Three\vturns. Done.\fMet a loud guy\ncalled Cap yet?\fMy rival. He\nslows you down\vand waits.\fWe started a\nbattle when we\vwere six.\fIt never ended.\nLong story.\fYou'll be a\nshort one. Let's\vgo."
win          "What? That fast?"
loss         "Quick. Told you."
after        "Fine. You're\nquick. Good.\fDid Cap fight you\nyet? Let me guess.\fIt took all day.\fDon't fall\nbehind."
afterLoss    "Too easy.\fCome back when\nyou can keep up.\fDon't fall\nbehind."
```

### 2. Route 38 (after Morty, right after the gate scene)

```
before       "{PLAYER}. You saw\nthat, back there.\fEvery battle we\nstart gets cut\vshort. Always.\fHe stalls. I get\nbored. Somebody\vwalks in.\fMorty? Gone\nbefore he blinked.\fYou won't last\nlonger. Begin."
win          "…That took too\nlong."
after        "You don't fight\nlike him. Or like\vme.\fInteresting.\fDon't fall\nbehind."
```

### 3. Cianwood City (after Chuck)

```
before       "Took the long way,\nhuh?\fI saw Cap on the\nway. He asked how\vyou fight.\fI said: like him,\nbut you finish.\fHe laughed. He\nalways laughs.\fI don't have all\nday. You're\vnext."
win          "Tch. Too slow.\nMe, I mean."
after        "You waited for\nyour moment. I\vnever do.\fCap does that.\nAnnoying.\fDon't fall\nbehind."
```

### 4. Blackthorn City (with the Rising Badge)

```
before       "Back from the Den,\n{PLAYER}?\fI got that badge\nages ago. Well,\vyesterday.\fLyra tried to\nstop me on the\vway. Didn't take\vlong.\fMy team's fully\ngrown. Nothing\vslows it down.\fCap would call\nthat a dare.\vTake it."
win          "You slowed it\ndown. How?"
after        "…You set that up\nturns ago. I\vdidn't see it.\fCap's kind of\nmove. Hm.\fSee you at the\nLeague. Don't\vfall behind."
```

### 5. Lavender Town (after the Elite Four)

```
before       "Oh. It's you.\fThis is my town.\nMy first Pokémon\vrests in that\vtower.\fThat's why I\ntrain ghosts. So\vit's never alone.\fIt fell ill in\nthe middle of a\vbattle. With Cap.\fWe stopped. We\nnever picked it\vback up.\fEnough. Take all\nthe turns you\vwant.\fShow me a\nChampion!"
win          "Heh… Worth every\nturn."
after        "You earned it,\n{PLAYER}.\fI'll be up there\nfor a while.\fCap's back in\nKanto. I'll have\vto face him.\fDon't fall\nbehind."
```

## The scenes (`rivals/Scenes.lua`)

Same number of lines and the same speaker order as today in every scene, so `notice` and each actor's exit keep working.

### `azalea`: Azalea Town (after Falkner, before Whitney): the first time they are seen together

```
cap          "Three steps for\nthe Bug Gym. One:\vparalyze Scyther."
laser        "Or burn it. One\nstep."
cap          "And if it dodges?\nSee? You need\vstep two!"
laser        "It didn't dodge.\nI've got the\vbadge."
cap          "Oh! {PLAYER}!\fTell him! You\nthink first,\vright?"
laser        "The kid needs to\nhurry up.\fI'm off to Ilex\nForest. Don't\vfall behind."
cap          "The forest? Wait,\nI know a shortcut!\vSee ya, {PLAYER}!"
```

### `ecruteak`: Ecruteak's west gate (after Morty): the player walks in on one of their battles and it stops

```
cap          "Hey! We weren't\ndone!"
laser        "It's been forty\nturns, Cap."
cap          "You always quit!\nRight when I've\vgot you!"
laser        "And somebody just\nwalked in. Like\valways."
cap          "Oh! {PLAYER}!\fYou saw it! I had\nhim, right?"
laser        "Leave the kid out\nof it.\fWe never finish\none. Not since\vwe were six.\fI'm off to\nOlivine. Don't\vfall behind."
cap          "Olivine? Then I'm\ngoing somewhere\velse! Not because\vof you!\fSee ya, {PLAYER}!"
```

### `saffron`: Saffron City (both last story battles won, before either beats Red)

```
laser        "Both beaten by the\nsame kid. Again."
cap          "The kid outlasted\nme! Me!"
laser        "And finished me\nin a hurry."
cap          "…Huh. Our own\nmoves. Used on\vus."
cap          "Oh! {PLAYER}!\fWe're both off to\nMt. Silver. To\vbeat Red!"
laser        "I'll be quick.\nWatch me."
cap          "I've studied him\nfor weeks! See\vya, {PLAYER}!"
```

### `redVisit`: First house visit of each after he beats Red

```
cap          "Guess what? I beat\nRed!\fMy whole strategy\nfell apart. So I\vjust attacked.\fDon't tell Laser."
laser        "Red's beaten. By\nme.\fI couldn't rush\nhim. I had to\vwait.\fFifty turns.\nDon't tell Cap."
```

### `invitation`: The house, once both have beaten Red: the invitation

```
cap          "{PLAYER}! Nice\nplace!"
laser        "Don't touch\nanything, Cap."
cap          "We've both beaten\nRed now."
laser        "And we still\nhaven't finished\vours."
cap          "The one from\nLavender. When we\vwere six."
laser        "It needs someone\nwatching. So\vnobody walks off."
cap          "Someone who's\nbeaten us both!"
laser        "The Champion."
cap          "Come to the top of\nMt. Silver.\fFirst you fight\nus. One, then the\vother!"
laser        "Then you watch.\nDon't be late."
```

### `summit`: Mt. Silver's summit (the heal question and its answers are unchanged)

```
cap:first    "Right on time,\n{PLAYER}!\fMe first, then\nLaser. No breaks!\fLet's go!"
laser:first  "Took you long\nenough.\fMe first. Cap's\nnext. Try to keep\vup."
cap:win      "Ugh! Even up here!"
laser:win    "Tch. Again."
cap:second   "My turn! Wait…\fWhat, can't you?\nNeed to heal\vfirst?"
cap:yes      "Ha! Go on, then.\nI'll wait."
cap:no       "No? Whoa. Okay,\nthat's cool. Bring\vit!"
laser:second "My turn.\fWhat, can't you?\nNeed to heal\vfirst?"
laser:yes    "Figures. Go on.\nI'm not going\vanywhere."
laser:no     "No? Huh.\fFine. I respect\nthat. A little."
cap          "So… we both lost."
laser        "Same day. Same\nChampion."
cap          "Then it's our\nturn. Ready?"
laser        "Take your forty\nturns. I'll wait."
cap          "Ha! No stalling\ntoday. Promise!"
laser        "Heh. Stay and\nwatch, {PLAYER}.\fThis one we\nfinish."
cap          "Thanks, {PLAYER}.\nReally."
laser        "Come by Lavender\nsome time. We'll\vtell you who won."
```

### `lavender`: Lavender Town, once, after the summit

```
laser        "You came.\fSee that tower?\nThat's where it\vstarted."
cap          "Our first battle.\nWe were six."
laser        "My first Pokémon\nfell ill halfway\vthrough."
cap          "We stopped. A\nweek later I left\vfor Johto."
laser        "And never said a\nword about it."
cap          "Neither did you."
laser        "…No."
cap          "That's why I kept\nturning up, you\vknow. Wherever you\vwent."
laser        "I know. That's\nwhy I let you."
laser        "It's not alone up\nthere. It has the\vghosts. And us."
cap          "You want to know\nwho won up\vthere?\fMe!"
laser        "Me.\fWe start again\ntomorrow.\fDon't fall\nbehind, {PLAYER}."
```

## Phone, house and catch-up lines

```
Calls.cap.summit           "{PLAYER}! It's Cap.\fLaser and I are up\non Mt.Silver.\fWe need our\nwitness. Come on\vup!"
Calls.cap.idle             "Cap here! What,\nmiss me already?\fI'm busy. Working\non a new trick!\fSee ya!"
Calls.laser.summit         "Laser here.\fCap and I are up\non Mt.Silver.\fWe've got a battle\nto finish. Come\vand watch."
Calls.laser.idle           "What? I said don't\ncall to chat.\fI'm training.\nDon't fall\vbehind."
Finale.ASK_AFTER.cap       "We finished it!\nSo we started a\vnew one.\fWarm me up for\nit? Match!"
Finale.ASK_AFTER.laser     "Cap says he's\nwinning the new\vone.\fHe isn't. I need\npractice. Battle?"
HouseVisitors laser.after  "Don't fall\nbehind."
Laser.late                 "You. Slowpoke.\fI waited for you.\nI hate waiting.\fNobody skips me.\nBattle. Now."
```

Unchanged: `Cap.late`, both `number`, `house` and `registered` phone lines, the house visit lines other than Laser's goodbye, the news lines, the summit's heal question and answers.

## The work: one PR

1. Replace the texts above in `rivals/Cap.lua`, `rivals/Laser.lua`, `rivals/Scenes.lua`, `rivals/Calls.lua`, `RivalsFinale.lua` (`ASK_AFTER`) and `HouseVisitors.lua` (Laser's `after`); update the comments that describe the score (the headers of `Scenes.lua` and of each scene, the `Laser.lines` comment).
2. Tests that pin the old text:
   - `tests/polished_cart_rivals_test.lua`: drop the score checks (three or more battles, rising scores, "each claims the same score", "Laser's goodbye stays"). In their place: no text of the two holds a score (`%d+ to %d+`) or "Smell ya"; each names the other from his first battle; Laser's first battle seeds the unfinished battle; "Don't fall behind" closes each of Laser's battles; "plan" and "three turns" come up twice at most in each one's texts; every text passes `Rivals.lineErrors`; every scene keeps its line count and speaker order.
   - drivers `cap.lua`, `laser.lua`, `azalea.lua`, `saffron.lua`, `finale.lua` (and `ecruteak.lua`, `rivalphone.lua` if they pin words): new words to look for.
3. `Guide.lua`'s two entries and `docs/dev/phase28.md` only if a sentence there speaks of the score.
4. Check on the first run that ":" (Cap's "It says: just attack", Laser's "I said: like him") draws in the text box; if not, reword those boxes.

Tests to run: the unit tests, and the drivers `cap`, `laser`, `azalea`, `ecruteak`, `saffron`, `finale`, `rivalphone` on the PC. No full battery.

## Speaker name tabs

Another piece of work in progress shows the speaker's name on a tab in scenes, Cap and Laser included. This plan changes text only and keeps every `who` key, line count and speaker order, so the two do not collide in design. Both touch `rivals/Scenes.lua`: whichever merges second takes the other's version of the lines or of the scene records as is. With name tabs, a box need not say who speaks, and none of the new lines relies on it.

## Out of scope

- An on-screen battle between the two at the summit (the engine has no trainer against trainer; it happens after the scene, told in Lavender).
- New scenes, new battles, teams, music.

## Changes while coding

- The scenes' line count and speaker order are pinned in `polished_cart_rivals_test.lua` as each scene's speaker list, so the speaker name tabs can rely on them.
- The "plan" and "three turns" check covers every text of each rival: battles, catch-up lines, scenes, phone.
- Player-facing text that spoke of the score was reworded too: `docs/extras.md` (lifelong rivals, the invitation, Azalea), the README's rivals line, and a note in `phase28.md`.
