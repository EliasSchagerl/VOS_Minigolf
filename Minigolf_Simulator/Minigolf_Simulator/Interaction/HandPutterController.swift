//
//  HandPutterController.swift
//  Minigolf_Simulator
//
//  Hand-Modus (nur Gerät): Der Putter folgt der rechten Hand, solange sie ihn mit der
//  Greifgeste (Daumen + Zeigefinger) hält.
//
//  Greifen:
//  - Die Greifgeste muss am Schläger beginnen (nah an Schaft oder Kopf). Eine Hand, die
//    nur in der Nähe ist oder ihn streift, bewegt ihn nicht.
//  - Gegriffen wird dort, wo die Finger sind: Der Abstand zwischen Fingern und Griffpunkt
//    bleibt erhalten, der Schläger springt beim Greifen nicht in die Hand.
//  - Finger auf → loslassen, der Schläger fällt auf den Boden. Versetzt das Spiel den
//    Schläger (z. B. hinter den Ball), wird er ebenfalls losgelassen.
//
//  Ausrichtung: Der Schläger ist starr – der Schaft behält immer seine feste, leichte
//  Neigung (`GolfClubEntity.shaftTilt`). Er dreht sich nur um die Hochachse, und zwar um
//  so viel, wie sich die Hand seit dem Greifen um die Hochachse gedreht hat. Kippen und
//  Rollen der Hand werden ignoriert.
//
//  Höhe: Der Kopf hängt starr unter dem Griff. Würde er in den Boden (Rasen oder Hügel)
//  fahren, bleibt er auf dem Boden – er rutscht dabei nicht weg und kippt nicht, damit
//  ein Bodenschlag (Seismischer Putt) sauber erkannt wird.
//  Die Bahn wirkt nur als Boden; der Kopf kann über die Banden hinaus bewegt werden.
//
//  Wird die rechte Hand länger als `lostHandGrace` nicht erkannt, wird losgelassen.
//  Ohne Hand-Tracking (Simulator) bleibt der Drag-Modus.
//

import Foundation
import RealityKit

@MainActor
final class HandPutterController {

    /// So lange darf die Hand verloren gehen, bevor losgelassen wird (s).
    static let lostHandGrace: TimeInterval = 0.4
    /// Greifgeste: Fingerspitzen enger als das → geschlossen; weiter als `pinchOpen` → offen.
    static let pinchClose: Float = 0.025
    static let pinchOpen: Float = 0.045
    /// So nah muss die Greifgeste am Schläger beginnen (m).
    static let grabRadius: Float = 0.12
    /// Glättung der Drehung (Zeitkonstante in s) gegen Zittern des Hand-Trackings.
    static let yawSmoothing: Double = 0.06
    /// Weicht der Schläger um mehr als das von der zuletzt gesetzten Lage ab, hat ihn das
    /// Spiel versetzt (m bzw. rad) → loslassen.
    static let externalMoveTolerance: Float = 0.02
    static let externalTurnTolerance: Float = 0.05

    private struct Grab {
        /// Griffpunkt minus Fingerpunkt beim Greifen (Raum der Bahn).
        let offset: SIMD3<Float>
        /// Ausrichtung der Hand beim Greifen (Raum der Bahn).
        let handOrientation: simd_quatf
        /// Drehung des Schlägers beim Greifen.
        let clubYaw: Float
        /// Geglättete Drehung seit dem Greifen.
        var turn: Float = 0
        /// Zuletzt gesetzte Lage des Schlägers.
        var lastPosition: SIMD3<Float>?
        var lastYaw: Float = 0
    }

    private var grab: Grab?
    private var isPinching = false
    private var lastSeen: TimeInterval = -.infinity
    private var lastUpdate: TimeInterval = 0

    /// Pro Frame aufrufen.
    /// - Parameter hand: Rechte Hand im Raum des Spielers (`nil` = nicht erkannt).
    func update(hand: RightHandPose?, playerSpace: Entity, course: Course?, putter: PutterInteraction) {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(max(now - lastUpdate, 0), 0.1)
        lastUpdate = now

        guard let course else {
            release(putter)
            return
        }
        guard let hand else {
            if now - lastSeen > Self.lostHandGrace {
                release(putter)
                isPinching = false
            }
            return
        }
        lastSeen = now
        // Hand-Tracking läuft: Berührungen sollen den Schläger nicht mehr per Drag bewegen.
        course.club.setDirectInputAllowed(false)

        let wasPinching = isPinching
        isPinching = hand.pinchDistance < (wasPinching ? Self.pinchOpen : Self.pinchClose)
        guard isPinching else {
            release(putter)
            return
        }

        // Alles im Raum der Bahn rechnen (die Welt kann verschoben und gedreht sein).
        let pinch = course.root.convert(position: hand.pinchPoint, from: playerSpace)
        let handOrientation = course.root.orientation(relativeTo: playerSpace).inverse * hand.orientation
        let club = course.club

        if grab == nil {
            // Nur eine Greifgeste, die gerade am Schläger beginnt, packt ihn.
            guard !wasPinching, Self.distance(from: pinch, toClub: club, in: course.root) < Self.grabRadius else { return }
            grab = Grab(offset: club.gripPoint(relativeTo: course.root) - pinch,
                        handOrientation: handOrientation, clubYaw: club.yaw)
            putter.setHandModeActive(true)
        }
        guard var current = grab else { return }

        // Hat das Spiel den Schläger versetzt? Dann loslassen.
        if let last = current.lastPosition,
           simd_distance(club.position, last) > Self.externalMoveTolerance
            || abs(Self.wrapped(club.yaw - current.lastYaw)) > Self.externalTurnTolerance {
            release(putter)
            return
        }

        // Drehung um die Hochachse folgt der Hand (geglättet). Gerechnet wird die Drehung
        // seit dem Greifen – so ist die Zerlegung um die Hochachse in jeder Handhaltung stabil.
        let targetTurn = Self.wrapped(Self.twistAroundVertical(handOrientation * current.handOrientation.inverse))
        let blend = Float(1 - exp(-dt / Self.yawSmoothing))
        current.turn += Self.wrapped(targetTurn - current.turn) * blend
        let yaw = current.clubYaw + current.turn
        let grip = pinch + simd_quatf(angle: current.turn, axis: [0, 1, 0]).act(current.offset)
        let headPosition = Self.clubHeadPosition(grip: grip, yaw: yaw, course: course)
        putter.applyHandPose(head: headPosition, yaw: yaw)

        current.lastPosition = club.position
        current.lastYaw = club.yaw
        grab = current
    }

    private func release(_ putter: PutterInteraction) {
        guard grab != nil else { return }
        grab = nil
        putter.setHandModeActive(false)
    }

    // MARK: - Drehung

    /// Anteil der Drehung um die Hochachse (Swing-Twist-Zerlegung), in rad.
    private static func twistAroundVertical(_ q: simd_quatf) -> Float {
        2 * atan2(q.imag.y, q.real)
    }

    /// Winkel auf −π…π.
    private static func wrapped(_ angle: Float) -> Float {
        atan2(sin(angle), cos(angle))
    }

    /// Abstand eines Punkts zum Schläger (Strecke Kopfmitte → Griffende).
    private static func distance(from point: SIMD3<Float>, toClub club: GolfClubEntity, in space: Entity) -> Float {
        let a = club.headCenter(relativeTo: space)
        let b = club.gripEnd(relativeTo: space)
        let ab = b - a
        let t = min(max(simd_dot(point - a, ab) / max(simd_length_squared(ab), 1e-6), 0), 1)
        return simd_distance(point, a + ab * t)
    }

    // MARK: - Geometrie

    /// Position des Schlägerkopfs (Unterseite) für einen starren Schläger mit fester
    /// Schaftneigung, dessen Griffpunkt bei `grip` liegt – höchstens bis auf den Boden.
    private static func clubHeadPosition(grip: SIMD3<Float>, yaw: Float, course: Course) -> SIMD3<Float> {
        let tilt = GolfClubEntity.shaftTilt
        let gripLocal = SIMD3<Float>(0, GolfClubEntity.headSize.y, 0)
            + SIMD3<Float>(0, cos(tilt), sin(tilt)) * GolfClubEntity.gripDistance
        var head = grip - simd_quatf(angle: yaw, axis: [0, 1, 0]).act(gripLocal)
        head.y = max(head.y, course.groundHeight(atX: head.x, z: head.z))
        return head
    }
}
