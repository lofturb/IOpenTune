# Guía de IPAs — iPad mini 1 (iOS 9.3.x, armv7)

Guía práctica para descargar, verificar, instalar y actualizar los IPA de
**OpenTune 9** y de **iTube** en el iPad mini 1 (jailbreak + AppSync Unified).

> Un IPA es simplemente un ZIP con la app dentro de `Payload/Nombre.app`.
> Estos IPA están firmados de forma **ad-hoc** con `ldid` y traen los
> entitlements del proyecto; no sirven para instalarlos en un iPad sin jailbreak
> ni sin **AppSync Unified**.

## 1. Qué hay disponible

### OpenTune 9 (este repositorio)

- Nombre visible: **OpenTune 9**
- Bundle: `com.lofturb.opentune9` (convive con el OpenTune original)
- Ejecutable: `OpenTune9`
- Arquitectura: **armv7**, mínimo **iOS 9.0**
- Repositorio: `https://github.com/lofturb/IOpenTune` (privado)

IPA ya publicados en GitHub **Releases**:

| Versión | Release | IPA | Tamaño |
| --- | --- | --- | --- |
| 1.6.0 (última) | `build-20270101-011417` | `com.lofturb.opentune9_1.6.0.ipa` | 998 081 bytes |
| 1.5.0 | `build-20270101-010215` | `com.lofturb.opentune9_1.5.0.ipa` | 988 175 bytes |
| 1.4.0 | `build-20270101-004530` | `com.lofturb.opentune9_1.4.0.ipa` | 969 540 bytes |
| 1.3.0 | `build-20270101-000403` | `com.lofturb.opentune9_1.3.0.ipa` | 949 249 bytes |
| 1.2.0 | `build-20261231-234134` | `com.lofturb.opentune9_1.2.0.ipa` | 930 000 bytes |
| 1.1.0 | `build-20261108-182150` | `com.lofturb.opentune9_1.1.0.ipa` | 838 711 bytes |
| 1.0.4 | `build-20261107-*` | `com.lofturb.opentune9_1.0.4.ipa` | 514 629 bytes |
| 1.0.3 | — | `com.lofturb.opentune9_1.0.3.ipa` | 512 085 bytes |
| 1.0.2 | — | `com.lofturb.opentune9_1.0.2.ipa` | 511 814 bytes |
| 1.0.1 | — | `com.lofturb.opentune9_1.0.1.ipa` | 511 272 bytes |
| 1.0.0 | — | `com.lofturb.opentune9_1.0.0.ipa` | 508 701 bytes |

Copias locales en `dist/` (versiones 1.0.0 a 1.0.4) con su SHA-256:

```
4CD1B58074C36DBBB4072BAC09E7034E1B99C96989DC861D7261860487754DDB  com.lofturb.opentune9_1.0.0.ipa (508 701)
271CC8AB00A118FE2C8075F00ABBEE0F7356CA6C5CFD3FA8D31DA07024259A5F  com.lofturb.opentune9_1.0.1.ipa (511 272)
7654FDCABFC08419F1D46CFB396C87AFFABE2590B187167DBE492C4A765B2DA2  com.lofturb.opentune9_1.0.2.ipa (511 814)
5F937F6B81B87FF50997DD1683C27CB96E31ABAA42B7351274F84F7132B7FCDB  com.lofturb.opentune9_1.0.3.ipa (512 085)
9D01824D056A87446A892E84A97BC94AE44073C7DCF2471468BEC81A2E79BD10  com.lofturb.opentune9_1.0.4.ipa (514 629)
DB3DDDFAB2F0946DAA6E5137B3B99CFD2D563454DC4F28D1C2532B3BD36DE96B  com.lofturb.opentune9_1.4.0.ipa (969 540)
DC6B51759829BF89BC4FAF2AB4D61348A71110EDF665BD6880710D37FA44E7E7  com.lofturb.opentune9_1.5.0.ipa (988 175)
B792DC4A004A650298E2E96EF961A6983DB9F8CA4912823025B9DA573247F35A  com.lofturb.opentune9_1.6.0.ipa (998 081)
```

### iTube (cliente de YouTube, otro repositorio)

- Bundle: `com.lofturb.itube`, ejecutable `iTube`, armv7, iOS 9
- Repositorio: `https://github.com/lofturb/itube-rust` (privado)
- Última versión verificada en el iPad: **`build-20261231-204529`**
  (commit `5e98035`), IPA `com.lofturb.itube_1.0.0.ipa`, 1 834 614 bytes,
  SHA-256 `E2EFBE5B024AE508B9D503CCC22345FD1E56BAEAFC291B51B453A3B066B874F7`.
  (Después solo hubo un commit de documentación que generó otra release con
  el mismo IPA.)

### Resumen de bundles

| App | Bundle ID | Ejecutable | Versión de la app |
| --- | --- | --- | --- |
| OpenTune 9 | `com.lofturb.opentune9` | `OpenTune9` | 1.6.0 |
| iTube | `com.lofturb.itube` | `iTube` | 1.0.0 |

## 2. De dónde salen los IPA (GitHub Actions)

Ambos proyectos se compilan solos en **GitHub Actions**, sin necesidad de Mac:

1. Se instala Theos + toolchain LLVM para **armv7** y SDK **iPhoneOS 9.3**.
2. Se compila el código: Objective-C/UIKit en OpenTune 9 (y además el núcleo
   Rust `staticlib` en iTube).
3. Theos empaqueta `make package FINALPACKAGE=1 PACKAGE_FORMAT=ipa`.
4. El workflow verifica el binario (armv7, mínimo iOS 9), la estructura del
   IPA (`Info.plist`, iconos, LaunchImage) y la firma ad-hoc (`ldid`).
5. Publica el IPA en dos sitios:
   - **Releases** del repositorio, con etiqueta `build-AAAAMMDD-HHMMSS`
     (UTC) y marcada como *Latest*. Es la vía recomendada.
   - **Actions → artefacto** (`OpenTune9-ipa-armv7` en este repo), disponible
     90 días.

En cada `git push` a `main` se compila y se crea una release nueva; también
se puede lanzar a mano con **Run workflow** o `gh workflow run build-ipa.yml`.

Para iTube el workflow hace lo mismo con Rust `nightly-2023-09-01`
(`-Z build-std`), el núcleo estático y el enlazado final con `ld64`.

## 3. Descargar un IPA

- Desde el navegador: GitHub → **Releases** → entrada más reciente →
  asset `.ipa`.
- Con GitHub CLI (repositorios privados, requiere `gh auth login`):

```powershell
# OpenTune 9
gh release download -R lofturb/IOpenTune -p "*.ipa" -D dist

# iTube (una release concreta)
gh release download build-20261231-204529 -R lofturb/itube-rust -p "*.ipa" -D dist
```

- Si ya tienes el archivo en `dist/`, no hace falta descargar nada.

## 4. Verificar antes de instalar

```powershell
# Hash SHA-256 (debe coincidir con la tabla)
Get-FileHash .\dist\com.lofturb.opentune9_1.0.4.ipa -Algorithm SHA256

# Comprobaciones del IPA de OpenTune 9 (armv7, iOS 9, plist, iconos, firma)
python tools\verificar_ipa.py .\dist\com.lofturb.opentune9_1.0.4.ipa
```

En iTube, el workflow ya ejecuta `tools/verificar_ipa.py` equivalente; en el
PC se puede abrir el ZIP y comprobar que existe
`Payload/iTube.app/iTube`, `Info.plist` e iconos.

## 5. Instalar en el iPad

Requisitos en el iPad:

- Jailbreak activo (iPad mini 1 en iOS 9.3.5/9.3.6, jailbreak untethered).
- **AppSync Unified** instalado desde Cydia/Sileo (permite firmas ad-hoc).
- Opcional: **Filza** para instalar tocando el archivo.

### Opción A — Filza + AFC (recomendada para OpenTune 9)

```powershell
python tools\verificar_ipa.py .\dist\com.lofturb.opentune9_1.0.4.ipa
python tools\afc_put.py .\dist\com.lofturb.opentune9_1.0.4.ipa /OpenTune9.ipa
```

Luego en el iPad: **Filza → /var/mobile/Media → OpenTune9.ipa → Instalar**.

### Opción B — ideviceinstaller por USB

```powershell
# Instalar o actualizar conservando los datos de la app
C:\UnlockTool\Binaries\ideviceinstaller.exe -u a53356f6b0e7d371a576e56e8101598cd30ca3de -i .\dist\com.lofturb.itube_1.0.0.ipa

# Reinstalación limpia (borra datos): añadir -U antes de -i
```

El UDID de ejemplo es el del iPad mini 1 usado en las pruebas (`Wil`).
Sustitúyelo por el tuyo (`idevice_id -l` o `ideviceinfo -k UniqueDeviceID`).

### Actualizar conservando datos

- `ideviceinstaller -i` sin `-U` y Filza **actualizan** la app y mantienen
  `Documents/` (estado, descargas, listas, ajustes).
- Si algo queda corrupto, desinstala y vuelve a instalar; se pierde el estado
  local (en iTube: `Documents/itube_state.json` y descargas; en OpenTune 9:
  ajustes, favoritos y `Documents/Descargas`).

## 6. Errores frecuentes

| Síntoma | Causa probable | Solución |
| --- | --- | --- |
| `ApplicationVerificationFailed` / `APIInternalError` al instalar | Falta AppSync Unified o firma inválida | Instalar/actualizar AppSync Unified y reinstalar |
| «No se puede instalar» / la app no abre | IPA arm64 o para iOS más nuevo | Usar el IPA armv7 de iOS 9 de estas releases |
| El IPA pesa 0 bytes o da error al descomprimir | Descarga incompleta | Volver a descargar y comprobar SHA-256 |
| La app abre y cierra sola | Entitlements o API no disponible en iOS 9 | Instalar la última release verificada; revisar syslog |
| YouTube no reproduce / «confirma que no eres un robot» | Bloqueo anti-bot de YouTube o versión antigua | Usar OpenTune 9 ≥ 1.0.4 / iTube actual (ver `COMO_SE_EVITO_EL_BLOQUEO_ANTI_BOT.md`) |
| Una descarga antigua de iTube no tiene audio | Formato de solo video anterior al mux | Borrarla y volver a descargarla |

## 7. Comprobar arquitectura de un IPA (sin instalar)

```powershell
Expand-Archive .\dist\com.lofturb.opentune9_1.0.4.ipa -DestinationPath $env:TEMP\ipa_check -Force
# El binario debe ser Mach-O armv7 (no arm64)
```

En Linux/macOS: `file Payload/OpenTune9.app/OpenTune9` debe decir
`Mach-O executable arm` y `otool -hv` debe mostrar `armv7`.
