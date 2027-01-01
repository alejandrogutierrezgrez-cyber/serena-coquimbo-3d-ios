import SceneKit
import UIKit

/// Construye geometría 3D suave y orgánica (cápsulas, esferas, formas biseladas) a escala real 1:1 (1 unidad = 1 metro)
/// y permite cargar modelos .usdz fotorrealistas reales si están en el Bundle.
enum SmoothGeometryFactory {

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

    /// Personaje humanoide suave y articulado (altura real ~1.85m) con estilos de cabello y Plumbob 3D
    static func makeSmoothAvatar(config: AvatarConfig) -> (root: SCNNode, leftLeg: SCNNode, rightLeg: SCNNode, leftArm: SCNNode, rightArm: SCNNode, plumbob: SCNNode) {
        let plumbob = makeSimsPlumbob(color: UIColor(red: 0.28, green: 0.94, blue: 0.48, alpha: 1))
        plumbob.position = SCNVector3(0, 2.52, 0)

        if let usdz = loadUSDZIfPresent(named: "PlayerAvatar", targetHeight: 1.85) {
            usdz.addChildNode(plumbob)
            let dummy = SCNNode()
            return (usdz, dummy, dummy, dummy, dummy, plumbob)
        }

        let root = SCNNode()
        let slim = max(0.82, min(1.08, config.bodySlim))
        let skin = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.pielHex), roughness: 0.58)
        let hair = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.cabelloHex), roughness: 0.68)
        let coat = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.chaquetaHex), roughness: 0.52)
        let pants = PBRMaterialFactory.mattePBR(PBRMaterialFactory.color(from: config.pantalonHex), roughness: 0.72)
        let shoes = PBRMaterialFactory.mattePBR(UIColor(white: 0.14, alpha: 1), roughness: 0.45)
        let eyeMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.08, alpha: 1), roughness: 0.12)

        func makeLeg(x: Float) -> SCNNode {
            let pivot = SCNNode()
            pivot.position = SCNVector3(x, 0.92, 0)
            let leg = SCNCapsule(capRadius: CGFloat(0.105 * slim), height: 0.92)
            leg.firstMaterial = pants
            let legNode = SCNNode(geometry: leg)
            legNode.position = SCNVector3(0, -0.44, 0)
            let shoe = SCNCapsule(capRadius: 0.095, height: 0.28)
            shoe.firstMaterial = shoes
            let shoeNode = SCNNode(geometry: shoe)
            shoeNode.eulerAngles.x = .pi / 2
            shoeNode.position = SCNVector3(0, -0.84, 0.06)
            pivot.addChildNode(legNode)
            pivot.addChildNode(shoeNode)
            return pivot
        }

        let leftLeg = makeLeg(x: -0.135 * slim)
        let rightLeg = makeLeg(x: 0.135 * slim)
        root.addChildNode(leftLeg)
        root.addChildNode(rightLeg)

        let torsoGeo = SCNCapsule(capRadius: CGFloat(0.21 * slim), height: 0.76)
        torsoGeo.firstMaterial = coat
        let torso = SCNNode(geometry: torsoGeo)
        torso.scale = SCNVector3(1.16 * slim, 1.0, 0.74)
        torso.position = SCNVector3(0, 1.24, 0)
        root.addChildNode(torso)

        func makeArm(x: Float) -> SCNNode {
            let pivot = SCNNode()
            pivot.position = SCNVector3(x, 1.50, 0)
            let arm = SCNCapsule(capRadius: CGFloat(0.08 * slim), height: 0.66)
            arm.firstMaterial = coat
            let armNode = SCNNode(geometry: arm)
            armNode.position = SCNVector3(0, -0.30, 0)
            let hand = SCNSphere(radius: 0.075)
            hand.firstMaterial = skin
            let handNode = SCNNode(geometry: hand)
            handNode.position = SCNVector3(0, -0.62, 0)
            pivot.addChildNode(armNode)
            pivot.addChildNode(handNode)
            return pivot
        }

        let leftArm = makeArm(x: -0.31 * slim)
        let rightArm = makeArm(x: 0.31 * slim)
        root.addChildNode(leftArm)
        root.addChildNode(rightArm)

        let neck = SCNNode(geometry: SCNCylinder(radius: 0.072, height: 0.16))
        neck.geometry?.firstMaterial = skin
        neck.position = SCNVector3(0, 1.62, 0)
        root.addChildNode(neck)

        let head = SCNNode(geometry: SCNSphere(radius: 0.205))
        head.scale = SCNVector3(0.94, 1.10, 0.98)
        head.geometry?.firstMaterial = skin
        head.position = SCNVector3(0, 1.83, 0)
        root.addChildNode(head)

        for ex: Float in [-0.068, 0.068] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.022))
            eye.geometry?.firstMaterial = eyeMat
            eye.position = SCNVector3(ex, 1.85, 0.185)
            root.addChildNode(eye)
        }
        let nose = SCNNode(geometry: SCNSphere(radius: 0.024))
        nose.scale = SCNVector3(0.8, 1.2, 1.1)
        nose.geometry?.firstMaterial = skin
        nose.position = SCNVector3(0, 1.80, 0.20)
        root.addChildNode(nose)

        let hairCap = SCNNode(geometry: SCNSphere(radius: 0.22))
        hairCap.scale = SCNVector3(0.98, 0.82, 1.03)
        hairCap.geometry?.firstMaterial = hair
        hairCap.position = SCNVector3(0, 1.91, -0.02)
        root.addChildNode(hairCap)

        if config.hairStyle == "long" {
            let backHair = SCNNode(geometry: SCNCapsule(capRadius: 0.16, height: 0.56))
            backHair.geometry?.firstMaterial = hair
            backHair.position = SCNVector3(0, 1.66, -0.11)
            root.addChildNode(backHair)
        } else if config.hairStyle == "bun" {
            let bun = SCNNode(geometry: SCNSphere(radius: 0.11))
            bun.geometry?.firstMaterial = hair
            bun.position = SCNVector3(0, 2.06, -0.14)
            root.addChildNode(bun)
        } else if config.hairStyle == "wavy" {
            let wave = SCNNode(geometry: SCNSphere(radius: 0.22))
            wave.scale = SCNVector3(1.06, 0.65, 1.06)
            wave.geometry?.firstMaterial = hair
            wave.position = SCNVector3(0, 1.97, 0.03)
            root.addChildNode(wave)
        }

        switch config.sombrero {
        case .sombrero:
            let brim = SCNNode(geometry: SCNCylinder(radius: 0.35, height: 0.03))
            brim.geometry?.firstMaterial = PBRMaterialFactory.mattePBR(UIColor(white: 0.14, alpha: 1))
            brim.position = SCNVector3(0, 2.00, 0)
            let crown = SCNNode(geometry: SCNCylinder(radius: 0.19, height: 0.15))
            crown.geometry?.firstMaterial = coat
            crown.position = SCNVector3(0, 2.08, 0)
            root.addChildNode(brim); root.addChildNode(crown)
        case .gorra:
            let visor = SCNNode(geometry: SCNCylinder(radius: 0.21, height: 0.03))
            visor.geometry?.firstMaterial = coat
            visor.position = SCNVector3(0, 1.98, 0.12)
            root.addChildNode(visor)
        case .corona:
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.18, pipeRadius: 0.032))
            ring.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 0.98, green: 0.80, blue: 0.28, alpha: 1), intensity: 0.9)
            ring.position = SCNVector3(0, 2.06, 0)
            root.addChildNode(ring)
        case .ninguno:
            break
        }

        root.addChildNode(plumbob)
        return (root, leftLeg, rightLeg, leftArm, rightArm, plumbob)
    }

    /// NPC RPG estilizado con anillo luminoso de misión (dorado) o tienda local (púrpura)
    static func makeNPCNode(isShop: Bool) -> SCNNode {
        let root = SCNNode()
        let skin = PBRMaterialFactory.mattePBR(UIColor(red: 0.86, green: 0.67, blue: 0.54, alpha: 1), roughness: 0.6)
        let coat = PBRMaterialFactory.mattePBR(
            isShop ? UIColor(red: 0.52, green: 0.20, blue: 0.72, alpha: 1) : UIColor(red: 0.14, green: 0.42, blue: 0.54, alpha: 1),
            roughness: 0.55
        )
        let pants = PBRMaterialFactory.mattePBR(UIColor(red: 0.14, green: 0.17, blue: 0.22, alpha: 1), roughness: 0.75)
        let hair = PBRMaterialFactory.mattePBR(UIColor(red: 0.16, green: 0.12, blue: 0.10, alpha: 1), roughness: 0.7)

        for lx: Float in [-0.13, 0.13] {
            let leg = SCNNode(geometry: SCNCapsule(capRadius: 0.10, height: 0.92))
            leg.geometry?.firstMaterial = pants
            leg.position = SCNVector3(lx, 0.48, 0)
            root.addChildNode(leg)
        }
        let torso = SCNNode(geometry: SCNCapsule(capRadius: 0.22, height: 0.78))
        torso.geometry?.firstMaterial = coat
        torso.position = SCNVector3(0, 1.24, 0)
        root.addChildNode(torso)

        let head = SCNNode(geometry: SCNSphere(radius: 0.20))
        head.geometry?.firstMaterial = skin
        head.position = SCNVector3(0, 1.82, 0)
        root.addChildNode(head)

        let cap = SCNNode(geometry: SCNSphere(radius: 0.21))
        cap.scale = SCNVector3(1.0, 0.78, 1.02)
        cap.geometry?.firstMaterial = hair
        cap.position = SCNVector3(0, 1.90, -0.02)
        root.addChildNode(cap)

        let ringCol = isShop ? UIColor(red: 0.76, green: 0.48, blue: 0.98, alpha: 1) : UIColor(red: 0.98, green: 0.80, blue: 0.28, alpha: 1)
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 1.9, pipeRadius: 0.09))
        ring.geometry?.firstMaterial = PBRMaterialFactory.emissive(ringCol, intensity: 1.5)
        ring.position = SCNVector3(0, 0.12, 0)
        root.addChildNode(ring)

        return root
    }

    static func makeSimsPlumbob(color: UIColor) -> SCNNode {
        let holder = SCNNode()
        let mat = PBRMaterialFactory.emissive(color, intensity: 1.45)
        let top = SCNCone(topRadius: 0.01, bottomRadius: 0.18, height: 0.34)
        top.firstMaterial = mat
        let topNode = SCNNode(geometry: top)
        topNode.position = SCNVector3(0, 0.17, 0)

        let bot = SCNCone(topRadius: 0.18, bottomRadius: 0.01, height: 0.34)
        bot.firstMaterial = mat
        let botNode = SCNNode(geometry: bot)
        botNode.position = SCNVector3(0, -0.17, 0)

        holder.addChildNode(topNode)
        holder.addChildNode(botNode)
        holder.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 2.8)))
        return holder
    }

    static func updatePlumbobColor(_ plumbob: SCNNode, state: Int) {
        let col: UIColor
        switch state {
        case 2: col = UIColor(red: 0.28, green: 0.94, blue: 0.48, alpha: 1)
        case 1: col = UIColor(red: 0.96, green: 0.78, blue: 0.28, alpha: 1)
        default: col = UIColor(red: 0.96, green: 0.34, blue: 0.38, alpha: 1)
        }
        let mat = PBRMaterialFactory.emissive(col, intensity: 1.45)
        for child in plumbob.childNodes {
            child.geometry?.firstMaterial = mat
        }
    }

    /// Hidroavión Costero Anfibio (inspirado en GTA 6: ala alta blanca/amarilla + 2 flotadores + hélice frontal)
    static func makeSeaplane() -> (root: SCNNode, propeller: SCNNode) {
        if let usdz = loadUSDZIfPresent(named: "Seaplane", targetHeight: 3.4) {
            return (usdz, SCNNode())
        }
        let root = SCNNode()
        let whiteBody = PBRMaterialFactory.carPaint(UIColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1))
        let yellowAccent = PBRMaterialFactory.carPaint(UIColor(red: 0.96, green: 0.77, blue: 0.16, alpha: 1))
        let glass = PBRMaterialFactory.tintedGlass()
        let floatMat = PBRMaterialFactory.mattePBR(UIColor(red: 0.20, green: 0.24, blue: 0.30, alpha: 1), roughness: 0.35, metalness: 0.75)

        let fuselage = SCNNode(geometry: SCNSphere(radius: 1.0))
        fuselage.scale = SCNVector3(0.95, 0.92, 3.6)
        fuselage.geometry?.firstMaterial = whiteBody
        fuselage.position = SCNVector3(0, 2.0, 0.2)
        root.addChildNode(fuselage)

        let cabin = SCNNode(geometry: SCNSphere(radius: 0.85))
        cabin.scale = SCNVector3(0.96, 0.78, 1.55)
        cabin.geometry?.firstMaterial = glass
        cabin.position = SCNVector3(0, 2.18, 1.28)
        root.addChildNode(cabin)

        let wing = SCNNode(geometry: SCNBox(width: 11.4, height: 0.16, length: 1.55, chamferRadius: 0.06))
        wing.geometry?.firstMaterial = whiteBody
        wing.position = SCNVector3(0, 2.82, 0.35)
        root.addChildNode(wing)

        for tipX: Float in [-5.1, 5.1] {
            let tip = SCNNode(geometry: SCNBox(width: 1.4, height: 0.18, length: 1.57, chamferRadius: 0.05))
            tip.geometry?.firstMaterial = yellowAccent
            tip.position = SCNVector3(tipX, 2.83, 0.35)
            root.addChildNode(tip)
        }

        let tailH = SCNNode(geometry: SCNBox(width: 3.6, height: 0.12, length: 0.85, chamferRadius: 0.04))
        tailH.geometry?.firstMaterial = yellowAccent
        tailH.position = SCNVector3(0, 2.2, -3.35)
        root.addChildNode(tailH)

        let rudder = SCNNode(geometry: SCNBox(width: 0.14, height: 1.38, length: 0.95, chamferRadius: 0.04))
        rudder.geometry?.firstMaterial = whiteBody
        rudder.position = SCNVector3(0, 2.82, -3.45)
        root.addChildNode(rudder)

        for px: Float in [-1.35, 1.35] {
            let pontoon = SCNNode(geometry: SCNCapsule(capRadius: 0.38, height: 5.4))
            pontoon.eulerAngles.x = .pi / 2
            pontoon.geometry?.firstMaterial = floatMat
            pontoon.position = SCNVector3(px, 0.42, 0.3)
            root.addChildNode(pontoon)

            for sz: Float in [-0.7, 0.9] {
                let strut = SCNNode(geometry: SCNCylinder(radius: 0.06, height: 1.45))
                strut.geometry?.firstMaterial = floatMat
                strut.position = SCNVector3(px * 0.85, 1.15, sz)
                root.addChildNode(strut)
            }
        }

        let nose = SCNNode(geometry: SCNSphere(radius: 0.56))
        nose.geometry?.firstMaterial = yellowAccent
        nose.position = SCNVector3(0, 1.98, 3.55)
        root.addChildNode(nose)

        let prop = SCNNode()
        prop.position = SCNVector3(0, 1.98, 4.16)
        let bladeMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.12, alpha: 1), roughness: 0.3, metalness: 0.8)
        let b1 = SCNNode(geometry: SCNBox(width: 2.0, height: 0.16, length: 0.05, chamferRadius: 0.02))
        b1.geometry?.firstMaterial = bladeMat
        let b2 = SCNNode(geometry: SCNBox(width: 0.16, height: 2.0, length: 0.05, chamferRadius: 0.02))
        b2.geometry?.firstMaterial = bladeMat
        prop.addChildNode(b1); prop.addChildNode(b2)
        root.addChildNode(prop)

        return (root, prop)
    }

    /// Helicóptero Panorámico Elqui Air con cabina de vidrio curvo y rotores giratorios
    static func makeHelicopter() -> (root: SCNNode, mainRotor: SCNNode, tailRotor: SCNNode) {
        if let usdz = loadUSDZIfPresent(named: "Helicopter", targetHeight: 3.4) {
            return (usdz, SCNNode(), SCNNode())
        }
        let root = SCNNode()
        let whiteBody = PBRMaterialFactory.carPaint(UIColor(red: 0.93, green: 0.95, blue: 0.98, alpha: 1))
        let goldAccent = PBRMaterialFactory.carPaint(UIColor(red: 0.90, green: 0.68, blue: 0.26, alpha: 1))
        let glass = PBRMaterialFactory.tintedGlass()
        let metal = PBRMaterialFactory.mattePBR(UIColor(white: 0.18, alpha: 1), roughness: 0.35, metalness: 0.85)

        let hull = SCNNode(geometry: SCNSphere(radius: 1.35))
        hull.scale = SCNVector3(1.0, 0.82, 2.05)
        hull.geometry?.firstMaterial = whiteBody
        hull.position = SCNVector3(0, 1.75, 0.25)
        root.addChildNode(hull)

        let cockpit = SCNNode(geometry: SCNSphere(radius: 1.12))
        cockpit.scale = SCNVector3(0.98, 0.74, 1.32)
        cockpit.geometry?.firstMaterial = glass
        cockpit.position = SCNVector3(0, 1.88, 1.32)
        root.addChildNode(cockpit)

        let stripe = SCNNode(geometry: SCNSphere(radius: 1.38))
        stripe.scale = SCNVector3(1.01, 0.18, 1.95)
        stripe.geometry?.firstMaterial = goldAccent
        stripe.position = SCNVector3(0, 1.56, 0.2)
        root.addChildNode(stripe)

        let tail = SCNNode(geometry: SCNCapsule(capRadius: 0.28, height: 5.0))
        tail.eulerAngles.x = .pi / 2
        tail.geometry?.firstMaterial = whiteBody
        tail.position = SCNVector3(0, 1.98, -3.2)
        root.addChildNode(tail)

        let fin = SCNNode(geometry: SCNBox(width: 0.14, height: 1.45, length: 0.88, chamferRadius: 0.05))
        fin.geometry?.firstMaterial = goldAccent
        fin.position = SCNVector3(0, 2.65, -5.45)
        root.addChildNode(fin)

        for sx: Float in [-1.1, 1.1] {
            let skid = SCNNode(geometry: SCNCapsule(capRadius: 0.075, height: 4.1))
            skid.eulerAngles.x = .pi / 2
            skid.geometry?.firstMaterial = metal
            skid.position = SCNVector3(sx, 0.22, 0.2)
            root.addChildNode(skid)
        }

        let mast = SCNNode(geometry: SCNCylinder(radius: 0.15, height: 0.7))
        mast.geometry?.firstMaterial = metal
        mast.position = SCNVector3(0, 3.05, 0.2)
        root.addChildNode(mast)

        let mainRotor = SCNNode()
        mainRotor.position = SCNVector3(0, 3.42, 0.2)
        let bladeMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.12, alpha: 1), roughness: 0.3, metalness: 0.7)
        let b1 = SCNNode(geometry: SCNBox(width: 7.4, height: 0.05, length: 0.26, chamferRadius: 0.02))
        b1.geometry?.firstMaterial = bladeMat
        let b2 = SCNNode(geometry: SCNBox(width: 0.26, height: 0.05, length: 7.4, chamferRadius: 0.02))
        b2.geometry?.firstMaterial = bladeMat
        mainRotor.addChildNode(b1); mainRotor.addChildNode(b2)
        root.addChildNode(mainRotor)

        let tailRotor = SCNNode()
        tailRotor.position = SCNVector3(0.22, 2.65, -5.45)
        let tb = SCNNode(geometry: SCNBox(width: 0.05, height: 1.45, length: 0.16, chamferRadius: 0.02))
        tb.geometry?.firstMaterial = bladeMat
        tailRotor.addChildNode(tb)
        root.addChildNode(tailRotor)

        return (root, mainRotor, tailRotor)
    }

    /// Drone Gigante Sky-Quad para pasajeros con 4 anillos neón y 4 hélices giratorias
    static func makeGiantDrone() -> (root: SCNNode, rotors: [SCNNode]) {
        if let usdz = loadUSDZIfPresent(named: "GiantDrone", targetHeight: 2.6) {
            return (usdz, [])
        }
        let root = SCNNode()
        let carbon = PBRMaterialFactory.carPaint(UIColor(red: 0.14, green: 0.18, blue: 0.24, alpha: 1))
        let glass = PBRMaterialFactory.tintedGlass()
        let neon = PBRMaterialFactory.emissive(UIColor(red: 0.20, green: 0.92, blue: 0.95, alpha: 1), intensity: 1.8)
        let bladeMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.14, alpha: 1), roughness: 0.25, metalness: 0.8)

        let pod = SCNNode(geometry: SCNSphere(radius: 1.35))
        pod.scale = SCNVector3(1.02, 0.68, 1.38)
        pod.geometry?.firstMaterial = carbon
        pod.position = SCNVector3(0, 1.45, 0)
        root.addChildNode(pod)

        let canopy = SCNNode(geometry: SCNSphere(radius: 1.10))
        canopy.scale = SCNVector3(0.95, 0.60, 1.12)
        canopy.geometry?.firstMaterial = glass
        canopy.position = SCNVector3(0, 1.62, 0.28)
        root.addChildNode(canopy)

        let offsets: [(Float, Float)] = [(-2.3, 2.1), (2.3, 2.1), (-2.3, -2.1), (2.3, -2.1)]
        var rotors: [SCNNode] = []
        for (ax, az) in offsets {
            let arm = SCNNode(geometry: SCNBox(width: CGFloat(abs(ax) + 0.5), height: 0.18, length: 0.24, chamferRadius: 0.06))
            arm.geometry?.firstMaterial = carbon
            arm.position = SCNVector3(ax * 0.5, 1.40, az * 0.5)
            root.addChildNode(arm)

            let shroud = SCNNode(geometry: SCNTorus(ringRadius: 1.02, pipeRadius: 0.08))
            shroud.geometry?.firstMaterial = neon
            shroud.position = SCNVector3(ax, 1.55, az)
            root.addChildNode(shroud)

            let rotor = SCNNode()
            rotor.position = SCNVector3(ax, 1.62, az)
            let bl = SCNNode(geometry: SCNBox(width: 1.8, height: 0.04, length: 0.18, chamferRadius: 0.02))
            bl.geometry?.firstMaterial = bladeMat
            rotor.addChildNode(bl)
            root.addChildNode(rotor)
            rotors.append(rotor)
        }
        return (root, rotors)
    }

    static func makeSportsCar(colorHex: String, usdzName: String = "SportsCar") -> SCNNode {
        if let usdz = loadUSDZIfPresent(named: usdzName, targetHeight: 1.45) { return usdz }

        let car = SCNNode()
        let paint = PBRMaterialFactory.carPaint(PBRMaterialFactory.color(from: colorHex))
        let glass = PBRMaterialFactory.tintedGlass()
        let tireMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.10, alpha: 1), roughness: 0.82)
        let rimMat = PBRMaterialFactory.mattePBR(UIColor(white: 0.82, alpha: 1), roughness: 0.18, metalness: 0.92)

        let body = SCNBox(width: 2.05, height: 0.68, length: 4.55, chamferRadius: 0.26)
        body.firstMaterial = paint
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, 0.62, 0)
        car.addChildNode(bodyNode)

        let cabin = SCNBox(width: 1.68, height: 0.56, length: 2.25, chamferRadius: 0.25)
        cabin.firstMaterial = glass
        let cabinNode = SCNNode(geometry: cabin)
        cabinNode.position = SCNVector3(0, 1.12, -0.22)
        car.addChildNode(cabinNode)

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

        for (wx, wz) in [(-1.02, 1.42), (1.02, 1.42), (-1.02, -1.42), (1.02, -1.42)] as [(Float, Float)] {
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

    static func makeUtilityPole(height: CGFloat = 6.5) -> SCNNode {
        let node = SCNNode()
        let concrete = PBRMaterialFactory.mattePBR(UIColor(white: 0.68, alpha: 1), roughness: 0.85)
        let wood = PBRMaterialFactory.mattePBR(UIColor(red: 0.45, green: 0.35, blue: 0.25, alpha: 1), roughness: 0.85)
        let pole = SCNNode(geometry: SCNCylinder(radius: 0.14, height: height))
        pole.geometry?.firstMaterial = concrete
        pole.position = SCNVector3(0, Float(height / 2), 0)
        let cross = SCNNode(geometry: SCNBox(width: 1.5, height: 0.14, length: 0.14, chamferRadius: 0.02))
        cross.geometry?.firstMaterial = wood
        cross.position = SCNVector3(0, Float(height - 0.35), 0)
        node.addChildNode(pole)
        node.addChildNode(cross)
        return node
    }

    /// Faro Monumental de La Serena a escala real 1:1 (~28 metros de altura)
    static func makeFaroMonumental() -> SCNNode {
        if let usdz = loadUSDZIfPresent(named: "FaroMonumental", targetHeight: 28) { return usdz }
        let node = SCNNode()
        let stone = PBRMaterialFactory.colonialLimestone(tint: UIColor(red: 0.94, green: 0.91, blue: 0.86, alpha: 1))
        let terra = PBRMaterialFactory.mattePBR(UIColor(red: 0.66, green: 0.28, blue: 0.20, alpha: 1), roughness: 0.78)

        let base = SCNNode(geometry: SCNBox(width: 18.0, height: 5.2, length: 18.0, chamferRadius: 0.3))
        base.geometry?.firstMaterial = stone
        base.position = SCNVector3(0, 2.6, 0)
        node.addChildNode(base)

        let deck = SCNNode(geometry: SCNBox(width: 11.0, height: 2.5, length: 11.0, chamferRadius: 0.2))
        deck.geometry?.firstMaterial = terra
        deck.position = SCNVector3(0, 6.4, 0)
        node.addChildNode(deck)

        let tower = SCNNode(geometry: SCNBox(width: 5.6, height: 17.0, length: 5.6, chamferRadius: 0.3))
        tower.geometry?.firstMaterial = stone
        tower.position = SCNVector3(0, 16.0, 0)
        node.addChildNode(tower)

        let topBalcony = SCNNode(geometry: SCNCylinder(radius: 3.6, height: 1.1))
        topBalcony.geometry?.firstMaterial = terra
        topBalcony.position = SCNVector3(0, 24.6, 0)
        node.addChildNode(topBalcony)

        let lantern = SCNNode(geometry: SCNCylinder(radius: 2.2, height: 2.8))
        lantern.geometry?.firstMaterial = PBRMaterialFactory.emissive(UIColor(red: 1.0, green: 0.92, blue: 0.62, alpha: 1), intensity: 2.2)
        lantern.position = SCNVector3(0, 26.4, 0)
        node.addChildNode(lantern)

        let dome = SCNNode(geometry: SCNCone(topRadius: 0.15, bottomRadius: 2.6, height: 2.6))
        dome.geometry?.firstMaterial = terra
        dome.position = SCNVector3(0, 29.0, 0)
        node.addChildNode(dome)

        return node
    }

    /// Cruz del Tercer Milenio (Coquimbo) a escala real 1:1 (93 metros de altura y brazos de 40 metros)
    static func makeCruzDelMilenio() -> SCNNode {
        if let usdz = loadUSDZIfPresent(named: "CruzDelMilenio", targetHeight: 93) { return usdz }
        let node = SCNNode()
        let concrete = PBRMaterialFactory.mattePBR(UIColor(red: 0.93, green: 0.95, blue: 0.97, alpha: 1), roughness: 0.46)
        let glow = PBRMaterialFactory.emissive(UIColor(red: 1.0, green: 0.95, blue: 0.80, alpha: 1), intensity: 1.5)

        let base = SCNNode(geometry: SCNBox(width: 28, height: 9.0, length: 28, chamferRadius: 0.5))
        base.geometry?.firstMaterial = concrete
        base.position = SCNVector3(0, 4.5, 0)
        node.addChildNode(base)

        let vTower = SCNNode(geometry: SCNBox(width: 8.5, height: 84, length: 8.5, chamferRadius: 0.45))
        vTower.geometry?.firstMaterial = concrete
        vTower.position = SCNVector3(0, 51.0, 0)
        node.addChildNode(vTower)

        let arms = SCNNode(geometry: SCNBox(width: 40.0, height: 7.5, length: 7.5, chamferRadius: 0.45))
        arms.geometry?.firstMaterial = concrete
        arms.position = SCNVector3(0, 71.0, 0)
        node.addChildNode(arms)

        let strip = SCNNode(geometry: SCNBox(width: 1.6, height: 76, length: 8.8, chamferRadius: 0.15))
        strip.geometry?.firstMaterial = glow
        strip.position = SCNVector3(0, 51.0, 0)
        node.addChildNode(strip)

        return node
    }
}
