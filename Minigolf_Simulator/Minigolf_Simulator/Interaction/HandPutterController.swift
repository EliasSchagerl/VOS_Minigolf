//
//  HandPutterController.swift
//  Minigolf_Simulator
//
//  Hand-Modus (nur Gerät): Der Putter hängt an der rechten Hand – ohne Pinch, wie ein
//  echter Schläger. Das Griffende sitzt in der Handfläche, der Schaft hat eine feste Länge.
//
//  Berechnung pro Frame (Raum der Bahn):
//  - Hand hoch genug: Der Putter hängt senkrecht nach unten, der Kopf schwebt (Anheben,
//    Seismischer Putt durch kräftiges Herunterschlagen).
//  - Hand tiefer: Der Kopf liegt auf dem Boden (Rasen oder Hügel) und rückt so weit nach
//    vorn, dass die Schaftlänge stimmt – der Schaft neigt sich zur Hand.
//  - „Vorn“ und die Schlagfläche zeigen vom Körper (Kopf des Spielers) zur Hand.
//  Die Bahn wirkt nur als Boden; der Kopf kann über die Banden hinaus bewegt werden.
//
//  Wird die rechte Hand länger als `lostHandGrace` nicht erkannt (oder gibt es kein
//  Hand-Tracking, z. B. im Simulator), übernimmt wieder der Drag-Modus.
//

import Foundation
import RealityKit

@MainActor
final class HandPutterController {

    /// So lange darf die Hand verloren gehen, bevor der Drag-Modus übernimmt (s).
    static let lostHandGrace: TimeInterval = 0.4

    private var lastSeen: TimeInterval = -.infinity

    /// Pro Frame aufrufen.
    /// - Parameters:
    ///   - grip: Griffpunkt der rechten Hand im Raum des Spielers (`nil` = nicht erkannt).
    ///   - head: Kopfposition des Spielers im Raum des Spielers (für die Blickrichtung).
    func update(grip: SIMD3<Float>?, head: SIMD3<Float>?, playerSpace: Entity,
                course: Course?, putter: PutterInteraction) {
        let now = ProcessInfo.processInfo.systemUptime
        guard let course else {
            putter.setHandModeActive(false)
            return
        }
        guard let grip else {
            if putter.isHandModeActive, now - lastSeen > Self.lostHandGrace {
                putter.setHandModeActive(false)
            }
            return
        }
        lastSeen = now
        putter.setHandModeActive(true)

        // Alles im Raum der Bahn rechnen (die Welt kann verschoben und gedreht sein).
        let hand = course.root.convert(position: grip, from: playerSpace)
        let forward = Self.forwardDirection(hand: hand, head: head.map { course.root.convert(position: $0, from: playerSpace) },
                                            fallback: course.root.convert(direction: [0, 0, -1], from: playerSpace))

        let headPosition = Self.clubHeadPosition(hand: hand, forward: forward, course: course)
        putter.applyHandPose(head: headPosition, yaw: CourseBuilder.yaw(facing: forward), shaftTarget: hand)
    }

    // MARK: - Geometrie

    /// Waagerechte Richtung vom Körper zur Hand (normiert).
    private static func forwardDirection(hand: SIMD3<Float>, head: SIMD3<Float>?, fallback: SIMD3<Float>) -> SIMD2<Float> {
        if let head {
            let delta = SIMD2<Float>(hand.x - head.x, hand.z - head.z)
            if simd_length(delta) > 0.05 { return simd_normalize(delta) }
        }
        let flat = SIMD2<Float>(fallback.x, fallback.z)
        return simd_length(flat) > 0.001 ? simd_normalize(flat) : [0, -1]
    }

    /// Position des Schlägerkopfs (Unterseite) so, dass der Griffpunkt genau in der Hand liegt.
    private static func clubHeadPosition(hand: SIMD3<Float>, forward: SIMD2<Float>, course: Course) -> SIMD3<Float> {
        let length = GolfClubEntity.gripDistance
        let headHeight = GolfClubEntity.headSize.y
        let handXZ = SIMD2<Float>(hand.x, hand.z)

        // Hängt der Putter frei (Hand hoch genug), liegt der Kopf senkrecht unter der Hand.
        let groundBelowHand = course.groundHeight(atX: hand.x, z: hand.z)
        if hand.y - length - headHeight >= groundBelowHand {
            return [hand.x, hand.y - length - headHeight, hand.z]
        }

        // Sonst liegt der Kopf auf dem Boden, vorn versetzt. Zwei Schritte, damit die
        // Geländehöhe am Kopf (Hügel) berücksichtigt wird.
        var groundAtHead = groundBelowHand
        var headXZ = handXZ
        for _ in 0..<2 {
            let vertical = max(hand.y - (groundAtHead + headHeight), 0)
            let horizontal = (max(length * length - vertical * vertical, 0)).squareRoot()
            headXZ = handXZ + forward * horizontal
            groundAtHead = course.groundHeight(atX: headXZ.x, z: headXZ.y)
        }
        return [headXZ.x, groundAtHead, headXZ.y]
    }
}
