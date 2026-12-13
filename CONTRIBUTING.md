# Contributing

This guide covers pz-tools and Fungusfriend's Project Zomboid mods, each in its own repo:
[chat-bubble-fix](https://github.com/Fungusfriend/chat-bubble-fix),
[fungal-rp-chat](https://github.com/Fungusfriend/fungal-rp-chat),
[item-personalization](https://github.com/Fungusfriend/item-personalization),
[player-target-selection](https://github.com/Fungusfriend/player-target-selection),
[sip-gulp-chug](https://github.com/Fungusfriend/sip-gulp-chug) and
[snack-dine-gorge](https://github.com/Fungusfriend/snack-dine-gorge). Each repo's README and `CONTRIBUTING.md` link
here.

Bug reports, fixes and translations are welcome.

## Before you start

- **Bug reports:** open an issue in the mod's repo. Give the game build, single player or multiplayer (and whether a
  dedicated server), the other mods running, the steps that show the bug, and any error from `console.txt`.
- **Anything bigger than a fix:** open an issue first, so we can agree on it before you spend time on it. Each mod's
  README says what it does; changes outside that are better as a mod of their own.

## Licensing

- **Licenses:** the mods are GPL-3.0-or-later, pz-tools is MIT. A contribution is under the license of the repo it goes
  into.
- **Steam Workshop:** the mods are uploaded to the Steam Workshop. That upload grants:
  - The Indie Stone a permanent, irrevocable, sub-licensable, royalty-free licence to use, change, copy and
    distribute the mod, and build on it, in connection with Project Zomboid
    ([Modding Policy](https://projectzomboid.com/blog/modding-policy/)),
  - Valve a licence under the Steam Subscriber Agreement.

  By contributing to a mod, you agree that your contribution is uploaded with it on those terms.
- **Ported game code:** some files hold code ported from the game's own code: `Text.lua` in chat-bubble-fix,
  `Targets.lua` in player-target-selection, and `Callout.lua` and `VanillaChat.lua` in fungal-rp-chat.
  - Those files aren't GPL; they stay The Indie Stone's, as their headers say.
  - New ported code goes in one of those files or a new file headed the same way, never in a GPL file.
  - Port only what the change needs.
- **Copyright headers:** keep the existing headers. A new `.lua` or `.ps1` file gets the same header with your own name
  or handle. If you rewrite much of a file, you may add your own copyright line under the existing one.

## Sign off your commits (DCO)

Every commit needs a `Signed-off-by:` line. With it you certify the
[Developer Certificate of Origin 1.1](https://developercertificate.org/): that you wrote the change, or otherwise have
the right to submit it under the repo's license. For a mod, it also confirms the Workshop terms above.

```powershell
git commit -s
```

This adds `Signed-off-by: Your Name <you@example.com>` from your git config.
- **Name:** the name or handle you're known by.
- **Email:** an address that reaches you. GitHub's noreply address is fine.
- **Forgot it:** add it with `git commit --amend -s` for the last commit, or `git rebase --signoff main` for a branch.

A pull request is merged only when every commit is signed off.

## Other people's material

- **Permission first:** don't add code, art, sounds, models or text from another mod or anywhere else without its
  author's permission. A free download isn't free to reuse.
  - Say in the pull request where it came from and link the permission.
  - It gets credited on the Workshop page.
- **Game code:** no game code beyond the function your change needs. Never commit decompiled classes or the bytecode
  dump.
- **Modding Policy:** content must follow The Indie Stone's Modding Policy. That means no cheats, exploits or griefing
  tools, nothing offensive or harassing, and no hidden content.

## AI-generated contributions

AI-generated code, tests and docs are allowed, and they must be disclosed.
- **In the pull request:** name the tool and model.
- **Commit trailer:** optional, for example `Assisted-by: <tool and model>`.
- **Review it yourself:** you're responsible for it as for your own code. Read and understand all of it, and test it.
- **Signing off:** the DCO applies as usual. Only sign off output you have the right to submit, never output that
  reproduces someone else's code.
- **Decisions:** optionally, add an entry to `DECISIONS.md` to record decisions you made or accepted, and why.

## Making the change

- **Branches:** use a `feature/`, `fix/` or `docs/` prefix.
- **Game build:** the mods are for Build 42, in Lua 5.1 (Kahlua).
- **Java API names:** check them against the game before using them, with
  [`scripts\Dump-PzBytecode.ps1`](scripts/Dump-PzBytecode.ps1). They change between builds.
- **Style:** keep lines under 120 characters, and follow the style of the file you're changing.
- **Offline tests:** in repos with a `tests` folder, run `.\tests\run-tests.ps1` (the mods' need LuaJIT, pz-tools'
  only PowerShell and git), and add tests for new logic.
- **In-game tests:** add or update the cases in the mod's `TESTING.md`. Say in the pull request which cases you ran, and
  where: single player, hosted, or a dedicated server. [`docs/MP-TEST-SETUP.md`](docs/MP-TEST-SETUP.md) and
  [`docs/MP-TWO-CLIENTS.md`](docs/MP-TWO-CLIENTS.md) cover multiplayer setups.
- **Docs and Workshop page:** if the change alters features, options or compatibility, update the README and
  `workshop.txt` in the same pull request (see [`docs/WORKSHOP-PAGE.md`](docs/WORKSHOP-PAGE.md)).
- **Translations:** go in `Contents/mods/<ModId>/42/media/lua/shared/Translate/<language>/`, with the same keys as
  `EN`.

## Pull requests

- **Scope:** one change per pull request.
- **Description:** what it changes, why, how you tested it, and the AI disclosure if it applies.
- **Merging:** Fungusfriend reviews and merges.
- **Workshop:** an update goes to the Workshop only after its in-game tests pass.
