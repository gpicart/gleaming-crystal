# Plan: a second wave of new moves

Written 2026-12-02 from a brainstorm. After the first eight new moves (`docs/dev/learnset-audit-plan.md`, PRs #866 and #867) I asked whether the Fire, Ice and Thunder fangs were worth adding and whether the eight closed the holes in the move list. They did not, so I chose to add a second wave now, before the learnset batches A to E are written, so the batches can place every move in one pass. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 89336ff.

## What was checked before planning

From Polished 3.2.3's `data/moves/moves.asm` and the cart at 89336ff.

- **Polished has none of the three elemental fangs,** and none of Signal Beam, Struggle Bug, Snarl or Mirror Shot.
- **Holes left after the first wave** (power):
  - Ghost physical: Lick and Astonish 30, Shadow Sneak 40, Shadow Claw 70. Nothing stronger.
  - Dragon physical: Dragon Claw 80 and Outrage 120. Nothing early.
  - Dragon special: Dragon Rage, DragonBreath 60, Dragon Pulse 85. Nothing strong.
  - One attack only on a side: Bug special (Bug Buzz 90), Dark special (Dark Pulse 80), Steel special (Flash Cannon 80), Psychic physical (Zen Headbutt 80), Fairy physical (Play Rough 90).
  - Fighting special: Aura Sphere 80 and Focus Blast 120. Nothing early.
- **Fire physical is not a hole.** It has Flame Charge 50 and Fire Punch 75; Fire Fang lands between them. Flame Wheel is not needed.
- **A status chance plus a flinch chance needs no engine change.** No effect in the game does both, but the flinch is the cart's: `battle/HeldItems.lua` (`H.flinch`) already rolls an extra flinch after a hit for Stench and the King's Rock, through the cart's `b:flinch`, and `battle/Moves.lua` calls it after the hit (`heldFlinch`).
- **A drop of the user's own stat after a hit is the cart's too.** `battle/Moves.lua` does it for Close Combat (`changeStage` on the attacker).
- **Two-turn moves:** the game has `EFFECT_FLY` (Fly and Dig), which the battle AI and the set pickers already read (`Ai.lua`, `Sets.TWO_TURN`, `BossSets.TWO_TURN`). The cart tells Fly from Dig by the move's name (`state.chargeMove == "DIG"`).
- **Not checked:** nothing was run. Where the engine writes the charge turn's text for `EFFECT_FLY` and decides what can hit a vanished Pokemon was not read, because the engine is not in the cloud checkout. That is Phantom Force's risk, below.

## The decisions

1. **Fourteen moves, thirteen from the newer games and one invented.** Records in `cart/runtime/NewMoves.lua`, animations in `cart/runtime/battle/anims/NewMoveAnims.lua`, as the first wave. No engine change.

   | Move | Type, side | Power / accuracy / PP | Effect | Fills |
   | --- | --- | --- | --- | --- |
   | Fire Fang | Fire, physical | 65 / 95 / 15 | 10% burn and 10% flinch | a bite for physical attackers |
   | Ice Fang | Ice, physical | 65 / 95 / 15 | 10% freeze and 10% flinch | the same |
   | Thunder Fang | Electric, physical | 65 / 95 / 15 | 10% paralysis and 10% flinch | the same |
   | Phantom Force | Ghost, physical | 90 / 100 / 10 | vanishes, strikes next turn (Fly's effect) | Ghost physical, strong |
   | Dual Chop | Dragon, physical | 40 x 2 / 90 / 15 | hits twice (`EFFECT_DOUBLE_HIT`) | Dragon physical, early |
   | Draco Meteor | Dragon, special | 130 / 90 / 5 | lowers the user's Sp. Attack by 2 | Dragon special, strong |
   | Struggle Bug | Bug, special | 50 / 100 / 20 | lowers Sp. Attack (`EFFECT_SP_ATK_DOWN_HIT`, 100%) | Bug special, early |
   | Signal Beam | Bug, special | 75 / 100 / 15 | 10% confusion (`EFFECT_CONFUSE_HIT`) | Bug special, middle |
   | Snarl | Dark, special | 55 / 95 / 15 | lowers Sp. Attack (100%) | Dark special, early |
   | Mirror Shot | Steel, special | 65 / 85 / 10 | 30% lowers accuracy (`EFFECT_ACCURACY_DOWN_HIT`) | Steel special, early |
   | Spirit Break | Fairy, physical | 75 / 100 / 15 | lowers Sp. Attack (100%) | Fairy physical, middle |
   | Pixie Slap | Fairy, physical | 40 / 100 / 30 | none | Fairy physical, early |
   | Psycho Cut | Psychic, physical | 70 / 100 / 20 | high critical rate (as Slash) | Psychic physical, middle |
   | Vacuum Wave | Fighting, special | 40 / 100 / 30 | priority +1 (`EFFECT_PRIORITY_HIT`) | Fighting special, early |

2. **Pixie Slap is invented.** The newer games have no weak physical Fairy move, and Snubbull, Marill and Mawile have no early move of their type on their side. It is the only invented move of both waves.
3. **The fangs do both things, as in the newer games.** The record carries the status effect at 10% (`EFFECT_BURN_HIT`, `EFFECT_FREEZE_HIT`, `EFFECT_PARALYZE_HIT`). The flinch is a second roll of 10% from a table in the cart's rules, made where the held-item flinch is made and under the same conditions: not through Shield Dust, doubled by Serene Grace, stopped by Inner Focus, removed with the rest by Sheer Force, and not stacked with the King's Rock.
4. **Draco Meteor's drop is a rule in the cart,** beside Close Combat's: after a hit that dealt damage, the user's Sp. Attack goes down 2. It joins `Sets.SELF_DROP` so the set pickers and the AI weigh it as they weigh Close Combat.
5. **Phantom Force reuses `EFFECT_FLY`.** Protect still stops it (the newer games' "strikes through Protect" is left out). While vanished nothing hits the user: it is neither Fly's exception (Thunder, Gust, Hurricane) nor Dig's (Earthquake, Magnitude). **If the charge turn cannot say and show the right thing without touching the engine, the move becomes Poltergeist as a plain hit (110 / 90, no held-item condition) and I am told.**
6. **Not added, and why.** Dragon Tail: forcing the foe out after a hit is a new mechanism and a tiresome one in the AI's hands; Dual Chop fills the same hole. Poltergeist with its real condition: it fails against a Pokemon with no item, which is most wild ones, and the AI would have to learn to look. Flame Wheel: see above.
7. **Each move joins the lists that describe it.** Fangs: contact. Psycho Cut: `SLICING_MOVES` (Sharpness) and `Damage.HIGH_CRITICAL`, no contact. Snarl: `SOUND_MOVES` (Soundproof). Dual Chop, Phantom Force, Spirit Break, Pixie Slap: contact. Pixie Slap is not a punching move. The coding PR reads every list in `battle/Abilities.lua` and says in "Changes while coding" where each move went.
8. **As the first wave:** no move is a TM or a tutor move; only the `MOVESETS GLEAMING` level-up lists will teach them, and no list teaches them in these PRs, the batches place them. Each has a Crystal fallback animation (`MoveAnims.ALIASES`) and its own composed one, and I see each animation as a gif before the PR is merged. The boss sets may use them in PRs of their own.

## The PRs

Sized by PR count. One after the other, by one thread, because both write the same three files.

1. **The nine that are data and an animation:** Dual Chop, Struggle Bug, Signal Beam, Snarl, Mirror Shot, Spirit Break, Pixie Slap, Psycho Cut, Vacuum Wave.
2. **The five that need a rule:** the three fangs (the flinch table), Draco Meteor (the drop) and Phantom Force (the two turns, or decision 5's fallback).

When PR 2 is merged the batches thread is told, and the batches A to E go ahead with all 22 new moves.

## The thing to watch

Fourteen animations is the real cost: the first wave's eight took most of its time. The three fangs share one script with a different element on the bite, and Struggle Bug, Snarl and Pixie Slap are short ones. If an animation does not come out well from Polished's pieces I am shown it and choose between a simpler one and dropping the move.

## Tests

- **Unit:** each new move has its record, a description that fits the box, a fallback animation and a composed one; the flinch table and the self-drop name only moves that exist; a fang's flinch obeys Shield Dust, Serene Grace, Inner Focus and Sheer Force; Draco Meteor lowers the user's Sp. Attack by 2 only when it dealt damage.
- **Driver:** `cart/tests/drivers/newmoves.lua` extended with the fourteen: the data, the animation from both sides with pictures for the gifs, a turn that deals damage, and the sure effects (Struggle Bug, Snarl and Spirit Break lower Sp. Attack; Vacuum Wave goes first; Dual Chop hits twice; Draco Meteor drops the user; Phantom Force takes two turns and is not hit in between; a fang's flinch with the roll forced).
- **Driver `ai`:** run once per PR, since the AI reads the new moves by effect.

## Changes while coding

- **PR 1 (the nine).** Where each move went in the lists (decision 7): Psycho Cut in `Damage.HIGH_CRITICAL`, `Abilities.SLICING_MOVES` and `Abilities.ABNORMAL_CONTACT` (physical, no contact); Snarl in `Abilities.SOUND_MOVES`; Dual Chop, Spirit Break and Pixie Slap make contact by being physical, and Pixie Slap is not in `PUNCHING_MOVES`. Struggle Bug, Snarl and Spirit Break use `EFFECT_SP_ATK_DOWN_HIT` at 100%, which the game had only on Moonblast. Crystal fallbacks: Karate Chop, Supersonic, Psybeam, Screech, Flash, Take Down, Pound, Slash, Mach Punch. Signal Beam's animation uses the beam and the red and blue palettes Polished still carries from its own Signal Beam. The driver retries a move under 100% accuracy up to three times, and counts Dual Chop's hits through `hitOnce`.
- **PR 2 (the five, Foul Play and Triple Axel).**
  - The fangs' flinch is `Moves.MOVE_FLINCH` (in `battle/Moves.lua`, not `Rules.lua`, which `HeldItems.lua` cannot require), read by `HeldItems.flinch`: the move's 10% is the one roll (the King's Rock and Stench add nothing), Shield Dust and Serene Grace as for the items, Sheer Force takes it away with the status chance, Inner Focus drops it at the start of the turn as any flinch.
  - Draco Meteor's drop is `Moves.SELF_DROP_MOVES`, run in `Moves.after` once the hit dealt damage. `Sets.SELF_DROP` now takes a move as well as an effect.
  - Phantom Force reuses `EFFECT_FLY` with no engine change. Its first turn says "vanished at once!": a new ROM-text label (`_BattleVanishedText`) and a wrap of the engine's `Effects.chargeText` for this move (`NewMoves.patch`, a runtime patch like the others). Nothing hits it while it is gone (Fly's and Dig's exceptions are keyed by their own move). Its animation branches on the turn as Fly's does: `cart:PHANTOM_FORCE_CHARGE` (param 1) and `cart:PHANTOM_FORCE_RETURN` (param 2) are composed scripts of their own. The Poltergeist fallback was not needed.
  - **Foul Play was added** (I asked for it while this PR was coded, for Alolan Persian and other Dark attackers): Dark, physical, 95 / 100 / 15, no effect, contact. The damage takes the target's Attack and Attack stage in place of the user's (`Rules.FOE_ATTACK`, in `Rules.damage`); the user's burn, abilities and items still count, Thick Club and Light Ball do not. With Triple Axel below, that makes 24 new moves in all.
  - **Triple Axel was added** too (also asked for while this PR was coded): Ice, physical, 20 / 90 / 10, contact, on Triple Kick's effect, so the kicks hit for 20, 40 and 60. The engine draws Triple Kick's count at random; for Triple Axel the cart rolls it kick by kick instead (`Moves.TRIPLE_HIT_ACCURACY`, wrapped in `Effects.hitCount` in `Abilities.lua`): the move's own roll is the first kick, each later kick rolls accuracy again and a miss ends the move. Skill Link lands all three.
