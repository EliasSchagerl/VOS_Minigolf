//
//  SlimeBlobEntity.swift
//  Minigolf_Simulator
//
//  Schleim-Blob: ausgebrochenes Versuchsobjekt, das über die Bahn kriecht und den Ball schubst.
//  Halbtransparenter grüner, abgeflachter Tropfen mit zwei Augen.
//  Ursprung: Mitte der Unterseite (liegt auf dem Boden). Blickrichtung: lokale −Z-Achse.
//
//  Das Wabbeln (Stauchen/Strecken) übernimmt der `CreatureManager` über `body`.
//

import RealityKit
import UIKit

@MainActor
final class SlimeBlobEntity: Entity {

    /// Radius des Blobs in X/Z (für Treffer und Ball-Kontakt).
    static let radius: Float = 0.07
    /// Höhe des Blobs.
    static let height: Float = 0.08

    /// Körper inkl. Augen – wird zum Wabbeln skaliert.
    let body = Entity()

    required init() {
        super.init()
        name = "slimeBlob"

        var slime = PhysicallyBasedMaterial()
        slime.baseColor = .init(tint: UIColor(red: 0.35, green: 0.95, blue: 0.3, alpha: 1))
        slime.roughness = 0.15
        slime.clearcoat = 1.0
        slime.blending = .transparent(opacity: 0.8)
        slime.emissiveColor = .init(color: UIColor(red: 0.1, green: 0.4, blue: 0.05, alpha: 1))
        slime.emissiveIntensity = 0.6

        body.name = "blobBody"
        addChild(body)

        // Abgeflachte Kugel als Tropfenkörper
        let blob = ModelEntity(mesh: .generateSphere(radius: Self.radius), materials: [slime])
        blob.scale = [1, Self.height / (2 * Self.radius), 1]
        blob.position = [0, Self.height / 2, 0]
        body.addChild(blob)

        // Augen auf der Vorderseite (−Z)
        let white = SimpleMaterial(color: .white, roughness: 0.3, isMetallic: false)
        let black = UnlitMaterial(color: .black)
        for x in [-0.025, 0.025] as [Float] {
            let eye = ModelEntity(mesh: .generateSphere(radius: 0.016), materials: [white])
            eye.position = [x, Self.height * 0.75, -Self.radius * 0.72]
            body.addChild(eye)
            let pupil = ModelEntity(mesh: .generateSphere(radius: 0.008), materials: [black])
            pupil.position = [x, Self.height * 0.75, -Self.radius * 0.72 - 0.011]
            body.addChild(pupil)
        }

        components.set(GroundingShadowComponent(castsShadow: true))
    }
}
