# Project Zomboid modding notes

Notes for developing Project Zomboid mods with the pz-tools scripts: how the repos and dev profiles are laid out, how to
read the game's Java code, and in-game quirks that cost time to learn. Add a note when something about the game,
tooling, or workflow is non-obvious and cost time to learn.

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
- Each mod's in-game test cases, sandbox test values and results table go in its own `TESTING.md`. General multiplayer
  setup and test practice stay in `docs\MP-TEST-SETUP.md` (and `docs\MP-TWO-CLIENTS.md`).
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
- Deploy with `scripts\Deploy-PzMods.ps1 <ModName>`. It copies into the dev game profile (`C:\Development\PZ-Dev`) and
  the dev dedicated server profile (`C:\Development\PZ-Dev-Server`), never the play profile. `-CacheDir` picks one.
  `-Remove` undeploys: it deletes only the folders a deploy of that mod writes, e.g. to repro a vanilla bug. Both
  also add the mod's ids to, or take them out of, `Mods=` in the dev servers' `Server\servertest.ini`, but only
  while that server is stopped: a running server writes its ini back from memory. `-SkipModsLine` leaves it.
- Dev folders (profiles, bytecode dump) all sit under one dev root, `C:\Development` by default. To move them, move the
  folders, then set the user environment variable `PZ_DEV_ROOT` (or change the default in `scripts\PzPaths.ps1`) and
  fix the `-cachedir` paths in the launch shortcuts. Scripts stop with an error if the root doesn't exist. Docs show
  the default paths.
- Dedicated server: debug mode is the JVM property `-Ddebug`, not a game argument, and `StartServer64.bat` forwards only
  two arguments, so launch `java.exe` directly. See `docs\MP-TEST-SETUP.md` for the shortcut.
- Two players on one PC: run the server and both clients without Steam (`-Dzomboid.steam=0` / `-nosteam`). See
  `docs\MP-TWO-CLIENTS.md`. Non-Steam mode loads mods only from `<profile>\mods\<ModId>`, never `<profile>\Workshop`,
  so deploy with `scripts\Deploy-PzMods.ps1 <ModName> -NoSteam`, which targets separate non-Steam profiles. Workshop
  mods for those profiles: `scripts\Link-PzWorkshopMods.ps1 <item id>` (junctions to Steam's download; `-Copy` to
  copy). Like a deploy, it adds the mods' ids to the non-Steam server's `Mods=` (`-Remove` takes them out) while that
  server is stopped.
- Multiplayer clients only run the mods in the server's mod list. A player can't add a Workshop mod the server doesn't
  have, so a mod whose code is all client side still goes in the server's `Mods=` and `WorkshopItems=`. Test it that
  way, and don't call it a per-player install on its Workshop page.
- Lua load order (`LuaManager.LoadDirBase`, `ZomboidFileSystem.loadMods`, build 26486631): in each Lua folder
  (`shared`, `client`, ...), the game's own files load first, sorted by path. Then each mod in mod list order
  (`Mods=` on a server), with the mods in its `require=` loaded just before it; a mod's files are sorted by path,
  ignoring case. So when two mods wrap the same vanilla function, the one later in `Mods=` wraps the other's version.
  `Deploy-PzMods.ps1` and `Link-PzWorkshopMods.ps1` add new ids at the end of `Mods=`: set the order by hand when it
  matters (`-SkipModsLine`).

## Modding policy
Mods must follow The Indie Stone's [Modding Policy](https://projectzomboid.com/blog/modding-policy/) (last updated
04/10/2022) and the PZ [Terms and Conditions](https://projectzomboid.com/blog/support/terms-conditions/) (last updated
6 October 2022) it sits under, and for Workshop items Valve's Mod Content Usage Policy and Steam Subscriber Agreement.
The Indie Stone (TIS) can change them without notice, so re-check before a release. This is a summary of the rules that
come up when making mods, not legal advice; where it differs from the pages, the pages win.
- **Never:** harm users' devices, remove or bypass the login system, or let anyone play PZ (or unreleased content)
  without buying it. No cheats, exploits or griefing tools. No offensive, harassing, discriminatory, sexual or
  privacy-invading content. No overt political messaging (TIS may remove it).
- **Not "Official":** never call a mod official or make it look like TIS made it: not in its name, Workshop page,
  preview image or in-game text.
- **No paywalls:** donations are fine, but no donor-only mods or donor-only content or bonuses in a mod. Mods and mod
  content can't be sold. Commissioned mods are fine if the result isn't sold. Servers may charge for access, but not for
  items, mods or gameplay made only for that server.
- **Third-party material:** anything you didn't make (code, art, sounds, models, from another mod or anywhere else)
  needs its author's permission first, and credit in the `workshop.txt` description. A free download isn't free to
  reuse. Changing other people's Workshop mods is fine for personal use; uploading the result needs the owner's
  permission. Leaving out credit, even with the author's OK, can get the mod delisted if they later complain.
- **No hidden content:** an update that adds content or messages that aren't obvious in the mod must say so on the
  Workshop page, or show visible attribution of where it came from and who made it.
- **Licence to TIS:** you keep ownership of the mod. Uploading grants TIS a non-exclusive, permanent, irrevocable,
  sub-licensable, royalty-free licence to use, change, copy and distribute the mod, and build on it, in connection
  with PZ, and states that you have the rights to everything in it. That licence is separate from the mod's own
  license (dual licensing): TIS doesn't need the GPL to put the mod's code in the game, and the GPL release stays
  valid for everyone else. You can only grant it for what you own, so code or assets from contributors need their
  agreement to that licence too, not only to your mod's license, and code taken from other GPL projects needs its
  author's OK. TIS says, as policy, that it adds a mod's code to the game only after a signed agreement with the
  author.
- **Code ported from the game:** the T&C let you change and distribute the game's files and contents in any way, as
  long as that doesn't make PZ available to play or download ("this includes making it available open source") and
  isn't for cheating, exploits, griefing or malice. So a mod can ship a port of game code. But your licence is personal
  and non-transferable and TIS keeps every other right, so you can't license their code to anyone: keep it out of your
  mod's license (see Layout), port only what the mod needs, and never publish whole classes or the bytecode dump. The
  "open source" limit is about making the game itself available: a ported function in a file kept out of the mod's
  open-source license doesn't do that.
- **Game assets outside mods:** using PZ art, music or other assets in other creative works must be non-commercial,
  promote PZ or TIS, and carry the attribution wording given in the T&C (section 2.2). Mods themselves come under the
  Modding Policy instead.
- **Modpacks:** a public or unlisted pack needs explicit permission from every included mod's author (no answer means
  no) and a full list in its description; a Workshop Collection avoids this. Private packs must never be downloadable.
- **Abandoned mods:** before reuploading or continuing someone else's abandoned or broken mod: tell the PZ Steam
  moderators (or info@theindiestone.com), try every way to reach the author, respect any instructions they left
  against reuploads, and give them full credit.
- **Be lovely:** stay respectful to players and other modders on Workshop pages and in comments.

## Reading the game's Java code
- Use `scripts\Dump-PzBytecode.ps1` to check what Java classes, methods and fields exist before writing Lua that calls
  them. Don't guess Java API names from memory: they change between builds.
- Quick lookup: `.\scripts\Dump-PzBytecode.ps1 -Class IsoPlayer -SignaturesOnly` prints one class to the console
  (partial names like `IsoGameCharacter.Location` work). Drop `-SignaturesOnly` to see method bytecode.
- Full dump: `.\scripts\Dump-PzBytecode.ps1` writes every `zombie.*` class to
  `C:\Development\PZ-Bytecode\build-<Steam build id>\`, one `.txt` per class plus `_index.txt` (one declaration per
  line). Search that folder instead of re-dumping; check `_dump-info.txt` for the build id, and re-run after a game
  update (old builds stay for diffing).
- Build 42 marks Lua-exposed classes with `@zombie.UsedFromLua`; search the dump for it to see what Lua can reach.
- The dump is the game's code: never commit it to a mod repo or publish it.
- No JDK is needed: `scripts\PzJavap.cs` is compiled by Windows PowerShell 5.1, so edits to it must stay C# 5 (no
  `$""`, `?.`, `=>` members, `out var`). Start a new PowerShell process to pick up edits.

## In-game testing gotchas
- **Sandbox options: "Apply Changes" in the debug menu is unreliable.** Changed values may not take effect
  until the game is restarted. When testing anything that depends on sandbox options, restart the game after
  changing them. Don't conclude code is broken (or working) based on a sandbox change applied mid-session.
- **`NoSuchFileException ... \media\AnimSets` (or `\media\actiongroups`) in console.txt is harmless.** At startup,
  `AdvancedAnimator.loadModMedia` walks those two folders in every mod version folder (`common`, `42`) without
  checking they exist, and logs a stack trace for each missing one. Every mod without custom animations gets four of
  these. Not a mod bug; don't add empty folders to silence it.
- **`mpTextColor` in `options.ini` gets a new random value every run.** A vanilla bug (seen in build 26486631):
  `Core.loadOptions` reads the value into the option but never sets `Core.mpTextColor`, so the first
  `getMpTextColor()` call picks a random colour and overwrites the loaded one. The options screen calls it, so this
  happens even in single player. The game then saves the new value. The personal text colour you pick doesn't survive
  a restart, and `options.ini` diffs always show it. `scripts\Sync-PzOptions.ps1` leaves it alone by default
  (`-KeepKey`).
- **Walking doesn't cancel eating or drinking.** You can walk while doing either. Press Esc to cancel the action.
- **Vanilla sound bugs when eating.** Not mod bugs; don't chase them:
  - Opening canned food while depressed (Unhappy moodle) takes longer, but the opening sound stays the normal length, so
    it ends before the action does.
  - Some foods, such as canned chili, play no sound when eaten.
- **Multiplayer: a client started with `-debug` can't join as an ordinary player.** It fails with "Debug connection is
  not allowed for non admin." unless the account's role has the `ConnectWithDebug` capability (moderator and up by
  default). Start non-admin test clients without `-debug`.
- **Multiplayer: the debugger's Eaten Food Timer doesn't stick.** Changing it from a client in multiplayer doesn't
  hold (the health from food timer goes back to the old value). To set up a timer state in multiplayer, eat to it, or
  test that case in single player, where the control works. Reading the value is fine.
- **Multiplayer: to make a client lose sight of other players, freeze that client, not them.** The server keeps
  sending a silent player's last state to everyone near them every second, so freezing a player never times them
  out elsewhere. A frozen viewer drops every remote player it hasn't heard from for over 5 s when it resumes; the
  server drops a silent connection after about 10 s. Freeze the viewer for 6–9 s with `scripts\Suspend-PzClient.ps1`:
  by hand it's easy to land outside the window. See `docs\MP-TWO-CLIENTS.md`.

## For assistants

When an AI assistant works on a mod with these notes:

- Load these notes in every session, and read the other docs when the task needs them: `MP-TEST-SETUP.md` and
  `MP-TWO-CLIENTS.md` for multiplayer tests, `WORKSHOP-PAGE.md` before writing a Workshop page. With Claude Code, a
  `CLAUDE.md` in the folder that holds the repos loads them (see the README's Setup section).
- Claude Code cloud sessions (web and mobile) clone only the selected repos, so that `CLAUDE.md` isn't there. Select
  every PZ repo, `pz-tools` included: they're cloned to `/home/user/<repo>` and the session starts in `/home/user`
  (seen 2026-12-11; not documented). Then put this in the cloud environment's setup script, which runs before Claude
  Code starts, so the user `CLAUDE.md` imports the notes from the `pz-tools` clone:

  ```bash
  mkdir -p ~/.claude
  cat > ~/.claude/CLAUDE.md <<'EOF'
  @/home/user/pz-tools/docs/PZ-NOTES.md

  If the PZ-NOTES.md import above didn't load (pz-tools not selected), read
  https://raw.githubusercontent.com/Fungusfriend/pz-tools/main/docs/PZ-NOTES.md before working on a mod.
  EOF
  ```

  To check it, ask a new session something only the notes answer, without reading files. The script runs only when
  the environment's snapshot is built (first session, script change, or after about two days), but each session
  updates the clones when it starts, so it loads the notes from `main` as it is then (checked 2026-12-11: a new
  session had a `pz-tools` merge made after the snapshot). Sessions with several repos don't run hooks from any repo's
  `.claude/settings.json`, and a repo's `CLAUDE.md` loads only once Claude works in that repo.
- Check Java class, method and field names in the bytecode dump before writing Lua that uses them, and say which build
  they were checked against. If there is no dump, ask the author to run `scripts\Dump-PzBytecode.ps1` rather than
  guessing.
- Ask before running `scripts\Deploy-PzMods.ps1`, `scripts\Link-PzWorkshopMods.ps1` or `scripts\Sync-PzOptions.ps1`
  for real: they write into the game's profile folders. Use `-DryRun`, or throwaway folders, to test them.
- Add offline tests for logic you add or change, and run them. A check you write to verify a change goes in the mod's
  `tests\` folder, not a scratch file, even when the code it tests calls the game.
- In-game checks are the author's to run. Write them as cases in the mod's `TESTING.md`; don't report a case as passed
  unless the author ran it.
- Flag anything that would break the [Modding policy](#modding-policy) before writing it, such as material from
  another mod without its author's permission, donor-only features, or porting more game code than the mod needs.
- The gotchas above are vanilla behaviour: don't try to fix them in a mod, and don't blame a mod for them.
- When something cost time to learn, propose a note for this file.
- Apply the house rules below if the author has them.

## House rules (Fungusfriend)

My own mods follow these on top of the notes. If you copy the notes, replace this section with your own rules, or
delete it.

- Decisions: each repo's `DECISIONS.md` records why things were chosen, one entry per decision (date, decision,
  reason, rejected options, by whom). Decisions for every repo go in pz-tools' `DECISIONS.md`. When the user makes or
  accepts a decision, add an entry at the end; don't repeat what README or CLAUDE.md already say, and don't invent a
  reason or rejected option that wasn't stated ("Not recorded"). That I asked for it isn't a reason: the By line
  already says who decided. A changed decision gets a new entry, and the old one is marked superseded: a
  strikethrough on its heading (`### ~~Old decision~~`, text otherwise unchanged so its anchor holds) and a first line
  `- **Status:** ❌ Superseded <date> by <link>`.
- Workshop pages follow the house rules in `docs\WORKSHOP-PAGE.md` too.
- License: mods are GPL-3.0-or-later, `pz-tools` is MIT. A mod has the GPL text in `LICENSE` and again in
  `Contents\mods\<ModId>\LICENSE` (only `Contents\` ships), a `Copyright (C) <year> Fungusfriend` and
  `SPDX-License-Identifier: GPL-3.0-or-later` header in each `.lua`/`.ps1`, a License section in `README.md` and a
  `License:` line in `workshop.txt`. Fungusfriend is the author of these mods: if you copy the convention, put your own
  name or handle in the header.
- Ported game code: its file's header says it is not GPL and is The Indie Stone's, with the GPLv3 section 7 permission
  in that header and in the README (see [`chat-bubble-fix`](https://github.com/Fungusfriend/chat-bubble-fix)
  `Text.lua`, [`player-target-selection`](https://github.com/Fungusfriend/player-target-selection) `Targets.lua`).
- Contributions follow pz-tools' `CONTRIBUTING.md`: a DCO sign-off on every commit, and AI-generated parts disclosed
  in the pull request. A new mod repo gets a short `CONTRIBUTING.md` and a README Contributing section linking to it,
  like the existing repos.
- Commit with `git commit -s` as long as the session is running as a human. Otherwise, require a sign-off. A session
  runs as a human when git's `user.name` and `user.email` are a person's, as in local sessions on my PC. Cloud
  sessions commit as `Claude <noreply@anthropic.com>`, and a sign-off from Claude certifies nothing, so they commit
  without `-s` and I add the sign-off before the pull request merges.
- The DCO GitHub app is installed on every repo and fails a pull request with any commit lacking a `Signed-off-by:`
  line, or signed off by someone other than its author. So signing off a Claude-authored commit also makes me its
  author: `git commit --amend --reset-author -s` for the last commit, or
  `git rebase --exec "git commit --amend --no-edit --reset-author -s" main` for a branch. Keep the
  `Co-Authored-By: Claude` line, and delete any `Signed-off-by:` line from Claude. A missed sign-off on my own commits:
  `git commit --amend -s` or `git rebase --signoff main`. Then force-push the branch (never `main`).
- New repos get automatic deletion of merged PR branches. GitHub has no account-wide default, so set it when creating
  the repo (`gh api user/repos -f name=<repo> -F delete_branch_on_merge=true`) or right after (`gh repo edit
  Fungusfriend/<repo> --delete-branch-on-merge`, or Settings, General, Automatically delete head branches).
- The default branch only changes through pull requests: a ruleset with no bypass, so it applies to admins too,
  requires a pull request (no approvals, since you can't approve your own), requires the DCO check to pass, and
  blocks force pushes and deletion. Install the DCO app on a new repo, then add the ruleset once it has a first
  commit:
  `gh api -X POST repos/Fungusfriend/<repo>/rulesets --input docs/default-branch-ruleset.json` (run in pz-tools), or
  import that file in Settings, Rules, Rulesets.
