# Two multiplayer clients on one PC

For testing anything that needs two players without a second person. Both clients and the server run **without Steam**:
Steam allows one game session per account, and a Steam-mode server doesn't accept non-Steam clients.

Non-Steam mode reads mods from `<profile>\mods\<ModId>` and ignores `<profile>\Workshop`. That's why it uses its own
profiles, separate from the Steam dev profiles (`PZ-Dev`, `PZ-Dev-Server`), so no profile holds a mod in both places.

| Role | Profile (`-cachedir`) | Account |
|---|---|---|
| Server | `C:\Development\PZ-Dev-Server-NoSteam` | |
| Client A | `C:\Development\PZ-Dev-NoSteam-A` | `admin`, debug mode |
| Client B | `C:\Development\PZ-Dev-NoSteam-B` | `tester2`, ordinary player, no debug mode |

Client B is a non-admin on purpose: it sees the game the way a normal player does (no admin powers, no debug menus).

Memory: each client takes 3 GB (`-Xmx3072m` from `ProjectZomboid64.json`) and the server 4 GB. Allow about 12 GB free.
Run the clients windowed at a low resolution, side by side.

## Shortcuts

One shortcut per client: each needs its own `-cachedir`, because two running games can't share a profile (they'd write
the same `console.txt`, options and multiplayer cache).

Desktop → New → Shortcut, then fix **Start in** in the shortcut's Properties.

**Server**
- Target (254 characters; the limit is 259):
  ```
  "C:\Games\Steam\steamapps\common\Project Zomboid Dedicated Server\jre64\bin\java.exe" -Ddebug -Dzomboid.steam=0 -Xmx4g -Djava.library.path=natives/ -cp java/;java/projectzomboid.jar zombie.network.GameServer -cachedir=C:\Development\PZ-Dev-Server-NoSteam
  ```
- Start in: `"C:\Games\Steam\steamapps\common\Project Zomboid Dedicated Server"`
- The same as the Steam-mode server shortcut in `MP-TEST-SETUP.md`, except `-Dzomboid.steam=0` and the profile.
  Steam doesn't need to be running.

**Client A**
- Target:
  ```
  "C:\Games\Steam\steamapps\common\ProjectZomboid\ProjectZomboid64.exe" -nosteam -debug -cachedir=C:\Development\PZ-Dev-NoSteam-A
  ```
- Start in: `"C:\Games\Steam\steamapps\common\ProjectZomboid"`

**Client B** (no `-debug`)
- Target:
  ```
  "C:\Games\Steam\steamapps\common\ProjectZomboid\ProjectZomboid64.exe" -nosteam -cachedir=C:\Development\PZ-Dev-NoSteam-B
  ```
- Start in: `"C:\Games\Steam\steamapps\common\ProjectZomboid"`
- Why no `-debug`: a client started in debug mode may only join if its account's role has the `ConnectWithDebug`
  capability, which by default only moderators and admins have. Otherwise it gets "Debug connection is not allowed for
  non admin." (`ConnectToServerState.TestTCP`, build 42). Without debug mode, B has no Lua console or debug menu: run
  debug actions from A or the server console. B's errors still go to its `console.txt`.
- Making `tester2` a moderator (`setaccesslevel "tester2" "moderator"`) would let B use `-debug`, but then it's no
  longer testing as an ordinary player.

Start the clients from these shortcuts, not from Steam: Steam's Play button starts a Steam-mode game.

## One-time setup

1. **Deploy** the mods under test: `.\Deploy-PzMods.ps1 <repo> -NoSteam`. It writes to all three profiles above.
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
   - Leave `Mods=` empty first to get a baseline of vanilla behavior, then add the mod and restart the server.

   Set sandbox values in `servertest_SandboxVars.lua` the same way as in `MP-TEST-SETUP.md` (test values are in each mod's `TESTING.md`).
4. **Second account** (only with `Open=false`). Start the server and type (the console doesn't echo; type blind and
   press Enter):
   ```
   adduser "tester2" "<password>"
   ```
5. **Client options.** Start each client once so the game creates its profile, then quit. Run
   `.\Sync-PzOptions.ps1` to copy your play profile's options and key bindings into both. Then, in each client, set
   windowed mode and a small resolution: later syncs keep each profile's display mode and window size.

## Each session

1. After changing a mod: `.\Deploy-PzMods.ps1 <repo> -NoSteam`, then restart whatever was running (Lua loads at startup).
2. Start the server and wait for `SERVER STARTED`.
3. Start client A and client B. In each: Join → add server `127.0.0.1`, port `16261`. A logs in as `admin`, B as
   `tester2`.

Logs: `<profile>\console.txt` for each client, `C:\Development\PZ-Dev-Server-NoSteam\server-console.txt` for the server.

## Workshop mods (compatibility testing)

The non-Steam game and server can't download Workshop items. Subscribe in Steam and let it download them, then:

```powershell
.\Link-PzWorkshopMods.ps1 <item id>, <item id> -DryRun
```
```powershell
.\Link-PzWorkshopMods.ps1 <item id>, <item id>
```

This puts a directory junction to Steam's download at `<profile>\mods\<ModId>` in all three non-Steam profiles: no extra
disk space, and all three load the same files. Then add the mod ids to `Mods=` (and map folders to `Map=`) in the server's
`servertest.ini`. The item id is the number in the item's Steam URL.

- **Steam updates** reach all three profiles at once, also mid-session. Don't let Steam update mods while testing.
- **Unsubscribing** deletes Steam's files and leaves broken links. `.\Link-PzWorkshopMods.ps1 -List` shows them;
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
area and visible to it. So anything that depends on a player going out of range, invisible or timing out (5 s without
updates) only happens on an ordinary player's client: make client B the viewer for those tests.

To simulate a lag spike on one client, suspend its process: Resource Monitor → CPU → right-click its
`ProjectZomboid64.exe` → Suspend process, then Resume. Both clients have the same process name: find B's PID in Task
Manager → Details with the Command line column on (right-click a column header → Select columns); it shows the profile.
