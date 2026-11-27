//
//  PutterInteraction.swift
//  Minigolf_Simulator
//
//  Bewegt den Putter per Drag (Hand-Pinch auf dem Gerät, Maus im Simulator),
//  misst die Schlägerkopf-Geschwindigkeit und erkennt Treffer am Ball.
//
//  Bewegung:
//  - Der Schlägerkopf gleitet auf der Rasenoberfläche (Höhe fest) und bleibt innerhalb der Banden.
//  - Gerät: Die Handbewegung in X/Z wird direkt übernommen.
//  - Simulator: Die Maus bewegt sich in einer Ebene parallel zur Ansicht. Vertikale
//    Mausbewegung wird deshalb als Vor/Zurück (Z) interpretiert: Maus hoch = Richtung Loch.
//
//  Treffer (statt CollisionEvents):
//  Der Kopf wird pro Drag-Update teleportiert. Bei schnellen Schwüngen kann er dabei
//  den Ball „überspringen“. Deshalb wird die Strecke zwischen zwei Updates in kleinen
//  Schritten abgetastet (Swept-Test: Rechteck des Kopfs gegen Kreis des Balls, in X/Z).
//  Beim ersten Kontakt wird die Ballgeschwindigkeit aus der Kopfgeschwindigkeit berechnet.
//

import RealityKit
import SwiftUI

@MainActor
@Observable
final class PutterInteraction {

    /// Zuletzt gemessene Kopfgeschwindigkeit (m/s) – für die Anzeige.
    private(set) var headSpeed: Float = 0

    /// Darf gerade geschlagen werden? (Vom GameManager vorgegeben.)
    @ObservationIgnored var canStrike: () -> Bool = { false }
    /// Treffer: gewünschte Ballgeschwindigkeit im Raum der Bahn.
    @ObservationIgnored var onStrike: (SIMD3<Float>) -> Void = { _ in }

    @ObservationIgnored private weak var course: Course?
    /// Raum des Spielers (bewegt sich nicht mit der Welt); Bezug für die Zeigerbewegung.
    @ObservationIgnored private weak var playerSpace: Entity?
    @ObservationIgnored private var dragStart: (pointer: SIMD3<Float>, club: SIMD3<Float>)?
    @ObservationIgnored private var headVelocity: SIMD3<Float> = .zero
    @ObservationIgnored private var lastUpdateTime: TimeInterval = 0
    @ObservationIgnored private var lastHitTime: TimeInterval = -.infinity

    // MARK: - Einrichtung

    /// Verbindet die Interaktion mit der aktuellen Bahn (`nil` beim Reset).
    /// - Parameter playerSpace: Entity, die sich mit dem Spieler bewegt (nicht mit der Welt).
    func attach(_ course: Course?, playerSpace: Entity?) {
        self.course = course
        self.playerSpace = playerSpace
        dragStart = nil
        headVelocity = .zero
        headSpeed = 0
    }

    // MARK: - Geste

    /// Drag-Geste, die nur auf den Putter reagiert.
    var gesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .targetedToAnyEntity()
            .onChanged { [weak self] value in
                self?.dragChanged(value)
            }
            .onEnded { [weak self] value in
                self?.dragEnded(value)
            }
    }

    private func dragChanged(_ value: EntityTargetValue<DragGesture.Value>) {
        guard let course, course.club.contains(value.entity) else { return }
        let club = course.club
        // Zeiger im Raum des Spielers messen (die Welt mit der Bahn kann verschoben und gedreht sein).
        let playerSpace = self.playerSpace ?? course.root
        let pointer = value.convert(value.location3D, from: .local, to: playerSpace)
        let now = ProcessInfo.processInfo.systemUptime

        if dragStart == nil {
            dragStart = (pointer, club.position)
            headVelocity = .zero
            lastUpdateTime = now
        }
        guard let start = dragStart else { return }

        var playerDelta = pointer - start.pointer
        #if targetEnvironment(simulator)
        // Maus hoch = vom Spieler weg (−Z im Raum des Spielers).
        playerDelta.z -= playerDelta.y
        #endif
        playerDelta.y = 0
        let delta = course.root.convert(direction: playerDelta, from: playerSpace)

        let bounds = CourseBuilder.clubBounds
        let target = SIMD3<Float>(
            min(max(start.club.x + delta.x, bounds.min.x), bounds.max.x),
            CourseBuilder.turfTopY,
            min(max(start.club.z + delta.z, bounds.min.y), bounds.max.y)
        )

        let previous = club.position
        club.position = target
        updateVelocity(from: previous, to: target, now: now)
        checkHit(from: previous, to: target, now: now, course: course)
    }

    private func dragEnded(_ value: EntityTargetValue<DragGesture.Value>) {
        guard let course, course.club.contains(value.entity) else { return }
        dragStart = nil
        headVelocity = .zero
        headSpeed = 0
    }

    // MARK: - Geschwindigkeit

    private func updateVelocity(from previous: SIMD3<Float>, to current: SIMD3<Float>, now: TimeInterval) {
        let dt = max(now - lastUpdateTime, 1.0 / 240.0)
        lastUpdateTime = now
        var instant = (current - previous) / Float(dt)
        instant.y = 0
        let smoothing = BallPhysicsConfig.headVelocitySmoothing
        headVelocity = headVelocity * smoothing + instant * (1 - smoothing)
        headSpeed = simd_length(headVelocity)
    }

    // MARK: - Treffer

    private func checkHit(from p0: SIMD3<Float>, to p1: SIMD3<Float>, now: TimeInterval, course: Course) {
        guard canStrike(), now - lastHitTime >= BallPhysicsConfig.hitCooldown else { return }
        guard headSpeed >= BallPhysicsConfig.minHeadSpeed else { return }

        let ball = SIMD2<Float>(course.ball.position.x, course.ball.position.z)
        let half = SIMD2<Float>(GolfClubEntity.headSize.x / 2, GolfClubEntity.headSize.z / 2)
        let radius = GolfBallEntity.radius
        // Der Kopf kann um Y gedreht sein (Schlagfläche Richtung Loch).
        let clubRotation = course.club.orientation

        let start = SIMD2<Float>(p0.x, p0.z)
        let end = SIMD2<Float>(p1.x, p1.z)

        // Lag der Kopf schon vorher am Ball (z. B. während der Ball rollte), zählt das nicht als Schlag.
        if Self.contactNormal(head: start, rotation: clubRotation, half: half, ball: ball, radius: radius) != nil { return }

        let distance = simd_length(end - start)
        let steps = max(1, Int((distance / 0.004).rounded(.up)))
        for step in 1...steps {
            let head = start + (end - start) * (Float(step) / Float(steps))
            guard let normal = Self.contactNormal(head: head, rotation: clubRotation, half: half,
                                                  ball: ball, radius: radius) else { continue }

            let swing = SIMD2<Float>(headVelocity.x, headVelocity.z)
            let swingSpeed = simd_length(swing)
            // Kopf muss sich auf den Ball zubewegen.
            guard swingSpeed > 0, simd_dot(swing / swingSpeed, normal) > 0 else { return }

            let w = BallPhysicsConfig.swingDirectionWeight
            let direction = simd_normalize(swing / swingSpeed * w + normal * (1 - w))
            let ballSpeed = min(swingSpeed * BallPhysicsConfig.strikeFactor, BallPhysicsConfig.maxBallSpeed)

            lastHitTime = now
            onStrike(SIMD3<Float>(direction.x, 0, direction.y) * ballSpeed)
            return
        }
    }

    /// Richtung vom Kopf zum Ball (Raum der Bahn), falls sich Kopf-Rechteck und Ball-Kreis (X/Z) berühren.
    /// Gerechnet wird im lokalen Raum des Kopfs, damit die Drehung des Schlägers berücksichtigt ist.
    private static func contactNormal(head: SIMD2<Float>, rotation: simd_quatf, half: SIMD2<Float>,
                                      ball: SIMD2<Float>, radius: Float) -> SIMD2<Float>? {
        let world = ball - head
        let local3 = rotation.inverse.act(SIMD3<Float>(world.x, 0, world.y))
        let offset = SIMD2<Float>(local3.x, local3.z)
        let closest = simd_clamp(offset, -half, half)
        var toBall = offset - closest
        let distance = simd_length(toBall)
        guard distance < radius else { return nil }
        // Ballmitte innerhalb des Kopfs (sehr schneller Schwung): Richtung der Schlagfläche annehmen.
        toBall = distance < 1e-5 ? (offset.y <= 0 ? [0, -1] : [0, 1]) : toBall / distance
        let normal3 = rotation.act(SIMD3<Float>(toBall.x, 0, toBall.y))
        return SIMD2<Float>(normal3.x, normal3.z)
    }
}
