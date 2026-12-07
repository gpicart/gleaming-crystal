# Plan: the Tree Mallet, Headbutt trees without the move

Written 2026-11-18 from a brainstorm. I asked for an item that lets the player shake Headbutt trees without a Pokemon that knows Headbutt. The brainstorm checked how the trees are reached today and proposed where the item comes from, its name and its line; I took the proposal as it was at 17:35 UTC. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one small PR. The plan is written on `main` at 51dcf04.

## What was checked before planning

**One question, asked everywhere.** Every way of shaking a tree asks the engine's `fieldmove.eligibility` seam for `HEADBUTT`: the A press facing a tree (`TryHeadbuttOW`) and the DexNav's tree call (`DexNav.lua`, `callTree` and the page's `headbutt` gate, both through `world:partyMoveUser("HEADBUTT")`). The cart already wraps that seam in `cart/runtime/FieldMoveRules.lua` for Polished's `CheckPartyMove` and for FREE HMS. One more fallback there covers every path.

**Why nothing covers it today.** Headbutt is a tutor's move: it has no TM or HM, so `FieldMoveRules.MACHINE` has no row for it and neither Polished's "a Pokemon that can learn it, with the machine in the bag" rule nor FREE HMS ever answers. The only way is a party Pokemon with Headbutt in a move slot.

**Rock Smash needs nothing.** With TM Rock Smash in the bag any Pokemon that can learn it breaks rocks (Polished's rule), and with FREE HMS any Pokemon does.

**The cart can add its own items.** The Gold Bottle Cap is the precedent (`Items.EXTRA` in `cart/runtime/Items.lua`): a copy of one of Polished's item rows with its own name, description and icon colours, registered after Polished's so no index moves.

**The lines name a Pokemon.** `_AskHeadbuttText` and `_UseHeadbuttText` speak of a Pokemon, and Polished shows that Pokemon's picture and plays its cry after the line (`FieldMovePokepicScript`, `ui/Pokepic.lua`). None of that fits a tool in the player's hands.

## The decisions

1. **A key item, the Tree Mallet.** Id `TREE_MALLET`, name `Tree Mallet`, in the Key Items pocket, not tossable, with no use from the bag. Description: `A mallet to shake\nHeadbutt trees.` Its icon is one of Polished's key item pictures with its own colours, chosen while coding and shown in the PR's capture.
2. **Who gives it.** The Headbutt tutor in Ilex Forest, before his usual question: when the bag holds no Tree Mallet he hands one over with a short line and the key item jingle, then goes on to offer the move as before. He checks the bag, not an event flag, so a save that met him before this PR gets the mallet the next time it talks to him. Nobody else gives or sells it.
3. **What it does.** With the Tree Mallet in the bag and no party Pokemon that knows Headbutt, facing a Headbutt tree and pressing A shakes it. The encounter is the tree's own: the same sets, the same common and rare lists, the same chances, WILD SCALING as today. The mallet changes who may shake, never what falls.
4. **A Pokemon that knows Headbutt comes first.** When one is in the party, everything is as today (its name, its picture, its cry). The mallet is the last fallback in the wrap, after FREE HMS.
5. **Its own lines.** Asking: `This tree could be shaken. Swing the Tree Mallet?` Using: `<PLAYER> swung the Tree Mallet!` No Pokemon picture and no cry. After the first use on a map the question is skipped, as Polished does for Headbutt (`ENGINE_HEADBUTT_ACTIVE`).
6. **The DexNav.** The HEADBUTT page is callable with the mallet alone, and a called tree battle goes through the same pinned roll as today. The page's refusal text for "nobody can headbutt" is reworded if it names the move only.
7. **No option row and no badge.** The item is the switch: a player who does not want it does not carry a reason to avoid it, and the tutor is past the point where the game introduces the trees.
8. **Rock Smash, Dig, Teleport and Fresh Snack do not change.**
9. **No save migration code.** There are no players yet. My own save is past the tutor; after the merge the mallet is added to that save file by hand (with a backup), and the tutor's bag check covers any other save.
10. **The engine is not touched.** Everything is in `cart/`.

## The PR

- `Items.lua`: the `TREE_MALLET` row in `Items.EXTRA`, from a Polished key item row; a cart item of the Key Items pocket keeps `canToss = false`.
- `FieldMoveRules.lua`: `FieldMoveRules.malletUser(party, moveId, has)` as the last fallback of the `fieldmove.eligibility` wrap, for `HEADBUTT` only. The engine wants a Pokemon to carry the action, so it answers the first party Pokemon that is not an egg and marks the use as the mallet's; the ask line, the use line and the picture window read that mark.
- `ui/Pokepic.lua`: no window for a mallet use.
- The tutor: one step ahead of his script in Ilex Forest (the same kind of script rewrite `FreeTutors.lua` uses), giving the item when the bag has none. Any `script.command` wrap gets an explicit priority.
- `Guide.lua` and `docs/extras.md`: one entry each.

Tests:

- `polished_cart_fieldmoves_test.lua`: no mallet and no Headbutt gives nobody; the mallet alone gives the lead and the mallet's mark; an egg in slot 1 is skipped; a Pokemon that knows Headbutt wins and carries no mark; the mallet answers for no other move; FREE HMS on or off makes no difference.
- `polished_cart_dexnav_test.lua`: the HEADBUTT page is callable with the mallet alone.
- `cart/tests/drivers/fieldmoves.lua`: a case in Ilex Forest: the tutor gives the mallet once and not again; a party without Headbutt shakes a tree with the mallet's lines and gets a tree encounter; the second tree on the map skips the question. One capture of the line and one of the bag's row for the review.

## Out of scope

- A price, a badge gate or a second place to get it.
- Honey trees, Rock Smash rocks and fruit trees.
- A party-menu row for the mallet.

## Changes while coding

- **The tutor's script.** Polished's Headbutt tutor (`2a:4bc7`) gives the Wing Case on the first talk, then both talks reach his offer (`2a:4bda`, "I can teach your Pokemon to use Headbutt..."). The mallet goes in front of that offer: the offer moves to a script of the cart's, and `2a:4bda` checks the bag, gives the mallet with the key item jingle and its two lines, then continues to the offer. Two cart script commands (`link.OWN`), no `script.command` wrap, so no hook priority was needed. The rewrite is skipped (and logged) if the ROM's offer is not where 3.2.3 has it.
- **The mallet's mark.** No mark is stored: a Headbutt carried by a Pokemon that does not know the move is the mallet's (`FieldMoveRules.malletUse`). It covers the A press and the DexNav's queued call alike, since both end in `World:runHeadbutt`, which `TreeMallet.lua` wraps to run the engine's script with no Pokemon (so `ui/Pokepic.lua` shows no window and plays no cry) and the mallet's line. `ui/Pokepic.lua` needed no change.
- **The question once a map was missing for Headbutt itself.** The engine's `TryHeadbuttOW` always asked; FieldMoveRules' skip only covered the field moves that go through `World:runOverworldFieldMove`. `TreeMallet.lua` wraps `tryHeadbuttOW` so the second tree on a map skips the question for the move and the mallet alike, as Polished does (`ENGINE_HEADBUTT_ACTIVE`). The use line is still shown.
- **The icon** is not a key item's: none of Polished's key item pictures reads as a mallet (rods, keys, bottles). It is the Rare Bone's club (also the Thick Club's) in the Old Rod's two wood browns. `ItemIcon.lookup` now reads a cart item's picture before the key item table, so a cart key item gets one.
- **The DexNav refusal** stays "Need Headbutt!": with the mallet the page is always callable, so the line only shows with neither, and a line naming both does not fit the card.
