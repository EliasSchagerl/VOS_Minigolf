//
//  CreatureManager.swift
//  Minigolf_Simulator
//
//  „Ausgebrochene Versuchsobjekte“ – Gegner während des Spiels:
//
//  - Schleim-Blobs (alle Bahnen): kriechen über die Bahn zum Ball und schubsen ihn weg
//    (kein Schlag). Erledigt, wenn der Putterkopf sie trifft.
//  - Fräsdrohnen (derzeit aus, `Config.dronesEnabled`; früher Bahn 2): fliegen von der
//    Glaskasten-Decke auf den Spieler zu (Brusthöhe). Erreichen sie ihn → Strafschlag.
//    Erledigt, wenn irgendein Teil des Schlägers (Kopf oder Schaft) sie trifft.
//    Abgeschaltet, weil man beim Putten auf den Boden schaut und sie nicht sieht.
//
//  Gegner tauchen nur während des Spiels auf (`GameManager.allowsCreatures`) und pausieren,
//  solange die Welt zum Ball gleitet. Beim Einlochen und beim Reset verschwinden alle.
//  Alle Gegner hängen an der Bahn (`course.root`); gerechnet wird im Raum der Bahn.
//

import RealityKit
import UIKit

@MainActor
final class CreatureManager {

    // MARK: - Einstellungen

    enum Config {
        // Schleim-Blobs
        static let blobFirstDelay: Double = 5
        static let blobInterval: ClosedRange<Double> = 7...11
        static let maxBlobs = 2
        /// Obergrenze inklusive der Blobs, die der Boss abspaltet.
        static let maxBlobsWithBoss = 4
        static let blobSpeed: Float = 0.22
        static let blobPushSpeed: ClosedRange<Float> = 0.5...0.8
        static let blobPushCooldown: Double = 1.2
        static let blobMinDistanceToBall: Float = 0.8
        static let blobMinDistanceToClub: Float = 0.4

        // Fräsdrohnen
        /// Aus: Beim Putten schaut man auf den Boden und sieht die Drohnen nicht.
        static let dronesEnabled = false
        static let droneFirstDelay: Double = 8
        static let droneInterval: ClosedRange<Double> = 12...18
        static let maxDrones = 1
        static let droneSpeed: Float = 0.55
        static let droneSpawnHeight: Float = 2.2
        /// Zielhöhe am Spieler (Brust) – mit dem Schläger erreichbar.
        static let droneTargetHeight: Float = 0.95
        /// Abstand zum Ziel, ab dem die Drohne trifft.
        static let droneHitDistance: Float = 0.3

        /// Dauer der Auftauch-Animation.
        static let emergeDuration: Double = 0.4
    }

    // MARK: - Zustand

    private struct Blob {
        let entity: SlimeBlobEntity
        var age: Double = 0
        var pushCooldown: Double = 0
        let phase: Float = .random(in: 0...(2 * .pi))
    }

    private struct Drone {
        let entity: SawDroneEntity
        var age: Double = 0
        var bladeAngle: Float = 0
        let phase: Float = .random(in: 0...(2 * .pi))
    }

    private weak var course: Course?
    private var blobs: [Blob] = []
    private var drones: [Drone] = []
    private var elapsed: Double = 0
    private var nextBlobTime: Double = Config.blobFirstDelay
    private var nextDroneTime: Double = Config.droneFirstDelay

    // MARK: - Steuerung

    /// Neue Bahn: alte Gegner weg, Zeitgeber zurücksetzen.
    func attach(_ course: Course?) {
        clear()
        self.course = course
        elapsed = 0
        nextBlobTime = Config.blobFirstDelay
        nextDroneTime = Config.droneFirstDelay
    }

    /// Entfernt alle Gegner sofort (z. B. beim Einlochen).
    func clear() {
        blobs.forEach { $0.entity.removeFromParent() }
        drones.forEach { $0.entity.removeFromParent() }
        blobs.removeAll()
        drones.removeAll()
    }

    /// Pro Frame aufrufen.
    /// - Parameters:
    ///   - playerHead: Kopfposition im Raum des Spielers (`nil` = ohne Tracking → Ursprung).
    func update(deltaTime: Double, game: GameManager, playerSpace: Entity, playerHead: SIMD3<Float>?) {
        guard let course, game.allowsCreatures, !game.isWorldMoving else { return }
        elapsed += deltaTime

        spawnIfDue(course: course, game: game)
        updateBlobs(deltaTime: deltaTime, course: course, game: game)

        let head = playerHead ?? [0, 1.55, 0]
        let target = course.root.convert(position: [head.x, Config.droneTargetHeight, head.z], from: playerSpace)
        updateDrones(deltaTime: deltaTime, course: course, game: game, target: target)
    }

    // MARK: - Auftauchen

    /// Lässt an `position` (Raum der Bahn) einen Blob auftauchen – z. B. vom Boss abgespalten.
    func spawnBlob(at position: SIMD3<Float>, game: GameManager) {
        guard let course, blobs.count < Config.maxBlobsWithBoss else { return }
        let bounds = course.ballBounds
        let margin = SlimeBlobEntity.radius
        let x = min(max(position.x, bounds.min.x + margin), bounds.max.x - margin)
        let z = min(max(position.z, bounds.min.y + margin), bounds.max.y - margin)
        let blob = SlimeBlobEntity()
        blob.position = [x, course.groundHeight(atX: x, z: z), z]
        blob.scale = .init(repeating: 0.01)
        course.root.addChild(blob)
        blobs.append(Blob(entity: blob))
        game.creatureSpawned(.slimeBlob)
    }

    private func spawnIfDue(course: Course, game: GameManager) {
        if elapsed >= nextBlobTime {
            nextBlobTime = elapsed + Double.random(in: Config.blobInterval)
            if blobs.count < Config.maxBlobs, let position = blobSpawnPoint(course: course) {
                let blob = SlimeBlobEntity()
                blob.position = position
                blob.scale = .init(repeating: 0.01)
                course.root.addChild(blob)
                blobs.append(Blob(entity: blob))
                game.creatureSpawned(.slimeBlob)
            }
        }

        if Config.dronesEnabled, course.layout == .hill, elapsed >= nextDroneTime {
            nextDroneTime = elapsed + Double.random(in: Config.droneInterval)
            if drones.count < Config.maxDrones {
                let drone = SawDroneEntity()
                drone.position = droneSpawnPoint()
                drone.scale = .init(repeating: 0.01)
                course.root.addChild(drone)
                drones.append(Drone(entity: drone))
                game.creatureSpawned(.sawDrone)
            }
        }
    }

    /// Zufälliger Punkt auf der Bahn, nicht zu nah an Ball und Putter.
    private func blobSpawnPoint(course: Course) -> SIMD3<Float>? {
        let bounds = course.ballBounds
        let ball = SIMD2<Float>(course.ball.position.x, course.ball.position.z)
        let clubHead = course.club.headCenter(relativeTo: course.root)
        let club = SIMD2<Float>(clubHead.x, clubHead.z)
        let margin = SlimeBlobEntity.radius

        for _ in 0..<15 {
            let point = SIMD2<Float>(.random(in: (bounds.min.x + margin)...(bounds.max.x - margin)),
                                     .random(in: (bounds.min.y + margin)...(bounds.max.y - margin)))
            if simd_distance(point, ball) >= Config.blobMinDistanceToBall,
               simd_distance(point, club) >= Config.blobMinDistanceToClub {
                return [point.x, course.groundHeight(atX: point.x, z: point.y), point.y]
            }
        }
        return nil
    }

    /// Zufälliger Punkt unter dem Dach des Glaskastens, nahe der Glaswand.
    private func droneSpawnPoint() -> SIMD3<Float> {
        let half = GlassBoxEntity.innerSize / 2 - 0.4
        let center = CourseBuilder.surfaceCenter
        let onLongSide = Bool.random()
        let sign: Float = Bool.random() ? 1 : -1
        let x = onLongSide ? sign * half.x : .random(in: -half.x...half.x)
        let z = onLongSide ? .random(in: -half.y...half.y) : sign * half.y
        return [center.x + x, Config.droneSpawnHeight, center.z + z]
    }

    // MARK: - Schleim-Blobs

    private func updateBlobs(deltaTime: Double, course: Course, game: GameManager) {
        let ball = course.ball.position
        let clubHead = course.club.headCenter(relativeTo: course.root)
        let bounds = course.ballBounds
        var defeated: [Int] = []

        for index in blobs.indices {
            var blob = blobs[index]
            blob.age += deltaTime
            blob.pushCooldown = max(0, blob.pushCooldown - deltaTime)
            let entity = blob.entity
            let t = Float(blob.age)

            // Auftauchen, danach Wabbeln
            let grow = Float(min(blob.age / Config.emergeDuration, 1))
            entity.scale = .init(repeating: max(grow, 0.01))
            let wobble = sin(t * 8 + blob.phase)
            entity.body.scale = [1 + 0.08 * wobble, 1 - 0.12 * wobble, 1 + 0.08 * wobble]

            // Zum Ball kriechen
            var position = entity.position
            let toBall = SIMD2<Float>(ball.x - position.x, ball.z - position.z)
            let distance = simd_length(toBall)
            let contact = SlimeBlobEntity.radius + GolfBallEntity.radius + 0.005
            if distance > 0.001 {
                let direction = toBall / distance
                entity.orientation = simd_quatf(angle: CourseBuilder.yaw(facing: direction), axis: [0, 1, 0])
                if distance > contact, grow >= 1 {
                    let step = min(Config.blobSpeed * Float(deltaTime), distance - contact)
                    position.x = min(max(position.x + direction.x * step, bounds.min.x), bounds.max.x)
                    position.z = min(max(position.z + direction.y * step, bounds.min.y), bounds.max.y)
                }
                // Schubsen
                if distance <= contact + 0.01, blob.pushCooldown == 0, grow >= 1 {
                    let push = direction * Float.random(in: Config.blobPushSpeed)
                    game.nudgeBall(velocity: [push.x, 0, push.y])
                    blob.pushCooldown = Config.blobPushCooldown
                }
            }
            position.y = course.groundHeight(atX: position.x, z: position.z)
            entity.position = position

            // Treffer durch den Putterkopf
            let headDistance = simd_length(SIMD2<Float>(clubHead.x - position.x, clubHead.z - position.z))
            let headLowEnough = clubHead.y < position.y + SlimeBlobEntity.height + 0.03
            if grow >= 1, headDistance < SlimeBlobEntity.radius + 0.05, headLowEnough {
                defeated.append(index)
            }
            blobs[index] = blob
        }

        for index in defeated.reversed() {
            let blob = blobs.remove(at: index)
            pop(blob.entity, colors: (UIColor(red: 0.3, green: 0.95, blue: 0.25, alpha: 1),
                                      UIColor(red: 0.7, green: 1.0, blue: 0.4, alpha: 1)), in: course.root)
            game.creatureDefeated(.slimeBlob)
        }
    }

    // MARK: - Fräsdrohnen

    private func updateDrones(deltaTime: Double, course: Course, game: GameManager, target: SIMD3<Float>) {
        let clubHead = course.club.headCenter(relativeTo: course.root)
        let clubGrip = course.club.gripEnd(relativeTo: course.root)
        var removed: [(Int, Bool)] = [] // (Index, vom Spieler erledigt?)

        for index in drones.indices {
            var drone = drones[index]
            drone.age += deltaTime
            let entity = drone.entity
            let t = Float(drone.age)

            let grow = Float(min(drone.age / Config.emergeDuration, 1))
            entity.scale = .init(repeating: max(grow, 0.01))

            // Klingen drehen
            drone.bladeAngle += Float(deltaTime) * 28
            entity.blades.orientation = simd_quatf(angle: drone.bladeAngle, axis: [0, 1, 0])

            // Zum Spieler fliegen, leicht schlingernd und schwebend
            var position = entity.position
            let toTarget = target - position
            let distance = simd_length(toTarget)
            if distance > 0.001, grow >= 1 {
                let direction = toTarget / distance
                let side = simd_normalize(simd_cross(direction, [0, 1, 0]) + [0.0001, 0, 0])
                let weave = side * sin(t * 2.5 + drone.phase) * 0.25 + [0, cos(t * 3 + drone.phase) * 0.08, 0]
                position += (direction + weave) * Config.droneSpeed * Float(deltaTime)
                entity.position = position
                let flat = SIMD2<Float>(direction.x, direction.z)
                if simd_length(flat) > 0.001 {
                    entity.orientation = simd_quatf(angle: CourseBuilder.yaw(facing: simd_normalize(flat)), axis: [0, 1, 0])
                }
            }

            if grow >= 1 {
                if Self.distance(from: position, toSegment: clubHead, clubGrip) < SawDroneEntity.radius + 0.02 {
                    removed.append((index, true))
                } else if simd_distance(position, target) < Config.droneHitDistance {
                    removed.append((index, false))
                }
            }
            drones[index] = drone
        }

        for (index, defeatedByPlayer) in removed.reversed() {
            let drone = drones.remove(at: index)
            pop(drone.entity, colors: (UIColor(red: 1, green: 0.35, blue: 0.1, alpha: 1),
                                       UIColor(white: 0.8, alpha: 1)), in: course.root)
            if defeatedByPlayer {
                game.creatureDefeated(.sawDrone)
            } else {
                game.playerHitByCreature()
            }
        }
    }

    // MARK: - Hilfen

    /// Kürzester Abstand eines Punkts zu einer Strecke.
    private static func distance(from point: SIMD3<Float>, toSegment a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
        let ab = b - a
        let lengthSquared = simd_length_squared(ab)
        guard lengthSquared > 1e-6 else { return simd_distance(point, a) }
        let t = min(max(simd_dot(point - a, ab) / lengthSquared, 0), 1)
        return simd_distance(point, a + ab * t)
    }

    /// „Plopp“: Gegner bläht sich kurz auf und zerplatzt in Partikel.
    private func pop(_ entity: Entity, colors: (UIColor, UIColor), in root: Entity) {
        let position = entity.position

        var burst = ParticleEmitterComponent()
        burst.emitterShape = .sphere
        burst.emitterShapeSize = [0.05, 0.05, 0.05]
        burst.speed = 0.9
        burst.speedVariation = 0.4
        burst.isEmitting = false
        burst.burstCount = 70
        burst.burstCountVariation = 15
        burst.mainEmitter.birthRate = 0
        burst.mainEmitter.spreadingAngle = .pi
        burst.mainEmitter.lifeSpan = 0.8
        burst.mainEmitter.lifeSpanVariation = 0.2
        burst.mainEmitter.size = 0.012
        burst.mainEmitter.sizeVariation = 0.005
        burst.mainEmitter.acceleration = [0, -4, 0]
        burst.mainEmitter.opacityCurve = .linearFadeOut
        burst.mainEmitter.color = .constant(.random(a: colors.0, b: colors.1))

        let effect = Entity()
        effect.name = "creaturePop"
        effect.position = position
        effect.components.set(burst)
        root.addChild(effect)
        if var emitter = effect.components[ParticleEmitterComponent.self] {
            emitter.burst()
            effect.components.set(emitter)
        }

        var swollen = entity.transform
        swollen.scale *= 1.4
        entity.move(to: swollen, relativeTo: entity.parent, duration: 0.08, timingFunction: .easeOut)

        Task { [weak entity, weak effect] in
            try? await Task.sleep(for: .seconds(0.09))
            entity?.removeFromParent()
            try? await Task.sleep(for: .seconds(1.2))
            effect?.removeFromParent()
        }
    }
}
