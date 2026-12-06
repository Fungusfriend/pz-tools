# Multiplayer test checklist: Snack, Dine, Gorge and Sip, Gulp, Chug

Both mods are tested only in single player. This checklist covers what multiplayer could break:
- whether the client reads the server's sandbox settings,
- whether the server accepts non-vanilla eat and drink fractions,
- whether client and server agree on how long drinking takes.

## Setup

Sandbox values for the test. Set them on the server so they differ from the defaults; then a value that falls back to the
default can't pass for one that synced:

- `SnackDineGorge.SnackMax = 5`
- `SipGulpChug.SipAmount = 30`
- `SipGulpChug.DrinkRate = 50`
- `SipGulpChug.MinDrinkTime = 5`

Pick a server:

- **Quick:** Main menu → Host. This runs a real server process with the mods and sandbox values you set in its settings.
  It's enough for most checks.
- **Thorough:** the Project Zomboid Dedicated Server, below. It is a separate process with its own profile, the same as a
  rented server, so nothing is shared with the client by accident.

### Thorough: dedicated server

The dev server profile is `C:\Development\PZ-Dev-Server`, next to the dev game profile `C:\Development\PZ-Dev`.

1. **Install.** In Steam, Library → Tools → **Project Zomboid Dedicated Server** (free). If it's on a different Steam
   branch from the game (e.g. the game is on the unstable beta), set the same branch in the server's Properties → Betas.
   Client and server must be the same build.
2. **Shortcut.** Create a shortcut (desktop → New → Shortcut) with:
   - **Target:**
     ```
     "C:\Games\Steam\steamapps\common\Project Zomboid Dedicated Server\jre64\bin\java.exe" -Ddebug -Dzomboid.steam=1 -Xmx4g -Djava.library.path=natives/ -cp java/;java/projectzomboid.jar zombie.network.GameServer -cachedir=C:\Development\PZ-Dev-Server
     ```
   - **Start in:** `"C:\Games\Steam\steamapps\common\Project Zomboid Dedicated Server"`

   Why not `StartServer64.bat`: it forwards only two arguments, can't pass `-Ddebug` (server debug mode is a Java system
   property, read in `GameServer.main`, not a game argument), and reserves 16 GB of RAM (`-Xms16g -Xmx16g`). 4 GB is plenty
   for one or two players. Steam updates also overwrite the .bat. The Target above is 244 characters; the shortcut dialog
   allows 259, so it drops two optional flags from the .bat (`-Djava.awt.headless=true`,
   `-XX:-OmitStackTraceInFastThrow`).

   `-Dzomboid.steam=1` needs Steam running. The console window closes when the server stops, including on a crash; read
   `C:\Development\PZ-Dev-Server\server-console.txt` afterwards.
3. **Deploy.** `.\Deploy-PzMods.ps1 snack-dine-gorge, sip-gulp-chug` deploys to both profiles by default:
   `<profile>\Workshop\<repo>`. A Steam-mode server loads mods from its profile's `Workshop` folder, the same as the client.
4. **First start.** Run the shortcut. It creates the profile and asks in the console for an admin password (twice). Allow
   Windows Firewall on private networks only. When it logs `SERVER STARTED`, type `quit` and press Enter to stop it cleanly.

   **Typed text doesn't show** in the server console once it is running (probably Steam's library switching console echo
   off). Commands still work: type blind and press Enter. `server-console.txt` logs each one as
   `command entered via server console`. Logged in as admin, you can also use `/save` and `/quit` from in-game chat.
5. **Mods and access.** With the server stopped, edit `C:\Development\PZ-Dev-Server\Server\servertest.ini`:
   ```ini
   Mods=SnackDineGorge;SipGulpChug
   WorkshopItems=
   UPnP=false
   Open=false
   ```
   - The server strips `\` from `Mods=` and splits on `;`, so the Build 42 `\SnackDineGorge;\SipGulpChug` form works too.
   - Leave `WorkshopItems=` empty: the mods come from the local Workshop folder, not Steam downloads.
   - `UPnP=false`: by default the server asks the router to forward its ports, which exposes it to the internet on any
     router with UPnP enabled.
   - `Open=false`: only whitelisted accounts can join. The admin account from step 4 is already on the whitelist.
     Without this, and with `Password=` empty, anyone on your network can join.
   - The server always registers with Steam's server list (it logs a `Server Steam ID`), whatever these settings say.
     `Public=false` (the default) marks it hidden from the in-game public browser. Reaching it from the internet still
     needs ports 16261–16262 open on your router.
6. **Sandbox values.** Start the server once more and `quit`, so it writes the mods' options. Then edit
   `C:\Development\PZ-Dev-Server\Server\servertest_SandboxVars.lua` and set the values above. If a mod's block is
   missing, add it inside `SandboxVars = { ... }`:
   ```lua
   SnackDineGorge = {
       SnackMax = 5,
   },
   SipGulpChug = {
       SipAmount = 30,
       DrinkRate = 50.0,
       MinDrinkTime = 5.0,
   },
   ```
7. **Join.** Start the server. Start the dev client (`-cachedir=C:\Development\PZ-Dev -debug`) → Join → add a server:
   IP `127.0.0.1`, port `16261`, username `admin` and the password from step 4. The admin account has the debugger and
   can spawn items and set stats.

### Logs

Keep both open while testing:

- server: the console window, or `<server profile>\server-console.txt`
- client: `C:\Development\PZ-Dev\console.txt`

**Persistence check.** Several cases below end with "relog". That means disconnect, reconnect, and look again. The item and
your stats then come from the server, so a value only the client changed shows up as reverted.

## Both mods

- [x] Joining shows no Lua errors in either console. Search for `SnackDineGorge`, `SipGulpChug`, `ERROR` and `tried to call nil`.
- [x] The Sandbox Options page, viewed from the client in admin, shows the values set on the server.

## Snack, Dine, Gorge

Set Hunger to about 20 in the debugger and spawn a large uncooked item (canned food holds about 50 hunger once opened).

The debugger's Eaten Food Timer control doesn't stick in multiplayer: a changed value goes back. To get a high timer (e.g. for
the Split menu case), eat to it instead, such as with Gorge. Reading the value works.

Vanilla sound bugs, not mod bugs (see `PZ-NOTES.md`): opening a can while depressed takes longer but the sound stays the
same length, and some foods (e.g. canned chili) make no sound when eaten.

- [x] **Sandbox sync.** Snack's tooltip reads `Hunger: -5`, not `-10`. If it says -10, the client didn't get the server's
      SnackMax.
- [x] **Odd fraction accepted.** Eat Dine and note its tooltip value N. Hunger drops by about N, and the item loses about N.
      Relog: the item still shows the reduced amount, not snapped to ¼ / ½ / all and not refilled.
- [x] **Timer.** After Dine the Eaten Food Timer is about 2400 (±300) and no moodle shows. After Gorge it is about 7900 and
      Full to Bursting shows. Relog: the moodle and timer are still there.
- [x] **Split menu.** At hunger 0 with the timer at 2400 or more, the menu shows Gorge and Light Gorge only.
- [x] **Consume label.** At high hunger with a small item, the only option reads Consume and eats all of it.
- [x] **Open and Eat.** On an unopened can, Open and Eat → Dine opens the can and eats Dine's amount. Relog: an opened can
      with the remainder is left in your inventory.
- [x] **Cancel mid-bite.** Start Gorge and press Esc halfway. Relog: hunger and the item match what was eaten before the cancel.
- [x] **Drinkable food.** On canned milk or a hot drink (an item whose option is "Drink"), the menu shows Chug / Gulp / Sip
      with the same amounts.
- [x] **Stuffed block.** While Stuffed, vanilla still blocks eating. The menu either doesn't appear or is greyed out, the
      same as without the mod.
- [x] **Taste.** Listed last; its tooltip reads `Hunger: -1`. It takes about 14.5 s (3 eating loops), finishes normally,
      and the item's shown hunger drops by 1. Relog: still 1 lower. On drinkable food it takes about 11 s.
- [x] **Taste with Open and Eat.** On an unopened can, Open and Eat → Taste opens the can and eats a token bite. In
      multiplayer the server queues this eat itself, so it takes vanilla's short eating time, not 14.5 s, and eats a whole
      percentage of the can (shown hunger 1 or 2 lower). Both expected. Relog: the opened can keeps the reduced amount.
- [x] **"(all of it)".** On an item with less left than an option eats (e.g. a nearly finished can), that option's tooltip
      ends in `(all of it)` and eating it leaves nothing. Relog: the item is gone.

## Sip, Gulp, Chug

Set Thirst high in the debugger and use a full non-water container: a Carton of Milk (`Base.Milk`, 1 L) is best. Water is
auto-drunk when the character is thirsty, which drains the container between checks. Whiskey (`Base.Whiskey`, 1 L) also
works, but it makes the character drunk, and moodle slowdowns change drink times.

- [x] **Sandbox sync.** Sip's tooltip shows 30 ml.
- [x] **Duration.** With rate 50 ml/s, a 200 ml Gulp should take about 4 s, but MinDrinkTime is 5, so it takes 5 s. Time it.
      It must last the whole time and finish normally, not end early, rubber-band or restart. An action that ends early
      means the server is using the vanilla duration instead of the shared file.
- [x] **Long drink.** Chug 1000 ml: about 20 s at 50 ml/s. The progress bar runs to the end without being interrupted.
- [x] **Amount.** After each drink, relog. The container's remaining ml matches the amount drunk, and Thirst dropped to
      match.
- [x] **Cancel mid-drink.** Press Esc halfway through a Chug. Relog: the container lost only part of the drink, matching the
      client's view before the relog.
- [x] **Taste.** Listed last; its tooltip reads `Drinks 10 ml.` and `A slow, savoring drink.` It takes about 14.5 s
      whatever DrinkRate and MinDrinkTime say, and finishes normally. Relog: the container is 10 ml lower.
- [x] **"(all of it)".** Drink the container down to about 150 ml. Chug's tooltip reads `Drinks 150 ml (all of it).` (Gulp
      is hidden: it would drink no less than Chug). Chug empties it. Relog: still empty.
- [ ] **Lag.** Optional. Repeat the Duration case with a second client connected, or over a slower link. It must not desync.

## Both mods together

- [x] Canned milk shows snack-dine-gorge's Chug / Gulp / Sip (drinkable food) and a water bottle shows sip-gulp-chug's.
      Neither menu shows duplicate or vanilla options.

## Results

| Build | Server type | Date | Pass / fail | Notes |
|---|---|---|---|---|
| 26486631 (game), 26486687 (server) | Dedicated | 2026-12-06 | Pass | Optional Lag case not run. |

## If something fails

- **Sandbox value is the default on the client:** the client isn't seeing `SandboxVars.<Mod>` from the server. Check that
  `sandbox-options.txt` loaded on the server (its console lists sandbox options at startup).
- **Item snaps to a vanilla fraction, or is refilled after relog:** the server is rejecting or rounding the eat fraction. This
  would be a design problem for snack-dine-gorge, not a bug fix.
- **Drink action cut short:** the server didn't run `SipGulpChug_DrinkDuration.lua`. Check that it is under
  `media/lua/shared` on the server copy.
