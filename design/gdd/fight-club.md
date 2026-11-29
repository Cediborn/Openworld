# The Pit: fight club in the Vermilion Keep

## Overview
The guard hall on the Vermilion Keep's middle terrace (the second court) is,
after dark, the Pit: an underground fight club with a dirt ring, a wooden
barrier, braziers, a crowd and a fight master. The hero can sign up, fight a
ladder of five opponents with fists and feet, bet on himself, and earn coins,
Pit reputation and unique rewards. The court outside is the keep's garrison:
guards, patrols, drilling recruits, officers, nobles and a quartermaster.

## Player Fantasy
Walking past disciplined soldiers into a prestigious fortress, then through
an ordinary-looking door into a roaring, lantern-lit fight den. Earning a
name one knockout at a time until the champion agrees to fight you.

## Detailed Rules
- **Signing up.** Talk to Master Gao at the desk inside the door. He offers
  the next fighter on the ladder (purse shown), a grudge rematch once Pit
  reputation reaches 20, or the ladder's descriptions. Accept, accept with a
  bet on yourself, or decline. The entry fee (and bet) is paid on entry.
- **The match.** The ring gates lock. The hero fights unarmed (sword and gun
  put away); the opponent walks out and plays to the crowd, the bell rings,
  and the opponent's health bar shows at the top of the screen.
- **Controls.** Punch: left mouse / A / F (jab, cross, hook in a chain).
  Kick: S / C / K (front kick, then roundhouse). Heavy: X (uppercut).
  Guard: D / right mouse. Slip: Q. On phones the sword, gun and reload
  buttons become Punch, Kick and Heavy; block and dodge stay.
- **Hits.** A strike lands when the fist or foot (the actual bone) passes
  within reach of the opponent's body during the move's live window. Shots
  above the shoulders are head shots. Kicks and crosses step in.
- **Defence.** Guarding facing the attacker cuts damage to 20%. A slip makes
  strikes miss during its window.
- **Opponents** (data/fight_club.json) differ in health, power, speed, how
  often they block, slip and counter, how aggressive they are, their
  favourite strikes and how long their combinations run. Each can be knocked
  down once (by an uppercut or roundhouse below 35% health) and gets up.
- **Knockout.** At zero health the fighter goes down and the match ends.
  The hero cannot die in the ring.
- **Winning** pays the purse plus double the bet, adds Pit reputation,
  records the win and unlocks the next fighter. First wins over the corporal,
  the veteran and the champion give the Pit Fighter's Garb (an outfit), Iron
  Knuckles (fists and feet +20% in the Pit) and the Champion's Belt.
- **Losing** costs the entry and bet and 2 reputation; the hero gets up at
  40% health. Nothing else is lost.
- **The champion** (Iron Lotus) fights only those with 35 reputation (the
  sum earned by beating the four before him).

## Formulas
- Strike damage to opponent = move damage × (1.2 head shot) × (1.2 with Iron
  Knuckles) × (0.2 if blocked).
- Opponent strike damage = move damage × fighter power × (1.2 head) × (0.2 if
  the hero guards).
- Purse paid = purse × (2 for a grudge rematch); bet pays 2 × bet.
- Reputation: + fighter rep (+3 for a rematch) on a win; −2 on a loss (min 0).
- Grudge rematch opponent health = 1.25 × base.
- Variables and ranges: move damage 5–16, fighter power 0.7–1.15, fighter
  health 70–160 (rematch up to 200), purse 30–300, bet 25.
- Example: a cross (8) to the head with Iron Knuckles = 8 × 1.2 × 1.2 = 11.5;
  Iron Lotus's roundhouse (16 × 1.15) into your guard = 18.4 × 0.2 = 3.7.
  Beating Rook with a bet: 30 + 2 × 25 = 80 coins back for 35 paid.

## Edge Cases
- Not enough coins: Gao says so and nothing starts.
- Talking to Gao during a match: "Not now, there's a fight on."
- Leaving mid-fight is not possible (gates locked); monsters and villagers
  cannot enter the ring.
- After the match the sword returns to the hip and sword combat is normal.
- Phones spawn only the essential district people (`mobile: false` entries
  are skipped) to save memory.

## Dependencies
Player (brawl mode), Brawler (opponent AI), ExplorerBody (new animations,
baked by tools/bake_anims.gd), Villager (train and cheer modes), Services
(role fight_master), Fortress (the hall), GameState (flags, coins, items),
HUD, GameAudio (sounds from tools/audio/synth_fight.py), TouchControls.

## Tuning Knobs
All in data/fight_club.json: entry fee, bet, loss reputation and health,
rematch threshold and purse multiplier, knuckles multiplier, block factor,
slip window, every move's damage, live window, reach and step, the player's
combo chain timing and ring speed, and every fighter's stats, purse,
reputation, reward and outfit.

## Acceptance Criteria
Covered by tests/integration/fight_club_test.gd: Gao's offers and choices,
the ring locking, fists-only mode, a jab and a kick landing through real
hit detection, a knockout paying purse and bet, the record and reputation,
a loss patching the hero up, rewards and wearing the garb, the champion
locked by reputation, grudge matches, and sword combat afterwards.
