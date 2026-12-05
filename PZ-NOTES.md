# Project Zomboid modding notes

Shared context for all mod repos under `project-zomboid\`. Loaded via `project-zomboid\CLAUDE.md`.
Add a note when something about the game, tooling, or workflow is non-obvious and cost time to learn.

## Layout
- Each mod is its own repo next to `pz-tools`, e.g. `project-zomboid\<ModName>\`.
- Repo root matches the Workshop item layout: `Contents\mods\<ModId>\...`, `workshop.txt`, `preview.png`.
- Deploy to the dev game profile with `pz-tools\Deploy-PzMods.ps1 <ModName>` (copies into `-cachedir`, never the play profile).

## In-game testing gotchas
- **Sandbox options: "Apply Changes" in the debug menu is unreliable.** Changed values may not take effect
  until the game is restarted. When testing anything that depends on sandbox options, restart the game after
  changing them. Don't conclude code is broken (or working) based on a sandbox change applied mid-session.
