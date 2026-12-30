import Foundation
import CoreLocation
import SwiftUI

enum TimeOfDayMode: String, CaseIterable, Codable {
    case sunset = "Atardecer"
    case day = "Día"
    case night = "Noche"
}

enum HeadgearStyle: String, CaseIterable, Codable {
    case sombrero = "Sombrero Costero"
    case gorra = "Gorra Urbana"
    case corona = "Corona Fundador"
    case ninguno = "Sin accesorio"
}

struct AvatarConfig: Codable, Equatable {
    var nombre: String = "Viajero del Norte"
    var pielHex: String = "#E4B596"
    var cabelloHex: String = "#221A15"
    var chaquetaHex: String = "#1B4F63"
    var pantalonHex: String = "#1A222E"
    var autoHex: String = "#C92A2A"
    var sombrero: HeadgearStyle = .sombrero
}

struct MissionStep: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var label: String
    var x: Float
    var z: Float
    var lat: Double
    var lng: Double
    var isDialogue: Bool
    var story: String?
}

struct GTAMission: Identifiable, Codable, Equatable {
    var id: String
    var titulo: String
    var ciudad: String
    var npc: String
    var icono: String
    var xp: Int
    var cashCLP: Int
    var sponsorCoupon: String?
    var steps: [MissionStep]
}

struct CustomWorldProp: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var kind: String // "colonial", "tower", "sponsor", "palm", "lamp"
    var x: Float
    var z: Float
    var customUSDZName: String? // Permite cargar modelos .usdz fotorrealistas propios
}

struct SavePayload: Codable {
    var avatar: AvatarConfig
    var elquiActivo: Bool
    var xp: Int
    var cashCLP: Int
    var skillPoints: Int
    var completedMissionIds: [String]
    var missions: [GTAMission]
    var customProps: [CustomWorldProp]
}

@MainActor
final class GameWorldStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var avatar = AvatarConfig()
    @Published var elquiActivo = false
    @Published var xp = 0
    @Published var cashCLP = 120_000
    @Published var skillPoints = 1
    @Published var completedMissionIds: Set<String> = []
    @Published var missions: [GTAMission] = GameWorldStore.seedMissions()
    @Published var customProps: [CustomWorldProp] = []

    @Published var activeMissionId: String = "gta-faro"
    @Published var activeStepIndex: Int = 0
    @Published var timeOfDay: TimeOfDayMode = .sunset
    @Published var isDriving = false
    @Published var speedKmh = 0
    @Published var currentZone = "Avenida del Mar · La Serena"
    @Published var nearVehicleName: String? = nil
    @Published var canInteractMission = false
    @Published var showRealMapSatellite = false
    @Published var activePlacementKind: String? = nil
    @Published var bannerText: (title: String, subtitle: String)? = nil
    @Published var userGPSLocation: CLLocationCoordinate2D? = nil

    private let locationManager = CLLocationManager()
    private let saveURL: URL

    override init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.saveURL = docs.appendingPathComponent("serena_coquimbo_world.json")
        super.init()
        loadFromDisk()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func requestRealGPS() {
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            self.userGPSLocation = loc.coordinate
        }
    }

    var visibleMissions: [GTAMission] {
        missions.filter { elquiActivo || $0.ciudad != "Valle del Elqui" }
    }

    var activeMission: GTAMission? {
        visibleMissions.first { $0.id == activeMissionId } ?? visibleMissions.first
    }

    var activeStep: MissionStep? {
        guard let m = activeMission, !m.steps.isEmpty else { return nil }
        return m.steps[min(activeStepIndex, m.steps.count - 1)]
    }

    var levelInfo: (level: Int, progress: Double) {
        var lvl = 1, need = 220, acc = 0
        while xp >= acc + need && lvl < 30 {
            acc += need
            lvl += 1
            need = Int(Double(need) * 1.25)
        }
        return (lvl, min(1.0, Double(xp - acc) / Double(need)))
    }

    func advanceActiveMission() {
        guard let m = activeMission else { return }
        if activeStepIndex + 1 < m.steps.count {
            activeStepIndex += 1
        } else {
            if !completedMissionIds.contains(m.id) {
                let oldLvl = levelInfo.level
                completedMissionIds.insert(m.id)
                xp += m.xp
                cashCLP += m.cashCLP
                let newLvl = levelInfo.level
                if newLvl > oldLvl { skillPoints += (newLvl - oldLvl) }
                bannerText = ("MISIÓN SUPERADA", "+\(formatCLP(m.cashCLP)) CLP · +\(m.xp) XP")
            } else {
                bannerText = ("MISIÓN COMPLETADA", "Recorrido registrado")
            }
            if let next = visibleMissions.first(where: { !completedMissionIds.contains($0.id) }) {
                activeMissionId = next.id
            }
            activeStepIndex = 0
            saveToDisk()
            Task {
                try? await Task.sleep(nanoseconds: 3_400_000_000)
                self.bannerText = nil
            }
        }
    }

    func formatCLP(_ val: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        return "$" + (f.string(from: NSNumber(value: val)) ?? "\(val)")
    }

    func exportJSONString() -> String {
        let payload = SavePayload(
            avatar: avatar, elquiActivo: elquiActivo, xp: xp, cashCLP: cashCLP,
            skillPoints: skillPoints, completedMissionIds: Array(completedMissionIds),
            missions: missions, customProps: customProps
        )
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(payload), let str = String(data: data, encoding: .utf8) else { return "{}" }
        return str
    }

    func saveToDisk() {
        let str = exportJSONString()
        try? str.write(to: saveURL, atomically: true, encoding: .utf8)
    }

    func loadFromDisk() {
        guard let data = try? Data(contentsOf: saveURL),
              let p = try? JSONDecoder().decode(SavePayload.self, from: data) else { return }
        self.avatar = p.avatar
        self.elquiActivo = p.elquiActivo
        self.xp = p.xp
        self.cashCLP = p.cashCLP
        self.skillPoints = p.skillPoints
        self.completedMissionIds = Set(p.completedMissionIds)
        if !p.missions.isEmpty { self.missions = p.missions }
        self.customProps = p.customProps
    }

    static func seedMissions() -> [GTAMission] {
        [
            GTAMission(
                id: "gta-faro", titulo: "Bienvenida en el Faro", ciudad: "La Serena",
                npc: "Sofía · Contacto Costero", icono: "🗼", xp: 240, cashCLP: 45_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Habla con Sofía frente al Faro Monumental", x: -8, z: -42, lat: -29.9056, lng: -71.2747, isDialogue: true,
                                story: "Sube al Deportivo Costero en Avenida del Mar y lleva el archivo colonial hasta la Plaza de Armas."),
                    MissionStep(label: "Conduce por Av. Francisco de Aguirre hasta la Plaza de Armas", x: 46, z: -42, lat: -29.9027, lng: -71.2519, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-costanera", titulo: "Circuito Avenida del Mar", ciudad: "La Serena",
                npc: "Lucas · Piloto Costero", icono: "🏎️", xp: 320, cashCLP: 75_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Inicia el desafío frente a la playa", x: -4, z: -20, lat: -29.9201, lng: -71.2762, isDialogue: true,
                                story: "Recorre la costanera desde Cuatro Esquinas y Peñuelas hasta la entrada de Coquimbo."),
                    MissionStep(label: "Checkpoint 1/2 — Cuatro Esquinas", x: -4, z: 2, lat: -29.9310, lng: -71.2775, isDialogue: false, story: nil),
                    MissionStep(label: "Meta — Entrada Barrio Inglés", x: 6, z: 46, lat: -29.9533, lng: -71.3395, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-corsario", titulo: "Camanchaca en el Puerto (1680)", ciudad: "Coquimbo",
                npc: "Capitán Morgana", icono: "⚓", xp: 380, cashCLP: 95_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Reúnete con Morgana en el Barrio Inglés", x: 6, z: 58, lat: -29.9533, lng: -71.3395, isDialogue: true,
                                story: "Inspecciona el Galeón Corsario en el muelle de Coquimbo y lleva la señal a Fuerte Lambert."),
                    MissionStep(label: "Inspecciona el Muelle del Galeón", x: -16, z: 46, lat: -29.9510, lng: -71.3420, isDialogue: false, story: nil),
                    MissionStep(label: "Activa el farol en Fuerte Lambert", x: -22, z: 39, lat: -29.9367, lng: -71.3361, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-cruz", titulo: "Cumbre Cruz del Tercer Milenio", ciudad: "Coquimbo",
                npc: "Vigía de El Vigía", icono: "✝️", xp: 400, cashCLP: 110_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Sube hasta el mirador de la Cruz del Tercer Milenio", x: -15, z: 60, lat: -29.9478, lng: -71.3474, isDialogue: true,
                                story: "Desde el cerro dominas toda la bahía. Continúa hacia la Iglesia Metálica de Guayacán."),
                    MissionStep(label: "Llega a la Iglesia de Guayacán (1889)", x: 8, z: 85, lat: -29.9721, lng: -71.3512, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-sponsor", titulo: "Local Aliado: Café del Puerto (Demo)", ciudad: "Coquimbo",
                npc: "Barista Mateo · Sponsor", icono: "☕", xp: 200, cashCLP: 50_000,
                sponsorCoupon: "COQUIMBO-IOS-2X1 (Demo de comercio patrocinado)",
                steps: [
                    MissionStep(label: "Visita el Café del Puerto en el Barrio Inglés", x: 16, z: 50, lat: -29.9540, lng: -71.3380, isDialogue: true,
                                story: "Ejemplo real de monetización: el comercio local aparece en 3D y entrega un cupón real al jugador.")
                ]
            ),
            GTAMission(
                id: "gta-elqui", titulo: "Expansión: Observatorio del Elqui", ciudad: "Valle del Elqui",
                npc: "Astrónoma del Valle", icono: "✦", xp: 550, cashCLP: 180_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Conduce hacia el Este hasta el Observatorio", x: 112, z: -20, lat: -29.9889, lng: -70.6869, isDialogue: true,
                                story: "Expansión activada: ahora puedes integrar Vicuña, Montegrande y Pisco Elqui.")
                ]
            )
        ]
    }
}
