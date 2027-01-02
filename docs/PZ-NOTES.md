# Project Zomboid modding notes

Notes for developing Project Zomboid mods with the pz-tools scripts: how the repos and dev profiles are laid out, how to
read the game's Java code, how to avoid false problems from the Lua language server, how the game behaves where mods
meet it, tips that speed up testing, and in-game quirks that cost time to learn. Add a note when something about the
game, tooling, or workflow is non-obvious and cost time to learn.

They work whether you read them yourself or load them into an AI assistant: [For assistants](#for-assistants) says how
an assistant should use them. My own rules for my mods are in [House rules](#house-rules-fungusfriend) at the end; if
you copy these notes, replace that section with your own or delete it.

`C:\Development` in these notes and the other docs stands for the dev root: the folder where the dev game and server
profiles and the bytecode dumps are kept. It's the default; see the Layout section to use another folder. Paths like
`scripts\...` and `docs\...` are inside pz-tools.

## Layout
- Each mod is its own repo next to `pz-tools`, e.g. `project-zomboid\<ModName>\`. `scripts\Deploy-PzMods.ps1` looks for
  mods in the folder above pz-tools (`-ReposRoot` to change it). The README's Setup section shows the whole layout.
- Repo root matches the Workshop item layout: `Contents\mods\<ModId>\...`, `workshop.txt`, `preview.png`. Only
  `Contents\` ships to players.
- Each mod's in-game test cases, sandbox test values, and results table go in its own `TESTING.md`. General multiplayer
  setup and test practice stay in `docs\MP-TEST-SETUP.md` (and `docs\MP-TWO-CLIENTS.md`). For the layout, see
  [Test cases in TESTING.md](#test-cases-in-testingmd).
- Offline tests go in the mod's `tests\` folder, run by `tests\run-tests.ps1` (LuaJIT, every `test_*.lua`). Any check
  that can run outside the game and could catch a bug belongs there, also for code that calls the game: stub the game
  API. Don't leave such checks in scratch files. Stubs only show what the mod does with what the game returns, not
  that the game returns it, so the in-game cases in `TESTING.md` are still needed.
- Workshop page: the `description=` lines of the mod's `workshop.txt`, written and maintained per
  `docs\WORKSHOP-PAGE.md`. Read it before writing or updating a page. Uploading from the game overwrites the Steam
  page with `workshop.txt`, so never edit the page on Steam only.
- Code ported from the game (decompiled Java or vanilla Lua) is The Indie Stone's, so it isn't yours to license,
  whatever license the rest of the mod has. Keep it in its own file, headed as The Indie Stone's code, so it's clear
  which code the mod's license covers.
- Deploy with `scripts\Deploy-PzMods.ps1 <ModName>`, where `<ModName>` is a mod id from a `mod.info` (case matters),
  looked up first, or a repo folder name (`ChatBubbleFix` or `chat-bubble-fix`). It copies into the dev game profile
  (`C:\Development\PZ-Dev`) and the dev dedicated server profile (`C:\Development\PZ-Dev-Server`), never the play
  profile. `-CacheDir` picks one. `-Remove` undeploys: it deletes only the folders a deploy of that mod writes, e.g. to
  repro a vanilla bug. Both also add the mod's ids to, or take them out of, `Mods=` in the dev servers'
  `Server\servertest.ini`, but only while that server is stopped: a running server writes its ini back from memory.
  In the dev client profiles they write to (the non-Steam clients too), they turn the mods on or off for new single
  player games (`mods\default.txt`), while that client is closed. `-SkipModsLine` leaves both lists.
- Dev folders (profiles, bytecode dump) all sit under one dev root, `C:\Development` by default. To move them, move the
  folders, then set the user environment variable `PZ_DEV_ROOT` (or change the default in `scripts\PzPaths.ps1`) and
  fix the `-cachedir` paths in the launch shortcuts. Scripts stop with an error if the root doesn't exist. Docs show
  the default paths.
- Dedicated server: debug mode is the JVM property `-Ddebug`, not a game argument, and `StartServer64.bat` forwards only
  two arguments, so launch `java.exe` directly. See `docs\MP-TEST-SETUP.md` for the shortcut.
- Two players on one PC: run the server and both clients without Steam (`-Dzomboid.steam=0` / `-nosteam`). See
  `docs\MP-TWO-CLIENTS.md`. Non-Steam mode loads mods only from the folders in `<profile>\mods\`, never
  `<profile>\Workshop`, so deploy with `scripts\Deploy-PzMods.ps1 <ModName> -NoSteam`, which targets separate non-Steam profiles. Workshop
  mods for those profiles: `scripts\Link-PzWorkshopMods.ps1 <item id>` (junctions to Steam's download; `-Copy` to
  copy). Like a deploy, it adds the mods' ids to the non-Steam server's `Mods=` (`-Remove` takes them out) while that
  server is stopped, and turns the mods on (or off) for new single player games in each closed non-Steam client.
- Data from the game's scripts without playing: a dedicated server loads every mod's scripts and its `shared` and
  `server` Lua, then fires `OnGameBoot`, all before it loads a world or opens its ports (`GameServer.main` and
  `doMinimumInit`, build 27379912). It only checksums `client` Lua. So a mod can write a file from `OnGameBoot` and the
  server can be stopped right after. The profile for that is `C:\Development\PZ-Dev-Dump-NoSteam`. No deploy writes to
  it by default: use `scripts\Deploy-PzMods.ps1 <ModName> -NoSteam -CacheDir C:\Development\PZ-Dev-Dump-NoSteam`. Set
  `UPnP=false` in its ini before the first start, since the server asks the router to forward ports before that
  point. Example: [`item-personalization`](https://github.com/Fungusfriend/item-personalization)
  `tests\Dump-Items.ps1`.

## Test cases in TESTING.md
Each case is its own section with numbered steps, not a table cell: long text in a cell has no line breaks, so it's
hard to read and to review. Example: [`chat-bubble-fix`](https://github.com/Fungusfriend/chat-bubble-fix)
`TESTING.md`.

```markdown
## In-game cases

| # | Case | Last run | Last result |
|---|---|---|---|
| 1 | [Bubble after a timeout](#case-1-bubble-after-a-timeout) | 2026-12-20 | pass |

### Case 1: Bubble after a timeout

What the case checks and why, if the name doesn't say it.

**Setup:** mods, settings, and state needed before step 1.

1. One action per step. What should happen right after it, if that matters.
2. The next action.

**Pass:** what you see if it works.

**Results:**

- **2026-12-20, pass** (42.23.0): what was run and seen.

## Results

| Build | Date | Case | Result |
|---|---|---|---|
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 1 | pass |
```

- **Index table:** number, linked name, last run, and last result, plus a short column the mod needs, such as Mode or
  Clients. No steps in it. Cases in groups get an index table per group.
- **Last result:** how the last run went, in the same words as the Results table, such as `pass`, `fail`,
  `partial pass` (only part of the case was run, and that part passed), or `inconclusive`. Last run and last result are
  both empty until the case is run, and are cleared when the case or the mod changes so that it has to be run again.
- **Case parts:** leave out those a case doesn't need, and add **Repro** (what the bug looks like without the fix),
  **Known limit**, or **If it fails** where they help. Put console commands in a code block in their step.
- **Results:** the table has one short row per run and case, oldest first, plus a column such as Server type if the mod
  needs it. Everything else about a run goes in the case's own **Results** list.
- **Case numbers never change**, since results, `DECISIONS.md`, and code comments refer to them. Letters such as `S4`
  are fine. A new case gets the next number.
- **Converting an older `TESTING.md`:** do it in a pull request of its own. Keep the case numbers and the wording of
  past results, and check that no command, setting, or log line got lost.

## Modding policy
Mods must follow The Indie Stone's [Modding Policy](https://projectzomboid.com/blog/modding-policy/) (last updated
04/10/2022) and the PZ [Terms and Conditions](https://projectzomboid.com/blog/support/terms-conditions/) (last updated
6 October 2022) it sits under, and for Workshop items Valve's Mod Content Usage Policy and Steam Subscriber Agreement.
The Indie Stone (TIS) can change them without notice, so re-check before a release. This is a summary of the rules that
come up when making mods, not legal advice; where it differs from the pages, the pages win.
- **Never:** harm users' devices, remove or bypass the login system, or let anyone play PZ (or unreleased content)
  without buying it. No cheats, exploits, or griefing tools. No offensive, harassing, discriminatory, sexual, or
  privacy-invading content. No overt political messaging (TIS may remove it).
- **Not "Official":** never call a mod official or make it look like TIS made it: not in its name, Workshop page,
  preview image, or in-game text.
- **No paywalls:** donations are fine, but no donor-only mods or donor-only content or bonuses in a mod. Mods and mod
  content can't be sold. Commissioned mods are fine if the result isn't sold. Servers may charge for access, but not for
  items, mods, or gameplay made only for that server.
- **Third-party material:** anything you didn't make (code, art, sounds, models, from another mod or anywhere else)
  needs its author's permission first, and credit in the `workshop.txt` description. A free download isn't free to
  reuse. Changing other people's Workshop mods is fine for personal use; uploading the result needs the owner's
  permission. Leaving out credit, even with the author's OK, can get the mod delisted if they later complain.
- **No hidden content:** an update that adds content or messages that aren't obvious in the mod must say so on the
  Workshop page, or show visible attribution of where it came from and who made it.
- **Licence to TIS:** you keep ownership of the mod. Uploading grants TIS a non-exclusive, permanent, irrevocable,
  sub-licensable, royalty-free licence to use, change, copy, and distribute the mod, and build on it, in connection
  with PZ, and states that you have the rights to everything in it. That licence is separate from the mod's own
  license (dual licensing): TIS doesn't need the GPL to put the mod's code in the game, and the GPL release stays
  valid for everyone else. You can only grant it for what you own, so code or assets from contributors need their
  agreement to that licence too, not only to your mod's license, and code taken from other GPL projects needs its
  author's OK. TIS says, as policy, that it adds a mod's code to the game only after a signed agreement with the
  author.
- **Code ported from the game:** the T&C let you change and distribute the game's files and contents in any way, as
  long as that doesn't make PZ available to play or download ("this includes making it available open source") and
  isn't for cheating, exploits, griefing, or malice. So a mod can ship a port of game code. But your licence is personal
  and non-transferable and TIS keeps every other right, so you can't license their code to anyone: keep it out of your
  mod's license (see Layout), port only what the mod needs, and never publish whole classes or the bytecode dump. The
  "open source" limit is about making the game itself available: a ported function in a file kept out of the mod's
  open-source license doesn't do that.
- **Game assets outside mods:** using PZ art, music, or other assets in other creative works must be non-commercial,
  promote PZ or TIS, and carry the attribution wording given in the T&C (section 2.2). Mods themselves come under the
  Modding Policy instead.
- **Modpacks:** a public or unlisted pack needs explicit permission from every included mod's author (no answer means
  no) and a full list in its description; a Workshop Collection avoids this. Private packs must never be downloadable.
- **Abandoned mods:** before reuploading or continuing someone else's abandoned or broken mod: tell the PZ Steam
  moderators (or info@theindiestone.com), try every way to reach the author, respect any instructions they left
  against reuploads, and give them full credit.
- **Be lovely:** stay respectful to players and other modders on Workshop pages and in comments.

## Reading the game's Java code
- Use `scripts\Dump-PzBytecode.ps1` to check what Java classes, methods, and fields exist before writing Lua that calls
  them. Don't guess Java API names from memory: they change between builds.
- Quick lookup: `.\scripts\Dump-PzBytecode.ps1 -Class IsoPlayer -SignaturesOnly` prints one class to the console
  (partial names like `IsoGameCharacter.Location` work). Drop `-SignaturesOnly` to see method bytecode.
- Full dump: `.\scripts\Dump-PzBytecode.ps1` writes every `zombie.*` class to
  `C:\Development\PZ-Bytecode\build-<Steam build id>\`, one `.txt` per class plus `_index.txt` (one declaration per
  line). Search that folder instead of re-dumping; check `_dump-info.txt` for the build id, and re-run after a game
  update (old builds stay for diffing).
- What an update changed: `.\scripts\Compare-PzBytecode.ps1 -Class IsoPlayer` lists the methods and fields added,
  removed, or changed between the two newest dumps; `-Method <name>` prints that method's bytecode diff, `-All`
  every changed class. A plain `git diff` of two dumps shows nearly every class as changed, because line numbers and
  offsets move; the script ignores those.
- Build 42 marks Lua-exposed classes with `@zombie.UsedFromLua`; search the dump for it to see what Lua can reach.
- The dump is the game's code: never commit it to a mod repo or publish it.
- No JDK is needed: `scripts\PzJavap.cs` is compiled by Windows PowerShell 5.1, so edits to it must stay C# 5 (no
  `$""`, `?.`, `=>` members, `out var`). Start a new PowerShell process to pick up edits.

## Lua language server in VS Code
The Lua extension (`sumneko.lua`) doesn't know the game's API. It takes a mod's test stubs for the game's definitions,
so it reports problems that aren't there. Write mod code and tests as below from the start, so that what's left in the
Problems panel is worth reading. Checked with version 3.19.4.

- **List the game's globals in `.luarc.json`** (else `undefined-global`). Each mod repo has one at its root, with
  `runtime.version` set to Lua 5.1, which the game's Kahlua is based on, and every game global the mod and its tests
  use, sorted ignoring case. Add a global in the same change as the code that first uses it. Check that it exists in
  vanilla Lua or the bytecode dump first: a listed name is never reported again, typos included. Another mod's global
  that yours checks for goes here too. The server reads the file only when the mod's repo is a workspace root in VS
  Code, not when only the folder that holds the repos is open.

  ```json
  {
      "runtime.version": "Lua 5.1",
      "diagnostics.globals": [
          "Events",
          "getText",
          "ISToolTipInv"
      ]
  }
  ```

- **Give test stubs the game's parameters** (else `redundant-parameter`), also those the stub ignores, with the names
  and order from vanilla Lua or the bytecode dump. Use `...` where the game takes a varying number.

  ```lua
  getText = function(key, ...) return key end         -- not function(key)
  function PZAPI.ModOptions:create(modOptionsID, name) -- not create()
  ```

- **Mark each deliberate override** (else `duplicate-set-field`): put this line directly above every place the mod
  replaces a vanilla function, in either form (`function ISFoo:bar()` or `ISFoo.bar = function`). It clears the
  warning on the test's stub of that function too.

  ```lua
  local previousRender = ISToolTipInv.render

  ---@diagnostic disable-next-line: duplicate-set-field
  function ISToolTipInv:render()
  ```

- **Don't assign the same stub again to change what it returns** (`duplicate-set-field`). Have it return a local, and
  change the local: `local limit = 10`, `S.snackLimit = function() return limit end`, then `limit = 5`.
- **Say so when a stub returns less than the game does** (else `undefined-field` or `need-check-nil` where the result
  is used). The server takes `getPlayer = function() return nil end` to mean that it's always nil. Put `---@return any`
  above it, or `---@return table` when it returns a table the server reads too narrowly.
- **Start a local that another function fills with `{}` or a type** (else `need-check-nil` and `undefined-field`). After
  `local button = nil`, the server doesn't see the function that sets it. Use `local button = {}`, or put
  `---@type any` above it where the code has to tell nil apart.
- **Handle a nil the server can't rule out**, if that costs nothing: `return cache and cache[key]` after a call that
  builds `cache`. If it can't be nil, silence that line and say why:
  `---@diagnostic disable-next-line: need-check-nil -- buildIconMap sets it`.
- **Silence one line and one code at a time.** Don't turn a check off for a file or in `.luarc.json`, and don't leave
  `tests\` out of the workspace: both hide real mistakes. Read a warning before silencing it: a real one gets fixed.

To list a repo's problems without opening VS Code, run this in the folder that holds the repos:

```powershell
$server = Get-Item "$HOME\.vscode\extensions\sumneko.lua-*\server\bin\lua-language-server.exe" | Sort-Object LastWriteTime | Select-Object -Last 1
& $server --check=<repo folder> --checklevel=Warning
```

## Game behavior
How the game works where it matters for designing a mod, or for explaining how a mod changes vanilla. Each note names
the build it was checked against: re-check it after a game update.

- **Multiplayer clients only run the mods in the server's mod list.** A player can't add a Workshop mod the server
  doesn't have, so a mod whose code is all client side still goes in the server's `Mods=` and `WorkshopItems=`. Test
  it that way, and don't call it a per-player install on its Workshop page.
- **Lua load order** (`LuaManager.LoadDirBase`, `ZomboidFileSystem.loadMods`, build 26486631): in each Lua folder
  (`shared`, `client`, ...), the game's own files load first, sorted by path. Then each mod in mod list order
  (`Mods=` on a server), with the mods in its `require=` loaded just before it; a mod's files are sorted by path,
  ignoring case. So when two mods wrap the same vanilla function, the one later in `Mods=` wraps the other's version.
  `Deploy-PzMods.ps1` and `Link-PzWorkshopMods.ps1` add new ids at the end of `Mods=`: set the order by hand when it
  matters (`-SkipModsLine`).
- **`loadModBefore=` and `loadModAfter=` in `mod.info` don't change the load order** (`ChooseGameInfo.readModInfoAux`
  and `ChooseGameInfo$Mod`, `ModLoadOrderPanel.lua` and `ModOrderListBox.lua`, build 27379912). The game reads them,
  then never uses them when loading: only the client's Mods screen does, in its load order panel. There, a mod out of
  the order they ask for is drawn orange, and the Auto-sort button sorts by them (and `require=`). Accepting the panel
  saves that order for the client's own mod list (single player). A server's `Mods=` is never reordered, so in
  multiplayer only the order written there counts. Use them as a hint for players, and don't rely on them where
  order matters: make the code work in either order, or say the order on the Workshop page.
- **Single player: each save has its own mod list** (`ActiveModsFile`, `ZomboidFileSystem.loadMods`, `MainScreen.lua`, and
  `ModSelectorModel.lua`, build 27379912). `<profile>\mods\default.txt` holds the mods turned on in the main menu's Mods
  screen, and a new game starts with those. A save keeps its own in `mods.txt` in its folder, and loads with that list.
  So turning a mod on, or deploying it, doesn't add it to an existing save: change the save's mods from the Load screen.
  The game reads `default.txt` when it starts and when a game exits to the main menu, and writes it when the Mods
  screen's changes are accepted. A client that joins a server loads the server's mods instead.
- **`Mods=` takes the `mod.info` id, not the folder name** (`ZomboidFileSystem.searchForModInfo`,
  `ChooseGameInfo.readModInfoAux`, `ZomboidFileSystem.getModVersionDirName`, build 26486631). The game reads each mod
  folder's `mod.info` and maps its `id=` to the folder, and looks up each `Mods=` entry by that id. A mod's folder
  name can differ: Total Immersive Chat System's is `TotalImmersiveChatSystem`, its id `TICS`. A `Mods=` entry with
  the folder name doesn't load the mod. The game reads `mod.info` from the newest version folder (`42`, `42.13`, ...)
  not newer than itself, else from `common\`; Build 42 ignores a top-level `mod.info`. Since 42.23 game versions have
  a patch number (`42.23.0`), but a version folder's name is read as major.minor only: a third number is ignored. The
  `id=` line must start the line; it's trimmed, and a later one wins (rechecked in build 27379912). An old id listed
  in another mod's `renamedFromId=` also finds that mod (see below). `Link-PzWorkshopMods.ps1` and
  `Deploy-PzMods.ps1` put the id in `Mods=`.
- **Mod ids are case-sensitive** (`ChooseGameInfo.getModDetails`, `ZomboidFileSystem.getModDir`, `searchForModInfo`, and
  `loadModAndRequired`, build 26486631). The game maps each `mod.info` `id=` to its folder in a `HashMap`, and looks up
  each `Mods=` entry, and each `require=` id, as written. So `mymod` in `Mods=` doesn't load a mod with `id=MyMod`: the
  console logs `required mod "mymod" not found` (the same line as for any mod it can't find), and a server drops the
  entry from its mod list. Two mods whose ids differ only in case are two mods. The one id compared ignoring case is
  `examplemod`, which the game refuses to load in any case. pz-tools' scripts match ids the same way:
  `Deploy-PzMods.ps1 -Mod` and `Link-PzWorkshopMods.ps1 -ModId` match an id only in its own case (a folder name in any
  case, as Windows does), and both add and remove `Mods=` entries only in the id's own case.
- **Mod ids should fit ModStorage's format** (`ChooseGameInfo.describeModIdProblem` and `readModInfoAux`, build
  27379912). Since 42.23, `getModStorage()` gives each mod an object that reads and writes files in a folder named
  after its id. So the id must start with A-Z, a-z, or 0-9, and use only those plus `_`, `.` and `-` as separators,
  one at a time (`My_Mod.v2` is fine, `My__Mod` and `My Mod` aren't). A mod whose id doesn't fit still loads, but the
  console logs `broken modid "<id>" in <mod.info path>: <what to change>. Until then this mod cannot use mod storage`,
  and ModStorage is off for that mod. To fix it, change the id and keep the old one in `renamedFromId=` (next note).
- **`renamedFromId=` in `mod.info` keeps a renamed mod working under its old id** (`ChooseGameInfo.readModInfoAux`,
  `readModInfo`, `getModDetails`, `getRenamedFromIds`; `ModStorage.renamedFromRoots`; new in 42.23, build
  27379912). An optional field, for a mod whose id had to change, such as to fit the format above. Each
  `renamedFromId=<old id>` line names one earlier id; it must start the line, it's trimmed, an empty one is ignored,
  and a mod can list several. When the game finds no mod with an id it's asked for (a `Mods=` entry, another mod's
  `require=`), it looks the id up among the old ids, logs `mod id "<old>" was renamed to "<new>", using the new id`,
  and loads the renamed mod. The lookup is case-sensitive, like ids. If two mods claim the same old id, the first one
  the game reads wins. ModStorage also falls back to the folders of the mod's old ids (each one that fits the format
  and still leads to this mod), so data stored under the old id carries over.
- **A mod id found in more than one folder loads from the first** (`ZomboidFileSystem.getAllModFolders`,
  `ChooseGameInfo.getModDetails` and `readModInfo`, build 26486631). In Steam mode the game looks in this order:
  `<cachedir>\Workshop\<folder>\Contents\mods` (the upload staging folder, where `Deploy-PzMods.ps1` deploys), then the
  Workshop items Steam has downloaded (`steamapps\workshop\content\108600\<item id>\mods`; a dedicated server keeps its
  own under its install folder), then `<cachedir>\mods`. So a dev deploy hides the Workshop download of the same mod,
  also on a server that has the item in `WorkshopItems=` and downloads it at startup. To test what players get,
  undeploy first: `scripts\Deploy-PzMods.ps1 <ModName> -Remove -SkipModsLine` (`-CacheDir` for one profile). The
  client's `-modfolders` launch option changes the order (default `workshop,steam,mods`); the dedicated server doesn't
  read it. The console's `loading <id>` line has no path; for a mod without its own animations, the paths in the
  `NoSuchFileException ... AnimSets` lines after it (see [gotchas](#in-game-testing-gotchas)) show which copy loaded.
- **A removed or renamed sandbox option is dropped without warning, and its value is lost**
  (`SandboxOptions.readLuaFile` and `load(ByteBuffer)`, `GameServer` startup, `GameWindow.save`, build 27379912). Only
  options the loaded mods still define are read; a value for any other is skipped, never fatal (only a Lua error in
  the file stops the server). A dedicated server runs `Server\<name>_SandboxVars.lua`, reads each known option from
  it, logs nothing about the rest, then writes the file back at once with only the known options, so the admin's old
  values are gone from it after the first start (confirmed on a dev server, December 22, 2026). In single player, a
  save's `map_sand.bin` logs `ERROR unknown SandboxOption "<Mod>.<Option>"` for each one when the world loads, and the
  next world save rewrites it without them (from the bytecode, not seen in game). The dev servers' saves have no
  `map_sand.bin`, and their logs have no such line, so don't expect it on a dedicated server. So removing or renaming
  an option can't crash a server, but the server's setting for it silently stops applying and is deleted, which is why
  the house rules make it a MAJOR version.
- **Multiplayer: the server only runs timed actions whose class derives from `ISBaseTimedAction`**
  (`NetTimedAction.set` and `parse`, `LuaManager.getLuaClassDerivedFrom`, build 27379912). A client sends a timed
  action as its `Type` and its fields, and the server rebuilds it by calling `<Type>.new` with those fields. Since
  42.23 the server first looks `Type` up as a global table, and follows its `SuperType` links (at most 32) to the
  global `ISBaseTimedAction`. If the name isn't a valid Lua identifier, isn't a global table, or doesn't lead there,
  the server doesn't build the action. `ISBaseObject:derive("Name")` sets both `Type` and `SuperType`, so an action
  made with `MyAction = ISBaseTimedAction:derive("MyAction")`, or derived from a vanilla action
  (`ISEatFoodAction:derive("MyTaste")`), passes, as long as it's stored in a global of the same name as its `Type`.
  A local class, one stored under another name, or one built by hand with `setmetatable` without `SuperType` is
  dropped. Before 42.23 any global table with a `new` function was accepted.
- **Multiplayer: `item:syncItemFields()` doesn't tell the other side that a custom name or the last mod data is gone**
  (`SyncItemFieldsPacket.setData`, `write`, `processServer`, and `processClient`, `InventoryItem.hasModData`, build
  27379912). It's how vanilla's Rename reaches the server, and works the same from server to client.
  - Name: the packet always carries the custom-name flag, but the name only while the flag is on. After
    `item:setName(default)` and `item:setCustomName(false)`, the server clears its flag and keeps the old name, which
    comes back once the item is moved to a container (seen in game). To put a default name back, call `setName`,
    `setCustomName(true)`, and `syncItemFields()`, then `setCustomName(false)` and `syncItemFields()` again.
  - Mod data: the packet carries all of it, and the other side replaces its own with it. But it's left out when
    `hasModData()` is false, which includes an empty table. So setting the only key to nil never arrives, and the other
    side keeps it. Set the key to `false` instead.
  - Example: [`item-personalization`](https://github.com/Fungusfriend/item-personalization) `Core.lua`
    (`clearCustomName` and `forgetName`).
- **Walking doesn't cancel eating or drinking.** You can walk while doing either. Esc cancels the action.
- **Multiplayer: remote players time out after 5 s** (`GameClient.timeoutRemotePlayers`,
  `GameServer.sendSilentPlayersLimiter`, build 26486631). A client drops a remote player it hasn't had an update for in
  over 5 s, and builds a new player object when updates come back, so anything still holding the old object holds a
  stale one. The server keeps sending a silent player's last state to everyone near them every second, so a player
  whose own game freezes never times out elsewhere; a client whose game freezes drops every remote player when it
  resumes. The server drops a connection that's been silent for about 10 s.
- **Chat bubbles garble with distance, buildings, and floors** (`ChatElement.addChatLine` and `getScrambleValue`,
  `ZomboidRadio.scrambleString`, build 26486631). Each viewer's client decides when it draws the bubble. The chat
  window line and your own bubbles are never garbled.
  - Range: the bubble's base range (say 30 tiles, shout 60) times a modifier, 1 when both players are outdoors. Under
    60% of the range the line is clear; from 60% to 100% it's garbled, from 20% of its words up to nearly all; at the
    range or beyond there's no bubble. Distance is a straight line. Outdoors, say is clear under 18 tiles and garbled
    to 30, shout clear under 36 and garbled to 60.
  - Modifier: same building and same room, ×2 and never garbled. Same building, different room, same floor, ×2.
    Different buildings, or one inside and one outside, ×0.5 and always at least 20% garbled. Each floor apart takes
    25% off the modifier and always garbles, so 4 floors apart shows no bubble.
  - "Inside" means the player's square belongs to a building (`getBuilding()`); rooms are compared with `getRoom()`.
    Walls, doors, and line of sight aren't checked.
  - Garbling drops each word with about that chance, a run of dropped words becomes one `...`, and `[...]` tags are
    kept. A garbled line is drawn gray instead of in the speaker's color. It's rolled again for each viewer and
    message.
  - The Deaf trait doesn't change player bubbles here: it hides radio and vehicle radio bubbles, and TV bubbles unless
    the player faces the TV.
  - A mod that draws a bubble with `IsoPlayer:addLineChatElement` goes through the same code, so it garbles the same
    way.
- **The order of the game's moodles is arbitrary, and Lua can't read it** (`MoodlesUI`, build 27379912). The moodle
  display keeps its moodles in a `HashMap` keyed by `MoodleType`, which has no `hashCode` of its own, so the order
  isn't the registry's and can differ between game launches (from the bytecode). The map is private, and so is each
  moodle's position. What Lua can work out is the first free slot below them: count the types in
  `Registries.MOODLE_TYPE:values()` with a level above 0, but the food eaten moodle only from level 3 (Stuffed), since
  the display skips it below that. Slots are the display's width plus 10 px apart.
- **Moodles slide at a speed that depends on the frame rate** (`MoodlesUI.update`, build 27379912). Each game frame, a
  moodle moves 15% of the way to its slot, and a new one starts 500 px below it: about 0.3 s at 120 FPS, but over 1 s
  at 30. The UI can be drawn less often than the game runs, so to match the speed from a UI event, take
  `0.85 ^ (milliseconds since the last draw / 1000 * getAverageFPS())` as the share of the way still to go.
- **Moodle Framework changes the background color of every moodle, the game's own included** (Workshop item
  3396446795, version 2.8). The game mixes a moodle's good or bad color into `Color.gray`, and the framework sets that
  to white by default (its option Reference Color for Backgrounds). A mod that draws its own moodle should read
  `Color.gray` each time instead of using a fixed gray. The framework's moodles start in the first free slot below the
  game's, so a moodle drawn there overlaps them. It has no function that returns how many it shows; its list is
  `MF.MoodlesStorage[playerNum]`. Example: [`snack-dine-gorge`](https://github.com/Fungusfriend/snack-dine-gorge)
  `SnackDineGorgeMoodles.lua`.

## Testing and development tips
Commands and techniques that save time when testing or developing a mod. Check the
[gotchas](#in-game-testing-gotchas) below before relying on one.

- **God mode keeps zombies and needs from interrupting a test** (`GodModePlayerCommand`, `GodModeCommand`, build
  26486631). In multiplayer, type `/godmodeplayer "<username>" -true` in chat to turn it on, `-false` to turn it off;
  with no flag it toggles. `/godmode -true` (or `-false`) does it for yourself only: since build 42 `/godmode` takes
  no username. Needs the `ToggleGodModEveryone` capability (`ToggleGodModHimself` for `/godmode`), which admins have.
  In single player, use the debug menu. It changes what a test sees: see the god mode gotcha below.
- **Multiplayer: to make a client lose sight of other players, freeze that client, not them.** Freezing a player never
  times them out elsewhere (see [Game behavior](#game-behavior)). Freeze the viewer for 6–9 s with
  `scripts\Suspend-PzClient.ps1`: under 5 s nothing times out, over about 10 s the server drops the viewer, and by hand
  it's easy to land outside the window. See `docs\MP-TWO-CLIENTS.md`.
- **Give any mod with mod options a "Reset to defaults" button.** The Mods page of the options screen has no reset of
  its own, so without one a player has to remember or look up each default. Add one button per mod, after its last
  option, with `options:addButton(...)`, that resets all of the mod's options (`PZAPI/ModOptions.lua` and
  `MainOptions:addModOptionsPanel`, build 27379912).
  - Change the page's controls (`option.element`, which exists only while the page is built), not the saved values, so
    Apply saves the defaults and Cancel drops them. `option:setValue(...)` changes the saved value at once, so Cancel
    can't undo it. Key binds are the exception: Cancel leaves the changed key on the page, unless your mod puts it back
    (see [gotchas](#in-game-testing-gotchas)).
  - A slider's `setCurrentValue(value)` turns Apply on by itself. Changing a key bind, combo box, or tick box from Lua
    doesn't: tell the page with `MainOptions.instance.gameOptions:onChange(<game option>)`.
  - Examples: [`sip-gulp-chug`](https://github.com/Fungusfriend/sip-gulp-chug) `SipGulpChugOptions.lua` (sliders
    only), [`item-stats-expanded`](https://github.com/Fungusfriend/item-stats-expanded) `Options.lua` (key binds, a
    combo box, and tick boxes).
- **Give any mod with sandbox options a "Reset to Defaults" button too.** Vanilla has none for a sandbox page. Three
  screens show them: `ISServerSandboxOptionsUI` (in game, from the admin panel or debug menu),
  `SandboxOptionsScreen` (a new single player game), and `ServerSettingsScreen` (a hosted server's settings; its pages
  are in `pageEdit`, whose class is local). Build 27379912, seen in game on all three.
  - Each screen builds all its pages once, as panels in `listbox.items[i].item.panel`. So wrap `createChildren` on the
    first and `create` on the other two, call vanilla's, then find the page whose `settingNames` start with your mod's
    option prefix. Add the button with `addChild` at `getScrollHeight()`, then raise `setScrollHeight`.
    `insertNewLineOfButtons` makes it work with a gamepad.
  - Change only the controls (`panel.controls[name]`), so closing the page drops the reset: `selected[1]` of a tick box,
    `selected` of a combo box, `setText` of a text or number box. The default is
    `getSandboxOptions():getOptionByName(name):getDefaultValue()`.
  - Example: [`item-personalization`](https://github.com/Fungusfriend/item-personalization) `SandboxReset.lua` (tick
    boxes and number boxes).

## In-game testing gotchas
- **Sandbox options: "Apply Changes" in the debug menu is unreliable.** Changed values may not take effect
  until the game is restarted. When testing anything that depends on sandbox options, restart the game after
  changing them. Don't conclude code is broken (or working) based on a sandbox change applied mid-session.
- **`NoSuchFileException ... \media\AnimSets` (or `\media\actiongroups`) in console.txt is harmless.** At startup,
  `AdvancedAnimator.loadModMedia` walks those two folders in every mod version folder (`common`, `42`) without
  checking they exist, and logs a stack trace for each missing one. Every mod without custom animations gets four of
  these. Not a mod bug; don't add empty folders to silence it.
- **`mod "<id>" overrides media/lua/shared/translate/en/sandbox.json` in console.txt is harmless for translation
  files** (`ZomboidFileSystem.loadMod`, `Translator.loadFiles`, build 26486631). The game prints it for any mod file
  whose path, ignoring case, matches a file the game or an earlier mod already has. Translation files aren't replaced,
  though: the translator reads the game's own `Translate\<lang>\<name>.json` from the install folder, then adds each
  mod's on top, key by key, so vanilla's text stays. Every mod with sandbox options or other translations gets one of
  these per file. For other files, check what the line means before calling it harmless.
- **`mpTextColor` in `options.ini` gets a new random value every run.** A vanilla bug (seen in build 26486631):
  `Core.loadOptions` reads the value into the option but never sets `Core.mpTextColor`, so the first
  `getMpTextColor()` call picks a random colour and overwrites the loaded one. The options screen calls it, so this
  happens even in single player. The game then saves the new value. The personal text colour you pick doesn't survive
  a restart, and `options.ini` diffs always show it. `scripts\Sync-PzOptions.ps1` leaves it alone by default
  (`-KeepKey`).
- **Mod options: a slider's tooltip never shows.** A vanilla bug (`Options:addSlider` in `PZAPI/ModOptions.lua` and
  `MainOptions:addModOptionsPanel`, build 27379912; seen in game). `addSlider` takes a tooltip and stores it, but the
  options screen never gives it to the slider. The only tooltip a slider shows is the widget's own, about the step
  size, over its arrow buttons. The code for combo boxes skips their tooltip too (not checked in game). Tick boxes,
  text entries, color pickers, buttons, and key binds do get theirs. Put a slider's help text in an
  `options:addDescription(...)` line instead, which is always visible.
- **Mod options: Cancel doesn't undo a changed key bind, and the next Apply saves it.** A vanilla bug
  (`MainOptions:addModOptionsPanel` and `onConfirmModalClick`, `GameOption.lua`, `PZAPI.ModOptions:save`, build
  27379912; confirmed by running the game's Lua outside the game, not seen in game). Cancel here is Back, then No to
  "Options were changed. Apply the changes?". Every other control on the Mods page that holds a value has a
  `GameOption` in the screen's `gameOptions`, which puts the saved value back when the screen opens again. A key
  bind has none, so the changed key stays in `option.element.keyCode` and on its button, also after reopening the
  screen, and the next Apply or Accept saves it. The mod's `getValue()` keeps returning the saved key until then. The
  game's own keys on the Key Bindings page have the same bug (`MainOptions:addKeybindingPanel` and `saveKeys`). To fix
  it for your mod's keys, add a `GameOption` to `MainOptions.instance.gameOptions` once the page is built, whose `toUI`
  and `restoreOriginalValue` put the saved key back in `element.keyCode` and on `element.btn`, and whose `apply` does
  nothing, since vanilla saves the key.
  Example: [`item-stats-expanded`](https://github.com/Fungusfriend/item-stats-expanded) `Options.lua`
  (`watchPageKeys`), which adds it once its Reset to defaults button is pressed.
  [`reishi-balm`](https://github.com/Fungusfriend/reishi-balm) `KeyCancel.lua` fixes it for the game's keys and every
  mod's, also the Shift, Ctrl, and Alt pressed with them. Turn it off (sandbox option "Fix: canceled key changes in
  Options") to see what your mod does without it; in the main menu it's always on, so test in a game.
- **Mod options: a key bind named with a translation key can't be changed.** A vanilla bug
  (`MainOptions:addModOptionsPanel` and `MainOptions.keyPressHandler`, `ISSetKeybindDialog.lua`, build 27379912;
  confirmed by running the game's Lua outside the game, not seen in game). The page translates the name given to
  `options:addKeyBind(id, name, ...)` for the label, but keeps the untranslated name on the button, then looks for the
  key bind whose label equals the button's name. With a translation key as the name, none does: pressing a key, or
  Default, raises `attempt to index local 'keyBinded' (a nil value)`, and Clear does nothing. So pass the text:
  `options:addKeyBind("MyKey", getText("UI_MyMod_MyKey"), ...)`. The game loads translations before it runs mod Lua,
  and the page's second `getText` leaves the text as it is; in debug mode it logs one `Missing translation "<text>"`
  error per name. `ModOptions.ini` stores the option's id, not its name, so saved keys carry over. Other controls and
  the tooltips can keep translation keys.
  Example: [`item-stats-expanded`](https://github.com/Fungusfriend/item-stats-expanded) `Options.lua`.
- **The server browser shows `234` before a server's first mod.** A vanilla bug (`MultiplayerUI:selectInternetServer`,
  seen in build 26486631): the details panel puts a stray `234` in the text before the mod list, so `Mods=ChatBubbleFix`
  shows as `234ChatBubbleFix`. The server sends the right id; don't change `Mods=` over it. The list only shows what the
  server advertises, not that a mod loaded: check the server's console for that.
- **Opening canned food while depressed: the sound ends early.** A vanilla bug, not a mod bug; don't chase it. With the
  Unhappy moodle, opening takes longer, but the opening sound stays the normal length, so it ends before the action
  does.
- **Quiet sounds can't be heard at low Sound Volume.** Some game sounds are mixed quietly. At Sound Volume 2 (20%), an
  electric stove's running hum, food boiling on it, and eating canned chili are silent, while the burning sound of the
  same food is clear. Above 50% all of them can be heard. Before calling a sound missing, test with Sound Volume above
  50%. (Seen in build 26486631.)
- **Walking with thousands of items in the inventory drops the framerate.** Vanilla, not a mod bug: seen with about
  18,000 nails in single player, with and without a mod (build 27379912). Standing still, the framerate is normal. For
  speed tests with many items, put them in crates nearby, or stand still.
- **Dragging a stack of thousands of items to a container freezes the game for a moment**
  (`ISInventoryPane:transferItemsByWeight`, build 27379912). Seen from about 2,000 items; with 16,000 it lasts several
  seconds. Then all the items move as normal, so wait it out. Vanilla, not a mod bug: from the code, it sorts the stack,
  then makes and queues one transfer action per item, all before the next frame (not measured which part is slow).
- **Multiplayer: a client started with `-debug` can't join as an ordinary player.** It fails with "Debug connection is
  not allowed for non admin." unless the account's role has the `ConnectWithDebug` capability (moderator and up by
  default). Start non-admin test clients without `-debug`.
- **Multiplayer: Toggle UI can turn the whole screen black instead of hiding the UI.** A vanilla bug, not a mod bug. Seen
  in build 27379912 on a dedicated server, as an admin in a client started with `-debug`. An ordinary player in a client
  without `-debug` could hide the UI as usual. Not checked: which of the two causes it, and single player. To test how a
  mod behaves with the UI hidden, join as an ordinary player without `-debug` (see the note above). Toggle UI has no key
  by default: set one in Options, Key Bindings. It does nothing while a vehicle or animal is close enough to interact
  with (`ISUIHandler.lua`).
- **God mode hides damage and every need** (`BodyDamage.Update`, `BodyDamage.RestoreToFullHealth`,
  `Stats.resetStats`, `Nutrition`, build 26486631). While it's on, zombies still attack but do no damage and can't
  drag the player down. Every body update calls `RestoreToFullHealth`, which heals every body part, stops bleeding,
  cures infection and colds, resets body temperature, and sets every character stat to its default: thirst, hunger,
  fatigue, endurance, pain, stress, unhappiness, boredom, panic, sickness, poison, drunkenness, wetness, and the
  rest. So a thirsty or hungry player is back to normal a moment after getting god mode. Nutrition stops changing.
  Turn god mode off for any test that depends on those, such as food, drink, or healing effects.
- **Multiplayer: an item added with `AddItem` in a client's Lua console exists only on that client**
  (`ItemContainer.AddItem`, `AddItemCommand`, build 27379912). `getPlayer():getInventory():AddItem("Base.Axe")` sends
  nothing to the server. The item shows in the inventory, but timed actions with it, such as dropping it, start and
  then stop at once, and it's gone after a re-log (seen in game). A mod's own action can log a Lua error on the
  server, since it gets nil for the item there. To get test items, use the debug menu's item list, or type
  `/additem "<username>" "Base.Axe" 1` in chat: both add the item on the server, which sends it to the client. They
  need the `AddItem` capability. In single player, `AddItem` works.
- **Multiplayer: the debugger's Eaten Food Timer doesn't stick.** Changing it from a client in multiplayer doesn't
  hold (the health from food timer goes back to the old value). To set up a timer state in multiplayer, eat to it, or
  test that case in single player, where the control works. Reading the value is fine.

## For assistants

When an AI assistant works on a mod with these notes:

- Load these notes in every session, and read the other docs when the task needs them: `MP-TEST-SETUP.md` and
  `MP-TWO-CLIENTS.md` for multiplayer tests, `WORKSHOP-PAGE.md` before writing a Workshop page. With Claude Code, a
  `CLAUDE.md` in the folder that holds the repos loads them (see the README's Setup section).
- Claude Code cloud sessions (web and mobile) clone only the selected repos, so that `CLAUDE.md` isn't there: the
  cloud environment's setup script imports these notes from the `pz-tools` clone instead, and the repo rules from the
  `.github` clone (see the README's Setup section). The repos are cloned to `/home/user/<repo>` and the session
  starts in `/home/user` (seen 2026-12-11; not documented). Each session updates the clones when it starts, so it
  loads the notes from `main` as it is then. Sessions with several repos don't run hooks from any repo's
  `.claude/settings.json`, and a repo's `CLAUDE.md` loads only once Claude works in that repo.
- In a cloud session, rename the session's `claude/...` branch to a `feature/`, `fix/`, or `docs/` branch before the
  first push (`git branch -m <new name>`), and don't push a branch that has no commits.
- Check Java class, method, and field names in the bytecode dump before writing Lua that uses them, and say which build
  they were checked against. If there is no dump, ask the author to run `scripts\Dump-PzBytecode.ps1` rather than
  guessing.
- Ask before running `scripts\Deploy-PzMods.ps1`, `scripts\Link-PzWorkshopMods.ps1`, or `scripts\Sync-PzOptions.ps1`
  for real: they write into the game's profile folders. Use `-DryRun`, or throwaway folders, to test them.
- Add offline tests for logic you add or change, and run them. A check you write to verify a change goes in the mod's
  `tests\` folder, not a scratch file, even when the code it tests calls the game. pz-tools' scripts have their own
  tests in `pz-tools\tests` (plain PowerShell, `.\tests\run-tests.ps1`): change a script, update its
  `test_<script>.ps1` and bump the `Version:` line in its header (see the pz-tools README, Versions).
- Write Lua, tests included, per [Lua language server in VS Code](#lua-language-server-in-vs-code) by default: update
  `.luarc.json`, give stubs the game's parameters, and mark overrides in the same change as the code. Run its check
  command if the extension is installed, and clear what your change added.
- In-game checks are the author's to run. Write them as cases in the mod's `TESTING.md`, laid out per
  [Test cases in TESTING.md](#test-cases-in-testingmd); don't report a case as passed unless the author ran it. If the
  file still has its cases in table cells, offer to convert it, separately from the change at hand.
- Flag anything that would break the [Modding policy](#modding-policy) before writing it, such as material from
  another mod without its author's permission, donor-only features, or porting more game code than the mod needs.
- The gotchas above are vanilla behaviour: don't try to fix them in a mod, and don't blame a mod for them.
- When something cost time to learn, propose a note for this file.
- Apply the house rules below if the author has them, and the repo rules they link to.

## House rules (Fungusfriend)

My own mods follow these on top of the notes. If you copy the notes, replace this section with your own rules, or
delete it.

- Repo rules for all my repos (recording decisions in `DECISIONS.md`, signing off commits, and setting up a new repo)
  are in [`docs/MAINTAINING.md`](https://github.com/Fungusfriend/.github/blob/main/docs/MAINTAINING.md) in the
  `Fungusfriend/.github` repo, next to the contributing guide, `SUPPORT.md`, and the issue forms that every repo uses.
  Claude Code loads it through the same `CLAUDE.md` as these notes (see the README's Setup section).
- Workshop pages follow the house rules in `docs\WORKSHOP-PAGE.md` too.
- Versions: each mod's version is `MAJOR.MINOR.PATCH` in a `modversion=` line in its `mod.info`; the game's Mods
  screen shows it. A mod not on the Workshop yet starts at `0.1.0`.
  - Every update bumps it, before `1.0.0` too. An update is any change to what the mod does or shows in game: how
    something works, a fix, or text such as a label or tooltip. That way, a test result always says which behavior was
    tested. Changes that players can't see in game don't bump it: docs (`TESTING.md` included), offline tests, code
    comments, and `workshop.txt`. When a code change might affect behavior, bump it.
  - MINOR for updates that add, remove, or significantly change features. PATCH for bug fixes and changes that don't
    affect mechanics (e.g. a label typo, or a change to how a tooltip is worded). MAJOR only for a change that can
    break things for players: it breaks saves, or renames or removes a sandbox option; it changes the mod id or a
    `require=`; it removes a feature people rely on; or it changes the multiplayer setup (e.g. the server now needs the
    mod). A big overhaul that does none of these is MINOR.
  - Each mod's offline tests (`tests\test_modversion.lua`) check that its `mod.info` has one `modversion=` line, and
    that it's `MAJOR.MINOR.PATCH`.
  - Between releases the bump is all: no changelog entry, no tag.
  - `main` is the development branch: pull requests merge into it when they're ready, so it can be ahead of the
    Workshop, and a merge releases nothing. Each mod's README has a Versions section saying so, linking the repo's
    Releases page and `CHANGELOG.md`.
  - A release is a Workshop upload. It ships the version `modversion=` already has, with no extra bump, except the
    first release, which is `1.0.0` whatever the version was before.
  - Each mod has a `CHANGELOG.md` at the repo root (outside `Contents\`, so it doesn't ship): one entry per release,
    newest first, headed `## X.Y.Z (Month Day, Year)`, covering everything since the last release, written for
    players. The text under the heading starts with the version too, as `vX.Y.Z - <summary>` (e.g. `v1.0.0 - First
    release.`): only that text goes into the upload's change notes, and Steam heads each change note with its own
    date, not the version. Write each paragraph and bullet of the text on one line, unwrapped: a pasted line break
    can lose the space between the words it splits.
  - Release steps: add the `CHANGELOG.md` entry in a pull request (for the first release, also set
    `modversion=1.0.0`); merge it; pull `main` and tag it with an annotated tag (`git tag -a vX.Y.Z -m "<Mod name>
    X.Y.Z"`, then `git push origin vX.Y.Z`); deploy the tag with `scripts\Deploy-PzMods.ps1 <ModName> -Ref vX.Y.Z`,
    so what's uploaded is the tagged commit (it warns if the tag doesn't match `modversion=`); upload from the game,
    pasting the changelog entry into the change notes; then make a GitHub Release from the tag, titled `<Mod name>
    X.Y.Z`, with the changelog entry's text as its notes (`gh release create vX.Y.Z --verify-tag --title "<Mod name>
    X.Y.Z" --notes-file <file>`). The notes end with a line linking the Workshop item, so nobody takes the source
    archive for the download, where `<id>` is the `id=` in `workshop.txt`:
    `Install from the [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=<id>).`
    The upload rules in `docs\WORKSHOP-PAGE.md` apply: `TESTING.md` passed first, and the timing agreed with the
    server admin (except for a first upload).
  - Assistants: bump `modversion=` in every update, in the same change. Ask before tagging or making a GitHub
    Release; uploads are mine.
- License: mods are GPL-3.0-or-later, `pz-tools` is MIT. A mod has the GPL text in `LICENSE` and again in
  `Contents\mods\<ModId>\LICENSE` (only `Contents\` ships), a `Copyright (C) <year> Fungusfriend` and
  `SPDX-License-Identifier: GPL-3.0-or-later` header in each `.lua`/`.ps1`, a License section in `README.md`, and a
  `License:` line in `workshop.txt`. Fungusfriend is the author of these mods: if you copy the convention, put your own
  name or handle in the header.
- Ported game code: its file's header says it is not GPL and is The Indie Stone's, with the GPLv3 section 7 permission
  in that header and in the README (see [`chat-bubble-fix`](https://github.com/Fungusfriend/chat-bubble-fix)
  `Text.lua`, [`player-target-selection`](https://github.com/Fungusfriend/player-target-selection) `Targets.lua`).
