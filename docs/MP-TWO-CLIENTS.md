# Two multiplayer clients on one PC

For testing anything that needs two players without a second person. Both clients and the server run **without Steam**:
Steam allows one game session per account, and a Steam-mode server doesn't accept non-Steam clients.

Non-Steam mode reads mods from the folders in `<profile>\mods\` and ignores `<profile>\Workshop`. That's why it uses its
own profiles, separate from the Steam dev profiles (`PZ-Dev`, `PZ-Dev-Server`), so no profile holds a mod in both
places.

Paths: `C:\Development` stands for the dev root, the folder that holds the dev game and server profiles and the bytecode
dump (see `scripts\PzPaths.ps1`). `<Steam library>` is the Steam library folder the game and the dedicated server are
installed in, e.g. `C:\Program Files (x86)\Steam`. See `MP-TEST-SETUP.md`. Run the `.\scripts\...` commands from the
pz-tools folder.

| Role | Profile (`-cachedir`) | Account |
|---|---|---|
| Server | `C:\Development\PZ-Dev-Server-NoSteam` | |
| Client A | `C:\Development\PZ-Dev-NoSteam-A` | `admin`, debug mode |
| Client B | `C:\Development\PZ-Dev-NoSteam-B` | `tester2`, ordinary player, no debug mode |

Client B is a non-admin on purpose: it sees the game the way a normal player does (no admin powers, no debug menus).
For tests that need three players, add the optional client C: see [Third client](#third-client-optional).

Memory: each client takes 3 GB (`-Xmx3072m` from `ProjectZomboid64.json`) and the server 4 GB. Allow about 12 GB free.
Run the clients windowed at a low resolution, side by side.

## Shortcuts

One shortcut per client: each needs its own `-cachedir`, because two running games can't share a profile (they'd write
the same `console.txt`, options, and multiplayer cache).

Desktop → New → Shortcut, then fix **Start in** in the shortcut's Properties.

**Server**
- Target (fits the shortcut dialog's 259 characters only if your Steam library path and dev root are together at most
  33 characters long, so not with Steam's default `C:\Program Files (x86)\Steam`; otherwise use a launcher file, see
  [Long paths](MP-TEST-SETUP.md#long-paths-launcher-file) in `MP-TEST-SETUP.md`):
  ```
  "<Steam library>\steamapps\common\Project Zomboid Dedicated Server\jre64\bin\java.exe" -Ddebug -Dzomboid.steam=0 -Xmx4g -Djava.library.path=natives/ -cp java/;java/projectzomboid.jar zombie.network.GameServer -cachedir=C:\Development\PZ-Dev-Server-NoSteam
  ```
- Start in: `"<Steam library>\steamapps\common\Project Zomboid Dedicated Server"`
- The same as the Steam-mode server shortcut in `MP-TEST-SETUP.md`, except `-Dzomboid.steam=0` and the profile.
  Steam doesn't need to be running.

**Client A**
- Target:
  ```
  "<Steam library>\steamapps\common\ProjectZomboid\ProjectZomboid64.exe" -nosteam -debug -cachedir=C:\Development\PZ-Dev-NoSteam-A
  ```
- Start in: `"<Steam library>\steamapps\common\ProjectZomboid"`

**Client B** (no `-debug`)
- Target:
  ```
  "<Steam library>\steamapps\common\ProjectZomboid\ProjectZomboid64.exe" -nosteam -cachedir=C:\Development\PZ-Dev-NoSteam-B
  ```
- Start in: `"<Steam library>\steamapps\common\ProjectZomboid"`
- Why no `-debug`: a client started in debug mode may only join if its account's role has the `ConnectWithDebug`
  capability, which by default only moderators and admins have. Otherwise it gets "Debug connection is not allowed for
  non admin." (`ConnectToServerState.TestTCP`, build 42). Without debug mode, B has no Lua console or debug menu: run
  debug actions from A or the server console. B's errors still go to its `console.txt`.
- Making `tester2` a moderator (`setaccesslevel "tester2" "moderator"`) would let B use `-debug`, but then it's no
  longer testing as an ordinary player.

Start the clients from these shortcuts, not from Steam: Steam's Play button starts a Steam-mode game.

## One-time setup

1. **Deploy** the mods under test: `.\scripts\Deploy-PzMods.ps1 <repo> -NoSteam`. It writes to all three profiles above.
2. **Server first start.** Run the server shortcut. Set the admin password (twice), wait for `SERVER STARTED`, type
   `quit` and press Enter.
3. **Server settings.** In `C:\Development\PZ-Dev-Server-NoSteam\Server\servertest.ini`:
   ```ini
   Mods=<ModId>;<ModId>
   WorkshopItems=
   UPnP=false
   Open=true
   ```
   - `UPnP=false` is required: by default the server asks the router to forward its ports, which exposes it to the
     internet on any router with UPnP enabled.
   - `Open=true` lets any username join and creates the account on first login, so there's no second account to set up.
     It's safe only while the server can't be reached from outside your network: `UPnP=false`, no port forwarding,
     and a network you trust. Otherwise use `Open=false` and add the second account (step 4).
   - `Deploy-PzMods.ps1` keeps `Mods=` in step with what is deployed, but only once this file exists: if you deployed
     in step 1, deploy again now, or add the ids by hand. For a baseline of vanilla behavior, undeploy with `-Remove`
     (see [Each session](#each-session)), then deploy and restart the server.

   Set sandbox values in `servertest_SandboxVars.lua` the same way as in `MP-TEST-SETUP.md` (test values are in each mod's `TESTING.md`).
4. **Second account** (only with `Open=false`). Start the server and type (the console doesn't echo; type blind and
   press Enter):
   ```
   adduser "tester2" "<password>"
   ```
5. **Client options.** Start each client once so the game creates its profile, then quit. Run
   `.\scripts\Sync-PzOptions.ps1` to copy your play profile's options and key bindings into both. Then, in each client,
   set windowed mode and a small resolution: later syncs keep each profile's display mode and window size.

## Each session

1. After changing a mod: `.\scripts\Deploy-PzMods.ps1 <repo> -NoSteam`, then restart whatever was running (Lua loads
   at startup). Deploying adds the mod's ids to the server's `Mods=`. To test without it, such as reproducing the
   vanilla bug a mod fixes, run `.\scripts\Deploy-PzMods.ps1 <repo> -NoSteam -Remove`: it deletes the mod's copies
   from every non-Steam profile and takes its ids out of `Mods=`. Both change `Mods=` only while the server is
   stopped (a running server would write its old list back); otherwise they warn and leave it.
   They also turn the mod on or off in each closed client's own mod list, which only counts in the main menu and in single
   player: a client that joins a server loads the server's mods.
2. Start the server and wait for `SERVER STARTED`.
3. Start client A and client B. In each: Join → add server `127.0.0.1`, port `16261`. A logs in as `admin`, B as
   `tester2`.

Logs: `<profile>\console.txt` for each client, `C:\Development\PZ-Dev-Server-NoSteam\server-console.txt` for the server.

## Third client (optional)

For tests that need a viewer plus two other players, such as a crowd of players. Client C is another ordinary player:

| Role | Profile (`-cachedir`) | Account |
|---|---|---|
| Client C | `C:\Development\PZ-Dev-NoSteam-C` | `tester3`, ordinary player, no debug mode |

**Cost.** Three clients at 3 GB each plus the 4 GB server need about 13 GB, so allow about 16 GB free. CPU is the
bigger limit: every client runs the full game and renders its own window, and the server simulates the world too.
Keep all three windowed at a low resolution with low graphics settings and a frame rate cap, and close other heavy
apps. If the game stutters, the stutter can hide or fake timing bugs: run client C only for the tests that need it.

**Opt in by creating the profile folder.** `Deploy-PzMods.ps1 -NoSteam`, `Link-PzWorkshopMods.ps1`, and
`Sync-PzOptions.ps1` include client C only when `C:\Development\PZ-Dev-NoSteam-C` exists, so two-client setups are
unchanged. To stop using C, run `.\scripts\Link-PzWorkshopMods.ps1 -List` and `-Remove` any linked items first (see
Workshop mods below), then delete or rename the folder.

1. **Profile.** Create the folder, then deploy (the deploy lists `PZ-Dev-NoSteam-C` among its targets):
   ```powershell
   New-Item -ItemType Directory C:\Development\PZ-Dev-NoSteam-C
   ```
   ```powershell
   .\scripts\Deploy-PzMods.ps1 <repo> -NoSteam
   ```
   If you use Workshop mods, run `Link-PzWorkshopMods.ps1` again for them too.
2. **Shortcut** (no `-debug`, for the same reason as client B):
   - Target:
     ```
     "<Steam library>\steamapps\common\ProjectZomboid\ProjectZomboid64.exe" -nosteam -cachedir=C:\Development\PZ-Dev-NoSteam-C
     ```
   - Start in: `"<Steam library>\steamapps\common\ProjectZomboid"`
3. **Account** (only with `Open=false`; `Open=true` creates it on first login). In the server console:
   ```
   adduser "tester3" "<password>"
   ```
4. **Client options.** Start client C once and quit, then run `.\scripts\Sync-PzOptions.ps1` and set windowed mode and a
   small resolution in C, as for A and B.

Each session: start client C after A and B and join `127.0.0.1`, port `16261`, as `tester3`. Its log is
`C:\Development\PZ-Dev-NoSteam-C\console.txt`.

Which client is the viewer matters: staff clients get every player's updates (see below), so for tests about what an
ordinary player sees, make B or C the viewer and use the other two as the crowd.

## Workshop mods (compatibility testing)

The non-Steam game and server can't download Workshop items. Subscribe in Steam and let it download them, then:

```powershell
.\scripts\Link-PzWorkshopMods.ps1 <item id>, <item id> -DryRun
```
```powershell
.\scripts\Link-PzWorkshopMods.ps1 <item id>, <item id>
```

This puts a directory junction to Steam's download at `<profile>\mods\<folder>` in every non-Steam profile (client
C's too, if it exists), under the folder name the item uses: no extra disk space, and all of them load the same files.
It also adds the mod ids to `Mods=` in the server's `servertest.ini`, and `-Remove` takes them out, the same way
`Deploy-PzMods.ps1` does: only while the server is stopped and the file exists (`-SkipModsLine` leaves it alone).
Both also turn the mods on or off in each closed client's own mod list, for the main menu and single player. The
ids come from each mod's `mod.info`, not the folder name: Total Immersive Chat System's folder is
`TotalImmersiveChatSystem` but its id is `TICS`. `-List` shows each folder with its id, and `-ModId`
takes either. A mod id that a folder still in the profile has, such as your dev copy, keeps its entry. Map mods
still need their map folders in `Map=` by hand. The item id is the number in the item's Steam URL.

- **Steam updates** reach every profile at once, also mid-session. Don't let Steam update mods while testing.
- **Unsubscribing** deletes Steam's files and leaves broken links. `.\scripts\Link-PzWorkshopMods.ps1 -List` shows them;
  `-Remove <item id>` takes the links out.
- **Copies instead:** `-Copy` copies the mods (and later runs re-mirror them). Use it to pin a version, or if a mod
  misbehaves when linked: linking is untested in game so far.
- **Your own mods** keep coming from `Deploy-PzMods.ps1 -NoSteam`. To compare your dev copy with your published Workshop
  version, link the Workshop one, test, then `-Remove` it and deploy again. Deploy refuses to write through a link, so it
  can't overwrite Steam's files.
- **Deleting a profile:** run `-Remove` (or `-List` and `cmd /c rmdir` each link) first. Explorer and `rmdir` delete
  only the link, but not every tool does.

## Useful server console commands

- `teleportto "admin" 10000,10000,0` / `teleport "admin" "tester2"`: move a player away and back.
- `invisibleplayer "admin" -true` / `-false`: hide a player from ordinary players (`/invisible` toggles it from the
  admin's own chat).
- `adduser "<name>" "<password>"`: add a whitelisted account.
- `quit`: save and stop.

**Staff clients get everyone's updates.** A client whose role ranks above a player's (or is admin) gets that player's
movement updates every 2 s from anywhere on the map. An ordinary player only gets updates from players in its loaded
area and visible to it. So anything that depends on a player going out of range, invisible, or timing out (5 s without
updates) only happens on an ordinary player's client: make client B the viewer for those tests.

To simulate a lag spike, freeze the **viewer**, the client that should lose sight of the others:
`.\scripts\Suspend-PzClient.ps1 B` freezes client B for 7 s (`-Seconds` to change it), then resumes it, also on Ctrl+C.
- **Freezing the other player doesn't work.** Once a player has sent nothing for 2 s, the server sends their last
  state to everyone near them every second (`sendSilentPlayersLimiter` in `GameServer.main`, build 42), so nobody times
  them out, however long they stay frozen.
- **A frozen viewer** hears nothing. When it resumes, it drops every remote player it hasn't heard from for over 5 s,
  and builds a new object for each from their next update. On screen, the players flicker.
- **The window is narrow**, so time it with the script rather than by hand: under about 6 s nothing times out, and over
  about 10 s the server drops the frozen client's connection (RakNet's timeout, in native code; inferred from logs).

By hand: Resource Monitor → CPU → right-click its `ProjectZomboid64.exe` → Suspend process, then Resume. All clients have the same process name: find the PID in Task Manager → Details with the
Command line column on (right-click a column header → Select columns); it shows the profile.
