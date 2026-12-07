# Plan: trainers answer the player's set-up (Hard and Ultra)

gpicart's playtest, 2026-11-26: Cap's Blissey let his Pokemon reach +6
with Swords Dance while it used Thunder Wave and a weak Dazzling Gleam.
Two causes:

1. **A bug** (fixed in this PR's first commit): level scaling's new moves
   replaced the "weakest attack by power", and Seismic Toss, Night Shade,
   Dragon Rage and Super Fang carry power 1 in the move data. Blissey lost
   Seismic Toss for Dazzling Gleam. `Scaling.FIXED_DAMAGE` now keeps them.
2. **The AI has no answer to set-up.** Polished's AI (kept as it is on
   Normal) only uses Haze when a stage is +3 or more, and AI_Setup
   discourages every stat-down move after the first turn (always, on Hard:
   `SETUP_LATER = "pass"`). A Charm or Growl in a set is dead weight; Roar
   and Encore never look at the player's boosts.

gpicart chose (decision card, 2026-11-26): an anti-set-up AI on Hard and
Ultra, and Charm on Cap's Blissey.

## Scope

- DIFFICULTY Hard and Ultra only (`AiSharp.active`): every trainer battle
  that already runs the sharper AI, bosses and ordinary trainers alike.
  Normal stays Polished.
- No new moves for ordinary trainers' sets (Sets.lua is untouched): the
  layer only scores moves the Pokemon already has.

## The layer: PUNISH

A new `ai_classes` record registered like `LETHAL` (no flag, runs after the
ten layers for every class with an AI, a no-op off Hard). It reads the
player's active Pokemon's stages:

- **boosted**: Attack, Sp. Atk, Speed or Evasion at +2 or more.
- `boost`: the highest of those stages.

When boosted, these moves get a bonus (lower is better):

| Move (Polished 3.2.3 effect) | When | Score |
|---|---|---|
| Haze (`EFFECT_HAZE`) | the enemy's own boosts add up to less than the player's | -4 |
| Roar (`EFFECT_ROAR`) | the player has another Pokemon (Basic already dismisses it otherwise) | -4 |
| Encore (`EFFECT_ENCORE`) | the player's last move was a stat-up move | -4 |
| A status stat-down on a boosted stat: Charm, Growl (Attack), Scary Face, String Shot (Speed) | that stat is +1 or more | -3, and AI_Setup's "stat-down after the first turn" penalty is skipped |
| Perish Song (`EFFECT_PERISH_SONG`) | the enemy has another Pokemon | -2 |

With `boost` at +4 or more each bonus is one stronger. A move that knocks
the player's Pokemon out still comes first (LETHAL's -5/-7 sits on top of
the attack's score; the bonuses above go on status moves only, and a KO is
the best answer to a boosted Pokemon).

Polished has no Whirlwind, Clear Smog or Dragon Tail; the table is every
move of the game that undoes or stops a boost.

## Switching

`AiSharp.wantsSwitch` gets one more reason, after the two it has: the
player is at `boost` +4 or more in Attack or Sp. Atk, the enemy has none of
the moves above and no knock-out, and a bench Pokemon carries one of them
(Haze, Roar, Encore, a matching stat-down, Perish Song): it switches to that
one (the best by `AiSharp.incoming` among them). No answer on the bench:
it stays and attacks, as now.

## Cap's Blissey

Toxic out, Charm in, in the three Blissey rows (Mahogany 39, Route 26 46,
Vermilion 61): Fresh Snack, Seismic Toss, Thunder Wave, Charm. Blissey
learns Charm by TM in Polished. Thunder Wave stays: it is Cap's style
("I slow you down") and his only status on Blissey after the change. The
Lighthouse Chansey keeps Toxic.

## PRs

One PR (this one, with the scaling fix): the PUNISH layer, the switch
reason, Blissey's rows.

## Tests

- New `tests/polished_cart_ai_punish_test.lua`: each row of the table on a
  synthetic board (boosted and not, Normal vs Hard, last Pokemon for Roar,
  last move for Encore, LETHAL still first), the switch reason.
- `tests/polished_cart_rivals_test.lua` and the scaling test.
- Driver: Cap's Mahogany battle on Hard on gpicart's PC, a Swords Dance
  user against Blissey: it uses Charm or Seismic Toss, not Thunder Wave
  every turn.

## Changes while coding

- Cap's Blissey is gone instead of getting Charm (gpicart, 2026-11-26,
  after the plan): **Vaporeon** with Drizzle (its second ability in the
  non-Faithful build) takes Blissey's and the Lighthouse Chansey's place:
  Scald, Ice Beam, Haze, Recover, Leftovers (the Lighthouse one at 30:
  Water Pulse, Aurora Beam, Roar, Recover, Mystic Water: Haze comes at 33), Bold. The rain
  is for Blastoise and Ampharos, whose Thunderbolt becomes Thunder from
  Mahogany on. It answers set-up by itself (Haze) as well as through the
  PUNISH layer.
