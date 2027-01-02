# Decisions

Why things in these repos are the way they are: decisions that apply to every Fungusfriend Project Zomboid mod, and
decisions about pz-tools itself. Each mod's own decisions are in that mod's `DECISIONS.md`.

This file records what the README and CLAUDE.md files don't: the reason, what was rejected, and who decided. What a
tool or mod does is in its README.

One entry per decision. Add new entries at the end. When a decision changes, add a new entry and mark the old one
superseded rather than editing it.

A superseded entry gets a strikethrough on its heading and, as its first line, a **Status:** line saying when and by
what it was superseded, with a link. Don't otherwise change the heading: GitHub builds the anchor from the heading
text, so an emoji or added word would break links to the entry.

```markdown
### ~~Old decision~~

- **Status:** ❌ Superseded 2026-12-08 by [New decision](#new-decision).
- **Date:** ...
```

- **Date:** when the decision was made. Entries up to 2026-12-08 were backfilled from a review of the work sessions;
  where the review gave no date, the range of possible dates is shown.
- **By:** "Fungusfriend" for Fungusfriend's own instructions. "Claude, accepted by Fungusfriend" when Claude Code
  proposed it and Fungusfriend agreed or picked it. "Claude, not explicitly approved" when Claude decided and
  Fungusfriend hasn't confirmed.

---

### One repo per mod, laid out like a Workshop item

- **Date:** 2026-12-05
- **Decision:** Each mod is its own GitHub repo. The repo root matches the Workshop item layout:
  `Contents\mods\<ModId>\...`, `workshop.txt`, `preview.png`.
- **Reason:** Keeps mods standalone and easy to deploy.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Shared notes in pz-tools

- **Date:** 2026-12-05
- **Decision:** Shared modding notes live in `pz-tools/docs/PZ-NOTES.md`, loaded by a one-line `CLAUDE.md` in the
  folder that holds all the repos.
- **Reason:** Reduces duplicate documentation. Makes it easier to find information relevant to all mods. New Claude
  sessions automatically have all the relevant context.
- **Rejected:** The other three layouts Claude offered (option A of four was chosen).
- **By:** Claude, accepted by Fungusfriend

### ~~pz-tools for personal use only~~

- **Status:** ❌ Superseded 2026-12-08 by [pz-tools is public](#pz-tools-is-public).
- **Date:** 2026-12-05
- **Decision:** pz-tools stays private, and public repos don't mention it.
- **Reason:** sip-gulp-chug was going to be public, so its README had its pz-tools references removed.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Branch names

- **Date:** 2026-12-05
- **Decision:** Branches get a category prefix (`feature/`, `fix/`, `docs/`), never `claude/`.
- **Reason:** This makes it easier to understand the scope of a branch at a glance.
- **Rejected:** The `claude/` prefix.
- **By:** Fungusfriend

### Pull requests and commits

- **Date:** Not recorded (standing rule, by 2026-12-05)
- **Decision:** PR descriptions stay under 4,000 characters. Fungusfriend merges PRs. Claude commits and pushes only
  when asked.
- **Reason:** Arbitrary limit, but it keeps PRs from growing so large they become difficult to comprehend. PRs outline
  each change, so it's a good place to do a complete review before merging.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Dev profiles separate from the play profile

- **Date:** 2026-12-05
- **Decision:** Dev game and server profiles live on C: under `C:\Development`. The play profile is never written to.
- **Reason:** I play about as often as I develop, and I don't want them to clash with each other. This way, I can play
  or do dev at any time, or even both at the same time.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### "Health from food timer"

- **Date:** 2026-12-05
- **Decision:** Docs and code call it the "health from food timer".
- **Reason:** It's the game's own name for it.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Bytecode dumper without a JDK

- **Date:** 2026-12-05
- **Decision:** `Dump-PzBytecode.ps1` uses its own C# javap (`PzJavap.cs`), compiled by Windows PowerShell. Output goes
  per game build to `PZ-Bytecode\build-<id>`.
- **Reason:** Claude was building a bytecode dumper each time it needed to check PZ code, so I had it make something
  persistent.
- **Rejected:** Switching to a JDK's javap ("Not now").
- **By:** Fungusfriend

### American spelling

- **Date:** 2026-12-06
- **Decision:** American spelling everywhere, e.g. "savoring".
- **Reason:** The game is set in the US.
- **Rejected:** British spelling ("savouring").
- **By:** Fungusfriend

### Deploy script

- **Date:** 2026-12-06
- **Decision:** `Deploy-PzMods.ps1` deploys to both the dev game profile and the dev server profile. `-NoSteam` targets
  the non-Steam profiles. It refuses the play profile, and refuses to write through junctions.
- **Reason:** The play profile is never written to (2026-12-05).
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Every real deploy needs confirmation

- **Date:** 2026-12-07
- **Decision:** Every real deploy, including a test run of the deploy script, needs Fungusfriend's confirmation. Tests
  use `-DryRun` or throwaway folders.
- **Reason:** Full control is necessary to confirm good tests.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Dev root setting

- **Date:** 2026-12-07
- **Decision:** A dev root path (`PZ_DEV_ROOT` or the default in `PzPaths.ps1`), defaulting to `C:\Development`.
- **Reason:** So the profiles can move later, for example when large Workshop mods need the space.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Per-mod TESTING.md

- **Date:** 2026-12-07
- **Decision:** Each mod's test cases and results go in its own `TESTING.md`. General multiplayer setup stays in
  pz-tools (`MP-TEST-SETUP.md`, `MP-TWO-CLIENTS.md`).
- **Reason:** Consistency helps understanding. The test setup is useful across all multiplayer mods.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Workshop pages

- **Date:** 2026-12-07
- **Decision:** Workshop pages follow `WORKSHOP-PAGE.md`. A page covers main and bonus features, compatibility,
  multiplayer vs single-player differences, known bugs, the GitHub link, and the AI disclosure, with only a short note
  on how the mod works. Fungusfriend provides the media. `workshop.txt` is the source of the page; the page is never
  edited on Steam only.
- **Reason:** Uploading from the game overwrites the Steam page with `workshop.txt`.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### AI disclosure

- **Date:** 2026-12-07
- **Decision:** Every Workshop page carries the AI disclosure, worded exactly as in `WORKSHOP-PAGE.md`.
- **Reason:** Most workshop pages disclose any AI usage with context about the author's own knowledge and experience.
  Potential users will want to know what they're getting into when installing one of my mods or asking for support.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### The bytecode dump is never committed or published

- **Date:** 2026-12-07
- **Decision:** The bytecode dump stays outside every repo and is never published.
- **Reason:** It is the game's code.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Two-client testing without Steam

- **Date:** 2026-12-07
- **Decision:** Multiplayer tests on one PC run the server and clients without Steam. Client B (`tester2`) is an
  ordinary player started without `-debug`. A third client, C, was added later for crowd tests.
- **Reason:** Two players on one PC need non-Steam mode. A client started with `-debug` can't join as an ordinary
  player.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Test server settings

- **Date:** 2026-12-07
- **Decision:** The dedicated server is launched through `java.exe` directly, with `-Ddebug`. LAN servers use
  `Open=true` with no port forwarding. The Steam test server uses `UPnP=false` and `Open=false`. `Mods=` starts empty;
  the template says "Leave `Mods=` empty to get a baseline for vanilla behavior first".
- **Reason:** Debug mode is a JVM property and `StartServer64.bat` forwards only two arguments. An empty `Mods=` gives
  a vanilla baseline before testing a mod.
- **Rejected:** Launching through `StartServer64.bat`.
- **By:** Fungusfriend

### Options sync

- **Date:** 2026-12-07
- **Decision:** `Sync-PzOptions.ps1` copies keys, volume, presets, FPS, and similar options from the play profile to the
  dev profiles. The play profile is the source and is only ever read. When in doubt, its options win.
- **Reason:** The play profile is never written to.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Workshop mods in the non-Steam profiles

- **Date:** 2026-12-07
- **Decision:** `Link-PzWorkshopMods.ps1` junctions Workshop mods from Steam's download into the non-Steam profiles, or
  copies them with `-Copy`.
- **Reason:** Non-Steam mode loads mods only from `<profile>\mods`, never from `Workshop`.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Options sync keeps `mpTextColor`

- **Date:** 2026-12-08
- **Decision:** `Sync-PzOptions.ps1` leaves `mpTextColor` alone by default (`-KeepKey`).
- **Reason:** A vanilla bug gives it a new random value every run.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Licenses

- **Date:** 2026-12-08
- **Decision:** Mods are GPL-3.0-or-later. pz-tools is MIT. The copyright holder is "Fungusfriend".
- **Reason:** Most mods on the Workshop use a similar license. My mods will be free, so the code should be open for
  anyone. pz-tools isn't a mod, so I treat it differently.
- **Rejected:** GPL-3.0-only for the mods.
- **By:** Fungusfriend

### What each mod contains for its license

- **Date:** 2026-12-08
- **Decision:** A `LICENSE` at the root and a second copy in `Contents\mods\<ModId>\LICENSE`. A copyright line and
  `SPDX-License-Identifier` header in each `.lua` and `.ps1`. A License section in the README and a `License:` line in
  `workshop.txt`.
- **Reason:** Only `Contents\` ships, and the GPL (section 4) needs the license to go with the code.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Ported game code is not GPL

- **Date:** 2026-12-08
- **Decision:** Code ported from the game (decompiled Java or vanilla Lua) goes in its own file, never in a GPL file.
  The file's header says it is not GPL and is (C) The Indie Stone, and carries a GPLv3 section 7 additional permission,
  repeated in the README. The README License section and the `workshop.txt` License line name the file.
- **Reason:** The code is The Indie Stone's, so it can't be released under the GPL.
- **Rejected:** Keeping ported code inside GPL files.
- **By:** Fungusfriend (flagged `chat-bubble-fix` `Text.lua`; Claude found the other files and Fungusfriend chose the
  same treatment for each)

### Measured game behaviour is not ported code

- **Date:** 2026-12-08
- **Decision:** Numbers and rules measured from the game and re-implemented in the mod's own code stay GPL. So do
  vanilla default values (e.g. `chat-bubble-fix` `Bubbles.FORMATS`).
- **Reason:** These are facts about the game, not its code.
- **Rejected:** None recorded.
- **By:** Claude, not explicitly approved (Fungusfriend didn't object)

### GitHub account renamed

- **Date:** 2026-12-08
- **Decision:** The GitHub account is "Fungusfriend", renamed from "Fungusface", matching the git author name.
- **Reason:** Fungusfriend is the handle I've been using everywhere for a long time. Fungusface is my old one.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### pz-tools is public

- **Date:** 2026-12-08
- **Decision:** pz-tools is public at `github.com/Fungusfriend/pz-tools`, and the mods may link to it. Before
  publishing, the Steam library path became a placeholder, each doc says what `C:\Development` stands for, the README
  got a Setup section, and `WORKSHOP-PAGE.md` was generalized with the house rules kept separate. The history was
  rewritten to a noreply email and pushed as a new repo; the private original is archived as `pz-tools-private`.
- **Reason:** Every mod's `TESTING.md`, and some READMEs and CLAUDE.md files, refer to pz-tools. Public, those
  references point to something readers can open.
- **Rejected:** Keeping pz-tools private and removing every reference to it from the public repos.
- **By:** Fungusfriend
- **Supersedes:** "pz-tools for personal use only" (2026-12-05).

### Mod repos are public

- **Date:** 2026-12-08
- **Decision:** sip-gulp-chug and snack-dine-gorge are public, each a new repo with rewritten history; the private
  originals are archived as `<repo>-private`. chat-bubble-fix, fungal-rp-chat, player-target-selection, and
  rp-item-manipulation are new public repos (they had no history).
- **Reason:** Making them public was always the plan, because these will be free public mods. I re-created repos
  with rewritten history to remove my personal email from it.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Record decisions in DECISIONS.md

- **Date:** 2026-12-08
- **Decision:** Each repo keeps a `DECISIONS.md`: one entry per decision with the date, decision, reason, rejected
  options, and who decided. Decisions for every repo go here in pz-tools.
- **Reason:** README and CLAUDE.md say what things do, not why, what was rejected, or who decided. A record of the
  decisions Fungusfriend made is also evidence of human authorship of AI-assisted code.
- **Rejected:** A full ADR folder (too much for mods this size). Repeating what README and CLAUDE.md already say (it
  would drift).
- **By:** Claude, accepted by Fungusfriend

### Superseded entries keep their heading anchor

- **Date:** 2026-12-09
- **Decision:** A superseded entry's heading gets only a strikethrough, as in `### ~~Old decision~~`. The ❌ moves from
  the heading to the **Status:** line, which becomes the entry's first line and links to what replaced it.
- **Reason:** GitHub builds a heading's anchor from its text. A leading ❌ changed the anchor (`#-old-decision`), so
  links to a superseded entry broke; a strikethrough doesn't change the text. The Status line at the top keeps the
  entry obvious.
- **Rejected:** Keeping the ❌ on the heading and pinning the old anchor with an `<a id>` tag (raw HTML, and a mistyped
  id fails silently). A `[!CAUTION]` alert under the heading (too heavy).
- **By:** Fungusfriend

### Merged PR branches are deleted automatically

- **Date:** 2026-12-09
- **Decision:** Every repo has "Automatically delete head branches" on, so GitHub deletes a PR's branch when it
  merges. New repos get it when they're created; `PZ-NOTES.md` says how.
- **Reason:** After the superseded-marker PRs merged, their branches had to be deleted by hand. GitHub has no
  account-wide default for the setting.
- **Rejected:** A settings-sync app such as Probot Settings to enforce it (a third-party app with write access to every
  repo, too much for seven repos).
- **By:** Fungusfriend (the setting on every repo); Claude, accepted by Fungusfriend (the rule for new repos)

### Scripts and docs in subfolders

- **Date:** 2026-12-09
- **Decision:** pz-tools keeps its scripts in `scripts\` (with `PzJavap.cs`) and its docs in `docs\`. `README.md`,
  `LICENSE`, and `DECISIONS.md` stay at the root, where the mod repos link to `DECISIONS.md`. `Deploy-PzMods.ps1` still
  looks for mod repos in the folder above pz-tools.
- **Reason:** Better organization. Keeps the file listing small when all you want to see are the scripts or the docs.
- **Rejected:** None recorded.
- **By:** Fungusfriend (Claude picked the folder names and what stays at the root)

### PZ-NOTES.md for public use

- **Date:** 2026-12-09
- **Decision:** `PZ-NOTES.md` is written for anyone using pz-tools, following the pattern of `WORKSHOP-PAGE.md`: general
  notes first, then a For assistants section (how an AI assistant should use the notes) and a House rules
  (Fungusfriend) section that others replace or delete. The decisions rule, the license convention, and the new-repo
  setting moved to the house rules.
- **Reason:** pz-tools is public.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Follow The Indie Stone's Modding Policy

- **Date:** 2026-12-09
- **Decision:** Every mod in these repos follows The Indie Stone's
  [Modding Policy](https://projectzomboid.com/blog/modding-policy/) and the PZ Terms and Conditions it sits under. The
  rules that affect mod work are summarized in `docs\PZ-NOTES.md` (Modding policy).
- **Reason:** The policy is required anyway. I put it in the repo mostly so Claude would follow it.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Ported game code is allowed under T&C 2.1

- **Date:** 2026-12-09
- **Decision:** Mods may ship code ported from the game. Section 2.1 of the PZ Terms and Conditions allows changing and
  distributing the game's files and contents, and the mods stay within its limits. Files with ported code are marked
  as The Indie Stone's and not covered by the mod's GPL (see the house rules in `docs\PZ-NOTES.md`).
- **Reason:** Section 2.1 explicitly allows distributing the base files; the "open source" limit is about making the
  game available to play or download, which a ported function kept out of the GPL doesn't do.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### No Workshop upload before in-game testing

- **Date:** 2026-12-09
- **Decision:** A mod is uploaded to the Workshop only after its `TESTING.md` cases have passed in game. Assistants
  don't upload or prepare an upload of an untested mod, even when asked; the rule has to change first. Recorded in the
  house rules of `docs\WORKSHOP-PAGE.md`.
- **Reason:** The house-rule AI disclosure says the mod was "Validated by thorough in-game testing", which pages for
  untested mods would contradict.
- **Rejected:** Allowing a different disclosure for mods still in testing; uploading with the mismatch.
- **By:** Fungusfriend

### ~~Client-side mods are installed on the server~~

- **Status:** ❌ Superseded 2026-12-13 by [Workshop pages: Technical Info, no client-side line](#workshop-pages-technical-info-no-client-side-line)
- **Date:** 2026-12-09
- **Decision:** Workshop pages and test cases treat a mod whose code is all client side as part of the server's mod
  list, never a per-player install. The `docs\WORKSHOP-PAGE.md` template line "Client side: each player who wants it
  needs it" was replaced.
- **Reason:** Clients can't run Workshop mods the server doesn't have, so the old line was misleading.
- **Rejected:** The old template wording.
- **By:** Fungusfriend

### Mild profanity is fine on Workshop pages

- **Date:** 2026-12-09
- **Decision:** Pages may keep mild profanity, such as `rp-item-manipulation`'s carving example "Bitch Stick".
- **Reason:** Low risk under the Modding Policy's offensive-content rule: the worst case is a warning, and the
  description can be changed then.
- **Precedent:** A check of Project Zomboid Workshop pages on 2026-12-09 confirmed it is common:
  - Three of the 30 most-subscribed mods have mild profanity: "that DAMN Library" (about 4.1M subscribers, the
    library behind every KI5 vehicle mod, mod ID `damnlib`), "Filibuster Rhymes' Used Cars!" ("a hell of a lot
    easier"), and "Better Sorting" ("WTF is "Item"?").
  - In two random pages of 30 (one of the most-subscribed list, one of the most-recent list), 1 page had any.
  - Title searches find many small mods named with "damn" ("Get In The Damn Car!", about 33k subscribers) and "hell"
    ("Hell Yeah Moodle"), and some with stronger words ("Drive 90's - A Shit Car Collection", about 32k subscribers).
  - Section 2.2.2 of the Modding Policy bans "intentionally offensive, abusive, obscene" content and doesn't mention
    profanity as such.

  The check didn't search for "bitch" itself, and precedent isn't permission: TIS and Valve can still act on reports.
- **Rejected:** Replacing the example with a clean one.
- **By:** Fungusfriend

### ~~Contributions: DCO sign-off, shared CONTRIBUTING.md~~

- **Status:** ❌ Superseded 2026-12-14 by
  [Contributions: DCO sign-off, guide in the `.github` repo](#contributions-dco-sign-off-guide-in-the-github-repo)
- **Date:** 2026-12-09
- **Decision:** Contributors agree to the repo's license, and for mods to the Steam Workshop upload licences, with a DCO
  sign-off on every commit (`git commit -s`). The rules live in one `CONTRIBUTING.md` in pz-tools. Each mod repo has a
  short `CONTRIBUTING.md` and a README Contributing section that link to it.
- **Reason:** Merging GPL code from others ends sole-copyright relicensing, and uploading grants The Indie Stone a
  permanent licence, so contributors must agree to both.
- **Rejected:** GPL only, with no sign-off (leaves the Workshop licence implied); a CLA (more admin, only needed to
  relicense).
- **By:** Claude, accepted by Fungusfriend

### ~~AI-generated contributions are allowed, with disclosure~~

- **Status:** ❌ Superseded 2026-12-13 by
  [AI-generated contributions disclose the tool and model](#ai-generated-contributions-disclose-the-tool-and-model)
- **Date:** 2026-12-09
- **Decision:** Contributions generated with AI are accepted. The pull request names the tool and model and which
  parts it generated. The contributor reviews and tests it, and signs off under the DCO as for their own code.
- **Reason:** I expect almost any contributions will be AI-generated. Plus, I've confirmed through experience that
  AI-generated code is generally of good quality. Naturally, human verification is expected.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Default branches change only through pull requests

- **Date:** 2026-12-09
- **Decision:** Every repo's default branch has a GitHub ruleset ("Protect default branch") that requires a pull
  request, with no approvals needed, requires the DCO check to pass, and blocks force pushes and deletion. It has no
  bypass, so it applies to the owner too. The ruleset is kept in `docs\default-branch-ruleset.json` for new repos.
- **Reason:** No direct pushes to the default branch, and no merge with an unsigned commit. Only accounts with write
  access can merge, and Fungusfriend is the only one, so a merge already needs Fungusfriend. Claude picked a ruleset
  over classic branch protection because rulesets can be exported and imported as JSON.
- **Rejected:** A required approval: GitHub doesn't allow approving your own pull request, so it would block every
  pull request opened from Fungusfriend's account, Claude's included. Revisit if collaborators get write access.
- **By:** Fungusfriend (Claude chose the ruleset settings)

### DCO app on every repo; every commit signed off

- **Date:** 2026-12-09
- **Decision:** The DCO GitHub app is installed on all of Fungusfriend's repos. Every commit uses `git commit -s`,
  including Fungusfriend's own and Claude's, not only outside contributions.
- **Reason:** Necessary for DCO enforcement, puts the contributor's name on each commit for transparency and
  responsibility, and it's easy to comply.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### ~~Workshop uploads are timed with the multiplayer server admin~~

- **Status:** ❌ Superseded 2026-12-13 by [Workshop uploads are timed with the server admin, except the first](#workshop-uploads-are-timed-with-the-server-admin-except-the-first)
- **Date:** 2026-12-09
- **Decision:** The time of each Workshop upload is agreed with the admin of the multiplayer server Fungusfriend
  coordinates with. Assistants remind Fungusfriend to coordinate once per release, when a mod gets close to an upload.
  Recorded in the house rules of `docs\WORKSHOP-PAGE.md`.
- **Reason:** A Workshop update makes the server restart to pick it up, and the restart shouldn't land at an
  inconvenient time.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Deploy-PzMods.ps1 -Remove undeploys named mods only

- **Date:** 2026-12-09
- **Decision:** `Deploy-PzMods.ps1 -Remove` deletes the folders a deploy of the named repos writes (`Workshop\<repo>`,
  or each `mods\<ModId>` with `-NoSteam`), with the deploy's play-profile, link, and Workshop id guards. Every guard is
  checked before anything is deleted, and links inside a deployed folder are removed without following them.
- **Reason:** Useful for setting up the environment precisely for test setups.
- **Rejected:** A "remove every mod" mode (Claude): a profile's `mods` and `Workshop` folders also hold the game's
  own files (`examplemod`, `default.txt`) and Workshop links from `Link-PzWorkshopMods.ps1`, so it would have to guess
  which folders are deployed ones.
- **By:** Fungusfriend (Claude proposed the scope)

### Deploy-PzMods.ps1 keeps the dev servers' Mods= line in step

- **Date:** 2026-12-09
- **Decision:** A deploy adds the mod's ModIds to `Mods=` in `<profile>\Server\servertest.ini` of the dev server
  profiles it targets (`PZ-Dev-Server`, `PZ-Dev-Server-NoSteam`), and `-Remove` takes them out. New ids go at the
  end; other entries keep their order and form. The ini is left alone, with a warning, when it doesn't exist yet or
  that server is running. `-SkipModsLine` opts out; `-ServerName` picks another ini.
- **Reason:** Makes deployment easier. Undeploying chat-bubble-fix left `Mods=ChatBubbleFix` behind. Skipping a
  running server (Claude): the server writes its ini from memory on `/changeoption` and world load
  (`ServerOptions.saveServerTextFile`, checked in build 26486631), which would undo the edit.
- **Rejected:** Changing the ini of any target that has a `Server\` folder (Claude): a client profile gets one too when
  it hosts a game. Refusing the whole deploy when the server runs (Claude): deploying to a running server and then
  restarting it is the usual loop, and its `Mods=` usually needs no change.
- **By:** Fungusfriend (Claude proposed the details)

### Suspend-PzClient.ps1 times lag spikes

- **Date:** 2026-12-09
- **Decision:** `scripts\Suspend-PzClient.ps1` freezes one dev client (found by its `-cachedir` on the command line)
  for an exact number of seconds, default 7, with `NtSuspendProcess`/`NtResumeProcess`, and resumes it in a `finally`
  block so Ctrl+C or a failure never leaves the game frozen. The client frozen is the viewer, the one that should
  lose sight of the others.
- **Reason:** Fungusfriend could not hit the lag window by hand in Resource Monitor: a frozen viewer drops remote
  players not heard from for over 5 s, and the server drops a silent connection at about 10 s. Two attempts that lost
  the connection were 16 s or longer, from the logs. 7 s sits between the two limits; freezing viewer B for 7 s
  reproduced chat-bubble-fix's bug.
- **Rejected:** Sysinternals PsSuspend (Claude): a separate download, and it still needs a timed wrapper. A stopwatch
  and Resource Monitor: the clicks alone add a second or two each way. Freezing the player to be lost (the speaker):
  the server sends a silent player's last state to nearby players every second, so nobody times them out; a 7 s
  freeze of A didn't reproduce the bug.
- **By:** Fungusfriend (Claude proposed the approach)

### mod.info has author, poster, icon, and url

- **Date:** 2026-12-10
- **Decision:** Every mod's `mod.info` has, besides `name`, `id`, `description`, and `versionMin`:
  `author=Fungusfriend`, a `poster=` and an `icon=` whose files exist, and
  `url=https://github.com/Fungusfriend/<repo>`. Recorded as a house rule in `docs\WORKSHOP-PAGE.md`.
- **Reason:** The PZwiki and API docs recommend these fields, and all seven mods had only the required ones, so the
  in-game mod list showed no author, image, or link. The `author` and `url` values (Claude) match the license headers
  and the Workshop page's Source link.
- **Rejected:** Not recorded.
- **By:** Claude, accepted by Fungusfriend

### Cloud sessions import PZ-NOTES.md through the setup script

- **Date:** 2026-12-11
- **Decision:** The Claude Code cloud environment's setup script writes `~/.claude/CLAUDE.md` with an `@` import of
  `/home/user/pz-tools/docs/PZ-NOTES.md`, plus a line pointing to the notes on GitHub for sessions without
  `pz-tools`. Cloud sessions select every PZ repo, `pz-tools` included. The script and its limits are in
  `docs\PZ-NOTES.md`, For assistants.
- **Reason:** Cloud sessions clone only the selected repos, so `project-zomboid\CLAUDE.md` never reaches them, and
  Fungusfriend had to tell each mobile session to use the notes. The docs say the setup script runs before Claude Code
  starts. Two probe sessions showed the same clone path, and a test session answered from the notes without reading
  any file. Importing from the clone (Claude) picks up changes to the notes as soon as the clone has them. Checked
  2026-12-11: each session updates the clones from the environment snapshot when it starts. A session started after
  pz-tools#21 was merged, about 18 hours after the snapshot was made, had that merge and quoted the notes' new cloud
  section without reading any file.
- **Rejected:** A `SessionStart` hook in each mod repo (Claude): sessions with several repos don't run repo hooks, hook
  output over 10,000 characters is cut, and the notes are about 17 KB. Copying the notes into `~/.claude/CLAUDE.md` in
  the script (Claude): the copy lives in the snapshot, which is rebuilt only every two days or so. An `@` import in
  each repo's `CLAUDE.md`, or a copy or submodule of the notes in each repo (Claude): a repo's `CLAUDE.md` loads only
  once Claude works in that repo, every new repo needs it, and copies drift.
- **By:** Fungusfriend (Claude proposed the approach)

### Work-in-progress caution in mod READMEs

- **Date:** 2026-12-11
- **Decision:** Each mod's `README.md` has a GitHub `[!CAUTION]` block right under its title saying the mod is a work
  in progress and has not been fully tested yet. `workshop.txt` gets no such warning.
- **Reason:** The README block makes it obvious the mod is a WIP as soon as someone lands on the page. No Workshop
  warning: a mod isn't uploaded before it's fully tested
  ([No Workshop upload before in-game testing](#no-workshop-upload-before-in-game-testing)), so a Workshop page never
  describes an untested mod.
- **Rejected:** The same warning in `workshop.txt` (Claude), for the reason above.
- **By:** Fungusfriend

### ~~Sign-offs come from a human, never from Claude~~

- **Status:** ❌ Superseded 2026-12-11 by
  [Cloud sessions commit as Claude; Fungusfriend signs off before the pull request](#cloud-sessions-commit-as-claude-fungusfriend-signs-off-before-the-pull-request).
- **Date:** 2026-12-11
- **Decision:** Commit with `git commit -s` as long as the session is running as a human (git's `user.name` and
  `user.email` are a person's). Otherwise, require a sign-off: a session running as Claude, such as a cloud session,
  commits without `-s`, and Fungusfriend re-authors and signs off its commits before the pull request merges. This
  replaces the "and Claude's" part of
  [DCO app on every repo; every commit signed off](#dco-app-on-every-repo-every-commit-signed-off); the rest of that
  entry stands.
- **Reason:** Sign-offs must be done by a human. Cloud sessions had signed off commits as
  `Claude <noreply@anthropic.com>` (chat-bubble-fix `ce7c8cf` and `01bec46`, fungal-rp-chat `68e49db`), and the DCO
  app passed them because it only checks that the sign-off matches the commit's author.
- **Rejected:** Not recorded.
- **By:** Fungusfriend

### Offline tests belong in the repo

- **Date:** 2026-12-11
- **Decision:** Any offline test that could catch a bug goes in the mod's `tests` folder, also for code that calls the
  game (with the game API stubbed). Checks written to verify a change are kept there, not in scratch files.
  `PZ-NOTES.md` says so under Layout and For assistants.
- **Reason:** Offline unit tests that could catch potential issues belong in the repo, and should be encouraged.
  Came up when Claude kept its checks of fungal-rp-chat's `ChatHooks.lua` in a scratch file, reading that repo's
  "no game calls, so the offline tests cover them" (a rule for `Text.lua` and `Rules.lua`) as a limit on what the
  tests may cover.
- **Rejected:** Not recorded.
- **By:** Fungusfriend

### Link-PzWorkshopMods.ps1 keeps the dev servers' Mods= line in step

- **Date:** 2026-12-11
- **Decision:** `Link-PzWorkshopMods.ps1` updates `Mods=` the same way `Deploy-PzMods.ps1` does, with the same
  `-ServerName` and `-SkipModsLine` and the same skips (no ini, running server). It adds the ModIds it put in place
  in a dev server profile, linked, copied, or already up to date, but not one skipped because another folder holds
  its name. `-Remove` takes out the ModIds whose link or copy it removed, and those of the item with no folder in that
  profile; a ModId whose folder holds something else, such as a dev copy from `Deploy-PzMods.ps1`, keeps its entry.
  `Map=` stays manual. The `Mods=` code moved from `Deploy-PzMods.ps1` to `scripts\PzServerIni.ps1`, shared by both.
- **Reason:** Makes deployment and dev setup easier. Which ModIds are added or taken out (Claude): an entry follows the
  folder the server would load, so a skipped or kept folder that isn't the Workshop item's doesn't change `Mods=`.
- **Rejected:** Not recorded.
- **By:** Fungusfriend (Claude proposed the details)

### Cloud sessions commit as Claude; Fungusfriend signs off before the pull request

- **Date:** 2026-12-11
- **Decision:** Commit with `git commit -s` only when git's `user.name` and `user.email` are a person's, as in local
  sessions. A cloud session commits as usual, with Claude as the author and no sign-off. Before a pull request is
  opened, Fungusfriend re-authors and signs off those commits, so a cloud session pushes its branch and leaves opening
  the pull request to Fungusfriend. Supersedes
  [Sign-offs come from a human, never from Claude](#sign-offs-come-from-a-human-never-from-claude), which had the
  sign-off added before the pull request merges.
- **Reason:** Fungusfriend can't see a cloud session's changes before they're committed and pushed, and can't sign
  off on changes not yet seen.
- **Rejected:** Cloud sessions committing with Fungusfriend's name and email, set by `GIT_AUTHOR_*` and
  `GIT_COMMITTER_*` variables on the cloud environment (Claude), for the same reason.
- **By:** Fungusfriend

### Cloud sessions rename their branch before the first push

- **Date:** 2026-12-11
- **Decision:** A cloud session renames its `claude/...` branch to a `feature/`, `fix/`, or `docs/` branch before the
  first push, and doesn't push a branch that has no commits. `PZ-NOTES.md` says so under For assistants.
- **Reason:** Cloud sessions start on a `claude/...` branch, which [Branch names](#branch-names) rules out. Empty
  branches would be messy, and excluding them avoids possible problems.
- **Rejected:** Not recorded.
- **By:** Fungusfriend

### PZ-NOTES.md For assistants keeps only what sessions need every time

- **Date:** 2026-12-11
- **Decision:** The cloud-session bullet under For assistants in `PZ-NOTES.md` keeps only what a session needs to know
  while it works. The one-time setup (the setup script, how to check it, and when it runs) moved to step 5 of the
  README's Setup section.
- **Reason:** The setup script is already in place, so assistants don't need to put it there, and they probably
  couldn't. Moving it to the README rather than deleting it (Claude): people copying the setup still need it.
- **Rejected:** Not recorded.
- **By:** Fungusfriend (Claude moved the setup to the README, not explicitly approved)

### PZ-NOTES.md has a Game behavior section

- **Date:** 2026-12-12
- **Decision:** `PZ-NOTES.md` has a Game behavior section, before In-game testing gotchas, for how the game works
  where it matters to mods. It holds the chat bubble garbling rules, and the notes moved there: clients only run the
  server's mods, Lua load order, walking doesn't cancel eating, and remote player timeouts (split from the
  freeze-the-viewer gotcha, which keeps the testing steps).
- **Reason:** That information is for designing mods and explaining how a mod changes vanilla behavior, not a testing
  gotcha.
- **Rejected:** Adding the garbling rules as an in-game testing gotcha (Claude's proposal).
- **By:** Fungusfriend (Claude chose which notes moved)

### PZ-NOTES.md has a Testing and development tips section

- **Date:** 2026-12-12
- **Decision:** `PZ-NOTES.md` has a Testing and development tips section, before In-game testing gotchas, for
  commands and techniques that help testing and development. It holds the god mode commands (split from the god mode
  note, whose effects on a test stay a gotcha) and the freeze-the-viewer steps, moved from the gotchas.
- **Reason:** Every mod should be thoroughly tested. Development tips are useful for creating PZ mods in general.
- **Rejected:** Not recorded.
- **By:** Fungusfriend (Claude chose which notes moved)

### Link-PzWorkshopMods.ps1 -List shows every folder's mod.info id

- **Date:** 2026-12-12
- **Decision:** `-List` shows the folder name and the `mod.info` id of every entry in a profile's `mods` folder, as
  columns headed `Target`, `ModId`, and `What`, whether or not they match (`-` when there's no id to read). `What`
  is a link and where it points, a Workshop copy, `folder` for any other directory, or `not a mod` for anything else,
  such as a file.
- **Reason:** ModId is the part that uniquely identifies a mod.
- **Rejected:** Showing the id only when it differs from the folder name (Claude's first version).
- **By:** Fungusfriend

### pz-tools has offline tests in plain PowerShell

- **Date:** 2026-12-12
- **Decision:** pz-tools' scripts have offline tests in `tests\`, run by `tests\run-tests.ps1`: every `test_*.ps1`,
  each in its own PowerShell process, with a small shared harness (`tests\TestLib.ps1`) instead of a test framework.
  The tests run the scripts against throwaway repos, profiles, and a fake Steam library in `%TEMP%`, with `USERPROFILE`
  and `PZ_DEV_ROOT` pointing there.
- **Reason:** No install needed: they run on the Windows PowerShell 5.1 every Windows PC has, like the mods'
  `tests\run-tests.ps1`. Pester's mocks wouldn't reach into the scripts anyway, since each script dot-sources its
  helpers again.
- **Rejected:** Pester 5 (needs `Install-Module` from the PowerShell Gallery on every machine that runs the tests);
  Pester 3.4, which ships with Windows (old syntax, no longer maintained).
- **By:** Claude, accepted by Fungusfriend

### Known bugs get expected-failure tests

- **Date:** 2026-12-12
- **Decision:** A bug found but not fixed yet gets a test of the right behavior, marked `-KnownBug`, with a comment
  saying what goes wrong. It shows as `KNOWN` and doesn't fail the run while it fails; once it passes it fails the run,
  so the fix also removes the mark. Tests that step around such a bug point to its `-KnownBug` test.
- **Reason:** The suite stays green, so a new failure stands out; the bug stays on record in the code rather than
  only in a pull request; and the fix has to update the test.
- **Rejected:** Comments at the tests that step around the bug, without a test (nothing fails when the bug is fixed
  or gets worse). Leaving the tests to the fix's pull request (nothing records the bug if the fix doesn't happen).
  Tests that fail until the bug is fixed (a red suite hides new failures).
- **By:** Claude, accepted by Fungusfriend

### Mods keep an empty common folder with a .gitkeep

- **Date:** 2026-12-12
- **Decision:** Each mod keeps its `Contents\mods\<ModId>\common\` folder even when nothing else is in it, with an
  empty `.gitkeep` so Git tracks the folder. The `.gitkeep` files came with each repo's first commit; this entry
  records keeping them.
- **Reason:** `common\` is part of the Build 42 mod layout, and it isn't known for sure that the game works without
  it. The mod list, mod setup, and Workshop upload code read in build 26486631 didn't need the folder, but that wasn't
  tested in game, and other builds may differ.
- **Rejected:** Removing the `.gitkeep` files and leaving out empty `common\` folders.
- **By:** Claude, accepted by Fungusfriend

### -Remove -ModId removes all broken links of an item that's gone

- **Date:** 2026-12-12
- **Decision:** When a Workshop item isn't downloaded any more, `Link-PzWorkshopMods.ps1 -Remove -ModId` counts
  every broken link into that item's folder as matching, so it removes all of them, whichever ids `-ModId` names.
- **Reason:** A broken link has no `mod.info` left, so nothing tells which of the item's mods it was, and it loads
  nothing anyway.
- **Rejected:** Not recorded.
- **By:** Claude, accepted by Fungusfriend

### Mod versions: modversion=, a tag per release, and a changelog

- **Date:** 2026-12-12
- **Decision:** Each mod tracks its version three ways: `MAJOR.MINOR.PATCH` in `modversion=` in its `mod.info`, an
  annotated Git tag `vX.Y.Z` on the released commit, and a `CHANGELOG.md` at the repo root (outside `Contents\`).
  Mods not on the Workshop yet start at `0.1.0`. Every update bumps `modversion=`: any change that changes how
  something works, fixes something, or changes how a test might be read. MINOR is for updates that add, remove, or
  significantly change features; PATCH for bug fixes and changes that don't affect mechanics (e.g. a label typo);
  MAJOR only for changes that can break things for players (saves, sandbox options, the mod id or `require=`, a
  removed feature people rely on, the multiplayer setup); a big overhaul that does none of these is MINOR. Between
  releases the bump is all. A release (a Workshop upload) ships the version `modversion=` already has, except the
  first release, which is `1.0.0`; it adds a changelog entry headed `## X.Y.Z (Month Day, Year)` and tags `main`,
  then deploys the tag with `Deploy-PzMods.ps1 -Ref`, which warns if a `v*` tag doesn't match `modversion=`, and
  uploads. Each mod's offline tests check that `modversion=` is `MAJOR.MINOR.PATCH`. The full rules are in
  `docs\PZ-NOTES.md` (house rules).
- **Reason:** The game reads `modversion=` and shows it in the Mods screen's Version row (build 26486631); the
  `version=1` line in `workshop.txt` is that file's format version, so the mod's version can't go there. Deploying the
  release tag before uploading makes the upload match the tag. A changelog entry can be pasted into the upload
  screen's change notes.
- **Rejected:** Not recorded.
- **By:** Claude, accepted by Fungusfriend

### ~~Workshop pages: Technical Info, no client-side line~~

- **Status:** ❌ Superseded 2026-12-15 by [Workshop pages: Technical Info is optional](#workshop-pages-technical-info-is-optional)
- **Date:** 2026-12-13
- **Decision:** `docs\WORKSHOP-PAGE.md` no longer asks a page or `mod.info` description to say whether a mod is client
  side or server and client, or that the server must have it. The "Single player and multiplayer" section becomes
  "Technical Info" (a heading such as "Technical Info and Testing" is fine), kept on every page; saying whether the
  mod works in single player, multiplayer, or both is recommended there, not required. Pages still never call a mod a
  per-player install, and test cases still put client-side mods in the server's `Mods=`. This also makes the
  multiplayer vs single-player differences in [Workshop pages](#workshop-pages) optional.
- **Reason:** Most players know a client can only join a server whose mods match theirs; that applies to every mod
  on the Workshop, so it isn't specific to any one, and "client-side code" means little to the average player.
  Technical Info is a wider category that single player and multiplayer differences usually fit into. Some mods,
  such as chat-bubble-fix, only matter in multiplayer, where the distinction adds nothing.
- **Rejected:** Keeping both requirements (Claude flagged chat-bubble-fix's page for breaking them).
- **By:** Fungusfriend

### Preview image and poster from an HTML page

- **Date:** 2026-12-13
- **Decision:** A mod's text-logo `preview.png` (512×512) and `mod.info` poster (256×256) are rendered from an HTML
  page in the repo, `art\preview.html`, by `scripts\Export-PzPreview.ps1` with headless Microsoft Edge. Pages start
  from `templates\preview.html`; each mod sets its own font, colors, and font settings. The font's license must allow
  making images with it, and the page credits it. `docs\WORKSHOP-PAGE.md` has the steps. First used for
  chat-bubble-fix.
- **Reason:** The image can be made again and tracked in git, a change is one edit away, every setting of a variable
  font works, and the poster is drawn sharp from the same page.
- **Rejected:** Drawing it by hand in a design program (Figma, Inkscape, Photopea, GIMP). Offered by Claude.
- **By:** Claude, accepted by Fungusfriend

### Workshop uploads are timed with the server admin, except the first

- **Date:** 2026-12-13
- **Decision:** The time of each Workshop upload is agreed with the admin of the multiplayer server Fungusfriend
  coordinates with, except a mod's first upload. Assistants remind Fungusfriend to coordinate once per release, when a
  mod gets close to an upload, but not before a first upload. Recorded in the house rules of `docs\WORKSHOP-PAGE.md`
  and the release steps in `docs\PZ-NOTES.md`.
- **Reason:** A Workshop update makes the server restart to pick it up, and the restart shouldn't land at an
  inconvenient time. A first upload causes no restart, since no server runs the mod yet.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Changelog entries name the version in their text

- **Date:** 2026-12-13
- **Decision:** The text under each `CHANGELOG.md` entry's heading starts with the version, as
  `vX.Y.Z - <summary>` (e.g. `v1.0.0 - First release.`), as well as the `## X.Y.Z (Month Day, Year)` heading. Each
  paragraph and bullet of that text is one unwrapped line. Recorded in the house rules of `docs\PZ-NOTES.md` and in
  `docs\WORKSHOP-PAGE.md`. Adds to
  [Mod versions: modversion=, a tag per release, and a changelog](#mod-versions-modversion-a-tag-per-release-and-a-changelog).
- **Reason:** The entry's text is pasted into the upload's change notes, and Steam heads each change note itself, so
  the version heading doesn't reach the Workshop page. Pasting chat-bubble-fix 1.0.0's wrapped lines ran five pairs
  of words together in its change notes.
- **Rejected:** Not recorded.
- **By:** Fungusfriend (version format); Claude, accepted by Fungusfriend (unwrapped lines)

### AI disclosure in pull requests: "Assisted by"

- **Date:** 2026-12-13
- **Decision:** Pull requests made with Claude carry the AI disclosure in its own section, containing only
  `Assisted by [Claude Code](https://claude.com/claude-code) (Claude Opus 5.5)`, naming the model actually used. It
  applies to every repo, not only these. Commits keep their `Co-Authored-By:` trailer. Each repo's `DECISIONS.md`
  records what the author did and what Claude did.
- **Reason:** The previous wording seemed to suggest Claude was responsible for nearly everything going into a repo.
  "Assisted by" limits confusing interpretations. A merge implies the author reviewed and approved each change.
- **Rejected:** The previous one-line `Written with [Claude Code](...) (<model>).`
- **By:** Fungusfriend

### AI-generated contributions disclose the tool and model

- **Date:** 2026-12-13
- **Decision:** Contributions generated with AI are accepted. The pull request names the tool and model; it no longer
  says which parts the AI generated. Contributors may add an entry to `DECISIONS.md` for decisions they made or
  accepted, and why. The contributor reviews and tests it, and signs off under the DCO as for their own code.
  Recorded in `CONTRIBUTING.md`.
- **Reason:** Specifying what an AI generated is often misleading. It's better to mark the disclosure with generic
  language and track specific decisions in a DECISIONS.md file like this one.
- **Rejected:** Naming which parts the AI generated (the superseded rule).
- **By:** Fungusfriend

### Deploy-PzMods.ps1 takes mod ids, looked up first; mod ids match case

- **Date:** 2026-12-13
- **Decision:** `Deploy-PzMods.ps1 -Mod` takes mod ids as well as repo folder names, so `ChatBubbleFix` and
  `chat-bubble-fix` pick the same repo. Mod ids are looked up first. An id is the `id=` in the `mod.info` of a mod
  folder under a repo's `Contents\mods` (the folder name when there's none), read from the working tree, matching case,
  so ids that differ only in case pick different repos; repo folder names ignore case. A name that is one repo's mod id
  and another repo's folder picks the repo with the id, with a warning. An id in more than one repo is an error, unless
  one of those repos has that folder name. A repo is deployed whole, and once, whichever of its ids are given: an id
  picks its repo, not only that mod. Every name is resolved before anything is deployed; a name that matches an id only
  when case is ignored fails with the id as a hint. The other scripts match ids in their own case too:
  `Update-PzModsLine` (`PzServerIni.ps1`) adds and removes them only in their own case,
  `Link-PzWorkshopMods.ps1 -Remove` keeps an id in `Mods=` only for a folder with that id in that case, and
  `Link-PzWorkshopMods.ps1 -ModId` matches ids only in their own case (folder names in any case).
- **Reason:** Mod ids, and deploying the whole repo: not recorded. Matching case: the game's mod ids are case-sensitive
  (looked up in a `HashMap`, `ChooseGameInfo.getModDetails` and `ZomboidFileSystem.getModDir`, build 26486631).
- **Rejected:** Deploying only the mod whose id is given: everywhere, or only with `-NoSteam` and `-Remove`, keeping
  Steam-mode deploys whole so the upload staging folder matches one source.
- **By:** Fungusfriend (mod ids, looked up first, matching case, the whole repo); Claude (ambiguity and duplicate
  handling, the case hint)

### Compare-PzBytecode.ps1 compares dumps member by member

- **Date:** 2026-12-14
- **Decision:** `scripts\Compare-PzBytecode.ps1` compares two bytecode dumps (by default the two newest builds) and
  lists per class the methods and fields added, removed, or changed, or with `-Method` prints one method's bytecode
  diff (through `git diff --no-index`). It ignores source line markers, bytecode offsets, branch and switch targets,
  exception table ranges, local variable slot numbers, and the `Code:` size line; constants, references,
  annotations, and declarations still count. Tested in `tests\test_Compare-PzBytecode.ps1` on dumps written by the
  test.
- **Reason:** Not recorded.
- **Rejected:** None recorded.
- **By:** Claude (proposed, and what it ignores), accepted by Fungusfriend

### `main` is the development branch; releases are tags with a GitHub Release

- **Date:** 2026-12-14
- **Decision:** In every mod repo, `main` is the development branch: pull requests merge into it when they're ready,
  so it can be ahead of the Workshop, and a merge releases nothing. A release stays the annotated tag `vX.Y.Z` (see
  [Mod versions: modversion=, a tag per release, and a changelog](#mod-versions-modversion-a-tag-per-release-and-a-changelog)),
  and after the upload gets a GitHub Release made from the tag, titled `<Mod name> X.Y.Z`, with the changelog entry's
  text as its notes and a last line linking the Workshop item. Each mod's README has a Versions section saying the Workshop item changes only on a release,
  linking the Releases page and `CHANGELOG.md`, and saying `main` can have unreleased changes. Recorded in
  `docs\PZ-NOTES.md` (house rules).
- **Reason:** Readers on GitHub could take `main` for the version on the Workshop. The Workshop link: a GitHub Release
  always offers the repo's source archives, which players could take for an installable download.
- **Rejected:** Developing in a fork and merging into `main` only on a release: a fork isolates nothing a branch
  doesn't, and adds a second remote and cross-repo pull requests. A `develop` branch with `main` holding the last
  release (git-flow): two long-lived branches, merge-backs, and rulesets on both, and `develop` would become the default
  branch, showing unreleased code anyway.
- **By:** Claude (proposed), accepted by Fungusfriend

### Contributions: DCO sign-off, guide in the `.github` repo

- **Date:** 2026-12-14
- **Decision:** Contributors agree to the repo's license, and for mods to the Steam Workshop upload licences, with a DCO
  sign-off on every commit (`git commit -s`), as before. The contributing guide moves from pz-tools to
  `CONTRIBUTING.md` in the public [`Fungusfriend/.github`](https://github.com/Fungusfriend/.github) repo, which GitHub
  uses for every Fungusfriend repo that has no `CONTRIBUTING.md` of its own. The repos' short `CONTRIBUTING.md` stubs
  and pz-tools' copy are removed; each README's Contributing section links the guide there. Its links into pz-tools
  are absolute. The `.github` repo has the default-branch ruleset and deletes merged branches, like the other repos,
  and its decisions are recorded here.
- **Reason:** One file to maintain instead of one per repo, and readers get the full guide, not a stub. DCO sign-off:
  merging GPL code from others ends sole-copyright relicensing, and uploading grants The Indie Stone a permanent
  licence, so contributors must agree to both.
- **Rejected:** Keeping the stubs (a copy per repo to keep in step). A script or GitHub Action copying the full guide
  into every repo (shows in clones and on each repo's front page, but each change still takes a pull request per
  repo). A symlink or submodule to pz-tools' copy (GitHub doesn't follow either for this file). For the sign-off: GPL
  only, with no sign-off (leaves the Workshop licence implied); a CLA (more admin, only needed to relicense).
- **By:** Fungusfriend (one shared guide); Claude (the `.github` repo, proposed), accepted by Fungusfriend

### Repo rules move to the `.github` repo

- **Date:** 2026-12-14
- **Decision:** The house rules on recording decisions, commit sign-off, and the DCO, deleting merged branches, and the
  default-branch ruleset move from `docs\PZ-NOTES.md` to `docs/MAINTAINING.md` in
  [`Fungusfriend/.github`](https://github.com/Fungusfriend/.github), and `docs\default-branch-ruleset.json` moves to
  that repo's `docs/`. PZ-NOTES' House rules section links them. The `CLAUDE.md` in the folder that holds the repos
  imports `MAINTAINING.md` from a clone of `.github` next to `pz-tools`, and the cloud setup script in the README
  imports it from the `.github` clone. Decisions for every repo still go in pz-tools' `DECISIONS.md`.
- **Reason:** These rules aren't specific to Project Zomboid, so they can cover every Fungusfriend repo.
- **Rejected:** Keeping them in PZ-NOTES; a copy in `.github` with PZ-NOTES linking to it (two copies to keep in
  step).
- **By:** Claude (proposed), accepted by Fungusfriend

### Shared issue forms and SUPPORT.md

- **Date:** 2026-12-14
- **Decision:** The `.github` repo holds a Bug report form (mod version, game build, where it happens, other mods
  (optional), steps, expected and actual, `console.txt` errors) and a Feature request form, as
  `.github/ISSUE_TEMPLATE/pz_mod_bug_report.yml` and `pz_mod_feature_request.yml`, and a `SUPPORT.md` that asks
  players to open an issue in the mod's repo. GitHub uses them for every repo without its own. Blank issues stay
  enabled.
- **Reason:** Players will report issues on the Workshop page either way, but this encourages a more formal report,
  especially with a form to fill in.
- **Rejected:** None recorded.
- **By:** Claude (proposed), accepted by Fungusfriend (adding the Feature request form, and `SUPPORT.md` pointing to
  the mod's repo; the `pz_mod_` prefix; other mods optional); Claude (form fields, blank issues enabled)

### Shared pull request templates

- **Date:** 2026-12-14
- **Decision:** The `.github` repo holds two pull request templates, each with Summary, Testing, a checklist
  (sign-off, README updated, others' material linked with permission), and AI disclosure. The generic
  `.github/pull_request_template.md` fills in every new pull request. The mods' template,
  `.github/PULL_REQUEST_TEMPLATE/pz_mod_pull_request_template.md`, asks for offline tests and which `TESTING.md` cases
  ran where, and its checklist adds `workshop.txt`; the contributing guide gives the address that opens a pull
  request with it (`?quick_pull=1&template=pz_mod_pull_request_template.md`).
- **Reason:** Fungusfriend's tests: a template in `PULL_REQUEST_TEMPLATE/` isn't applied by itself, even named
  `pull_request_template.md`, while `.github/pull_request_template.md` is; the `template` parameter picks the mods'
  template from the `.github` repo.
- **Rejected:** Both templates in `PULL_REQUEST_TEMPLATE/` (no template filled in by default).
- **By:** Claude (proposed, sections and checklist), accepted by Fungusfriend; Fungusfriend (the `pz_mod_` prefix,
  the generic template, where each lives, and the address link)

### Workshop pages ask for bug reports as GitHub issues

- **Date:** 2026-12-14
- **Decision:** Every mod's Workshop page gets a Bug reports and ideas section, before Source, asking players to open an
  issue on GitHub through a link to the repo's `issues/new/choose` page, where the shared issue forms are offered. The
  Source line drops "bug reports". `docs\WORKSHOP-PAGE.md` adds the section to its content list, template, checklist,
  and house rules.
- **Reason:** Most players never visit GitHub, so the Workshop page is where they need to be told; GitHub issues with a
  form get more formal reports than Workshop comments.
- **Rejected:** None recorded.
- **By:** Claude (proposed, and placement), accepted by Fungusfriend; Fungusfriend (wording)

### ~~Workshop AI disclosure reworded~~

- **Status:** ❌ Superseded 2026-12-21 by
  [Workshop AI disclosure without a model version](#workshop-ai-disclosure-without-a-model-version).
- **Date:** 2026-12-15
- **Decision:** The Workshop pages' AI disclosure, still worded exactly as in `docs\WORKSHOP-PAGE.md` (see
  [AI disclosure](#ai-disclosure)), becomes: "Assisted by Claude Opus 5.5. The AI reads PZ bytecode and writes code,
  docs, commits, and pull requests on my behalf. Everything it generates, I review. I test my mods thoroughly before
  upload. I'm an experienced software developer, and I ensure it applies good coding and security practices." The
  no-upload-before-testing house rule now rests on "I test my mods thoroughly before upload".
- **Reason:** Not recorded.
- **Rejected:** The previous "Generated with Claude Opus 5.5. Validated by thorough in-game testing and code review.
  ..." wording.
- **By:** Fungusfriend

### pz-tools scripts have versions

- **Date:** 2026-12-15
- **Decision:** Each file in pz-tools' `scripts\` (the `.ps1` scripts, the dot-sourced helpers, and `PzJavap.cs`) has
  its own `MAJOR.MINOR.PATCH` version in a `Version:` comment line right after its license lines, starting at
  `1.0.0`. Every change to a file bumps its version in the same commit; MAJOR when an existing command line stops
  working or does something different, MINOR for additions, PATCH for fixes and changes that don't change behavior.
  No releases, tags, or changelog. `tests\test_Repo.ps1` checks the line's format. The rules are in the README,
  Versions. `PzJavap.cs` also carries its version in an `AssemblyInformationalVersion` attribute, which
  `tests\test_Dump-PzBytecode.ps1` checks against its `Version:` line. `Dump-PzBytecode.ps1` writes its own version
  and the compiled disassembler's into each dump's `_dump-info.txt`.
- **Reason:** The scripts won't be released, but a version helps locate bugs and mark when features were added. The
  attribute makes the disassembler's version readable at runtime, which a comment isn't.
- **Rejected:** PowerShell's `<#PSScriptInfo#>` block: `Test-ScriptFileInfo` requires a GUID, author, and description
  too (about 30 lines per file as `New-ScriptFileInfo` lays it out), the dot-sourced helpers would need help blocks
  added for the description, and it can't go in `PzJavap.cs`.
- **By:** Fungusfriend (versions, starting at 1.0.0; the attribute; versions in `_dump-info.txt`); Claude (header
  line, bump rules), accepted by Fungusfriend

### Lua language server: per-repo globals, real stub signatures, marked overrides

- **Date:** 2026-12-15
- **Decision:** Each mod repo has a `.luarc.json` at its root for the Lua language server (sumneko.lua in VS Code)
  that lists, in `diagnostics.globals`, the game globals the mod and its tests use. Test stubs of game functions take
  the same parameters as the game's (checked in vanilla Lua or the bytecode dump), so the server doesn't read a call's
  arguments as too many. Each place a mod replaces a vanilla function gets a
  `---@diagnostic disable-next-line: duplicate-set-field` line above it, since the override is deliberate.
- **Reason:** The server had no definitions for the game's API, so it took test stubs as the game's definitions and
  reported false problems: duplicate fields where a mod and its test both set a vanilla function, and wrong argument
  counts where a stub took fewer parameters than the game.
- **Rejected:** Leaving `tests\` out of the server's workspace (more undefined-global warnings in mod code, fewer
  checks in tests); turning off `duplicate-set-field` and `redundant-parameter` (also hides real mistakes); a
  third-party PZ type-definition library (another author's, and goes stale after game updates).
- **By:** Fungusfriend (globals, stub signatures, override markers); Claude (`runtime.version` set to Lua 5.1 in each
  `.luarc.json`, as Kahlua is Lua 5.1)

### Workshop pages: Technical Info is optional

- **Date:** 2026-12-15
- **Decision:** In `docs\WORKSHOP-PAGE.md`, Technical Info is an optional section, kept only for technical details
  players would want (such as who sees what, or single player and multiplayer differences). A short summary of the
  tests doesn't earn it a place. Compatibility and Known issues stay on every page. The rest of
  [the earlier decision](#workshop-pages-technical-info-no-client-side-line) stands: pages don't say whether a mod is
  client side or that the server must have it, never call a mod a per-player install, and test cases still put
  client-side mods in the server's `Mods=`.
- **Reason:** No one will care to read a short description of the tests. Players who want test info want the
  details, and those are on GitHub.
- **Rejected:** Keeping Technical Info on every page (Claude flagged sip-gulp-chug's page for dropping it).
- **By:** Fungusfriend

### Workshop pages: Technical info heading in sentence case

- **Date:** 2026-12-16
- **Decision:** The guide's section is "Technical info", with the second word lowercase, in its section list and
  template.
- **Reason:** Like the other headings.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Workshop pages: preview in Steam Text Editor

- **Date:** 2026-12-16
- **Decision:** `docs\WORKSHOP-PAGE.md` advises previewing a page in Steam Text Editor
  (https://daug32.github.io/SteamTextEditor/) before uploading, and its checklist asks for it.
  `scripts\Convert-PzWorkshopText.ps1` takes the page's text out of `workshop.txt` without the `description=`
  prefixes and, with `-Add`, puts edited text back with them.
- **Reason:** To preview how Steam renders the page.
- **Rejected:** None recorded.
- **By:** Fungusfriend (the advice, a script for the prefixes); Claude (the script's design: output, file, or
  clipboard, `-Add` refusing empty or already-prefixed text, and the checklist item)

### Workshop AI disclosure without a model version

- **Date:** 2026-12-21
- **Decision:** The Workshop pages' AI disclosure, still worded exactly as in `docs\WORKSHOP-PAGE.md` (see
  [AI disclosure](#ai-disclosure)), starts "Assisted by Claude." instead of "Assisted by Claude Opus 5.5."; the rest of
  the text is unchanged. Pull requests and commit messages (the `Co-Authored-By:` line) still name the model (see
  [AI disclosure in pull requests](#ai-disclosure-in-pull-requests-assisted-by)). The house rule to ask before changing
  the model name is gone. The no-upload-before-testing house rule still rests on "I test my mods thoroughly before
  upload".
- **Reason:** Keeping the models up to date in each repo's files would be annoying, especially if multiple models were
  used in a single repo. People generally don't care which model was used, anyway. Plus, the model is still included in
  PRs and commits.
- **Rejected:** A placeholder in the guide, with each page naming the models used on that mod.
- **By:** Fungusfriend

### Recommend a "Reset to defaults" button for mod options

- **Date:** 2026-12-22
- **Decision:** `docs\PZ-NOTES.md` recommends that any mod with mod options has a "Reset to defaults" button. It's
  in the development tips, so it's for anyone who uses the notes, not only a house rule.
- **Reason:** No such button exists by default, and it will be useful for players who experiment with mod options and
  may want to reset back to the intended values later.
- **Rejected:** None recorded.
- **By:** Fungusfriend (the recommendation); Claude (where it goes, how-to details)

### Lua language server guide in PZ-NOTES.md, the default for generated code

- **Date:** 2026-12-22
- **Decision:** `docs\PZ-NOTES.md` has a guide to avoiding false problems from the Lua language server in VS Code,
  based on [the earlier decision](#lua-language-server-per-repo-globals-real-stub-signatures-marked-overrides).
  Generated code follows it by default.
- **Reason:** Eliminates false flags when reviewing code in VS Code.
- **Rejected:** None recorded.
- **By:** Fungusfriend (the guide, and it being the default); Claude (the advice beyond the earlier decision: stub
  return types, locals set later, reassigned stubs, and the command-line check)

### TESTING.md layout: a section per test case

- **Date:** 2026-12-24
- **Decision:** Every mod's `TESTING.md` uses the layout first made for `chat-bubble-fix`, described in
  `docs\PZ-NOTES.md`: a section per case with numbered steps, a short index table linking the cases, notes from past
  runs under their case, and a short Results table. Repos that still have their cases in table cells are converted one
  at a time, each in a pull request of its own.
- **Reason:** Long descriptions in table cells have no line breaks, which makes them difficult to read. A shared note
  gets the other repos to adopt the layout.
- **Rejected:** Numbered lists as HTML inside the table cells: each case would still be one very long line in the file.
- **By:** Fungusfriend (the layout for all repos); Claude (the layout's design, and converting in separate pull
  requests)

### TESTING.md index tables have a Last result column

- **Date:** 2026-12-24
- **Decision:** Each index table in a mod's `TESTING.md` has a Last result column to the right of Last run, saying
  how the last run went, such as pass, fail, partial pass, or inconclusive.
- **Reason:** The test tables are meant to give an overview of the state of the tests. With just the last run date,
  the table wasn't clear about whether each test needs attention.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Only changes to a mod's behavior bump its version

- **Date:** 2026-12-24
- **Decision:** `modversion=` is bumped for changes to what the mod does or shows in game, and for code changes that might
  affect its behavior. Docs (`TESTING.md` included), offline tests, code comments, and `workshop.txt` don't bump it. This
  clarifies "changes how a test might be read" in
  [Mod versions: modversion=, a tag per release, and a changelog](#mod-versions-modversion-a-tag-per-release-and-a-changelog);
  the rest of that entry stands.
- **Reason:** The phrase was meant for updates that change how a test result might be perceived, which takes a change to
  the mod's behavior. It was misread as covering changes to the test docs alone.
- **Rejected:** None recorded.
- **By:** Fungusfriend (what the rule means); Claude (the wording, and bumping when a code change might affect behavior)

### Mods with sandbox options get a Reset to Defaults button

- **Date:** 2026-12-28
- **Decision:** `PZ-NOTES.md` recommends a Reset to Defaults button for every mod with sandbox options, as it already
  does for mod options.
- **Reason:** Same reason as that for mod options. Admins who experiment with sandbox options may want to reset back
  to the originally designed values later.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### A dev profile for data dumps

- **Date:** 2027-01-01
- **Decision:** `PZ-Dev-Dump-NoSteam` is a dev server profile next to the others, for servers that only write data from the
  game's scripts and are then stopped. `Deploy-PzMods.ps1` and `Link-PzWorkshopMods.ps1` keep its `Mods=` up to date, but
  only write to it when `-CacheDir` names it.
- **Reason:** Its mods can be managed with regular deployments, and its setup viewed. It isn't a default target, so that a
  dump covers only the mods chosen for it.
- **Rejected:** None recorded.
- **By:** Fungusfriend (the profile); Claude (only with `-CacheDir`)

### Deploy-PzMods.ps1 keeps the dev client profiles' active mods in step

- **Date:** 2027-01-01
- **Decision:** A deploy to a dev client profile (`PZ-Dev`, or the non-Steam clients A, B, and C) turns the mod on in
  its `mods\default.txt`, and `-Remove` turns it off, the way both do for the dev servers' `Mods=`: new ids at the end,
  the rest untouched, and a warning instead of a change when the file doesn't exist yet or the game is running.
  `-SkipModsLine` leaves it alone too. Existing saves aren't changed.
- **Reason:** For single player to work like the server profiles. A running game is skipped (Claude) because it keeps
  the list in memory and writes it back when its Mods screen is accepted. Saves are left alone (Claude) because each
  has its own mod list, and adding or removing a mod can change a save for good.
- **Rejected:** Leaving out the non-Steam clients, since they're for joining a server, which decides their mods (Claude).
- **By:** Fungusfriend (Claude proposed the details)

### Link-PzWorkshopMods.ps1 keeps the dev client profiles' active mods in step

- **Date:** 2027-01-01
- **Decision:** `Link-PzWorkshopMods.ps1` turns mods on and off in the dev client profiles' `mods\default.txt` the same
  way `Deploy-PzMods.ps1` does, with the same skips and `-SkipModsLine`. Which ids change follows the rules it has for
  `Mods=`: an id that another folder still in the profile has isn't touched. In the Steam profiles (`PZ-Dev` and
  `PZ-Dev-Server`), `-Remove` now counts the mods in `Workshop\` as such folders too, for both lists. The code for the
  active mods is shared, in `scripts\PzClientMods.ps1`.
- **Reason:** Not recorded for the active mods. `Workshop\` (Claude): a Steam deploy goes there, so removing a link to
  the same mod turned the deployed copy off. Non-Steam mode ignores that folder, so it doesn't count there.
- **Rejected:** None recorded.
- **By:** Fungusfriend (Claude proposed the details)
