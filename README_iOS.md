# Serena & Coquimbo 3D — App Nativa iOS (SwiftUI + Metal SceneKit PBR + Apple MapKit 3D)

Esta es una **aplicación nativa real para iPhone/iPad (iOS 17+)** en pantalla completa — **sin HTML ni navegador**.

## Qué incluye
- **Pantalla completa nativa** (`statusBarHidden`, `UIRequiresFullScreen`, soporte horizontal y vertical).
- **Motor Metal / SceneKit PBR** con HDR, Bloom, Ambient Occlusion (SSAO), sombras dinámicas y materiales metálicos reales (`clearCoat` en autos, reflejos en el océano Pacífico, asfalto y piedra caliza).
- **Geometría suave no-Minecraft** (cápsulas, esferas, formas biseladas) + **soporte directo de modelos `.usdz` fotorrealistas** en `SmoothGeometryFactory.loadUSDZIfPresent(...)`.
- **Apple MapKit 3D Real** (`.hybridFlyover` con elevación realista de La Serena y Coquimbo) tanto en el **minimapa estilo GTA V** como en el botón **«🛰️ Satélite 3D Real»**.
- **GPS real (`CoreLocation`)**, autos manejables, tráfico IA, misiones multi-etapa y **Editor 3D táctil** con exportación JSON.

## Cómo compilar e instalar en tu iPhone

### Opción A — Si tienes Mac (gratis en tu propio iPhone)
1. Instala **Xcode 16+** desde la Mac App Store y ejecuta en Terminal:
   ```bash
   brew install xcodegen
   cd SerenaCoquimbo3D-iOS
   xcodegen generate
   open SerenaCoquimbo3D.xcodeproj
   ```
2. En Xcode → **Signing & Capabilities**, selecciona tu **Apple ID personal** (gratis para probar en tu propio iPhone por cable USB).
3. Conecta tu iPhone y presiona **Run (▶)**.

### Opción B — Si NO tienes Mac (compilación en la nube)
- Sube la carpeta `SerenaCoquimbo3D-iOS` a un repositorio de GitHub y compila el `.ipa` en la nube usando **Codemagic** o **GitHub Actions (`macos-15`)** + **TestFlight** (requiere cuenta **Apple Developer Program: $99 USD/año** para distribuir por TestFlight / App Store).

## Cómo darle nivel visual fotorrealista tipo GTA V
En `Sources/Engine/SmoothGeometryFactory.swift` ya viene listo el cargador `.usdz`. Solo arrastra modelos `.usdz` gratuitos/profesionales (de **Fab / Sketchfab / Apple Reality Composer**) a tu proyecto Xcode con estos nombres exactos y el juego los reemplaza automáticamente:
- `PlayerAvatar.usdz` — Personaje humano realista
- `SportsCar.usdz` — Auto deportivo fotorrealista
- `FaroMonumental.usdz` — Modelo fotogramétrico del Faro
- `CruzDelMilenio.usdz` — Modelo fotogramétrico de la Cruz

Para el salto definitivo a **fotogrametría real 100% tipo GTA V** (edificios y calles reales en ultra-realismo), el siguiente paso es llevar tu `serena_coquimbo_world.json` exportado hacia **Unreal Engine 5 (iOS Mobile) + Cesium for Unreal (Google Photorealistic 3D Tiles)**.
