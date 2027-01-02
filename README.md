# pz-tools

Scripts for Project Zomboid mod development (Windows PowerShell 5.1 or later), documentation of PZ quirks, testing standards and practices, workshop page guidance, licensing practices, and other helpful information for PZ modding. Much of it is written with Claude Code in mind so it has context to write things to my specifications.

| Script | What it does |
| --- | --- |
| `scripts\Deploy-PzMods.ps1` | Deploys mod repos into the dev game and dev server profiles (`-cachedir`), never the play profile. Takes mod ids from `mod.info` (case matters), looked up first, or repo folder names. `-NoSteam` deploys to the non-Steam profiles used for testing with two clients on one PC (see `docs\MP-TWO-CLIENTS.md`). `-Remove` undeploys. Both keep the dev servers' `Mods=` line and the dev client profiles' active mods in step. See the help at the top of the script. |
| `scripts\Sync-PzOptions.ps1` | Copies game options and key bindings from the play profile (read only) into the dev game profiles, keeping each dev profile's display mode and window size. Backs up what it changes. See the help at the top of the script. |
| `scripts\Link-PzWorkshopMods.ps1` | Makes Steam Workshop mods available to the non-Steam profiles (which can't download them) by directory junction, or by copy with `-Copy`. `-List` and `-Remove` too. Linking, copying, and `-Remove` keep the non-Steam server's `Mods=` line and the non-Steam clients' active mods in step. See the help at the top of the script. |
| `scripts\Suspend-PzClient.ps1` | Freezes one dev client's game process for an exact number of seconds (default 7), to simulate a lag spike in multiplayer tests (see `docs\MP-TWO-CLIENTS.md`). Always resumes it, also on Ctrl+C. |
| `scripts\Dump-PzBytecode.ps1` | Dumps the game's Java code as readable bytecode text, for finding the classes, methods, and fields a mod can use. |
| `scripts\Compare-PzBytecode.ps1` | Compares two bytecode dumps member by member, to see which methods and fields a game update changed, and shows a method's bytecode diff. See "Comparing game updates" below. |
| `scripts\Export-PzPreview.ps1` | Renders a mod's text logo, `<repo>\art\preview.html` (started from `templates\preview.html` with `-New`), with headless Edge into its Workshop `preview.png` (512×512), or with `-Poster` its `mod.info` poster (256×256). Each mod sets its own font, colors, and font settings. See "Preview image and poster" in `docs\WORKSHOP-PAGE.md`. |
| `scripts\Convert-PzWorkshopText.ps1` | Takes a mod's Workshop page text out of `workshop.txt` without the `description=` prefixes (to the output, a file, or the clipboard), to preview it in Steam Text Editor or edit it elsewhere, and with `-Add` puts edited text back with the prefixes. See "Previewing the page" in `docs\WORKSHOP-PAGE.md`. |
| `scripts\PzPaths.ps1` | Shared by the scripts: the dev root (`-DevRoot`, else `$env:PZ_DEV_ROOT`, else `C:\Development`) and the dev folder names under it. |
| `scripts\PzServerIni.ps1` | Shared by `Deploy-PzMods.ps1` and `Link-PzWorkshopMods.ps1`: updates the `Mods=` line in the dev servers' ini, with the ids read from each mod's `mod.info`. |
| `scripts\PzClientMods.ps1` | Shared by `Deploy-PzMods.ps1` and `Link-PzWorkshopMods.ps1`: turns mods on and off in the dev client profiles' `mods\default.txt`, the active mods for new single player games. |

| Doc | What it covers |
| --- | --- |
| `docs\PZ-NOTES.md` | Folder layout, deploying, modding policy, reading the game's Java code, the Lua language server, game behavior, testing tips, in-game testing gotchas. The one to load into an AI assistant. |
| `docs\MP-TEST-SETUP.md` | Multiplayer test practice and a dedicated server set up for testing. |
| `docs\MP-TWO-CLIENTS.md` | Two or three multiplayer clients and a server on one PC, without Steam. |
| `docs\WORKSHOP-PAGE.md` | How to write and maintain a mod's Steam Workshop page in `workshop.txt`. |

`DECISIONS.md` records why things in pz-tools and my mods are the way they are.

Run the scripts from the pz-tools folder, e.g. `.\scripts\Deploy-PzMods.ps1 <repo>`. In the docs, `C:\Development`
stands for the dev root: the folder where the dev game and server profiles and the bytecode dumps are kept. It's the
default; set `PZ_DEV_ROOT` to use another folder.

## Setup

The scripts and docs assume this layout. You don't have to use it, but it's what I use, and you're welcome to copy it:

```text
<repos>\project-zomboid\      e.g. C:\Development\source\repos\project-zomboid
    CLAUDE.md                 optional, for Claude Code: loads pz-tools\docs\PZ-NOTES.md
    pz-tools\                 this repo: scripts\, docs\, and templates\
    .github\                  optional: my repo rules, in docs\MAINTAINING.md (Fungusfriend/.github)
    <mod-repo>\               one git repo per mod, laid out like a Workshop item
C:\Development\               the dev root: dev profiles and bytecode dumps, no repos needed
    PZ-Dev\                   dev game profile (-cachedir)
    PZ-Dev-Server\            dev dedicated server profile
    PZ-Dev-Dump-NoSteam\      optional: non-Steam server profile for data dumps without the game
    PZ-Bytecode\              scripts\Dump-PzBytecode.ps1 output
```

1. In the folder where you keep your git repos, create a `project-zomboid` folder and clone `pz-tools` into it. Put
   each mod's repo next to `pz-tools`: `scripts\Deploy-PzMods.ps1 <repo>` looks for mods in the folder above `pz-tools`
   (`-ReposRoot` to change it). Each mod repo's root matches the Workshop item layout: `Contents\mods\<ModId>\...`,
   `workshop.txt`, `preview.png`.
2. Create the dev root, `C:\Development`, or another folder with the user environment variable `PZ_DEV_ROOT` set to
   it. The scripts stop with an error if it doesn't exist, rather than create empty profiles somewhere unexpected.
3. Make a shortcut that starts the game with its own dev profile, so testing never touches your normal saves and
   settings (the play profile, `%USERPROFILE%\Zomboid`):
   `"<Steam library>\steamapps\common\ProjectZomboid\ProjectZomboid64.exe" -debug -cachedir=C:\Development\PZ-Dev`,
   with **Start in** set to the game folder. `<Steam library>` is the Steam library folder the game is installed in,
   e.g. `C:\Program Files (x86)\Steam` (Steam → Settings → Storage shows it). Start it once to create the profile, then run `.\scripts\Sync-PzOptions.ps1` to
   copy your options and key bindings into it. For a dedicated server and multiplayer testing, see `docs\MP-TEST-SETUP.md`.
4. Optional, for [Claude Code](https://claude.com/claude-code): create `project-zomboid\CLAUDE.md` with this content,
   so every session started in `project-zomboid` or a mod repo under it loads `docs\PZ-NOTES.md`:

   ```markdown
   # Project Zomboid mod repos

   This folder is not a repo. Each subfolder is its own git repo. Shared notes live in the `pz-tools` repo:

   @pz-tools/docs/PZ-NOTES.md

   Rules for maintaining the repos live in the `.github` repo:

   @.github/docs/MAINTAINING.md
   ```

   `PZ-NOTES.md` points Claude to the other docs when it needs them. Its For assistants section says how Claude should
   use them; its House rules section holds my own rules, so replace that section with yours or delete it. The last
   import loads my repo rules (decisions, commit sign-off, new repo setup) from a clone of
   [`Fungusfriend/.github`](https://github.com/Fungusfriend/.github) next to `pz-tools`: point it at your own rules, or
   leave it out.
5. Optional, for Claude Code cloud sessions (web and mobile): they clone only the selected repos, so the `CLAUDE.md`
   from step 4 isn't there. Select every PZ repo, `pz-tools` and `.github` included, and put this in the cloud
   environment's setup script, which runs before Claude Code starts, so the user `CLAUDE.md` imports the notes from
   the `pz-tools` clone and the repo rules from the `.github` clone:

   ```bash
   mkdir -p ~/.claude
   cat > ~/.claude/CLAUDE.md <<'EOF'
   @/home/user/pz-tools/docs/PZ-NOTES.md

   @/home/user/.github/docs/MAINTAINING.md

   If the PZ-NOTES.md import above didn't load (pz-tools not selected), read
   https://raw.githubusercontent.com/Fungusfriend/pz-tools/main/docs/PZ-NOTES.md before working on a mod.
   If the MAINTAINING.md import didn't load (.github not selected), read
   https://raw.githubusercontent.com/Fungusfriend/.github/main/docs/MAINTAINING.md before committing.
   EOF
   ```

   To check it, ask a new session something only the notes answer, without reading files. The script runs only when
   the environment's snapshot is built (first session, script change, or after about two days), but each session
   updates the clones when it starts, so it loads the notes from `main` as it is then.

## scripts\Dump-PzBytecode.ps1

Reads the game's classes (`projectzomboid.jar` in Build 42, loose `.class` files in Build 41) and writes one
`.txt` per class, in the style of `javap -c -p`. It needs no JDK: the disassembler is `PzJavap.cs`, which
PowerShell compiles when the script runs. It sits next to the script in `scripts\`.

```powershell
.\scripts\Dump-PzBytecode.ps1                              # all zombie.* classes -> C:\Development\PZ-Bytecode\build-<id>
.\scripts\Dump-PzBytecode.ps1 -Class IsoPlayer             # one class to the console
.\scripts\Dump-PzBytecode.ps1 -Class IsoGameCharacter.Location -SignaturesOnly
.\scripts\Dump-PzBytecode.ps1 -Include 'zombie/characters/*', 'zombie/inventory/*'
.\scripts\Dump-PzBytecode.ps1 -Include * -SignaturesOnly   # every class in the jar, libraries too
.\scripts\Dump-PzBytecode.ps1 -Path X:\path\to\Some.jar -OutDir X:\Dumps\Some
```

The game is found through Steam. Pass `-GameDir` if that fails.

### What a dump contains

- The class declaration with generics, annotations, superclass, and interfaces. Lua-exposed classes carry
  `@zombie.UsedFromLua` in Build 42, so `Select-String -Path ...\*.txt -Pattern UsedFromLua` lists them.
- Fields, including the values of constants.
- Methods with parameter names, generic types, `throws`, and the raw JVM descriptor.
- Bytecode with `// line N` source line markers, local variable names, field and method references
  written out in full (`zombie.characters.IsoPlayer.getStats() : zombie.characters.Stats`), lambda
  targets, string concatenation templates (`concat "Player {} died"`), switch tables, and exception tables.
- `_index.txt`: one line per class with its declaration, quick to search.
- `_dump-info.txt`: source jar, Steam build id, date, the versions of `Dump-PzBytecode.ps1` and `PzJavap.cs` that
  made the dump, filters, and any classes that failed to parse.

`-SignaturesOnly` leaves out the bytecode. It is about a tenth of the size and good for browsing the API.

### Comparing game updates

Each dump goes to `build-<Steam build id>`, so a dump from before an update stays next to the new one.
To see what an update changed, use `scripts\Compare-PzBytecode.ps1`. It compares the two newest dumps by
default and lists, per class, the methods and fields that were added (`+`), removed (`-`), or changed (`~`):

```powershell
.\scripts\Compare-PzBytecode.ps1 -Class IsoPlayer, zombie.chat.ChatElement      # changed members of these classes
.\scripts\Compare-PzBytecode.ps1 -Class GameClient -Method timeoutRemotePlayers  # the bytecode diff of one method
.\scripts\Compare-PzBytecode.ps1 -All                                           # every changed class (about 1.5 min)
.\scripts\Compare-PzBytecode.ps1 -Class GameClient -Old 26486631 -New 27379912  # other builds, by id or folder
```

A plain `git diff --no-index` of two dumps shows nearly every class as changed, because source line numbers
and bytecode offsets move whenever code is added above them. The script ignores what only moves code around:
line markers, offsets, branch and switch targets, exception table ranges, local variable slot numbers (the
names stay), and the `Code:` size line. Constants, the fields and methods a method uses, annotations, and
declarations still count. `-Method` needs git on the PATH. Its output quotes the game's code, like the dump.

Running the script again for the same build replaces that build's dump. The script only deletes a folder
that contains its own `_dump-info.txt`.

### Notes

- The dump is the game's code. Keep it for your own reference: do not commit or publish it.
- After editing `scripts\PzJavap.cs`, start a new PowerShell window. A session compiles the type only once.

## Tests

`tests\` holds offline tests of the scripts. Run them from the pz-tools folder:

```powershell
.\tests\run-tests.ps1                       # every test file
.\tests\run-tests.ps1 -File Deploy          # test files whose name contains Deploy
.\tests\run-tests.ps1 -Filter '*-Remove*'   # only tests whose name matches
```

They need only Windows PowerShell 5.1 and git, and take under a minute. They run the scripts against throwaway
repos, profiles, and a fake Steam library in `%TEMP%\pz-tools-tests`, never the real dev or play profiles, Steam's
downloads, or the game. Some start stand-in processes named `java.exe` or `ProjectZomboid64.exe` that only sleep, to
test the running-game checks and `Suspend-PzClient.ps1`; they're stopped when the test ends. When you change a script,
add tests to its `tests\test_<script>.ps1`.

A bug that's known but not fixed yet has a test of the right behavior marked `-KnownBug`, with a comment saying what
goes wrong. It shows as `KNOWN` and doesn't fail the run while the bug is there. Once a fix makes it pass, it fails
the run until `-KnownBug` and the comment are removed.

## Versions

Each file in `scripts\` has its own version, `MAJOR.MINOR.PATCH`, in a `Version:` line right after the license lines
at its top. The scripts aren't released: there are no tags, release notes, or changelog. The version is there to say
which copy of a script a bug report is about, and from which version a feature is there. To find the commit that set
a version: `git log -S "Version: 1.2.0" -- scripts\Deploy-PzMods.ps1`.

Every change to a script bumps its version in the same commit, also a change to its help text. Only the changed file
is bumped: a change to `PzPaths.ps1` doesn't bump the scripts that use it. `PzJavap.cs` also has its version in an
`AssemblyInformationalVersion` attribute, which can be read once it's compiled: bump both together.
`Dump-PzBytecode.ps1` writes its own version and the compiled `PzJavap.cs`'s into each dump's `_dump-info.txt`.

- MAJOR: an existing command line stops working or does something different, e.g. a parameter is renamed or removed,
  a default changes, or output goes to another place or in another format that other scripts or users rely on.
- MINOR: something is added, e.g. a new parameter or feature, that leaves existing command lines working as before.
- PATCH: bug fixes, and changes that don't change what the script does, e.g. help text or refactoring.

`tests\test_Repo.ps1` checks that every script has a `Version:` line in this format, and
`tests\test_Dump-PzBytecode.ps1` that `PzJavap.cs`'s attribute matches its line. They can't check that a change bumped
a version.

## Contributing

See the [contributing guide](https://github.com/Fungusfriend/.github/blob/main/CONTRIBUTING.md) in the
`Fungusfriend/.github` repo. It covers pz-tools and the mods: DCO sign-off on every commit, AI disclosure, and the
licences that come with a Workshop upload.

## License

MIT: see [LICENSE](LICENSE). The mods themselves are GPL-3.0-or-later, each in its own repo.
