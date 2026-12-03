//
//  TrickShotInteraction.swift
//  Minigolf_Simulator
//
//  Bodenschlag mit Stoßwelle: Prüft, ob ein Schlag auf den Rasen nah genug am Ball war, und löst
//  im GameManager den Seismischen Putt (nah am Loch) oder den Bandenstoß (Ball an der Bande) aus.
//  Effekte des Seismischen Putts:
//  - Ringwelle, die sich vom Einschlagpunkt über den Rasen ausbreitet
//  - Rasenlupfer: vier Rasenstücke rund ums Loch heben sich kurz und kippen zum Loch
//  - Erd- und Grashalm-Partikel am Einschlagpunkt
//  Kamerablitze und Forscher-Reaktionen kommen über das Ereignis `trickShotUsed`.
//
//  Die Effekte sind rein visuell; die Kollision der Bahn bleibt flach. Der Ball wird
//  vom GameManager mit einem Hüpfer Richtung Loch geschickt.
//

import RealityKit
import UIKit

@MainActor
final class TrickShotInteraction {

    /// Maximaler Abstand Einschlagpunkt–Ball (X/Z), damit der Schlag zählt (m).
    static let slamRadius: Float = 0.4

    /// Löst den Trickschlag im GameManager aus; `true` bei Erfolg.
    var trigger: () -> Bool = { false }
    /// Löst den Bandenstoß im GameManager aus; `true` bei Erfolg.
    var triggerBorderRelease: () -> Bool = { false }

    private weak var course: Course?

    func attach(_ course: Course?) {
        self.course = course
    }

    /// Schlägerkopf hat auf den Rasen geschlagen (`impact` im Raum der Bahn).
    func slam(at impact: SIMD3<Float>) {
        guard let course else { return }
        let ball = course.ball.position
        let distance = simd_length(SIMD2<Float>(impact.x - ball.x, impact.z - ball.z))
        guard distance <= Self.slamRadius else { return }
        let ground = SIMD3<Float>(impact.x, course.groundHeight(atX: impact.x, z: impact.z), impact.z)

        if trigger() {
            // Seismischer Putt: volle Effekte inkl. Rasenlupfer am Loch
            playShockwave(at: ground, in: course.root)
            playTurfLift(around: course.hole.position, in: course.root)
            playDebris(at: ground, in: course.root)
        } else if triggerBorderRelease() {
            // Bandenstoß: Stoßwelle und Erde, der Ball hüpft von der Bande weg
            playShockwave(at: ground, in: course.root)
            playDebris(at: ground, in: course.root)
        }
    }

    // MARK: - Ringwelle

    private func playShockwave(at position: SIMD3<Float>, in root: Entity) {
        var material = UnlitMaterial(color: UIColor(red: 0.75, green: 0.9, blue: 0.5, alpha: 1))
        material.blending = .transparent(opacity: 0.55)
        let wave = ModelEntity(mesh: .generateCylinder(height: 0.003, radius: 1.0), materials: [material])
        wave.name = "trickShockwave"
        wave.position = position + [0, 0.004, 0]
        wave.scale = [0.05, 1, 0.05]
        wave.components.set(OpacityComponent(opacity: 1))
        root.addChild(wave)

        let duration: TimeInterval = 0.6
        var grown = wave.transform
        grown.scale = [0.75, 1, 0.75]
        wave.move(to: grown, relativeTo: root, duration: duration, timingFunction: .easeOut)

        let fade = FromToByAnimation<Float>(from: 1, to: 0, duration: duration, timing: .easeIn, bindTarget: .opacity)
        if let animation = try? AnimationResource.generate(with: fade) {
            wave.playAnimation(animation)
        }
        removeLater(wave, after: duration + 0.05)
    }

    // MARK: - Rasenlupfer

    /// Vier Rasenstücke rund ums Loch: Die äußere Kante hebt sich, der Rasen neigt sich zum Loch.
    private func playTurfLift(around hole: SIMD3<Float>, in root: Entity) {
        let innerRadius = GolfHoleEntity.radius + GolfHoleEntity.rimWidth + 0.006
        let stripLength: Float = 0.2
        let stripWidth: Float = 2 * innerRadius + 0.06
        let tilt: Float = 14 * .pi / 180
        let rise: Float = 0.015

        let material = SimpleMaterial(color: UIColor(red: 0.2, green: 0.6, blue: 0.25, alpha: 1), roughness: 0.9, isMetallic: false)

        for side in 0..<4 {
            let yaw = Float(side) * .pi / 2
            let outward = SIMD3<Float>(sin(yaw), 0, cos(yaw))

            // Drehpunkt an der Innenkante (am Loch); lokale +Z-Achse zeigt nach außen.
            let pivot = Entity()
            pivot.name = "trickTurfPivot"
            pivot.position = hole + outward * innerRadius + [0, 0.002, 0]
            pivot.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])

            let strip = ModelEntity(mesh: .generateBox(width: stripWidth, height: 0.012, depth: stripLength, cornerRadius: 0.003),
                                    materials: [material])
            strip.position = [0, 0.006, stripLength / 2]
            pivot.addChild(strip)
            root.addChild(pivot)

            var lifted = pivot.transform
            lifted.translation.y += rise
            lifted.rotation = pivot.orientation * simd_quatf(angle: -tilt, axis: [1, 0, 0])
            let rest = pivot.transform
            pivot.move(to: lifted, relativeTo: root, duration: 0.15, timingFunction: .easeOut)

            Task { [weak pivot, weak root] in
                try? await Task.sleep(for: .seconds(0.35))
                guard let pivot, let root else { return }
                pivot.move(to: rest, relativeTo: root, duration: 0.4, timingFunction: .easeIn)
            }
            removeLater(pivot, after: 0.8)
        }
    }

    // MARK: - Partikel

    private func playDebris(at position: SIMD3<Float>, in root: Entity) {
        let colorPairs: [(UIColor, UIColor)] = [
            (UIColor(red: 0.25, green: 0.6, blue: 0.2, alpha: 1), UIColor(red: 0.5, green: 0.8, blue: 0.3, alpha: 1)),
            (UIColor(red: 0.35, green: 0.22, blue: 0.1, alpha: 1), UIColor(red: 0.55, green: 0.38, blue: 0.2, alpha: 1))
        ]
        for colors in colorPairs {
            let debris = Entity()
            debris.name = "trickDebris"
            debris.position = position + [0, 0.01, 0]

            var particles = ParticleEmitterComponent()
            particles.emitterShape = .point
            particles.emissionDirection = [0, 1, 0]
            particles.speed = 1.1
            particles.speedVariation = 0.5
            particles.isEmitting = false
            particles.burstCount = 60
            particles.burstCountVariation = 15
            particles.mainEmitter.birthRate = 0
            particles.mainEmitter.spreadingAngle = .pi / 3
            particles.mainEmitter.lifeSpan = 0.9
            particles.mainEmitter.lifeSpanVariation = 0.3
            particles.mainEmitter.size = 0.008
            particles.mainEmitter.sizeVariation = 0.003
            particles.mainEmitter.acceleration = [0, -6, 0]
            particles.mainEmitter.angularSpeed = 6
            particles.mainEmitter.angularSpeedVariation = 8
            particles.mainEmitter.opacityCurve = .linearFadeOut
            particles.mainEmitter.color = .constant(.random(a: colors.0, b: colors.1))
            debris.components.set(particles)
            root.addChild(debris)

            if var emitter = debris.components[ParticleEmitterComponent.self] {
                emitter.burst()
                debris.components.set(emitter)
            }
            removeLater(debris, after: 2.0)
        }
    }

    // MARK: - Hilfen

    private func removeLater(_ entity: Entity, after seconds: TimeInterval) {
        Task { [weak entity] in
            try? await Task.sleep(for: .seconds(seconds))
            entity?.removeFromParent()
        }
    }
}
