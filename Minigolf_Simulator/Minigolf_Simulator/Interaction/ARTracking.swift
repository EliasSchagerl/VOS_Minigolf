//
//  ARTracking.swift
//  Minigolf_Simulator
//
//  Gemeinsames ARKit-Tracking für Kopf und Hände (eine `ARKitSession`).
//  - Kopf (`WorldTrackingProvider`): für die unsichtbare Glaswand (`PlayerBoundary`)
//    und als Bezug für die Ausrichtung des Putters im Hand-Modus.
//  - Hände (`HandTrackingProvider`): für den Hand-Modus des Putters (`HandPutterController`):
//    Greifgeste (Daumen + Zeigefinger) und Drehung der Hand.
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

    /// Pose der rechten Hand, `nil` wenn sie nicht erkannt wird.
    func rightHandPose() -> RightHandPose? {
        guard isHandTrackingRunning,
              let hand = handTracking.latestAnchors.rightHand, hand.isTracked,
              let skeleton = hand.handSkeleton else { return nil }

        let thumb = skeleton.joint(.thumbTip)
        let index = skeleton.joint(.indexFingerTip)
        guard thumb.isTracked, index.isTracked else { return nil }

        let thumbPosition = (hand.originFromAnchorTransform * thumb.anchorFromJointTransform).columns.3
        let indexPosition = (hand.originFromAnchorTransform * index.anchorFromJointTransform).columns.3
        let pinch = (thumbPosition + indexPosition) / 2
        let anchor = hand.originFromAnchorTransform
        let rotation = simd_float3x3(
            SIMD3(anchor.columns.0.x, anchor.columns.0.y, anchor.columns.0.z),
            SIMD3(anchor.columns.1.x, anchor.columns.1.y, anchor.columns.1.z),
            SIMD3(anchor.columns.2.x, anchor.columns.2.y, anchor.columns.2.z)
        )
        return RightHandPose(
            pinchPoint: [pinch.x, pinch.y, pinch.z],
            pinchDistance: simd_distance(thumbPosition, indexPosition),
            orientation: simd_quatf(rotation)
        )
    }
}

/// Rechte Hand im Raum des Spielers.
struct RightHandPose {
    /// Mitte zwischen Daumen- und Zeigefingerspitze.
    let pinchPoint: SIMD3<Float>
    /// Abstand Daumen- zu Zeigefingerspitze (m) – klein = Greifgeste.
    let pinchDistance: Float
    /// Ausrichtung der Hand (Handgelenk).
    let orientation: simd_quatf
}
