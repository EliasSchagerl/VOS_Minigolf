//
//  ThiefEntity.swift
//  Minigolf_Simulator
//
//  Dieb: flinker, lila Wicht auf dünnen Beinen mit einem großen gelben Auge und einem
//  Beutel auf dem Rücken, in dem er den gestohlenen Ball davonträgt.
//  Ursprung: zwischen den Füßen auf dem Boden. Blickrichtung: lokale −Z-Achse.
//
//  Das Trippeln der Beine übernimmt der `BossFightController`.
//

import RealityKit
import UIKit

@MainActor
final class ThiefEntity: Entity {

    /// Trefferradius.
    static let radius: Float = 0.1
    /// Körpermitte über dem Boden.
    static let bodyHeight: Float = 0.2

    /// Zwei Beine – werden beim Laufen gegeneinander geschwungen.
    let legs: [Entity]
    /// Punkt im Beutel, an dem der gestohlene Ball sitzt (lokal).
    let carryOffset: SIMD3<Float> = [0, 0.27, 0.07]

    required init() {
        let purple = SimpleMaterial(color: UIColor(red: 0.5, green: 0.2, blue: 0.75, alpha: 1), roughness: 0.4, isMetallic: false)
        let dark = SimpleMaterial(color: UIColor(red: 0.2, green: 0.08, blue: 0.3, alpha: 1), roughness: 0.6, isMetallic: false)

        var legPivots: [Entity] = []
        for x in [-0.035, 0.035] as [Float] {
            let pivot = Entity()
            pivot.position = [x, Self.bodyHeight - 0.05, 0]
            let leg = ModelEntity(mesh: .generateCylinder(height: Self.bodyHeight - 0.05, radius: 0.008), materials: [dark])
            leg.position = [0, -(Self.bodyHeight - 0.05) / 2, 0]
            pivot.addChild(leg)
            let foot = ModelEntity(mesh: .generateBox(width: 0.03, height: 0.012, depth: 0.05, cornerRadius: 0.005), materials: [dark])
            foot.position = [0, -(Self.bodyHeight - 0.05), -0.015]
            pivot.addChild(foot)
            legPivots.append(pivot)
        }
        legs = legPivots

        super.init()
        name = "thief"
        legs.forEach { addChild($0) }

        // Körper
        let body = ModelEntity(mesh: .generateSphere(radius: 0.07), materials: [purple])
        body.scale = [1, 1.15, 1]
        body.position = [0, Self.bodyHeight, 0]
        addChild(body)

        // Großes gelbes Auge vorn
        let eye = ModelEntity(mesh: .generateSphere(radius: 0.032), materials: [UnlitMaterial(color: UIColor(red: 1, green: 0.85, blue: 0.1, alpha: 1))])
        eye.position = [0, Self.bodyHeight + 0.025, -0.058]
        addChild(eye)
        let pupil = ModelEntity(mesh: .generateSphere(radius: 0.014), materials: [UnlitMaterial(color: .black)])
        pupil.position = [0, Self.bodyHeight + 0.025, -0.086]
        addChild(pupil)

        // Zwei Fühler
        for x in [-0.025, 0.025] as [Float] {
            let antenna = ModelEntity(mesh: .generateCylinder(height: 0.07, radius: 0.004), materials: [dark])
            antenna.position = [x, Self.bodyHeight + 0.1, -0.01]
            antenna.orientation = simd_quatf(angle: x < 0 ? 0.3 : -0.3, axis: [0, 0, 1])
            addChild(antenna)
            let tip = ModelEntity(mesh: .generateSphere(radius: 0.01), materials: [purple])
            tip.position = [x * 2.3, Self.bodyHeight + 0.135, -0.01]
            addChild(tip)
        }

        // Beutel auf dem Rücken (offen nach oben – dort sitzt der Ball)
        let sack = ModelEntity(mesh: .generateSphere(radius: 0.05),
                               materials: [SimpleMaterial(color: UIColor(red: 0.55, green: 0.4, blue: 0.22, alpha: 1), roughness: 0.9, isMetallic: false)])
        sack.scale = [1, 0.8, 1]
        sack.position = [0, Self.bodyHeight + 0.02, 0.07]
        addChild(sack)

        components.set(GroundingShadowComponent(castsShadow: true))
    }
}
