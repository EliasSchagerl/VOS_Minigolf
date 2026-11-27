//
//  ConfettiEntity.swift
//  Minigolf_Simulator
//
//  Einfacher Konfetti-Burst mit `ParticleEmitterComponent`.
//  Dient in Phase 3 als sichtbarer Auslöse-Test für den Hebel und kann später
//  z. B. beim Einlochen wiederverwendet werden.
//

import RealityKit
import UIKit

@MainActor
final class ConfettiEntity: Entity {

    /// Farbpaare; pro Paar ein Emitter, innerhalb des Paares wird zufällig gemischt.
    private static let colorPairs: [(UIColor, UIColor)] = [
        (.systemRed, .systemYellow),
        (.systemBlue, .systemGreen),
        (.systemPink, .systemCyan),
        (.systemOrange, .systemPurple)
    ]

    private var emitters: [Entity] = []

    required init() {
        super.init()
        name = "confetti"
        for pair in Self.colorPairs {
            let emitter = Entity()
            emitter.components.set(Self.makeEmitter(colors: pair))
            addChild(emitter)
            emitters.append(emitter)
        }
    }

    /// Schießt einmal Konfetti nach oben, das anschließend herabrieselt.
    func burst() {
        for emitter in emitters {
            guard var particles = emitter.components[ParticleEmitterComponent.self] else { continue }
            particles.burst()
            emitter.components.set(particles)
        }
    }

    private static func makeEmitter(colors: (UIColor, UIColor)) -> ParticleEmitterComponent {
        var particles = ParticleEmitterComponent()
        particles.emitterShape = .point
        particles.emissionDirection = [0, 1, 0]
        particles.speed = 1.6
        particles.speedVariation = 0.6
        particles.isEmitting = false          // nur per burst()
        particles.burstCount = 120
        particles.burstCountVariation = 30

        particles.mainEmitter.birthRate = 0
        particles.mainEmitter.spreadingAngle = .pi / 3
        particles.mainEmitter.lifeSpan = 3.0
        particles.mainEmitter.lifeSpanVariation = 0.8
        particles.mainEmitter.size = 0.012
        particles.mainEmitter.sizeVariation = 0.004
        particles.mainEmitter.acceleration = [0, -1.2, 0]  // sanftes Herabrieseln
        particles.mainEmitter.dampingFactor = 1.5
        particles.mainEmitter.angularSpeed = 4
        particles.mainEmitter.angularSpeedVariation = 6
        particles.mainEmitter.opacityCurve = .linearFadeOut
        particles.mainEmitter.color = .constant(.random(a: colors.0, b: colors.1))
        return particles
    }
}
