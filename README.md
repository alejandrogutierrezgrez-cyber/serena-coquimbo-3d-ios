# Serena & Coquimbo 3D (iOS Nativo + Vista Pantalla Completa iPhone)

Juego 3D de mundo abierto estilo **GTA V + Pokémon GO** ambientado en **La Serena y Coquimbo** (con expansión activable del **Valle del Elqui**), optimizado para **iPhone 15 Pro Max** (ProMotion 120Hz, Metal SceneKit PBR + Apple MapKit 3D satelital real + GPS).

## Descargar e instalar en tu iPhone 15 Pro Max

### 1. App Nativa iOS (`.ipa` compilado automáticamente en la nube)
1. Abre la pestaña **Actions → Compilar iOS IPA (iPhone 15 Pro Max)** en este repositorio.
2. Entra a la última compilación en verde (✅) y descarga el artefacto **`SerenaCoquimbo3D-iOS-IPA`** (`SerenaCoquimbo3D-iOS-unsigned.ipa`).
3. Como Apple no permite instalar archivos `.ipa` sin firmar directo desde Safari:
   - **Gratis con tu Apple ID (sin pagar $99 USD):** instala **Sideloadly** o **AltStore** en un PC Windows o Mac, conecta tu iPhone 15 Pro Max por cable y arrastra el `.ipa` para firmarlo e instalarlo en pantalla completa.
   - **Sin PC/Mac (TestFlight / App Store):** requiere una cuenta de **Apple Developer Program ($99 USD/año)** para firmar y subir directo a TestFlight.

### 2. Jugar hoy mismo en pantalla completa en tu iPhone (sin PC ni cables)
Abre el enlace de **GitHub Pages** del proyecto en **Safari** en tu iPhone 15 Pro Max → toca **Compartir (⬆️) → Agregar a pantalla de inicio** → ábrelo desde el ícono en tu escritorio para jugarlo en pantalla completa real sin barras de navegador.

## Cómo llevar el realismo a nivel consola (`.usdz`)
Arrastra modelos 3D fotorrealistas `.usdz` (de Fab / Sketchfab / Reality Composer) dentro de `Sources/Resources/` con los nombres:
- `PlayerAvatar.usdz`
- `SportsCar.usdz`
- `FaroMonumental.usdz`
- `CruzDelMilenio.usdz`

`SmoothGeometryFactory.swift` los detecta y reemplaza automáticamente.
