//
//  ARTracking.swift
//  Minigolf_Simulator
//
//  ARKit-Tracking des Kopfs (`WorldTrackingProvider`): für die unsichtbare Glaswand
//  (`PlayerBoundary`) und als Blickziel für Gegner. Den Putter greift die Hand über
//  RealityKits `ManipulationComponent` (`HandPutterController`) – dafür braucht es
//  kein eigenes Hand-Tracking.
//
//  Alle Positionen sind im Raum des Immersive-Space-Ursprungs (= Raum des Spielers).
//  Im Simulator läuft kein Tracking.
//

import ARKit
import QuartzCore
import RealityKit

@MainActor
final class ARTracking {

    private let session = ARKitSession()
    private let worldTracking = WorldTrackingProvider()

    private(set) var isWorldTrackingRunning = false

    /// Startet das Kopf-Tracking (nur in einem geöffneten Immersive Space möglich).
    func start() async {
        guard WorldTrackingProvider.isSupported else { return }
        isWorldTrackingRunning = (try? await session.run([worldTracking])) != nil
    }

    func stop() {
        session.stop()
        isWorldTrackingRunning = false
    }

    // MARK: - Abfragen

    /// Aktuelle Kopfposition, `nil` ohne Tracking.
    func headPosition() -> SIMD3<Float>? {
        guard isWorldTrackingRunning,
              let device = worldTracking.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()),
              device.isTracked else { return nil }
        let column = device.originFromAnchorTransform.columns.3
        return [column.x, column.y, column.z]
    }
}
