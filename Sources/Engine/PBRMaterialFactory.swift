import SceneKit
import UIKit

enum PBRMaterialFactory {
    static func color(from hex: String, fallback: UIColor = .white) -> UIColor {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let val = UInt64(cleaned, radix: 16) else { return fallback }
        return UIColor(
            red: CGFloat((val >> 16) & 0xFF) / 255.0,
            green: CGFloat((val >> 8) & 0xFF) / 255.0,
            blue: CGFloat(val & 0xFF) / 255.0,
            alpha: 1.0
        )
    }

    /// Material PBR metálico para carrocería de autos (estilo GTA V con brillo real)
    static func carPaint(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.metalness.contents = 0.78
        m.roughness.contents = 0.14
        m.clearCoat.contents = 1.0
        m.clearCoatRoughness.contents = 0.06
        return m
    }

    static func tintedGlass() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = UIColor(red: 0.08, green: 0.15, blue: 0.22, alpha: 0.88)
        m.metalness.contents = 0.45
        m.roughness.contents = 0.05
        return m
    }

    static func mattePBR(_ color: UIColor, roughness: CGFloat = 0.78, metalness: CGFloat = 0.05) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.roughness.contents = roughness
        m.metalness.contents = metalness
        return m
    }

    static func emissive(_ color: UIColor, intensity: CGFloat = 1.6) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = color
        m.emission.contents = color
        m.emission.intensity = intensity
        m.roughness.contents = 0.2
        return m
    }

    /// Textura PBR de asfalto con líneas amarillas dobles y desgaste realista
    static func asphaltRoad() -> SCNMaterial {
        let img = renderImage(size: 512) { ctx, s in
            ctx.setFillColor(UIColor(red: 0.14, green: 0.16, blue: 0.18, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            for _ in 0..<4500 {
                let b = CGFloat.random(in: 0.10...0.24)
                ctx.setFillColor(UIColor(white: b, alpha: 0.35).cgColor)
                ctx.fill(CGRect(x: CGFloat.random(in: 0..<s), y: CGFloat.random(in: 0..<s), width: 2.5, height: 2.5))
            }
            // Líneas amarillas centrales dobles
            ctx.setFillColor(UIColor(red: 0.92, green: 0.76, blue: 0.25, alpha: 1).cgColor)
            ctx.fill(CGRect(x: s * 0.482, y: 0, width: 6, height: s))
            ctx.fill(CGRect(x: s * 0.506, y: 0, width: 6, height: s))
            // Bordes blancos
            ctx.setFillColor(UIColor(white: 0.9, alpha: 0.75).cgColor)
            ctx.fill(CGRect(x: 18, y: 0, width: 8, height: s))
            ctx.fill(CGRect(x: s - 26, y: 0, width: 8, height: s))
        }
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = img
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.roughness.contents = 0.62
        m.metalness.contents = 0.08
        return m
    }

    /// Piedra caliza colonial de La Serena (Faro, Catedral, San Francisco)
    static func colonialLimestone(tint: UIColor = UIColor(red: 0.80, green: 0.75, blue: 0.66, alpha: 1)) -> SCNMaterial {
        let img = renderImage(size: 512) { ctx, s in
            ctx.setFillColor(tint.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            let rows = 10, cols = 5
            let rh = s / CGFloat(rows), cw = s / CGFloat(cols)
            for r in 0..<rows {
                let offset = (r % 2 == 0) ? 0 : cw * 0.5
                for c in -1...cols {
                    let rect = CGRect(x: CGFloat(c) * cw + offset, y: CGFloat(r) * rh, width: cw - 3, height: rh - 3)
                    let shade = CGFloat.random(in: -0.05...0.05)
                    ctx.setFillColor(UIColor(white: max(0, min(1, 0.5 + shade)), alpha: 0.12).cgColor)
                    ctx.fill(rect)
                }
            }
            ctx.setStrokeColor(UIColor(white: 0.25, alpha: 0.35).cgColor)
            ctx.setLineWidth(2)
            for r in 0...rows {
                let y = CGFloat(r) * rh
                ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: s, y: y))
            }
            ctx.strokePath()
        }
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = img
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.roughness.contents = 0.84
        return m
    }

    /// Fachada de edificios modernos de Av. del Mar con balcones y ventanales con reflejo
    static func modernCoastalFacade() -> SCNMaterial {
        let img = renderImage(size: 512) { ctx, s in
            ctx.setFillColor(UIColor(red: 0.84, green: 0.87, blue: 0.90, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            for row in 0..<6 {
                let y = CGFloat(row) * 84 + 10
                ctx.setFillColor(UIColor(red: 0.65, green: 0.70, blue: 0.75, alpha: 1).cgColor)
                ctx.fill(CGRect(x: 0, y: y + 58, width: s, height: 12))
                for col in 0..<4 {
                    let x = CGFloat(col) * 124 + 16
                    let lit = (row + col) % 3 == 0
                    ctx.setFillColor((lit ? UIColor(red: 0.97, green: 0.82, blue: 0.48, alpha: 1) : UIColor(red: 0.14, green: 0.28, blue: 0.40, alpha: 1)).cgColor)
                    ctx.fill(CGRect(x: x, y: y, width: 92, height: 54))
                }
            }
        }
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = img
        m.roughness.contents = 0.28
        m.metalness.contents = 0.35
        return m
    }

    /// Agua del Pacífico con alto brillo especular (refleja el cielo HDR automáticamente en Metal!)
    static func pacificOcean() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = UIColor(red: 0.03, green: 0.20, blue: 0.32, alpha: 0.94)
        m.metalness.contents = 0.55
        m.roughness.contents = 0.07
        m.clearCoat.contents = 0.9
        m.clearCoatRoughness.contents = 0.04
        return m
    }

    private static func renderImage(size: CGFloat, draw: (CGContext, CGFloat) -> Void) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in draw(ctx.cgContext, size) }
    }
}
