//
//  BallMonitorSystem.swift
//  Minigolf_Simulator
//
//  Überwacht den rollenden Ball pro Frame und meldet genau ein Ergebnis:
//  - `.holed`       Ball nahe Lochmitte und langsam genug → einlochen
//  - `.outOfBounds` Ball unter die Bahn gefallen oder außerhalb der Bahngrenzen
//  - `.stopped`     Ball liegt lange genug still
//
//  Zu schnelle Bälle über dem Loch werden leicht abgelenkt und gebremst („Lip-out“).
//
//  Positionen sind relativ zum Parent des Balls (= Bahn-Gruppe). Geschwindigkeiten kommen
//  aus der Physiksimulation; da die Bahn nicht gedreht ist, stimmen die Achsen überein.
//

import RealityKit

/// Ergebnis der Ballüberwachung.
enum BallMonitorEvent: Equatable, Sendable {
    case holed
    case outOfBounds
    case stopped
}

/// Hängt am Ball. Solange `isActive` ist, prüft das System den Ball.
struct BallMonitorComponent: Component {
    /// Lochmitte auf Rasenhöhe (relativ zur Bahn-Gruppe).
    var holeCenter: SIMD3<Float>
    /// Höhe der Rasenoberfläche (relativ zur Bahn-Gruppe).
    var turfTopY: Float
    /// Erlaubter Bereich des Balls in X/Z (relativ zur Bahn-Gruppe).
    var boundsMin: SIMD2<Float>
    var boundsMax: SIMD2<Float>

    /// `false`, solange das Loch zu ist (Boss-Bahn vor dem Sieg) – dann keine Einloch-Erkennung.
    var isHoleOpen = true
    /// Nur während `ballRolling` aktiv; nach einem Ereignis automatisch inaktiv.
    var isActive = false
    /// Empfänger der Ereignisse (GameManager).
    var onEvent: @MainActor (BallMonitorEvent) -> Void

    // Interner Zustand
    var slowTime: Double = 0
    /// Verhindert mehrfaches Ablenken bei einer Überquerung des Lochs.
    var isOverHole = false

    /// Aktiviert die Überwachung für einen neuen Schlag.
    mutating func activate() {
        isActive = true
        slowTime = 0
        isOverHole = false
    }
}

struct BallMonitorSystem: System {

    // MARK: Schwellwerte

    /// Ball gilt als „über dem Loch“, wenn die Mitte so nah an der Lochmitte ist.
    static var captureRadius: Float { GolfHoleEntity.radius - GolfBallEntity.radius * 0.5 }
    /// Maximale Geschwindigkeit, mit der der Ball noch ins Loch fällt (m/s).
    static let captureSpeed: Float = 1.0
    /// Maximale Ablenkung beim Lip-out (Radiant).
    static let lipOutMaxAngle: Float = 12 * .pi / 180
    /// Geschwindigkeitsverlust beim Lip-out.
    static let lipOutSpeedFactor: Float = 0.8
    /// Toleranz um die Bahngrenzen, bevor der Ball als „aus“ gilt (m).
    static let boundsMargin: Float = 0.05

    private static let query = EntityQuery(where: .has(BallMonitorComponent.self))

    init(scene: Scene) {}

    func update(context: SceneUpdateContext) {
        for ball in context.entities(matching: Self.query, updatingSystemWhen: .rendering) {
            guard var monitor = ball.components[BallMonitorComponent.self], monitor.isActive else { continue }

            if let event = evaluate(ball: ball, monitor: &monitor, deltaTime: context.deltaTime) {
                monitor.isActive = false
                ball.components.set(monitor)
                monitor.onEvent(event)
            } else {
                ball.components.set(monitor)
            }
        }
    }

    private func evaluate(ball: Entity, monitor: inout BallMonitorComponent, deltaTime: Double) -> BallMonitorEvent? {
        let position = ball.position
        var motion = ball.components[PhysicsMotionComponent.self] ?? PhysicsMotionComponent()
        let velocity = motion.linearVelocity
        let horizontalSpeed = simd_length(SIMD2<Float>(velocity.x, velocity.z))

        // 1. Aus: unter die Bahn gefallen oder seitlich außerhalb (z. B. über die Bande gesprungen).
        let xz = SIMD2<Float>(position.x, position.z)
        let margin = SIMD2<Float>(repeating: Self.boundsMargin)
        if position.y < monitor.turfTopY + BallPhysicsConfig.fallOffHeight
            || any(xz .< monitor.boundsMin - margin) || any(xz .> monitor.boundsMax + margin) {
            return .outOfBounds
        }

        // 2. Loch: nah genug an der Mitte und nicht zu schnell → einlochen, sonst Lip-out.
        let toHole = SIMD2<Float>(monitor.holeCenter.x - position.x, monitor.holeCenter.z - position.z)
        let holeDistance = simd_length(toHole)
        if monitor.isHoleOpen, holeDistance < Self.captureRadius {
            if horizontalSpeed < Self.captureSpeed {
                return .holed
            }
            if !monitor.isOverHole {
                monitor.isOverHole = true
                let angle = Float.random(in: -Self.lipOutMaxAngle...Self.lipOutMaxAngle)
                let deflected = simd_quatf(angle: angle, axis: [0, 1, 0]).act(velocity)
                motion.linearVelocity = deflected * Self.lipOutSpeedFactor
                ball.components.set(motion)
            }
        } else if holeDistance > GolfHoleEntity.radius {
            monitor.isOverHole = false
        }

        // 3. Ruhe: lange genug unter der Schwelle.
        if simd_length(velocity) < BallPhysicsConfig.restSpeedThreshold {
            monitor.slowTime += deltaTime
            if monitor.slowTime >= BallPhysicsConfig.restDuration {
                return .stopped
            }
        } else {
            monitor.slowTime = 0
        }
        return nil
    }
}
