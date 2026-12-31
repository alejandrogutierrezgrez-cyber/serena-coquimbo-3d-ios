import Foundation
import CoreLocation
import SwiftUI

enum TimeOfDayMode: String, CaseIterable, Codable {
    case day = "Día"
    case sunset = "Atardecer"
    case night = "Noche"
}

enum HeadgearStyle: String, CaseIterable, Codable {
    case ninguno = "Sin accesorio"
    case sombrero = "Sombrero Costero"
    case gorra = "Gorra Urbana"
    case corona = "Corona Fundador"
}

enum VehicleMode: String, Codable, Equatable {
    case onFoot
    case car
    case helicopter
    case giantDrone

    var isAircraft: Bool { self == .helicopter || self == .giantDrone }

    var displayName: String {
        switch self {
        case .onFoot: return "A pie"
        case .car: return "Deportivo Costero"
        case .helicopter: return "Helicóptero Elqui Air"
        case .giantDrone: return "Drone Gigante Sky-Quad"
        }
    }
}

struct CharacterPreset: Identifiable, Equatable {
    let id: String
    let nombre: String
    let rol: String
    let emoji: String
    let pielHex: String
    let cabelloHex: String
    let chaquetaHex: String
    let pantalonHex: String
    let hairStyle: String // "short", "long", "wavy", "bun"
    let bodySlim: Float

    static let all: [CharacterPreset] = [
        CharacterPreset(id: "mateo", nombre: "Mateo Silva", rol: "Arquitecto Costero (+15% $CLP)", emoji: "🕶️", pielHex: "#E0AD8C", cabelloHex: "#211915", chaquetaHex: "#1E4B5E", pantalonHex: "#1C2430", hairStyle: "short", bodySlim: 1.0),
        CharacterPreset(id: "valentina", nombre: "Valentina Rojas", rol: "Piloto de Drone (+20% Vuelo)", emoji: "✈️", pielHex: "#E7BC9E", cabelloHex: "#3B2418", chaquetaHex: "#8C283E", pantalonHex: "#1E222B", hairStyle: "long", bodySlim: 0.88),
        CharacterPreset(id: "sebastian", nombre: "Sebastián Cruz", rol: "Surfista Av. del Mar (+20% Energía)", emoji: "🏄", pielHex: "#D89D76", cabelloHex: "#B88E4B", chaquetaHex: "#1F8A8E", pantalonHex: "#2C3E50", hairStyle: "wavy", bodySlim: 0.96),
        CharacterPreset(id: "isidora", nombre: "Isidora Morales", rol: "Cronista del Elqui (+20% Social/XP)", emoji: "✨", pielHex: "#ECC6AA", cabelloHex: "#1D181A", chaquetaHex: "#D8C29D", pantalonHex: "#2D2624", hairStyle: "bun", bodySlim: 0.86),
        CharacterPreset(id: "explorador", nombre: "Explorador UE5", rol: "Traje Metálico de Aventura (+15% Vel.)", emoji: "🤖", pielHex: "#9AA4B0", cabelloHex: "#727C88", chaquetaHex: "#AEB8C4", pantalonHex: "#6D7784", hairStyle: "short", bodySlim: 1.02)
    ]
}

struct SectorBookmark: Identifiable, Equatable {
    let id: String
    let nombre: String
    let x: Float
    let z: Float

    static let all: [SectorBookmark] = [
        SectorBookmark(id: "laspenas", nombre: "🪨 Las Peñas", x: -24.0, z: 48.0),
        SectorBookmark(id: "avmar", nombre: "🌊 Av. del Mar", x: -4.5, z: -38.0),
        SectorBookmark(id: "pampa", nombre: "🏘️ Pampa Baja", x: 30.0, z: 4.0),
        SectorBookmark(id: "vista", nombre: "🌄 Vista Hermosa", x: 64.0, z: 4.0),
        SectorBookmark(id: "centro", nombre: "🏛️ Centro La Serena", x: 46.0, z: -42.0),
        SectorBookmark(id: "coquimbo", nombre: "⚓ Coquimbo", x: 6.0, z: 54.0)
    ]
}

struct SimsNeeds: Codable, Equatable {
    var energia: Double = 92
    var hambre: Double = 86
    var diversion: Double = 82
    var social: Double = 76

    var average: Double { (energia + hambre + diversion + social) / 4.0 }

    var moodLabel: String {
        if average >= 72 { return "◆ Inspirado (+25% XP)" }
        if average >= 42 { return "◆ Normal" }
        return "◆ Cansado"
    }

    var moodMultiplier: Double {
        if average >= 72 { return 1.25 }
        if average >= 42 { return 1.0 }
        return 0.85
    }

    var plumbobState: Int {
        if average >= 72 { return 2 } // green
        if average >= 42 { return 1 } // yellow
        return 0 // red
    }
}

struct HomeUpgrades: Codable, Equatable {
    var camaKing: Bool = false
    var cafeteraEspresso: Bool = false
    var helipuertoPrivado: Bool = false
}

struct AvatarConfig: Codable, Equatable {
    var presetId: String = "mateo"
    var nombre: String = "Mateo Silva"
    var pielHex: String = "#E0AD8C"
    var cabelloHex: String = "#211915"
    var chaquetaHex: String = "#1E4B5E"
    var pantalonHex: String = "#1C2430"
    var autoHex: String = "#C92A2A"
    var hairStyle: String = "short"
    var bodySlim: Float = 1.0
    var sombrero: HeadgearStyle = .ninguno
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
    var kind: String
    var x: Float
    var z: Float
    var customUSDZName: String?
}

struct SavePayload: Codable {
    var avatar: AvatarConfig
    var elquiActivo: Bool
    var xp: Int
    var cashCLP: Int
    var skillPoints: Int
    var needs: SimsNeeds?
    var homeUpgrades: HomeUpgrades?
    var friendships: [String: Int]?
    var completedMissionIds: [String]
    var missions: [GTAMission]
    var customProps: [CustomWorldProp]
}

@MainActor
final class GameWorldStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var avatar = AvatarConfig()
    @Published var elquiActivo = true
    @Published var xp = 0
    @Published var cashCLP = 150_000
    @Published var skillPoints = 1
    @Published var needs = SimsNeeds()
    @Published var homeUpgrades = HomeUpgrades()
    @Published var friendships: [String: Int] = ["Sofía": 20, "Tomás": 15, "Don Alberto": 15, "Morgana": 10]
    @Published var completedMissionIds: Set<String> = []
    @Published var missions: [GTAMission] = GameWorldStore.seedMissions()
    @Published var customProps: [CustomWorldProp] = []

    @Published var activeMissionId: String = "gta-pampa-vista"
    @Published var activeStepIndex: Int = 0
    @Published var timeOfDay: TimeOfDayMode = .day
    @Published var vehicleMode: VehicleMode = .onFoot
    @Published var speedKmh = 0
    @Published var altitudeMeters = 0
    @Published var currentZone = "Avenida del Mar · La Serena"
    @Published var currentSectorIndex = 0
    @Published var nearVehicleKind: VehicleMode? = nil
    @Published var canInteractMission = false
    @Published var showRealMapSatellite = false
    @Published var activePlacementKind: String? = nil
    @Published var bannerText: (title: String, subtitle: String)? = nil
    @Published var userGPSLocation: CLLocationCoordinate2D? = nil

    private let locationManager = CLLocationManager()
    private let saveURL: URL

    override init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.saveURL = docs.appendingPathComponent("serena_coquimbo_world_v2.json")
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

    func applyPreset(_ preset: CharacterPreset) {
        avatar.presetId = preset.id
        avatar.nombre = preset.nombre
        avatar.pielHex = preset.pielHex
        avatar.cabelloHex = preset.cabelloHex
        avatar.chaquetaHex = preset.chaquetaHex
        avatar.pantalonHex = preset.pantalonHex
        avatar.hairStyle = preset.hairStyle
        avatar.bodySlim = preset.bodySlim
        saveToDisk()
    }

    func tickNeedsDecay() {
        let energyDrain = (avatar.presetId == "sebastian" || homeUpgrades.camaKing) ? 0.5 : 0.8
        needs.energia = max(8, needs.energia - energyDrain)
        needs.hambre = max(8, needs.hambre - 0.65)
        needs.diversion = max(10, needs.diversion - (vehicleMode != .onFoot ? -0.4 : 0.45))
        needs.social = max(10, needs.social - 0.35)
    }

    func restAtApartment() {
        needs.energia = 100
        needs.diversion = min(100, needs.diversion + 25)
        saveToDisk()
    }

    func orderEmpanadas() -> Bool {
        guard cashCLP >= 4500 else { return false }
        cashCLP -= 4500
        needs.hambre = 100
        needs.diversion = min(100, needs.diversion + 10)
        saveToDisk()
        return true
    }

    func socialChatWithActiveNPC() {
        needs.social = min(100, needs.social + 28)
        needs.diversion = min(100, needs.diversion + 12)
        if let m = activeMission {
            let key = String(m.npc.split(separator: " ").first ?? "Vecino")
            friendships[key] = min(100, (friendships[key] ?? 10) + 15)
        }
        saveToDisk()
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
            let cashBonus = avatar.presetId == "mateo" ? 1.15 : 1.0
            let xpBonus = avatar.presetId == "isidora" ? 1.20 : 1.0
            let earnedXP = Int(Double(m.xp) * needs.moodMultiplier * xpBonus)
            let earnedCash = Int(Double(m.cashCLP) * needs.moodMultiplier * cashBonus)
            if !completedMissionIds.contains(m.id) {
                let oldLvl = levelInfo.level
                completedMissionIds.insert(m.id)
                xp += earnedXP
                cashCLP += earnedCash
                needs.diversion = min(100, needs.diversion + 20)
                let newLvl = levelInfo.level
                if newLvl > oldLvl { skillPoints += (newLvl - oldLvl) }
                bannerText = ("MISIÓN SUPERADA", "+\(formatCLP(earnedCash)) CLP · +\(earnedXP) XP")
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
            skillPoints: skillPoints, needs: needs, homeUpgrades: homeUpgrades,
            friendships: friendships, completedMissionIds: Array(completedMissionIds),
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
        if let n = p.needs { self.needs = n }
        if let h = p.homeUpgrades { self.homeUpgrades = h }
        if let f = p.friendships { self.friendships = f }
        self.completedMissionIds = Set(p.completedMissionIds)
        if !p.missions.isEmpty { self.missions = p.missions }
        self.customProps = p.customProps
    }

    static func seedMissions() -> [GTAMission] {
        [
            GTAMission(
                id: "gta-pampa-vista", titulo: "Ruta Barrial: Av. del Mar a Pampa Baja", ciudad: "Pampa Baja · La Serena",
                npc: "Sofía · Contacto Costero", icono: "🏘️", xp: 280, cashCLP: 65_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Habla con Sofía en el paseo de Avenida del Mar", x: -8, z: -38, lat: -29.9056, lng: -71.2747, isDialogue: true,
                                story: "Recorre el paseo costero de Avenida del Mar, entra por Av. Cuatro Esquinas hacia Pampa Baja y sube al Mirador de Vista Hermosa."),
                    MissionStep(label: "Llega a Cuatro Esquinas con Pampa Baja", x: 30, z: 4, lat: -29.9331, lng: -71.2591, isDialogue: false, story: nil),
                    MissionStep(label: "Sube hasta el Mirador de Vista Hermosa", x: 64, z: 4, lat: -29.9288, lng: -71.2442, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-vuelo-vista", titulo: "Sobrevuelo: Vista Hermosa a Coquimbo", ciudad: "Vista Hermosa · Coquimbo",
                npc: "Tomás · Piloto Local", icono: "🚁", xp: 360, cashCLP: 95_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Habla con Tomás en Vista Hermosa", x: 64, z: 4, lat: -29.9288, lng: -71.2442, isDialogue: true,
                                story: "Toca 🚁 Heli o 🛸 Drone arriba, eleva la altura con ▲ SUBIR y sobrevuela toda la bahía hasta la Cruz del Tercer Milenio."),
                    MissionStep(label: "Sobrevuela la Cruz del Tercer Milenio", x: -15, z: 60, lat: -29.9478, lng: -71.3474, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-centro", titulo: "Vida Colonial: Centro de La Serena", ciudad: "Centro · La Serena",
                npc: "Don Alberto", icono: "🏛️", xp: 320, cashCLP: 75_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Saluda a Don Alberto en la Plaza de Armas", x: 46, z: -42, lat: -29.9027, lng: -71.2519, isDialogue: true,
                                story: "Recorre la arquitectura colonial de La Serena: Plaza de Armas, Iglesia San Francisco y La Recova."),
                    MissionStep(label: "Visita Iglesia de San Francisco", x: 38, z: -24, lat: -29.9044, lng: -71.2508, isDialogue: false, story: nil),
                    MissionStep(label: "Visita La Recova", x: 54, z: -58, lat: -29.9016, lng: -71.2478, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-corsario", titulo: "Corsarios en el Barrio Inglés", ciudad: "Coquimbo",
                npc: "Capitán Morgana", icono: "⚓", xp: 380, cashCLP: 110_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Reúnete con Morgana en el Barrio Inglés", x: 6, z: 58, lat: -29.9533, lng: -71.3395, isDialogue: true,
                                story: "Inspecciona el puerto histórico y Fuerte Lambert desde el aire o por tierra."),
                    MissionStep(label: "Activa el farol en Fuerte Lambert", x: -22, z: 39, lat: -29.9367, lng: -71.3361, isDialogue: false, story: nil)
                ]
            ),
            GTAMission(
                id: "gta-elqui", titulo: "Vuelo Estelar al Valle del Elqui", ciudad: "Valle del Elqui",
                npc: "Astrónoma del Valle", icono: "✦", xp: 540, cashCLP: 195_000, sponsorCoupon: nil,
                steps: [
                    MissionStep(label: "Vuela hacia el Este hasta el Observatorio del Elqui", x: 112, z: -20, lat: -29.9889, lng: -70.6869, isDialogue: true,
                                story: "Desde tu Drone Gigante o Helicóptero admiras la conexión entre el mar y las estrellas del Elqui.")
                ]
            )
        ]
    }
}
