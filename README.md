<p align="center">
  <img src="assets/cover.png" alt="Joby" width="360">
</p>

<h1 align="center">Joby</h1>

<p align="center">
  <b>Your professions helper for World of Warcraft: Forever</b><br>
  Tu ayudante de profesiones para World of Warcraft: Forever
</p>

<p align="center">
  <a href="https://github.com/DogSoulDev/Joby/releases/latest"><b>Download</b></a>
  &nbsp;·&nbsp;
  <a href="#english"><b>English</b></a>
  &nbsp;·&nbsp;
  <a href="#espanol"><b>Español</b></a>
</p>

---

<a id="english"></a>

## What is Joby?

Joby is a professions assistant for **World of Warcraft: Forever**. It shows you **what to craft, where to find the materials, what it costs and who needs your help**.

Mouse only, no commands · English and Spanish · Free · Alliance

## Install

1. **Download** the ZIP from the [latest release](https://github.com/DogSoulDev/Joby/releases/latest).
2. **Extract it** into `World of Warcraft\_forever_\Interface\AddOns\`. You should end up with `AddOns\Joby\Joby.toc`.
3. **Log in**, click the Joby icon by the minimap and open your profession window once so Joby can read your recipes.

> **Not sure what something does?** Hover over the **?** button in the main window, **Order sheet** or **My contacts** for a quick explanation.
>
> The screenshots below show the development version, so a few details may be ahead of the latest release.

## A quick tour

The seven main tabs sit across the top of the window. The heart icon next to the gear opens **Thanks**, and the gear opens **Options**.

### Home

A summary of your professions and what you can do next: training a new rank, recipes you can learn now, where to gather and the state of your shopping list. Click any line to jump straight there.

<p align="center">
  <img src="assets/screenshots/home.png" alt="Home tab with a card for each profession and shortcuts to ranks, recipes and map" width="760">
</p>

### Prices

Open the auction house and click **Update prices** (only available in this tab) to record materials, craftable items and recipes in one go. Joby lets you know in chat when the scan finishes.

- The game allows one full scan every 15 minutes.
- If Joby doesn't have its own price for an item, it shows Auctionator's price (if you have it installed).
- From your second scan onwards, green up arrows and red down arrows show how prices moved.
- Filter by profession, type or search, and click any item to see its sources, the recipe it teaches and what uses it. Prices are estimates and change over time.

<p align="center">
  <img src="assets/screenshots/prices.png" alt="Prices tab showing item list, Update prices button and Spider's Silk drop sources" width="760">
</p>

### Professions

Everything about your learned professions lives here, split into four views: **Ranks**, **Guide**, **Recipes** and **My list**.

#### Recipes

Browse known or missing recipes, check materials (bags and bank included), compare crafting cost against auction value (minus the 5% cut) and see whether it is cheaper to buy or craft. Click **Add to the list** on any recipe to build your shopping list under **My list**, or use **Guide** to see what to craft or where to gather to skill up.

<p align="center">
  <img src="assets/screenshots/recipes.png" alt="Professions Recipes view showing crafting cost, profit and required materials" width="760">
</p>

#### Ranks

See all four ranks (**Apprentice**, **Journeyman**, **Expert**, **Artisan**), which ones you have learned, level and skill requirements, and where to find trainers or books. Trainers in your current zone are highlighted in green.

<p align="center">
  <img src="assets/screenshots/ranks.png" alt="Professions Ranks view showing learned ranks and trainers in your zone" width="760">
</p>

### Map

Pick a profession at the top and filter by **Materials**, **Trainers**, **Quests**, **Elites and rares**, **My spots** or **Future**.

- Containers (clams, chests, bags) show what drops or sells them.
- Creatures show their portrait in lists and on map pins (with a skull fallback). Hover over a creature to preview it in 3D.
- **My spots** marks herbs, veins and fishing pools you gather, with border colors showing if they still give skill points.

<p align="center">
  <img src="assets/screenshots/map.png" alt="Map tab showing where Elemental Air drops in Silithus" width="760">
</p>

### Dungeons

Check which dungeon and raid drops or recipes matter for your professions. Filter at the top by **All my professions** or a single one, and inside each instance by **My professions**, **Recipes only** or **Missing recipes** (learned ones show as **Already known**). Click **Map** to locate the entrance, or read the short tip on reaching the bosses.

WoW: Forever's 9 new five-player dungeons (*The Hall of Thanes*, *Ruins of Lordaeron*, *Excavation Site: Wetlands*, *City of Dalaran*, *The Drowned City*, *Krol'dok Stronghold*, *Alcaz Prison*, *Blackmaw Hold*, *The Shaper's Terrace*) and 2 new raids (*The Barrow Deeps*, *Hyjal Summit*) are marked **NEW**.

<p align="center">
  <img src="assets/screenshots/dungeons.png" alt="Dungeons tab showing instances, recipe counts and NEW tag for WoW Forever dungeons" width="760">
</p>

### Camping

Light a campfire and place camp objects nearby (they all share a 1-hour cooldown). Select any object to see its effect, skill requirement, materials and where to get it, or add it to your shopping list.

<p align="center">
  <img src="assets/screenshots/camping.png" alt="Camping tab showing camp objects, effect description and materials" width="760">
</p>

### Jobs

See who asks in chat for something your professions can make or provide.

<p align="center">
  <img src="assets/screenshots/jobs.png" alt="Jobs tab listening to chat with profession filters and My contacts button" width="760">
</p>

#### How it works

1. Open **Jobs** and click **Accept** on the notice. Until you accept, Joby reads no chat messages.
2. Matching requests appear in the list (green means you know the recipe or have the material; check the card text in case materials are missing).
3. Click a request to open its card. Use a quick reply (**"Got mats?"**, **"Send recipe"**, **"What's needed?"**, **"Where are you?"**, **"I have it"**, **"How many?"**), **Reply**, or **Prepare order** (for known recipes). Joby only writes the whisper; **you send it**.
4. Mark the request **Done** when you finish (clicking **Say thanks** in the order sheet marks it for you). **Dismiss** hides that player for 10 minutes.

Joby can make mistakes or miss messages. Requests last 10 minutes (up to 50 at once) and are never saved or shared.

#### Order sheet

From a known recipe request, click **Prepare order** to set up your reply:

1. Mark who brings each material.
2. Pick the payment option: no payment talk, free, ask for a tip, optional tip or a gold price.
3. Choose the message language (English or Spanish), check the preview and click **Prepare whisper** (long messages are prepared in parts). When the trade is over, click **Say thanks**.

#### My contacts

Keep a private list of players on your own computer. Mark anyone as **Trusted** (green) or **Trouble** (red), from **My contacts** or directly on their request card. Next time they ask in chat, their mark and your note appear next to their name.

- Search your contacts, fold or expand both sections, click a contact to edit them, or whisper and remove them from their row.
- **Add contact:** enter first and last name, an optional note, and choose **Trusted** or **Trouble**.
- **Last whisper:** fills in the name of the last person you whispered with in this session.

### Small window

Click the compact button next to the **X** to switch Joby into a smaller window with **Prices**, **Professions** and **Jobs**. Under **Professions**, you also see **Pending quests** you can do right now; click one to open it on the map. Click any item or request to jump back to the full window.

<table>
  <tr>
    <td align="center" width="33%"><b>Prices</b><br><img src="assets/screenshots/compact-prices.png" alt="Compact Prices view" width="300"></td>
    <td align="center" width="33%"><b>Professions</b><br><img src="assets/screenshots/compact-professions.png" alt="Compact Professions view with pending quests" width="300"></td>
    <td align="center" width="33%"><b>Jobs</b><br><img src="assets/screenshots/compact-jobs.png" alt="Compact Jobs view listening to chat" width="300"></td>
  </tr>
</table>

### Skill-size icon and action bar

In the small window, click the **-** button next to **?** to shrink Joby into a small icon you can drag anywhere near your bars. Right-click that icon and choose **Put on the action bar** to create a **Joby** macro on your cursor, then drop it into an action bar slot. Both the on-screen and action bar icons show a red number when job requests are waiting.

<table>
  <tr>
    <td align="center" width="50%"><b>Skill-size icon</b><br><img src="assets/screenshots/mini-icon.png" alt="Joby shrunk to a skill-sized icon" width="71"></td>
    <td align="center" width="50%"><b>On the action bar</b><br><img src="assets/screenshots/action-bar.png" alt="Joby macro placed on a WoW action bar" width="266"></td>
  </tr>
</table>

## Tips

- **Shopping list:** click **Add to the list** on any recipe or camp item to track total materials and missing cost under **My list**.
- **Go back:** right-click anywhere inside the window to return to the previous view.
- **Options:** click the gear icon to adjust interface size, text size, high-contrast text, opacity, large map markers, minimap icon visibility and **My spots**.
- **Something acting up?** Open **Thanks** (the heart icon) and click **Repair**, or use **Reset interface** in **Options**. Both keep your shopping list and contacts.

## Good to know

- Joby does not buy, sell, post auctions or send messages for you.
- Game data may be incomplete or contain errors.
- Deals are between players. To the fullest extent permitted by law, neither Joby nor its creator is liable for scams, lost gold or items, account penalties or the conduct of others.
- To update Joby, simply extract the latest release over your existing folder.

## Using the code

Joby is open source under **GPL v3**. If you use the code or the addon, **you must credit** [DogSoulDev](https://dogsouldev.github.io/Web/). As a courtesy, please [let the developer know](https://dogsouldev.github.io/Web/), and do not copy this repository with AI tools without telling them first. See [NOTICE](NOTICE) for details.

---

<a id="espanol"></a>

## ¿Qué es Joby?

Joby es un ayudante de profesiones para **World of Warcraft: Forever**. Te muestra **qué fabricar, dónde conseguir los materiales, cuánto cuesta y quién necesita tu ayuda**.

Solo ratón, sin comandos · Español e inglés · Gratis · Alianza

> Las capturas muestran la interfaz en inglés y corresponden a la versión de desarrollo; algunas funciones pueden llegar en una próxima actualización.

## Instalación

1. **Descarga** el ZIP de la [última versión](https://github.com/DogSoulDev/Joby/releases/latest).
2. **Descomprímelo** en `World of Warcraft\_forever_\Interface\AddOns\`. Debe quedar `AddOns\Joby\Joby.toc`.
3. **Entra al juego**, pulsa el icono de Joby junto al minimapa y abre una vez la ventana de tu profesión para que Joby lea tus recetas.

> **¿Dudas sobre qué hace algo?** Pasa el ratón por el botón **?** de la ventana principal, de **Ficha de encargo** o de **Mis contactos** para ver una explicación rápida.

## Un paseo por Joby

Las siete pestañas principales están arriba. El corazón junto al engranaje abre **Gracias**, y el engranaje abre **Opciones**.

### Inicio

Resumen de tus profesiones y de lo siguiente que puedes hacer: subir de rango, recetas que ya puedes aprender, dónde recolectar y el estado de tu lista de la compra. Pulsa cualquier línea para ir directo allí.

<p align="center">
  <img src="assets/screenshots/home.png" alt="Pestaña Inicio con una tarjeta por profesión y accesos a rangos, recetas y mapa (interfaz en inglés)" width="760">
</p>

### Precios

Abre la casa de subastas y pulsa **Actualizar precios** (solo está en esta pestaña) para guardar de una vez materiales, objetos fabricables y recetas. Joby te avisa en tu chat cuando termina el escaneo.

- El juego solo permite un escaneo completo cada 15 minutos.
- Si Joby no tiene precio propio para un objeto, muestra el de Auctionator (si lo tienes instalado).
- A partir del segundo escaneo verás flechas verdes hacia arriba o rojas hacia abajo para indicar si el precio ha subido o bajado.
- Filtra por profesión, tipo o texto y pulsa cualquier objeto para ver dónde conseguirlo, qué receta enseña y en qué se usa. Los precios son orientativos y cambian.

<p align="center">
  <img src="assets/screenshots/prices.png" alt="Pestaña Precios con lista de objetos, botón Actualizar precios y fuentes de Seda de araña (interfaz en inglés)" width="760">
</p>

### Profesiones

Todo lo relacionado con tus profesiones aprendidas está aquí, en cuatro vistas: **Rangos**, **Guía**, **Recetas** y **Mi lista**.

#### Recetas

Consulta las recetas que conoces o te faltan, revisa tus materiales (bolsas y banco), compara el coste de fabricación con el precio de subasta (descontando el 5 %) y comprueba si sale mejor fabricar o comprar. Pulsa **Añadir a la lista** en cualquier receta para llenar **Mi lista**, o entra en **Guía** para ver qué fabricar o dónde recolectar para subir de nivel.

<p align="center">
  <img src="assets/screenshots/recipes.png" alt="Vista Recetas de Profesiones con coste de fabricación, beneficio y materiales (interfaz en inglés)" width="760">
</p>

#### Rangos

Consulta los cuatro rangos (**Aprendiz**, **Oficial**, **Experto**, **Artesano**), cuáles tienes aprendidos, los requisitos de nivel y habilidad, y dónde encontrar instructores o libros. Los instructores en tu zona actual aparecen resaltados en verde.

<p align="center">
  <img src="assets/screenshots/ranks.png" alt="Vista Rangos de Profesiones con rangos aprendidos e instructores en tu zona (interfaz en inglés)" width="760">
</p>

### Mapa

Elige una profesión arriba y filtra por **Materiales**, **Instructores**, **Misiones**, **Élites y raros**, **Mis puntos** o **Futuro**.

- Los recipientes (almejas, cofres, bolsas) muestran qué enemigo o vendedor los da.
- Las criaturas muestran su retrato en las listas y en las chinchetas del mapa (con calavera si no hay retrato). Pasa el ratón por una criatura para verla en 3D.
- **Mis puntos** anota las plantas, menas y bancos de peces que recoges, con el borde de color según si aún te suben habilidad.

<p align="center">
  <img src="assets/screenshots/map.png" alt="Pestaña Mapa con los enemigos que sueltan Aire elemental en Silithus (interfaz en inglés)" width="760">
</p>

### Mazmorras

Mira qué botín y recetas de mazmorras o bandas sirven para tus profesiones. Filtra arriba por **Todas mis profesiones** o una sola, y dentro de cada estancia por **Mis profesiones**, **Solo recetas** o **Recetas que faltan** (las aprendidas aparecen como **Ya conocida**). Pulsa **Mapa** para ver la entrada o lee el consejo corto para llegar a los jefes.

Las 9 mazmorras nuevas de 5 jugadores de WoW: Forever (*El Salón de los Feudales*, *Ruinas de Lordaeron*, *Excavación: Los Humedales*, *Ciudad de Dalaran*, *La Ciudad Sumergida*, *Bastión Krol'dok*, *Prisión de Alcaz*, *Bastión Faucenegra*, *El Bancal del Creador*) y las 2 bandas nuevas (*Cavernas del Túmulo*, *Cima Hyjal*) llevan la etiqueta **NUEVO**.

<p align="center">
  <img src="assets/screenshots/dungeons.png" alt="Pestaña Mazmorras con estancias, recetas disponibles y etiqueta NUEVO (interfaz en inglés)" width="760">
</p>

### Acampada

Enciende una hoguera y coloca cerca los objetos de campamento (todos comparten 1 hora de reutilización). Pulsa cualquiera para ver su efecto, la habilidad que pide, sus materiales y dónde conseguirlo, o añádelo a tu lista de la compra.

<p align="center">
  <img src="assets/screenshots/camping.png" alt="Pestaña Acampada con objetos de campamento, efecto y materiales (interfaz en inglés)" width="760">
</p>

### Trabajo

Ve quién pide en el chat algo que tus profesiones pueden hacer o aportar.

<p align="center">
  <img src="assets/screenshots/jobs.png" alt="Pestaña Trabajo escuchando el chat, con filtros por profesión y botón Mis contactos (interfaz en inglés)" width="760">
</p>

#### Cómo funciona

1. Abre **Trabajo** y pulsa **Aceptar** en el aviso. Hasta entonces, Joby no lee el chat.
2. Aparecen las peticiones compatibles (en verde si sabes la receta o tienes el material; revisa el texto por si faltan materiales).
3. Pulsa una petición para abrir su ficha. Usa una respuesta rápida (**«¿Materiales?»**, **«Enviar receta»**, **«¿Qué necesitas?»**, **«¿Dónde estás?»**, **«Lo tengo»**, **«¿Cuánto?»**), **Responder**, o **Preparar encargo** (en recetas conocidas). Joby solo escribe el susurro; **tú lo envías**.
4. Marca la petición como **Hecha** al terminar (**Dar las gracias** desde la ficha de encargo la marca sola). **Descartar** oculta a ese jugador durante 10 minutos.

Joby puede equivocarse u omitir mensajes. Las peticiones duran 10 minutos (50 como máximo) y nunca se guardan ni se comparten.

#### Ficha de encargo

En una petición de receta conocida, pulsa **Preparar encargo** para montar la respuesta:

1. Marca quién pone cada material.
2. Elige la forma de pago: no hablar de pago, gratis, pedir propina, propina opcional o un precio en oro.
3. Elige el idioma del mensaje (español o inglés), revisa la vista previa y pulsa **Preparar susurro** (si es largo, lo prepara por partes). Al acabar, pulsa **Dar las gracias**.

#### Mis contactos

Guarda tu lista privada de jugadores solo en tu ordenador. Marca a cualquiera como **De fiar** (verde) o **Problemas** (rojo), desde **Mis contactos** o en la propia ficha de su petición. La próxima vez que pida algo en el chat, verás su marca y tu nota junto al nombre.

- Tiene buscador, las dos secciones se pliegan, puedes pulsar un contacto para editarlo y cada fila tiene botones para susurrarle o quitarlo.
- **Añadir contacto:** escribe nombre y apellido, una nota opcional y elige **De fiar** o **Problemas**.
- **Último susurro:** rellena por ti el nombre de la última persona con la que susurraste en esta sesión.

### Ventana pequeña

El botón junto a la **X** cambia a **Vista compacta**, con **Precios**, **Profesiones** y **Trabajo**. En **Profesiones** verás también las **Misiones pendientes** que puedes hacer ya; pulsa una para abrirla en el mapa. Pulsa cualquier objeto o petición para volver a la ventana grande.

<table>
  <tr>
    <td align="center" width="33%"><b>Precios</b><br><img src="assets/screenshots/compact-prices.png" alt="Vista compacta de Precios (interfaz en inglés)" width="300"></td>
    <td align="center" width="33%"><b>Profesiones</b><br><img src="assets/screenshots/compact-professions.png" alt="Vista compacta de Profesiones con misiones pendientes (interfaz en inglés)" width="300"></td>
    <td align="center" width="33%"><b>Trabajo</b><br><img src="assets/screenshots/compact-jobs.png" alt="Vista compacta de Trabajo escuchando el chat (interfaz en inglés)" width="300"></td>
  </tr>
</table>

### Icono pequeño y barra de habilidades

En la ventana pequeña, el botón **-** junto a **?** convierte a Joby en un icono del tamaño de una habilidad que puedes arrastrar cerca de tus barras. Haz clic derecho sobre él y elige **Poner en la barra de habilidades** para colocar la macro **Joby** en tu cursor y soltarla en una casilla. Tanto el icono en pantalla como el de la barra de habilidades muestran un número rojo cuando hay peticiones de trabajo pendientes.

<table>
  <tr>
    <td align="center" width="50%"><b>Icono pequeño</b><br><img src="assets/screenshots/mini-icon.png" alt="Joby encogido a un icono del tamaño de una habilidad" width="71"></td>
    <td align="center" width="50%"><b>En la barra de habilidades</b><br><img src="assets/screenshots/action-bar.png" alt="Macro de Joby colocada en la barra de habilidades" width="266"></td>
  </tr>
</table>

## Consejos

- **Lista de la compra:** pulsa **Añadir a la lista** en cualquier receta u objeto de acampada para llevar la cuenta de materiales y del coste de lo que te falta en **Mi lista**.
- **Volver atrás:** haz clic derecho en cualquier parte de la ventana para regresar a la pantalla anterior.
- **Opciones:** pulsa el engranaje para ajustar tamaño de interfaz, tamaño de letra, alto contraste, opacidad, marcadores grandes, visibilidad del icono y **Mis puntos**.
- **¿Algo falla?** Entra en **Gracias** (el icono del corazón) y pulsa **Reparar**, o usa **Restablecer interfaz** en **Opciones**. En ambos casos se conservan tu lista de la compra y tus contactos.

## Bueno es saberlo

- Joby no compra, vende, publica subastas ni responde mensajes por ti.
- Los datos del juego pueden estar incompletos o tener errores.
- Los tratos son entre jugadores. En la máxima medida que permita la ley, ni Joby ni su creador responden de estafas, pérdidas de oro u objetos, sanciones de cuenta ni conductas de terceros.
- Para actualizar Joby, instala la última versión encima de la carpeta actual.

## Usar el código

Joby es software libre bajo licencia **GPL v3**. Si usas el código o el addon, **debes dar crédito** a [DogSoulDev](https://dogsouldev.github.io/Web/). Por cortesía, te pedimos que [avises al desarrollador](https://dogsouldev.github.io/Web/) y que no copies este repositorio con herramientas de IA sin decírselo antes. Tienes los detalles en [NOTICE](NOTICE).

<br>

---

<p align="center">
  Made by / Creado por <a href="https://github.com/DogSoulDev"><b>DogSoulDev</b></a> · <b>Sentsumoto Inspotify</b> · <b>Haribo Boys</b><br>
  <a href="DOCUMENTATION.md">Technical documentation / Documentación técnica</a> · <a href="LICENSE">GPL-3.0</a><br>
  <sub>Game images and assets belong to Blizzard Entertainment. Joby is not affiliated with Blizzard.<br>Las imágenes y elementos del juego pertenecen a Blizzard Entertainment. Joby no está afiliado a Blizzard.</sub>
</p>
