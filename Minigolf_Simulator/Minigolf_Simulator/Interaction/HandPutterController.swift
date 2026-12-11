//
//  HandPutterController.swift
//  Minigolf_Simulator
//
//  Hand-Modus (nur Gerät): Der Putter wird über RealityKits `ManipulationComponent`
//  gegriffen – mit der Greifgeste (Daumen + Zeigefinger) direkt am Schläger oder mit
//  Blick + Pinch aus der Ferne. Berührungen ohne Greifgeste bewegen ihn nicht.
//
//  Aufbau: Die ManipulationComponent sitzt nicht am sichtbaren Schläger, sondern an einem
//  unsichtbaren Stellvertreter (`proxy`) mit denselben Greifformen. Das System bewegt den
//  Stellvertreter frei mit der Hand (alle Richtungen, alle Drehungen); der sichtbare
//  Schläger folgt ihm pro Frame mit Einschränkungen:
//  - Starr: Der Schaft behält seine feste, leichte Neigung (`GolfClubEntity.shaftTilt`).
//  - Drehung nur um die Hochachse – so viel, wie sich die Hand seit dem Greifen um die
//    Hochachse gedreht hat. Kippen und Rollen werden ignoriert.
//  - Der Punkt, an dem gegriffen wurde, bleibt in der Hand (kein Sprung beim Greifen).
//  - Der Kopf fährt nicht in den Boden (Rasen oder Hügel): Er bleibt dort stehen, ohne
//    wegzurutschen oder zu kippen, damit ein Bodenschlag (Seismischer Putt) erkannt wird.
//  Die Bahn wirkt nur als Boden; der Kopf kann über die Banden hinaus bewegt werden.
//
//  Loslassen: Der Schläger fällt auf den Boden. Versetzt das Spiel den Schläger während
//  des Greifens (z. B. hinter den Ball), folgt er der Hand bis zum Loslassen nicht mehr.
//  Solange nicht gegriffen wird, liegt der Stellvertreter genau auf dem Schläger.
//
//  Im Simulator bleibt der Drag-Modus aus `PutterInteraction` (Maus hoch = vor).
//

import Foundation
import RealityKit

@MainActor
final class HandPutterController {

    /// Weicht der Schläger um mehr als das von der zuletzt gesetzten Lage ab, hat ihn das
    /// Spiel versetzt (m bzw. rad).
    static let externalMoveTolerance: Float = 0.02
    static let externalTurnTolerance: Float = 0.05
    /// So weit darf der gemeldete Greifpunkt vom Schläger entfernt sein, sonst gilt der Griff.
    static let pivotTolerance: Float = 0.3

    private struct Grab {
        /// Gegriffener Punkt im Raum des Schlägers (= Raum des Stellvertreters beim Greifen).
        let anchor: SIMD3<Float>
        /// Ausrichtung des Stellvertreters beim Greifen (Raum der Bahn).
        let proxyOrientation: simd_quatf
        /// Drehung des Schlägers beim Greifen.
        let clubYaw: Float
        /// Zuletzt gesetzte Lage des Schlägers.
        var lastPosition: SIMD3<Float>?
        var lastYaw: Float = 0
        /// Das Spiel hat den Schläger versetzt: bis zum Loslassen nicht mehr folgen.
        var isDetached = false
    }

    /// Unsichtbarer Greif-Stellvertreter mit `ManipulationComponent`.
    private var proxy: Entity?
    private weak var club: GolfClubEntity?
    private var grab: Grab?

    // MARK: - Pro Frame

    /// Pro Frame aufrufen: Stellvertreter einrichten/nachführen, Schläger der Hand folgen lassen.
    func update(course: Course?, putter: PutterInteraction) {
        #if targetEnvironment(simulator)
        return
        #else
        guard let course else {
            removeProxy()
            return
        }
        let proxy = proxy(for: course)

        guard var current = grab else {
            // Nicht gegriffen: Stellvertreter liegt auf dem Schläger.
            proxy.transform = course.club.transform
            return
        }
        guard !current.isDetached else { return }
        let club = course.club

        // Hat das Spiel den Schläger versetzt? Dann nicht mehr folgen.
        if let last = current.lastPosition,
           simd_distance(club.position, last) > Self.externalMoveTolerance
            || abs(Self.wrapped(club.yaw - current.lastYaw)) > Self.externalTurnTolerance {
            current.isDetached = true
            grab = current
            putter.setHandModeActive(false)
            return
        }

        // Drehung um die Hochachse seit dem Greifen (Zerlegung relativ zur Startlage, stabil
        // in jeder Handhaltung).
        let turn = Self.wrapped(Self.twistAroundVertical(proxy.orientation * current.proxyOrientation.inverse))
        let yaw = current.clubYaw + turn
        let rotation = simd_quatf(angle: yaw, axis: [0, 1, 0])

        // Starrer Schläger: Der gegriffene Punkt liegt dort, wo die Hand ihn hält.
        let anchorInCourse = proxy.convert(position: current.anchor, to: course.root)
        var head = anchorInCourse - rotation.act(current.anchor)
        head.y = max(head.y, course.groundHeight(atX: head.x, z: head.z))
        putter.applyHandPose(head: head, yaw: yaw)

        current.lastPosition = club.position
        current.lastYaw = club.yaw
        grab = current
        #endif
    }

    // MARK: - Manipulation-Ereignisse

    /// `ManipulationEvents.WillBegin`: Greifen beginnt.
    func manipulationWillBegin(entity: Entity, pivot: SIMD3<Float>, course: Course?, putter: PutterInteraction) {
        guard let proxy, entity === proxy, let course else { return }
        let club = course.club
        // Der Stellvertreter lag beim Greifen auf dem Schläger: Sein Raum ist der des Schlägers.
        proxy.transform = club.transform
        grab = Grab(anchor: Self.grabbedPoint(pivot: pivot, proxy: proxy, club: club),
                    proxyOrientation: proxy.orientation, clubYaw: club.yaw)
        putter.setHandModeActive(true)
    }

    /// `ManipulationEvents.WillRelease` / `WillEnd`: Loslassen.
    func manipulationDidEnd(entity: Entity, course: Course?, putter: PutterInteraction) {
        guard let proxy, entity === proxy, grab != nil else { return }
        grab = nil
        putter.setHandModeActive(false)
        if let course { proxy.transform = course.club.transform }
    }

    // MARK: - Stellvertreter

    private func proxy(for course: Course) -> Entity {
        if let proxy, club === course.club, proxy.parent === course.root { return proxy }
        removeProxy()

        let club = course.club
        let proxy = Entity()
        proxy.name = "golfClubGrabProxy"
        ManipulationComponent.configureEntity(proxy, collisionShapes: GolfClubEntity.grabShapes)
        var manipulation = proxy.components[ManipulationComponent.self] ?? ManipulationComponent()
        manipulation.releaseBehavior = .stay
        manipulation.dynamics.inertia = .zero
        manipulation.dynamics.scalingBehavior = .none
        proxy.components.set(manipulation)
        proxy.transform = club.transform
        course.root.addChild(proxy)

        // Gegriffen wird nur noch über den Stellvertreter; Doppel-Pinch zählt dort ebenfalls.
        club.setTouchInputEnabled(false)
        club.grabProxy = proxy
        self.proxy = proxy
        self.club = club
        grab = nil
        return proxy
    }

    private func removeProxy() {
        proxy?.removeFromParent()
        proxy = nil
        club = nil
        grab = nil
    }

    // MARK: - Geometrie

    /// Gegriffener Punkt im Raum des Schlägers. In welchem Raum RealityKit den Greifpunkt
    /// meldet, wird geprüft: Es gilt die Deutung, die am nächsten am Schläger liegt.
    /// Passt keine, gilt der Griffpunkt.
    private static func grabbedPoint(pivot: SIMD3<Float>, proxy: Entity, club: GolfClubEntity) -> SIMD3<Float> {
        let candidates = [
            proxy.convert(position: pivot, from: nil),          // Szene
            proxy.convert(position: pivot, from: proxy.parent), // Raum der Bahn
            pivot                                               // Raum des Stellvertreters
        ]
        let head = club.headCenter(relativeTo: club)
        let gripEnd = club.gripEnd(relativeTo: club)
        let best = candidates.min { distance(from: $0, toSegment: head, gripEnd) < distance(from: $1, toSegment: head, gripEnd) }
        if let best, distance(from: best, toSegment: head, gripEnd) < pivotTolerance { return best }
        return club.gripPoint(relativeTo: club)
    }

    private static func distance(from point: SIMD3<Float>, toSegment a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
        let ab = b - a
        let t = min(max(simd_dot(point - a, ab) / max(simd_length_squared(ab), 1e-6), 0), 1)
        return simd_distance(point, a + ab * t)
    }

    /// Anteil der Drehung um die Hochachse (Swing-Twist-Zerlegung), in rad.
    private static func twistAroundVertical(_ q: simd_quatf) -> Float {
        2 * atan2(q.imag.y, q.real)
    }

    /// Winkel auf −π…π.
    private static func wrapped(_ angle: Float) -> Float {
        atan2(sin(angle), cos(angle))
    }
}
