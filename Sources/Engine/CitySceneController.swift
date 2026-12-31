import SceneKit
import UIKit

/// Controlador principal de la escena 3D en Metal/SceneKit con iluminación HDR,
/// barrios reales (Av. del Mar, Pampa Baja, Vista Hermosa, Centro, Coquimbo),
/// Helicóptero, Drone Gigante volables, Plumbob estilo Los Sims y cámara GTA V.
final class CitySceneController: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let sunLightNode = SCNNode()
    private let ambientLightNode = SCNNode()

    private var avatarRoot = SCNNode()
    private var leftLeg = SCNNode(), rightLeg = SCNNode(), leftArm = SCNNode(), rightArm = SCNNode()
    private var plumbobNode = SCNNode()

    private var playerCarNode = SCNNode()
    private var heliNode = SCNNode()
    private var heliMainRotor = SCNNode()
    private var heliTailRotor = SCNNode()
    private var droneNode = SCNNode()
    private var droneRotors: [SCNNode] = []

    private var trafficNodes: [(node: SCNNode, dir: Float, speed: Float)] = []
    private var missionBeaconNode = SCNNode()
    private var customPropsParent = SCNNode()

    weak var store: GameWorldStore?
    var joyInput = CGVector.zero
    var climbInput: Float = 0 // +1 subir, -1 bajar en helicóptero / drone gigante
    var boostActive = false
    var camYaw: Float = 0.22
    var camPitch: Float = 0.24
    var camDist: Float = 9.2

    // Caché thread-safe para el hilo de render de SceneKit
    private var vehicleModeCache: VehicleMode = .onFoot
    private var stepTargetCache: (x: Float, z: Float, isDialogue: Bool)? = nil
    private var placementKindCache: String? = nil
    private var pilotBonusCache: Float = 1.0
    private var lastPlumbobState: Int = 2

    private var playerX: Float = -4.5
    private var playerY: Float = 0.55
    private var playerZ: Float = -38.0
    private var playerYaw: Float = 0
    private var walkCycle: Float = 0

    private var carX: Float = -4.0, carZ: Float = -31.0, carYaw: Float = 0, carSpeed: Float = 0
    private var heliX: Float = -10.0, heliY: Float = 0.65, heliZ: Float = -50.0, heliYaw: Float = 0.4, heliSpeed: Float = 0
    private var droneX: Float = -3.0, droneY: Float = 0.65, droneZ: Float = -46.0, droneYaw: Float = 0.2, droneSpeed: Float = 0

    private var lastFrameTime: TimeInterval = 0
    private var lastHudSyncTime: TimeInterval = 0
    private var lastNeedTickTime: TimeInterval = 0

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
        vehicleModeCache = store.vehicleMode
        placementKindCache = store.activePlacementKind
        pilotBonusCache = store.avatar.presetId == "valentina" ? 1.2 : 1.0
        let pbState = store.needs.plumbobState
        if pbState != lastPlumbobState {
            lastPlumbobState = pbState
            SmoothGeometryFactory.updatePlumbobColor(plumbobNode, state: pbState)
        }
        if let st = store.activeStep {
            stepTargetCache = (st.x, st.z, st.isDialogue)
        } else {
            stepTargetCache = nil
        }
    }

    private func groundHeight(x: Float, z: Float) -> Float {
        var y: Float = 0.55
        // Terraza elevada de Vista Hermosa (este de Pampa Baja)
        let dxv = x - 66.0, dzv = z - 4.0
        y += 3.8 * exp(-(dxv * dxv / 240.0 + dzv * dzv / 320.0))
        return y
    }

    private func setupCameraAndHDR() {
        let cam = SCNCamera()
        cam.fieldOfView = 58
        cam.zNear = 0.35
        cam.zFar = 380
        cam.wantsHDR = true
        cam.bloomIntensity = 0.58
        cam.bloomThreshold = 0.94
        cam.bloomBlurRadius = 6.5
        cam.wantsExposureAdaptation = true
        cam.screenSpaceAmbientOcclusionIntensity = 0.52
        cam.screenSpaceAmbientOcclusionRadius = 1.6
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
        sun.maximumShadowDistance = 130
        sunLightNode.light = sun
        sunLightNode.eulerAngles = SCNVector3(-0.68, -0.72, 0)
        scene.rootNode.addChildNode(sunLightNode)

        let amb = SCNLight()
        amb.type = .ambient
        ambientLightNode.light = amb
        scene.rootNode.addChildNode(ambientLightNode)
    }

    func applyTimeOfDay(_ mode: TimeOfDayMode) {
        switch mode {
        case .day:
            let bg = UIColor(red: 0.44, green: 0.72, blue: 0.95, alpha: 1)
            scene.background.contents = bg
            scene.lightingEnvironment.contents = bg
            scene.lightingEnvironment.intensity = 1.65
            scene.fogColor = UIColor(red: 0.66, green: 0.82, blue: 0.94, alpha: 1)
            scene.fogStartDistance = 95
            scene.fogEndDistance = 300
            sunLightNode.light?.color = UIColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1)
            sunLightNode.light?.intensity = 1900
            ambientLightNode.light?.color = UIColor(red: 0.65, green: 0.78, blue: 0.92, alpha: 1)
            ambientLightNode.light?.intensity = 640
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
        beachGeo.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.84, green: 0.76, blue: 0.60, alpha: 1), roughness: 0.92)
        let beach = SCNNode(geometry: beachGeo)
        beach.position = SCNVector3(-16, 0.15, 10)
        scene.rootNode.addChildNode(beach)

        let landGeo = SCNBox(width: 195, height: 0.8, length: 240, chamferRadius: 0.1)
        landGeo.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.78, green: 0.69, blue: 0.54, alpha: 1), roughness: 0.90)
        let land = SCNNode(geometry: landGeo)
        land.name = "GroundPlane"
        land.position = SCNVector3(88, 0.15, 10)
        scene.rootNode.addChildNode(land)

        // Paseo Costero Avenida del Mar + Ciclovía Azul Costera (como la Costanera real!)
        let boardwalk = SCNNode(geometry: SCNBox(width: 4.2, height: 0.14, length: 130, chamferRadius: 0.04))
        boardwalk.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.86, green: 0.84, blue: 0.79, alpha: 1), roughness: 0.72)
        boardwalk.position = SCNVector3(-10.2, 0.56, -18)
        scene.rootNode.addChildNode(boardwalk)

        let bikeLane = SCNNode(geometry: SCNBox(width: 1.5, height: 0.15, length: 130, chamferRadius: 0.02))
        bikeLane.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.20, green: 0.50, blue: 0.88, alpha: 1), roughness: 0.65)
        bikeLane.position = SCNVector3(-7.6, 0.57, -18)
        scene.rootNode.addChildNode(bikeLane)

        // Letras Gigantes 3D "COQUIMBO" a todo color en la Costanera (z=24) + Bandera aurinegra
        let qBase = SCNNode(geometry: SCNBox(width: 1.8, height: 0.5, length: 11.4, chamferRadius: 0.08))
        qBase.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(white: 0.18, alpha: 1))
        qBase.position = SCNVector3(-11.4, 0.8, 24)
        scene.rootNode.addChildNode(qBase)
        let qCols: [UIColor] = [.systemTeal, .systemPurple, .systemOrange, .systemYellow, .systemGreen, .systemPink, .systemBlue, .systemRed]
        for (i, col) in qCols.enumerated() {
            let letter = SCNNode(geometry: SCNBox(width: 0.85, height: 2.5, length: 1.05, chamferRadius: 0.14))
            letter.geometry?.firstMaterial = PBRMaterialFactory.carPaint(col)
            letter.position = SCNVector3(-11.4, 2.25, 19.2 + Float(i) * 1.35)
            scene.rootNode.addChildNode(letter)
        }

        // SECTOR LAS PEÑAS DE COQUIMBO (-24, 44..62): Escaleras con muro amarillo, Monumento y Roqueríos
        let yellowWall = PBRMaterialFactory.mattePBR(UIColor(red: 0.88, green: 0.72, blue: 0.14, alpha: 1), roughness: 0.78)
        let brickMat = PBRMaterialFactory.mattePBR(UIColor(red: 0.78, green: 0.50, blue: 0.40, alpha: 1), roughness: 0.82)
        let rockMat = PBRMaterialFactory.mattePBR(UIColor(red: 0.76, green: 0.65, blue: 0.48, alpha: 1), roughness: 0.88)
        for s in 0..<10 {
            let sz = 44.0 + Float(s) * 0.95
            let sy = 0.65 + Float(s) * 0.28
            let tread = SCNNode(geometry: SCNBox(width: 3.6, height: 0.34, length: 1.0, chamferRadius: 0.04))
            tread.geometry?.firstMaterial = brickMat
            tread.position = SCNVector3(-24, sy, sz)
            let wL = SCNNode(geometry: SCNBox(width: 0.36, height: 1.0, length: 1.02, chamferRadius: 0.04))
            wL.geometry?.firstMaterial = yellowWall
            wL.position = SCNVector3(-25.9, sy + 0.42, sz)
            let wR = SCNNode(geometry: SCNBox(width: 0.36, height: 1.0, length: 1.02, chamferRadius: 0.04))
            wR.geometry?.firstMaterial = yellowWall
            wR.position = SCNVector3(-22.1, sy + 0.42, sz)
            scene.rootNode.addChildNode(tread); scene.rootNode.addChildNode(wL); scene.rootNode.addChildNode(wR)
        }
        let plazaPenas = SCNNode(geometry: SCNBox(width: 8.6, height: 0.6, length: 7.8, chamferRadius: 0.12))
        plazaPenas.geometry?.firstMaterial = brickMat
        plazaPenas.position = SCNVector3(-24, 3.4, 56.5)
        scene.rootNode.addChildNode(plazaPenas)
        let pedPenas = SCNNode(geometry: SCNBox(width: 2.0, height: 2.3, length: 1.8, chamferRadius: 0.1))
        pedPenas.geometry?.firstMaterial = yellowWall
        pedPenas.position = SCNVector3(-24, 4.8, 59.0)
        scene.rootNode.addChildNode(pedPenas)
        let statue = SCNNode(geometry: SCNCapsule(capRadius: 0.34, height: 2.1))
        statue.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(white: 0.12, alpha: 1), roughness: 0.35, metalness: 0.75)
        statue.position = SCNVector3(-24, 7.0, 59.0)
        scene.rootNode.addChildNode(statue)
        for (rx, rz, rad) in [(-29, 54, 2.4), (-30, 59, 3.0), (-26, 63, 2.8), (-20, 62, 2.4)] as [(Float, Float, CGFloat)] {
            let rock = SCNNode(geometry: SCNSphere(radius: rad))
            rock.scale = SCNVector3(1.1, 0.8, 1.0)
            rock.geometry?.firstMaterial = rockMat
            rock.position = SCNVector3(rx, 2.0, rz)
            scene.rootNode.addChildNode(rock)
        }

        // Quioscos playeros, pasarelas de madera y quitasoles en Avenida del Mar (Street View)
        for (idx, kz) in [-52, -32, -14, 2].enumerated() {
            let kiosk = SCNNode(geometry: SCNBox(width: 2.8, height: 2.6, length: 3.6, chamferRadius: 0.12))
            kiosk.geometry?.firstMaterial = PBRMaterialFactory.colonialLimestone(tint: UIColor(red: 0.95, green: 0.93, blue: 0.88, alpha: 1))
            kiosk.position = SCNVector3(-11.4, 1.8, Float(kz))
            let awning = SCNNode(geometry: SCNBox(width: 3.6, height: 0.2, length: 4.0, chamferRadius: 0.04))
            awning.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(idx % 2 == 0 ? UIColor(red: 0.88, green: 0.38, blue: 0.22, alpha: 1) : UIColor(red: 0.16, green: 0.65, blue: 0.70, alpha: 1))
            awning.position = SCNVector3(-10.5, 3.2, Float(kz))
            let ramp = SCNNode(geometry: SCNBox(width: 5.0, height: 0.1, length: 1.4, chamferRadius: 0.02))
            ramp.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.76, green: 0.62, blue: 0.44, alpha: 1))
            ramp.position = SCNVector3(-15.5, 0.55, Float(kz))
            let umbPole = SCNNode(geometry: SCNCylinder(radius: 0.05, height: 2.2))
            umbPole.geometry?.firstMaterial = ramp.geometry?.firstMaterial
            umbPole.position = SCNVector3(-16.2, 1.5, Float(kz) + 3.0)
            let umbTop = SCNNode(geometry: SCNCone(topRadius: 0.08, bottomRadius: 1.45, height: 0.55))
            umbTop.geometry?.firstMaterial = awning.geometry?.firstMaterial
            umbTop.position = SCNVector3(-16.2, 2.55, Float(kz) + 3.0)
            scene.rootNode.addChildNode(kiosk); scene.rootNode.addChildNode(awning)
            scene.rootNode.addChildNode(ramp); scene.rootNode.addChildNode(umbPole); scene.rootNode.addChildNode(umbTop)
        }

        // Avenidas continuas sin z-fighting (alturas escalonadas limpias y rampa suave a Vista Hermosa)
        let roadMat = PBRMaterialFactory.asphaltRoad()
        roadMat.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 22, 1)
        let avMar = SCNNode(geometry: SCNBox(width: 8.5, height: 0.14, length: 170, chamferRadius: 0.02))
        avMar.geometry?.firstMaterial = roadMat
        avMar.position = SCNVector3(-4, 0.60, 8)
        scene.rootNode.addChildNode(avMar)

        let avAguirreMat = PBRMaterialFactory.asphaltRoad()
        avAguirreMat.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 14, 1)
        let avAguirre = SCNNode(geometry: SCNBox(width: 8.0, height: 0.14, length: 120, chamferRadius: 0.02))
        avAguirre.geometry?.firstMaterial = avAguirreMat
        avAguirre.eulerAngles.y = .pi / 2
        avAguirre.position = SCNVector3(54, 0.65, -42)
        scene.rootNode.addChildNode(avAguirre)

        // Estatuas de mármol del Museo al Aire Libre en Av. Francisco de Aguirre
        let marble = PBRMaterialFactory.mattePBR(UIColor(white: 0.96, alpha: 1), roughness: 0.32)
        for sx in [6, 16, 26, 36] as [Float] {
            let ped = SCNNode(geometry: SCNBox(width: 1.1, height: 1.4, length: 1.1, chamferRadius: 0.06))
            ped.geometry?.firstMaterial = PBRMaterialFactory.colonialLimestone()
            ped.position = SCNVector3(sx, 1.25, -37.2)
            let fig = SCNNode(geometry: SCNCapsule(capRadius: 0.24, height: 1.8))
            fig.geometry?.firstMaterial = marble
            fig.position = SCNVector3(sx, 2.85, -37.2)
            scene.rootNode.addChildNode(ped); scene.rootNode.addChildNode(fig)
        }

        // Av. Cuatro Esquinas (tramo plano Av. del Mar -> Pampa Baja + rampa suave hacia Vista Hermosa)
        let avCuatroMat = PBRMaterialFactory.asphaltRoad()
        avCuatroMat.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 8, 1)
        let avCuatroFlat = SCNNode(geometry: SCNBox(width: 7.4, height: 0.14, length: 56, chamferRadius: 0.02))
        avCuatroFlat.geometry?.firstMaterial = avCuatroMat
        avCuatroFlat.eulerAngles.y = .pi / 2
        avCuatroFlat.position = SCNVector3(24, 0.65, 4)
        scene.rootNode.addChildNode(avCuatroFlat)

        let avCuatroRamp = SCNNode(geometry: SCNBox(width: 7.4, height: 0.16, length: 22, chamferRadius: 0.02))
        avCuatroRamp.geometry?.firstMaterial = avCuatroMat
        avCuatroRamp.eulerAngles = SCNVector3(0, .pi / 2, 0.15)
        avCuatroRamp.position = SCNVector3(59, 2.3, 4)
        scene.rootNode.addChildNode(avCuatroRamp)

        // Eje Balmaceda (Pampa Baja)
        let avBalmMat = PBRMaterialFactory.asphaltRoad()
        avBalmMat.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 6, 1)
        let avBalm = SCNNode(geometry: SCNBox(width: 6.0, height: 0.14, length: 48, chamferRadius: 0.02))
        avBalm.geometry?.firstMaterial = avBalmMat
        avBalm.position = SCNVector3(26, 0.60, 2)
        scene.rootNode.addChildNode(avBalm)

        // Faro Monumental & Cruz del Tercer Milenio
        let faro = SmoothGeometryFactory.makeFaroMonumental()
        faro.position = SCNVector3(-10, 0.5, -42)
        scene.rootNode.addChildNode(faro)

        let cruz = SmoothGeometryFactory.makeCruzDelMilenio()
        cruz.position = SCNVector3(-15, 0.5, 60)
        scene.rootNode.addChildNode(cruz)

        // Torres costeras de Av. del Mar (incluye Depto del jugador en 3, -28)
        let towerMat = PBRMaterialFactory.modernCoastalFacade()
        let towers: [(Float, Float, CGFloat)] = [(4, -56, 15), (4, -28, 19), (5, -2, 14), (6, 16, 17)]
        for (tx, tz, h) in towers {
            let t = SCNNode(geometry: SCNBox(width: 7.2, height: h, length: 7.2, chamferRadius: 0.25))
            t.geometry?.firstMaterial = towerMat
            t.position = SCNVector3(tx, Float(h / 2) + 0.5, tz)
            scene.rootNode.addChildNode(t)
        }

        // Centro de La Serena (arquitectura colonial Plan Serena)
        let lime = PBRMaterialFactory.colonialLimestone()
        let roof = PBRMaterialFactory.mattePBR(UIColor(red: 0.65, green: 0.28, blue: 0.19, alpha: 1))
        let wallMat = PBRMaterialFactory.mattePBR(UIColor(red: 0.88, green: 0.86, blue: 0.80, alpha: 1), roughness: 0.85)
        let colonials: [(Float, Float)] = [(46, -54), (58, -42), (38, -24), (24, -30), (54, -58)]
        for (hx, hz) in colonials {
            let b = SCNNode(geometry: SCNBox(width: 9.5, height: 6.2, length: 8.5, chamferRadius: 0.18))
            b.geometry?.firstMaterial = lime
            b.position = SCNVector3(hx, 3.6, hz)
            let r = SCNNode(geometry: SCNBox(width: 10.2, height: 0.7, length: 9.2, chamferRadius: 0.15))
            r.geometry?.firstMaterial = roof
            r.position = SCNVector3(hx, 7.0, hz)
            scene.rootNode.addChildNode(b); scene.rootNode.addChildNode(r)
        }

        // SECTOR PAMPA BAJA (Plaza vecinal, casas chilenas con muro antejardín, postes urbanos)
        let pampaPlaza = SCNNode(geometry: SCNBox(width: 10, height: 0.24, length: 9, chamferRadius: 0.08))
        pampaPlaza.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.24, green: 0.52, blue: 0.28, alpha: 1), roughness: 0.9)
        pampaPlaza.position = SCNVector3(36, 0.65, -4)
        scene.rootNode.addChildNode(pampaPlaza)

        let pampaHouses: [(Float, Float)] = [(20, -8), (20, 12), (32, 11), (42, -10), (42, 12), (34, 19)]
        for (hx, hz) in pampaHouses {
            let b = SCNNode(geometry: SCNBox(width: 6.2, height: 4.2, length: 5.4, chamferRadius: 0.14))
            b.geometry?.firstMaterial = lime
            b.position = SCNVector3(hx, 2.6, hz)
            let r = SCNNode(geometry: SCNBox(width: 6.8, height: 0.55, length: 6.0, chamferRadius: 0.1))
            r.geometry?.firstMaterial = roof
            r.position = SCNVector3(hx, 5.0, hz)
            let fence = SCNNode(geometry: SCNBox(width: 6.8, height: 1.4, length: 0.24, chamferRadius: 0.04))
            fence.geometry?.firstMaterial = wallMat
            fence.position = SCNVector3(hx, 1.25, hz - 3.6)
            scene.rootNode.addChildNode(b); scene.rootNode.addChildNode(r); scene.rootNode.addChildNode(fence)
        }

        // SECTOR VISTA HERMOSA (Terraza elevada + Mirador + Feria Libre Figari + casas con vista al mar + Cerro Grande)
        let vistaTerrace = SCNNode(geometry: SCNCylinder(radius: 17, height: 3.6))
        vistaTerrace.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(red: 0.44, green: 0.40, blue: 0.35, alpha: 1), roughness: 0.92)
        vistaTerrace.position = SCNVector3(66, 2.0, 4)
        scene.rootNode.addChildNode(vistaTerrace)

        let mirador = SCNNode(geometry: SCNBox(width: 11, height: 0.6, length: 9, chamferRadius: 0.15))
        mirador.geometry?.firstMaterial = wallMat
        mirador.position = SCNVector3(66, 4.1, 4)
        scene.rootNode.addChildNode(mirador)

        let feriaColors = [UIColor.systemRed, UIColor.systemGreen, UIColor.systemYellow, UIColor.systemBlue]
        for (i, dz) in [-6, -2, 2, 6].enumerated() {
            let stall = SCNNode(geometry: SCNBox(width: 2.6, height: 0.18, length: 2.6, chamferRadius: 0.04))
            stall.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(feriaColors[i % feriaColors.count])
            stall.position = SCNVector3(54, 4.2, Float(dz))
            scene.rootNode.addChildNode(stall)
        }

        let vistaHouses: [(Float, Float)] = [(64, -10), (74, -4), (74, 8), (64, 16)]
        for (hx, hz) in vistaHouses {
            let gy = groundHeight(x: hx, z: hz)
            let b = SCNNode(geometry: SCNBox(width: 6.4, height: 4.5, length: 5.6, chamferRadius: 0.16))
            b.geometry?.firstMaterial = lime
            b.position = SCNVector3(hx, gy + 2.25, hz)
            let r = SCNNode(geometry: SCNBox(width: 7.0, height: 0.6, length: 6.2, chamferRadius: 0.1))
            r.geometry?.firstMaterial = roof
            r.position = SCNVector3(hx, gy + 4.8, hz)
            scene.rootNode.addChildNode(b); scene.rootNode.addChildNode(r)
        }

        // Silueta Cerro Grande / Cordillera al Este de Vista Hermosa
        let hillMat = PBRMaterialFactory.mattePBR(UIColor(red: 0.62, green: 0.54, blue: 0.44, alpha: 1), roughness: 0.94)
        for (mx, mz, rad) in [(105, 22, 22), (118, -50, 26), (118, 62, 26)] as [(Float, Float, CGFloat)] {
            let hill = SCNNode(geometry: SCNSphere(radius: rad))
            hill.scale = SCNVector3(1.1, 0.72, 1.1)
            hill.geometry?.firstMaterial = hillMat
            hill.position = SCNVector3(mx, 0.5, mz)
            scene.rootNode.addChildNode(hill)
        }

        // Postes eléctricos en Pampa Baja y Vista Hermosa
        for (px, pz) in [(24, -4), (24, 10), (36, 0.5), (48, 0.5), (56, -6), (56, 10)] as [(Float, Float)] {
            let pole = SmoothGeometryFactory.makeUtilityPole()
            pole.position = SCNVector3(px, groundHeight(x: px, z: pz), pz)
            scene.rootNode.addChildNode(pole)
        }

        // Vehículos del jugador: Deportivo Costero + Helicóptero Elqui Air + Drone Gigante Sky-Quad
        playerCarNode = SmoothGeometryFactory.makeSportsCar(colorHex: "#C92A2A")
        playerCarNode.position = SCNVector3(carX, 0.62, carZ)
        scene.rootNode.addChildNode(playerCarNode)

        let builtHeli = SmoothGeometryFactory.makeHelicopter()
        heliNode = builtHeli.root
        heliMainRotor = builtHeli.mainRotor
        heliTailRotor = builtHeli.tailRotor
        heliNode.position = SCNVector3(heliX, heliY, heliZ)
        scene.rootNode.addChildNode(heliNode)

        let builtDrone = SmoothGeometryFactory.makeGiantDrone()
        droneNode = builtDrone.root
        droneRotors = builtDrone.rotors
        droneNode.position = SCNVector3(droneX, droneY, droneZ)
        scene.rootNode.addChildNode(droneNode)

        // Tráfico IA en Av. del Mar
        for (i, zStart) in stride(from: Float(-60), through: 45, by: 26).enumerated() {
            let dir: Float = i % 2 == 0 ? 1 : -1
            let laneX: Float = dir > 0 ? -5.8 : -2.2
            let tCar = SmoothGeometryFactory.makeSportsCar(colorHex: i % 2 == 0 ? "#1F2329" : "#D4DBE2")
            tCar.position = SCNVector3(laneX, 0.62, zStart)
            tCar.eulerAngles.y = dir > 0 ? 0 : .pi
            scene.rootNode.addChildNode(tCar)
            trafficNodes.append((tCar, dir, Float(11 + (i % 3) * 3)))
        }
    }

    private func buildMissionBeacon() {
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 2.6, pipeRadius: 0.16))
        ring.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.80, blue: 0.30, alpha: 1), intensity: 1.8)
        let pillar = SCNNode(geometry: SCNCylinder(radius: 0.25, height: 22))
        pillar.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.82, blue: 0.34, alpha: 0.45), intensity: 1.2)
        pillar.geometry?.firstMaterial?.transparency = 0.35
        pillar.position = SCNVector3(0, 11, 0)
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
        plumbobNode = built.plumbob
        SmoothGeometryFactory.updatePlumbobColor(plumbobNode, state: lastPlumbobState)
        avatarRoot.position = SCNVector3(playerX, playerY, playerZ)
        avatarRoot.isHidden = (vehicleModeCache != .onFoot)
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
            let gy = groundHeight(x: p.x, z: p.z)
            let node: SCNNode
            if let usdz = p.customUSDZName, let loaded = SmoothGeometryFactory.loadUSDZIfPresent(named: usdz, targetHeight: 6.0) {
                node = loaded
                node.position.y = gy
            } else if p.kind == "tower" {
                let b = SCNBox(width: 7, height: 16, length: 7, chamferRadius: 0.25)
                b.firstMaterial = PBRMaterialFactory.modernCoastalFacade()
                node = SCNNode(geometry: b)
                node.position.y = gy + 8.0
            } else {
                let b = SCNBox(width: 6.5, height: 5.0, length: 6.0, chamferRadius: 0.2)
                b.firstMaterial = PBRMaterialFactory.colonialLimestone()
                node = SCNNode(geometry: b)
                node.position.y = gy + 2.5
            }
            node.position.x = p.x
            node.position.z = p.z
            customPropsParent.addChildNode(node)
        }
    }

    @MainActor
    func callAndBoard(_ target: VehicleMode) {
        guard let store else { return }
        let gy = groundHeight(x: playerX, z: playerZ)
        switch target {
        case .helicopter:
            heliX = playerX; heliZ = playerZ; heliY = gy + 6.0; heliSpeed = 0
            store.vehicleMode = .helicopter
        case .giantDrone:
            droneX = playerX; droneZ = playerZ; droneY = gy + 6.0; droneSpeed = 0
            store.vehicleMode = .giantDrone
        case .car:
            carX = playerX; carZ = playerZ; carSpeed = 0
            store.vehicleMode = .car
        case .onFoot:
            exitVehicle()
            return
        }
        vehicleModeCache = target
        avatarRoot.isHidden = true
        store.needs.diversion = min(100, store.needs.diversion + 10)
        syncStateFromStore()
    }

    @MainActor
    func exitVehicle() {
        guard let store else { return }
        let mode = store.vehicleMode
        if mode == .helicopter {
            let gy = groundHeight(x: heliX, z: heliZ)
            heliY = gy + 0.25; heliSpeed = 0
            playerX = heliX + 3.0; playerZ = heliZ; playerY = groundHeight(x: playerX, z: playerZ)
        } else if mode == .giantDrone {
            let gy = groundHeight(x: droneX, z: droneZ)
            droneY = gy + 0.25; droneSpeed = 0
            playerX = droneX + 3.0; playerZ = droneZ; playerY = groundHeight(x: playerX, z: playerZ)
        } else if mode == .car {
            carSpeed = 0
            playerX = carX + cos(carYaw) * 2.5; playerZ = carZ - sin(carYaw) * 2.5
            playerY = groundHeight(x: playerX, z: playerZ)
        }
        store.vehicleMode = .onFoot
        store.speedKmh = 0
        store.altitudeMeters = 0
        vehicleModeCache = .onFoot
        climbInput = 0
        avatarRoot.isHidden = false
        syncStateFromStore()
    }

    @MainActor
    func toggleEnterExitVehicle() {
        guard let store else { return }
        if store.vehicleMode != .onFoot {
            exitVehicle()
            return
        }
        if hypot(heliX - playerX, heliZ - playerZ) < 7.5 {
            callAndBoard(.helicopter)
        } else if hypot(droneX - playerX, droneZ - playerZ) < 7.5 {
            callAndBoard(.giantDrone)
        } else if hypot(carX - playerX, carZ - playerZ) < 7.5 {
            callAndBoard(.car)
        }
    }

    @MainActor
    func teleport(x: Float, z: Float) {
        let gy = groundHeight(x: x, z: z)
        playerX = x; playerZ = z; playerY = gy
        switch vehicleModeCache {
        case .car:
            carX = x; carZ = z; carSpeed = 0
        case .helicopter:
            heliX = x; heliZ = z; heliY = gy + 12.0; heliSpeed = 0; playerY = heliY
        case .giantDrone:
            droneX = x; droneZ = z; droneY = gy + 12.0; droneSpeed = 0; playerY = droneY
        case .onFoot:
            break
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
        let mode = vehicleModeCache

        // Rotación constante de hélices del helicóptero y drone gigante
        let heliSpin: Float = (mode == .helicopter ? 24.0 : 3.2) * dt
        heliMainRotor.eulerAngles.y += heliSpin
        heliTailRotor.eulerAngles.x += heliSpin * 1.4
        let droneSpin: Float = (mode == .giantDrone ? 26.0 : 4.2) * dt
        for r in droneRotors { r.eulerAngles.y += droneSpin }

        switch mode {
        case .helicopter, .giantDrone:
            let baseSpd: Float = (mode == .helicopter ? 32.0 : 28.0) * pilotBonusCache * (boostActive ? 1.35 : 1.0)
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
                curX = max(-48, min(118, curX + wx * baseSpd * dt))
                curZ = max(-76, min(96, curZ + wz * baseSpd * dt))
                curYaw = atan2(wx, wz)
                curSpd = baseSpd * mag
            } else {
                curSpd *= 0.88
            }

            let gy = groundHeight(x: curX, z: curZ)
            curY = max(gy + 0.3, min(68.0, curY + climbInput * 18.0 * dt))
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
            playerX = curX; playerY = curY; playerZ = curZ; playerYaw = curYaw

        case .car:
            let maxSpd: Float = boostActive ? 42 : 30
            if -iz > 0.08 { carSpeed = min(maxSpd, carSpeed + 22 * dt) }
            else if -iz < -0.08 { carSpeed = max(-10, carSpeed - 20 * dt) }
            else { carSpeed *= pow(0.22, dt) }
            if abs(carSpeed) > 0.4 { carYaw -= ix * 2.1 * dt * (carSpeed >= 0 ? 1 : -1) }
            carX = max(-18, min(115, carX + sin(carYaw) * carSpeed * dt))
            carZ = max(-72, min(92, carZ + cos(carYaw) * carSpeed * dt))
            let gy = groundHeight(x: carX, z: carZ)
            playerCarNode.position = SCNVector3(carX, gy + 0.08, carZ)
            playerCarNode.eulerAngles.y = carYaw
            playerX = carX; playerY = gy; playerZ = carZ; playerYaw = carYaw

        case .onFoot:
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
            playerY = groundHeight(x: playerX, z: playerZ)
            avatarRoot.position = SCNVector3(playerX, playerY, playerZ)
            avatarRoot.eulerAngles.y = playerYaw
        }

        // Tráfico IA
        for i in trafficNodes.indices {
            var pos = trafficNodes[i].node.position
            pos.z += trafficNodes[i].dir * trafficNodes[i].speed * dt
            if pos.z > 65 { pos.z = -68 }
            if pos.z < -68 { pos.z = 65 }
            trafficNodes[i].node.position = pos
        }

        // Cámara GTA V sobre el hombro (a pie) o seguimiento panorámico en vuelo/auto
        let targetDist: Float
        if mode.isAircraft { targetDist = max(16.5, camDist * 1.4) }
        else if mode == .car { targetDist = camDist + abs(carSpeed) * 0.12 + 2.5 }
        else { targetDist = camDist }

        let shoulderOff: Float = (mode == .onFoot) ? 0.65 : 0.0
        let aimX = playerX + cos(camYaw) * shoulderOff
        let aimZ = playerZ - sin(camYaw) * shoulderOff
        let ex = aimX + sin(camYaw) * cos(camPitch) * targetDist
        let ey = max(playerY + 1.5, playerY + 2.1 + sin(camPitch) * targetDist)
        let ez = aimZ + cos(camYaw) * cos(camPitch) * targetDist
        cameraNode.position = SCNVector3(ex, ey, ez)
        cameraNode.look(at: SCNVector3(aimX, playerY + 1.65, aimZ))

        if let st = stepTargetCache {
            missionBeaconNode.position = SCNVector3(st.x, groundHeight(x: st.x, z: st.z) + 0.1, st.z)
        }

        // Decaimiento suave de necesidades estilo Los Sims cada 3s
        if time - lastNeedTickTime > 3.0 {
            lastNeedTickTime = time
            Task { @MainActor [weak self] in
                guard let self, let store = self.store else { return }
                store.tickNeedsDecay()
                self.syncStateFromStore()
            }
        }

        // Sincronizar HUD SwiftUI ~10 veces/seg sin saturar MainActor
        if time - lastHudSyncTime > 0.1 {
            lastHudSyncTime = time
            let kmh: Int
            switch mode {
            case .helicopter: kmh = Int(abs(heliSpeed) * 3.5)
            case .giantDrone: kmh = Int(abs(droneSpeed) * 3.5)
            case .car: kmh = Int(abs(carSpeed) * 3.2)
            case .onFoot: kmh = 0
            }
            let gy = groundHeight(x: playerX, z: playerZ)
            let altM = Int(max(0, (playerY - gy) * 2.0))
            let nearKind: VehicleMode?
            if mode != .onFoot { nearKind = nil }
            else if hypot(heliX - playerX, heliZ - playerZ) < 7.5 { nearKind = .helicopter }
            else if hypot(droneX - playerX, droneZ - playerZ) < 7.5 { nearKind = .giantDrone }
            else if hypot(carX - playerX, carZ - playerZ) < 7.5 { nearKind = .car }
            else { nearKind = nil }

            let px = playerX, pz = playerZ
            let zone: String
            if px > 86 { zone = "Valle del Elqui" }
            else if pz > 24 { zone = "Barrio Inglés · Coquimbo" }
            else if pz > -16 && px >= 48 { zone = "Vista Hermosa · La Serena" }
            else if pz > -16 && px >= 14 { zone = "Pampa Baja · La Serena" }
            else if px < 12 { zone = "Avenida del Mar · La Serena" }
            else { zone = "Centro de La Serena" }

            let stepSnap = stepTargetCache
            Task { @MainActor [weak self] in
                guard let self, let store = self.store else { return }
                store.speedKmh = kmh
                store.altitudeMeters = altM
                store.nearVehicleKind = nearKind
                store.currentZone = zone
                if let st = stepSnap {
                    let dist = hypot(st.x - px, st.z - pz)
                    store.canInteractMission = dist < 10.0
                    if !st.isDialogue && dist < (mode == .onFoot ? 6.0 : 12.0) {
                        store.advanceActiveMission()
                    }
                }
                self.syncStateFromStore()
            }
        }
    }
}
