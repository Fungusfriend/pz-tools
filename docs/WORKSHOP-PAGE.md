# Workshop page guide

A standard for writing and maintaining a Project Zomboid mod's Steam Workshop page. Use it when writing the page for a
new mod, and when a mod changes so that its page no longer matches what it does.

It works whether you write the page yourself or have an AI assistant write it: [For assistants](#for-assistants) says
what an assistant should ask for and report. My own rules for my mods are in [House rules](#house-rules-fungusfriend)
at the end; if you copy this guide, replace that section with your own or delete it.

## Where the page lives

- The page is the `description=` lines of the mod's `workshop.txt`. That file is the source of truth: **every upload
  from the game sends `title=`, `description=`, `tags=` and `visibility=` to Steam and overwrites the page**, so edits
  made on the Steam website are lost at the next update. Make every change in `workshop.txt`.
- One `description=` per line; an empty `description=` is a blank line. Steam BBCode works (see the template).
- The game appends `Workshop ID: <id>` and `Mod ID: <id>` lines to the end of the description on upload. Don't write
  them yourself.
- Steam limits: description 8000 characters (including the appended ID lines, so stay under ~7800), title 128.
- `tags=` is `;`-separated, e.g. `tags=Build 42;Interface;QoL`.
- `preview.png` (repo root) is the thumbnail. Extra screenshots and videos for the image carousel are added on the
  Steam item page ("Add/edit images & videos"); uploads don't touch them.
- `workshop.txt`, `preview.png` and any page media sit outside `Contents\`, so they don't ship to players.

## Media

Gather screenshots, GIFs or videos of the features worth showing before writing the page.

Inline images use `[img]<url>[/img]` and need a public https URL. Put each one next to the feature it shows. If a URL
isn't available yet, leave a clear placeholder (`[img]TODO: <what it shows>[/img]`) and replace it before uploading.
Media that only fits the carousel doesn't go in the description.

## Sources

Build the page from what the repo already says and what was tested, not from memory:

- `README.md`: features, options, compatibility notes.
- `TESTING.md`: what was verified in single player and multiplayer, and known failures.
- The mod's Lua: sandbox options, mod options, which vanilla functions it replaces or wraps (that drives the
  compatibility section).

Don't claim anything the code or test results don't support. If a section needs facts that aren't in the repo
(compatibility with a specific mod, an untested multiplayer case), find out, or say plainly that it's untested.

## Content

Write for players. Describe what the mod does for them, not how it works: implementation detail lives in the
repo for anyone interested, and the page links to it. A short "how" is fine where it changes what the player
expects (e.g. "the server decides the result").

Sections, in this order. Drop a section only if it has nothing true to say (e.g. no bonus features); keep
Compatibility, Single player and multiplayer, and Known issues on every page.

1. **Intro**: one or two sentences: the problem, and what the mod does about it. No heading.
2. **Features**: the main features, as a list. Name the menu options, moodles, items etc. exactly as the game shows
   them. Include the defaults of anything configurable.
3. **Bonus features**: smaller extras and side fixes (e.g. a vanilla bug fixed along the way, an API for modders).
4. **Options**: sandbox options and mod options (Options > Mods), and who controls each (server/host vs each player).
   Fold into Features if there are only one or two.
5. **Compatibility**:
   - Game build (e.g. Build 42).
   - Client side only (the server runs none of its code) or server and client. Either way, in multiplayer the mod must
     be in the server's mod list: players only load the mods the server has, so no mod is a per-player install.
   - Safe to add to an existing save or server? Safe to remove, and what's left behind if removed?
   - Other mods: which vanilla behaviour it replaces, so players can guess conflicts, and any mods known to work
     or conflict. Companion mods by the same author.
6. **Single player and multiplayer**: what differs between them, or that it works the same in both. Name the
   multiplayer cases tested (dedicated server, hosted, several players) if the testing covers them.
7. **Known issues and limitations**: real bugs and deliberate limits, from `TESTING.md` and the code. Vanilla bugs
   players may blame on the mod belong here too, marked as vanilla. If none are known, say so.
8. **Source**: if the source is public, link to it (e.g. `[url=https://github.com/<owner>/<repo>]GitHub[/url]`) and say
   that bug reports and details of how it works are there. Then the license line (`License: <license>.`), plus any
   file excluded from it, such as code ported from the game, which isn't yours to license.
9. **AI disclosure**: if AI tools helped make the mod or the page, say which, what they did, and how you checked the
   result. Keep it short and specific.

### Style

- Plain, short sentences, the same voice across all your pages. No marketing language ("ultimate", "immersive
  overhaul"), no emoji.
- Lists for features and options, prose for the intro.
- Headings with `[h2]`; don't put a heading on the intro.
- Numbers players care about (amounts, durations, limits) stated with their units and defaults.

## Categories (tags)

Pick tags only from the game's list in `<game>\media\WorkshopTags.txt`; the uploader rejects others. Re-read the file
after a game update. As of build 26486631 it holds:

`Build 40`, `Build 41`, `Build 42`, `Animals`, `Audio`, `Balance`, `Building`, `Clothing/Armor`, `Farming`, `Food`,
`Framework`, `Hardmode`, `Interface`, `Items`, `Language/Translation`, `Literature`, `Map`, `Military`, `Misc`,
`Models`, `Multiplayer`, `Pop Culture`, `Realistic`, `Silly/Fun`, `Skills`, `Textures`, `Traits`, `Vehicles`, `QoL`,
`WIP`, `Weapons`.

- Always the build tag (e.g. `Build 42`).
- Then one to three that describe the mod. `QoL` for convenience mods, `Interface` for UI changes, `Multiplayer` only
  if the mod is mainly about multiplayer (e.g. a multiplayer bug fix), `Framework` only if other mods are meant to
  build on it. `Misc` only if nothing else fits.
- `WIP` while the mod is unfinished or still in testing.

## Template

```text
version=1
title=<Mod Title>
description=<Intro: the problem and what the mod does about it.>
description=
description=[img]<url>[/img]
description=
description=[h2]Features[/h2]
description=[list]
description=[*][b]<Option name>[/b]: <what it does for the player>
description=[/list]
description=
description=[h2]Bonus features[/h2]
description=[list]
description=[*]<extra>
description=[/list]
description=
description=[h2]Options[/h2]
description=[list]
description=[*][b]<Option>[/b] (sandbox, default <value>): <effect>
description=[/list]
description=
description=[h2]Compatibility[/h2]
description=[list]
description=[*]Build 42.
description=[*]<Client side: the server runs none of its code, but in multiplayer it must be in the server's mod list, since players only load the mods the server has. / Server and client: everyone needs it.>
description=[*]<Safe to add to an existing save. Removing it ...>
description=[*]<Replaces vanilla ...; mods that change the same thing may conflict.>
description=[/list]
description=
description=[h2]Single player and multiplayer[/h2]
description=<Differences, or "Works the same in both. Tested on a dedicated server with N players.">
description=
description=[h2]Known issues and limitations[/h2]
description=[list]
description=[*]<issue>
description=[/list]
description=
description=[h2]Source[/h2]
description=Source code, bug reports and details of how it works: [url=https://github.com/<owner>/<repo>]GitHub[/url]
description=License: <license>.
description=
description=[h2]AI disclosure[/h2]
description=<Which AI tools, what they did, how the result was checked.>
tags=Build 42;<Tag>;<Tag>
visibility=public
```

Keep `version=1` and `visibility=` as they are in the existing file.

## Maintaining the page

- When a change alters what players see (new feature, changed default, new option, fixed or new known issue,
  compatibility change), update `workshop.txt` in the same change, and mention it in the PR.
- Keep the page consistent with `README.md` and `TESTING.md`; when they disagree, find out which is right before
  copying either.
- Check the length after editing: the joined description must stay under ~7800 characters.

## Checklist before uploading

- [ ] Every section present (or deliberately dropped, with nothing true to say).
- [ ] Every claim backed by the code, `README.md` or `TESTING.md`.
- [ ] In-game cases in `TESTING.md` run, and the page claims no more than they showed.
- [ ] Media placed next to the features they show; no placeholders left.
- [ ] Source link correct (not guessed).
- [ ] AI disclosure present if AI was used.
- [ ] Tags from `WorkshopTags.txt`, build tag first.
- [ ] Under ~7800 characters; title under 128.

## For assistants

When an AI assistant writes or updates the page:

- Ask the author for anything the page needs that isn't in the repo: the source URL if the repo has no remote yet
  (don't guess it), the hosted URL of each image to embed, facts about untested cases.
- Leave a placeholder for each missing image URL, and list the placeholders in the reply.
- Say in the reply which tags were chosen and why, in one line each.
- Ask before changing `visibility=`.
- Don't upload. Uploading from the game's Workshop menu publishes the page, so it's the author's step.
- Apply the house rules below if the author has them.

## House rules (Fungusfriend)

My own mods follow these on top of the guide. If you copy the guide, replace this section with your own rules, or
delete it.

- Every page has the Source and AI disclosure sections.
- Source link: `[url=https://github.com/Fungusfriend/<repo>]GitHub[/url]`.
- License line: `License: GPL-3.0-or-later.`, plus any file excluded from it, as in
  [`chat-bubble-fix`](https://github.com/Fungusfriend/chat-bubble-fix).
- AI disclosure: exactly this text, unchanged:

  > Generated with Claude Opus 5.5. Validated by thorough in-game testing and code review. I'm a seasoned software
  > developer, so I understand good coding practices and security considerations. I generally leave the writing
  > tasks to the AI, as it is faster and more thorough, but I review all generated code and documentation.

  If the model used for the mod changes, ask me before changing the model name.
- No upload before testing: a mod goes to the Workshop only after its `TESTING.md` cases have passed in game, since
  the AI disclosure says it was validated by in-game testing. Assistants: don't upload, or prepare an upload, of a mod
  whose page says it isn't tested, even if I ask; point to this rule instead.
- Upload timing: I agree on the time of each upload with the admin of the multiplayer server I coordinate with, because a
  Workshop update makes the server restart to pick it up, and the restart shouldn't land at an inconvenient time.
  Assistants: when a mod gets close to an upload (its `TESTING.md` cases passing, release prep, or me mentioning an
  upload), remind me once per release to coordinate with the server admin.
- Mild profanity in examples or text is fine.
- In the template, that makes the Source and AI disclosure lines:

  ```text
  description=Source code, bug reports and details of how it works: [url=https://github.com/Fungusfriend/<repo>]GitHub[/url]
  description=License: GPL-3.0-or-later.
  description=
  description=[h2]AI disclosure[/h2]
  description=Generated with Claude Opus 5.5. Validated by thorough in-game testing and code review. I'm a seasoned software developer, so I understand good coding practices and security considerations. I generally leave the writing tasks to the AI, as it is faster and more thorough, but I review all generated code and documentation.
  ```
