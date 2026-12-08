# pz-tools

Scripts for Project Zomboid mod development (Windows PowerShell 5.1 or later).

| Script | What it does |
| --- | --- |
| `Deploy-PzMods.ps1` | Deploys mod repos into the dev game and dev server profiles (`-cachedir`), never the play profile. `-NoSteam` deploys to the non-Steam profiles used for testing with two clients on one PC (see `MP-TWO-CLIENTS.md`). See the help at the top of the script. |
| `Sync-PzOptions.ps1` | Copies game options and key bindings from the play profile (read only) into the dev game profiles, keeping each dev profile's display mode and window size. Backs up what it changes. See the help at the top of the script. |
| `Link-PzWorkshopMods.ps1` | Makes Steam Workshop mods available to the non-Steam profiles (which can't download them) by directory junction, or by copy with `-Copy`. `-List` and `-Remove` too. See the help at the top of the script. |
| `Dump-PzBytecode.ps1` | Dumps the game's Java code as readable bytecode text, for finding the classes, methods and fields a mod can use. |
| `PzPaths.ps1` | Shared by the scripts: the dev root (`-DevRoot`, else `$env:PZ_DEV_ROOT`, else `C:\Development`) and the dev folder names under it. |

## Dump-PzBytecode.ps1

Reads the game's classes (`projectzomboid.jar` in Build 42, loose `.class` files in Build 41) and writes one
`.txt` per class, in the style of `javap -c -p`. It needs no JDK: the disassembler is `PzJavap.cs`, which
PowerShell compiles when the script runs.

```powershell
.\Dump-PzBytecode.ps1                              # all zombie.* classes -> C:\Development\PZ-Bytecode\build-<id>
.\Dump-PzBytecode.ps1 -Class IsoPlayer             # one class to the console
.\Dump-PzBytecode.ps1 -Class IsoGameCharacter.Location -SignaturesOnly
.\Dump-PzBytecode.ps1 -Include 'zombie/characters/*', 'zombie/inventory/*'
.\Dump-PzBytecode.ps1 -Include * -SignaturesOnly   # every class in the jar, libraries too
.\Dump-PzBytecode.ps1 -Path X:\path\to\Some.jar -OutDir X:\Dumps\Some
```

The game is found through Steam. Pass `-GameDir` if that fails.

### What a dump contains

- The class declaration with generics, annotations, superclass and interfaces. Lua-exposed classes carry
  `@zombie.UsedFromLua` in Build 42, so `Select-String -Path ...\*.txt -Pattern UsedFromLua` lists them.
- Fields, including the values of constants.
- Methods with parameter names, generic types, `throws` and the raw JVM descriptor.
- Bytecode with `// line N` source line markers, local variable names, field and method references
  written out in full (`zombie.characters.IsoPlayer.getStats() : zombie.characters.Stats`), lambda
  targets, string concatenation templates (`concat "Player {} died"`), switch tables and exception tables.
- `_index.txt`: one line per class with its declaration, quick to search.
- `_dump-info.txt`: source jar, Steam build id, date, filters and any classes that failed to parse.

`-SignaturesOnly` leaves out the bytecode. It is about a tenth of the size and good for browsing the API.

### Comparing game updates

Each dump goes to `build-<Steam build id>`, so a dump from before an update stays next to the new one.
To see what an update changed:

```powershell
git diff --no-index --stat C:\Development\PZ-Bytecode\build-OLD C:\Development\PZ-Bytecode\build-NEW
```

Running the script again for the same build replaces that build's dump. The script only deletes a folder
that contains its own `_dump-info.txt`.

### Notes

- The dump is the game's code. Keep it for your own reference: do not commit or publish it.
- After editing `PzJavap.cs`, start a new PowerShell window. A session compiles the type only once.

## License

MIT: see [LICENSE](LICENSE). The mods themselves are GPL-3.0-or-later, each in its own repo.
