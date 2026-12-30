import SceneKit
import UIKit

/// Controlador principal de la escena 3D en Metal/SceneKit con iluminación HDR,
/// sombras reales, autos manejables, tráfico IA, cámara orbital 360° y editor 3D táctil.
final class CitySceneController: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let sunLightNode = SCNNode()
    private let ambientLightNode = SCNNode()

    private var avatarRoot = SCNNode()
    private var leftLeg = SCNNode(), rightLeg = SCNNode(), leftArm = SCNNode(), rightArm = SCNNode()
    private var playerCarNode = SCNNode()
    private var harborCarNode = SCNNode()
    private var trafficNodes: [(node: SCNNode, zAxis: Bool, dir: Float, speed: Float)] = []
    private var missionBeaconNode = SCNNode()
    private var customPropsParent = SCNNode()

    weak var store: GameWorldStore?
    var joyInput = CGVector.zero
    var boostActive = false
    var camYaw: Float = 0.25
    var camPitch: Float = 0.34
    var camDist: Float = 13.5

    // Caché thread-safe para el hilo de render de SceneKit (evita acceso directo a @MainActor)
    private var isDrivingCache = false
    private var stepTargetCache: (x: Float, z: Float, isDialogue: Bool)? = nil
    private var placementKindCache: String? = nil

    private var playerX: Float = -4.5
    private var playerZ: Float = -38.0
    private var playerYaw: Float = 0
    private var walkCycle: Float = 0

    private var carX: Float = -4.0, carZ: Float = -31.0, carYaw: Float = 0, carSpeed: Float = 0
    private var lastFrameTime: TimeInterval = 0
    private var lastHudSyncTime: TimeInterval = 0

    override init() {
        super.init()
        setupCameraAndHDR()
        setupLighting()
        buildWorldBase()
        buildMissionBeacon()
        scene.rootNode.addChildNode(customPropsParent)
    }

    @MainActor
    func attach(store: GameWorldStore) {
        self.store = store
        syncStateFromStore()
        rebuildAvatar(config: store.avatar)
        rebuildCustomProps(props: store.customProps)
        applyTimeOfDay(store.timeOfDay)
    }

    @MainActor
    func syncStateFromStore() {
        guard let store else { return }
        isDrivingCache = store.isDriving
        placementKindCache = store.activePlacementKind
        if let st = store.activeStep {
            stepTargetCache = (st.x, st.z, st.isDialogue)
        } else {
            stepTargetCache = nil
        }
    }

    private func setupCameraAndHDR() {
        let cam = SCNCamera()
        cam.fieldOfView = 58
        cam.zNear = 0.4
        cam.zFar = 360
        cam.wantsHDR = true
        cam.bloomIntensity = 0.65
        cam.bloomThreshold = 0.92
        cam.bloomBlurRadius = 7.0
        cam.wantsExposureAdaptation = true
        cam.screenSpaceAmbientOcclusionIntensity = 0.55
        cam.screenSpaceAmbientOcclusionRadius = 1.8
        cam.contrast = 0.12
        cam.saturation = 1.12
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)
    }

    private func setupLighting() {
        let sun = SCNLight()
        sun.type = .directional
        sun.castsShadow = true
        sun.shadowRadius = 4.0
        sun.shadowMapSize = CGSize(width: 2048, height: 2048)
        sun.shadowSampleCount = 8
        sun.automaticallyAdjustsShadowProjection = true
        sun.maximumShadowDistance = 120
        sunLightNode.light = sun
        sunLightNode.eulerAngles = SCNVector3(-0.62, -0.78, 0)
        scene.rootNode.addChildNode(sunLightNode)

        let amb = SCNLight()
        amb.type = .ambient
        ambientLightNode.light = amb
        scene.rootNode.addChildNode(ambientLightNode)
    }

    func applyTimeOfDay(_ mode: TimeOfDayMode) {
        switch mode {
        case .sunset:
            let bg = UIColor(red: 0.78, green: 0.46, blue: 0.30, alpha: 1)
            scene.background.contents = bg
            scene.lightingEnvironment.contents = bg
            scene.lightingEnvironment.intensity = 1.3
            scene.fogColor = UIColor(red: 0.42, green: 0.30, blue: 0.34, alpha: 1)
            scene.fogStartDistance = 65
            scene.fogEndDistance = 240
            sunLightNode.light?.color = UIColor(red: 1.0, green: 0.74, blue: 0.42, alpha: 1)
            sunLightNode.light?.intensity = 1550
            ambientLightNode.light?.color = UIColor(red: 0.35, green: 0.32, blue: 0.48, alpha: 1)
            ambientLightNode.light?.intensity = 420
        case .day:
            let bg = UIColor(red: 0.46, green: 0.72, blue: 0.94, alpha: 1)
            scene.background.contents = bg
            scene.lightingEnvironment.contents = bg
            scene.lightingEnvironment.intensity = 1.6
            scene.fogColor = UIColor(red: 0.65, green: 0.80, blue: 0.92, alpha: 1)
            scene.fogStartDistance = 90
            scene.fogEndDistance = 290
            sunLightNode.light?.color = UIColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1)
            sunLightNode.light?.intensity = 1850
            ambientLightNode.light?.color = UIColor(red: 0.65, green: 0.78, blue: 0.90, alpha: 1)
            ambientLightNode.light?.intensity = 620
        case .night:
            let bg = UIColor(red: 0.03, green: 0.06, blue: 0.14, alpha: 1)
            scene.background.contents = bg
            scene.lightingEnvironment.contents = bg
            scene.lightingEnvironment.intensity = 0.65
            scene.fogColor = bg
            scene.fogStartDistance = 50
            scene.fogEndDistance = 195
            sunLightNode.light?.color = UIColor(red: 0.48, green: 0.62, blue: 0.92, alpha: 1)
            sunLightNode.light?.intensity = 620
            ambientLightNode.light?.color = UIColor(red: 0.14, green: 0.20, blue: 0.34, alpha: 1)
            ambientLightNode.light?.intensity = 280
        }
    }

    private func buildWorldBase() {
        let oceanGeo = SCNPlane(width: 240, height: 260)
        oceanGeo.firstMaterial = PBRMaterialFactory.pacificOcean()
        let ocean = SCNNode(geometry: oceanGeo)
        ocean.eulerAngles.x = -.pi / 2
        ocean.position = SCNVector3(-118, 0.0, 10)
        scene.rootNode.addChildNode(ocean)

        let beachGeo = SCNBox(width: 22, height: 0.6, length: 240, chamferRadius: 0.15)
        beachGeo.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.80, green: 0.72, blue: 0.56, alpha: 1), roughness: 0.92)
        let beach = SCNNode(geometry: beachGeo)
        beach.position = SCNVector3(-16, 0.15, 10)
        scene.rootNode.addChildNode(beach)

        let landGeo = SCNBox(width: 190, height: 0.8, length: 240, chamferRadius: 0.1)
        landGeo.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.24, green: 0.28, blue: 0.30, alpha: 1), roughness: 0.88)
        let land = SCNNode(geometry: landGeo)
        land.name = "GroundPlane"
        land.position = SCNVector3(88, 0.15, 10)
        scene.rootNode.addChildNode(land)

        let roadMat = PBRMaterialFactory.asphaltRoad()
        roadMat.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 22, 1)
        let avMar = SCNNode(geometry: SCNBox(width: 8.5, height: 0.12, length: 170, chamferRadius: 0.02))
        avMar.geometry?.firstMaterial = roadMat
        avMar.position = SCNVector3(-4, 0.58, 8)
        scene.rootNode.addChildNode(avMar)

        let avAguirreMat = PBRMaterialFactory.asphaltRoad()
        avAguirreMat.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 14, 1)
        let avAguirre = SCNNode(geometry: SCNBox(width: 8.0, height: 0.13, length: 120, chamferRadius: 0.02))
        avAguirre.geometry?.firstMaterial = avAguirreMat
        avAguirre.eulerAngles.y = .pi / 2
        avAguirre.position = SCNVector3(54, 0.59, -42)
        scene.rootNode.addChildNode(avAguirre)

        let faro = SmoothGeometryFactory.makeFaroMonumental()
        faro.position = SCNVector3(-10, 0.5, -42)
        scene.rootNode.addChildNode(faro)

        let cruz = SmoothGeometryFactory.makeCruzDelMilenio()
        cruz.position = SCNVector3(-15, 0.5, 60)
        scene.rootNode.addChildNode(cruz)

        let towerMat = PBRMaterialFactory.modernCoastalFacade()
        let towers: [(Float, Float, CGFloat)] = [(4, -56, 15), (4, -26, 19), (5, -2, 14), (6, 16, 17)]
        for (tx, tz, h) in towers {
            let t = SCNNode(geometry: SCNBox(width: 7.2, height: h, length: 7.2, chamferRadius: 0.25))
            t.geometry?.firstMaterial = towerMat
            t.position = SCNVector3(tx, Float(h / 2) + 0.5, tz)
            scene.rootNode.addChildNode(t)
        }

        let lime = PBRMaterialFactory.colonialLimestone()
        let roof = PBRMaterialFactory.mattePBR(UIColor(red: 0.65, green: 0.28, blue: 0.19, alpha: 1))
        let colonials: [(Float, Float)] = [(46, -54), (58, -42), (38, -24), (24, -30), (54, -58)]
        for (hx, hz) in colonials {
            let b = SCNNode(geometry: SCNBox(width: 9.5, height: 6.2, length: 8.5, chamferRadius: 0.18))
            b.geometry?.firstMaterial = lime
            b.position = SCNVector3(hx, 3.6, hz)
            let r = SCNNode(geometry: SCNBox(width: 10.2, height: 0.7, length: 9.2, chamferRadius: 0.15))
            r.geometry?.firstMaterial = roof
            r.position = SCNVector3(hx, 7.0, hz)
            scene.rootNode.addChildNode(b)
            scene.rootNode.addChildNode(r)
        }

        playerCarNode = SmoothGeometryFactory.makeSportsCar(colorHex: "#C92A2A")
        playerCarNode.position = SCNVector3(carX, 0.62, carZ)
        scene.rootNode.addChildNode(playerCarNode)

        harborCarNode = SmoothGeometryFactory.makeSportsCar(colorHex: "#197D85")
        harborCarNode.position = SCNVector3(6, 0.62, 50)
        scene.rootNode.addChildNode(harborCarNode)

        for (i, zStart) in stride(from: Float(-60), through: 45, by: 26).enumerated() {
            let dir: Float = i % 2 == 0 ? 1 : -1
            let laneX: Float = dir > 0 ? -5.8 : -2.2
            let tCar = SmoothGeometryFactory.makeSportsCar(colorHex: i % 2 == 0 ? "#1F2329" : "#D4DBE2")
            tCar.position = SCNVector3(laneX, 0.62, zStart)
            tCar.eulerAngles.y = dir > 0 ? 0 : .pi
            scene.rootNode.addChildNode(tCar)
            trafficNodes.append((tCar, true, dir, Float(11 + (i % 3) * 3)))
        }
    }

    private func buildMissionBeacon() {
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 2.6, pipeRadius: 0.16))
        ring.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.80, blue: 0.30, alpha: 1), intensity: 1.8)
        let pillar = SCNNode(geometry: SCNCylinder(radius: 0.25, height: 18))
        pillar.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.82, blue: 0.34, alpha: 0.45), intensity: 1.2)
        pillar.geometry?.firstMaterial?.transparency = 0.35
        pillar.position = SCNVector3(0, 9, 0)
        missionBeaconNode.addChildNode(ring)
        missionBeaconNode.addChildNode(pillar)
        scene.rootNode.addChildNode(missionBeaconNode)
    }

    func rebuildAvatar(config: AvatarConfig) {
        avatarRoot.removeFromParentNode()
        let built = SmoothGeometryFactory.makeSmoothAvatar(config: config)
        avatarRoot = built.root
        leftLeg = built.leftLeg; rightLeg = built.rightLeg
        leftArm = built.leftArm; rightArm = built.rightArm
        avatarRoot.position = SCNVector3(playerX, 0.55, playerZ)
        avatarRoot.isHidden = isDrivingCache
        scene.rootNode.addChildNode(avatarRoot)

        playerCarNode.removeFromParentNode()
        playerCarNode = SmoothGeometryFactory.makeSportsCar(colorHex: config.autoHex)
        playerCarNode.position = SCNVector3(carX, 0.62, carZ)
        playerCarNode.eulerAngles.y = carYaw
        scene.rootNode.addChildNode(playerCarNode)
    }

    func rebuildCustomProps(props: [CustomWorldProp]) {
        customPropsParent.childNodes.forEach { $0.removeFromParentNode() }
        for p in props {
            let node: SCNNode
            if let usdz = p.customUSDZName, let loaded = SmoothGeometryFactory.loadUSDZIfPresent(named: usdz, targetHeight: 6.0) {
                node = loaded
            } else if p.kind == "tower" {
                let b = SCNBox(width: 7, height: 16, length: 7, chamferRadius: 0.25)
                b.firstMaterial = PBRMaterialFactory.modernCoastalFacade()
                node = SCNNode(geometry: b)
                node.position.y = 8.5
            } else {
                let b = SCNBox(width: 6.5, height: 5.0, length: 6.0, chamferRadius: 0.2)
                b.firstMaterial = PBRMaterialFactory.colonialLimestone()
                node = SCNNode(geometry: b)
                node.position.y = 3.0
            }
            node.position.x = p.x
            node.position.z = p.z
            customPropsParent.addChildNode(node)
        }
    }

    @MainActor
    func toggleEnterExitVehicle() {
        guard let store else { return }
        if store.isDriving {
            store.isDriving = false
            isDrivingCache = false
            avatarRoot.isHidden = false
            playerX = carX + cos(carYaw) * 2.4
            playerZ = carZ - sin(carYaw) * 2.4
            store.speedKmh = 0
        } else if hypot(carX - playerX, carZ - playerZ) < 6.5 {
            store.isDriving = true
            isDrivingCache = true
            avatarRoot.isHidden = true
        }
    }

    @MainActor
    func teleport(x: Float, z: Float) {
        playerX = x; playerZ = z
        if isDrivingCache {
            carX = x; carZ = z; carSpeed = 0
        }
    }

    func placePropAtScreenTap(in scnView: SCNView, point: CGPoint) {
        guard let kind = placementKindCache else { return }
        let hits = scnView.hitTest(point, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
        guard let hit = hits.first(where: { $0.node.name == "GroundPlane" }) else { return }
        let pos = hit.worldCoordinates
        placementKindCache = nil
        Task { @MainActor [weak self] in
            guard let self, let store = self.store else { return }
            store.customProps.append(CustomWorldProp(kind: kind, x: pos.x, z: pos.z, customUSDZName: nil))
            store.activePlacementKind = nil
            store.saveToDisk()
            self.rebuildCustomProps(props: store.customProps)
        }
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastFrameTime == 0 ? 0.016 : Float(min(0.05, time - lastFrameTime))
        lastFrameTime = time

        let ix = Float(joyInput.dx)
        let iz = Float(joyInput.dy)
        let driving = isDrivingCache

        if driving {
            let maxSpd: Float = boostActive ? 42 : 30
            if -iz > 0.08 { carSpeed = min(maxSpd, carSpeed + 22 * dt) }
            else if -iz < -0.08 { carSpeed = max(-10, carSpeed - 20 * dt) }
            else { carSpeed *= pow(0.22, dt) }
            if abs(carSpeed) > 0.4 { carYaw -= ix * 2.1 * dt * (carSpeed >= 0 ? 1 : -1) }
            carX = max(-18, min(115, carX + sin(carYaw) * carSpeed * dt))
            carZ = max(-72, min(92, carZ + cos(carYaw) * carSpeed * dt))
            playerCarNode.position = SCNVector3(carX, 0.62, carZ)
            playerCarNode.eulerAngles.y = carYaw
            playerX = carX; playerZ = carZ; playerYaw = carYaw
        } else {
            let spd: Float = boostActive ? 16 : 10
            let mag = hypot(ix, iz)
            if mag > 0.08 {
                let nx = ix / mag, nz = iz / mag
                let wx = nx * cos(camYaw) + nz * sin(camYaw)
                let wz = -nx * sin(camYaw) + nz * cos(camYaw)
                playerX = max(-18, min(115, playerX + wx * spd * dt))
                playerZ = max(-72, min(92, playerZ + wz * spd * dt))
                playerYaw = atan2(wx, wz)
                walkCycle += dt * (boostActive ? 12 : 8.5)
                let swing = sin(walkCycle) * 0.55
                leftLeg.eulerAngles.x = swing; rightLeg.eulerAngles.x = -swing
                leftArm.eulerAngles.x = -swing * 0.8; rightArm.eulerAngles.x = swing * 0.8
            } else {
                leftLeg.eulerAngles.x = 0; rightLeg.eulerAngles.x = 0
                leftArm.eulerAngles.x = 0; rightArm.eulerAngles.x = 0
            }
            avatarRoot.position = SCNVector3(playerX, 0.55, playerZ)
            avatarRoot.eulerAngles.y = playerYaw
        }

        for i in trafficNodes.indices {
            var pos = trafficNodes[i].node.position
            pos.z += trafficNodes[i].dir * trafficNodes[i].speed * dt
            if pos.z > 65 { pos.z = -68 }
            if pos.z < -68 { pos.z = 65 }
            trafficNodes[i].node.position = pos
        }

        let targetDist = driving ? camDist + abs(carSpeed) * 0.14 : camDist
        let ex = playerX + sin(camYaw) * cos(camPitch) * targetDist
        let ey = 2.6 + sin(camPitch) * targetDist
        let ez = playerZ + cos(camYaw) * cos(camPitch) * targetDist
        cameraNode.position = SCNVector3(ex, ey, ez)
        cameraNode.look(at: SCNVector3(playerX, 2.0, playerZ))

        if let st = stepTargetCache {
            missionBeaconNode.position = SCNVector3(st.x, 0.65, st.z)
        }

        // Sincronizar HUD SwiftUI ~10 veces/seg sin saturar MainActor
        if time - lastHudSyncTime > 0.1 {
            lastHudSyncTime = time
            let kmh = driving ? Int(abs(carSpeed) * 3.2) : 0
            let nearCar = !driving && hypot(carX - playerX, carZ - playerZ) < 6.5
            let px = playerX, pz = playerZ
            let zone = px > 84 ? "Valle del Elqui" : (pz > 16 ? "Barrio Inglés · Coquimbo" : (px < 8 ? "Avenida del Mar · La Serena" : "Centro Histórico · La Serena"))
            let stepSnap = stepTargetCache
            Task { @MainActor [weak self] in
                guard let self, let store = self.store else { return }
                store.speedKmh = kmh
                store.nearVehicleName = nearCar ? "Deportivo Costero" : nil
                store.currentZone = zone
                if let st = stepSnap {
                    let dist = hypot(st.x - px, st.z - pz)
                    store.canInteractMission = dist < 8.5
                    if !st.isDialogue && dist < 5.0 {
                        store.advanceActiveMission()
                    }
                }
                self.syncStateFromStore()
            }
        }
    }
}
