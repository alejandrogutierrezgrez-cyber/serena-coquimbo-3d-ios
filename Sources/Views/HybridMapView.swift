import SwiftUI
import MapKit

/// Mapa satelital 3D de Apple MapKit (.hybridFlyover) optimizado sin thrashing de anotaciones:
/// - Las 9 chinchetas de barrios 1:1 se agregan una sola vez en `makeUIView`.
/// - El pin de objetivo y la cámara del minimapa se actualizan solo cuando cambian > 4 metros.
struct HybridMapView: UIViewRepresentable {
    let playerX: Float
    let playerZ: Float
    let objectiveX: Float
    let objectiveZ: Float
    let objectiveTitle: String
    let isCompactMinimap: Bool

    final class Coordinator {
        let objectivePin = MKPointAnnotation()
        var lastCamX: Float = -99_999
        var lastCamZ: Float = -99_999
        var lastObjX: Float = -99_999
        var lastObjZ: Float = -99_999
        var lastObjTitle: String = ""
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        let config = MKHybridMapConfiguration(elevationStyle: isCompactMinimap ? .flat : .realistic)
        config.pointOfInterestFilter = isCompactMinimap ? .excludingAll : .includingAll
        map.preferredConfiguration = config
        map.showsUserLocation = !isCompactMinimap
        map.showsCompass = !isCompactMinimap
        map.isUserInteractionEnabled = !isCompactMinimap

        for sector in SectorBookmark.all {
            let pin = MKPointAnnotation()
            pin.coordinate = sector.coordinate
            pin.title = sector.nombre
            pin.subtitle = sector.detalle
            map.addAnnotation(pin)
        }

        let objPin = context.coordinator.objectivePin
        objPin.coordinate = SerenaGPS.worldToCoordinate(x: objectiveX, z: objectiveZ)
        objPin.title = "🎯 \(objectiveTitle)"
        objPin.subtitle = "Objetivo activo 1:1"
        map.addAnnotation(objPin)
        context.coordinator.lastObjX = objectiveX
        context.coordinator.lastObjZ = objectiveZ
        context.coordinator.lastObjTitle = objectiveTitle

        let center = SerenaGPS.worldToCoordinate(x: playerX, z: playerZ)
        let camera = MKMapCamera(
            lookingAtCenter: center,
            fromDistance: isCompactMinimap ? 1650 : 5200,
            pitch: isCompactMinimap ? 45 : 60,
            heading: 0
        )
        map.setCamera(camera, animated: false)
        context.coordinator.lastCamX = playerX
        context.coordinator.lastCamZ = playerZ
        return map
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        let c = context.coordinator
        if isCompactMinimap && hypot(playerX - c.lastCamX, playerZ - c.lastCamZ) > 4.0 {
            c.lastCamX = playerX
            c.lastCamZ = playerZ
            let center = SerenaGPS.worldToCoordinate(x: playerX, z: playerZ)
            let camera = MKMapCamera(lookingAtCenter: center, fromDistance: 1650, pitch: 45, heading: 0)
            uiView.setCamera(camera, animated: false)
        }

        if hypot(objectiveX - c.lastObjX, objectiveZ - c.lastObjZ) > 1.0 || objectiveTitle != c.lastObjTitle {
            c.lastObjX = objectiveX
            c.lastObjZ = objectiveZ
            c.lastObjTitle = objectiveTitle
            c.objectivePin.coordinate = SerenaGPS.worldToCoordinate(x: objectiveX, z: objectiveZ)
            c.objectivePin.title = "🎯 \(objectiveTitle)"
        }
    }
}
