# Plan: Red's, Yellow's and Spark's Pikachu, obtainable

Written 2026-11-25 from a brainstorm (thread "Free Red's, Yellow's and Spark's Pikachu"). Polished has three Pikachu forms that only trainers own: Red's (Mt. Silver), Yellow's "Chuchu" (Yellow Forest) and Spark's (Rocket Hideout B4F). I asked to make them obtainable, and chose: each trainer gives theirs as a gift after being beaten, and from then on that form is unlocked in Yellow Forest. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is two PRs. It adds no option.

The plan is written on `main` at afe2841, engine gen1recomp v0.4.7, against Polished's source (`data/trainers/parties.asm`, `maps/*.asm`, `data/wild/*.asm`) and PR #650's branch.

## What was checked before planning

- **The forms.** `PIKACHU_RED_FORM` (4), `PIKACHU_YELLOW_FORM` (5), `PIKACHU_SPARK_FORM` (6). Each has its own front pic (`pikachu_pika`, `pikachu_chuchu`, `pikachu_spark`). They are in `InvalidVariants`, which in Polished refuses a mon in Wonder Trade and stops a parent's form passing to an egg. Nothing in Polished gives one to the player.
- **The trainers' rows.**

  | Trainer | Level | Sex | Ability | Nature | Moves |
  | --- | --- | --- | --- | --- | --- |
  | Red | 90 | male | Lightning Rod (hidden) | Speed up, Sp. Def down | Thunderbolt, Surf, Iron Tail, ExtremeSpeed |
  | Yellow 1 | badges + 8 | female, "Chuchu" | Static | Speed up, Defense down | Surf, Fly, Thunderbolt, Quick Attack |
  | Yellow 2 | 75 | female, "Chuchu" | Static | Speed up, Defense down | Surf, Fly, Thunderbolt, ExtremeSpeed |
  | Spark | 64 | male | Static | none | Thunder Wave, Thunderbolt, Surf, Nasty Plot |

  All hold a Light Ball. All three know Surf, and Chuchu knows Surf and Fly together.
- **The scripts.** Yellow (`YellowForest.asm`, `loadtrainer YELLOW, 1`) stays after the battle and gives the Light Ball; talking again runs `YellowBattleAfterBallScript`. Spark (`RocketHideoutB4F.asm`, `SPARK_T, 1`) stays and gives the Malign Lure. Red (`SilverCaveRoom3.asm`) gives the Mystic Ticket and then disappears until the next Hall of Fame.
- **PR #650** (`PikachuForms.lua`, open): a plain Pikachu learns Surf or Fly from the HM and takes that form; the surfer cannot learn Fly, nor the flier Surf. `PikachuForms.allowed` refuses both HMs to any other named form, so today Red's, Yellow's and Spark's forms could never get Surf or Fly back once forgotten.
- **Yellow Forest's wild tables.** Grass: one Pikachu slot in the morning and one by day (badges - 4), none at night, and a Pichu slot. Water: the surfing Pikachu's slot. `UniqueWildMoves` (PR #650) teaches Fly to half of the grass's plain Pikachu and turns them into the flying form; its row is for the plain form only.
- **Eggs.** `DayCare.lua` leaves forms out: every egg is the plain form. `WonderTrade.lua` has no invalid-variant list.
- **Evolution.** Raichu has no such forms. `Evolutions.lua` already refuses the spiky-eared Pichu by form.
- **Gifts.** `givepoke` goes through `ScriptLink` (`OWN.givepoke`), which already carries a form (`Forms.lua` reads the dp pair), a special move (`ScriptLink.addSpecialMove`) and the caught data.
- **Not checked:** how the three forms draw in the cart today (2D, 3D battle, party icon, Pokedex forms page) on a player's mon; whether the engine's `givepoke` boxes a gift when the party is full; nothing was run.

## Starting decisions

1. **One gift per trainer, once.** After the battle is won, the trainer gives a Pikachu of their form. It is not their own Pikachu (they keep it on rematches); the text says it is one that looks just like it.
2. **The gift is level 10**, as the starters Yellow gives at Indigo Plateau, with the sex, ability and nature of the trainer's own (Red's has the hidden ability Lightning Rod). No held item: Yellow already gives a Light Ball. The OT is the player and it can be nicknamed. Individual values are rolled as for any gift.
3. **Signature moves come with it:** Red's knows Surf, Spark's knows Surf, Yellow's knows Surf and Fly. The other moves are the level 10 set. ExtremeSpeed, Iron Tail and Nasty Plot are not given.
4. **Signature moves are the form's for good.** RELEARN offers them when forgotten, and the HM teaches them again (HM03 to all three, HM02 to Yellow's only). Yellow's is the only Pikachu that can know Surf and Fly together. PR #650's rule for the plain, surfing and flying forms does not change.
5. **Unlocked in Yellow Forest.** Once a trainer's gift has been received, that form appears wild in Yellow Forest's grass: each unlocked form is 1 in 8 of the grass's Pikachu (three forms unlocked: 3 in 8; the rest are plain, and half of those fly, as today). A wild one has its signature moves, a random sex, ability and nature, and the slot's level. The water's slot does not change.
6. **Eggs are plain Pichu**, as today and as Polished does for every Pikachu form.
7. **The three forms do not evolve.** A Thunder Stone has no effect on them ("NOT ABLE"), as with the spiky-eared Pichu. Evolving would lose the form with no way back.
8. **Wonder Trade refuses them**, as Polished's `InvalidVariants` does.
9. **Nothing else moves:** the trainers' own teams, their levels and their other gifts; Viridian Forest's and Kanto's Pikachu; the nurse's line of PR #650; the Rocket rows of `rocket-teams-plan.md`.

## The gift, per trainer

| Trainer | When | If already beaten on this save |
| --- | --- | --- |
| Yellow | After the Light Ball, in the same talk | Talking to her gives it |
| Spark | After the Malign Lure, in the same talk | Talking to him gives it |
| Red | After the Mystic Ticket, before he disappears | Given after the next battle with him |

The gift is tracked by the cart's own flag per trainer (in the save, not a ROM event), so it does not depend on when the battle was won. With no room for it the trainer says so and the gift stays pending: Yellow and Spark give it on the next talk, Red after the next battle. Each has two or three short lines of new text in their voice (Red's is "……" and the gift's fanfare).

## How it is built

- **`cart/runtime/TrainerPikachu.lua`** (new) holds the three rows (form, sex, ability slot, nature, signature moves, the trainer's map and script, the save flag) and everything below. The mon is made with `Forms.pend`, added through the same path as `givepoke` so caught data and the Pokedex's form flags are written.
- **The scripts** are wrapped where the trainer's after-battle text ends (by script label, as `NpcHints.lua` and the other cart scenes do), not edited in the ROM's cache.
- **Moves:** `PikachuForms.allowed` and `PikachuForms.relearnMoves` learn the three forms' rows (a table of form to allowed moves instead of one move per form). This touches PR #650's file, so PR 1 starts after #650 is merged.
- **Wild:** a wrap after `Forms` picks the slot's form and before `UniqueWildMoves` teaches Fly: for a plain Pikachu rolled in Yellow Forest's grass, one draw gives each unlocked form its 1 in 8. The signature moves go on with `UniqueWildMoves`' own slot rule (first empty slot from the second on, else over the first).
- **Evolution and Wonder Trade:** one check each (`Evolutions` item method, `WonderTrade`'s offer list), reading the same three form names.
- **WILD SCALING** raises the slot's level before the mon is built and does not evolve this slot; the form draw comes after it. A test pins that a form Pikachu never becomes a Raichu through scaling.

## The PRs

1. **The gifts.** `TrainerPikachu.lua` with the three gifts and their texts, the signature moves in RELEARN and the HMs, no evolution, no Wonder Trade, the already-beaten case. Unit tests for each rule; a driver that beats Yellow and reads the gift (run on my PC).
2. **Yellow Forest.** The wild draw, the wild signature moves, the scaling test, one line in `README.md`'s features and the CHANGELOG entry. A driver that unlocks one form and reads the grass's rolls.

## Open points

1. **1 in 8 per form** is my recommendation, not a measured number: with the grass's Pikachu slot it is roughly one form Pikachu every 60 to 80 grass encounters per unlocked form. Easy to change (one constant).
2. **Wild ones keep the signature moves at any level.** A wild Yellow-form Pikachu surfs and flies from the first catch. If that is too much, the alternative is to give wild ones the moves only through RELEARN.
3. **Red's gift is late** (after Mt. Silver) and Spark's needs the Kanto hideout, so on most saves Yellow's form is the only one unlocked for a long time. That is intended: they stay trophies.
4. **EXTRAS Off:** the gifts and the wild draw are off and the three forms stay trainer-only, as in Polished (same assumption as the Rocket teams plan).

## Changes while coding

- **PR 1, a full party.** The engine's `givepoke` never boxes a gift (checked: `World:givePoke` adds to the party only), so the gift does what Polished's `GivePoke` does: with a full party it goes to the current box, or the first with room, and the line says so. The trainer says there is no room, and the gift waits, only when every box is full too.
- **PR 1, the moves.** Four slots hold the signature moves and the latest moves of the level 10 set (Yellow's: two level moves, Surf and Fly). Putting Surf and Fly one after the other with `givepoke`'s rule (over the first move when the four are full) would have written Fly over Surf.
- **PR 1, Spark after the battle.** His talk once beaten is `iftrue_jumptext`, which closes the box; it now goes to a script of the cart's (his line, then the gift).
- **PR 1, Wonder Trade.** Polished's `InvalidVariants` only keeps these forms out of what Wonder Trade hands you. Here offering one is refused too, with a line of the cart's ("This Pikachu was a gift from a friend. It's too precious to trade away!").
- **PR 1, the "can evolve" mark.** It is never shown on the three forms, since the stone does nothing.
- **PR 2, the wild ones' moves.** They get their signature moves by the gift's rule (the level set's latest, then the signature moves), not `UniqueWildMoves`' slot rule, which would write Fly over Surf on a wild Yellow's with four moves.
- **PR 2, where the draw sits.** It is a link on `encounter.roll` (HookOrder 15): inside Forms' link, which pends the form it reads off the encounter, and outside WILD SCALING's, so a Pikachu the scaling evolved is already a Raichu and draws nothing.
