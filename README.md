# Joby

<p align="center">
  <img src="assets/cover.png" alt="Joby, addon de profesiones para World of Warcraft: Forever" width="420">
</p>

**Joby es un asistente de profesiones para World of Warcraft: Forever**, pensado para la Alianza.
Responde a las preguntas de siempre sin salir del juego: ¿dónde consigo este material?, ¿quién me
enseña esta receta?, ¿qué jefe suelta algo para mi profesión?, ¿me sale rentable fabricarlo?

Está en español y en inglés americano, se maneja solo con el ratón (sin comandos de chat) y no
necesita ningún otro addon ni librería.

*Professions assistant for WoW: Forever (client 1.60.1, interface 16001). Spanish and American
English.*

Creado por **Sentsumoto Inspotify**, hermandad **Haribo Boys**.

## Cómo se usa

1. [Instálalo](#install) y entra con tu personaje.
2. Pulsa el botón redondo de Joby en el minimapa (clic: abrir o cerrar; clic derecho: menú;
   arrastrar: moverlo).
3. Joby se abre siempre en Inicio. Elige una pestaña; en Mapa, Info y Recetas, los iconos de
   arriba cambian de profesión.

La ventana se mueve arrastrándola y cambia de tamaño desde la esquina inferior derecha. La flecha de
arriba la reduce a una vista compacta con tus profesiones y su nivel, y el engranaje abre las
opciones: tamaño, opacidad, bloquear la posición y mostrar el icono.

### Idioma

El desplegable de arriba, junto al engranaje, cambia todo Joby entre **Español** e **Inglés**: textos
y nombres de objetos, recetas, personajes, mazmorras y mapas. Al elegirlo se recarga la interfaz con
**«Aceptar»** (en combate se aplica en el siguiente `/reload`). La primera vez se usa el idioma del
juego (español si el juego está en español; inglés en cualquier otro). Los textos que Joby lee del
propio juego (recetas nuevas y «Según el juego») siguen en el idioma del juego.

## Qué hace cada pestaña

Los objetos y recetas usan los colores de rareza del juego: Pobre (gris), Común (blanco), No común
(verde), Raro (azul), Épico (morado) y Legendario (naranja). Una receta toma el color de lo que
fabrica.

### Inicio

La portada de Joby.

![Pestaña Inicio](assets/screenshots/inicio.png)

### Mapa

Materiales, instructores y misiones de cada una de tus profesiones, dibujados sobre los mapas del
propio juego junto a tu posición.

- Pulsa un resultado para ver todos los sitios conocidos, con el nombre de la zona y las
  coordenadas sobre el mapa.
- El buscador ignora las tildes y busca en los materiales de todas las profesiones.
- En pesca se muestran los bancos y las aguas abiertas. Las zonas de aguas abiertas solo salen de
  datos de Classic y están marcadas como una única fuente sin contrastar.
- Si algo solo sale en una banda que todavía no está abierta, Joby lo avisa.

![Pestaña Mapa](assets/screenshots/mapa.png)

### Mazmorras y Bandas

Cada mazmorra y banda con su imagen, nivel y zona, sus jefes y **solo lo que interesa para las
profesiones**.

- «6 para ti» indica cuántas cosas pueden servir a tus profesiones.
- En cada jefe aparece primero lo que puedes usar y aún no has aprendido. Lo de otras profesiones
  sale atenuado, con la etiqueta «Para Herrería», «Para Alquimia», etc.
- Al pulsar un objeto, el mapa muestra la entrada de la mazmorra con sus coordenadas.
- También lo demás que hay dentro (otros enemigos, desuello, recolección, instructores y
  recompensas de misión) y la entrada en el mapa. El juego no incluye mapas interiores.

![Pestaña Mazmorras y Bandas](assets/screenshots/mazmorras.png)

### Info

Las cuentas de cada receta: coste de fabricarla, precio de venta, beneficio y si compensa.

- Pulsa **«Actualizar precios»** con la casa de subastas abierta (el juego permite un análisis
  completo cada 15 minutos). Si tienes Auctionator, sus precios sirven de reserva.
- Para cada material indica si sale más barato comprarlo al vendedor, en subasta o fabricarlo, y
  cuántos tienes.
- Muestra qué puede salir al desencantarlo, permite marcar favoritas y ordenar por ganar oro,
  ahorrar o subir nivel.
- La línea «Nivel necesario» indica con su color si la receta aún sube habilidad (naranja,
  amarillo, verde o gris).

Joby nunca compra, puja ni publica nada: solo lee.

![Pestaña Info](assets/screenshots/info.png)

### Recetas

Las recetas que te faltan, las que conoces o todas, con dónde conseguirlas (instructor, vendedor,
misión, botín o subasta). Al elegir una se ve lo que fabrica y cada material con su imagen, cuántos
tienes, cuánto cuesta, dónde conseguirlo y la ficha del juego al pasar el ratón.

- «Mapa» te lleva al sitio.
- El botón de chat (o Mayús + clic) escribe la receta en el chat con un enlace del juego. El mensaje
  solo se escribe: tú decides si lo envías. El juego no permite enlaces a páginas web.

![Pestaña Recetas](assets/screenshots/recetas.png)

### Aprender

Solo lo necesario para aprender y subir cada profesión. Cada rango sube el máximo en 75 puntos
(75, 150, 225 y 300) y Joby selecciona el siguiente que te toca.

- Indica la habilidad y el nivel de personaje necesarios y lo que cuesta.
- Muestra los instructores de la Alianza, el libro o la misión, según el rango.
- Al pulsar un instructor, el mapa enseña dónde está.

### Gracias

El creador, la hermandad y su estandarte. Si Joby da fallos, pulsa **«Actualizar»** y después
**«Aceptar»**: los datos guardados empiezan de cero (tus favoritas se conservan), se recarga la
interfaz y Joby dice si sus archivos de datos se han cargado. No repara archivos dañados; para eso,
vuelve a instalarlo. No se puede usar en combate.

El botón **«Developer»** ofrece la página del desarrollador. Los addons no pueden abrir el
navegador, así que Joby muestra el enlace para copiarlo con Ctrl+C.

## Cómo funciona

- Lee tus profesiones y tu nivel del propio juego. Las recetas conocidas se detectan desde tu libro
  de hechizos; si el juego no informa de ninguna, Joby te pide abrir una vez la ventana de esa
  profesión.
- Trae sus propios datos, obtenidos de las tablas del cliente y de bases de datos de la comunidad.
  Cada lugar indica su fiabilidad: comprobado en Forever, dos fuentes o una sola.
- Los addons no tienen acceso a internet: los datos nuevos llegan con cada versión de Joby. Si el
  juego es más reciente que los datos, avisa al entrar.
- Los datos pueden estar incompletos o tener errores.

La imagen de portada se convierte desde `assets\cover.png` y el estandarte desde
`assets\tabard.png` con `tools\build_art.ps1`. Las capturas, el emblema y los demás elementos del
juego pertenecen a Blizzard Entertainment. Joby es gratuito y no está afiliado a Blizzard.

## Game data

`Joby/Data` is generated by contrasting three sources:

| Source | Used for | If it fails |
|---|---|---|
| Game client tables of the newest `wowf` build, through [wago.tools](https://wago.tools) | Names, reagents, skill thresholds, yields, item prices (official: they win) | Last cached build |
| [ForeverDB](https://github.com/foreverfraddons/forever-db) (GPL-3.0) | Where recipes and materials are found | Cached copy |
| [cMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0) | Second opinion on vendors, trainers, drops and skinning; open water fishing zones | Cached copy; skipped when there is none |

The addon labels every source as confirmed in game, matched by two sources, or single source.
ForeverDB itself builds partly on cMaNGOS, so a match is not fully independent evidence. When the
client offers its own "where to learn it" text, it is shown first.

ForeverDB builds on QuestieDB, VMaNGOS, cMaNGOS, pfQuest, AllTheThings, Drop Tables (CC BY-SA 4.0;
includes data from Efficient Games, CC BY 4.0, and Everloot, CC BY-SA 4.0) and others. Full
notices: `Joby/Data/LICENSE-*.txt`. Blizzard names and game data belong to Blizzard.

The game gives addons no internet access, so data is refreshed here and shipped with each release:

```
python tools\build_data.py [path-to-forever-db]
```

Downloads are validated before replacing the cache in `.tools/data`, and the existing data files
are kept when the result does not pass validation. What was downloaded, cached and corrected is
written to `.tools/data/build_report.txt`.

## Staying up to date

- **In game, no release needed:** opening a profession window teaches Joby every recipe the
  shipped data lacks (name, materials, product and amount). They are shown as "Nueva" and saved for
  all characters until the game is updated, when they are read again. Where to get them arrives with
  the next data release, or sooner through the game's own source text.
- **Removed content:** every build starts from scratch. Items the current client does not describe
  are left out, and so are recipes whose product or materials are among them.
- **Stale data warning:** at login Joby says so when the game build is newer than its data.
- **In the data build:** recipes and items the client tables gain after
  `tools/baseline_client_spells.json` was taken are added even before the community database lists
  them, and the TOC interface number follows the newest client build.
- **Automatic releases:** `.github/workflows/release.yml` rebuilds the data every 6 hours on GitHub
  and, only when something changed and the tests pass, publishes a new release.
- **No pinned dependencies:** the addon bundles no libraries. The workflow uses only the tools of
  GitHub's runner (no third party actions) and installs the newest `lupa` before each run. The last
  good downloads are kept in the `data-cache` pre-release.
- **Releasing by hand:** `python tools\build_data.py`, `python tools\bump_version.py`,
  `python tests\run.py`, `python tools\package.py`.

### Reaching players without any action on their side

An addon cannot update itself, and GitHub releases do not reach installed copies. Players who
install Joby with the CurseForge app get new versions automatically; a manual ZIP install does not.
The workflow uploads each release to CurseForge once the author has done this a single time:

1. Create the Joby project on [CurseForge](https://authors.curseforge.com) and upload the first
   ZIP by hand so it can be approved. The project texts are in [CurseForge/pagina.md](CurseForge/pagina.md).
2. Create an [API token](https://authors.curseforge.com/#/settings/api-tokens) and save it in the
   GitHub repository as the secret `CF_API_TOKEN`.
3. Save the numeric project id as the repository variable `CF_PROJECT_ID`.

If an upload fails, run the workflow by hand with `force` enabled.

## Install

1. Extract the release ZIP into `<World of Warcraft>\_forever_\Interface\AddOns\`.
   The result must be `...\AddOns\Joby\Joby.toc`. The game can be installed on any drive.
2. Restart the game and enable Joby in the AddOns list of the character screen.

The X closes the window and leaves Joby's round button on the minimap, or inside a minimap button
collector such as OneForAll. If you hide that button, recover Joby from `Esc > Options > AddOns > Joby`.

## GitHub and CurseForge

| Where | What goes there |
|---|---|
| CurseForge | Only what is in [CurseForge/](CurseForge/LEEME.md): the addon ZIP (built from `Joby/`), the avatar and the page texts. |
| GitHub | The whole repository: `Joby/` (the addon), `tools/`, `tests/`, `.github/`, `assets/` (art sources) and the documentation. The ZIP is not committed; releases carry it. |

## Architecture

| Folder | Content |
|---|---|
| `Joby/Core` | Pure Lua: state, validation, layout, catalogue and pricing. No game calls. |
| `Joby/Data` | Generated game data, built into tables only when first read. |
| `Joby/Adapters` | Access to the game API. |
| `Joby/UI` | Frames built from Blizzard templates and textures (referenced, never redistributed). |
| `Joby/Locales` | Every text the player sees. |
| `Joby/Bootstrap.lua` | Wires everything and listens to game events. |

## Development

Tests run on Lua 5.1 through [lupa](https://pypi.org/project/lupa/) (`pip install lupa`):

```
python tests\run.py
python tools\package.py
```

The smoke test uses a stubbed game API: visual behavior must be checked in game.

## Security rules

No `loadstring` or `RunScript`, saved data is validated on load, no communication with other
players and no automatic chat messages. The only secure button runs `/reload`, for the repair and
the language change, because addons may not call `ReloadUI`.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
