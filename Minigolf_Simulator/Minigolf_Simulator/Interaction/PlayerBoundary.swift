//
//  PlayerBoundary.swift
//  Minigolf_Simulator
//
//  Unsichtbare „Kollision“ des Spielers mit der Glaswand.
//
//  visionOS kann den Spieler nicht physisch aufhalten – er bewegt sich real im Raum und hat
//  keinen Physikkörper. Stattdessen wird die Kopfposition per ARKit (`WorldTrackingProvider`)
//  verfolgt. Geht der Kopf über die Innenseite der Glaswand (abzüglich Körperabstand) hinaus,
//  wird die Labor-Welt um genau diesen Überstand mitgeschoben: Das Glas bleibt vor dem
//  Spieler stehen, als würde er dagegen laufen.
//
//  Während die Welt animiert gleitet (Zum-Ball-Ziehen, Reset), greift die Begrenzung nicht ein.
//  Ohne Kopf-Tracking (nicht unterstützt) bleibt die Begrenzung inaktiv.
//

import ARKit
import QuartzCore
import RealityKit

@MainActor
final class PlayerBoundary {

    /// Abstand zwischen Kopfmitte und Glas, den der Spieler nicht unterschreiten kann (m).
    static let bodyMargin: Float = 0.25

    private let session = ARKitSession()
    private let worldTracking = WorldTrackingProvider()
    private(set) var isRunning = false

    /// Startet das Kopf-Tracking (nur in einem geöffneten Immersive Space möglich).
    func start() async {
        guard WorldTrackingProvider.isSupported, !isRunning else { return }
        do {
            try await session.run([worldTracking])
            isRunning = true
        } catch {
            isRunning = false
        }
    }

    func stop() {
        session.stop()
        isRunning = false
    }

    /// Pro Frame aufrufen.
    /// - Parameters:
    ///   - playerSpace: Raum des Spielers (= Immersive-Space-Ursprung, bewegt sich nie).
    ///   - world: Labor-Welt, die verschoben wird (Parent = `playerSpace`).
    ///   - glassBox: Glaskasten innerhalb der Welt.
    ///   - isWorldMoving: `true`, solange die Welt animiert gleitet.
    func update(playerSpace: Entity, world: Entity, glassBox: GlassBoxEntity, isWorldMoving: Bool) {
        guard isRunning, !isWorldMoving,
              let device = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()),
              device.isTracked else { return }

        // Kopfposition im Raum des Spielers (Immersive-Space-Ursprung).
        let column = device.originFromAnchorTransform.columns.3
        let head = SIMD3<Float>(column.x, column.y, column.z)

        // In den Raum des Glaskastens umrechnen und auf die Innenfläche begrenzen.
        let local = glassBox.convert(position: head, from: playerSpace)
        let limit = GlassBoxEntity.innerSize / 2 - Self.bodyMargin
        let clamped = SIMD3<Float>(min(max(local.x, -limit.x), limit.x), local.y, min(max(local.z, -limit.y), limit.y))
        let overshoot = local - clamped
        guard abs(overshoot.x) > 0.0005 || abs(overshoot.z) > 0.0005 else { return }

        // Welt um den Überstand mitschieben (Richtung im Raum des Spielers).
        let push = glassBox.convert(direction: [overshoot.x, 0, overshoot.z], to: playerSpace)
        world.position += push
    }
}
