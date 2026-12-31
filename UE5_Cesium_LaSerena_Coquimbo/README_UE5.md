# Serena & Coquimbo Mundo Abierto — Kit Base Unreal Engine 5 + Cesium 3D Tiles

Este kit reproduce **exactamente la misma arquitectura técnica** que usan los proyectos virales de Coquimbo en Unreal Engine 5 (como las tomas de **Las Peñas de Coquimbo**, las **letras COQUIMBO** en la Costanera y los sobrevuelos en drone sobre la bahía):

1. **Terreno y ciudad real 1:1:** **Cesium for Unreal** + **Google Photorealistic 3D Tiles** carga automáticamente las calles, edificios, cerros y costa real de **La Serena y Coquimbo** (Vista Hermosa, Pampa Baja, Centro, Av. del Mar, Peñuelas, Las Peñas, Barrio Inglés y Cruz del Tercer Milenio).
2. **Detalle fotorrealista a nivel de calle:** sobre las baldosas 3D de Google, colocas **Quixel Megascans / Fab** gratuitos (roqueríos de granito, matorrales secos del Norte Chico, palmeras, escaleras de ladrillo amarillo en Las Peñas y las letras COQUIMBO).
3. **Personaje y jugabilidad:** plantilla **Third Person (Mannequin / MetaHuman)** + un **Pawn de Drone Volador** con brújula HUD.

## Cómo abrirlo en tu PC/Mac en 10 minutos
1. Instala **Unreal Engine 5.4 o superior** desde Epic Games Launcher.
2. En el Marketplace / **Fab**, agrega gratis el plugin **Cesium for Unreal** e instálalo en tu versión de UE5.
3. Abre `SerenaCoquimboUE5.uproject` (incluido en esta carpeta).
4. En el editor de UE5:
   - Abre el panel **Cesium** → inicia sesión gratis en **Cesium ion**.
   - Haz clic en **Add → Google Photorealistic 3D Tiles**.
   - Selecciona `CesiumGeoreference` en el Outliner y pega las coordenadas de `Coordinates_LaSerena_Coquimbo.json`:
     * **Las Peñas de Coquimbo:** Lat `-29.9428`, Lng `-71.3515`, Height `45`
     * **Letras COQUIMBO / Costanera:** Lat `-29.9548`, Lng `-71.3125`, Height `12`
     * **Faro Monumental / Av. del Mar:** Lat `-29.9056`, Lng `-71.2747`, Height `14`
     * **Pampa Baja (Cuatro Esquinas):** Lat `-29.9331`, Lng `-71.2591`, Height `38`
     * **Vista Hermosa (G.G. Videla):** Lat `-29.9288`, Lng `-71.2442`, Height `78`
     * **Centro de La Serena (Plaza de Armas):** Lat `-29.9027`, Lng `-71.2519`, Height `34`
5. Agrega un `CesiumSunSky` para luz natural real del cielo de Coquimbo/La Serena y arrastra assets de **Fab / Quixel Megascans** (`Granite Boulders`, `Desert Shrubs`, `Palm Trees`) sobre los senderos de Las Peñas y tus barrios favoritos.
