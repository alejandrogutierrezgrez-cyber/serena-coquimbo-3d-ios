import SceneKit
import UIKit

/// Construye geometría 3D suave y orgánica (cápsulas, esferas, formas biseladas)
/// sin apariencia cuadrada tipo Minecraft, y permite cargar modelos .usdz fotorrealistas reales.
enum SmoothGeometryFactory {

    /// Carga un modelo .usdz fotorrealista si existe en el Bundle de Xcode (permite reemplazar
    /// cualquier auto, edificio o personaje por un asset AAA de Fab / Sketchfab / Reality Composer).
    static func loadUSDZIfPresent(named name: String, targetHeight: Float) -> SCNNode? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "usdz"),
              let scene = try? SCNScene(url: url, options: [.checkConsistency: true]) else { return nil }
        let wrapper = SCNNode()
        for child in scene.rootNode.childNodes { wrapper.addChildNode(child) }
        let (minV, maxV) = wrapper.boundingBox
        let h = max(0.01, maxV.y - minV.y)
        let s = targetHeight / h
        wrapper.scale = SCNVector3(s, s, s)
        return wrapper
    }

    /// Personaje humanoide suave y articulado (NO cubos) con articulaciones para caminar/correr
    static func makeSmoothAvatar(config: AvatarConfig) -> (root: SCNNode, leftLeg: SCNNode, rightLeg: SCNNode, leftArm: SCNNode, rightArm: SCNNode) {
        if let usdz = loadUSDZIfPresent(named: "PlayerAvatar", targetHeight: 1.85) {
            let dummy = SCNNode()
            return (usdz, dummy, dummy, dummy, dummy)
        }

        let root = SCNNode()
        let skin = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.pielHex), roughness: 0.62)
        let hair = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.cabelloHex), roughness: 0.72)
        let coat = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.chaquetaHex), roughness: 0.55)
        let pants = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.pantalonHex), roughness: 0.75)
        let shoes = PBRMaterialFactory.mattePBR(UIColor(white: 0.14, alpha: 1), roughness: 0.5)

        // Piernas con cápsulas suaves + zapatillas redondeadas
        func makeLeg(x: Float) -> SCNNode {
            let pivot = SCNNode()
            pivot.position = SCNVector3(x, 0.92, 0)
            let leg = SCNCapsule(capRadius: 0.11, height: 0.92)
            leg.firstMaterial = pants
            let legNode = SCNNode(geometry: leg)
            legNode.position = SCNVector3(0, -0.44, 0)
            let shoe = SCNCapsule(capRadius: 0.10, height: 0.28)
            shoe.firstMaterial = shoes
            let shoeNode = SCNNode(geometry: shoe)
            shoeNode.eulerAngles.x = .pi / 2
            shoeNode.position = SCNVector3(0, -0.84, 0.06)
            pivot.addChildNode(legNode)
            pivot.addChildNode(shoeNode)
            return pivot
        }

        let leftLeg = makeLeg(x: -0.14)
        let rightLeg = makeLeg(x: 0.14)
        root.addChildNode(leftLeg)
        root.addChildNode(rightLeg)

        // Torso esculpido suavemente (cápsula ensanchada en hombros)
        let torsoGeo = SCNCapsule(capRadius: 0.22, height: 0.78)
        torsoGeo.firstMaterial = coat
        let torso = SCNNode(geometry: torsoGeo)
        torso.scale = SCNVector3(1.18, 1.0, 0.76)
        torso.position = SCNVector3(0, 1.24, 0)
        root.addChildNode(torso)

        // Brazos articulados
        func makeArm(x: Float) -> SCNNode {
            let pivot = SCNNode()
            pivot.position = SCNVector3(x, 1.50, 0)
            let arm = SCNCapsule(capRadius: 0.085, height: 0.68)
            arm.firstMaterial = coat
            let armNode = SCNNode(geometry: arm)
            armNode.position = SCNVector3(0, -0.30, 0)
            let hand = SCNSphere(radius: 0.08)
            hand.firstMaterial = skin
            let handNode = SCNNode(geometry: hand)
            handNode.position = SCNVector3(0, -0.64, 0)
            pivot.addChildNode(armNode)
            pivot.addChildNode(handNode)
            return pivot
        }

        let leftArm = makeArm(x: -0.33)
        let rightArm = makeArm(x: 0.33)
        root.addChildNode(leftArm)
        root.addChildNode(rightArm)

        // Cuello + Cabeza esférica suave + Cabello moldeado
        let neck = SCNNode(geometry: SCNCylinder(radius: 0.075, height: 0.16))
        neck.geometry?.firstMaterial = skin
        neck.position = SCNVector3(0, 1.62, 0)
        root.addChildNode(neck)

        let head = SCNNode(geometry: SCNSphere(radius: 0.21))
        head.scale = SCNVector3(0.95, 1.08, 0.98)
        head.geometry?.firstMaterial = skin
        head.position = SCNVector3(0, 1.82, 0)
        root.addChildNode(head)

        let hairCap = SCNNode(geometry: SCNSphere(radius: 0.225))
        hairCap.scale = SCNVector3(0.98, 0.82, 1.02)
        hairCap.geometry?.firstMaterial = hair
        hairCap.position = SCNVector3(0, 1.90, -0.02)
        root.addChildNode(hairCap)

        // Sombrero / Corona suave
        switch config.sombrero {
        case .sombrero:
            let brim = SCNNode(geometry: SCNCylinder(radius: 0.36, height: 0.03))
            brim.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(white: 0.14, alpha: 1))
            brim.position = SCNVector3(0, 1.99, 0)
            let crown = SCNNode(geometry: SCNCylinder(radius: 0.20, height: 0.16))
            crown.geometry?.firstMaterial = coat
            crown.position = SCNVector3(0, 2.08, 0)
            root.addChildNode(brim); root.addChildNode(crown)
        case .gorra:
            let visor = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 0.03))
            visor.geometry?.firstMaterial = coat
            visor.position = SCNVector3(0, 1.97, 0.12)
            root.addChildNode(visor)
        case .corona:
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.19, pipeRadius: 0.035))
            ring.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.80, blue: 0.28, alpha: 1), intensity: 0.9)
            ring.position = SCNVector3(0, 2.05, 0)
            root.addChildNode(ring)
        case .ninguno:
            break
        }

        // Anillo radar estilo Pokémon GO bajo los pies
        let radar = SCNNode(geometry: SCNTorus(ringRadius: 1.5, pipeRadius: 0.045))
        radar.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.20, green: 0.85, blue: 0.88, alpha: 1), intensity: 1.2)
        radar.position = SCNVector3(0, 0.05, 0)
        root.addChildNode(radar)

        return (root, leftLeg, rightLeg, leftArm, rightArm)
    }

    /// Deportivo aerodinámico biselado con pintura metalizada PBR, llantas con aros y luces LED
    static func makeSportsCar(colorHex: String, usdzName: String = "SportsCar") -> SCNNode {
        if let usdz = loadUSDZIfPresent(named: usdzName, targetHeight: 1.45) { return usdz }

        let car = SCNNode()
        let paint = PBRMaterialFactory.carPaint(PBRMaterialFactory.color(from: colorHex))
        let glass = PBRMaterialFactory.tintedGlass()
        let tireMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.10, alpha: 1), roughness: 0.82)
        let rimMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.82, alpha: 1), roughness: 0.18, metalness: 0.92)

        // Chasis aerodinámico con bordes redondeados (chamferRadius alto = cero aspecto blocky)
        let body = SCNBox(width: 2.05, height: 0.68, length: 4.55, chamferRadius: 0.26)
        body.firstMaterial = paint
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, 0.62, 0)
        car.addChildNode(bodyNode)

        // Cabina curva de vidrio polarizado
        let cabin = SCNBox(width: 1.68, height: 0.56, length: 2.25, chamferRadius: 0.25)
        cabin.firstMaterial = glass
        let cabinNode = SCNNode(geometry: cabin)
        cabinNode.position = SCNVector3(0, 1.12, -0.22)
        car.addChildNode(cabinNode)

        // Spoiler trasero deportivo
        let spoiler = SCNBox(width: 1.82, height: 0.08, length: 0.34, chamferRadius: 0.03)
        spoiler.firstMaterial = paint
        let spNode = SCNNode(geometry: spoiler)
        spNode.position = SCNVector3(0, 1.06, -2.02)
        car.addChildNode(spNode)

        // Focos delanteros LED blancos + traseros rojos
        let headMat = PBRMaterialFactory.emissive(UIColor(red: 1, green: 0.96, blue: 0.84, alpha: 1), intensity: 2.2)
        let tailMat = PBRMaterialFactory.emissive(UIColor(red: 1, green: 0.12, blue: 0.12, alpha: 1), intensity: 2.0)
        for sx: Float in [-0.66, 0.66] {
            let hl = SCNNode(geometry: SCNCapsule(capRadius: 0.09, height: 0.38))
            hl.eulerAngles.z = .pi / 2
            hl.geometry?.firstMaterial = headMat
            hl.position = SCNVector3(sx, 0.64, 2.24)
            car.addChildNode(hl)

            let tl = SCNNode(geometry: SCNCapsule(capRadius: 0.08, height: 0.42))
            tl.eulerAngles.z = .pi / 2
            tl.geometry?.firstMaterial = tailMat
            tl.position = SCNVector3(sx, 0.66, -2.24)
            car.addChildNode(tl)
        }

        // 4 ruedas cilíndricas suaves con llantas cromadas
        let wheelOffsets: [(Float, Float)] = [(-1.02, 1.42), (1.02, 1.42), (-1.02, -1.42), (1.02, -1.42)]
        for (wx, wz) in wheelOffsets {
            let wheel = SCNNode()
            wheel.position = SCNVector3(wx, 0.38, wz)
            let tire = SCNNode(geometry: SCNCylinder(radius: 0.38, height: 0.28))
            tire.eulerAngles.z = .pi / 2
            tire.geometry?.firstMaterial = tireMat
            let rim = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 0.30))
            rim.eulerAngles.z = .pi / 2
            rim.geometry?.firstMaterial = rimMat
            wheel.addChildNode(tire)
            wheel.addChildNode(rim)
            car.addChildNode(wheel)
        }
        return car
    }

    /// Faro Monumental de La Serena con biselado arquitectónico y linterna giratoria
    static func makeFaroMonumental() -> SCNNode {
        if let usdz = loadUSDZIfPresent(named: "FaroMonumental", targetHeight: 22) { return usdz }
        let node = SCNNode()
        let stone = PBRMaterialFactory.colonialLimestone(tint: UIColor(red: 0.94, green: 0.91, blue: 0.86, alpha: 1))
        let terra = PBRMaterialFactory.mattePBR(UIColor(red: 0.66, green: 0.28, blue: 0.20, alpha: 1), roughness: 0.78)

        let base = SCNNode(geometry: SCNBox(width: 10.5, height: 3.4, length: 10.5, chamferRadius: 0.25))
        base.geometry?.firstMaterial = stone
        base.position = SCNVector3(0, 1.7, 0)
        node.addChildNode(base)

        let deck = SCNNode(geometry: SCNBox(width: 7.4, height: 1.5, length: 7.4, chamferRadius: 0.2))
        deck.geometry?.firstMaterial = terra
        deck.position = SCNVector3(0, 4.1, 0)
        node.addChildNode(deck)

        let tower = SCNNode(geometry: SCNBox(width: 3.8, height: 13.0, length: 3.8, chamferRadius: 0.28))
        tower.geometry?.firstMaterial = stone
        tower.position = SCNVector3(0, 11.2, 0)
        node.addChildNode(tower)

        let topBalcony = SCNNode(geometry: SCNCylinder(radius: 2.6, height: 0.9))
        topBalcony.geometry?.firstMaterial = terra
        topBalcony.position = SCNVector3(0, 18.0, 0)
        node.addChildNode(topBalcony)

        let lantern = SCNNode(geometry: SCNCylinder(radius: 1.55, height: 2.4))
        lantern.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 1.0, green: 0.92, blue: 0.62, alpha: 1), intensity: 2.2)
        lantern.position = SCNVector3(0, 19.6, 0)
        node.addChildNode(lantern)

        let dome = SCNNode(geometry: SCNCone(topRadius: 0.1, bottomRadius: 1.85, height: 2.2))
        dome.geometry?.firstMaterial = terra
        dome.position = SCNVector3(0, 21.8, 0)
        node.addChildNode(dome)

        // Haz de luz volumétrico giratorio
        let beamPivot = SCNNode()
        beamPivot.position = SCNVector3(0, 19.6, 0)
        let cone = SCNCone(topRadius: 0.35, bottomRadius: 4.5, height: 42)
        cone.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 1.0, green: 0.93, blue: 0.60, alpha: 0.22), intensity: 1.5)
        cone.firstMaterial?.transparency = 0.24
        let beam = SCNNode(geometry: cone)
        beam.eulerAngles.z = .pi / 2
        beam.position = SCNVector3(21, 0, 0)
        beamPivot.addChildNode(beam)
        beamPivot.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 9.0)))
        node.addChildNode(beamPivot)

        return node
    }

    /// Cruz del Tercer Milenio (Coquimbo) con hormigón arquitectónico y luz vertical
    static func makeCruzDelMilenio() -> SCNNode {
        if let usdz = loadUSDZIfPresent(named: "CruzDelMilenio", targetHeight: 32) { return usdz }
        let node = SCNNode()
        let concrete = PBRMaterialFactory.mattePBR(UIColor(red: 0.92, green: 0.94, blue: 0.96, alpha: 1), roughness: 0.48)
        let glow = PBRMaterialFactory.emissive(UIColor(red: 1.0, green: 0.95, blue: 0.80, alpha: 1), intensity: 1.4)

        let base = SCNNode(geometry: SCNBox(width: 11, height: 3.8, length: 11, chamferRadius: 0.4))
        base.geometry?.firstMaterial = concrete
        base.position = SCNVector3(0, 1.9, 0)
        node.addChildNode(base)

        let vTower = SCNNode(geometry: SCNBox(width: 3.4, height: 26, length: 3.4, chamferRadius: 0.35))
        vTower.geometry?.firstMaterial = concrete
        vTower.position = SCNVector3(0, 15.5, 0)
        node.addChildNode(vTower)

        let arms = SCNNode(geometry: SCNBox(width: 16.5, height: 3.0, length: 3.0, chamferRadius: 0.35))
        arms.geometry?.firstMaterial = concrete
        arms.position = SCNVector3(0, 21.5, 0)
        node.addChildNode(arms)

        let strip = SCNNode(geometry: SCNBox(width: 0.65, height: 23, length: 3.55, chamferRadius: 0.1))
        strip.geometry?.firstMaterial = glow
        strip.position = SCNVector3(0, 16.0, 0)
        node.addChildNode(strip)

        return node
    }
}
