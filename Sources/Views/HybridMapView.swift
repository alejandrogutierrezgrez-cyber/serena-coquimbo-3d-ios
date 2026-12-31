import SwiftUI
import MapKit

/// Mapa satelital 3D real de Apple MapKit (.hybridFlyover) sobre La Serena y Coquimbo.
/// Se usa tanto como minimapa GPS estilo GTA V como en modo pantalla completa satelital 3D.
struct HybridMapView: UIViewRepresentable {
    let missions: [GTAMission]
    let activeMissionId: String
    let isCompactMinimap: Bool

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        let config = MKHybridMapConfiguration(elevationStyle: .realistic)
        config.pointOfInterestFilter = .includingAll
        map.preferredConfiguration = config
        map.showsUserLocation = true
        map.showsCompass = !isCompactMinimap
        map.isUserInteractionEnabled = !isCompactMinimap

        // Cámara inclinada 3D sobre La Serena y Bahía de Coquimbo
        let center = CLLocationCoordinate2D(latitude: -29.9290, longitude: -71.2980)
        let camera = MKMapCamera(
            lookingAtCenter: center,
            fromDistance: isCompactMinimap ? 3500 : 1400,
            pitch: 62,
            heading: 15
        )
        map.setCamera(camera, animated: false)
        return map
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        uiView.removeAnnotations(uiView.annotations)
        let landmarks: [(String, String, Double, Double)] = [
            ("🏘️ Pampa Baja", "Av. Cuatro Esquinas · La Serena", -29.9331, -71.2591),
            ("🌄 Vista Hermosa", "Av. G. González Videla · La Serena", -29.9288, -71.2442),
            ("🌊 Avenida del Mar", "Faro Monumental · La Serena", -29.9056, -71.2747),
            ("🏛️ Centro de La Serena", "Plaza de Armas & Catedral", -29.9027, -71.2519),
            ("✝️ Cruz del Tercer Milenio", "Coquimbo", -29.9478, -71.3474)
        ]
        for (title, sub, lat, lng) in landmarks {
            let pin = MKPointAnnotation()
            pin.coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lng)
            pin.title = title
            pin.subtitle = sub
            uiView.addAnnotation(pin)
        }
        for m in missions {
            guard let first = m.steps.first else { continue }
            let pin = MKPointAnnotation()
            pin.coordinate = CLLocationCoordinate2D(latitude: first.lat, longitude: first.lng)
            pin.title = "\(m.icono) \(m.titulo)"
            pin.subtitle = m.ciudad
            uiView.addAnnotation(pin)
        }
    }
}
