import Foundation
import CoreLocation
import SwiftUI

enum TimeOfDayMode: String, CaseIterable, Codable {
    case day = "Día"
    case sunset = "Atardecer"
    case night = "Noche"
}

enum GamePlayMode: String, CaseIterable, Codable {
    case story = "Modo Historia RPG"
    case free = "Modo Libre 1:1"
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
    case seaplane
    case helicopter
    case giantDrone

    var isAircraft: Bool {
        self == .seaplane || self == .helicopter || self == .giantDrone
    }

    var displayName: String {
        switch self {
        case .onFoot: return "A pie"
        case .car: return "Deportivo Costero GT"
        case .seaplane: return "Hidroavión Costero Bahía"
        case .helicopter: return "Helicóptero Elqui Air"
        case .giantDrone: return "Drone Gigante Sky-Quad"
        }
    }
}

/// Conversión GPS 1:1 real (Origen 0,0 = Faro Monumental de La Serena: -29.9056, -71.2747; 1 unidad = 1 metro real)
enum SerenaGPS {
    static let originLat: Double = -29.9056
    static let originLng: Double = -71.2747
    static let metersPerDegLat: Double = 111_320.0
    static let metersPerDegLng: Double = 96_486.0

    static func worldToCoordinate(x: Float, z: Float) -> CLLocationCoordinate2D {
        let lat = originLat - Double(z) / metersPerDegLat
        let lng = originLng + Double(x) / metersPerDegLng
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    static func coordinateToWorld(lat: Double, lng: Double) -> (x: Float, z: Float) {
        let x = Float((lng - originLng) * metersPerDegLng)
        let z = Float((originLat - lat) * metersPerDegLat)
        return (x, z)
    }
}

struct CharacterPreset: Identifiable, Equatable {
    let id: String
    let nombre: String
    let rol: String
    let emoji: String
    let startX: Float
    let startZ: Float
    let startDistrict: String
    let storyTitle: String
    let storyDesc: String
    let pielHex: String
    let cabelloHex: String
    let chaquetaHex: String
    let pantalonHex: String
    let hairStyle: String
    let bodySlim: Float

    static let all: [CharacterPreset] = [
        CharacterPreset(
            id: "mateo", nombre: "Mateo Silva", rol: "Arquitecto Plan Serena (+20% $CLP y 15% dcto.)", emoji: "🏛️",
            startX: 2595, startZ: -392, startDistrict: "Mercado La Recova · Centro",
            storyTitle: "Ruta 1: El Legado Oculto del Plan Serena",
            storyDesc: "Inicias en La Recova. Descubre los planos de 1948 recorriendo el Centro completo, cruzando a Las Compañías y culminando en el Faro.",
            pielHex: "#E0AD8C", cabelloHex: "#211915", chaquetaHex: "#1E4B5E", pantalonHex: "#1C2430", hairStyle: "short", bodySlim: 1.0
        ),
        CharacterPreset(
            id: "valentina", nombre: "Valentina Rojas", rol: "Piloto de Vista Hermosa (+25% Velocidad Aérea)", emoji: "🛩️",
            startX: 2775, startZ: 2580, startDistrict: "Mirador Vista Hermosa",
            storyTitle: "Ruta 2: Alas sobre la Bahía",
            storyDesc: "Inicias en Vista Hermosa. Conecta Feria Figari y Pampa Baja, despega en Hidroavión sobre la bahía y llega a la Cruz de 93m en Coquimbo.",
            pielHex: "#E7BC9E", cabelloHex: "#3B2418", chaquetaHex: "#8C283E", pantalonHex: "#1E222B", hairStyle: "long", bodySlim: 0.88
        ),
        CharacterPreset(
            id: "sebastian", nombre: "Sebastián \"Seba\" Cruz", rol: "Corredor de Las Compañías (+25% Tierra, -30% Fatiga)", emoji: "🏎️",
            startX: 2740, startZ: -2090, startDistrict: "Parque Espejo del Sol · Las Compañías",
            storyTitle: "Ruta 3: Pulso del Norte (Las Compañías)",
            storyDesc: "Inicias en Las Compañías. Une los barrios de Av. Islón, cruza el Puente Libertador por Ruta 5 y conquista los 6 km de Avenida del Mar.",
            pielHex: "#D89D76", cabelloHex: "#B88E4B", chaquetaHex: "#1F8A8E", pantalonHex: "#2C3E50", hairStyle: "wavy", bodySlim: 0.96
        ),
        CharacterPreset(
            id: "isidora", nombre: "Isidora Morales", rol: "Cronista Corsaria Coquimbo (+30% XP y Carisma Lore)", emoji: "⚓",
            startX: -5635, startZ: 4165, startDistrict: "Las Peñas de Coquimbo",
            storyTitle: "Ruta 4: El Códice de Bartolomé Sharp (1680)",
            storyDesc: "Inicias en Las Peñas de Coquimbo. Sigue las claves piratas por Barrio Inglés y cruza los 9 km de la bahía hasta el Museo y La Recova.",
            pielHex: "#ECC6AA", cabelloHex: "#1D181A", chaquetaHex: "#B8945F", pantalonHex: "#262120", hairStyle: "bun", bodySlim: 0.86
        )
    ]
}

struct SectorBookmark: Identifiable, Equatable {
    let id: String
    let nombre: String
    let detalle: String
    let x: Float
    let z: Float

    var coordinate: CLLocationCoordinate2D {
        SerenaGPS.worldToCoordinate(x: x, z: z)
    }

    static let all: [SectorBookmark] = [
        SectorBookmark(id: "recova", nombre: "🏺 La Recova (Centro)", detalle: "Cienfuegos · Patio neocolonial transitable", x: 2595, z: -388),
        SectorBookmark(id: "plaza", nombre: "🏛️ Plaza de Armas & Catedral", detalle: "Casco Histórico Plan Serena", x: 2186, z: -322),
        SectorBookmark(id: "companias", nombre: "🏘️ Las Compañías (Espejo del Sol)", detalle: "Poblaciones al norte del Río Elqui y Av. Islón", x: 2740, z: -2080),
        SectorBookmark(id: "faro", nombre: "🗼 Faro & Avenida del Mar", detalle: "Inicio de los 4.8 km costeros", x: 18, z: 24),
        SectorBookmark(id: "pampa", nombre: "🏡 Pampa Baja (4 Esquinas)", detalle: "Pasajes, villas y Av. Balmaceda", x: 1820, z: 2845),
        SectorBookmark(id: "vista", nombre: "🌄 Vista Hermosa & Feria Figari", detalle: "Terraza alta y vista a toda la bahía", x: 2780, z: 2580),
        SectorBookmark(id: "penuelas", nombre: "🎣 Peñuelas & Letras COQUIMBO", detalle: "Costanera seca y caleta pesquera", x: -2365, z: 5455),
        SectorBookmark(id: "barrio", nombre: "⚓ Barrio Inglés & Cruz 93m", detalle: "Puerto victoriano y Cerro El Vigía", x: -4680, z: 5420),
        SectorBookmark(id: "laspenas", nombre: "🪨 Las Peñas de Coquimbo", detalle: "Escaleras amarillas y roqueríos del Pacífico", x: -5640, z: 4160)
    ]
}

struct RPGSkills: Codable, Equatable {
    var atletismo: Int = 1
    var conduccion: Int = 1
    var pilotaje: Int = 1
    var carisma: Int = 1
}

struct ShopItem: Identifiable, Equatable {
    let id: String
    let nombre: String
    let icono: String
    let precioCLP: Int
    let hambre: Double
    let energia: Double
    let diversion: Double
    let social: Double
    let xp: Int
    let rep: Int
    let desc: String

    static let catalog: [String: ShopItem] = [
        "papayas": ShopItem(id: "papayas", nombre: "Papayas Confitadas Serenenses", icono: "🍯", precioCLP: 4500, hambre: 45, energia: 25, diversion: 10, social: 0, xp: 35, rep: 0, desc: "+45% Hambre, +25% Energía, +35 XP"),
        "churrasca": ShopItem(id: "churrasca", nombre: "Churrascas Calientes con Palta", icono: "🫓", precioCLP: 3200, hambre: 55, energia: 10, diversion: 0, social: 15, xp: 25, rep: 0, desc: "+55% Hambre, +15% Social"),
        "empanada": ShopItem(id: "empanada", nombre: "Empanada Camarón Queso Costera", icono: "🥟", precioCLP: 4800, hambre: 65, energia: 0, diversion: 20, social: 10, xp: 30, rep: 0, desc: "+65% Hambre, +20% Diversión"),
        "cafe": ShopItem(id: "cafe", nombre: "Café Espresso Barrio Inglés", icono: "☕", precioCLP: 3500, hambre: 10, energia: 60, diversion: 0, social: 20, xp: 25, rep: 0, desc: "+60% Energía, +20% Social"),
        "lapislazuli": ShopItem(id: "lapislazuli", nombre: "Amuleto de Lapislázuli Regional", icono: "💎", precioCLP: 28000, hambre: 0, energia: 15, diversion: 50, social: 40, xp: 180, rep: 10, desc: "Reliquia RPG: +180 XP y +10 Reputación")
    ]
}

struct StoryChapter: Identifiable, Codable, Equatable {
    let id: String
    let cap: String
    let titulo: String
    let npcId: String
    let xp: Int
    let cashCLP: Int
    let objetivo: String
    let outro: String
}

struct SideQuestSpec: Codable, Equatable {
    let id: String
    let titulo: String
    let targetNpcId: String
    let xp: Int
    let cashCLP: Int
    let desc: String
}

struct WorldNPC: Identifiable, Equatable {
    let id: String
    let nombre: String
    let barrio: String
    let x: Float
    let z: Float
    let isShop: Bool
    let saludo: String
    let shopItems: [String]
    let sideQuest: SideQuestSpec?

    var coordinate: CLLocationCoordinate2D {
        SerenaGPS.worldToCoordinate(x: x, z: z)
    }

    static let all: [WorldNPC] = [
        WorldNPC(id: "npc_raul", nombre: "Don Raúl · Historiador", barrio: "La Recova", x: 2595, z: -436, isShop: false,
                 saludo: "Estás en el patio central de La Recova (Cienfuegos con Cantournet). Cada arco guarda la memoria del Plan Serena.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_recova", titulo: "Inspección Patrimonial del Centro", targetNpcId: "npc_alberto", xp: 240, cashCLP: 55_000, desc: "Lleva el catastro arquitectónico a Don Alberto en Plaza de Armas (415 m).")),
        WorldNPC(id: "npc_carmen", nombre: "Doña Carmen · Artesana La Recova", barrio: "La Recova", x: 2582, z: -452, isShop: true,
                 saludo: "¡Pase casero! Tengo papayas confitadas del valle y artesanía auténtica en lapislázuli.",
                 shopItems: ["papayas", "lapislazuli", "cafe"], sideQuest: nil),
        WorldNPC(id: "npc_alberto", nombre: "Don Alberto · Cronista", barrio: "Plaza de Armas", x: 2186, z: -322, isShop: false,
                 saludo: "Frente a nosotros se alza la Catedral de piedra caliza de 1844 y la Intendencia Regional.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_plaza", titulo: "Ruta de los Jardines Serenenses", targetNpcId: "npc_sofia", xp: 280, cashCLP: 68_000, desc: "Recorre los 2.2 km de Av. Francisco de Aguirre hasta el Faro Monumental.")),
        WorldNPC(id: "npc_elena", nombre: "Curadora Elena · Museo", barrio: "Centro La Serena", x: 2452, z: -262, isShop: false,
                 saludo: "En Cordovez con Cienfuegos custodiamos vestigios diaguitas y mapas marítimos coloniales.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_museo", titulo: "Conexión Cultural Barrio Inglés", targetNpcId: "npc_morgana", xp: 420, cashCLP: 115_000, desc: "Viaja 9.1 km hasta el Barrio Inglés de Coquimbo para comparar bitácoras.")),
        WorldNPC(id: "npc_matias", nombre: "Matías \"El Rayo\" · Líder Urbano", barrio: "Las Compañías", x: 2750, z: -2095, isShop: false,
                 saludo: "¡Bienvenido al Parque Espejo del Sol en Las Compañías! Acá al norte del Río Elqui late el corazón de La Serena.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_companias", titulo: "Enlace Las Compañías → La Recova", targetNpcId: "npc_raul", xp: 310, cashCLP: 75_000, desc: "Cruza el Puente Libertador (1.7 km al Sur) hasta La Recova.")),
        WorldNPC(id: "npc_rosa", nombre: "Tía Rosa · Panadería Islón", barrio: "Las Compañías", x: 2305, z: -1345, isShop: true,
                 saludo: "¡Churrascas recién salidas del brasero aquí en Av. Islón con Viña del Mar!",
                 shopItems: ["churrasca", "papayas", "cafe"], sideQuest: nil),
        WorldNPC(id: "npc_sofia", nombre: "Sofía · Torre Costera Faro", barrio: "Avenida del Mar", x: 18, z: 18, isShop: false,
                 saludo: "Desde el Faro Monumental nacen los casi 5 kilómetros reales de Avenida del Mar. Tienes el Hidroavión listo en la costa.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_faro", titulo: "Patrulla Costera a Peñuelas", targetNpcId: "npc_mario", xp: 350, cashCLP: 88_000, desc: "Recorre los 5.9 km de Avenida del Mar hasta las Letras COQUIMBO.")),
        WorldNPC(id: "npc_camila", nombre: "Camila · Almacén Pampa Baja", barrio: "Pampa Baja", x: 1815, z: 2805, isShop: true,
                 saludo: "¡Hola vecino! Estamos en pleno cruce de Pampa Baja cerca de Av. Cuatro Esquinas. ¿Qué va a llevar?",
                 shopItems: ["empanada", "churrasca", "cafe"], sideQuest: nil),
        WorldNPC(id: "npc_javier", nombre: "Dr. Javier · Salud Pampa Baja", barrio: "Pampa Baja", x: 1685, z: 2840, isShop: false,
                 saludo: "Atendemos a todas las familias de Pampa Baja y Cuatro Esquinas con enlace rápido hacia Vista Hermosa.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_pampa", titulo: "Subida Urgente a Vista Hermosa", targetNpcId: "npc_tomas", xp: 260, cashCLP: 62_000, desc: "Sube 1.0 km hacia el Este hasta el Mirador de Vista Hermosa.")),
        WorldNPC(id: "npc_franco", nombre: "Franco · Taller Balmaceda", barrio: "Pampa Baja", x: 2135, z: 2845, isShop: true,
                 saludo: "En Av. Balmaceda dejamos cualquier motor listo para correr por la Ruta 5 Norte.",
                 shopItems: ["cafe", "empanada"], sideQuest: nil),
        WorldNPC(id: "npc_tomas", nombre: "Piloto Tomás · Mirador", barrio: "Vista Hermosa", x: 2772, z: 2582, isShop: false,
                 saludo: "Mira esa panorámica desde Vista Hermosa: abajo Pampa Baja, al fondo toda Avenida del Mar y a 8 km la Cruz de Coquimbo.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_vista", titulo: "Vuelo Directo al Faro", targetNpcId: "npc_sofia", xp: 340, cashCLP: 82_000, desc: "Baja o vuela 3.8 km desde Vista Hermosa hasta el Faro Monumental.")),
        WorldNPC(id: "npc_lucho", nombre: "Don Lucho · Feria Libre Figari", barrio: "Vista Hermosa", x: 2675, z: 2450, isShop: true,
                 saludo: "¡Fruta fresca del Elqui, papayas y empanadas aquí en la Feria Figari de Vista Hermosa!",
                 shopItems: ["papayas", "churrasca", "empanada"], sideQuest: nil),
        WorldNPC(id: "npc_mario", nombre: "Don Mario · Caleta & Costanera", barrio: "Costanera Coquimbo", x: -2375, z: 5462, isShop: true,
                 saludo: "Aquí junto a las Letras COQUIMBO y Peñuelas sacamos las mejores empanadas de mariscos de la bahía.",
                 shopItems: ["empanada", "cafe", "lapislazuli"], sideQuest: nil),
        WorldNPC(id: "npc_morgana", nombre: "Capitán Morgana · Barrio Inglés", barrio: "Barrio Inglés", x: -4685, z: 5425, isShop: false,
                 saludo: "Entre las casonas victorianas del Barrio Inglés y el puerto aún resuenan las historias de los corsarios de 1680.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_barrio", titulo: "Sendero a Las Peñas de Coquimbo", targetNpcId: "npc_benjamin", xp: 300, cashCLP: 72_000, desc: "Recorre 1.6 km hasta los roqueríos y escaleras de Las Peñas.")),
        WorldNPC(id: "npc_andres", nombre: "Vigía Andrés · Cruz 93m", barrio: "Cruz del Tercer Milenio", x: -5155, z: 4745, isShop: false,
                 saludo: "Estás en la cima del Cerro El Vigía, a los pies de los 93 metros reales de la Cruz del Tercer Milenio.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_cruz", titulo: "Descenso al Puerto Victoriano", targetNpcId: "npc_morgana", xp: 260, cashCLP: 64_000, desc: "Baja 840 m desde el Cerro El Vigía hasta el Barrio Inglés.")),
        WorldNPC(id: "npc_benjamin", nombre: "Guía Benjamín · Las Peñas", barrio: "Las Peñas", x: -5642, z: 4172, isShop: false,
                 saludo: "Las escaleras amarillas y estos enormes bloques de granito frente al Pacífico hacen de Las Peñas un rincón único.",
                 shopItems: [],
                 sideQuest: SideQuestSpec(id: "sq_penas", titulo: "Ascenso a la Cruz del Milenio", targetNpcId: "npc_andres", xp: 290, cashCLP: 70_000, desc: "Sube 750 m por los senderos costeros hasta la Cruz del Tercer Milenio."))
    ]

    static let storiesByCharacter: [String: [StoryChapter]] = [
        "mateo": [
            StoryChapter(id: "m_c1", cap: "Capítulo 1/4", titulo: "Los Planos de La Recova", npcId: "npc_raul", xp: 320, cashCLP: 75_000,
                         objetivo: "Entra por los arcos al patio interior de La Recova y habla con Don Raúl",
                         outro: "Descubriste el sello original de 1948 oculto tras las arquerías de Cienfuegos."),
            StoryChapter(id: "m_c2", cap: "Capítulo 2/4", titulo: "Archivos de Plaza de Armas", npcId: "npc_alberto", xp: 380, cashCLP: 95_000,
                         objetivo: "Recorre las cuadras coloniales hasta Plaza de Armas (400 m) y habla con Don Alberto",
                         outro: "Don Alberto descifró las coordenadas que apuntan al norte del Río Elqui."),
            StoryChapter(id: "m_c3", cap: "Capítulo 3/4", titulo: "Puente Libertador a Las Compañías", npcId: "npc_rosa", xp: 460, cashCLP: 130_000,
                         objetivo: "Cruza el Puente Libertador hacia Las Compañías (1.1 km) y habla con Tía Rosa en Av. Islón",
                         outro: "Los vecinos de Las Compañías te entregaron la llave de bronce del torreón costero."),
            StoryChapter(id: "m_c4", cap: "Capítulo 4/4 · Final", titulo: "El Secreto del Faro Monumental", npcId: "npc_sofia", xp: 700, cashCLP: 240_000,
                         objetivo: "Baja 2.6 km hasta el Faro Monumental en Avenida del Mar y entrega los planos a Sofía",
                         outro: "¡HISTORIA DE MATEO COMPLETADA! Prestigio máximo de Arquitecto en La Serena y Coquimbo.")
        ],
        "valentina": [
            StoryChapter(id: "v_c1", cap: "Capítulo 1/4", titulo: "Viento en Mirador Vista Hermosa", npcId: "npc_tomas", xp: 320, cashCLP: 75_000,
                         objetivo: "Habla con el Piloto Tomás en el Mirador de Vista Hermosa",
                         outro: "Calibraste la telemetría de vuelo mirando toda la terraza serenense."),
            StoryChapter(id: "v_c2", cap: "Capítulo 2/4", titulo: "Suministros para Pampa Baja", npcId: "npc_javier", xp: 390, cashCLP: 95_000,
                         objetivo: "Baja 1.1 km por Av. Cuatro Esquinas hasta Pampa Baja y habla con el Dr. Javier",
                         outro: "El centro de salud de Pampa Baja quedó enlazado a la red aérea."),
            StoryChapter(id: "v_c3", cap: "Capítulo 3/4", titulo: "Hidroavión en Costanera Coquimbo", npcId: "npc_mario", xp: 480, cashCLP: 140_000,
                         objetivo: "Vuela o conduce 4.9 km al Sur hasta las Letras COQUIMBO / Peñuelas con Don Mario",
                         outro: "Localizaste la baliza marítima frente a la bahía."),
            StoryChapter(id: "v_c4", cap: "Capítulo 4/4 · Final", titulo: "Aterrizaje en la Cruz de 93m", npcId: "npc_andres", xp: 720, cashCLP: 250_000,
                         objetivo: "Vuela en Hidroavión, Helicóptero o Drone (🛩️/🚁/🛸) 2.8 km hasta Vigía Andrés en la Cruz de Coquimbo",
                         outro: "¡HISTORIA DE VALENTINA COMPLETADA! Dominaste los cielos desde Vista Hermosa hasta Coquimbo.")
        ],
        "sebastian": [
            StoryChapter(id: "s_c1", cap: "Capítulo 1/4", titulo: "Orgullo de Las Compañías", npcId: "npc_matias", xp: 320, cashCLP: 75_000,
                         objetivo: "Habla con Matías \"El Rayo\" junto a las canchas de Espejo del Sol (Las Compañías)",
                         outro: "Representas oficialmente a Las Compañías en el circuito regional."),
            StoryChapter(id: "s_c2", cap: "Capítulo 2/4", titulo: "Turbo en Pampa Baja", npcId: "npc_franco", xp: 420, cashCLP: 110_000,
                         objetivo: "Cruza el Río Elqui y toma la Ruta 5 Norte (4.9 km al Sur) hasta el Taller de Franco en Pampa Baja",
                         outro: "Franco instaló inyección turbo de competición para la costanera."),
            StoryChapter(id: "s_c3", cap: "Capítulo 3/4", titulo: "Sprint del Faro Monumental", npcId: "npc_sofia", xp: 480, cashCLP: 135_000,
                         objetivo: "Baja por Cuatro Esquinas y corre por Avenida del Mar hasta el Faro Monumental (3.4 km) con Sofía",
                         outro: "Marcaste récord en el tramo norte de Avenida del Mar."),
            StoryChapter(id: "s_c4", cap: "Capítulo 4/4 · Final", titulo: "Gran Final en Letras COQUIMBO", npcId: "npc_mario", xp: 750, cashCLP: 260_000,
                         objetivo: "Recorre los 5.9 km completos de Avenida del Mar hasta las Letras COQUIMBO",
                         outro: "¡HISTORIA DE SEBASTIÁN COMPLETADA! Leyenda urbana desde Las Compañías hasta el Puerto.")
        ],
        "isidora": [
            StoryChapter(id: "i_c1", cap: "Capítulo 1/4", titulo: "Las Escaleras de Las Peñas", npcId: "npc_benjamin", xp: 320, cashCLP: 75_000,
                         objetivo: "Habla con el Guía Benjamín junto al Monumento de Las Peñas de Coquimbo",
                         outro: "Hallaste una moneda inglesa de 1680 grabada entre las rocas."),
            StoryChapter(id: "i_c2", cap: "Capítulo 2/4", titulo: "Crónicas del Barrio Inglés", npcId: "npc_morgana", xp: 400, cashCLP: 105_000,
                         objetivo: "Ve 1.6 km al Sureste hasta el Barrio Inglés de Coquimbo y habla con Capitán Morgana",
                         outro: "Morgana reveló que el astrolabio corsario fue trasladado a La Serena colonial."),
            StoryChapter(id: "i_c3", cap: "Capítulo 3/4", titulo: "El Códice del Museo Arqueológico", npcId: "npc_elena", xp: 500, cashCLP: 150_000,
                         objetivo: "Cruza los 9.1 km de la bahía hasta el Centro de La Serena y habla con la Curadora Elena",
                         outro: "El astrolabio coincide con las bóvedas artesanales de La Recova."),
            StoryChapter(id: "i_c4", cap: "Capítulo 4/4 · Final", titulo: "El Tesoro de La Recova", npcId: "npc_carmen", xp: 740, cashCLP: 255_000,
                         objetivo: "Camina 230 m hasta el patio central de La Recova y revela el hallazgo con Doña Carmen",
                         outro: "¡HISTORIA DE ISIDORA COMPLETADA! Uniste la historia corsaria de Coquimbo con La Serena colonial.")
        ]
    ]
}

struct SimsNeeds: Codable, Equatable {
    var energia: Double = 94
    var hambre: Double = 88
    var diversion: Double = 85
    var social: Double = 78

    var average: Double { (energia + hambre + diversion + social) / 4.0 }

    var moodLabel: String {
        if average >= 72 { return "◆ Inspirado (+25% XP/$)" }
        if average >= 42 { return "◆ Normal" }
        return "◆ Cansado"
    }

    var moodMultiplier: Double {
        if average >= 72 { return 1.25 }
        if average >= 42 { return 1.0 }
        return 0.85
    }

    var plumbobState: Int {
        if average >= 72 { return 2 }
        if average >= 42 { return 1 }
        return 0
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

struct CustomWorldProp: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var kind: String
    var x: Float
    var z: Float
    var customUSDZName: String?
}

struct SavePayload: Codable {
    var gameMode: GamePlayMode?
    var timeOfDay: TimeOfDayMode?
    var lastX: Float?
    var lastZ: Float?
    var avatar: AvatarConfig
    var elquiActivo: Bool
    var xp: Int
    var cashCLP: Int
    var skillPoints: Int
    var reputation: Int?
    var skills: RPGSkills?
    var inventory: [String: Int]?
    var storyStepByChar: [String: Int]?
    var completedStories: [String]?
    var activeSideQuest: SideQuestSpec?
    var completedSideQuests: [String]?
    var needs: SimsNeeds?
    var homeUpgrades: HomeUpgrades?
    var friendships: [String: Int]?
    var customProps: [CustomWorldProp]
}

@MainActor
final class GameWorldStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    private static let clpFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        return f
    }()

    @Published var gameMode: GamePlayMode = .story
    @Published var avatar = AvatarConfig()
    @Published var elquiActivo = true
    @Published var xp = 0
    @Published var cashCLP = 150_000
    @Published var skillPoints = 1
    @Published var reputation = 10
    @Published var skills = RPGSkills()
    @Published var inventory: [String: Int] = ["papayas": 1, "churrasca": 1]
    @Published var storyStepByChar: [String: Int] = ["mateo": 0, "valentina": 0, "sebastian": 0, "isidora": 0]
    @Published var completedStories: Set<String> = []
    @Published var activeSideQuest: SideQuestSpec? = nil
    @Published var completedSideQuests: Set<String> = []

    @Published var needs = SimsNeeds()
    @Published var homeUpgrades = HomeUpgrades()
    @Published var friendships: [String: Int] = ["Don Raúl": 20, "Sofía": 20, "Piloto Tomás": 15, "Capitán Morgana": 15]
    @Published var customProps: [CustomWorldProp] = []

    @Published var playerX: Float = 2595
    @Published var playerZ: Float = -392
    @Published var hasSavedCoordinates = false

    @Published var timeOfDay: TimeOfDayMode = .day
    @Published var vehicleMode: VehicleMode = .onFoot
    @Published var speedKmh = 0
    @Published var altitudeMeters = 0
    @Published var currentZone = "Mercado La Recova · Centro"
    @Published var currentSectorIndex = 0
    @Published var nearVehicleKind: VehicleMode? = nil
    @Published var nearbyNPC: WorldNPC? = nil
    @Published var distanceToObjectiveMeters: Int = 0
    @Published var showRealMapSatellite = false
    @Published var activePlacementKind: String? = nil
    @Published var bannerText: (title: String, subtitle: String)? = nil
    @Published var userGPSLocation: CLLocationCoordinate2D? = nil

    private let locationManager = CLLocationManager()
    private let saveURL: URL

    override init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.saveURL = docs.appendingPathComponent("serena_coquimbo_world_1to1_v3.json")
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
        guard let coord = locations.last?.coordinate else { return }
        Task { @MainActor in
            self.userGPSLocation = coord
        }
    }

    var currentPreset: CharacterPreset {
        CharacterPreset.all.first { $0.id == avatar.presetId } ?? CharacterPreset.all[0]
    }

    var currentCharacterChapters: [StoryChapter] {
        WorldNPC.storiesByCharacter[avatar.presetId] ?? WorldNPC.storiesByCharacter["mateo"] ?? []
    }

    var activeStoryChapter: StoryChapter? {
        guard gameMode == .story else { return nil }
        let chapters = currentCharacterChapters
        let idx = storyStepByChar[avatar.presetId] ?? 0
        guard idx < chapters.count else { return nil }
        return chapters[idx]
    }

    /// Objetivo GPS activo (Modo Historia RPG -> Misión Secundaria -> Post-Historia / Modo Libre)
    var activeObjectiveTarget: (title: String, label: String, x: Float, z: Float, npc: WorldNPC?, showBeacon: Bool) {
        if let ch = activeStoryChapter,
           let npc = WorldNPC.all.first(where: { $0.id == ch.npcId }) {
            return ("\(ch.cap): \(ch.titulo)", ch.objetivo, npc.x, npc.z, npc, true)
        }
        if let sq = activeSideQuest,
           let npc = WorldNPC.all.first(where: { $0.id == sq.targetNpcId }) {
            return (sq.titulo, sq.desc, npc.x, npc.z, npc, true)
        }
        if gameMode == .story && (storyStepByChar[avatar.presetId] ?? 0) >= currentCharacterChapters.count {
            return ("🏆 Ruta Completada", "Cambia de protagonista (☰) o pasa a Modo Libre", playerX, playerZ, nil, false)
        }
        let fallback = nearbyNPC ?? WorldNPC.all.min(by: {
            hypot($0.x - playerX, $0.z - playerZ) < hypot($1.x - playerX, $1.z - playerZ)
        }) ?? WorldNPC.all[0]
        return ("Modo Libre 1:1", "Explora o habla con \(fallback.nombre)", fallback.x, fallback.z, fallback, true)
    }

    var levelInfo: (level: Int, progress: Double) {
        var lvl = 1, need = 260, acc = 0
        while xp >= acc + need && lvl < 40 {
            acc += need
            lvl += 1
            need = Int(Double(need) * 1.24)
        }
        return (lvl, min(1.0, Double(max(0, xp - acc)) / Double(max(1, need))))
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
        playerX = preset.startX
        playerZ = preset.startZ
        saveToDisk()
    }

    func toggleGameMode() {
        gameMode = (gameMode == .story) ? .free : .story
        showBanner(
            title: gameMode == .story ? "📖 MODO HISTORIA RPG" : "🗺️ MODO LIBRE 1:1",
            subtitle: gameMode == .story ? currentPreset.storyTitle : "Exploración abierta por La Serena y Coquimbo"
        )
        saveToDisk()
    }

    func addXPAndCash(rawXP: Int, rawCash: Int) -> (earnedXP: Int, earnedCash: Int) {
        let oldLvl = levelInfo.level
        let charMult = 1.0 + Double(max(0, skills.carisma - 1)) * 0.08
        let xpBonus = (avatar.presetId == "isidora" ? 1.30 : 1.0) * needs.moodMultiplier * charMult
        let cashBonus = (avatar.presetId == "mateo" ? 1.20 : 1.0) * needs.moodMultiplier * charMult
        let gXP = Int((Double(rawXP) * xpBonus).rounded())
        let gCash = Int((Double(rawCash) * cashBonus).rounded())
        xp += gXP
        cashCLP += gCash
        let newLvl = levelInfo.level
        if newLvl > oldLvl {
            skillPoints += (newLvl - oldLvl)
        }
        return (gXP, gCash)
    }

    func completeActiveStoryChapter(withCharismaBonus: Bool) {
        guard let ch = activeStoryChapter else { return }
        let mult = withCharismaBonus ? 1.25 : 1.0
        let res = addXPAndCash(rawXP: Int(Double(ch.xp) * mult), rawCash: Int(Double(ch.cashCLP) * mult))
        reputation += withCharismaBonus ? 14 : 8
        let nextIdx = (storyStepByChar[avatar.presetId] ?? 0) + 1
        storyStepByChar[avatar.presetId] = nextIdx
        if nextIdx >= currentCharacterChapters.count {
            completedStories.insert(avatar.presetId)
        }
        needs.social = min(100, needs.social + 25)
        needs.diversion = min(100, needs.diversion + 20)
        saveToDisk()
        showBanner(
            title: withCharismaBonus ? "✨ BONUS CARISMA RPG" : "\(ch.cap) SUPERADO",
            subtitle: "+\(formatCLP(res.earnedCash)) CLP · +\(res.earnedXP) XP"
        )
    }

    func completeActiveSideQuest() {
        guard let sq = activeSideQuest else { return }
        let res = addXPAndCash(rawXP: sq.xp, rawCash: sq.cashCLP)
        completedSideQuests.insert(sq.id)
        activeSideQuest = nil
        reputation += 5
        saveToDisk()
        showBanner(title: "ENCARGO RPG COMPLETADO", subtitle: "+\(formatCLP(res.earnedCash)) CLP · +\(res.earnedXP) XP")
    }

    func acceptSideQuest(_ sq: SideQuestSpec) {
        activeSideQuest = sq
        saveToDisk()
        showBanner(title: "📜 ENCARGO ACTIVO", subtitle: sq.titulo)
    }

    /// Compra el ítem y lo guarda en Mochila (sin duplicar efectos; se activa al usar desde Mochila)
    func buyShopItem(_ itemId: String) -> Bool {
        guard let item = ShopItem.catalog[itemId] else { return false }
        let discount = avatar.presetId == "mateo" ? 0.85 : 1.0
        let price = Int((Double(item.precioCLP) * discount).rounded())
        guard cashCLP >= price else {
            showBanner(title: "SALDO INSUFICIENTE", subtitle: "Necesitas \(formatCLP(price)) CLP")
            return false
        }
        cashCLP -= price
        inventory[itemId, default: 0] += 1
        saveToDisk()
        showBanner(title: "\(item.icono) GUARDADO EN MOCHILA", subtitle: "\(item.nombre) (x\(inventory[itemId] ?? 1))")
        return true
    }

    func consumeInventoryItem(_ itemId: String) {
        guard let count = inventory[itemId], count > 0, let item = ShopItem.catalog[itemId] else { return }
        inventory[itemId] = count - 1
        needs.hambre = min(100, needs.hambre + item.hambre)
        needs.energia = min(100, needs.energia + item.energia)
        needs.diversion = min(100, needs.diversion + item.diversion)
        needs.social = min(100, needs.social + item.social)
        reputation += item.rep
        if item.xp > 0 { _ = addXPAndCash(rawXP: item.xp, rawCash: 0) }
        saveToDisk()
        showBanner(title: "\(item.icono) USADO", subtitle: item.desc)
    }

    func upgradeSkill(_ key: String) {
        guard skillPoints > 0 else { return }
        switch key {
        case "atletismo" where skills.atletismo < 5: skills.atletismo += 1; skillPoints -= 1
        case "conduccion" where skills.conduccion < 5: skills.conduccion += 1; skillPoints -= 1
        case "pilotaje" where skills.pilotaje < 5: skills.pilotaje += 1; skillPoints -= 1
        case "carisma" where skills.carisma < 5: skills.carisma += 1; skillPoints -= 1
        default: break
        }
        saveToDisk()
    }

    func socialChat(with npc: WorldNPC) {
        needs.social = min(100, needs.social + 30)
        needs.diversion = min(100, needs.diversion + 12)
        let shortName = npc.nombre.components(separatedBy: " · ").first ?? npc.nombre
        friendships[shortName] = min(100, (friendships[shortName] ?? 10) + 15)
        _ = addXPAndCash(rawXP: 25, rawCash: 0)
        saveToDisk()
    }

    func tickNeedsDecay() {
        let energyDrain = (avatar.presetId == "sebastian" || homeUpgrades.camaKing) ? 0.35 : 0.6
        needs.energia = max(8, needs.energia - energyDrain)
        needs.hambre = max(8, needs.hambre - 0.45)
        needs.diversion = max(10, needs.diversion - (vehicleMode != .onFoot ? -0.35 : 0.35))
        needs.social = max(10, needs.social - 0.25)
    }

    func restAtApartment() {
        needs.energia = 100
        needs.diversion = min(100, needs.diversion + 25)
        saveToDisk()
    }

    func clearCustomProps() {
        customProps.removeAll()
        saveToDisk()
        showBanner(title: "🗑 CONSTRUCCIONES BORRADAS", subtitle: "Mapa limpio")
    }

    func resetRPGProgress() {
        xp = 0
        cashCLP = 150_000
        skillPoints = 1
        reputation = 10
        skills = RPGSkills()
        inventory = ["papayas": 1, "churrasca": 1]
        storyStepByChar = ["mateo": 0, "valentina": 0, "sebastian": 0, "isidora": 0]
        completedStories.removeAll()
        activeSideQuest = nil
        completedSideQuests.removeAll()
        needs = SimsNeeds()
        customProps.removeAll()
        let preset = currentPreset
        playerX = preset.startX
        playerZ = preset.startZ
        saveToDisk()
        showBanner(title: "🔄 PROGRESO REINICIADO", subtitle: preset.startDistrict)
    }

    func showBanner(title: String, subtitle: String) {
        bannerText = (title, subtitle)
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if self.bannerText?.title == title {
                self.bannerText = nil
            }
        }
    }

    func formatCLP(_ val: Int) -> String {
        "$" + (Self.clpFormatter.string(from: NSNumber(value: val)) ?? "\(val)")
    }

    func exportJSONString() -> String {
        let payload = SavePayload(
            gameMode: gameMode, timeOfDay: timeOfDay, lastX: playerX, lastZ: playerZ,
            avatar: avatar, elquiActivo: elquiActivo, xp: xp, cashCLP: cashCLP,
            skillPoints: skillPoints, reputation: reputation, skills: skills, inventory: inventory,
            storyStepByChar: storyStepByChar, completedStories: Array(completedStories),
            activeSideQuest: activeSideQuest, completedSideQuests: Array(completedSideQuests),
            needs: needs, homeUpgrades: homeUpgrades, friendships: friendships, customProps: customProps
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
        if let gm = p.gameMode { self.gameMode = gm }
        if let td = p.timeOfDay { self.timeOfDay = td }
        self.avatar = p.avatar
        if let lx = p.lastX, let lz = p.lastZ {
            self.playerX = lx
            self.playerZ = lz
            self.hasSavedCoordinates = true
        }
        self.elquiActivo = p.elquiActivo
        self.xp = p.xp
        self.cashCLP = p.cashCLP
        self.skillPoints = p.skillPoints
        if let r = p.reputation { self.reputation = r }
        if let sk = p.skills { self.skills = sk }
        if let inv = p.inventory { self.inventory = inv }
        if let st = p.storyStepByChar { self.storyStepByChar.merge(st) { _, new in new } }
        if let cs = p.completedStories { self.completedStories = Set(cs) }
        self.activeSideQuest = p.activeSideQuest
        if let csq = p.completedSideQuests { self.completedSideQuests = Set(csq) }
        if let n = p.needs { self.needs = n }
        if let h = p.homeUpgrades { self.homeUpgrades = h }
        if let f = p.friendships { self.friendships = f }
        self.customProps = p.customProps
    }
}
