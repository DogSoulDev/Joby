# Qué se sube a CurseForge

Todo lo de CurseForge está en esta carpeta. El resto del proyecto es solo para GitHub.

| Archivo | Dónde va en CurseForge |
|---|---|
| `Joby-<versión>.zip` | Pestaña **Files**: es el addon. Súbelo tal cual, sin descomprimirlo |
| `avatar.png` | Imagen del proyecto |
| [pagina.md](pagina.md) | Textos para copiar y pegar al crear el proyecto. El archivo no se sube |
| `LEEME.md` | Esta guía. No se sube |

Además, CurseForge pide al menos una captura de pantalla hecha dentro del juego.

## El ZIP

Aquí solo hay un ZIP. No se guarda en GitHub (allí está en
[Releases](https://github.com/DogSoulDev/Joby/releases/latest)). Antes de subirlo a mano, comprueba
que su versión es la de la última release: GitHub puede publicar versiones nuevas por su cuenta.
Para generarlo, desde la carpeta del proyecto:

```
git pull
python tools\package.py
```

Con CurseForge configurado (ver
[README](../README.md#reaching-players-without-any-action-on-their-side)), las versiones nuevas se
suben solas.
