# Multiplayer test setup

General setup for testing a mod in multiplayer. Each mod's test cases, sandbox test values, and results live in its own
repo's `TESTING.md`. For two players on one PC, see `MP-TWO-CLIENTS.md`.

Paths in this doc:
- `C:\Development` stands for the dev root: the folder that holds the dev game and server profiles and the bytecode
  dump. It's the default; yours may differ (see `scripts\PzPaths.ps1`).
- `<Steam library>` stands for the Steam library folder the game and the dedicated server are installed in, e.g.
  `C:\Program Files (x86)\Steam` (Steam's default). Steam → Settings → Storage shows your libraries.

Run the `.\scripts\...` commands from the pz-tools folder.

## Standard practice

- **Set sandbox values that differ from the defaults** on the server. Then a value that falls back to the default on the
  client can't pass for one that synced. Each mod's `TESTING.md` lists its test values.
- **Start every run with the error check.** After joining, search both consoles for the mod's ID, `ERROR`, and
  `tried to call nil`.
- **Check the Sandbox Options page** from the client in admin: it should show the values set on the server.
- **Record each run** in the mod's `TESTING.md`: game and server build, server type, date, pass / fail, and any cases
  not run. For what goes where, see "Test cases in TESTING.md" in `PZ-NOTES.md`.

## Pick a server

- **Quick:** Main menu → Host. This runs a real server process with the mods and sandbox values you set in its settings.
  It's enough for most checks.
- **Thorough:** the Project Zomboid Dedicated Server, below. It is a separate process with its own profile, the same as a
  rented server, so nothing is shared with the client by accident.

## Thorough: dedicated server

The dev server profile is `C:\Development\PZ-Dev-Server`, next to the dev game profile `C:\Development\PZ-Dev`.

1. **Install.** In Steam, Library → Tools → **Project Zomboid Dedicated Server** (free). If it's on a different Steam
   branch from the game (e.g. the game is on the unstable beta), set the same branch in the server's Properties → Betas.
   Client and server must be the same build.
2. **Shortcut.** Create a shortcut (desktop → New → Shortcut) with:
   - **Target:**
     ```
     "<Steam library>\steamapps\common\Project Zomboid Dedicated Server\jre64\bin\java.exe" -Ddebug -Dzomboid.steam=1 -Xmx4g -Djava.library.path=natives/ -cp java/;java/projectzomboid.jar zombie.network.GameServer -cachedir=C:\Development\PZ-Dev-Server
     ```
   - **Start in:** `"<Steam library>\steamapps\common\Project Zomboid Dedicated Server"`

   The Target must fit in 259 characters, the most the shortcut dialog takes. It fits only if your Steam library path
   and dev root are together at most 41 characters long (`C:\Games\Steam` and `C:\Development` are 28). With Steam's
   default `C:\Program Files (x86)\Steam` it's one character over: use a launcher file instead (see
   [Long paths](#long-paths-launcher-file) below).

   Why not `StartServer64.bat`: it forwards only two arguments, can't pass `-Ddebug` (server debug mode is a Java system
   property, read in `GameServer.main`, not a game argument), and reserves 16 GB of RAM (`-Xms16g -Xmx16g`). 4 GB is plenty
   for one or two players. Steam updates also overwrite the .bat. To save length, the Target drops two optional flags
   from the .bat (`-Djava.awt.headless=true`, `-XX:-OmitStackTraceInFastThrow`).

   `-Dzomboid.steam=1` needs Steam running. The console window closes when the server stops, including on a crash; read
   `C:\Development\PZ-Dev-Server\server-console.txt` afterwards.
3. **Deploy.** `.\scripts\Deploy-PzMods.ps1 <ModName>[, <ModName>...]` deploys to both profiles by default:
   `<profile>\Workshop\<repo>`. A Steam-mode server loads mods from its profile's `Workshop` folder, the same as the client.
   It also turns the mods on for new single player games in the dev game profile, which doesn't affect joining a server.
4. **First start.** Run the shortcut. It creates the profile and asks in the console for an admin password (twice). Allow
   Windows Firewall on private networks only. When it logs `SERVER STARTED`, type `quit` and press Enter to stop it cleanly.

   **Typed text doesn't show** in the server console once it is running (probably Steam's library switching console echo
   off). Commands still work: type blind and press Enter. `server-console.txt` logs each one as
   `command entered via server console`. Logged in as admin, you can also use `/save` and `/quit` from in-game chat.
5. **Mods and access.** With the server stopped, edit `C:\Development\PZ-Dev-Server\Server\servertest.ini`:
   ```ini
   Mods=<ModId>;<ModId>
   WorkshopItems=
   UPnP=false
   Open=false
   ```
   - `Mods=` takes mod IDs (from each mod's `mod.info`), not repo names. The server strips `\` from `Mods=` and splits on
     `;`, so the Build 42 `\ModA;\ModB` form works too.
   - `Deploy-PzMods.ps1` adds a deployed mod's IDs to `Mods=` (and `-Remove` takes them out) while the server is
     stopped and this file exists. Mods deployed before this first start need a second deploy, or the IDs by hand.
     Other mods, such as Workshop mods, still go in by hand.
   - Leave `WorkshopItems=` empty: the mods come from the local Workshop folder, not Steam downloads.
   - `UPnP=false`: by default the server asks the router to forward its ports, which exposes it to the internet on any
     router with UPnP enabled.
   - `Open=false`: only whitelisted accounts can join. The admin account from step 4 is already on the whitelist.
     Without this, and with `Password=` empty, anyone on your network can join.
   - The server always registers with Steam's server list (it logs a `Server Steam ID`), whatever these settings say.
     `Public=false` (the default) marks it hidden from the in-game public browser. Reaching it from the internet still
     needs ports 16261–16262 open on your router.
6. **Sandbox values.** Start the server once more and `quit`, so it writes the mods' options. Then edit
   `C:\Development\PZ-Dev-Server\Server\servertest_SandboxVars.lua` and set the mod's test values from its `TESTING.md`.
   If a mod's block is missing, add it inside `SandboxVars = { ... }`:
   ```lua
   ModId = {
       OptionName = 5,
   },
   ```
7. **Join.** Start the server. Start the dev client (`-cachedir=C:\Development\PZ-Dev -debug`) → Join → add a server:
   IP `127.0.0.1`, port `16261`, username `admin` and the password from step 4. The admin account has the debugger and
   can spawn items and set stats.

## Long paths: launcher file

When a shortcut's Target would be over 259 characters, put the command in a `.cmd` file instead. A `.cmd` has no
length limit worth worrying about (about 8000 characters), so it can also keep the two flags the shortcut drops. Save
it outside any repo, e.g. as `C:\Development\Start-PZ-Dev-Server.cmd`:

```bat
@echo off
cd /d "<Steam library>\steamapps\common\Project Zomboid Dedicated Server"
jre64\bin\java.exe -Ddebug -Dzomboid.steam=1 -Xmx4g -Djava.awt.headless=true -XX:-OmitStackTraceInFastThrow -Djava.library.path=natives/ -cp java/;java/projectzomboid.jar zombie.network.GameServer -cachedir=C:\Development\PZ-Dev-Server
pause
```

- `cd /d` takes the place of the shortcut's **Start in**: the server finds `natives/` and `java/` relative to it.
- `pause` keeps the window open after the server stops, so a crash's last lines stay readable. Press a key to close it.
- Start it by double-clicking it, or make a shortcut whose Target is the `.cmd` file.
- For the non-Steam server in `MP-TWO-CLIENTS.md`, use `-Dzomboid.steam=0` and its `-cachedir`. Client shortcuts are
  well under the limit.

## Logs

Keep both open while testing:

- server: the console window, or `<server profile>\server-console.txt`
- client: `C:\Development\PZ-Dev\console.txt`

## Persistence check ("relog")

Test cases that end with "relog" mean: disconnect, reconnect, and look again. The item and your stats then come from the
server, so a value only the client changed shows up as reverted.

## If something fails

- **Sandbox value is the default on the client:** the client isn't seeing `SandboxVars.<ModId>` from the server. Check
  that `sandbox-options.txt` loaded on the server (its console lists sandbox options at startup).
- **Code that both sides need doesn't run on the server:** check that the file is under `media/lua/shared` in the
  server's copy of the mod.
