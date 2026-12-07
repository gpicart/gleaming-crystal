-- Cap's and Laser's phone lines (docs/dev/rival-phone-plan.md, "The
-- lines"; approved by gpicart with the plan, 2026-11-17).  Not Polished's:
-- gpicart's characters.
--
-- \n a new line, \f a new box, \v the text scrolls a line; 18 glyphs a line
-- at most (Rivals.lineErrors).  `number`: the box when he gives his number
-- after the first battle fought; `registered`: the ROM's register line
-- after it; `house`: his call (and his answer) the day he waits at the
-- house; `summit`: the same while the summit waits; `idle`: his answer when
-- nothing waits.  Cap's `invite` is the finale's invitation by phone (gpicart,
-- 2026-12-06), the day after the two came to the house and found nobody;
-- `inviteNoHouse` when the player has no house.
local Calls = {}

Calls.cap = {
  number = "Wait! Take my\nnumber.\fI'll call when I\nwant a rematch!",
  house = "{PLAYER}! Cap!\fI'm at your house.\nNice place!\fCome home. I want\na match!",
  summit = "{PLAYER}! It's Cap.\fLaser and I are up\non Mt.Silver.\fWe need our\nwitness. Come on\vup!",
  invite = "{PLAYER}! It's Cap.\fWe went to your\nhouse. Nobody\vhome!\fBig news: we beat\nRed! Both of us!\f" ..
    "Now we finish\nours. On Mt.\vSilver's summit.\fWe need a witness.\nYou! But first\vyou fight us.\f" ..
    "Laser says don't\nbe late. See ya!",
  inviteNoHouse = "{PLAYER}! It's Cap.\fWe looked all over\nfor you!\fBig news: we beat\nRed! Both of us!\f" ..
    "Now we finish\nours. On Mt.\vSilver's summit.\fWe need a witness.\nYou! But first\vyou fight us.\f" ..
    "Laser says don't\nbe late. See ya!",
  registered = "{PLAYER} registered\nCap's number.",
  idle = "Cap here! What,\nmiss me already?\fI'm busy. Working\non a new trick!\fSee ya!",
}

Calls.laser = {
  number = "Here. My number.\fDon't call just to\nchat.\fI'll call you when\nI'm bored.",
  house = "It's Laser.\fI'm at your house.\nIt's too quiet.\fCome fix that.\nBattle!",
  summit = "Laser here.\fCap and I are up\non Mt.Silver.\fWe've got a battle\nto finish. Come\vand watch.",
  registered = "{PLAYER} registered\nLaser's number.",
  idle = "What? I said don't\ncall to chat.\fI'm training.\nDon't fall\vbehind.",
}

return Calls
