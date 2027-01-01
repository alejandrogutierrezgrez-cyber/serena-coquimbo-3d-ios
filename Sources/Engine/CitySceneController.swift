import SceneKit
import UIKit

/// Colisionador espacial AABB thread-safe a escala 1:1 (celdas de 40m).
/// Garantiza que ningún edificio sea transparente/atravesable por el jugador, vehículos ni la cámara.
final class SpatialColliderGrid {
    struct SolidBox {
        let minX: Float
        let maxX: Float
        let minZ: Float
        let maxZ: Float
        let minY: Float
        let maxY: Float
        let chunkKey: String?
    }

    private let cellSize: Float = 40.0
    private var cells: [Int64: [SolidBox]] = [:]
    private let lock = NSLock()

    private func cellKey(_ cx: Int, _ cz: Int) -> Int64 {
        (Int64(cx) << 32) | Int64(UInt32(bitPattern: Int32(cz)))
    }

    func addBox(minX: Float, maxX: Float, minZ: Float, maxZ: Float, minY: Float, maxY: Float, chunkKey: String? = nil) {
        let box = SolidBox(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ, minY: minY, maxY: maxY, chunkKey: chunkKey)
        let x0 = Int(floor(minX / cellSize)), x1 = Int(floor(maxX / cellSize))
        let z0 = Int(floor(minZ / cellSize)), z1 = Int(floor(maxZ / cellSize))
        lock.lock()
        defer { lock.unlock() }
        for cx in x0...x1 {
            for cz in z0...z1 {
                cells[cellKey(cx, cz), default: []].append(box)
            }
        }
    }

    func removeChunk(key: String, minX: Float, maxX: Float, minZ: Float, maxZ: Float) {
        let x0 = Int(floor(minX / cellSize)) - 1, x1 = Int(floor(maxX / cellSize)) + 1
        let z0 = Int(floor(minZ / cellSize)) - 1, z1 = Int(floor(maxZ / cellSize)) + 1
        lock.lock()
        defer { lock.unlock() }
        for cx in x0...x1 {
            for cz in z0...z1 {
                let k = cellKey(cx, cz)
                guard let arr = cells[k] else { continue }
                let filtered = arr.filter { $0.chunkKey != key }
                if filtered.isEmpty { cells.removeValue(forKey: k) }
                else { cells[k] = filtered }
            }
        }
    }

    private func queryNearUnlocked(x: Float, z: Float, radius: Float) -> [SolidBox] {
        let x0 = Int(floor((x - radius) / cellSize)), x1 = Int(floor((x + radius) / cellSize))
        let z0 = Int(floor((z - radius) / cellSize)), z1 = Int(floor((z + radius) / cellSize))
        var result: [SolidBox] = []
        result.reserveCapacity(16)
        for cx in x0...x1 {
            for cz in z0...z1 {
                if let arr = cells[cellKey(cx, cz)] {
                    result.append(contentsOf: arr)
                }
            }
        }
        return result
    }

    func resolveCircle(x: Float, z: Float, feetY: Float, radius: Float, height: Float = 1.9) -> (x: Float, z: Float) {
        lock.lock()
        defer { lock.unlock() }
        var rx = x, rz = z
        for _ in 0..<2 {
            let boxes = queryNearUnlocked(x: rx, z: rz, radius: radius + 2.0)
            for b in boxes {
                if feetY >= b.maxY - 0.38 || feetY + height <= b.minY + 0.1 { continue }
                let cx = max(b.minX, min(b.maxX, rx))
                let cz = max(b.minZ, min(b.maxZ, rz))
                let dx = rx - cx, dz = rz - cz
                let d2 = dx * dx + dz * dz
                if d2 >= radius * radius { continue }
                if d2 > 1e-6 {
                    let d = sqrt(d2)
                    let push = radius - d + 0.015
                    rx += (dx / d) * push
                    rz += (dz / d) * push
                } else {
                    let pL = rx - b.minX, pR = b.maxX - rx, pN = rz - b.minZ, pS = b.maxZ - rz
                    let m = min(min(pL, pR), min(pN, pS))
                    if m == pL { rx = b.minX - radius - 0.02 }
                    else if m == pR { rx = b.maxX + radius + 0.02 }
                    else if m == pN { rz = b.minZ - radius - 0.02 }
                    else { rz = b.maxZ + radius + 0.02 }
                }
            }
        }
        return (rx, rz)
    }

    func getSupportY(x: Float, z: Float, currentY: Float, baseGroundY: Float) -> Float {
        lock.lock()
        defer { lock.unlock() }
        var sup = baseGroundY
        let boxes = queryNearUnlocked(x: x, z: z, radius: 1.5)
        for b in boxes {
            if x >= b.minX && x <= b.maxX && z >= b.minZ && z <= b.maxZ {
                if currentY >= b.maxY - 0.65 && b.maxY > sup {
                    sup = b.maxY
                }
            }
        }
        return sup
    }

    func resolveCameraEye(target: SCNVector3, desired: SCNVector3, minGroundY: Float) -> SCNVector3 {
        lock.lock()
        defer { lock.unlock() }
        let dx = desired.x - target.x
        let dy = desired.y - target.y
        let dz = desired.z - target.z
        let pad: Float = 0.40
        let midX = (target.x + desired.x) * 0.5
        let midZ = (target.z + desired.z) * 0.5
        let span = hypot(dx, dz) * 0.5 + 2.0
        let boxes = queryNearUnlocked(x: midX, z: midZ, radius: span)
        var bestT: Float = 1.0

        for b in boxes {
            if target.x > b.minX && target.x < b.maxX &&
               target.z > b.minZ && target.z < b.maxZ &&
               target.y > b.minY && target.y < b.maxY { continue }

            let minX = b.minX - pad, maxX = b.maxX + pad
            let minY = b.minY - 0.1, maxY = b.maxY + 0.32
            let minZ = b.minZ - pad, maxZ = b.maxZ + pad

            var tmin: Float = 0.0, tmax: Float = bestT

            if abs(dx) < 1e-6 {
                if target.x < minX || target.x > maxX { continue }
            } else {
                var t1 = (minX - target.x) / dx, t2 = (maxX - target.x) / dx
                if t1 > t2 { swap(&t1, &t2) }
                tmin = max(tmin, t1); tmax = min(tmax, t2)
                if tmin > tmax { continue }
            }

            if abs(dy) < 1e-6 {
                if target.y < minY || target.y > maxY { continue }
            } else {
                var t1 = (minY - target.y) / dy, t2 = (maxY - target.y) / dy
                if t1 > t2 { swap(&t1, &t2) }
                tmin = max(tmin, t1); tmax = min(tmax, t2)
                if tmin > tmax { continue }
            }

            if abs(dz) < 1e-6 {
                if target.z < minZ || target.z > maxZ { continue }
            } else {
                var t1 = (minZ - target.z) / dz, t2 = (maxZ - target.z) / dz
                if t1 > t2 { swap(&t1, &t2) }
                tmin = max(tmin, t1); tmax = min(tmax, t2)
                if tmin > tmax { continue }
            }

            if tmin >= 0.0 && tmin < bestT {
                let rayLen = max(1.0, sqrt(dx * dx + dy * dy + dz * dz))
                bestT = max(0.0, tmin - 0.12 / rayLen)
            }
        }

        let ex = target.x + dx * bestT
        let ey = max(minGroundY + 0.9, target.y + dy * bestT)
        let ez = target.z + dz * bestT
        return SCNVector3(ex, ey, ez)
    }
}

/// Controlador principal 3D en Metal/SceneKit a ESCALA REAL 1:1 DE GOOGLE MAPS (1 unidad = 1 metro real, 12 km × 13 km).
/// Thread-safe entre `@MainActor` y el hilo de render de SceneKit a 120 Hz.
final class CitySceneController: NSObject, ObservableObject, SCNSceneRendererDelegate, @unchecked Sendable {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    let colliderGrid = SpatialColliderGrid()
    private let stateLock = NSLock()

    private let sunLightNode = SCNNode()
    private let ambientLightNode = SCNNode()
    private let chunksRootNode = SCNNode()
    private let customPropsParent = SCNNode()

    private var avatarRoot = SCNNode()
    private var leftLeg = SCNNode(), rightLeg = SCNNode(), leftArm = SCNNode(), rightArm = SCNNode()
    private var plumbobNode = SCNNode()

    private var playerCarNode = SCNNode()
    private var planeNode = SCNNode()
    private var planePropeller = SCNNode()
    private var heliNode = SCNNode()
    private var heliMainRotor = SCNNode()
    private var heliTailRotor = SCNNode()
    private var droneNode = SCNNode()
    private var droneRotors: [SCNNode] = []

    private var trafficNodes: [(node: SCNNode, onRuta5: Bool, dir: Float, zPos: Float, speed: Float)] = []
    private var missionBeaconNode = SCNNode()

    private lazy var matColonial = PBRMaterialFactory.colonialLimestone(tint: UIColor(red: 0.95, green: 0.92, blue: 0.85, alpha: 1))
    private lazy var matColonialWarm = PBRMaterialFactory.colonialLimestone(tint: UIColor(red: 0.94, green: 0.86, blue: 0.76, alpha: 1))
    private lazy var matTower = PBRMaterialFactory.modernCoastalFacade()
    private lazy var matRoofTerra = PBRMaterialFactory.mattePBR(UIColor(red: 0.66, green: 0.28, blue: 0.20, alpha: 1), roughness: 0.80)
    private lazy var matRoofZinc = PBRMaterialFactory.mattePBR(UIColor(red: 0.48, green: 0.52, blue: 0.56, alpha: 1), roughness: 0.55, metalness: 0.45)
    private lazy var matRoad = PBRMaterialFactory.asphaltRoad()
    private lazy var matSidewalk = PBRMaterialFactory.mattePBR(UIColor(red: 0.86, green: 0.84, blue: 0.80, alpha: 1), roughness: 0.85)
    private lazy var matGrass = PBRMaterialFactory.mattePBR(UIColor(red: 0.24, green: 0.54, blue: 0.28, alpha: 1), roughness: 0.90)
    private lazy var matCourtBlue = PBRMaterialFactory.mattePBR(UIColor(red: 0.18, green: 0.52, blue: 0.86, alpha: 1), roughness: 0.65)
    private lazy var matBarrioColors: [SCNMaterial] = [
        PBRMaterialFactory.mattePBR(UIColor(red: 0.96, green: 0.76, blue: 0.56, alpha: 1), roughness: 0.75),
        PBRMaterialFactory.mattePBR(UIColor(red: 0.62, green: 0.88, blue: 0.94, alpha: 1), roughness: 0.75),
        PBRMaterialFactory.mattePBR(UIColor(red: 0.96, green: 0.88, blue: 0.60, alpha: 1), roughness: 0.75),
        PBRMaterialFactory.mattePBR(UIColor(red: 0.92, green: 0.64, blue: 0.64, alpha: 1), roughness: 0.75)
    ]

    private let chunkSize: Float = 300.0
    private var activeChunkNodes: [String: (node: SCNNode?, minX: Float, maxX: Float, minZ: Float, maxZ: Float)] = [:]
    private var lastStreamedCenterChunk: (Int, Int) = (-9999, -9999)

    weak var store: GameWorldStore?
    var joyInput = CGVector.zero
    var climbInput: Float = 0
    var boostActive = false
    var camYaw: Float = 0.25
    var camPitch: Float = 0.22
    var camDist: Float = 8.6

    // Estado protegido por `stateLock` compartido entre `@MainActor` y `renderer(_:updateAtTime:)`
    private var vehicleModeCache: VehicleMode = .onFoot
    private var objectiveCache: (x: Float, z: Float, showBeacon: Bool) = (2595, -436, true)
    private var placementKindCache: String? = nil
    private var footBonusCache: Float = 1.0
    private var driveBonusCache: Float = 1.0
    private var pilotBonusCache: Float = 1.0
    private var lastPlumbobState: Int = 2

    private var livePlayerX: Float = 2595.0
    private var livePlayerZ: Float = -392.0
    private var playerY: Float = 18.0
    private var playerYaw: Float = 0
    private var walkCycle: Float = 0

    private var carX: Float = 2604.0, carZ: Float = -386.0, carYaw: Float = 0, carSpeed: Float = 0
    private var planeX: Float = -85.0, planeY: Float = 0.35, planeZ: Float = 40.0, planeYaw: Float = 0.2, planeSpeed: Float = 0, planeRoll: Float = 0
    private var heliX: Float = 24.0, heliY: Float = 2.8, heliZ: Float = -26.0, heliYaw: Float = 0.4, heliSpeed: Float = 0
    private var droneX: Float = 2765.0, droneY: Float = 52.0, droneZ: Float = 2592.0, droneYaw: Float = -1.2, droneSpeed: Float = 0

    private var lastFrameTime: TimeInterval = 0
    private var lastHudSyncTime: TimeInterval = 0
    private var lastNeedTickTime: TimeInterval = 0
    private var lastAutoSaveTime: TimeInterval = 0

    override init() {
        super.init()
        setupCameraAndHDR()
        setupLighting()
        scene.rootNode.addChildNode(chunksRootNode)
        scene.rootNode.addChildNode(customPropsParent)
        buildWorld1To1BaseAndLandmarks()
        buildMissionBeacon()
        playerY = groundHeight(x: livePlayerX, z: livePlayerZ)
    }

    // MARK: - Topografía 1:1 Real de Bahía de Coquimbo, Río Elqui y Terrazas (12 km × 13 km)

    private func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        let t = max(0, min(1, (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)
    }

    private func mainCoastX(_ z: Float) -> Float {
        let pts: [(Float, Float)] = [
            (-4000, -720), (-2600, -340), (-1400, -185), (-1020, -155),
            (0, -115), (1400, -205), (2820, -355), (4200, -670),
            (5050, -1280), (5480, -2450), (5680, -3750), (5920, -5850), (7400, -5950)
        ]
        if z <= pts[0].0 { return pts[0].1 }
        for i in 0..<(pts.count - 1) {
            let p0 = pts[i], p1 = pts[i + 1]
            if z <= p1.0 {
                let t = smoothstep(p0.0, p1.0, z)
                return p0.1 * (1 - t) + p1.1 * t
            }
        }
        return pts.last!.1
    }

    func landSignedDist(x: Float, z: Float) -> Float {
        let dMain = x - mainCoastX(z)
        var dPen: Float = -9999
        if z >= 3420 && z <= 5850 {
            let zn = max(-1, min(1, (4650 - z) / 1180))
            let halfW: Float = 740 * sqrt(max(0, 1 - zn * zn * 0.88))
            let penCenter: Float = -5160 + (z - 4650) * 0.08
            dPen = halfW - abs(x - penCenter)
        }
        return max(dMain, dPen)
    }

    private func riverElquiZ(_ x: Float) -> Float {
        -1020 - sin(x * 0.0009) * 55 - max(0, x - 1800) * 0.06
    }

    private func bridgeDeckY(x: Float, z: Float) -> Float {
        let rz = riverElquiZ(x)
        if abs(z - rz) > 95 { return -999 }
        if abs(x - 1480) < 13.5 {
            let arch = cos(max(-1, min(1, (z - rz) / 95)) * .pi * 0.5) * 2.2
            return 11.5 + arch
        }
        if abs(x - 2280) < 10.5 {
            let arch = cos(max(-1, min(1, (z - rz) / 95)) * .pi * 0.5) * 2.0
            return 21.5 + arch
        }
        return -999
    }

    func terrainOnlyY(x: Float, z: Float) -> Float {
        let sd = landSignedDist(x: x, z: z)
        if sd <= -18 { return -3.2 }
        let shoreFactor = smoothstep(-18, 45, sd)
        var y: Float = -2.2 * (1 - shoreFactor) + 2.6 * shoreFactor

        if sd > 0 {
            y += min(6.5, max(0, sd * 0.0035))
            if z < 4600 {
                y += 16.5 * smoothstep(1520, 1780, x)
                y += 34.0 * smoothstep(2480, 2820, x)
            }
            let dCG = ((x - 4320) * (x - 4320) + (z - 2820) * (z - 2820)) / (820 * 820)
            if dCG < 6 { y += 215 * exp(-dCG) }
            let dVig = ((x + 5180) * (x + 5180) / (410 * 410)) + ((z - 4720) * (z - 4720) / (620 * 620))
            if dVig < 6 { y += 126 * exp(-dVig) }
            let dPen = ((x + 5690) * (x + 5690) / (190 * 190)) + ((z - 4150) * (z - 4150) / (240 * 240))
            if dPen < 5 { y += 26 * exp(-dPen) }
            let dLam = ((x + 5180) * (x + 5180) + (z - 3620) * (z - 3620)) / (180 * 180)
            if dLam < 5 { y += 19 * exp(-dLam) }
        }

        if x > -220 {
            let dr = abs(z - riverElquiZ(x))
            if dr < 95 {
                let cut = 1 - smoothstep(36, 95, dr)
                y = y * (1 - cut) + (-1.4) * cut
            }
        }
        return y
    }

    func groundHeight(x: Float, z: Float) -> Float {
        max(terrainOnlyY(x: x, z: z), bridgeDeckY(x: x, z: z))
    }

    private func districtNameAt(x: Float, z: Float) -> String {
        if z < -1100 && x > 600 {
            return x > 2580 ? "Las Compañías Alta · La Serena" : "Las Compañías Baja · La Serena"
        }
        if abs(z - riverElquiZ(x)) < 105 && x > -100 { return "Río Elqui & Puentes · La Serena" }
        if z >= -950 && z <= 450 && x >= 1650 && x <= 3150 {
            if hypot(x - 2595, z + 444) < 130 { return "Mercado La Recova · Centro" }
            if hypot(x - 2200, z + 322) < 140 { return "Plaza de Armas · Centro" }
            return "Centro Histórico · La Serena"
        }
        if z > 1550 && z < 3850 && x >= 2540 && x < 3950 { return "Vista Hermosa · La Serena" }
        if z > 1550 && z < 3850 && x >= 950 && x < 2540 { return "Pampa Baja · La Serena" }
        if x < -4200 && z >= 3400 {
            if x < -5480 && z < 4480 { return "Las Peñas · Coquimbo" }
            if hypot(x + 5180, z - 4720) < 360 { return "Cruz del Tercer Milenio · Coquimbo" }
            return "Barrio Inglés & Puerto · Coquimbo"
        }
        if z > 5150 && x < -1400 { return "Costanera · Coquimbo" }
        if abs(x - 1480) < 110 && z < 3800 { return "Ruta 5 Norte · Panamericana" }
        if x < 900 && landSignedDist(x: x, z: z) > -40 { return "Avenida del Mar · La Serena" }
        if landSignedDist(x: x, z: z) <= -40 { return "Bahía de Coquimbo · Pacífico" }
        return "Gran La Serena & Coquimbo"
    }

    // MARK: - Integración con GameWorldStore (@MainActor)

    @MainActor
    func attach(store: GameWorldStore) {
        self.store = store
        let preset = store.currentPreset
        let spawnX = store.hasSavedCoordinates ? store.playerX : preset.startX
        let spawnZ = store.hasSavedCoordinates ? store.playerZ : preset.startZ
        syncStateFromStore()
        rebuildAvatar(config: store.avatar)
        rebuildCustomProps(props: store.customProps)
        applyTimeOfDay(store.timeOfDay)
        teleport(x: spawnX, z: spawnZ, bringCar: true)
    }

    @MainActor
    func syncStateFromStore() {
        guard let store else { return }
        let obj = store.activeObjectiveTarget
        let sk = store.skills
        let fBonus = (store.avatar.presetId == "sebastian" ? 1.25 : 1.0) * (1.0 + Float(sk.atletismo - 1) * 0.08)
        let dBonus = (store.avatar.presetId == "sebastian" ? 1.25 : 1.0) * (1.0 + Float(sk.conduccion - 1) * 0.08)
        let pBonus = (store.avatar.presetId == "valentina" ? 1.25 : 1.0) * (1.0 + Float(sk.pilotaje - 1) * 0.08)

        stateLock.lock()
        vehicleModeCache = store.vehicleMode
        placementKindCache = store.activePlacementKind
        objectiveCache = (obj.x, obj.z, obj.showBeacon)
        footBonusCache = fBonus
        driveBonusCache = dBonus
        pilotBonusCache = pBonus
        stateLock.unlock()

        let pbState = store.needs.plumbobState
        if pbState != lastPlumbobState {
            lastPlumbobState = pbState
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0
            SmoothGeometryFactory.updatePlumbobColor(plumbobNode, state: pbState)
            SCNTransaction.commit()
        }
    }

    private func setupCameraAndHDR() {
        let cam = SCNCamera()
        cam.fieldOfView = 58
        cam.zNear = 0.8
        cam.zFar = 13_500
        cam.wantsHDR = true
        cam.bloomIntensity = 0.48
        cam.bloomThreshold = 0.94
        cam.bloomBlurRadius = 5.5
        cam.wantsExposureAdaptation = true
        cam.contrast = 0.10
        cam.saturation = 1.12
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)
    }

    private func setupLighting() {
        let sun = SCNLight()
        sun.type = .directional
        sun.castsShadow = true
        sun.shadowRadius = 3.5
        sun.shadowMapSize = CGSize(width: 2048, height: 2048)
        sun.shadowSampleCount = 4
        sun.automaticallyAdjustsShadowProjection = true
        sun.maximumShadowDistance = 260
        sunLightNode.light = sun
        sunLightNode.eulerAngles = SCNVector3(-0.72, -0.68, 0)
        scene.rootNode.addChildNode(sunLightNode)

        let amb = SCNLight()
        amb.type = .ambient
        ambientLightNode.light = amb
        scene.rootNode.addChildNode(ambientLightNode)
    }

    func applyTimeOfDay(_ mode: TimeOfDayMode) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.25
        switch mode {
        case .day:
            let bg = UIColor(red: 0.44, green: 0.72, blue: 0.95, alpha: 1)
            scene.background.contents = bg
            scene.lightingEnvironment.contents = bg
            scene.lightingEnvironment.intensity = 1.6
            scene.fogColor = UIColor(red: 0.66, green: 0.82, blue: 0.94, alpha: 1)
            scene.fogStartDistance = 2800
            scene.fogEndDistance = 11_500
            sunLightNode.light?.color = UIColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1)
            sunLightNode.light?.intensity = 1900
            ambientLightNode.light?.color = UIColor(red: 0.65, green: 0.78, blue: 0.92, alpha: 1)
            ambientLightNode.light?.intensity = 660
        case .sunset:
            let bg = UIColor(red: 0.80, green: 0.46, blue: 0.30, alpha: 1)
            scene.background.contents = bg
            scene.lightingEnvironment.contents = bg
            scene.lightingEnvironment.intensity = 1.3
            scene.fogColor = UIColor(red: 0.52, green: 0.36, blue: 0.34, alpha: 1)
            scene.fogStartDistance = 2200
            scene.fogEndDistance = 9_800
            sunLightNode.light?.color = UIColor(red: 1.0, green: 0.74, blue: 0.42, alpha: 1)
            sunLightNode.light?.intensity = 1550
            ambientLightNode.light?.color = UIColor(red: 0.38, green: 0.33, blue: 0.48, alpha: 1)
            ambientLightNode.light?.intensity = 440
        case .night:
            let bg = UIColor(red: 0.03, green: 0.06, blue: 0.14, alpha: 1)
            scene.background.contents = bg
            scene.lightingEnvironment.contents = bg
            scene.lightingEnvironment.intensity = 0.65
            scene.fogColor = bg
            scene.fogStartDistance = 1800
            scene.fogEndDistance = 8_500
            sunLightNode.light?.color = UIColor(red: 0.48, green: 0.62, blue: 0.92, alpha: 1)
            sunLightNode.light?.intensity = 620
            ambientLightNode.light?.color = UIColor(red: 0.15, green: 0.22, blue: 0.36, alpha: 1)
            ambientLightNode.light?.intensity = 300
        }
        SCNTransaction.commit()
    }

    // MARK: - Construcción del Mundo 1:1, Hitos Reales, Puentes y La Recova Transitable

    @discardableResult
    private func addSolidBuilding(
        to parent: SCNNode, x: Float, z: Float, w: Float, h: Float, d: Float,
        wallMat: SCNMaterial, roofMat: SCNMaterial?, chunkKey: String? = nil
    ) -> Float {
        let gy = max(
            terrainOnlyY(x: x, z: z),
            max(
                max(terrainOnlyY(x: x - w * 0.48, z: z - d * 0.48), terrainOnlyY(x: x + w * 0.48, z: z - d * 0.48)),
                max(terrainOnlyY(x: x - w * 0.48, z: z + d * 0.48), terrainOnlyY(x: x + w * 0.48, z: z + d * 0.48))
            )
        )
        let sink: Float = 8.5
        let box = SCNBox(width: CGFloat(w), height: CGFloat(h + sink), length: CGFloat(d), chamferRadius: 0.16)
        box.firstMaterial = wallMat
        let bNode = SCNNode(geometry: box)
        bNode.position = SCNVector3(x, gy + (h - sink) * 0.5, z)
        parent.addChildNode(bNode)

        if let roofMat {
            let rGeo = SCNBox(width: CGFloat(w + 0.9), height: 0.85, length: CGFloat(d + 0.9), chamferRadius: 0.12)
            rGeo.firstMaterial = roofMat
            let rNode = SCNNode(geometry: rGeo)
            rNode.position = SCNVector3(x, gy + h + 0.42, z)
            parent.addChildNode(rNode)
        }

        colliderGrid.addBox(
            minX: x - w * 0.5, maxX: x + w * 0.5,
            minZ: z - d * 0.5, maxZ: z + d * 0.5,
            minY: gy - sink, maxY: gy + h + (roofMat != nil ? 0.9 : 0.1),
            chunkKey: chunkKey
        )
        return gy
    }

    private func buildMacroTerrainMesh() -> SCNNode {
        let minX: Float = -6300, maxX: Float = 4700
        let minZ: Float = -3700, maxZ: Float = 6700
        let cols = 100, rows = 100
        var positions: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var indices: [UInt16] = []
        positions.reserveCapacity((cols + 1) * (rows + 1))
        normals.reserveCapacity((cols + 1) * (rows + 1))
        indices.reserveCapacity(cols * rows * 6)

        for r in 0...rows {
            let z = minZ + (Float(r) / Float(rows)) * (maxZ - minZ)
            for c in 0...cols {
                let x = minX + (Float(c) / Float(cols)) * (maxX - minX)
                let y = terrainOnlyY(x: x, z: z)
                positions.append(SCNVector3(x, y, z))
                let hx = terrainOnlyY(x: x + 16, z: z) - terrainOnlyY(x: x - 16, z: z)
                let hz = terrainOnlyY(x: x, z: z + 16) - terrainOnlyY(x: x, z: z - 16)
                let nx = -hx, ny: Float = 32.0, nz = -hz
                let len = max(0.001, sqrt(nx * nx + ny * ny + nz * nz))
                normals.append(SCNVector3(nx / len, ny / len, nz / len))
            }
        }

        let strideC = UInt16(cols + 1)
        for r in 0..<rows {
            for c in 0..<cols {
                let i0 = UInt16(r) * strideC + UInt16(c)
                let i1 = i0 + 1
                let i2 = i0 + strideC
                let i3 = i2 + 1
                indices.append(contentsOf: [i0, i2, i1, i1, i2, i3])
            }
        }

        let vSrc = SCNGeometrySource(vertices: positions)
        let nSrc = SCNGeometrySource(normals: normals)
        let elem = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geo = SCNGeometry(sources: [vSrc, nSrc], elements: [elem])
        geo.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.78, green: 0.69, blue: 0.54, alpha: 1), roughness: 0.90)
        let node = SCNNode(geometry: geo)
        node.name = "GroundPlane"
        return node
    }

    private func addRoadSegment(x1: Float, z1: Float, x2: Float, z2: Float, width: Float) {
        let dx = x2 - x1, dz = z2 - z1
        let len = hypot(dx, dz)
        guard len > 1 else { return }
        let steps = max(1, Int(ceil(len / 140.0)))
        for s in 0..<steps {
            let t0 = Float(s) / Float(steps), t1 = Float(s + 1) / Float(steps)
            let ax = x1 + dx * t0, az = z1 + dz * t0
            let bx = x1 + dx * t1, bz = z1 + dz * t1
            let mx = (ax + bx) * 0.5, mz = (az + bz) * 0.5
            let ay = groundHeight(x: ax, z: az), by = groundHeight(x: bx, z: bz)
            let segLen = hypot(bx - ax, bz - az) + 1.2
            let box = SCNBox(width: CGFloat(width), height: 0.45, length: CGFloat(segLen), chamferRadius: 0.04)
            box.firstMaterial = matRoad
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(mx, (ay + by) * 0.5 + 0.24, mz)
            let yaw = atan2(bx - ax, bz - az)
            let pitch = -atan2(by - ay, max(1, segLen))
            n.eulerAngles = SCNVector3(pitch, yaw, 0)
            scene.rootNode.addChildNode(n)
        }
    }

    private func buildWorld1To1BaseAndLandmarks() {
        let oceanGeo = SCNPlane(width: 24_000, height: 24_000)
        oceanGeo.firstMaterial = PBRMaterialFactory.pacificOcean()
        let ocean = SCNNode(geometry: oceanGeo)
        ocean.eulerAngles.x = -.pi / 2
        ocean.position = SCNVector3(-1200, 0.0, 1500)
        scene.rootNode.addChildNode(ocean)

        scene.rootNode.addChildNode(buildMacroTerrainMesh())

        // Red vial arterial 1:1
        for i in 0..<40 {
            let z0 = -3300 + Float(i) * 220, z1 = z0 + 220
            let t0 = smoothstep(2900, 5550, z0), t1 = smoothstep(2900, 5550, z1)
            let x0: Float = 1480 * (1 - t0) + (-4350) * t0
            let x1: Float = 1480 * (1 - t1) + (-4350) * t1
            addRoadSegment(x1: x0, z1: z0, x2: x1, z2: z1, width: 22)
        }
        for i in 0..<32 {
            let z0 = -200 + Float(i) * 180, z1 = z0 + 180
            let x0 = mainCoastX(z0) + 105, x1 = mainCoastX(z1) + 105
            addRoadSegment(x1: x0, z1: z0, x2: x1, z2: z1, width: 13)
        }
        addRoadSegment(x1: -2340, z1: 5540, x2: -4680, z2: 5540, width: 14) // Conexión Costanera -> Barrio Inglés
        addRoadSegment(x1: 0, z1: -40, x2: 3000, z2: -280, width: 14) // Av. Francisco de Aguirre
        addRoadSegment(x1: -240, z1: 2820, x2: 3750, z2: 2600, width: 14) // Av. Cuatro Esquinas
        addRoadSegment(x1: 2280, z1: -3100, x2: 2280, z2: 380, width: 15) // Puente Libertador -> Las Compañías
        addRoadSegment(x1: 1150, z1: -1340, x2: 3800, z2: -1340, width: 14) // Av. Islón
        addRoadSegment(x1: 2150, z1: -200, x2: 2150, z2: 3800, width: 14) // Av. Balmaceda

        // Barandas sólidas de seguridad en Puente Ruta 5 (x=1480) y Puente Libertador (x=2280) sobre Río Elqui
        for (bx, halfW, deckY) in [(1480.0, 12.8, 13.8), (2280.0, 9.8, 23.6)] as [(Float, Float, Float)] {
            let rz = riverElquiZ(bx)
            for side: Float in [-1, 1] {
                let rx = bx + side * halfW
                let rail = SCNNode(geometry: SCNBox(width: 0.6, height: 1.4, length: 184, chamferRadius: 0.05))
                rail.geometry?.firstMaterial = matSidewalk
                rail.position = SCNVector3(rx, deckY + 0.5, rz)
                scene.rootNode.addChildNode(rail)
                colliderGrid.addBox(minX: rx - 0.45, maxX: rx + 0.45, minZ: rz - 92, maxZ: rz + 92, minY: deckY - 4.0, maxY: deckY + 1.45)
            }
        }

        // 1. Faro Monumental de La Serena (0, 0)
        let faro = SmoothGeometryFactory.makeFaroMonumental()
        let fy = groundHeight(x: 0, z: 0)
        faro.position = SCNVector3(0, fy, 0)
        scene.rootNode.addChildNode(faro)
        colliderGrid.addBox(minX: -9, maxX: 9, minZ: -9, maxZ: 9, minY: fy - 2, maxY: fy + 29)

        // 2. MERCADO LA RECOVA COMPLETO (2595, -444) — Patio interior transitable + 12 puestos
        let rcx: Float = 2595, rcz: Float = -444, rcy = groundHeight(x: rcx, z: rcz)
        let recovaFloor = SCNNode(geometry: SCNBox(width: 98, height: 0.4, length: 86, chamferRadius: 0.05))
        recovaFloor.geometry?.firstMaterial = matSidewalk
        recovaFloor.position = SCNVector3(rcx, rcy + 0.18, rcz)
        scene.rootNode.addChildNode(recovaFloor)

        let wings: [(Float, Float, Float, Float, Float)] = [
            (rcx - 27, rcz - 36, 40, 9.5, 11), (rcx + 27, rcz - 36, 40, 9.5, 11),
            (rcx - 27, rcz + 36, 40, 9.5, 11), (rcx + 27, rcz + 36, 40, 9.5, 11),
            (rcx - 42, rcz - 16, 11, 9.5, 24), (rcx - 42, rcz + 16, 11, 9.5, 24),
            (rcx + 42, rcz - 16, 11, 9.5, 24), (rcx + 42, rcz + 16, 11, 9.5, 24)
        ]
        for (wx, wz, sw, wh, sd) in wings {
            addSolidBuilding(to: scene.rootNode, x: wx, z: wz, w: sw, h: wh, d: sd, wallMat: matColonial, roofMat: matRoofTerra)
        }
        for (gx, gz, sw, sd) in [(rcx, rcz - 36, 14, 11), (rcx, rcz + 36, 14, 11), (rcx - 42, rcz, 11, 8), (rcx + 42, rcz, 11, 8)] as [(Float, Float, CGFloat, CGFloat)] {
            let lintel = SCNNode(geometry: SCNBox(width: sw, height: 3.3, length: sd, chamferRadius: 0.1))
            lintel.geometry?.firstMaterial = matColonial
            lintel.position = SCNVector3(gx, rcy + 7.85, gz)
            scene.rootNode.addChildNode(lintel)
        }
        for r in [-1, 1] as [Float] {
            for c in [-2, -1, 1, 2] as [Float] {
                let sx = rcx + c * 10.5, sz = rcz + r * 13.5
                let stall = SCNNode(geometry: SCNBox(width: 4.2, height: 2.4, length: 3.2, chamferRadius: 0.1))
                stall.geometry?.firstMaterial = matColonialWarm
                stall.position = SCNVector3(sx, rcy + 1.2, sz)
                scene.rootNode.addChildNode(stall)
                colliderGrid.addBox(minX: sx - 2.2, maxX: sx + 2.2, minZ: sz - 1.7, maxZ: sz + 1.7, minY: rcy, maxY: rcy + 2.6)
            }
        }

        // 3. Plaza de Armas (2200, -322) + Catedral 42m + Intendencia + Museo
        let pzy = groundHeight(x: 2200, z: -322)
        let plazaGrass = SCNNode(geometry: SCNBox(width: 96, height: 0.35, length: 96, chamferRadius: 0.1))
        plazaGrass.geometry?.firstMaterial = matGrass
        plazaGrass.position = SCNVector3(2200, pzy + 0.18, -322)
        scene.rootNode.addChildNode(plazaGrass)
        let fountain = SCNNode(geometry: SCNCylinder(radius: 7.2, height: 1.6))
        fountain.geometry?.firstMaterial = matColonial
        fountain.position = SCNVector3(2200, pzy + 0.8, -322)
        scene.rootNode.addChildNode(fountain)
        colliderGrid.addBox(minX: 2192.5, maxX: 2207.5, minZ: -329.5, maxZ: -314.5, minY: pzy, maxY: pzy + 2.5)

        addSolidBuilding(to: scene.rootNode, x: 2295, z: -322, w: 30, h: 17, d: 56, wallMat: matColonial, roofMat: matRoofTerra)
        addSolidBuilding(to: scene.rootNode, x: 2278, z: -322, w: 9, h: 42, d: 9, wallMat: matColonial, roofMat: matRoofTerra)
        addSolidBuilding(to: scene.rootNode, x: 2200, z: -402, w: 74, h: 13.5, d: 22, wallMat: matColonial, roofMat: matRoofTerra)
        addSolidBuilding(to: scene.rootNode, x: 2458, z: -245, w: 28, h: 11.5, d: 28, wallMat: matColonialWarm, roofMat: matRoofTerra)

        // 4. Parque Espejo del Sol en Las Compañías (2780, -2100)
        let esy = groundHeight(x: 2780, z: -2100)
        let espPark = SCNNode(geometry: SCNBox(width: 170, height: 0.35, length: 130, chamferRadius: 0.1))
        espPark.geometry?.firstMaterial = matGrass
        espPark.position = SCNVector3(2780, esy + 0.18, -2100)
        scene.rootNode.addChildNode(espPark)
        let espCourt = SCNNode(geometry: SCNBox(width: 32, height: 0.3, length: 18, chamferRadius: 0.05))
        espCourt.geometry?.firstMaterial = matCourtBlue
        espCourt.position = SCNVector3(2745, esy + 0.32, -2115)
        scene.rootNode.addChildNode(espCourt)

        // 5. Mirador Vista Hermosa (2780, 2580)
        let vmy = groundHeight(x: 2780, z: 2580)
        let mirador = SCNNode(geometry: SCNBox(width: 33, height: 1.2, length: 27, chamferRadius: 0.15))
        mirador.geometry?.firstMaterial = matSidewalk
        mirador.position = SCNVector3(2780, vmy + 0.4, 2580)
        scene.rootNode.addChildNode(mirador)

        // 6. Letras Gigantes 3D "COQUIMBO" en Costanera seca (-2385, 5450)
        let lqy = groundHeight(x: -2385, z: 5450)
        let qCols: [UIColor] = [.systemTeal, .systemPurple, .systemOrange, .systemYellow, .systemGreen, .systemPink, .systemBlue, .systemRed]
        for (i, col) in qCols.enumerated() {
            let letter = SCNNode(geometry: SCNBox(width: 2.0, height: 3.6, length: 1.3, chamferRadius: 0.18))
            letter.geometry?.firstMaterial = PBRMaterialFactory.carPaint(col)
            letter.position = SCNVector3(-2394 + Float(i) * 2.55, lqy + 2.1, 5450)
            scene.rootNode.addChildNode(letter)
        }
        colliderGrid.addBox(minX: -2396, maxX: -2374, minZ: 5448.2, maxZ: 5451.8, minY: lqy, maxY: lqy + 4.2)

        // 7. Cruz del Tercer Milenio 93m (-5180, 4720)
        let crY = groundHeight(x: -5180, z: 4720)
        let cruz = SmoothGeometryFactory.makeCruzDelMilenio()
        cruz.position = SCNVector3(-5180, crY, 4720)
        scene.rootNode.addChildNode(cruz)
        colliderGrid.addBox(minX: -5194, maxX: -5166, minZ: 4706, maxZ: 4734, minY: crY - 3, maxY: crY + 93)

        // 8. Las Peñas de Coquimbo (-5675, 4155)
        let yellowMat = PBRMaterialFactory.mattePBR(UIColor(red: 0.88, green: 0.72, blue: 0.15, alpha: 1), roughness: 0.78)
        let rockMat = PBRMaterialFactory.mattePBR(UIColor(red: 0.78, green: 0.67, blue: 0.50, alpha: 1), roughness: 0.88)
        for s in 0..<14 {
            let sx = -5632 - Float(s) * 2.5
            let sy = groundHeight(x: sx, z: 4155) + 0.3
            let step = SCNNode(geometry: SCNBox(width: 2.6, height: 0.5, length: 5.2, chamferRadius: 0.05))
            step.geometry?.firstMaterial = matRoofTerra
            step.position = SCNVector3(sx, sy, 4155)
            let w1 = SCNNode(geometry: SCNBox(width: 2.6, height: 1.2, length: 0.45, chamferRadius: 0.04))
            w1.geometry?.firstMaterial = yellowMat
            w1.position = SCNVector3(sx, sy + 0.65, 4152.2)
            let w2 = w1.clone()
            w2.position = SCNVector3(sx, sy + 0.65, 4157.8)
            scene.rootNode.addChildNode(step); scene.rootNode.addChildNode(w1); scene.rootNode.addChildNode(w2)
        }
        let lpy = groundHeight(x: -5679, z: 4155)
        let ped = SCNNode(geometry: SCNBox(width: 3.2, height: 3.2, length: 3.2, chamferRadius: 0.1))
        ped.geometry?.firstMaterial = yellowMat
        ped.position = SCNVector3(-5679, lpy + 1.6, 4155)
        let statue = SCNNode(geometry: SCNCapsule(capRadius: 0.5, height: 3.6))
        statue.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(white: 0.14, alpha: 1), roughness: 0.35, metalness: 0.75)
        statue.position = SCNVector3(-5679, lpy + 4.8, 4155)
        scene.rootNode.addChildNode(ped); scene.rootNode.addChildNode(statue)
        colliderGrid.addBox(minX: -5681, maxX: -5677, minZ: 4153, maxZ: 4157, minY: lpy, maxY: lpy + 7.5)

        for (rx, rz, rad) in [(-5695, 4135, 6.5), (-5705, 4165, 8.0), (-5685, 4185, 7.0), (-5660, 4195, 6.0)] as [(Float, Float, CGFloat)] {
            let ry = groundHeight(x: rx, z: rz)
            let rock = SCNNode(geometry: SCNSphere(radius: rad))
            rock.scale = SCNVector3(1.0, 0.82, 1.0)
            rock.geometry?.firstMaterial = rockMat
            rock.position = SCNVector3(rx, ry + Float(rad) * 0.45, rz)
            scene.rootNode.addChildNode(rock)
            let rf = Float(rad) * 0.72
            colliderGrid.addBox(minX: rx - rf, maxX: rx + rf, minZ: rz - rf, maxZ: rz + rf, minY: ry - 2, maxY: ry + Float(rad))
        }

        // 9. Los 16 NPCs RPG interactivos
        for npc in WorldNPC.all {
            let nNode = SmoothGeometryFactory.makeNPCNode(isShop: npc.isShop)
            nNode.position = SCNVector3(npc.x, groundHeight(x: npc.x, z: npc.z), npc.z)
            scene.rootNode.addChildNode(nNode)
        }

        // 10. Flota del Jugador
        playerCarNode = SmoothGeometryFactory.makeSportsCar(colorHex: "#C92A2A")
        playerCarNode.position = SCNVector3(carX, groundHeight(x: carX, z: carZ) + 0.1, carZ)
        scene.rootNode.addChildNode(playerCarNode)

        let builtPlane = SmoothGeometryFactory.makeSeaplane()
        planeNode = builtPlane.root
        planePropeller = builtPlane.propeller
        planeNode.position = SCNVector3(planeX, planeY, planeZ)
        scene.rootNode.addChildNode(planeNode)

        let builtHeli = SmoothGeometryFactory.makeHelicopter()
        heliNode = builtHeli.root
        heliMainRotor = builtHeli.mainRotor
        heliTailRotor = builtHeli.tailRotor
        heliY = groundHeight(x: heliX, z: heliZ) + 0.25
        heliNode.position = SCNVector3(heliX, heliY, heliZ)
        scene.rootNode.addChildNode(heliNode)

        let builtDrone = SmoothGeometryFactory.makeGiantDrone()
        droneNode = builtDrone.root
        droneRotors = builtDrone.rotors
        droneY = groundHeight(x: droneX, z: droneZ) + 0.25
        droneNode.position = SCNVector3(droneX, droneY, droneZ)
        scene.rootNode.addChildNode(droneNode)

        // 11. Tráfico IA multicarril
        for i in 0..<14 {
            let onRuta5 = i < 8
            let dir: Float = (i % 2 == 0) ? 1 : -1
            let zStart: Float = -2400 + Float(i) * 520
            let tCar = SmoothGeometryFactory.makeSportsCar(colorHex: i % 2 == 0 ? "#1F2329" : "#D4DBE2")
            scene.rootNode.addChildNode(tCar)
            trafficNodes.append((tCar, onRuta5, dir, zStart, onRuta5 ? Float(30 + (i % 3) * 4) : Float(19 + (i % 3) * 3)))
        }
    }

    // MARK: - Streaming Determinista de Poblaciones y Barrios Completos (Chunks de 300m × 300m)

    private func detHash(_ x: Float, _ z: Float) -> Float {
        let s = sin(x * 12.9898 + z * 78.233) * 43_758.5453
        return s - floor(s)
    }

    private func isNearLandmarkOrHighway(x: Float, z: Float) -> Bool {
        if abs(x) < 42 && abs(z) < 42 { return true }
        if x > 2525 && x < 2665 && z > -505 && z < -380 { return true }
        if x > 2135 && x < 2335 && z > -430 && z < -255 { return true }
        if hypot(x - 2458, z + 245) < 38 || hypot(x - 2780, z + 2100) < 115 { return true }
        if hypot(x - 2780, z - 2580) < 45 || hypot(x + 5180, z - 4720) < 60 || hypot(x + 5675, z - 4155) < 75 { return true }
        if hypot(x + 2385, z - 5450) < 42 { return true } // Letras COQUIMBO
        if abs(z - riverElquiZ(x)) < 115 { return true }
        let t = smoothstep(2900, 5550, z)
        let r5x: Float = 1480 * (1 - t) + (-4350) * t
        if abs(x - r5x) < 28 || abs(x - 2280) < 16 || abs(x - 2150) < 15 { return true }
        if z > 5505 && z < 5575 && x >= -4720 && x <= -2300 { return true } // Conexión Costanera E-O
        if z > -320 && z < -20 && x >= -20 && x <= 3100 && abs(z - (-40 - smoothstep(0, 2200, x) * 240)) < 18 { return true }
        if x >= -280 && x <= 3900 && abs(z - (2820 - smoothstep(2300, 3200, x) * 220)) < 18 { return true }
        if z < -1200 && abs(z + 1340) < 16 { return true }
        return false
    }

    private func classifyChunkDistrict(wx: Float, wz: Float) -> String? {
        if landSignedDist(x: wx, z: wz) < 35 { return nil }
        if wz >= -3150 && wz <= -1160 && wx >= 1050 && wx <= 3850 { return "las_companias" }
        if wz >= -920 && wz <= 420 && wx >= 1700 && wx <= 3080 { return "centro_serena" }
        if wz >= 1650 && wz <= 3750 && wx >= 1050 && wx <= 2520 { return "pampa_baja" }
        if wz >= 1650 && wz <= 3550 && wx >= 2540 && wx <= 3850 { return "vista_hermosa" }
        if wz >= -500 && wz <= 5150 && wx >= mainCoastX(wz) + 115 && wx <= mainCoastX(wz) + 390 { return "av_del_mar" }
        if wz >= 5150 && wz <= 6150 && wx >= -3850 && wx <= -1400 { return "pampa_baja" }
        if wz >= 4550 && wz <= 6150 && wx >= -5200 && wx <= -4350 { return "barrio_ingles" }
        if wz >= 3950 && wz <= 5450 && wx >= -5620 && wx < -5200 { return "vista_hermosa" }
        return nil
    }

    private func buildChunkNode(cx: Int, cz: Int, key: String) -> (node: SCNNode?, minX: Float, maxX: Float, minZ: Float, maxZ: Float) {
        let x0 = Float(cx) * chunkSize, z0 = Float(cz) * chunkSize
        guard let kind = classifyChunkDistrict(wx: x0 + 150, wz: z0 + 150) else {
            return (nil, x0, x0 + chunkSize, z0, z0 + chunkSize)
        }
        let container = SCNNode()

        if kind == "centro_serena" {
            for bx in stride(from: x0 + 50, to: x0 + chunkSize, by: 100) {
                for bz in stride(from: z0 + 50, to: z0 + chunkSize, by: 100) {
                    if isNearLandmarkOrHighway(x: bx, z: bz) { continue }
                    let h1: Float = 8.5 + floor(detHash(bx, bz) * 3) * 3.0
                    let h2: Float = 7.8 + floor(detHash(bx + 7, bz) * 2) * 3.0
                    if !isNearLandmarkOrHighway(x: bx, z: bz - 27) {
                        addSolidBuilding(to: container, x: bx, z: bz - 27, w: 72, h: h1, d: 20, wallMat: matColonial, roofMat: matRoofTerra, chunkKey: key)
                    }
                    if !isNearLandmarkOrHighway(x: bx, z: bz + 27) {
                        addSolidBuilding(to: container, x: bx, z: bz + 27, w: 72, h: h2, d: 20, wallMat: matColonialWarm, roofMat: matRoofTerra, chunkKey: key)
                    }
                    if !isNearLandmarkOrHighway(x: bx - 28, z: bz) {
                        addSolidBuilding(to: container, x: bx - 28, z: bz, w: 18, h: h2, d: 30, wallMat: matColonialWarm, roofMat: matRoofTerra, chunkKey: key)
                    }
                    if !isNearLandmarkOrHighway(x: bx + 28, z: bz) {
                        addSolidBuilding(to: container, x: bx + 28, z: bz, w: 18, h: h1, d: 30, wallMat: matColonial, roofMat: matRoofTerra, chunkKey: key)
                    }
                }
            }
        } else if kind == "las_companias" || kind == "pampa_baja" || kind == "vista_hermosa" {
            for bx in stride(from: x0 + 50, to: x0 + chunkSize, by: 100) {
                for bz in stride(from: z0 + 50, to: z0 + chunkSize, by: 100) {
                    if isNearLandmarkOrHighway(x: bx, z: bz) || landSignedDist(x: bx, z: bz) < 45 { continue }
                    let seed = detHash(bx, bz)
                    let gy = groundHeight(x: bx, z: bz)
                    if seed < 0.14 {
                        let park = SCNNode(geometry: SCNBox(width: 74, height: 0.3, length: 74, chamferRadius: 0.08))
                        park.geometry?.firstMaterial = matGrass
                        park.position = SCNVector3(bx, gy + 0.16, bz)
                        let court = SCNNode(geometry: SCNBox(width: 28, height: 0.28, length: 16, chamferRadius: 0.05))
                        court.geometry?.firstMaterial = matCourtBlue
                        court.position = SCNVector3(bx, gy + 0.30, bz)
                        container.addChildNode(park); container.addChildNode(court)
                    } else if seed < 0.52 {
                        let cul: [(Float, Float, Float, Float)] = [
                            (-23, -22, 13, 11), (0, -26, 14, 11), (23, -22, 13, 11),
                            (-25, 4, 13, 12), (25, 4, 13, 12), (-22, 25, 14, 12), (22, 25, 14, 12)
                        ]
                        for (idx, spec) in cul.enumerated() {
                            let hx = bx + spec.0, hz = bz + spec.1
                            if isNearLandmarkOrHighway(x: hx, z: hz) { continue }
                            let hh: Float = (idx % 2 == 0) ? 4.0 : 6.4
                            let roof = (kind == "las_companias" && idx % 2 == 1) ? matRoofZinc : matRoofTerra
                            addSolidBuilding(to: container, x: hx, z: hz, w: spec.2, h: hh, d: spec.3,
                                             wallMat: idx % 2 == 0 ? matColonial : matColonialWarm, roofMat: roof, chunkKey: key)
                        }
                    } else {
                        for r in [-1, 1] as [Float] {
                            for c in [-1.5, -0.5, 0.5, 1.5] as [Float] {
                                let hx = bx + c * 19.5, hz = bz + r * 22.0
                                if isNearLandmarkOrHighway(x: hx, z: hz) { continue }
                                let hh: Float = detHash(hx, hz) > 0.5 ? 6.4 : 3.9
                                addSolidBuilding(to: container, x: hx, z: hz, w: 14.5, h: hh, d: 13.5,
                                                 wallMat: detHash(hx + 3, hz) > 0.5 ? matColonial : matColonialWarm,
                                                 roofMat: matRoofTerra, chunkKey: key)
                            }
                        }
                    }
                }
            }
        } else if kind == "av_del_mar" {
            for bz in stride(from: z0 + 75, to: z0 + chunkSize, by: 150) {
                let tx = mainCoastX(bz) + 165
                if tx < x0 || tx >= x0 + chunkSize || isNearLandmarkOrHighway(x: tx, z: bz) { continue }
                let stories = 8 + Int(floor(detHash(tx, bz) * 8))
                addSolidBuilding(to: container, x: tx, z: bz, w: 22, h: Float(stories) * 3.1, d: 20,
                                 wallMat: matTower, roofMat: nil, chunkKey: key)
            }
        } else if kind == "barrio_ingles" {
            for bx in stride(from: x0 + 50, to: x0 + chunkSize, by: 95) {
                for bz in stride(from: z0 + 50, to: z0 + chunkSize, by: 95) {
                    if isNearLandmarkOrHighway(x: bx, z: bz) || landSignedDist(x: bx, z: bz) < 35 { continue }
                    for (idx, r) in ([-1, 1] as [Float]).enumerated() {
                        let mat = matBarrioColors[(abs(Int(bx)) + idx) % matBarrioColors.count]
                        addSolidBuilding(to: container, x: bx, z: bz + r * 20, w: 34, h: 9.5, d: 18,
                                         wallMat: mat, roofMat: matRoofZinc, chunkKey: key)
                    }
                }
            }
        }

        // Nunca llamar flattenedClone() si el chunk quedó sin hijos (previene crash C3DNodeCopyFlattened en Metal)
        guard !container.childNodes.isEmpty else {
            return (nil, x0, x0 + chunkSize, z0, z0 + chunkSize)
        }
        let flat = container.flattenedClone()
        return (flat, x0, x0 + chunkSize, z0, z0 + chunkSize)
    }

    @MainActor
    private func updateStreamedChunks(centerX: Float, centerZ: Float) {
        let pcx = Int(floor(centerX / chunkSize))
        let pcz = Int(floor(centerZ / chunkSize))
        if pcx == lastStreamedCenterChunk.0 && pcz == lastStreamedCenterChunk.1 { return }
        lastStreamedCenterChunk = (pcx, pcz)

        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0

        let radius = 3
        for dx in -radius...radius {
            for dz in -radius...radius {
                let cx = pcx + dx, cz = pcz + dz
                let key = "\(cx),\(cz)"
                if activeChunkNodes[key] == nil {
                    let built = buildChunkNode(cx: cx, cz: cz, key: key)
                    if let node = built.node {
                        chunksRootNode.addChildNode(node)
                    }
                    activeChunkNodes[key] = built
                }
            }
        }

        let keysToRemove = activeChunkNodes.keys.filter { key in
            let parts = key.split(separator: ",")
            guard parts.count == 2, let cx = Int(parts[0]), let cz = Int(parts[1]) else { return true }
            return abs(cx - pcx) > radius + 1 || abs(cz - pcz) > radius + 1
        }
        for key in keysToRemove {
            if let entry = activeChunkNodes.removeValue(forKey: key) {
                entry.node?.removeFromParentNode()
                colliderGrid.removeChunk(key: key, minX: entry.minX, maxX: entry.maxX, minZ: entry.minZ, maxZ: entry.maxZ)
            }
        }

        SCNTransaction.commit()
    }

    private func buildMissionBeacon() {
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 3.4, pipeRadius: 0.18))
        ring.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.80, blue: 0.30, alpha: 1), intensity: 1.8)
        let pillar = SCNNode(geometry: SCNCylinder(radius: 0.45, height: 42))
        pillar.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.82, blue: 0.34, alpha: 0.45), intensity: 1.2)
        pillar.geometry?.firstMaterial?.transparency = 0.35
        pillar.position = SCNVector3(0, 21, 0)
        missionBeaconNode.addChildNode(ring)
        missionBeaconNode.addChildNode(pillar)
        scene.rootNode.addChildNode(missionBeaconNode)
    }

    // MARK: - Avatar, Props Personalizados y Control de Vehículos (@MainActor + stateLock)

    @MainActor
    func rebuildAvatar(config: AvatarConfig) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0

        stateLock.lock()
        let px = livePlayerX, py = playerY, pz = livePlayerZ
        let cx = carX, cz = carZ, cyaw = carYaw
        let vMode = vehicleModeCache
        stateLock.unlock()

        avatarRoot.removeFromParentNode()
        let built = SmoothGeometryFactory.makeSmoothAvatar(config: config)
        avatarRoot = built.root
        leftLeg = built.leftLeg; rightLeg = built.rightLeg
        leftArm = built.leftArm; rightArm = built.rightArm
        plumbobNode = built.plumbob
        SmoothGeometryFactory.updatePlumbobColor(plumbobNode, state: lastPlumbobState)
        avatarRoot.position = SCNVector3(px, py, pz)
        avatarRoot.isHidden = (vMode != .onFoot)
        scene.rootNode.addChildNode(avatarRoot)

        playerCarNode.removeFromParentNode()
        playerCarNode = SmoothGeometryFactory.makeSportsCar(colorHex: config.autoHex)
        playerCarNode.position = SCNVector3(cx, groundHeight(x: cx, z: cz) + 0.1, cz)
        playerCarNode.eulerAngles.y = cyaw
        scene.rootNode.addChildNode(playerCarNode)

        SCNTransaction.commit()
    }

    @MainActor
    func rebuildCustomProps(props: [CustomWorldProp]) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0
        customPropsParent.childNodes.forEach { $0.removeFromParentNode() }
        colliderGrid.removeChunk(key: "custom_props", minX: -6500, maxX: 5000, minZ: -4000, maxZ: 7000)
        for p in props {
            if p.kind == "tower" {
                addSolidBuilding(to: customPropsParent, x: p.x, z: p.z, w: 18, h: 32, d: 18, wallMat: matTower, roofMat: nil, chunkKey: "custom_props")
            } else {
                addSolidBuilding(to: customPropsParent, x: p.x, z: p.z, w: 12, h: 6.5, d: 11, wallMat: matColonial, roofMat: matRoofTerra, chunkKey: "custom_props")
            }
        }
        SCNTransaction.commit()
    }

    @MainActor
    func callAndBoard(_ target: VehicleMode) {
        guard let store else { return }
        if target == .onFoot {
            exitVehicle()
            return
        }

        stateLock.lock()
        let px = livePlayerX, pz = livePlayerZ, py = playerY, pyaw = playerYaw
        stateLock.unlock()

        updateStreamedChunks(centerX: px, centerZ: pz)
        let clean = colliderGrid.resolveCircle(x: px, z: pz, feetY: py + 0.4, radius: 2.5)
        let baseH = max(0.25, groundHeight(x: clean.x, z: clean.z))

        stateLock.lock()
        switch target {
        case .seaplane:
            planeX = clean.x; planeZ = clean.z; planeY = baseH + 16.0; planeYaw = pyaw; planeSpeed = 44.0; planeRoll = 0
            playerY = planeY
        case .helicopter:
            heliX = clean.x; heliZ = clean.z; heliY = baseH + 14.0; heliYaw = pyaw; heliSpeed = 0
            playerY = heliY
        case .giantDrone:
            droneX = clean.x; droneZ = clean.z; droneY = baseH + 14.0; droneYaw = pyaw; droneSpeed = 0
            playerY = droneY
        case .car:
            carX = clean.x; carZ = clean.z; carYaw = pyaw; carSpeed = 0
            playerY = baseH
        case .onFoot:
            break
        }
        livePlayerX = clean.x
        livePlayerZ = clean.z
        vehicleModeCache = target
        stateLock.unlock()

        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0
        avatarRoot.isHidden = true
        SCNTransaction.commit()

        store.vehicleMode = target
        store.needs.diversion = min(100, store.needs.diversion + 10)
        syncStateFromStore()
    }

    @MainActor
    func exitVehicle() {
        guard let store, store.vehicleMode != .onFoot else { return }
        let mode = store.vehicleMode

        stateLock.lock()
        let vx: Float, vz: Float, vy: Float
        switch mode {
        case .seaplane:
            let sup = max(0.25, colliderGrid.getSupportY(x: planeX, z: planeZ, currentY: planeY, baseGroundY: groundHeight(x: planeX, z: planeZ)))
            planeY = sup; planeSpeed = 0; planeRoll = 0
            vx = planeX; vz = planeZ; vy = sup
        case .helicopter:
            let sup = max(0.25, colliderGrid.getSupportY(x: heliX, z: heliZ, currentY: heliY, baseGroundY: groundHeight(x: heliX, z: heliZ)))
            heliY = sup; heliSpeed = 0
            vx = heliX; vz = heliZ; vy = sup
        case .giantDrone:
            let sup = max(0.25, colliderGrid.getSupportY(x: droneX, z: droneZ, currentY: droneY, baseGroundY: groundHeight(x: droneX, z: droneZ)))
            droneY = sup; droneSpeed = 0
            vx = droneX; vz = droneZ; vy = sup
        case .car:
            carSpeed = 0
            vx = carX; vz = carZ; vy = max(0.25, groundHeight(x: carX, z: carZ))
        case .onFoot:
            stateLock.unlock()
            return
        }

        let cleanExit = colliderGrid.resolveCircle(x: vx + 3.4, z: vz, feetY: vy + 0.1, radius: 0.65)
        livePlayerX = cleanExit.x
        livePlayerZ = cleanExit.z
        playerY = max(0.05, colliderGrid.getSupportY(x: livePlayerX, z: livePlayerZ, currentY: vy + 0.5, baseGroundY: groundHeight(x: livePlayerX, z: livePlayerZ)))
        vehicleModeCache = .onFoot
        let newPX = livePlayerX, newPY = playerY, newPZ = livePlayerZ
        stateLock.unlock()

        climbInput = 0
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0
        avatarRoot.position = SCNVector3(newPX, newPY, newPZ)
        avatarRoot.isHidden = false
        SCNTransaction.commit()

        store.vehicleMode = .onFoot
        store.speedKmh = 0
        store.altitudeMeters = 0
        store.playerX = newPX
        store.playerZ = newPZ
        syncStateFromStore()
    }

    @MainActor
    func toggleEnterExitVehicle() {
        guard let store else { return }
        if store.vehicleMode != .onFoot {
            exitVehicle()
            return
        }
        stateLock.lock()
        let px = livePlayerX, pz = livePlayerZ
        let dPlane = hypot(planeX - px, planeZ - pz)
        let dHeli = hypot(heliX - px, heliZ - pz)
        let dDrone = hypot(droneX - px, droneZ - pz)
        let dCar = hypot(carX - px, carZ - pz)
        stateLock.unlock()

        if dPlane < 10.0 { callAndBoard(.seaplane) }
        else if dHeli < 9.0 { callAndBoard(.helicopter) }
        else if dDrone < 9.0 { callAndBoard(.giantDrone) }
        else if dCar < 8.5 { callAndBoard(.car) }
    }

    @MainActor
    func teleport(x: Float, z: Float, bringCar: Bool = false) {
        lastStreamedCenterChunk = (-9999, -9999)
        updateStreamedChunks(centerX: x, centerZ: z)
        let clean = colliderGrid.resolveCircle(x: x, z: z, feetY: groundHeight(x: x, z: z) + 0.2, radius: 1.4)
        let gy = max(0.25, groundHeight(x: clean.x, z: clean.z))

        stateLock.lock()
        livePlayerX = clean.x
        livePlayerZ = clean.z
        playerY = gy
        let mode = vehicleModeCache

        if bringCar && mode == .onFoot {
            let cleanCar = colliderGrid.resolveCircle(x: clean.x + 8.5, z: clean.z + 5.0, feetY: gy + 0.3, radius: 1.9)
            if groundHeight(x: cleanCar.x, z: cleanCar.z) > 0.4 {
                carX = cleanCar.x
                carZ = cleanCar.z
                carSpeed = 0
            }
        }

        switch mode {
        case .car:
            carX = clean.x; carZ = clean.z; carSpeed = 0
        case .seaplane:
            planeX = clean.x; planeZ = clean.z; planeY = gy + 38.0; planeSpeed = 42.0; playerY = planeY
        case .helicopter:
            heliX = clean.x; heliZ = clean.z; heliY = gy + 28.0; heliSpeed = 0; playerY = heliY
        case .giantDrone:
            droneX = clean.x; droneZ = clean.z; droneY = gy + 28.0; droneSpeed = 0; playerY = droneY
        case .onFoot:
            break
        }
        let cx = carX, cz = carZ
        stateLock.unlock()

        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0
        avatarRoot.position = SCNVector3(clean.x, gy, clean.z)
        playerCarNode.position = SCNVector3(cx, groundHeight(x: cx, z: cz) + 0.1, cz)
        SCNTransaction.commit()

        store?.playerX = clean.x
        store?.playerZ = clean.z
    }

    func placePropAtScreenTap(in scnView: SCNView, point: CGPoint) {
        stateLock.lock()
        let kind = placementKindCache
        if kind != nil { placementKindCache = nil }
        stateLock.unlock()
        guard let kind else { return }

        let hits = scnView.hitTest(point, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
        guard let hit = hits.first(where: { $0.node.name == "GroundPlane" }) else { return }
        let pos = hit.worldCoordinates
        Task { @MainActor [weak self] in
            guard let self, let store = self.store else { return }
            store.customProps.append(CustomWorldProp(kind: kind, x: pos.x, z: pos.z, customUSDZName: nil))
            store.activePlacementKind = nil
            store.saveToDisk()
            self.rebuildCustomProps(props: store.customProps)
        }
    }

    // MARK: - Loop de Simulación Física 1:1 (con Sub-stepping Anti-Tunneling y Cámara Anti-Clip)

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastFrameTime == 0 ? 0.016 : Float(min(0.05, time - lastFrameTime))
        lastFrameTime = time

        let ix = Float(joyInput.dx)
        let iz = Float(joyInput.dy)

        stateLock.lock()
        let mode = vehicleModeCache
        let fBonus = footBonusCache
        let dBonus = driveBonusCache
        let pBonus = pilotBonusCache
        let obj = objectiveCache

        planePropeller.eulerAngles.z += (mode == .seaplane ? 32.0 : 3.0) * dt
        let heliSpin: Float = (mode == .helicopter ? 24.0 : 3.2) * dt
        heliMainRotor.eulerAngles.y += heliSpin
        heliTailRotor.eulerAngles.x += heliSpin * 1.4
        let droneSpin: Float = (mode == .giantDrone ? 26.0 : 4.2) * dt
        for r in droneRotors { r.eulerAngles.y += droneSpin }

        switch mode {
        case .seaplane:
            let maxSpd: Float = (boostActive ? 135.0 : 92.0) * pBonus
            if -iz > 0.08 { planeSpeed = min(maxSpd, planeSpeed + 38.0 * dt) }
            else if -iz < -0.08 { planeSpeed = max(0, planeSpeed - 34.0 * dt) }
            else if planeY > max(0.6, groundHeight(x: planeX, z: planeZ)) + 1.5 { planeSpeed = max(34.0, planeSpeed * 0.996) }
            else { planeSpeed *= pow(0.45, dt) }

            planeYaw -= ix * 1.35 * dt
            planeRoll += ((-ix * 0.42) - planeRoll) * min(1.0, 6.0 * dt)

            let stepDist = abs(planeSpeed) * dt
            let subSteps = max(1, min(5, Int(ceil(stepDist / 1.8))))
            let subDt = dt / Float(subSteps)
            for _ in 0..<subSteps {
                let rawX = max(-6200, min(4600, planeX + sin(planeYaw) * planeSpeed * subDt))
                let rawZ = max(-3600, min(6500, planeZ + cos(planeYaw) * planeSpeed * subDt))
                let clean = colliderGrid.resolveCircle(x: rawX, z: rawZ, feetY: planeY, radius: 4.2, height: 3.4)
                planeX = clean.x; planeZ = clean.z
            }

            let waterOrLandBase = max(0.25, groundHeight(x: planeX, z: planeZ))
            let supY = colliderGrid.getSupportY(x: planeX, z: planeZ, currentY: planeY, baseGroundY: waterOrLandBase)
            let lift: Float = (planeSpeed > 26 && climbInput >= 0) ? climbInput * 26.0 : (climbInput * 24.0 - (planeSpeed < 20 && planeY > supY + 0.5 ? 9.0 : 0.0))
            planeY = max(supY + 0.25, min(680.0, planeY + lift * dt))
            if planeY <= supY + 0.35 { planeRoll *= 0.8 }

            planeNode.position = SCNVector3(planeX, planeY, planeZ)
            planeNode.eulerAngles = SCNVector3(0, planeYaw, planeRoll)
            livePlayerX = planeX; playerY = planeY; livePlayerZ = planeZ; playerYaw = planeYaw

        case .helicopter, .giantDrone:
            let baseSpd: Float = (mode == .helicopter ? 82.0 : 68.0) * pBonus * (boostActive ? 1.45 : 1.0)
            let mag = hypot(ix, iz)
            var curX = mode == .helicopter ? heliX : droneX
            var curY = mode == .helicopter ? heliY : droneY
            var curZ = mode == .helicopter ? heliZ : droneZ
            var curYaw = mode == .helicopter ? heliYaw : droneYaw
            var curSpd = mode == .helicopter ? heliSpeed : droneSpeed

            if mag > 0.08 {
                let nx = ix / mag, nz = iz / mag
                let wx = nx * cos(camYaw) + nz * sin(camYaw)
                let wz = -nx * sin(camYaw) + nz * cos(camYaw)
                let stepDist = baseSpd * dt
                let subSteps = max(1, min(4, Int(ceil(stepDist / 1.8))))
                let subDt = dt / Float(subSteps)
                for _ in 0..<subSteps {
                    let rawX = max(-6200, min(4600, curX + wx * baseSpd * subDt))
                    let rawZ = max(-3600, min(6500, curZ + wz * baseSpd * subDt))
                    let clean = colliderGrid.resolveCircle(x: rawX, z: rawZ, feetY: curY, radius: 3.2, height: 3.4)
                    curX = clean.x; curZ = clean.z
                }
                curYaw = atan2(wx, wz)
                curSpd = baseSpd * mag
            } else {
                curSpd *= 0.88
            }

            let baseGround = max(0.3, groundHeight(x: curX, z: curZ))
            let supY = colliderGrid.getSupportY(x: curX, z: curZ, currentY: curY, baseGroundY: baseGround)
            curY = max(supY + 0.25, min(680.0, curY + climbInput * 32.0 * dt))
            let hover = sin(Float(time) * 4.2) * 0.12

            if mode == .helicopter {
                heliX = curX; heliY = curY; heliZ = curZ; heliYaw = curYaw; heliSpeed = curSpd
                heliNode.position = SCNVector3(curX, curY + hover, curZ)
                heliNode.eulerAngles.y = curYaw
            } else {
                droneX = curX; droneY = curY; droneZ = curZ; droneYaw = curYaw; droneSpeed = curSpd
                droneNode.position = SCNVector3(curX, curY + hover, curZ)
                droneNode.eulerAngles.y = curYaw
            }
            livePlayerX = curX; playerY = curY; livePlayerZ = curZ; playerYaw = curYaw

        case .car:
            let maxSpd: Float = (boostActive ? 54.0 : 38.0) * dBonus
            if -iz > 0.08 { carSpeed = min(maxSpd, carSpeed + 26.0 * dt) }
            else if -iz < -0.08 { carSpeed = max(-14.0, carSpeed - 24.0 * dt) }
            else { carSpeed *= pow(0.24, dt) }
            if abs(carSpeed) > 0.4 { carYaw -= ix * 2.0 * dt * (carSpeed >= 0 ? 1 : -1) }

            let stepDist = abs(carSpeed) * dt
            let subSteps = max(1, min(4, Int(ceil(stepDist / 1.4))))
            let subDt = dt / Float(subSteps)
            for _ in 0..<subSteps {
                let nextX = max(-6150, min(4500, carX + sin(carYaw) * carSpeed * subDt))
                let nextZ = max(-3550, min(6450, carZ + cos(carYaw) * carSpeed * subDt))
                if groundHeight(x: nextX, z: nextZ) > 0.35 || landSignedDist(x: nextX, z: nextZ) > landSignedDist(x: carX, z: carZ) {
                    let gyNext = max(0.3, groundHeight(x: nextX, z: nextZ))
                    let clean = colliderGrid.resolveCircle(x: nextX, z: nextZ, feetY: gyNext, radius: 1.75, height: 1.8)
                    if hypot(clean.x - nextX, clean.z - nextZ) > 0.14 { carSpeed *= 0.72 }
                    carX = clean.x; carZ = clean.z
                } else {
                    carSpeed *= -0.3
                    break
                }
            }
            let gy = max(0.25, groundHeight(x: carX, z: carZ))
            playerCarNode.position = SCNVector3(carX, gy + 0.1, carZ)
            playerCarNode.eulerAngles.y = carYaw
            livePlayerX = carX; playerY = gy; livePlayerZ = carZ; playerYaw = carYaw

        case .onFoot:
            let inWater = groundHeight(x: livePlayerX, z: livePlayerZ) <= 0.15
            let spd: Float = (inWater ? 4.2 : (boostActive ? 13.5 : 7.2)) * fBonus
            let mag = hypot(ix, iz)
            if mag > 0.08 {
                let nx = ix / mag, nz = iz / mag
                let wx = nx * cos(camYaw) + nz * sin(camYaw)
                let wz = -nx * sin(camYaw) + nz * cos(camYaw)
                let nextX = max(-6150, min(4500, livePlayerX + wx * spd * dt))
                let nextZ = max(-3550, min(6450, livePlayerZ + wz * spd * dt))
                // Permite caminar en tierra o nadar de vuelta hacia la orilla si bajó del Hidroavión en la bahía
                if groundHeight(x: nextX, z: nextZ) > 0.15 || landSignedDist(x: nextX, z: nextZ) >= landSignedDist(x: livePlayerX, z: livePlayerZ) - 0.5 {
                    let clean = colliderGrid.resolveCircle(x: nextX, z: nextZ, feetY: playerY + 0.1, radius: 0.52, height: 1.85)
                    livePlayerX = clean.x
                    livePlayerZ = clean.z
                }
                playerYaw = atan2(wx, wz)
                walkCycle += dt * (boostActive ? 13.0 : 8.5)
                let swing = sin(walkCycle) * 0.55
                leftLeg.eulerAngles.x = swing; rightLeg.eulerAngles.x = -swing
                leftArm.eulerAngles.x = -swing * 0.8; rightArm.eulerAngles.x = swing * 0.8
            } else {
                leftLeg.eulerAngles.x = 0; rightLeg.eulerAngles.x = 0
                leftArm.eulerAngles.x = 0; rightArm.eulerAngles.x = 0
            }
            let baseG = max(-0.25, groundHeight(x: livePlayerX, z: livePlayerZ))
            playerY = colliderGrid.getSupportY(x: livePlayerX, z: livePlayerZ, currentY: playerY + 0.35, baseGroundY: baseG)
            avatarRoot.position = SCNVector3(livePlayerX, playerY, livePlayerZ)
            avatarRoot.eulerAngles.y = playerYaw
        }

        let snapPX = livePlayerX, snapPY = playerY, snapPZ = livePlayerZ
        let snapSpeed: Int
        switch mode {
        case .seaplane: snapSpeed = Int(abs(planeSpeed) * 3.6)
        case .helicopter: snapSpeed = Int(abs(heliSpeed) * 3.6)
        case .giantDrone: snapSpeed = Int(abs(droneSpeed) * 3.6)
        case .car: snapSpeed = Int(abs(carSpeed) * 3.6)
        case .onFoot: snapSpeed = 0
        }
        let dPlane = hypot(planeX - snapPX, planeZ - snapPZ)
        let dHeli = hypot(heliX - snapPX, heliZ - snapPZ)
        let dDrone = hypot(droneX - snapPX, droneZ - snapPZ)
        let dCar = hypot(carX - snapPX, carZ - snapPZ)
        stateLock.unlock()

        for i in trafficNodes.indices {
            trafficNodes[i].zPos += trafficNodes[i].dir * trafficNodes[i].speed * dt
            if trafficNodes[i].zPos > 5600 { trafficNodes[i].zPos = -3000 }
            if trafficNodes[i].zPos < -3000 { trafficNodes[i].zPos = 5600 }
            let tz = trafficNodes[i].zPos
            let tx: Float
            if trafficNodes[i].onRuta5 {
                let t = smoothstep(2900, 5550, tz)
                let rx: Float = 1480 * (1 - t) + (-4350) * t
                tx = rx + (trafficNodes[i].dir > 0 ? -5.5 : 5.5)
            } else {
                tx = mainCoastX(tz) + 105 + (trafficNodes[i].dir > 0 ? -2.8 : 2.8)
            }
            let ty = groundHeight(x: tx, z: tz)
            trafficNodes[i].node.position = SCNVector3(tx, ty + 0.12, tz)
            trafficNodes[i].node.eulerAngles.y = trafficNodes[i].dir > 0 ? 0 : .pi
        }

        let targetDist: Float
        if mode.isAircraft { targetDist = max(19.0, camDist * 2.1) }
        else if mode == .car { targetDist = camDist + Float(snapSpeed) * 0.03 + 2.8 }
        else { targetDist = camDist }

        let shoulderOff: Float = (mode == .onFoot) ? 0.58 : 0.0
        let aimX = snapPX + cos(camYaw) * shoulderOff
        let aimZ = snapPZ - sin(camYaw) * shoulderOff
        let targetVec = SCNVector3(aimX, snapPY + 1.65, aimZ)
        let desiredVec = SCNVector3(
            aimX + sin(camYaw) * cos(camPitch) * targetDist,
            max(snapPY + 1.5, snapPY + 2.1 + sin(camPitch) * targetDist),
            aimZ + cos(camYaw) * cos(camPitch) * targetDist
        )
        let camGroundY = max(0.0, groundHeight(x: desiredVec.x, z: desiredVec.z))
        let safeEye = (mode.isAircraft && snapPY > 140)
            ? SCNVector3(desiredVec.x, max(camGroundY + 1.5, desiredVec.y), desiredVec.z)
            : colliderGrid.resolveCameraEye(target: targetVec, desired: desiredVec, minGroundY: camGroundY)
        cameraNode.position = safeEye
        cameraNode.look(at: targetVec)

        missionBeaconNode.isHidden = !obj.showBeacon
        if obj.showBeacon {
            missionBeaconNode.position = SCNVector3(obj.x, groundHeight(x: obj.x, z: obj.z) + 0.15, obj.z)
        }

        if time - lastNeedTickTime > 4.0 {
            lastNeedTickTime = time
            Task { @MainActor [weak self] in
                guard let self, let store = self.store else { return }
                store.tickNeedsDecay()
                self.syncStateFromStore()
            }
        }

        if time - lastHudSyncTime > 0.14 {
            lastHudSyncTime = time
            let gy = max(0, groundHeight(x: snapPX, z: snapPZ))
            let altM = Int(max(0, round(snapPY - gy)))

            let nearVeh: VehicleMode?
            if mode != .onFoot { nearVeh = nil }
            else if dPlane < 10.0 { nearVeh = .seaplane }
            else if dHeli < 9.0 { nearVeh = .helicopter }
            else if dDrone < 9.0 { nearVeh = .giantDrone }
            else if dCar < 8.5 { nearVeh = .car }
            else { nearVeh = nil }

            var closestNPC: WorldNPC? = nil
            var bestD: Float = 13.0
            for n in WorldNPC.all {
                let d = hypot(n.x - snapPX, n.z - snapPZ)
                if d < bestD { bestD = d; closestNPC = n }
            }

            let zone = districtNameAt(x: snapPX, z: snapPZ)
            let distObj = Int(round(hypot(obj.x - snapPX, obj.z - snapPZ)))
            let shouldAutoSave = (time - lastAutoSaveTime > 12.0)
            if shouldAutoSave { lastAutoSaveTime = time }

            Task { @MainActor [weak self] in
                guard let self, let store = self.store else { return }
                self.updateStreamedChunks(centerX: snapPX, centerZ: snapPZ)
                if store.speedKmh != snapSpeed { store.speedKmh = snapSpeed }
                if store.altitudeMeters != altM { store.altitudeMeters = altM }
                if store.nearVehicleKind != nearVeh { store.nearVehicleKind = nearVeh }
                if store.nearbyNPC != closestNPC { store.nearbyNPC = closestNPC }
                if store.currentZone != zone { store.currentZone = zone }
                if store.distanceToObjectiveMeters != distObj { store.distanceToObjectiveMeters = distObj }
                if hypot(store.playerX - snapPX, store.playerZ - snapPZ) > 3.0 {
                    store.playerX = snapPX
                    store.playerZ = snapPZ
                }
                if shouldAutoSave {
                    store.playerX = snapPX
                    store.playerZ = snapPZ
                    store.saveToDisk()
                }
                self.syncStateFromStore()
            }
        }
    }
}
