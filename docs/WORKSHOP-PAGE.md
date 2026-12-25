# Workshop page guide

A standard for writing and maintaining a Project Zomboid mod's Steam Workshop page, and the `mod.info` entry players
see in the game's mod list. Use it when writing the page for a new mod, and when a mod changes so that its page no
longer matches what it does.

It works whether you write the page yourself or have an AI assistant write it: [For assistants](#for-assistants) says
what an assistant should ask for and report. My own rules for my mods are in [House rules](#house-rules-fungusfriend)
at the end; if you copy this guide, replace that section with your own or delete it.

## Where the page lives

- The page is the `description=` lines of the mod's `workshop.txt`. That file is the source of truth: **every upload
  from the game sends `title=`, `description=`, `tags=`, and `visibility=` to Steam and overwrites the page**, so edits
  made on the Steam website are lost at the next update. Make every change in `workshop.txt`.
- One `description=` per line; an empty `description=` is a blank line. Steam BBCode works (see the template).
- `[code]...[/code]` is a block, not inline: Steam draws it as its own fixed-width box with a line break before and
  after, so `Set [code]Mods=TICS[/code] in the ini.` becomes three lines. It keeps spaces and indentation, so it suits
  multi-line snippets such as `servertest.ini` lines. Steam has no inline code tag: in a sentence, use `[b]...[/b]`
  or plain text. `[noparse]...[/noparse]` shows BBCode tags literally (e.g. `[img]`) but isn't fixed-width.
  [Steam's formatting help](https://steamcommunity.com/comment/Recommendation/formattinghelp) doesn't say whether
  tags inside `[code]` are parsed: check the page after upload before relying on either.
- Steam can show a link's full URL instead of its text when the link goes to a Steam page. Seen December 24, 2026, with
  `[url=<Workshop page>]Sip, Gulp, Chug[/url]`: the same text failed with another Workshop page as the target, and in
  bold, while `Sip Gulp Chug` and `Companion mod` worked. Commas alone don't cause it (other mods' links have them), and
  a link to GitHub with the text `Snack, Dine, Gorge` works. The exact rule isn't known, so check each link to a Steam
  page after upload. If one shows its URL, put the name outside the link:
  `Sip, Gulp, Chug ([url=<Workshop page>]Workshop page[/url])`.
- The game appends `Workshop ID: <id>` and `Mod ID: <id>` lines to the end of the description on upload. Don't write
  them yourself.
- Steam limits: description 8000 characters (including the appended ID lines, so stay under ~7800), title 128.
- `tags=` is `;`-separated, e.g. `tags=Build 42;Interface;QoL`.
- `preview.png` (repo root) is the thumbnail. Extra screenshots and videos for the image carousel are added on the
  Steam item page ("Add/edit images & videos"); uploads don't touch them.
- `preview.png` limits (`SteamWorkshopItem.validatePreviewImage`, build 26486631): a PNG the game can read, square,
  exactly 256×256 or 512×512, and at most 1,024,000 bytes; the uploader refuses anything else. Its error message
  says "exactly 256x256", but 512×512 passes too. Use 512×512: the upload screen shows it at 256×256 either way, but
  Steam shows it larger and it stays sharp on high-DPI screens.
- `workshop.txt`, `preview.png`, and any page media sit outside `Contents\`, so they don't ship to players.

### Previewing the page

To see how Steam will render the page before uploading, paste its text into
[Steam Text Editor](https://daug32.github.io/SteamTextEditor/), a web page that previews Steam's BBCode. It isn't
Valve's, so check the page on Steam after the upload too. The editor takes the text without the `description=`
prefixes: `scripts\Convert-PzWorkshopText.ps1` strips them out, and with `-Add` puts the edited text back into
`workshop.txt`:

```powershell
.\scripts\Convert-PzWorkshopText.ps1 <repo> -Clipboard          # copy the page's text, without prefixes
.\scripts\Convert-PzWorkshopText.ps1 <repo> -Add -Clipboard     # replace the page's text with the clipboard's
```

`-Out <file>` and `-From <file>` use a file instead of the clipboard; `-DryRun` with `-Add` shows the result without
writing it. `workshop.txt` stays the source of truth: copy edits made in the editor back with `-Add`.

## Media

Gather screenshots, GIFs, or videos of the features worth showing before writing the page.

Inline images use `[img]<url>[/img]` and need a public https URL. Put each one next to the feature it shows. If a URL
isn't available yet, leave a clear placeholder (`[img]TODO: <what it shows>[/img]`) and replace it before uploading.
Media that only fits the carousel doesn't go in the description.

Keep inline images to 600 px wide in a list, and 630 px outside one. Steam scales wider images down to 630 px, which can
make a screenshot's text too small to read, and it doesn't allow for a list's 40 px indent: only about 607 px is left
there, so a wider image runs over toward the side panel (measured on a live page in a desktop browser, December 24,
2026). Crop a wide screenshot to the part that matters instead of scaling it down.

### Preview image and poster

A text logo makes a quick `preview.png` and `mod.info` poster: the mod's name in a web font, drawn from an HTML page
in the repo by `scripts\Export-PzPreview.ps1` with headless Microsoft Edge. Each mod picks its own font, colors, and
font settings in its page. Rendering needs Edge and, for a Google Fonts font, internet access.

1. **Start the page:** `.\scripts\Export-PzPreview.ps1 <repo> -New` copies `templates\preview.html` to
   `<repo>\art\preview.html`. `art\` sits outside `Contents\`, so it never ships.
2. **Edit it:** the text (one `<span>` per line; two or three short lines read best), the font's `<link>` (for Google
   Fonts, the family's css2 URL; a variable font's axes go in it, lowercase axes first, then uppercase, each group
   alphabetical), and the settings under `:root`: `--font`, `--font-settings` (the axes, e.g. `"wght" 400`),
   `--font-size` (the longest line should nearly fill the width), and the colors. Matching the mod icon's colors ties
   the images together. The template's comments say more.
3. **Render:** `.\scripts\Export-PzPreview.ps1 <repo>` writes `<repo>\preview.png` (512×512) and warns if the uploader
   would refuse it. `-Poster` writes `Contents\mods\<ModId>\common\<modid>_poster.png` (256×256) and warns if
   `mod.info` has no `poster=` line for it. `-Out <file>` renders a draft elsewhere, to compare.
4. **Check it small:** Steam shows the thumbnail far below 512 px. Scale it to about 128 px and make sure the name
   still reads.
5. **Font license and credit:** use a font whose license allows making images with it (the SIL Open Font License,
   which most Google Fonts use, does), and credit it on the page, e.g. "Preview image and poster font: <font> by
   <designer> (SIL Open Font License)". The poster ships inside the mod, so the credit covers it too.
6. **Commit** `art\preview.html` with the images. The page scales itself (`?size=`), so the poster is drawn sharp at
   256 rather than resized, and the same page always renders the same bytes: re-rendering an unchanged page leaves no
   diff.

### Carousel

The carousel (the images and videos above the description) is edited on Steam only; uploads from the game never
change it. Steam's own steps, as of December 2026:

1. Open the item's Workshop page on Steam, signed in as its owner. The page exists only after the first upload, so
   add the carousel right after it, before announcing the mod.
2. Under **Owner Controls** on the right, click **Add/edit images & videos**.
3. Upload images (PNG, JPG, or GIF), or link YouTube videos (Steam asks to link your YouTube account first). The
   dialog shows Steam's current size and count limits.
4. Drag the thumbnails to set the order. `preview.png` always comes first.

Carousel images aren't held to `preview.png`'s 256×256 or 512×512: the game never sees them. The viewer is wide, so
16:9 images fill it and square or tall ones get bars at the sides. Use 16:9 screenshots (e.g. 1920×1080), cropped to
a 16:9 area around what they show (e.g. 1280×720) when it's small on screen, like a chat bubble.

Carousel images live only on Steam: keep the originals outside `Contents\` (or outside the repo) if you want them
kept. A carousel image's full-size Steam URL can serve as an inline `[img]` URL, but only once the item exists, and it
changes if the image is replaced. For a page that's complete at its first upload, host inline images elsewhere (e.g.
the mod's GitHub repo).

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
Compatibility and Known issues on every page. Technical Info is optional.

1. **Intro**: one or two sentences: the problem, and what the mod does about it. No heading.
2. **Features**: the main features, as a list. Name the menu options, moodles, items etc. exactly as the game shows
   them. Include the defaults of anything configurable.
3. **Bonus features**: smaller extras and side fixes (e.g. a vanilla bug fixed along the way, an API for modders).
4. **Options**: sandbox options and mod options (Options > Mods), and who controls each (server/host vs each player).
   Fold into Features if there are only one or two.
5. **Compatibility**:
   - Game build (e.g. Build 42).
   - Safe to add to an existing save or server? Safe to remove, and what's left behind if removed?
   - Other mods: which vanilla behaviour it replaces, so players can guess conflicts, and any mods known to work
     or conflict. Companion mods by the same author. Recommended mods to enhance the experience.
6. **Technical info** (optional): technical details players would want, such as who sees what, or what differs
   between single player and multiplayer. The heading can say more where that fits the section. Leave it out when
   there's nothing like that to say. A short summary of the tests doesn't earn it a place: players who want test
   info want the details, and those are in `TESTING.md`, which the Source link leads to.
7. **Known issues and limitations**: real bugs and deliberate limits, from `TESTING.md` and the code. Vanilla bugs
   players may blame on the mod belong here too, marked as vanilla. If none are known, say so.
8. **Bug reports and ideas**: if the source repo takes issues, ask players to report bugs and suggest features there,
   linking its new-issue page (on GitHub, `https://github.com/<owner>/<repo>/issues/new/choose`, which offers the
   repo's issue forms), and say that the form asks for the details.
9. **Source**: if the source is public, link to it (e.g. `[url=https://github.com/<owner>/<repo>]GitHub[/url]`) and say
   that details of how it works are there. Then the license line (`License: <license>.`), plus any file excluded from
   it, such as code ported from the game, which isn't yours to license.
10. **AI disclosure**: if AI tools helped make the mod or the page, say which, what they did, and how you checked the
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
- Then one to five that describe the mod. `QoL` for convenience mods, `Interface` for UI changes, `Multiplayer` only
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
description=[*]<Safe to add to an existing save. Removing it ...>
description=[*]<Replaces vanilla ...; mods that change the same thing may conflict.>
description=[/list]
description=
description=[h2]Technical info[/h2]
description=<Optional: technical details players would want, e.g. who sees what, or single player and multiplayer differences. Drop the section if there are none.>
description=
description=[h2]Known issues and limitations[/h2]
description=[list]
description=[*]<issue>
description=[/list]
description=
description=[h2]Bug reports and ideas[/h2]
description=[url=https://github.com/<owner>/<repo>/issues/new/choose]Open an issue on GitHub[/url] to submit bugs and feature ideas. The linked form will ask for details.
description=
description=[h2]Source[/h2]
description=Source code and details of how it works: [url=https://github.com/<owner>/<repo>]GitHub[/url]
description=License: <license>.
description=
description=[h2]AI disclosure[/h2]
description=<Which AI tools, what they did, how the result was checked.>
tags=Build 42;<Tag>;<Tag>
visibility=public
```

Keep `version=1` and `visibility=` as they are in the existing file.

## mod.info

`mod.info` is the mod's entry in the game's mod list (Mods menu, and the server's mod settings): its name, poster,
description, and how it relates to other mods. Players see it every time they pick mods, so it should say the same as
the Workshop page, in short. Recommendations are from the [PZwiki mod.info page](https://pzwiki.net/wiki/Mod.info);
the full parameter list is in the
[PZ API docs](https://pz-wiki-modding.github.io/PZ-API-Docs/scripts/root_files/root_modinfo.html). Parser behaviour
below was checked in the game's code (`ChooseGameInfo.readModInfoAux`, build 26486631); re-check it after a game
update.

### The file

- One per mod, in the version folder: `Contents\mods\<ModId>\42\mod.info`. The game reads `common\mod.info` only if
  the version folder has none. Keep it in the version folder, as the wiki recommends, so a later version folder (e.g.
  `42.13\`) can carry its own requirements.
- Name it `mod.info` in lowercase (Linux and macOS are case-sensitive), and check it hasn't got a hidden `.txt`
  extension.
- One `key=value` per line. Keys are case-sensitive. There's no comment syntax; lines without a known key are ignored.
- The parser matches a line by the first key it *contains*, not the one it starts with (only `id=`, `versionMin=`, and
  `versionMax=` must start the line), and checks `name=` first, then `poster=`, then `description=`. So a description
  line containing `name=` becomes the mod's name. Keep `<key>=` text out of values.

### Fields every mod has

- `name`: shown in the mod list. Same as the Workshop `title=`. Translatable (see `description`).
- `id`: the mod id that servers' `Mods=` lines, saves, and other mods' `require=` refer to. Not the Workshop ID. Use
  the mod folder name (`Contents\mods\<ModId>`). It must be unique across all mods: two mods with the same id
  overwrite each other. Never change it after release; that drops the mod from every server and save that uses it.
- `description`: one or two sentences: the Workshop page's intro. The mod list
  shows it as rich text (`ISRichTextPanel` tags such as ` <LINE> ` work). Several `description=` lines are joined
  with nothing between them, so keep it on one line, or end each line with a space. `name` and `description` can be
  translated in a `Mod.json` translation file (keys `name` and `description`); see the API docs.
- `versionMin`: the oldest game version the mod works on, as `<build>.<major>`, e.g. `42.0`. A third part
  (`42.0.0`) is accepted but ignored when comparing. A bare `42` is rejected, with `invalid versionMin` in
  `console.txt`.

### Recommended

- `author`: who made it. No convention for several authors; commas are common.
- `poster`: image shown with the mod in the list. Repeat the line for more images: the first is the main poster, the
  rest form a clickable showcase. Paths are relative to the version folder; if the file isn't there, the game looks in
  `common\`, so one copy in `common\` serves every version folder. The Workshop `preview.png` sits outside `Contents\`
  and doesn't ship, so the poster needs its own copy.
  - Size: square, e.g. 256×256. The Mods screen draws the main poster stretched to 200×200
    (`ModInfoPanelDesc.lua`, build 26486631), so a wide image is squashed; the showcase draws the others 80 px tall,
    keeping their shape. Nothing checks the size, but the poster ships to every player, so bigger only costs.
  - Name: like the icon, unique to the mod and lowercase, e.g. `<modid>_poster.png`.
  - A text-logo poster can come from the same page as `preview.png` (see
    [Preview image and poster](#preview-image-and-poster)).
- `icon`: small image next to the mod's name in the list. Same lookup as `poster`: put the PNG next to `mod.info` in
  the version folder (e.g. `42\`), or in `common\`.
  - Size: 32×32. The list draws it at button height (`FONT_HGT_SMALL + 6`, about 28 px at the default font) and the
    load order list at 28×28, so a large image is only scaled down.
  - Name: don't call it `icon.png`; use a name unique to the mod, e.g. `<modid>_icon.png`. In 42.12.3, a mod whose
    icon was `icon.png` was reported to show the default orange dot instead. In build 26486631 the game looks up a
    mod icon by its full path (`Texture.getSharedTextureInternal` skips the bare-name lookup for paths containing
    `/mods/`), so the clash looks fixed there, but a unique name costs nothing and is safe in every build.
  - Case: keep the file name and the `icon=` value lowercase and matching exactly: Windows ignores case, Linux and
    macOS don't.
- `url`: shown as a "Homepage" link in the mod list. Point it at the source repo or the Workshop page.

### When needed

- `require`: mod ids that must be enabled with this one, comma-separated: `require=\ModA,\ModB`. Build 42 mods
  usually write `\ModId`; the game strips backslashes, so `ModA` works too. Don't put spaces after commas: entries
  aren't trimmed. Only the last `require=` line counts. The same format and rules apply to the next three.
- `incompatible`: mod ids that can't be enabled with this one. While either is enabled, the other can't be selected.
- `loadModAfter`, `loadModBefore`: the mods this one should load after or before, when order matters (e.g. both
  replace the same vanilla function). Only a hint: the game doesn't enforce it, and a server's `Mods=` keeps its own
  order. Only the Mods screen's load order panel uses it, to flag a mod out of order and for Auto-sort (see the
  load-order note in [PZ-NOTES.md](PZ-NOTES.md#game-behavior)). Where order matters, also say it on the Workshop page.
- `versionMax`: the newest game version the mod works on, same format as `versionMin`. Set it only when a later version
  is known to break the mod.
- `modversion`: the mod's own version, free text, shown in the Version row of the game's Mods screen. If you set it,
  update it every release, or it misleads. It isn't the `version=1` line in `workshop.txt`, which is that file's
  format version.
- `category`: a filter in the mod list. Only `map`, `vehicle`, `features`, and `modpack` do anything.
- `pack`: a texture or tile pack file the game must load. See the API docs.
- `tiledef`: `tiledef=<name> <number>`, for mods that add tiles. The number must be unique: check and add it to the
  wiki's list of tiledef numbers used by mods.

### Template

```text
name=<Mod Title>
id=<ModId>
author=<author>
description=<Intro from the Workshop page.>
poster=<modid>_poster.png
icon=<modid>_icon.png
url=https://github.com/<owner>/<repo>
versionMin=42.0
require=\<OtherModId>
```

Drop `require=` if the mod needs no other mod.

## Maintaining the page

- When a change alters what players see (new feature, changed default, new option, fixed or new known issue,
  compatibility change), update `workshop.txt` in the same change, and mention it in the PR. If the title or intro
  changes, update `name=` and `description=` in `mod.info` too.
- Keep the page consistent with `README.md` and `TESTING.md`; when they disagree, find out which is right before
  copying either.
- Check the length after editing: the joined description must stay under ~7800 characters.

## Checklist before uploading

- [ ] Every section present (or deliberately dropped, with nothing true to say).
- [ ] Every claim backed by the code, `README.md`, or `TESTING.md`.
- [ ] In-game cases in `TESTING.md` run, and the page claims no more than they showed.
- [ ] Media placed next to the features they show; no placeholders left. Images at most 600 px wide in lists, 630 px
  outside them.
- [ ] Page previewed in [Steam Text Editor](#previewing-the-page).
- [ ] `preview.png` at the repo root: 512×512 (or 256×256) PNG, at most 1,024,000 bytes.
- [ ] Source and issue links correct (not guessed). After the upload: links to Steam pages show their text, not the URL.
- [ ] AI disclosure present if AI was used.
- [ ] Tags from `WorkshopTags.txt`, build tag first.
- [ ] Under ~7800 characters; title under 128.
- [ ] `mod.info`: `name` and `description` match the title and intro, `versionMin` is `<build>.<major>`, every
  `poster` and `icon` file exists, `require` lists every mod the code needs.
- [ ] `modversion=` is this release's version, change notes written, and the files deployed for the upload are the
  released commit (e.g. a tag deployed with `scripts\Deploy-PzMods.ps1 <ModName> -Ref <tag>`, which warns if a `v*`
  tag doesn't match `modversion=`), not a working tree.

## For assistants

When an AI assistant writes or updates the page:

- Ask the author for anything the page needs that isn't in the repo: the source URL if the repo has no remote yet
  (don't guess it), the hosted URL of each image to embed, facts about untested cases.
- Leave a placeholder for each missing image URL, and list the placeholders in the reply.
- Say in the reply which tags were chosen and why, in one line each.
- Ask before changing `visibility=`, or the `id=` in `mod.info` of a mod that has been uploaded.
- Don't upload. Uploading from the game's Workshop menu publishes the page, so it's the author's step.
- Apply the house rules below if the author has them.

## House rules (Fungusfriend)

My own mods follow these on top of the guide. If you copy the guide, replace this section with your own rules, or
delete it.

- Every page has the Bug reports and ideas, Source, and AI disclosure sections.
- Bug reports and ideas: the text in the template below, with the repo's name in the link. The repos' shared issue
  forms and `SUPPORT.md` (in `Fungusfriend/.github`) take it from there.
- Source link: `[url=https://github.com/Fungusfriend/<repo>]GitHub[/url]`.
- License line: `License: GPL-3.0-or-later.`, plus any file excluded from it, as in
  [`chat-bubble-fix`](https://github.com/Fungusfriend/chat-bubble-fix).
- AI disclosure: exactly this text, unchanged:

  > Assisted by Claude. The AI reads PZ bytecode and writes code, docs, commits, and pull requests on my behalf.
  > Everything it generates, I review. I test my mods thoroughly before upload. I'm an experienced software developer,
  > and I ensure it applies good coding and security practices.

  Don't name the model or its version here. Pull requests (their AI disclosure section) and commit messages (the
  `Co-Authored-By:` line) do.
- No upload before testing: a mod goes to the Workshop only after its `TESTING.md` cases have passed in game, since
  the AI disclosure says I test my mods thoroughly before upload. Assistants: don't upload, or prepare an upload, of a
  mod whose page says it isn't tested, even if I ask; point to this rule instead.
- Upload timing: I agree on the time of each upload with the admin of the multiplayer server I coordinate with, because a
  Workshop update makes the server restart to pick it up, and the restart shouldn't land at an inconvenient time. A
  mod's first upload is the exception: no server runs it yet, so it causes no restart.
  Assistants: when a mod gets close to an upload (its `TESTING.md` cases passing, release prep, or me mentioning an
  upload), remind me once per release to coordinate with the server admin, except before a first upload.
- Releases: each upload is a release of the version in `modversion=` (`1.0.0` for the first), with a `CHANGELOG.md`
  entry, a `vX.Y.Z` tag on `main`, and a deploy of that tag before uploading. The rules and steps are under Versions
  in the [house rules of PZ-NOTES.md](PZ-NOTES.md#house-rules-fungusfriend). Paste the changelog entry into the
  upload screen's change notes: the text under its heading, which starts `vX.Y.Z - `.
- `mod.info` has the recommended fields as well as the required ones: `author=Fungusfriend`, a `poster=` and an
  `icon=` whose files exist, `url=https://github.com/Fungusfriend/<repo>`, and `modversion=`.
- Mild profanity in examples or text is fine.
- In the template, that makes the Bug reports and ideas, Source, and AI disclosure lines:

  ```text
  description=[h2]Bug reports and ideas[/h2]
  description=[url=https://github.com/Fungusfriend/<repo>/issues/new/choose]Open an issue on GitHub[/url] to submit bugs and feature ideas. The linked form will ask for details.
  description=
  description=[h2]Source[/h2]
  description=Source code and details of how it works: [url=https://github.com/Fungusfriend/<repo>]GitHub[/url]
  description=License: GPL-3.0-or-later.
  description=
  description=[h2]AI disclosure[/h2]
  description=Assisted by Claude. The AI reads PZ bytecode and writes code, docs, commits, and pull requests on my behalf. Everything it generates, I review. I test my mods thoroughly before upload. I'm an experienced software developer, and I ensure it applies good coding and security practices.
  ```
