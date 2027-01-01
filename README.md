# Joby

<p align="center">
  <img src="assets/cover.png" alt="Joby, addon de profesiones para World of Warcraft: Forever" width="420">
</p>

**Joby es un addon para tus profesiones en World of Warcraft: Forever.** Te dice, sin salir del
juego, qué te falta por aprender, dónde conseguirlo, cuánto cuesta fabricarlo y quién está pidiendo
en el chat algo que tú sabes hacer.

No tienes que configurar nada ni escribir comandos: todo se hace con el ratón. Está en **español** y
en **inglés**, es gratuito, no necesita otros addons y está pensado para la **Alianza**.

*Professions assistant for WoW: Forever (client 1.60.1, interface 16001). Spanish and American
English.*

## Úsalo en 3 pasos

1. Descarga el ZIP de la [última versión](https://github.com/DogSoulDev/Joby/releases/latest) y
   descomprímelo en `World of Warcraft\_forever_\Interface\AddOns\`.
2. Entra con tu personaje y pulsa el botón redondo de Joby en el minimapa.
3. Elige una pestaña de abajo. Joby detecta solo tus profesiones y tu nivel.

## Así es Joby

### Inicio: tus profesiones de un vistazo

Tu nivel en cada una y lo que te toca hacer ahora, con atajos a rangos, recetas y mapa.

![Pestaña Inicio](assets/screenshots/inicio.png)

### Profesiones: qué fabricar y qué cuesta

Tus recetas, los materiales que necesitas, dónde conseguirlos y si te sale rentable.

![Pestaña Profesiones, vista Recetas](assets/screenshots/recetas.png)

### Mapa: dónde está cada cosa

Materiales, instructores y misiones de tus profesiones sobre el mapa del juego.

![Pestaña Mapa](assets/screenshots/mapa.png)

### Mazmorras: qué hay para ti

Cada mazmorra indica cuántas cosas te sirven y qué jefe las suelta.

![Pestaña Mazmorras](assets/screenshots/mazmorras.png)

![Botín de una mazmorra](assets/screenshots/botin.png)

### Acampada: objetos para tu campamento

Lo que pueden fabricar tus profesiones, para qué sirve y cómo conseguirlo.

![Pestaña Acampada](assets/screenshots/acampada.png)

### Trabajo: encuentra clientes

Joby mira el chat que ya ves y te apunta quién busca algo que ofrecen tus profesiones. Tú decides si
le respondes.

![Pestaña Trabajo](assets/screenshots/trabajo.png)

Creado por **Sentsumoto Inspotify**, hermandad **Haribo Boys**.

## Controles y opciones

El botón de Joby en el minimapa abre o cierra con un clic, muestra un menú con el clic derecho y se
mueve arrastrándolo. El botón del caramelo en forma de corazón abre **Gracias**.

Si un atajo te ha llevado a otra pestaña, vuelves con **«< Volver a …»**, con **clic derecho** en la
ventana o, en el Mapa, con el botón **«Volver»**: regresas a la receta, a la mazmorra o a la guía que
estabas mirando. El clic derecho también cierra las opciones, sale de un punto del mapa o
deselecciona una mazmorra.

La ventana se mueve arrastrándola y cambia de tamaño desde la esquina inferior derecha. La flecha de
arriba la reduce a una vista compacta con tus profesiones y su nivel, y el engranaje abre las
opciones: tamaño, opacidad, bloquear la posición y mostrar el icono. Para leer y ver mejor, también
permite agrandar el texto (hasta un 130 %), activar el alto contraste y agrandar los puntos del mapa.
Al agrandar el texto crecen con él los botones, las pestañas, las listas, los avisos y el tamaño mínimo
de la ventana; si no cabe en tu pantalla, el aumento se limita solo.

Si algo queda mal, **«Restablecer interfaz»** deja todas las opciones, la ventana, el icono y el idioma
como recién instalados y recarga la interfaz (no se puede en combate). Tu lista de la compra, tus
recetas, los precios y los puntos de recolección se conservan.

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

Lo que te queda por hacer, de un vistazo: la portada de Joby sobre una vista de la entrada de
Ventormenta y, debajo, una tarjeta por profesión
(en una, dos o tres columnas según el ancho). La barra de la profesión abre sus recetas, debajo hay
atajos a **Rangos**, **Recetas** y **Mapa**, y después lo que toca hacer: el
siguiente rango, las recetas que **ya puedes aprender** en un instructor, la ventana de
la profesión que falta por abrir o dónde recolectar. También resume tu lista de la compra.

### Iconos de objetos

Al pasar el ratón por un objeto en cualquier parte del juego, su ficha añade en qué recetas de tus
profesiones se usa y cuánto pide tu lista de la compra. Se puede desactivar en las opciones.

### Profesiones

Arriba se elige la profesión y, a la derecha, las subpestañas **Rangos**, **Recetas**, **Mi lista** y
**Guía**.

#### Guía

Qué te conviene hacer **ahora** con la profesión elegida, y después el camino completo.

- **Escanear la subasta:** la cabecera de la guía lee los precios (la casa de subastas tiene que
  estar abierta). Después, cada consejo dice en verde cuánto **ganas**, en naranja cuánto **te
  cuesta** o, si no se puede vender, cuánto **gastas**.
- **Mi consejo para ahora:** para los próximos puntos, la receta que más te conviene según la subasta,
  la que menos cuesta y una que ya sabes (solo aparecen las que sean distintas), con lo que gastas,
  lo que recuperas al vender y sus materiales.
- **Dónde recolectar ahora** (minería, herboristería, desuello y pesca): dónde ir para subir, qué se
  paga mejor y lo siguiente que desbloqueas, con las zonas más ricas. Las zonas peligrosas para tu
  nivel van al final y en rojo. Al pulsar una zona se abre en el Mapa, con las demás zonas al lado
  para cambiar sin salir y **«Volver»** para regresar a la guía. Las zonas salen de bases de datos y
  guías de la comunidad que mezclan datos de Classic; no están comprobadas en el juego. Lo que
  depende de reglas de Classic (habilidad para desollar y pescar, subida al recolectar y comisión de
  subasta) lleva un aviso en gris.
- **La ruta hasta 300:** por tramos, qué receta fabricar, cuántas veces, sus materiales y el coste
  aproximado. **«Añadir este tramo a la lista»** suma las fabricaciones del rango actual a tu lista de
  la compra (pulsarlo dos veces no las duplica).
- Las recetas se eligen entre las que conoces, enseña un instructor o vende un vendedor. Quedan fuera
  las de espera (cooldown) y las que solo se venden en festivales.
- Las fabricaciones de recetas amarillas o verdes son una **estimación**: el punto no es seguro. Sin
  precios de subasta el coste sale del precio de vendedor y se marca como aproximado.

#### Recetas

Las recetas que te faltan, las que ya puedes aprender en un instructor, las que conoces o todas,
con dónde conseguirlas (instructor, vendedor, misión, botín o subasta). El botín de un élite,
raro o jefe —también de los jefes de mundo— se marca como tal. Al elegir una se
ve lo que fabrica, cada material con su imagen, cuántos tienes y cuál es la forma más barata de
conseguirlo, y las cuentas: coste, precio de venta, beneficio y si compensa.

- Ordena por habilidad, ganar oro, ahorrar o subir habilidad. El color de «Requiere habilidad» indica si la
  receta aún sube habilidad (naranja, amarillo, verde o gris).
- **«Añadir a la lista»** monta tu **lista de la compra**: la subpestaña «Mi lista» suma todos los materiales,
  cuántos tienes y cuánto cuesta lo que falta.
- Pulsa **«Actualizar precios»** con la casa de subastas abierta (el juego permite un análisis
  completo cada 15 minutos). Si tienes Auctionator, sus precios sirven de reserva.
- «Mapa» te lleva al sitio, y el botón de chat (o Mayús + clic) escribe la receta en el chat con un
  enlace del juego. El mensaje solo se escribe: tú decides si lo envías.

Joby nunca compra, puja ni publica nada: solo lee.

#### Rangos

Solo lo necesario para aprender y subir cada profesión. Cada rango sube el máximo en 75 puntos
(75, 150, 225 y 300) y Joby selecciona el siguiente que te toca.

- Indica la habilidad y el nivel de personaje necesarios y lo que cuesta.
- Muestra los instructores de la Alianza, el libro o la misión, según el rango.
- Al pulsar un instructor, el mapa enseña dónde está.

### Mapa

Materiales, instructores y misiones de cada una de tus profesiones, dibujados sobre los mapas del
propio juego junto a tu posición.

- Joby apunta dónde recoges **plantas, menas y bancos de peces** y lo marca en el mapa. El borde de
  cada punto dice si aún te interesa: rojo (aún no puedes), naranja, amarillo, verde o gris (ya no
  sube). La vista **«Mis puntos»** los agrupa por recurso.
- En **Opciones > Mapa y recolección** puedes ocultarlos, ocultar solo los grises o borrarlos. Se
  comparten entre tus personajes y no salen de tu equipo. Dentro de mazmorras no se apuntan, y el
  desuello no deja punto. Los colores usan los umbrales de recolección de Classic.

- La vista **«Élites y raros»** reúne los élites, raros y jefes de fuera de mazmorra que sueltan
  recetas que te faltan (sin contar el botín aleatorio del mundo), con su nivel y dónde están.
- Pulsa un resultado para ver todos los sitios conocidos, con el nombre de la zona y las
  coordenadas sobre el mapa.
- El buscador ignora las tildes y busca solo en los materiales de tus profesiones.
- Las recetas y materiales de los que **todavía no se sabe de dónde salen** van aparte, en la opción
  **«Futuro»** del desplegable de Recetas y del Mapa. Vuelven solos a su lista cuando los datos traen
  un origen, ya los tienes o aparecen a la venta.
- Las **misiones de profesión** destacan: la lista dice la zona y el punto del mapa es más grande,
  con un halo dorado que parpadea.
- Cada mapa lleva el emblema de la **Alianza**, de la **Horda** o de **zona en disputa** (posible
  JcJ), según las tablas del cliente.
- En pesca se muestran los bancos y las aguas abiertas. Las zonas de aguas abiertas solo salen de
  datos de Classic y están marcadas como una única fuente sin contrastar. Si un pez sale en todas las
  aguas de una zona, se indica con «Pica en cualquier agua de la zona».
- Joby solo es para **WoW: Forever** y la **Alianza**: no muestra lo que solo sale en bandas clásicas
  todavía cerradas (Núcleo de Magma, Guarida Alanegra, Zul'Gurub, Ahn'Qiraj o Naxxramas), las recetas
  que lo necesitan, ni restos de pruebas de los desarrolladores.

### Mazmorras y Bandas

Cada mazmorra y banda con su imagen, nivel y zona, sus jefes y **solo lo que sirve a tus
profesiones** (si todavía no tienes ninguna, se muestra todo).

- «6 para ti» indica cuántas cosas de sus jefes pueden servir a tus profesiones.
- Cada objeto sale con el color y el nombre de su calidad (Común, No común, Raro, Épico…), y en verde
  lo que todavía no has aprendido o te sirve.
- **«Todo el botín»** reúne en una lista lo de todos los jefes y, detrás, lo de los demás enemigos y
  cofres, desuello, recolección, instructores y recompensas de misión.
- Debajo del nivel, un consejo corto para llegar a los jefes: accesos, llaves o eventos. Está resumido
  de Blizzard y de guías de la comunidad y no se ha comprobado en el juego.
- En cada jefe aparece primero lo que aún no has aprendido; con «Solo recetas» se ocultan los
  materiales.
- Las recetas que el juego pone en un jefe pero nadie ha visto caer todavía salen al final como
  **«Posible: sin % confirmado»** y no cuentan en «para ti».
- Al pulsar un objeto, el mapa muestra la entrada de la mazmorra con sus coordenadas.
- También lo demás que hay dentro (otros enemigos, desuello, recolección, instructores y
  recompensas de misión) y la entrada en el mapa. El juego no incluye mapas interiores.

### Acampada

Los objetos de campamento que fabrican **tus** profesiones: qué ventaja dan a tu nivel, cuántas
hogueras ocupan, sus materiales y cómo conseguir la receta.

### Trabajo

Filtra, en tu propio ordenador, el chat que ya ves (canales, decir, gritar y hermandad) y anota quién
**pide** algo que ofrecen tus profesiones. Ignora a otros vendedores y el reclutamiento de
hermandades.

- En **verde**, lo que sabes hacer (indica si llevas los materiales). También detecta quien compra
  lo que recolectas.
- Reconoce enlaces de objetos y encantamientos, nombres completos de recetas y, en castellano e
  inglés, las formas habituales de pedir («busco», «ocupo», «me hacen falta», «can anyone», «wtb»…)
  un oficio o sus productos («encantar», «bolsas», «pociones», «lingotes», «cuero»…).
- También entiende abreviaturas habituales («engi», «pele», «herre», «LW») y palabras pegadas
  («LFenchanter», «WTBbags»). No puede cubrir toda la jerga: si se le escapa un mensaje, avísanos.
- Arriba, una ficha por cada profesión tuya con sus peticiones; al pulsarla se filtra la lista.
- **Responder** prepara un susurro que tú revisas y envías. **Descartar** oculta a ese jugador
  10 minutos.
- No publica anuncios ni contesta solo, y no guarda ni comparte mensajes: las peticiones caducan a
  los 10 minutos.
- No lee ningún mensaje hasta que aceptas el aviso legal (normas de Blizzard y exención de
  responsabilidad), que se muestra la primera vez.

Los tratos son entre jugadores; Joby no los verifica. En la máxima medida que permita la ley, ni
Joby ni su creador responden de estafas, pérdidas, sanciones o conductas de terceros.

### Gracias

El creador, la hermandad y su estandarte. Si Joby da fallos, pulsa **«Actualizar»** y después
**«Aceptar»**: los datos guardados empiezan de cero (tu lista de la compra se conserva), se recarga la
interfaz y Joby dice si sus archivos de datos se han cargado. No repara archivos dañados; para eso,
vuelve a instalarlo. No se puede usar en combate.

El botón **«Desarrollador»** ofrece [la página del desarrollador](https://dogsouldev.github.io/Web/). Los addons no pueden abrir el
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

Las capturas, el emblema y los demás elementos del juego pertenecen a Blizzard Entertainment. Joby
es gratuito y no está afiliado a Blizzard.

## Ayuda a completar los datos (opcional)

Dónde cae cada cosa, quién la vende o qué misión la da solo se sabe jugando. Si quieres aportarlo:

1. Instala el addon [ForeverDB Collector](https://foreverdb.wiki/addon/), que es de otro proyecto.
2. Juega con normalidad y cierra sesión o escribe `/reload`.
3. Sube su archivo en [foreverdb.wiki/contribute](https://foreverdb.wiki/contribute/) (pide entrar
   con Discord).

Joby usa ForeverDB como fuente, así que lo aceptado allí llega en una versión posterior. Joby no
recoge ni envía nada, y funciona igual si no participas.

## Game data

`Joby/Data` is generated by contrasting three sources:

| Source | Used for | If it fails |
|---|---|---|
| Game client tables of the newest `wowf` build, through [wago.tools](https://wago.tools) | Names, reagents, skill thresholds, yields, item prices, zone factions; Blizzard's hotfixes included (official: they win) | Last cached build |
| [ForeverDB](https://github.com/foreverfraddons/forever-db) (GPL-3.0) | Where recipes and materials are found | Cached copy |
| [cMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0) | Second opinion on vendors, trainers, drops and skinning; open water fishing zones | Cached copy; skipped when there is none |

The addon labels every source as confirmed in game, matched by two sources, or single source.
ForeverDB itself builds partly on cMaNGOS, so a match is not fully independent evidence. When the
client offers its own "where to learn it" text, it is shown first.

ForeverDB builds on QuestieDB, VMaNGOS, cMaNGOS, pfQuest, AllTheThings, Drop Tables (CC BY-SA 4.0;
includes data from Efficient Games, CC BY 4.0, and Everloot, CC BY-SA 4.0) and others. Full
notices: `Joby/Data/LICENSE-*.txt`. Blizzard names and game data belong to Blizzard.

Items added by hotfix have no Spanish name in the client tables; it is taken from
[Wowhead](https://www.wowhead.com) and cached in `tools/names_esES.json`.

Dungeon and raid fights are the ForeverDB journal completed with the client's encounter list, and
instance levels are the ones of the client's group finder. Bosses ForeverDB leaves unnamed are named
by Wowhead (`tools/names_boss.json`).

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
- **Official hotfixes:** `.github/workflows/hotfixes.yml` reads Blizzard's hotfix article daily and
  opens an issue when something about professions is new, listing the quantities that differ from
  Joby. It never changes data and cannot block a release. Try it with
  `python tools\hotfix_watch.py --dry-run`.
- **No pinned dependencies:** the addon bundles no libraries. The workflow uses only the tools of
  GitHub's runner (no third party actions) and installs the newest `lupa` before each run. The last
  good downloads are kept in the `data-cache` pre-release.
- **Releasing by hand:** `python tools\build_data.py`, `python tools\bump_version.py`,
  `python tests\run.py`, `python tools\package.py`.

An addon cannot update itself: to get a new version, install the latest release again.

## Install

1. Extract the ZIP of the [latest release](https://github.com/DogSoulDev/Joby/releases/latest) into `<World of Warcraft>\_forever_\Interface\AddOns\`.
   The result must be `...\AddOns\Joby\Joby.toc`. The game can be installed on any drive.
2. Restart the game and enable Joby in the AddOns list of the character screen.

The X closes the window and leaves Joby's round button on the minimap, or inside a minimap button
collector such as OneForAll. If you hide that button, recover Joby from `Esc > Options > AddOns > Joby`.

## Architecture

| Folder | Content |
|---|---|
| `Joby/Core` | Pure Lua: state, validation, layout, catalog, pricing, shopping list, what to do next (`Advisor`), leveling route (`Guide`), where to gather (`Routes`), camp objects (`Camp`), chat requests (`Requests`), dungeon loot (`Dungeons`) and gathering spots (`Gathering`). |
| `Joby/Data` | Generated game data, built into tables only when first read. |
| `Joby/Adapters` | The only place that reads the game API. Knows nothing about the interface. |
| `Joby/UI` | Frames built from Blizzard templates and textures (referenced, never redistributed). |
| `Joby/Locales` | Every text the player sees. |
| `Joby/Bootstrap.lua` | Wires everything and listens to game events. |

Rules go in `Core` with a test; `UI` only decides how they look, what a click does (through `App`)
and asks `Adapters` about the game. The tests fail if a layer breaks this. Sizes and offsets that
hold text go through `Widgets.responsive`, so they follow the text size option.

### Extending

| To add | Change |
|---|---|
| A profession | Its traits in `Core/Professions.lua`, its `SKILL_<id>` name in every locale and its id in `SKILLS` of `tools/build_data.py`. |
| A tab | A page in `UI`, listed in `Joby.toc`, created in `UI/Pages.lua` and declared in `TABS` of `UI/Window.lua`. Saved tab names are validated in `Core/Config.lua`. |
| A text | The same key in every file of `Locales`. The tests fail otherwise. |
| A language | Beyond its locale file: the language checks in `Core/Config.lua`, `Core/Data.lua`, `Adapters/Game.lua` and `UI/Window.lua`, and its data names in `tools/build_data.py`. Only English and Spanish are wired today. |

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
