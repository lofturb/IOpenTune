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

La versión **1.6.0** amplía la búsqueda de portadas locales con varias
fuentes en cadena:
- **iTunes** por canción (incluye reintento en EE. UU. y búsqueda solo por
  título) y por **álbum** usando los metadatos incrustados en el archivo.
- **Deezer** por canción y por álbum, sin clave de API.
- **MusicBrainz + Cover Art Archive** para catálogos menos comerciales.
- **YouTube Music** como último recurso, usando la portada de la canción
  encontrada con una coincidencia estricta de título, artista y duración.
- Se aprovechan mejor los metadatos locales (título, artista y **álbum**) y se
  rechazan respuestas que no sean imágenes reales antes de guardar la portada.

La versión **1.5.0** añadió el **Feed personal** basado en una lista elegida,
el círculo con porcentaje de progreso al buscar portadas (omitiendo las que ya
tienen portada, incluidas las de caché) y el botón de tres puntos en el modo
de selección múltiple.

La versión **1.4.0** añadió la selección múltiple en listas, las descargas en
paralelo, la reproducción fiel a la lista original, la corrección de portadas
locales y la acción para añadir la canción actual a una lista desde el
reproductor.

La versión **1.3.0** añadió la búsqueda en la cola de reproducción, las
portadas manuales para canciones locales y una sesión anti-bot más robusta.

La base de la reproducción sin sesión (versión **1.0.4**) usa el perfil
`VISIONOS` actual (el mismo que yt-dlp) y **renueva el `visitorData`** al
empezar, que era lo que hacía que YouTube respondiera «Sign in to confirm you're
not a bot». El botón ▶ reintenta la canción.

## Licencia

GNU General Public License v3.0 — ver [LICENSE](LICENSE). Port no oficial; no
está afiliado a Google, YouTube ni Apple.
