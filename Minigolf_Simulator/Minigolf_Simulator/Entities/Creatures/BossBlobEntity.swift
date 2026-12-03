//
//  BossBlobEntity.swift
//  Minigolf_Simulator
//
//  Riesen-Blob: Boss der Bahn 3. Ein großer, dunkelgrüner Schleim-Tropfen mit wütenden
//  Augen und einer Krone aus Laborkolben. Muss fünfmal mit dem Ball getroffen werden.
//  Ursprung: Mitte der Unterseite (liegt auf dem Boden). Blickrichtung: lokale −Z-Achse.
//
//  Wabbeln, Schrumpfen und Treffer-Zucken übernimmt der `BossFightController`.
//

import RealityKit
import UIKit

@MainActor
final class BossBlobEntity: Entity {

    /// Radius bei voller Größe (X/Z).
    static let radius: Float = 0.35
    /// Höhe bei voller Größe.
    static let height: Float = 0.42

    /// Körper inkl. Gesicht und Krone – wird zum Wabbeln/Zucken skaliert.
    let body = Entity()
    private let slime: ModelEntity
    private let normalMaterial: PhysicallyBasedMaterial
    private let hitMaterial: UnlitMaterial

    required init() {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: UIColor(red: 0.2, green: 0.75, blue: 0.2, alpha: 1))
        material.roughness = 0.12
        material.clearcoat = 1.0
        material.blending = .transparent(opacity: 0.85)
        material.emissiveColor = .init(color: UIColor(red: 0.05, green: 0.3, blue: 0.05, alpha: 1))
        material.emissiveIntensity = 0.8
        normalMaterial = material
        hitMaterial = UnlitMaterial(color: UIColor(red: 1, green: 0.35, blue: 0.3, alpha: 1))

        slime = ModelEntity(mesh: .generateSphere(radius: Self.radius), materials: [material])
        super.init()
        name = "bossBlob"

        addChild(body)
        slime.scale = [1, Self.height / (2 * Self.radius), 1]
        slime.position = [0, Self.height / 2, 0]
        body.addChild(slime)

        buildFace()
        buildCrown()
        components.set(GroundingShadowComponent(castsShadow: true))
    }

    /// Kurz rot aufleuchten (Treffer).
    func showHit(_ isHit: Bool) {
        slime.model?.materials = isHit ? [hitMaterial] : [normalMaterial]
    }

    private func buildFace() {
        let white = SimpleMaterial(color: .white, roughness: 0.3, isMetallic: false)
        let red = UnlitMaterial(color: UIColor(red: 0.9, green: 0.1, blue: 0.05, alpha: 1))
        let dark = SimpleMaterial(color: UIColor(white: 0.05, alpha: 1), roughness: 0.6, isMetallic: false)
        let eyeY = Self.height * 0.68
        let front = -Self.radius * 0.78

        for x in [-0.1, 0.1] as [Float] {
            let eye = ModelEntity(mesh: .generateSphere(radius: 0.06), materials: [white])
            eye.position = [x, eyeY, front]
            body.addChild(eye)
            let iris = ModelEntity(mesh: .generateSphere(radius: 0.028), materials: [red])
            iris.position = [x, eyeY, front - 0.045]
            body.addChild(iris)

            // Wütende Augenbraue, nach innen abfallend
            let brow = ModelEntity(mesh: .generateBox(width: 0.11, height: 0.02, depth: 0.02, cornerRadius: 0.006),
                                   materials: [dark])
            brow.position = [x, eyeY + 0.075, front - 0.02]
            brow.orientation = simd_quatf(angle: x < 0 ? -0.35 : 0.35, axis: [0, 0, 1])
            body.addChild(brow)
        }

        // Breites Maul
        let mouth = ModelEntity(mesh: .generateBox(width: 0.2, height: 0.035, depth: 0.03, cornerRadius: 0.015),
                                materials: [dark])
        mouth.position = [0, Self.height * 0.38, -Self.radius * 0.86]
        body.addChild(mouth)
    }

    private func buildCrown() {
        // Drei Laborkolben als „Krone“ – der Boss hat sich selbst gekrönt.
        let liquids: [UIColor] = [.systemPurple, .systemOrange, .systemTeal]
        for (index, color) in liquids.enumerated() {
            var glass = PhysicallyBasedMaterial()
            glass.baseColor = .init(tint: color)
            glass.blending = .transparent(opacity: 0.75)
            glass.roughness = 0.1
            let flask = ModelEntity(mesh: .generateCone(height: 0.09, radius: 0.04), materials: [glass])
            let x = Float(index - 1) * 0.08
            flask.position = [x, Self.height + 0.03 - abs(x) * 0.3, 0.02]
            body.addChild(flask)
        }
    }
}
