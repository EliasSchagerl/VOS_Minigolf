//
//  ObserverCameraEntity.swift
//  Minigolf_Simulator
//
//  Überwachungskamera aus Grundformen: Halterung, schwenkbarer Kopf (Gehäuse, Objektiv,
//  rote Status-LED) und ein Blitz, der bei Ereignissen kurz aufleuchtet.
//  Ursprung: Befestigungspunkt der Halterung. Der Kopf blickt entlang seiner lokalen −Z-Achse.
//

import RealityKit
import UIKit

@MainActor
final class ObserverCameraEntity: Entity {

    /// Schwenk-/Neigegelenk; wird vom `ObserverCameraSystem` ausgerichtet.
    let head = Entity()
    /// Blitz vor dem Objektiv (Deckkraft 0 = aus).
    let flash: ModelEntity

    /// - Parameter hanging: `true` = Halterung zeigt nach oben (Deckenmontage).
    init(hanging: Bool) {
        flash = ModelEntity(mesh: .generateSphere(radius: 0.05),
                            materials: [UnlitMaterial(color: .white)])
        super.init()
        name = "observerCamera"
        build(hanging: hanging)
    }

    required convenience init() {
        self.init(hanging: true)
    }

    private func build(hanging: Bool) {
        let dark = SimpleMaterial(color: UIColor(white: 0.18, alpha: 1), roughness: 0.4, isMetallic: true)
        let light = SimpleMaterial(color: UIColor(white: 0.9, alpha: 1), roughness: 0.35, isMetallic: false)

        // Halterung: Stange vom Befestigungspunkt zum Gelenk.
        let armLength: Float = 0.25
        let arm = ModelEntity(mesh: .generateCylinder(height: armLength, radius: 0.015), materials: [dark])
        arm.position = [0, hanging ? -armLength / 2 : armLength / 2, 0]
        addChild(arm)

        head.name = "cameraHead"
        head.position = [0, hanging ? -armLength : armLength, 0]
        addChild(head)

        let body = ModelEntity(mesh: .generateBox(width: 0.13, height: 0.11, depth: 0.26, cornerRadius: 0.015),
                               materials: [light])
        head.addChild(body)

        let hood = ModelEntity(mesh: .generateBox(width: 0.15, height: 0.015, depth: 0.3),
                               materials: [dark])
        hood.position = [0, 0.063, -0.02]
        head.addChild(hood)

        // Objektiv entlang −Z (Zylinder steht standardmäßig entlang Y).
        let lens = ModelEntity(mesh: .generateCylinder(height: 0.04, radius: 0.04), materials: [dark])
        lens.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        lens.position = [0, 0, -0.145]
        head.addChild(lens)

        let glass = ModelEntity(mesh: .generateCylinder(height: 0.005, radius: 0.03),
                                materials: [SimpleMaterial(color: UIColor(red: 0.1, green: 0.15, blue: 0.3, alpha: 1),
                                                           roughness: 0.05, isMetallic: true)])
        glass.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        glass.position = [0, 0, -0.167]
        head.addChild(glass)

        let led = ModelEntity(mesh: .generateSphere(radius: 0.008), materials: [UnlitMaterial(color: .red)])
        led.name = "cameraLED"
        led.position = [0.045, 0.035, -0.131]
        head.addChild(led)

        flash.name = "cameraFlash"
        flash.position = [0, 0, -0.2]
        flash.components.set(OpacityComponent(opacity: 0))
        head.addChild(flash)
    }
}
