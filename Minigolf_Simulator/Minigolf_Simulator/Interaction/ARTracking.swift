//
//  ARTracking.swift
//  Minigolf_Simulator
//
//  Gemeinsames ARKit-Tracking für Kopf und Hände (eine `ARKitSession`).
//  - Kopf (`WorldTrackingProvider`): für die unsichtbare Glaswand (`PlayerBoundary`)
//    und als Bezug für die Ausrichtung des Putters im Hand-Modus.
//  - Hände (`HandTrackingProvider`): für den Hand-Modus des Putters (`HandPutterController`).
//    Benötigt die Berechtigung `NSHandsTrackingUsageDescription` (Info.plist).
//
//  Alle Positionen sind im Raum des Immersive-Space-Ursprungs (= Raum des Spielers).
//  Nicht unterstützte Provider (z. B. Hände im Simulator) werden einfach weggelassen.
//

import ARKit
import QuartzCore
import RealityKit

@MainActor
final class ARTracking {

    private let session = ARKitSession()
    private let worldTracking = WorldTrackingProvider()
    private let handTracking = HandTrackingProvider()

    private(set) var isWorldTrackingRunning = false
    private(set) var isHandTrackingRunning = false

    /// Startet alle unterstützten Provider (nur in einem geöffneten Immersive Space möglich).
    func start() async {
        var providers: [any DataProvider] = []
        if WorldTrackingProvider.isSupported { providers.append(worldTracking) }
        if HandTrackingProvider.isSupported { providers.append(handTracking) }
        guard !providers.isEmpty else { return }

        do {
            try await session.run(providers)
            isWorldTrackingRunning = WorldTrackingProvider.isSupported
            isHandTrackingRunning = HandTrackingProvider.isSupported
        } catch {
            // Z. B. Hand-Tracking abgelehnt: ohne Hände weiter versuchen.
            isHandTrackingRunning = false
            if WorldTrackingProvider.isSupported, (try? await session.run([worldTracking])) != nil {
                isWorldTrackingRunning = true
            }
        }
    }

    func stop() {
        session.stop()
        isWorldTrackingRunning = false
        isHandTrackingRunning = false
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

    /// Griffpunkt der rechten Hand: Mitte der Handfläche (zwischen Handgelenk und
    /// Mittelfinger-Grundgelenk), `nil` wenn die Hand nicht erkannt wird.
    func rightHandGrip() -> SIMD3<Float>? {
        guard isHandTrackingRunning,
              let hand = handTracking.latestAnchors.rightHand, hand.isTracked,
              let skeleton = hand.handSkeleton else { return nil }

        let wrist = skeleton.joint(.wrist)
        let knuckle = skeleton.joint(.middleFingerKnuckle)
        guard wrist.isTracked, knuckle.isTracked else { return nil }

        let wristPosition = (hand.originFromAnchorTransform * wrist.anchorFromJointTransform).columns.3
        let knucklePosition = (hand.originFromAnchorTransform * knuckle.anchorFromJointTransform).columns.3
        let palm = (wristPosition + knucklePosition) / 2
        return [palm.x, palm.y, palm.z]
    }
}
