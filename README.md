# OpenTune 9

Cliente de **YouTube Music** para **iPad mini 1 / iOS 9 (armv7)**, port nativo
en Objective-C/UIKit del [OpenTune](https://github.com/Arturo254/OpenTune) de
Arturo254.

- Nombre visible: **OpenTune 9**
- Bundle: `com.lofturb.opentune9`
- Ejecutable: `OpenTune9`
- Objetivo: armv7, iOS 9.0+, probado en iPad mini 1 (`iPad2,6`)
- Compilación: Theos + GitHub Actions; firma ad-hoc con `ldid`

La documentación completa (estructura, compilación, instalación y uso) está en
**[LEEME.md](LEEME.md)**.

## Compilar

```powershell
# local (Linux/macOS con Theos)
cd app
make clean && make package FINALPACKAGE=1 PACKAGE_FORMAT=ipa

# o sube el repositorio a GitHub y usa el workflow "Construir IPA"
```

El `.ipa` se publica en **Releases** y en **Artefactos**.

## Estado

✅ Compila en GitHub Actions (Theos, armv7 + SDK 9.3, ~1 min) y el Release
`build-…` contiene el IPA verificado: `armv7`, mínimo iOS 9.0, firmado con
`ldid` (listo para AppSync Unified).

La versión **1.3.0** añade:
- **Búsqueda en la cola de reproducción** (filtra por título, artista o álbum y
  conserva el orden original al reproducir o eliminar).
- **Portadas manuales para canciones locales**: desde las opciones de una lista
  o de una pista local, busca la portada con iTunes Search usando el título,
  el artista y el nombre del archivo, la guarda en caché y la asigna a la lista.
- **Reproducción anti-bot más robusta**: el flujo de `player` usa una sesión
  anónima sin cookies compartidas ni caché, renueva el `visitorData` desde
  YouTube Music (con YouTube como alternativa), añade `playbackContext` y
  reconoce también los avisos anti-bot localizados en español.

La base de la reproducción sin sesión (versión **1.0.4**) usa el perfil
`VISIONOS` actual (el mismo que yt-dlp) y **renueva el `visitorData`** al
empezar, que era lo que hacía que YouTube respondiera «Sign in to confirm you're
not a bot». El botón ▶ reintenta la canción.

## Licencia

GNU General Public License v3.0 — ver [LICENSE](LICENSE). Port no oficial; no
está afiliado a Google, YouTube ni Apple.
