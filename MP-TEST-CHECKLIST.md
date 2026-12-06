# Multiplayer test checklist: Snack, Dine, Gorge and Sip, Gulp, Chug

Both mods are tested only in single player. This checklist covers what multiplayer could break:
- whether the client reads the server's sandbox settings,
- whether the server accepts non-vanilla eat and drink fractions,
- whether client and server agree on how long drinking takes.

## Setup

1. **Server.** Pick one:
   - **Quick:** Main menu → Host. This runs a real server process with the mods you tick in its settings. It's enough for
     most checks.
   - **Thorough:** the Project Zomboid Dedicated Server tool from Steam, given its own `-cachedir` so it doesn't share the dev
     profile.
2. **Mods.** Put both mods in the server's mod list. With the dedicated server, copy `Contents\mods\<ModId>` into the
   server's `<cachedir>\mods\`. Build 42 changed the `Mods=` format in the server's `.ini`, so enable the mods through Host
   once and copy the line it writes instead of typing it by hand.
3. **Debug.** Start the server with `-debug` and make the test character admin. You need the debugger for its Hunger,
   Thirst and Eaten Food Timer readouts, and admin to spawn items and set stats.
4. **Logs.** Keep two consoles open:
   - server: the console window, or `<server cachedir>\server-console.txt`
   - client: `C:\Development\PZ-Dev\console.txt`
5. **Sandbox values.** Set these on the server so they differ from the defaults. Then a value that falls back to the default
   can't pass for one that synced.
   - `SnackDineGorge.SnackMax = 5`
   - `SipGulpChug.SipAmount = 30`
   - `SipGulpChug.DrinkRate = 50`
   - `SipGulpChug.MinDrinkTime = 5`

**Persistence check.** Several cases below end with "relog". That means disconnect, reconnect, and look again. The item and
your stats then come from the server, so a value only the client changed shows up as reverted.

## Both mods

- [ ] Joining shows no Lua errors in either console. Search for `SnackDineGorge`, `SipGulpChug`, `ERROR` and `tried to call nil`.
- [ ] The Sandbox Options page, viewed from the client in admin, shows the values set on the server.

## Snack, Dine, Gorge

Set Hunger to about 20 in the debugger and spawn a large uncooked item (canned food holds about 50 hunger once opened).

- [ ] **Sandbox sync.** Snack's tooltip reads `Hunger: -5`, not `-10`. If it says -10, the client didn't get the server's
      SnackMax.
- [ ] **Odd fraction accepted.** Eat Dine and note its tooltip value N. Hunger drops by about N, and the item loses about N.
      Relog: the item still shows the reduced amount, not snapped to ¼ / ½ / all and not refilled.
- [ ] **Timer.** After Dine the Eaten Food Timer is about 2400 (±300) and no moodle shows. After Gorge it is about 7900 and
      Full to Bursting shows. Relog: the moodle and timer are still there.
- [ ] **Split menu.** At hunger 0 with the timer at 2400 or more, the menu shows Gorge and Light Gorge only.
- [ ] **Consume label.** At high hunger with a small item, the only option reads Consume and eats all of it.
- [ ] **Open and Eat.** On an unopened can, Open and Eat → Dine opens the can and eats Dine's amount. Relog: an opened can
      with the remainder is left in your inventory.
- [ ] **Cancel mid-bite.** Start Gorge and walk away halfway. Relog: hunger and the item match what was eaten before the cancel.
- [ ] **Drinkable food.** On canned milk or a hot drink (an item whose option is "Drink"), the menu shows Chug / Gulp / Sip
      with the same amounts.
- [ ] **Stuffed block.** While Stuffed, vanilla still blocks eating. The menu either doesn't appear or is greyed out, the
      same as without the mod.

## Sip, Gulp, Chug

Set Thirst high in the debugger and use a full water bottle.

- [ ] **Sandbox sync.** Sip's tooltip shows 30 ml.
- [ ] **Duration.** With rate 50 ml/s, a 200 ml Gulp should take about 4 s, but MinDrinkTime is 5, so it takes 5 s. Time it.
      It must last the whole time and finish normally, not end early, rubber-band or restart. An action that ends early
      means the server is using the vanilla duration instead of the shared file.
- [ ] **Long drink.** Chug 1000 ml: about 20 s at 50 ml/s. The progress bar runs to the end without being interrupted.
- [ ] **Amount.** After each drink, relog. The bottle's remaining ml matches the amount drunk, and Thirst dropped to match.
- [ ] **Cancel mid-drink.** Walk away halfway through a Chug. Relog: the bottle lost only part of the drink, matching the
      client's view before the relog.
- [ ] **Lag.** Optional. Repeat the Duration case with a second client connected, or over a slower link. It must not desync.

## Both mods together

- [ ] Canned milk shows snack-dine-gorge's Chug / Gulp / Sip (drinkable food) and a water bottle shows sip-gulp-chug's.
      Neither menu shows duplicate or vanilla options.

## Results

| Build | Server type | Date | Pass / fail | Notes |
|---|---|---|---|---|
|  |  |  |  |  |

## If something fails

- **Sandbox value is the default on the client:** the client isn't seeing `SandboxVars.<Mod>` from the server. Check that
  `sandbox-options.txt` loaded on the server (its console lists sandbox options at startup).
- **Item snaps to a vanilla fraction, or is refilled after relog:** the server is rejecting or rounding the eat fraction. This
  would be a design problem for snack-dine-gorge, not a bug fix.
- **Drink action cut short:** the server didn't run `SipGulpChug_DrinkDuration.lua`. Check that it is under
  `media/lua/shared` on the server copy.
