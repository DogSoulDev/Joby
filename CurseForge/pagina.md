# CurseForge project page

Everything to paste into [authors.curseforge.com](https://authors.curseforge.com).

## Project fields

| Field | Value |
|---|---|
| Game | World of Warcraft |
| Name | Joby |
| Summary | Mouse-only professions assistant for WoW: Forever (Alliance, English and Spanish). |
| Main category | Professions |
| License | GNU General Public License v3 |
| Avatar | [avatar.png](avatar.png) (400x400) |
| Source | https://github.com/DogSoulDev/Joby |
| File | The `Joby-<version>.zip` in this folder, release type Release, game version 1.60.1 |

## Description

Joby is a professions assistant for **World of Warcraft: Forever**, made for Alliance characters.
Everything is done with the mouse. **In American English and Spanish**, chosen from a dropdown in
the window.

- **Map:** materials, trainers and profession quests of your professions on the game's own maps.
- **Dungeons and raids:** bosses and the loot that matters to your professions.
- **Info:** crafting cost, sale price, profit, "craft or buy" and disenchant results. Joby only reads
  the auction house; it never buys, bids or posts.
- **Recipes:** missing and known recipes, their materials, where to get them, and sharing to chat.
- **Training:** where to learn and rank up each profession (trainers, books and quests).

Open it with the round button on the minimap. No libraries or other addons are required.

Data comes from the game client tables (wago.tools), ForeverDB and cMaNGOS classic-db, and may be
incomplete or wrong; Joby labels how sure it is. Third party notices ship inside the addon.

Joby is free, open source and not affiliated with or endorsed by Blizzard Entertainment.
World of Warcraft and its game assets belong to Blizzard Entertainment.

**En español:** asistente de profesiones para World of Warcraft: Forever (Alianza), que se maneja
solo con el ratón, en español o en inglés: mapa de materiales e instructores, mazmorras y bandas,
costes y beneficios, y recetas. Creado por Sentsumoto Inspotify, hermandad Haribo Boys.

## Publishing the first time

1. Create the project with the fields above.
2. Add at least one screenshot taken in game to the project's Images tab; a project without it is
   likely to be rejected.
3. Upload the ZIP of this folder (the same as in the
   [latest release](https://github.com/DogSoulDev/Joby/releases/latest)) with a short changelog in
   English, then submit for review.
4. Once approved, add the `CF_API_TOKEN` secret and the `CF_PROJECT_ID` variable as described in the
   [README](../README.md#reaching-players-without-any-action-on-their-side). Later releases upload
   themselves, with the commit subjects since the previous release as changelog.
