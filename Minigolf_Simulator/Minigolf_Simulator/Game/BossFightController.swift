//
//  BossFightController.swift
//  Minigolf_Simulator
//
//  Bahn 3 „Boss“:
//
//  Riesen-Blob
//  - wandert langsam durch die Mitte der Arena und wabbelt
//  - wird er vom ROLLENDEN BALL getroffen (≥ 0,25 m/s), verliert er einen Lebenspunkt
//    (5 insgesamt), leuchtet rot auf, zuckt, schrumpft und spaltet einen kleinen Blob ab;
//    der Ball prallt von ihm ab
//  - bei 0 Lebenspunkten zerplatzt er, das Loch öffnet sich
//  - stößt einen Ball, den er berührt, kräftig weg (≥ 1,2 m/s, kein Schlag) und setzt ihn bei
//    Überlappung sofort an seine Oberfläche – der Ball kann nie im Boss stecken bleiben
//  - plant seine Wege so, dass er nicht durch den Ball läuft
//
//  Dieb
//  - taucht in Abständen am Rand der Arena auf, sobald der Ball still liegt
//  - läuft zum Ball, schnappt ihn und trägt ihn zum nächsten Rand
//  - trifft ihn der Schläger (Kopf oder Schaft) → zerplatzt, der Ball fällt an Ort und Stelle
//  - erreicht er den Rand → Strafschlag, Ball zurück an die letzte Ruheposition
//
//  Alles pausiert, während die Welt zum Ball gleitet. Gerechnet wird im Raum der Bahn.
//

import RealityKit
import UIKit

@MainActor
final class BossFightController {

    // MARK: - Einstellungen

    enum Config {
        // Boss
        static let bossSpeed: Float = 0.12
        static let bossWanderInterval: ClosedRange<Double> = 3...5
        /// Abstand des Wanderbereichs zum Rand.
        static let bossWanderInset: Float = 0.55
        /// Mindest-Ballgeschwindigkeit für einen Treffer (m/s).
        static let minHitSpeed: Float = 0.25
        static let hitCooldown: Double = 0.6
        /// Energieerhalt beim Abprallen.
        static let bounceRestitution: Float = 0.75
        /// Endgröße bei 1 Lebenspunkt (Anteil der vollen Größe).
        static let minScale: Float = 0.55
        /// Mindestgeschwindigkeit, mit der der Boss einen Ball wegstößt, den er berührt (m/s).
        static let shoveSpeed: Float = 1.2
        /// Freiraum, den der Boss beim Wandern zum Ball halten will (zusätzlich zum Kontaktabstand).
        static let ballAvoidMargin: Float = 0.12

        // Dieb
        static let thiefFirstDelay: Double = 6
        static let thiefInterval: ClosedRange<Double> = 10...15
        static let thiefSpeed: Float = 0.5
        static let thiefCarrySpeed: Float = 0.35
        static let thiefMinSpawnDistance: Float = 0.8
        /// So weit hinter der Bande ist der Dieb „entkommen“.
        static let thiefEscapeDistance: Float = 0.25
    }

    // MARK: - Zustand

    private enum ThiefPhase {
        case approaching
        case carrying(exit: SIMD3<Float>)
    }

    private struct Thief {
        let entity: ThiefEntity
        var phase: ThiefPhase = .approaching
        var age: Double = 0
    }

    private weak var course: Course?
    private var boss: BossBlobEntity?
    private var bossWanderTarget: SIMD3<Float>?
    private var bossNextWander: Double = 0
    private var bossHitCooldown: Double = 0
    private var bossFlashRemaining: Double = 0
    private var thief: Thief?
    private var nextThiefTime: Double = Config.thiefFirstDelay
    private var elapsed: Double = 0

    // MARK: - Steuerung

    /// Neue Bahn: Auf der Boss-Bahn den Riesen-Blob aufstellen, sonst nichts tun.
    func attach(_ course: Course?) {
        clear()
        self.course = course
        elapsed = 0
        nextThiefTime = Config.thiefFirstDelay
        guard let course, course.layout == .boss else { return }

        let boss = BossBlobEntity()
        let center = course.layout.surfaceCenter
        boss.position = [center.x, CourseBuilder.turfTopY, center.z]
        course.root.addChild(boss)
        course.bossPosition = boss.position
        self.boss = boss
        // Putter zeigt jetzt auf den Boss.
        CourseBuilder.placeClubBehindBall(in: course)
    }

    func clear() {
        boss?.removeFromParent()
        boss = nil
        thief?.entity.removeFromParent()
        thief = nil
        bossWanderTarget = nil
    }

    /// Pro Frame aufrufen.
    func update(deltaTime: Double, game: GameManager, creatures: CreatureManager) {
        guard let course, course.layout == .boss, game.state.hasCourse,
              game.state != .holed, !game.isWorldMoving else { return }
        elapsed += deltaTime

        if let boss {
            updateBoss(boss, deltaTime: deltaTime, course: course, game: game, creatures: creatures)
        }
        updateThief(deltaTime: deltaTime, course: course, game: game)
    }

    // MARK: - Boss

    private func updateBoss(_ boss: BossBlobEntity, deltaTime: Double, course: Course,
                            game: GameManager, creatures: CreatureManager) {
        let t = Float(elapsed)
        bossHitCooldown = max(0, bossHitCooldown - deltaTime)

        // Größe nach Lebenspunkten, dazu Wabbeln bzw. Zucken nach einem Treffer
        let health = Float(game.bossHealth ?? GameManager.bossMaxHealth)
        let size = Config.minScale + (1 - Config.minScale) * (health - 1) / Float(GameManager.bossMaxHealth - 1)
        boss.scale = .init(repeating: max(size, Config.minScale))
        if bossFlashRemaining > 0 {
            bossFlashRemaining -= deltaTime
            let jolt = sin(Float(bossFlashRemaining) * 60) * 0.15
            boss.body.scale = [1 + jolt, 1 - jolt, 1 + jolt]
            if bossFlashRemaining <= 0 { boss.showHit(false) }
        } else {
            let wobble = sin(t * 3)
            boss.body.scale = [1 + 0.05 * wobble, 1 - 0.07 * wobble, 1 + 0.05 * wobble]
        }

        // Wandern – möglichst ohne durch den Ball zu laufen
        let bossRadius = BossBlobEntity.radius * boss.scale.x
        let contact = bossRadius + GolfBallEntity.radius
        let ballXZ = SIMD2<Float>(course.ball.position.x, course.ball.position.z)
        if bossWanderTarget == nil || elapsed >= bossNextWander {
            bossWanderTarget = randomWanderTarget(course: course, from: boss.position, avoiding: ballXZ,
                                                  clearance: contact + Config.ballAvoidMargin)
            bossNextWander = elapsed + Double.random(in: Config.bossWanderInterval)
        }
        var position = boss.position
        if let target = bossWanderTarget {
            let delta = SIMD2<Float>(target.x - position.x, target.z - position.z)
            let distance = simd_length(delta)
            let toBall = ballXZ - SIMD2<Float>(position.x, position.z)
            let ballAhead = distance > 0.02 && simd_dot(delta / distance, toBall) > 0
                && simd_length(toBall) < contact + Config.ballAvoidMargin
            if ballAhead {
                // Ball liegt direkt im Weg: neues Ziel suchen statt hineinzulaufen.
                bossWanderTarget = nil
            } else if distance > 0.02 {
                let direction = delta / distance
                let step = min(Config.bossSpeed * Float(deltaTime), distance)
                position.x += direction.x * step
                position.z += direction.y * step
                boss.position = position
                let desired = simd_quatf(angle: CourseBuilder.yaw(facing: direction), axis: [0, 1, 0])
                boss.orientation = simd_slerp(boss.orientation, desired, 1 - exp(-3 * Float(deltaTime)))
            } else {
                bossWanderTarget = nil
            }
        }
        course.bossPosition = position

        // Kontakt mit dem Ball (nicht, solange der Dieb ihn trägt)
        guard game.state == .aiming || game.state == .ballRolling else { return }
        let ball = course.ball
        let offset = SIMD2<Float>(ball.position.x - position.x, ball.position.z - position.z)
        let distance = simd_length(offset)
        guard distance < contact else { return }

        let normal = distance > 0.001 ? offset / distance : SIMD2<Float>(0, 1)
        let velocity = ball.velocity
        let flat = SIMD2<Float>(velocity.x, velocity.z)
        let approaching = simd_dot(flat, normal) < 0

        // Der Ball darf nie im Boss stecken: sofort an die Oberfläche setzen (innerhalb der Arena).
        let bounds = course.ballBounds
        let surfaceXZ = SIMD2<Float>(position.x, position.z) + normal * (contact + 0.005)
        ball.position = [min(max(surfaceXZ.x, bounds.min.x), bounds.max.x),
                         ball.position.y,
                         min(max(surfaceXZ.y, bounds.min.y), bounds.max.y)]

        if game.state == .ballRolling, approaching, simd_length(flat) >= Config.minHitSpeed, bossHitCooldown == 0 {
            // Treffer: abprallen lassen, Lebenspunkt abziehen
            let reflected = (flat - 2 * simd_dot(flat, normal) * normal) * Config.bounceRestitution
            ball.launch(velocity: [reflected.x, velocity.y, reflected.y])
            bossHitCooldown = Config.hitCooldown
            bossFlashRemaining = 0.35
            boss.showHit(true)
            game.bossHit()

            if (game.bossHealth ?? 0) <= 0 {
                defeatBoss(boss, course: course, game: game)
            } else {
                // Kleiner Blob spaltet sich ab – auf der dem Ball abgewandten Seite.
                let away = position - SIMD3<Float>(normal.x, 0, normal.y) * (bossRadius + 0.12)
                creatures.spawnBlob(at: away, game: game)
            }
        } else if game.state == .ballRolling {
            // Zu langsam für einen Treffer oder schon auf dem Rückweg: kräftig wegstoßen.
            let outward = simd_dot(flat, normal)
            let tangential = flat - outward * normal
            let shoved = tangential * 0.6 + normal * max(outward, Config.shoveSpeed)
            ball.launch(velocity: [shoved.x, velocity.y, shoved.y])
        } else if game.state == .aiming {
            // Ruhender Ball im Weg: kräftig wegstoßen (kein Schlag)
            let push = normal * Config.shoveSpeed
            game.nudgeBall(velocity: [push.x, 0, push.y])
        }
    }

    private func defeatBoss(_ boss: BossBlobEntity, course: Course, game: GameManager) {
        self.boss = nil
        pop(boss, colors: (UIColor(red: 0.2, green: 0.8, blue: 0.2, alpha: 1), UIColor(red: 0.8, green: 1, blue: 0.4, alpha: 1)),
            count: 300, in: course.root)
        game.bossDefeated()
    }

    /// Zufälliges Wanderziel in der Mitte der Arena, dessen Weg nicht durch den Ball führt.
    private func randomWanderTarget(course: Course, from start: SIMD3<Float>,
                                    avoiding ball: SIMD2<Float>, clearance: Float) -> SIMD3<Float> {
        let bounds = course.ballBounds
        let inset = Config.bossWanderInset
        let origin = SIMD2<Float>(start.x, start.z)
        var fallback = SIMD3<Float>(origin.x, CourseBuilder.turfTopY, origin.y)

        for attempt in 0..<12 {
            let x = Float.random(in: (bounds.min.x + inset)...(bounds.max.x - inset))
            let z = Float.random(in: (bounds.min.y + inset)...(bounds.max.y - inset))
            let target = SIMD2<Float>(x, z)
            if attempt == 0 { fallback = [x, CourseBuilder.turfTopY, z] }
            if Self.distance(from: ball, toSegment: origin, target) > clearance {
                return [x, CourseBuilder.turfTopY, z]
            }
        }
        return fallback
    }

    // MARK: - Dieb

    private func updateThief(deltaTime: Double, course: Course, game: GameManager) {
        // Auftauchen, sobald der Ball still liegt
        if thief == nil {
            guard game.state == .aiming, elapsed >= nextThiefTime,
                  let spawn = thiefSpawnPoint(course: course) else { return }
            let entity = ThiefEntity()
            entity.position = spawn
            course.root.addChild(entity)
            thief = Thief(entity: entity)
            game.creatureSpawned(.thief)
            return
        }
        guard var thief else { return }
        thief.age += deltaTime
        let entity = thief.entity
        let ball = course.ball

        // Trippeln
        let swing = sin(Float(thief.age) * 18) * 0.5
        entity.legs[0].orientation = simd_quatf(angle: swing, axis: [1, 0, 0])
        entity.legs[1].orientation = simd_quatf(angle: -swing, axis: [1, 0, 0])

        // Treffer durch den Schläger (Kopf oder Schaft)?
        let center = entity.position + [0, ThiefEntity.bodyHeight, 0]
        let head = course.club.headCenter(relativeTo: course.root)
        let grip = course.club.gripEnd(relativeTo: course.root)
        if Self.distance(from: center, toSegment: head, grip) < ThiefEntity.radius + 0.03 {
            if case .carrying = thief.phase {
                game.dropStolenBall(at: entity.position)
            }
            removeThief(course: course, game: game, defeated: true)
            return
        }

        switch thief.phase {
        case .approaching:
            // Ball rollt oder ist schon weg: weiter hinterher, schnappen nur, wenn möglich
            let target = ball.position
            if move(entity, toward: target, speed: Config.thiefSpeed, deltaTime: deltaTime, course: course) < 0.08 {
                if game.stealBall() {
                    thief.phase = .carrying(exit: exitPoint(from: entity.position, course: course))
                }
            }

        case .carrying(let exit):
            let remaining = move(entity, toward: exit, speed: Config.thiefCarrySpeed, deltaTime: deltaTime,
                                 course: course, stayInside: false)
            ball.position = entity.convert(position: entity.carryOffset, to: course.root)
            if remaining < 0.03 {
                game.ballEscaped()
                removeThief(course: course, game: game, defeated: false)
                return
            }
        }
        self.thief = thief
    }

    /// Bewegt eine Figur am Boden auf `target` zu und dreht sie in Laufrichtung.
    /// - Returns: verbleibender Abstand (X/Z).
    @discardableResult
    private func move(_ entity: Entity, toward target: SIMD3<Float>, speed: Float, deltaTime: Double,
                      course: Course, stayInside: Bool = true) -> Float {
        var position = entity.position
        let delta = SIMD2<Float>(target.x - position.x, target.z - position.z)
        let distance = simd_length(delta)
        guard distance > 0.001 else { return 0 }
        let direction = delta / distance
        let step = min(speed * Float(deltaTime), distance)
        position.x += direction.x * step
        position.z += direction.y * step
        if stayInside {
            let bounds = course.ballBounds
            position.x = min(max(position.x, bounds.min.x), bounds.max.x)
            position.z = min(max(position.z, bounds.min.y), bounds.max.y)
        }
        position.y = course.groundHeight(atX: position.x, z: position.z)
        entity.position = position
        entity.orientation = simd_quatf(angle: CourseBuilder.yaw(facing: direction), axis: [0, 1, 0])
        return distance - step
    }

    /// Punkt am Rand der Arena, weit genug vom Ball entfernt.
    private func thiefSpawnPoint(course: Course) -> SIMD3<Float>? {
        let bounds = course.ballBounds
        let ball = SIMD2<Float>(course.ball.position.x, course.ball.position.z)
        for _ in 0..<15 {
            let onSide = Bool.random()
            let x: Float = onSide ? (Bool.random() ? bounds.min.x : bounds.max.x) : .random(in: bounds.min.x...bounds.max.x)
            let z: Float = onSide ? .random(in: bounds.min.y...bounds.max.y) : bounds.min.y // hinterer Rand
            if simd_distance(SIMD2<Float>(x, z), ball) >= Config.thiefMinSpawnDistance {
                return [x, course.groundHeight(atX: x, z: z), z]
            }
        }
        return nil
    }

    /// Nächstgelegener Punkt hinter der Bande (außerhalb der Arena).
    private func exitPoint(from position: SIMD3<Float>, course: Course) -> SIMD3<Float> {
        let bounds = course.ballBounds
        let out = Config.thiefEscapeDistance + GolfBorderEntity.thickness
        let candidates: [(Float, SIMD3<Float>)] = [
            (position.x - bounds.min.x, [bounds.min.x - out, 0, position.z]),
            (bounds.max.x - position.x, [bounds.max.x + out, 0, position.z]),
            (position.z - bounds.min.y, [position.x, 0, bounds.min.y - out]),
            (bounds.max.y - position.z, [position.x, 0, bounds.max.y + out])
        ]
        var exit = candidates.min { $0.0 < $1.0 }!.1
        exit.y = CourseBuilder.turfTopY
        return exit
    }

    private func removeThief(course: Course, game: GameManager, defeated: Bool) {
        guard let thief else { return }
        self.thief = nil
        nextThiefTime = elapsed + Double.random(in: Config.thiefInterval)
        pop(thief.entity, colors: (UIColor(red: 0.55, green: 0.2, blue: 0.8, alpha: 1), UIColor(red: 1, green: 0.85, blue: 0.2, alpha: 1)),
            count: 70, in: course.root)
        if defeated {
            game.creatureDefeated(.thief)
        }
    }

    // MARK: - Hilfen

    private static func distance(from point: SIMD2<Float>, toSegment a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
        let ab = b - a
        let lengthSquared = simd_length_squared(ab)
        guard lengthSquared > 1e-6 else { return simd_distance(point, a) }
        let t = min(max(simd_dot(point - a, ab) / lengthSquared, 0), 1)
        return simd_distance(point, a + ab * t)
    }

    private static func distance(from point: SIMD3<Float>, toSegment a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
        let ab = b - a
        let lengthSquared = simd_length_squared(ab)
        guard lengthSquared > 1e-6 else { return simd_distance(point, a) }
        let t = min(max(simd_dot(point - a, ab) / lengthSquared, 0), 1)
        return simd_distance(point, a + ab * t)
    }

    /// Figur bläht sich kurz auf und zerplatzt in Partikel.
    private func pop(_ entity: Entity, colors: (UIColor, UIColor), count: Int, in root: Entity) {
        var burst = ParticleEmitterComponent()
        burst.emitterShape = .sphere
        burst.emitterShapeSize = .init(repeating: 0.1 * entity.scale.x)
        burst.speed = 1.1
        burst.speedVariation = 0.5
        burst.isEmitting = false
        burst.burstCount = count
        burst.burstCountVariation = count / 5
        burst.mainEmitter.birthRate = 0
        burst.mainEmitter.spreadingAngle = .pi
        burst.mainEmitter.lifeSpan = 1.0
        burst.mainEmitter.lifeSpanVariation = 0.3
        burst.mainEmitter.size = 0.015
        burst.mainEmitter.sizeVariation = 0.006
        burst.mainEmitter.acceleration = [0, -4, 0]
        burst.mainEmitter.opacityCurve = .linearFadeOut
        burst.mainEmitter.color = .constant(.random(a: colors.0, b: colors.1))

        let effect = Entity()
        effect.name = "bossFightPop"
        effect.position = entity.position + [0, 0.1, 0]
        effect.components.set(burst)
        root.addChild(effect)
        if var emitter = effect.components[ParticleEmitterComponent.self] {
            emitter.burst()
            effect.components.set(emitter)
        }

        var swollen = entity.transform
        swollen.scale *= 1.3
        entity.move(to: swollen, relativeTo: entity.parent, duration: 0.1, timingFunction: .easeOut)
        Task { [weak entity, weak effect] in
            try? await Task.sleep(for: .seconds(0.11))
            entity?.removeFromParent()
            try? await Task.sleep(for: .seconds(1.4))
            effect?.removeFromParent()
        }
    }
}
