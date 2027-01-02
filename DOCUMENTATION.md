# Joby: Technical Documentation

Joby is a professions assistant addon for World of Warcraft: Forever (client 1.60.1, interface 16001), written in Lua 5.1, with a Python data pipeline. For installation, screenshots and player instructions, see the bilingual [README](README.md).

## Contents

1. [Architecture](#1-architecture)
2. [Runtime flow](#2-runtime-flow)
3. [Data sanitization and security](#3-data-sanitization-and-security)
4. [Chat request detection](#4-chat-request-detection)
5. [Robustness and performance](#5-robustness-and-performance)
6. [Clean code practices](#6-clean-code-practices)
7. [UI, accessibility, and localization](#7-ui-accessibility-and-localization)
8. [Data pipeline](#8-data-pipeline)
9. [Testing](#9-testing)
10. [Build and release](#10-build-and-release)
11. [Extending Joby](#11-extending-joby)
12. [Known limitations](#12-known-limitations)
13. [License](#13-license)

## 1. Architecture

Joby uses a lightweight hexagonal (ports and adapters) architecture. Business rules live in a core that does not know the game or the interface.

```
            WoW events                      Player input
                |                                |
          Bootstrap.lua  (composition root)      |
                |                                v
Adapters  <--  Core/App (use cases)  <-->  UI (pages, widgets)
    |               |
 WoW API       Core rules  <--  Data (generated)
```

| Layer | Folder | Responsibility |
|---|---|---|
| Core | `Joby/Core` | State, validation, and rules in pure Lua |
| Adapters | `Joby/Adapters` | Game API access: character, map, loot, chat box, auction house |
| UI | `Joby/UI` | Frames, layout application, and user input |
| Data | `Joby/Data` | Generated game data |
| Locales | `Joby/Locales` | Every player-facing text |
| Composition root | `Joby/Bootstrap.lua` | Wires the layers and dispatches events |

### Core modules

| Module | Responsibility |
|---|---|
| `App` | Application state and use cases |
| `Config` | Validation of saved data |
| `Contacts` | The player's private trusted and trouble marks |
| `Data` | Lazy registry for generated data |
| `Catalog` | Queries over recipes, items, NPCs, and places |
| `Professions` | Profession traits |
| `Pricing`, `Shopping` | Crafting costs and shopping list |
| `Advisor`, `Guide`, `Routes` | Next actions, leveling route, gathering zones |
| `Dungeons`, `Gathering`, `Camp` | Dungeon loot, gathering spots, camp objects |
| `Requests` | Chat request parsing and storage |
| `Orders` | Reply whispers: customer language, message text, and splitting |
| `Layout` | Screen-independent size calculations |

### Ports and dependency injection

`App.new(settings, game, view, character, priceBook)` receives its game and view ports alongside the initial state.

- `game`: the driven port, implemented by `Adapters/Game.lua` and `Adapters/Auction.lua`.
- `view`: a single `render(app)` method, implemented by `UI/View.lua`.
- `settings`, `character`, `priceBook`: plain tables already validated. Each realm and faction of `priceBook` keeps the last scan (`time`, `items`) and the one before it (`previousTime`, `previous`) to show how prices moved.

Tests replace `game` and `view` with fakes, so use cases run without WoW.

### Dependency rules

A test reads the files listed in `Joby.toc` and fails on these patterns:

| Layer | Must not |
|---|---|
| Core | Create frames, use tooltips or widgets, or call `ns.Game` directly |
| UI | Call `C_*` APIs, read combat or facing state directly, or assign `App` fields |
| Adapters | Reference widgets, views, windows, formatters, or pages |

The check is pattern based. It catches common violations, not every possible one.

## 2. Runtime flow

1. `Joby.toc` loads Locales, Core, Data, Adapters, UI, and Bootstrap, in that order. Every file receives `(addonName, ns)`; `ns` is the shared private namespace.
2. `ADDON_LOADED`: saved variables are sanitized, the language is set, and `App` is built.
3. `PLAYER_LOGIN`: game events are registered, professions are read, and the first render runs.
4. Events call use cases (`onBagsChanged`, `onLoot`, `onRecipesRead`, `onChat`).
5. Use cases change state and call `view.render(app)`. The UI reads state and calls `App` methods.

### Persistence

| Saved variable | Scope | Content |
|---|---|---|
| `JobyDB` | Account | Settings, auction prices per realm and faction, gathering spots, discovered recipes, contacts |
| `JobyCharDB` | Character | Known recipes, read professions, yields, shopping list, source texts |

Contacts are stored as `name = "+note"` or `name = "-note"` (the first character is the mark; names and notes are limited to 60 letters). They are never sent anywhere, and resetting the interface keeps them. From whispers (`CHAT_MSG_WHISPER` and `CHAT_MSG_WHISPER_INFORM`, once the Jobs terms are accepted) only the other player's name is kept, in memory, for the "Last whisper" button.

Chat requests are held only in memory. Reloading the interface or restarting the game clears them; the Jobs notice acceptance and compact-view selection are saved settings.

## 3. Data sanitization and security

Saved variables are plain files that anyone can edit, so Joby treats them as untrusted input.

| Technique | Implementation |
|---|---|
| Allowlist rebuild | `Config.sanitize` creates a new table; unknown keys are dropped |
| Type checks | Wrong types fall back to defaults |
| Numeric safety | NaN and infinity are rejected; values are clamped to a range |
| Enumerations | Views, tabs, anchors, and languages must belong to a fixed set |
| Identifiers | Positive integers below 1e9 |
| Text cleaning | `Config.plainText` removes color codes, textures, link markup, and pipe characters, and limits length |
| Size limits | 200 gathering spots per map, 20 history entries, 50 chat requests |
| Invalidation | Recipes learned in game are discarded when the game build changes |
| Validation on write | Options, positions, and sizes are sanitized again before they are stored |

The data generator escapes backslashes, quotes, line breaks, and pipe characters in every string it writes.

### Security and policy rules

- No `loadstring` or `RunScript` in the addon.
- No addon messages and no automatic chat messages to other players. When a price scan finishes, a thank-you notice is printed in the player's own chat frame.
- Replies only prepare a whisper; the player sends it.
- The auction house is read-only: Joby never buys, bids, or posts.
- The only secure button runs `/reload`, because addons cannot call `ReloadUI`. Combat lockdown is checked first.
- Chat is not read until the player accepts the legal notice.

## 4. Chat request detection

The event adapter registers channel, say, yell and guild messages. The bootstrap ignores the player's own messages; the app returns without parsing the others until the player accepts the Jobs notice. After consent, messages are passed to the pure parser in `Core/Requests.lua`.

1. Stop if the character has no professions or the message links a profession (an advertisement).
2. Normalize: remove markup, lowercase, fold Spanish accents, and collapse punctuation.
3. Split glued prefixes (`LFenchanter`, `WTBbags`).
4. Reject sellers, job seekers, and guild recruitment.
5. Require a buying intent (`lf`, `wtb`, `busco`, `pls`) or a question mark.
6. Match, in order: linked recipe, linked material, recipe name, material name, profession keyword.

Only the character's professions are considered. A new match replaces that sender's previous request; up to 50 requests are kept, each expiring 10 minutes after its latest match. Dismissing a player hides their requests for 10 minutes. The original message is shown in Jobs and kept in memory only.

### Request status

| Status | Meaning |
|---|---|
| `ready` | The recipe is recorded as learned and its listed materials are available, or the requested material is available |
| `known` | The recipe is recorded as learned, but at least one listed material is missing |
| `unchecked` | The recipe is recorded as learned, but material data is unavailable |
| `unknown` | The recipe is not recorded as learned; this does not prove that the character does not know it |
| `lacking` | The requested material is not available |
| `profession` | A profession was recognized, but no specific recipe or material was identified |

The first three statuses are highlighted in green, as is an available material. Inventory checks use the game's item-count API, including its bank option. Players can open the profession in game to refresh the recorded recipes; game API availability and incomplete data can affect the result.

### Compact view and replies

The compact window's **-** button (`App:shrink`) closes it and keeps `UI/MiniButton.lua` on screen: a draggable 36px button with the request count. Its menu creates a `Joby` macro (`/click JobyMiniButton`) and puts it on the cursor, since addons cannot place frames in action slots. `UI/ActionBarIcon.lua` draws `Art/Skill.tga` over that macro on the game's own bars, because macros can only use game icons. It also draws the request count there and refreshes it every second, since nothing else redraws while Joby is closed without the small button.

Under the compact professions, `Catalog:pendingQuests` lists the quests in the log and those the character can take now. It uses the skill and level requirements, the ForeverDB chains (`pa` any of, `pn` all of) and exclusive branches (`x`), skips repeatable ones (`r`), and asks `C_QuestLog` what is done.

The compact window switches between **Professions**, the same in-memory **Jobs** list, and **Prices** (which filters materials, starts auction scans, and opens any selected material in the expanded **Prices** tab). After consent, the app continues collecting matching requests when the window is hidden. Selecting a request opens the expanded Jobs board; when a recipe was identified, its **Recipe** button opens Joby's recipe details. It does not open Blizzard's crafting window: direct profession and recipe APIs are restricted and their behavior on Forever needs in-game verification.

`UI/RequestCard.lua` draws the selected request: sender and contact toggles, **New → Replied → Done** steps, the message, status, reagents as icons, and a fixed footer with quick replies, the main action and **Dismiss**. **Done** is a flag on the in-memory request, so it expires with it.

**Reply** prepares a whisper for the player to review and send. Joby does not send it automatically. A request for a recipe recorded as learned offers **Prepare order** instead: `UI/OrderSheet.lua` and `Core/Orders.lua` compose the message with real item or spell links when available, who brings each material, the chosen money line, **Say thanks**, and the customer's language (detected from the request, falling back to the addon language), splitting between words into messages of at most 255 bytes without cutting item links. `UI/ContactBook.lua` provides **My contacts** (collapsible Trusted/Trouble lists, search, notes, edit, whisper, remove, and **Last whisper** autofill) alongside the **Trusted** / **Trouble** icon toggles on each request card.

## 5. Robustness and performance

| Topic | Technique |
|---|---|
| Fault isolation | `pcall` around data chunks, chat reading, loot sources, and optional APIs |
| Optional APIs | Existence checks before use; Auctionator is an optional dependency |
| Lazy loading | A data section is built only when first read |
| Lua 5.1 constant limit | Generated data is split into chunks of 200 entries |
| Memory | English overlay data is released when the language is Spanish |
| Caching | Derived lookups are cached and invalidated when the data changes |
| Container loops | `Catalog:origins` resolves container sources (objects, enemies, vendors) one level deep without following containers inside containers |
| Creature portraits | `Game.portrait` caches missing display IDs once per session via an off-screen `PlayerModel` (up to 5 retries) and falls back to the skull icon |
| Redraws | Bursts of bag and chat events are merged into one redraw after 0.2 s |
| Lists | Only the rows that fit are drawn |
| Auction scan | Batches of 500 rows per frame, cancelable, with a timeout and throttle detection |
| Recovery | "Reset interface" and "Update" restore a clean state |

## 6. Clean code practices

- **Single responsibility:** one concern per module.
- **Dependency inversion:** the core receives its collaborators.
- **Pure functions:** parsing, pricing, layout, and validation have no side effects on the game.
- **Data-driven design:** profession traits, keywords, and texts are tables, not scattered conditions.
- **Named constants:** limits and timings, such as `Requests.TTL` and `Config.SPOTS_PER_MAP`.
- **Comments explain why**, not what.
- **English identifiers**, with all visible text in locale files.
- **Minimal global state:** modules share the private `ns` table. Globals are limited to the saved variables and the named window and minimap button.
- **No bundled libraries.**

## 7. UI, accessibility, and localization

- Frames are built from Blizzard templates and textures, which are referenced, never redistributed.
- The window is resizable and stays on screen. Size math lives in `Core/Layout.lua`.
- Many text-bearing sizes and offsets use `Widgets.responsive` to follow the text size. Compact professions and long list rows can scroll when they do not fit.
- Top navigation (`UI/Window.lua`): the 7 main tabs (**Home**, **Prices**, **Professions**, **Map**, **Dungeons**, **Camping**, **Jobs**) sit across the top of the expanded window (`PanelTopTabButtonTemplate`, falling back to `PanelTabButtonTemplate`), dropping icons and sharing width on narrow windows; **Thanks** sits in the title bar next to Options and Compact view. A context-sensitive **?** help button (`Widgets.help`) appears in the main window, **My contacts**, and **Order sheet**.
- Map (`UI/MapPage.lua`): profession icons run across the top (`Controls.professionBar`), above a responsive side panel (`Layout.sidePanel`) on the left and the map canvas on the right. Containers (clams, chests, bags) resolve and map what drops, holds, or sells them (`Catalog:origins`).
- Creature portraits (`Adapters/Game.lua`, `UI/Format.lua`, `UI/List.lua`, `UI/MapCanvas.lua`, `UI/DungeonPage.lua`): hunted enemies, skinning targets, and dungeon bosses draw creature face portraits via `SetPortraitTextureFromCreatureDisplayID` in lists and on map pins, with no image files shipped and a skull icon fallback. `UI/Preview.lua` shows the whole creature in a `PlayerModel` while the pointer rests on a creature row, map pin or dungeon boss.
- Dungeons (`UI/DungeonPage.lua`, `Core/Dungeons.lua`): filtered by **All my professions** or a single profession at the top, by type, level band, and search, and inside each dungeon by **My professions**, **Recipes only**, or **Missing recipes** (marking learned ones as **Already known**). WoW: Forever's 9 new five-player dungeons (*The Hall of Thanes*, *Ruins of Lordaeron*, *Excavation Site: Wetlands*, *City of Dalaran*, *The Drowned City*, *Krol'dok Stronghold*, *Alcaz Prison*, *Blackmaw Hold*, *The Shaper's Terrace*) and 2 new raids (*The Barrow Deeps*, *Hyjal Summit*) are marked `NEW`.
- Prices (`UI/PricesPage.lua`): the only place that starts auction scans (also from its compact view); one scan records every catalog item. Lists materials, craftable items and recipe items by profession scope (`All professions`, `My professions`, `With a price only`), type, and search, showing an up or down arrow beside the price (percentage in the detail) against the previous scan, sources, the recipe an item teaches and the recipes using it. Rows compute their text only when read.
- Accessibility: text up to 130%, high contrast, and larger map markers.
- The first time each character opens Joby, a small notice asks to open the profession windows once, so their recipes are recorded; **Got it** hides it for good.
- Every action works with the mouse; no slash commands are required. The compact-view button changes the layout; the X hides the window.
- Languages: Spanish and English. The base data is Spanish, and `en_*` sections override names.
- A test requires the same keys and format placeholders in every locale.
- The [README](README.md) shows screenshots of the tabs, the compact views and the action-bar icon. Screenshots may depict development features not yet released.

## 8. Data pipeline

`tools/build_data.py` generates `Joby/Data` from three sources:

| Source | Used for | If it fails |
|---|---|---|
| Client tables of the newest `wowf` build, through [wago.tools](https://wago.tools) | Names, reagents, skill thresholds, yields, prices, zone factions, official hotfixes | Last cached build |
| [ForeverDB](https://github.com/foreverfraddons/forever-db) (GPL-3.0) | Where recipes and materials are found | Cached copy |
| [cMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0) | Second opinion on vendors, trainers, drops, skinning, and fishing | Cached copy, or skipped |

Client values take priority. Locations are labeled as seen in game, matched by two sources, or single source. ForeverDB partly builds on cMaNGOS, so a match is not fully independent evidence. `build_data.py` also resolves sources for container items (clams, chests, bags), extracts creature display IDs (`models` from classic-db) into `npcs[id].m` for client-drawn portraits, and marks Forever instances (`id >= 2950`, the 9 new dungeons and 2 new raids) as `new = true`.

Safeguards:

- ForeverDB Lua runs in a restricted Lua environment without OS, file, module or Python access. Lua bytecode is rejected, instruction and memory limits apply, and its manifest cannot load files outside its own directory. This is a risk reduction, not a guarantee against every possible runtime vulnerability or incorrect source data.
- Minimum entry counts per section; otherwise the previous data is kept.
- Output is written to a staging folder before it replaces the current files.
- License notices are copied next to the data.
- The TOC interface number follows the newest client build.

Hotfix items without a Spanish name take it from [Wowhead](https://www.wowhead.com) (`tools/names_esES.json`). Unnamed bosses use `tools/names_boss.json`.

ForeverDB builds on QuestieDB, VMaNGOS, cMaNGOS, pfQuest, AllTheThings, Drop Tables (CC BY-SA 4.0; includes data from Efficient Games, CC BY 4.0, and Everloot, CC BY-SA 4.0), and others. Full notices are in `Joby/Data/LICENSE-*.txt`.

Players can contribute data with the separate [ForeverDB Collector](https://foreverdb.wiki/addon/) addon at [foreverdb.wiki/contribute](https://foreverdb.wiki/contribute/).

## 9. Testing

Tests run on Lua 5.1, the version used by the game, through [lupa](https://pypi.org/project/lupa/).

```
pip install lupa
python tests\run.py
```

| Test | Scope |
|---|---|
| `test_core.lua` | Core rules, sanitization, chat parsing, architecture rules |
| `test_smoke.lua` | Loads the whole addon on a stubbed game API and uses it like a player |
| `test_smoke_english.lua` | The same run on an English client |
| `test_sources.py` | Data source handling and restricted external Lua execution |
| `test_hotfix_watch.py` | Hotfix watcher |

The stubbed game API cannot verify the visual layout or real client behavior. Those need an in-game check.
The smoke test also simulates a newer game build and checks the resulting update notice without
printing that expected notice as a real warning.

## 10. Build and release

```
python tools\build_data.py
python tools\bump_version.py
python tests\run.py
python tools\package.py
```

- `package.py` ships only the files listed in the TOC, the textures, and the licenses, so development files cannot leak into the ZIP.
- `release.yml` runs every 6 hours or on demand. It rebuilds the data and publishes only when something changed (or when forced) and all tests pass.
- `hotfixes.yml` checks Blizzard's hotfix article daily and opens an issue for profession changes. It never changes data or blocks a release.
- The workflows use only tools on GitHub's runner, with no third-party actions. `lupa` is pinned with its hashes in `tools/requirements-ci.txt` and installed without the repository token; update it by hand.
- The last good downloads are kept in the `data-cache` prerelease.

Addons have no internet access: new data reaches players only through a new release, and the addon cannot update itself.

## 11. Extending Joby

| To add | Change |
|---|---|
| A rule | Implement it in `Core` with a test; `UI` only displays it and calls `App` |
| A profession | Traits in `Core/Professions.lua`, `SKILL_<id>` in every locale, and its ID in `SKILLS` of `tools/build_data.py` |
| A tab | A page in `UI`, listed in `Joby.toc`, created in `UI/Pages.lua`, declared in `TABS` of `UI/Window.lua`, and validated in `Core/Config.lua` |
| A text | The same key in every locale file |
| A language | A locale file, the language checks in `Core/Config.lua`, `Core/Data.lua`, `Adapters/Game.lua`, and `UI/Window.lua`, and data names in `tools/build_data.py` |

## 12. Known limitations

- Alliance only.
- Game data may be incomplete or wrong. Some values rely on Classic rules and are marked as such.
- Chat detection is keyword based: it can miss slang or misspellings, and it can produce false positives.
- Some UI pages are large and are candidates for further splitting.

## 13. License

GPL-3.0-or-later. See [LICENSE](LICENSE). Under section 7(b), redistributions and modified versions must keep the [NOTICE](NOTICE) and credit DogSoulDev with a link to <https://dogsouldev.github.io/Web/>. Notifying the developer is requested as a courtesy. Blizzard names, images, and game data belong to Blizzard Entertainment. Joby is not affiliated with Blizzard.
