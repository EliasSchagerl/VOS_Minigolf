//
//  ResearcherEntity.swift
//  Minigolf_Simulator
//
//  Forscherfigur aus Grundformen: Beine, weißer Kittel (Capsule), Arme, Kopf mit Haaren
//  und Brille, Klemmbrett. Ursprung: zwischen den Füßen auf dem Boden.
//  Blickrichtung: lokale −Z-Achse (wie die Kameras).
//
//  Bewegliche Teile für das `ResearcherSystem`:
//  - `torso`     Drehpunkt an den Füßen (Vorbeugen, Hüpfen)
//  - `head`      Drehpunkt am Hals (Kopfschütteln, Nicken, Umschauen)
//  - `clipboard` Drehpunkt an den Händen (Notieren)
//

import RealityKit
import UIKit

@MainActor
final class ResearcherEntity: Entity {

    let torso = Entity()
    let head = Entity()
    let clipboard = Entity()

    init(hairColor: UIColor, skinColor: UIColor) {
        super.init()
        name = "researcher"
        build(hairColor: hairColor, skinColor: skinColor)
    }

    required convenience init() {
        self.init(hairColor: .brown, skinColor: UIColor(red: 0.93, green: 0.78, blue: 0.66, alpha: 1))
    }

    private func build(hairColor: UIColor, skinColor: UIColor) {
        let coat = SimpleMaterial(color: UIColor(white: 0.97, alpha: 1), roughness: 0.7, isMetallic: false)
        let trousers = SimpleMaterial(color: UIColor(red: 0.2, green: 0.22, blue: 0.3, alpha: 1), roughness: 0.8, isMetallic: false)
        let skin = SimpleMaterial(color: skinColor, roughness: 0.6, isMetallic: false)
        let black = SimpleMaterial(color: .black, roughness: 0.3, isMetallic: false)

        torso.name = "researcherTorso"
        addChild(torso)
        torso.components.set(GroundingShadowComponent(castsShadow: true))

        // Beine
        for x in [-0.09, 0.09] as [Float] {
            let leg = ModelEntity(mesh: .generateCylinder(height: 0.8, radius: 0.06), materials: [trousers])
            leg.position = [x, 0.4, 0]
            torso.addChild(leg)
            let shoe = ModelEntity(mesh: .generateBox(width: 0.1, height: 0.06, depth: 0.2, cornerRadius: 0.02), materials: [black])
            shoe.position = [x, 0.03, -0.04]
            torso.addChild(shoe)
        }

        // Kittel
        let body = Self.makeCapsule(height: 1.0, radius: 0.21, material: coat)
        body.position = [0, 1.08, 0]
        torso.addChild(body)

        // Arme halten das Klemmbrett vor der Brust
        for x in [-0.19, 0.19] as [Float] {
            let arm = Self.makeCapsule(height: 0.5, radius: 0.05, material: coat)
            arm.position = [x, 1.22, -0.13]
            arm.orientation = simd_quatf(angle: -1.0, axis: [1, 0, 0]) * simd_quatf(angle: x > 0 ? 0.25 : -0.25, axis: [0, 0, 1])
            torso.addChild(arm)
        }

        // Kopf mit Haaren und Brille
        head.name = "researcherHead"
        head.position = [0, 1.58, 0]
        torso.addChild(head)

        let face = ModelEntity(mesh: .generateSphere(radius: 0.12), materials: [skin])
        face.position = [0, 0.13, 0]
        head.addChild(face)

        let hair = ModelEntity(mesh: .generateSphere(radius: 0.125),
                               materials: [SimpleMaterial(color: hairColor, roughness: 0.9, isMetallic: false)])
        hair.position = [0, 0.17, 0.03]
        head.addChild(hair)

        for x in [-0.045, 0.045] as [Float] {
            let lens = ModelEntity(mesh: .generateCylinder(height: 0.006, radius: 0.033), materials: [black])
            lens.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
            lens.position = [x, 0.14, -0.112]
            head.addChild(lens)
        }
        let bridge = ModelEntity(mesh: .generateBox(width: 0.03, height: 0.006, depth: 0.006), materials: [black])
        bridge.position = [0, 0.145, -0.115]
        head.addChild(bridge)

        // Klemmbrett
        clipboard.name = "researcherClipboard"
        clipboard.position = [0, 1.08, -0.32]
        clipboard.orientation = simd_quatf(angle: 0.6, axis: [1, 0, 0])
        torso.addChild(clipboard)

        let board = ModelEntity(mesh: .generateBox(width: 0.24, height: 0.32, depth: 0.012, cornerRadius: 0.004),
                                materials: [SimpleMaterial(color: UIColor(red: 0.55, green: 0.37, blue: 0.2, alpha: 1),
                                                           roughness: 0.7, isMetallic: false)])
        clipboard.addChild(board)
        let paper = ModelEntity(mesh: .generatePlane(width: 0.2, height: 0.26),
                                materials: [SimpleMaterial(color: .white, roughness: 0.9, isMetallic: false)])
        // Papier auf der Seite, die zum Forscher (+Z) zeigt.
        paper.position = [0, -0.015, 0.007]
        clipboard.addChild(paper)
        let clip = ModelEntity(mesh: .generateBox(width: 0.08, height: 0.025, depth: 0.02),
                               materials: [SimpleMaterial(color: .gray, roughness: 0.3, isMetallic: true)])
        clip.position = [0, 0.15, 0.008]
        clipboard.addChild(clip)
    }

    /// Kapsel entlang Y (Gesamthöhe `height`) aus Zylinder und zwei Halbkugeln –
    /// RealityKit bietet `generateCapsule` nur als Kollisionsform, nicht als Mesh.
    private static func makeCapsule(height: Float, radius: Float, material: SimpleMaterial) -> Entity {
        let capsule = Entity()
        let cylinderHeight = max(height - 2 * radius, 0.001)
        capsule.addChild(ModelEntity(mesh: .generateCylinder(height: cylinderHeight, radius: radius), materials: [material]))
        for sign in [-1, 1] as [Float] {
            let cap = ModelEntity(mesh: .generateSphere(radius: radius), materials: [material])
            cap.position = [0, sign * cylinderHeight / 2, 0]
            capsule.addChild(cap)
        }
        return capsule
    }
}
