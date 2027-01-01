# Cómo se evitó el bloqueo anti-bot de YouTube («inicia sesión para confirmar que no eres un robot»)

Documento técnico de referencia. Explica el problema que apareció en 2026 en
OpenTune 9 (y que afecta igual a iTube y a cualquier cliente de terceros) y la
solución aplicada en la versión **1.0.4** (commits `01a790d`, `fb740be`,
`f0d4819`, `cfa9434`) y su equivalente en iTube.

## 1. Resumen en una frase

No se «inició sesión» en YouTube ni se falsificó una cuenta: la app pide un
**`visitorData` nuevo** a la web de YouTube Music, se presenta ante
`/youtubei/v1/player` como el **cliente oficial `VISIONOS`** (el mismo perfil
que usa yt-dlp en 2026) y, si aun así llega el aviso anti-bot, renueva el
visitante una vez y reintenta; si vuelve a fallar, se detiene en lugar de
insistir.

## 2. El problema

Desde 2026, YouTube exige a los clientes anónimos un **token PO** o una
**sesión iniciada** para entregar el audio de la mayoría de canciones y videos.
Sin sesión, la API interna (InnerTube) responde:

```json
{
  "playabilityStatus": {
    "status": "LOGIN_REQUIRED",
    "reason": "Sign in to confirm you're not a bot"
  }
}
```

Algunos clientes, incluido `VISIONOS`, devuelven `UNPLAYABLE` con ese mismo
texto en `reason`. Sin URL de medios, el reproductor se queda cargando.

Detalles importantes:

- **No es un fallo del port**: el OpenTune original fue retirado por DMCA
  (GitHub, 2-sep-2026) y todas las apps de terceros sufren el mismo bloqueo.
- El perfil `VISIONOS` **0.1** (el primero que se probó) ya estaba bloqueado.
- Un `visitorData` viejo, reutilizado de otra sesión o inventado hace que
  `/player` responda `LOGIN_REQUIRED` aunque el cliente sea el correcto.
- Reintentar muchas veces el mismo bloqueo solo alarga la penalización de
  YouTube.

## 3. Cómo se resolvió (OpenTune 9)

### 3.1 Perfil exacto `VISIONOS` de yt-dlp

En `app/OTInnertube.m` (`OTVisionOSClient()`, líneas ~96-115) se define el
perfil que YouTube sigue sirviendo sin token PO en 2026:

| Campo | Valor |
| --- | --- |
| `clientName` | `VISIONOS` |
| `clientVersion` | `1.02` |
| `clientId` (cabecera `X-YouTube-Client-Name`) | `101` |
| `osName` / `osVersion` | `visionOS` / `26.5.23O471` |
| `deviceMake` / `deviceModel` | `Apple` / `RealityDevice17,1` |
| `origin` / `referer` | `https://www.youtube.com` |
| `User-Agent` | `Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15` |

Con ese perfil:

- Las URLs de `streamingData` **no necesitan token PO**.
- No hace falta **desofuscar la firma** de la URL ni aplicar la transformación
  **`n`**.
- Los formatos `audio/mp4` (AAC) que devuelve sirven **la pista completa**.

La petición va a `https://www.youtube.com/youtubei/v1/player` (no a
`music.youtube.com`, porque `origin` es YouTube) con:

- Cuerpo JSON `{ context, videoId, playbackContext, ... }`.
- `context.client` con los campos de la tabla, `gl`, `hl`,
  `visitorData` y `user.lockedSafetyMode = false`.
- Cabeceras `Content-Type: application/json`,
  `X-Goog-Api-Format-Version: 1`, `X-YouTube-Client-Name: 101`,
  `X-YouTube-Client-Version: 1.02`, `X-Origin`, `Referer`, `User-Agent`
  y `X-Goog-Visitor-Id`.

### 3.2 `visitorData` fresco al empezar

Función `refreshVisitorDataWithCompletion:` (líneas ~783-821):

1. Se hace **un único GET** a `https://music.youtube.com/` con el
   `User-Agent` de VISIONOS y `Accept-Language: es-ES,es;q=0.9,en;q=0.7`.
   Es una página normal, no pasa por InnerTube.
2. Del HTML se extrae el visitante con las expresiones regulares
   `"VISITOR_DATA":"([^"]+)"` o `"visitorData":"([^"]+)"`
   (`visitorDataFromHTML:`).
3. Se guarda en `self.visitorData` (también en `OTStore`, clave
   `ot.visitorData`) y se marca `visitorDataRefreshed = YES`.
4. En cada petición se envía en `context.client.visitorData` y en la cabecera
   `X-Goog-Visitor-Id`.
5. Cada respuesta de InnerTube trae `responseContext.visitorData`; si viene,
   se actualiza el guardado (`postEndpoint:...` líneas ~400-402).

Así la primera canción ya no falla por llevar un visitante caducado: el
visitante se renueva una sola vez por sesión antes de pedir el primer stream
(`streamURLForVideo:avoidMime:completion:`, líneas ~837-860).

### 3.3 Cadena de clientes y AVPlayer

`streamClientsForSession` (líneas ~707-714):

- **Sin sesión**: `VISIONOS` → `ANDROID_VR` → `IOS` → `ANDROID_MUSIC` → `WEB_REMIX`.
- **Con sesión** (cookie `SAPISID`): `VISIONOS` → `ANDROID_MUSIC` → `ANDROID_VR` → `IOS` → `WEB_REMIX`
  (los que admiten login van primero).

Se elige el mejor formato `audio/mp4` según la calidad guardada. Un detalle
clave en `userAgentForClientName:` (líneas ~716-736): **AVPlayer debe pedir
el medio con el mismo `User-Agent` del cliente que emitió la URL**; si no,
googlevideo corta la reproducción antes de terminar la pista. Por eso
`OTPlayer` recibe el `userAgent` junto con la URL.

### 3.4 Qué se hace cuando llega el aviso anti-bot

En `tryStreamClients:...` (líneas ~918-965):

1. Si `playabilityStatus.status` es `LOGIN_REQUIRED` **o** es otro estado
   (`UNPLAYABLE`) con `reason` que contiene `not a bot`, `no eres un robot`,
   `no soy un robot`, `confirm you` o `confirma que`, se marca el bloqueo.
2. Si **no hay sesión**, se renueva `visitorData` una vez
   (`note[@"visitorRefreshed"]`) y se reintenta la cadena **desde el primer
   cliente** (`VISIONOS`).
3. Si vuelve a fallar, o no se pudo obtener visitante, se llama a
   `finishStreamFailure:` y se muestra el mensaje de control anti-bot. **No se
   sigue reintentando** para no agravar el bloqueo; el botón ▶ permite
   reintentar cuando el usuario quiera.
4. Los fallos de **red** (no el anti-bot) se reintentan una vez tras 0,6 s.

### 3.5 Sesión real opcional (cookie `SAPISID`)

Sigue existiendo como opción en **Ajustes → Cuenta**: se pega la cookie
`SAPISID` de `music.youtube.com` (F12 → Cookies). Con ella se calcula
`SAPISIDHASH`:

```
SAPISIDHASH <timestamp>_<SHA1("<timestamp> <SAPISID> https://music.youtube.com")>
```

y se envía `Authorization`, `cookie` y `X-Goog-AuthUser: 0`
(`authorizationHeader`, líneas ~270-281). No es una contraseña ni se envía a
terceros; caduca al cerrar sesión en el navegador. **Desde 1.0.4 no hace falta
para reproducir contenido público.**

## 3.6 Actualización 1.3.0

El flujo de `player` usa ahora una `NSURLSession` efímera sin cookies
compartidas ni caché (`streamSession` en `OTInnertube.m`). El GET a
`music.youtube.com` para renovar `visitorData` lleva marca de tiempo para
evitar caché y, si esa página no lo incluye, prueba `www.youtube.com`. La
petición `player` incluye `playbackContext` y el detector de bloqueo reconoce
también motivos localizados (`anti-bot`, `robot`, `inicia sesión`,
`bloqueado`…). Así el visitante renovado no se mezcla con cookies viejas de
YouTube Music guardadas por la sesión principal de la app.

## 4. Equivalente en iTube (videos)

iTube usa la misma idea en su núcleo Rust y en `ITNet.m`/`ITPlayerEngine.m`:

- Perfil `VISIONOS` 1.02 con el mismo UA y cabeceras
  (`rust/src/parse.rs`: `VISIONOS_UA`, `visionos_context`,
  `visionos_headers`, `req_player`).
- Antes del primer `player`, un GET a la página de reproducción
  `https://www.youtube.com/watch?v=<id>&bpctr=9999999999&has_verified=1`
  con UA de Chrome (`req_visitor`); se extrae `visitorData` del HTML
  (`parse_visitor`) y se guardan las cookies. `ITNet.m`
  (`ensureVisitorForVideo:completion:`) lo hace una vez y lo reutiliza;
  `invalidateVisitor` lo borra para renovarlo.
- La respuesta de `player` incluye `hlsManifestUrl` y formatos adaptativos;
  iTube reproduce el HLS con AVPlayer.
- `ITPlayerEngine.m` (`fetchPlayerForVideoId:...`) reintenta hasta 5 veces
  invalidando el visitante si falla o si no llega HLS.

Evidencia real de una ejecución en el iPad mini 1:

```
[iTube][net] visitor status=200 bytes=1422147 len=452 cookies=6 err=(null)
[iTube][net] kind=player status=200 bytes=62340 ... "playabilityStatus":{"status":"OK"...}
[iTube][player] hls=1 formats=11
[iTube][player] status=1 error=(null) duration=18.9 loaded=1 likely=0
```

Y en OpenTune 9, la nota de la versión 1.0.4 en `README.md`/commits:
«Probado contra YouTube: devuelve audio válido para toda la pista».

## 5. Qué no hace y límites

- **No roba ni falsifica cuentas**: no hay login falso; se usa el mismo
  protocolo público de la app de YouTube con un visitante anónimo nuevo.
- **No salta DRM, contenido de pago, privado, restringido por edad ni
  suscripciones**: solo reproduce lo que YouTube entrega públicamente a
  clientes anónimos.
- YouTube puede cambiar el perfil o exigir token PO en cualquier momento; si
  pasa, habrá que actualizar el perfil/cliente (como se hizo de 0.1 a 1.02).
- El `visitorData` caduca; por eso se renueva al inicio y, si hay bloqueo, una
  vez más. Abusar de reintentos automáticos empeora el bloqueo.
- Es un mecanismo de interoperabilidad no oficial; puede dejar de funcionar
  sin aviso y no está afiliado a Google/YouTube.

## 6. Mapa rápido de archivos

| Archivo | Qué contiene |
| --- | --- |
| `app/OTInnertube.m` | Perfiles de cliente (`OTVisionOSClient`, `OTVrClient`, `OTIOSClient`, `OTAndroidMusicClient`, `OTWebRemixClient`), `contextForClient:`, cabeceras en `postEndpoint:...`, `visitorDataFromHTML:`, `refreshVisitorDataWithCompletion:`, `streamClientsForSession`, `userAgentForClientName:`, `tryStreamClients:...`, `authorizationHeader` |
| `app/OTPlayer.m` | Reproduce la URL con AVPlayer usando el UA del cliente que la emitió |
| `app/OTSettingsViewController.m` | Campo de cookie `SAPISID` (Ajustes → Cuenta) |
| `README.md` / `LEEME.md` | Resumen de la 1.0.4 y notas técnicas |
| `../Itube/rust/src/parse.rs` | Perfil VISIONOS, `req_visitor`, `visionos_context`, `visionos_headers` |
| `../Itube/app/Classes/ITNet.m` | `ensureVisitorForVideo:`, `invalidateVisitor` |
| `../Itube/app/Classes/ITPlayerEngine.m` | Reintentos de player con invalidación de visitante |
