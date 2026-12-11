//
//  PutterInteraction.swift
//  Minigolf_Simulator
//
//  Bewegt den Putter per Drag (Hand-Pinch auf dem Gerät, Maus im Simulator),
//  misst die Schlägerkopf-Geschwindigkeit, erkennt Treffer am Ball und den Schlag
//  auf den Rasen (Seismischer Putt; im Simulator per Doppelklick).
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
    /// Ist der Seismische Putt gerade möglich? (Vom GameManager vorgegeben.)
    @ObservationIgnored var canSlam: () -> Bool = { false }
    /// Schlägerkopf hat kräftig auf den Rasen geschlagen (Position im Raum der Bahn).
    @ObservationIgnored var onSlam: (SIMD3<Float>) -> Void = { _ in }

    // MARK: Bodenschlag (Seismischer Putt)
    /// Mindest-Abwärtsgeschwindigkeit des Kopfs beim Aufprall auf den Rasen (m/s).
    static let minSlamSpeed: Float = 1.5
    /// So hoch lässt sich der Kopf auf dem Gerät anheben (m).
    static let maxLift: Float = 0.5
    /// Ausholhöhe der automatischen Schlagbewegung (Doppelklick im Simulator).
    static let autoSlamLift: Float = 0.3

    @ObservationIgnored private weak var course: Course?
    /// Raum des Spielers (bewegt sich nicht mit der Welt); Bezug für die Zeigerbewegung.
    @ObservationIgnored private weak var playerSpace: Entity?
    @ObservationIgnored private var dragStart: (pointer: SIMD3<Float>, club: SIMD3<Float>)?
    @ObservationIgnored private var headVelocity: SIMD3<Float> = .zero
    @ObservationIgnored private var lastUpdateTime: TimeInterval = 0
    @ObservationIgnored private var lastHitTime: TimeInterval = -.infinity
    /// Vertikale Kopfgeschwindigkeit (ungeglättet, damit ein schneller Schlag erkannt wird).
    @ObservationIgnored private var verticalSpeed: Float = 0
    /// Läuft gerade die automatische Schlagbewegung?
    @ObservationIgnored private var isAutoSlamming = false
    /// Hand-Modus: Der Putter folgt der rechten Hand (`HandPutterController`), Drag ist aus.
    private(set) var isHandModeActive = false

    /// Größter Sprung des Kopfs pro Update, der noch als Bewegung zählt (m).
    /// Größere Sprünge (Hand wieder erkannt, Putter neu platziert) gelten als Versetzen – kein Schlag.
    static let maxStepDistance: Float = 0.15

    // MARK: - Einrichtung

    /// Verbindet die Interaktion mit der aktuellen Bahn (`nil` beim Reset).
    /// - Parameter playerSpace: Entity, die sich mit dem Spieler bewegt (nicht mit der Welt).
    func attach(_ course: Course?, playerSpace: Entity?) {
        self.course = course
        self.playerSpace = playerSpace
        dragStart = nil
        headVelocity = .zero
        headSpeed = 0
        course?.club.setTouchInputEnabled(!isHandModeActive)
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

    /// Doppelklick/Doppel-Pinch auf den Putter: automatische Schlagbewegung auf den Rasen.
    /// Maus-Fallback für den Seismischen Putt (im Simulator steuert die vertikale Maus-
    /// bewegung bereits vor/zurück); funktioniert auch auf dem Gerät.
    var slamTapGesture: some Gesture {
        TapGesture(count: 2)
            .targetedToAnyEntity()
            .onEnded { [weak self] value in
                guard let self, let course = self.course, course.club.contains(value.entity) else { return }
                self.performAutoSlam(course: course)
            }
    }

    private func performAutoSlam(course: Course) {
        guard canSlam(), !isAutoSlamming else { return }
        isAutoSlamming = true
        dragStart = nil
        let club = course.club
        let ground = club.transform

        var lifted = ground
        lifted.translation.y += Self.autoSlamLift
        club.move(to: lifted, relativeTo: club.parent, duration: 0.22, timingFunction: .easeOut)

        Task { [weak self, weak club] in
            try? await Task.sleep(for: .seconds(0.24))
            guard let club else { return }
            club.move(to: ground, relativeTo: club.parent, duration: 0.07, timingFunction: .easeIn)
            try? await Task.sleep(for: .seconds(0.07))
            guard let self else { return }
            self.isAutoSlamming = false
            self.onSlam(ground.translation)
        }
    }

    // MARK: - Hand-Modus

    /// Schaltet den Hand-Modus um. Beim Ausschalten fällt der Putter auf den Boden und der
    /// Schaft kehrt in die Standardneigung zurück.
    func setHandModeActive(_ active: Bool) {
        guard active != isHandModeActive else { return }
        isHandModeActive = active
        dragStart = nil
        headVelocity = .zero
        headSpeed = 0
        verticalSpeed = 0
        lastUpdateTime = ProcessInfo.processInfo.systemUptime
        guard let course else { return }
        // Im Hand-Modus darf eine Berührung des Putters (Hand liegt am Griff, Finger streift
        // den Schaft) keinen Drag auslösen – sonst springt er zwischen Hand und Drag hin und her.
        course.club.setTouchInputEnabled(!active)
        // Laufende Animationen (z. B. „zurück auf den Boden“) würden gegen die Handpose kämpfen.
        course.club.stopAllAnimations()
        guard !active else { return }
        course.club.resetShaft()
        let club = course.club.position
        course.club.position.y = course.groundHeight(atX: club.x, z: club.z)
    }

    /// Hand-Modus: Kopf auf `target` setzen und Schlagfläche nach `yaw` drehen (Raum der Bahn);
    /// `shaftTarget` ist der Griffpunkt, auf den der Schaft zeigt.
    func applyHandPose(head target: SIMD3<Float>, yaw: Float, shaftTarget: SIMD3<Float>) {
        guard isHandModeActive, let course, !isAutoSlamming else { return }
        course.club.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])
        moveHead(to: target, course: course, now: ProcessInfo.processInfo.systemUptime)
        course.club.pointShaft(atCourseSpacePoint: shaftTarget)
    }

    private func dragChanged(_ value: EntityTargetValue<DragGesture.Value>) {
        guard let course, course.club.contains(value.entity), !isAutoSlamming, !isHandModeActive else { return }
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
        // Maus hoch = vom Spieler weg (−Z im Raum des Spielers). Anheben gibt es hier nicht.
        playerDelta.z -= playerDelta.y
        let lift: Float = 0
        #else
        // Gerät: Hand heben hebt den Schläger (für den Seismischen Putt).
        // Die Höhe zählt über dem Gelände an der Startposition (Rasen oder Hügel).
        let startLift = start.club.y - course.groundHeight(atX: start.club.x, z: start.club.z)
        let lift = min(max(startLift + playerDelta.y, 0), Self.maxLift)
        #endif
        playerDelta.y = 0
        let delta = course.root.convert(direction: playerDelta, from: playerSpace)

        // Der Kopf gleitet über das Gelände (Rasen inkl. Hügel), plus Anhebung.
        let bounds = course.clubBounds
        let x = min(max(start.club.x + delta.x, bounds.min.x), bounds.max.x)
        let z = min(max(start.club.z + delta.z, bounds.min.y), bounds.max.y)
        let target = SIMD3<Float>(x, course.groundHeight(atX: x, z: z) + lift, z)
        moveHead(to: target, course: course, now: now)
    }

    /// Gemeinsam für Drag und Hand: Kopf versetzen, Geschwindigkeit messen,
    /// Bodenschlag (Seismischer Putt) und Treffer am Ball auswerten.
    private func moveHead(to target: SIMD3<Float>, course: Course, now: TimeInterval) {
        let club = course.club
        let previous = club.position
        club.position = target

        // Großer Sprung: nur versetzen, nichts auswerten.
        if simd_length(target - previous) > Self.maxStepDistance {
            headVelocity = .zero
            headSpeed = 0
            verticalSpeed = 0
            lastUpdateTime = now
            return
        }

        let previousLift = previous.y - course.groundHeight(atX: previous.x, z: previous.z)
        let lift = target.y - course.groundHeight(atX: target.x, z: target.z)
        updateVelocity(from: previous, to: target, liftChange: lift - previousLift, now: now)
        checkSlam(previousLift: previousLift, lift: lift, impact: target)
        checkHit(from: previous, to: target, now: now, course: course)
    }

    /// Kopf schlägt von oben schnell auf den Boden → Seismischer Putt (falls verfügbar).
    /// Gemessen wird die Höhe über dem Gelände, damit Bergab-Gleiten am Hügel nicht auslöst.
    private func checkSlam(previousLift: Float, lift: Float, impact: SIMD3<Float>) {
        guard previousLift > 0.005, lift <= 0.0005,
              verticalSpeed <= -Self.minSlamSpeed, canSlam() else { return }
        onSlam(impact)
    }

    private func dragEnded(_ value: EntityTargetValue<DragGesture.Value>) {
        // Nur einen Drag beenden, der wirklich gestartet wurde – nie im Hand-Modus.
        guard let course, course.club.contains(value.entity), dragStart != nil, !isHandModeActive else { return }
        dragStart = nil
        headVelocity = .zero
        headSpeed = 0
        verticalSpeed = 0
        // Angehoben losgelassen: Schläger zurück auf den Boden.
        let club = course.club.position
        let ground = course.groundHeight(atX: club.x, z: club.z)
        if !isAutoSlamming, club.y > ground {
            var grounded = course.club.transform
            grounded.translation.y = ground
            course.club.move(to: grounded, relativeTo: course.club.parent, duration: 0.15, timingFunction: .easeIn)
        }
    }

    // MARK: - Geschwindigkeit

    private func updateVelocity(from previous: SIMD3<Float>, to current: SIMD3<Float>,
                                liftChange: Float, now: TimeInterval) {
        let dt = max(now - lastUpdateTime, 1.0 / 240.0)
        lastUpdateTime = now
        var instant = (current - previous) / Float(dt)
        // Vertikal zählt nur die Änderung der Anhebung (nicht das Gelände unter dem Kopf).
        verticalSpeed = liftChange / Float(dt)
        instant.y = 0
        let smoothing = BallPhysicsConfig.headVelocitySmoothing
        headVelocity = headVelocity * smoothing + instant * (1 - smoothing)
        headSpeed = simd_length(headVelocity)
    }

    // MARK: - Treffer

    private func checkHit(from p0: SIMD3<Float>, to p1: SIMD3<Float>, now: TimeInterval, course: Course) {
        guard canStrike(), now - lastHitTime >= BallPhysicsConfig.hitCooldown else { return }
        guard headSpeed >= BallPhysicsConfig.minHeadSpeed else { return }

        // Angehobener Kopf (über dem Ball) trifft nicht.
        let ballTop = course.ball.position.y + GolfBallEntity.radius
        if min(p0.y, p1.y) > ballTop { return }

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
