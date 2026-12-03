//
//  GameManager.swift
//  Minigolf_Simulator
//
//  Steuert den Spielablauf: Zustandswechsel, Erzeugen und Entfernen der Bahn, Reset,
//  Schläge, Seismischer Putt, Einlochen sowie Schlag- und Versuchszählung. Veröffentlicht `GameEvent`s
//  an alle Abonnenten.
//
//  Der GameManager kennt weder Hebel noch Putter-Geste. Er bekommt nur Signale
//  („Hebel gezogen“, „Ball getroffen“, Ergebnisse des `BallMonitorSystem`) und
//  entscheidet anhand des Zustands, was passiert.
//

import RealityKit
import SwiftUI

@MainActor
@Observable
final class GameManager {

    /// Dauer der Einblend-Animation der Bahn.
    static let activationDuration: TimeInterval = 0.5
    /// Dauer, mit der die Bahn nach einem Schlag zum Spieler gleitet.
    static let repositionDuration: TimeInterval = 0.8

    // MARK: Seismischer Putt
    /// Maximaler Abstand Ball–Lochmitte, ab dem der Seismische Putt verfügbar ist (m).
    static let trickShotRange: Float = 0.25
    /// Ankunftsgeschwindigkeit am Loch, auf die der Hüpfer zielt (m/s, unter der Einfang-Grenze).
    static let trickShotArrivalSpeed: Float = 0.3
    /// Aufwärtsgeschwindigkeit des Hüpfers (m/s) – ca. 3 cm Sprunghöhe.
    static let trickShotHopSpeed: Float = 0.75
    /// Zufällige Streuung: Richtung (±Radiant) und Stärke (Faktor) – entscheidet über Treffer oder Lip-out.
    static let trickShotAngleScatter: Float = 9 * .pi / 180
    static let trickShotSpeedScatter: ClosedRange<Float> = 0.9...1.15

    // MARK: Bandenstoß
    /// Liegt die Ballmitte höchstens so weit von ihrer Grenze an der Bande entfernt, ist der Bandenstoß möglich (m).
    static let borderReleaseRange: Float = 0.05
    /// So weit soll der Bandenstoß den Ball von der Bande wegschieben (m).
    static let borderReleaseDistance: Float = 0.25
    /// Aufwärtsgeschwindigkeit des kleinen Hüpfers beim Bandenstoß (m/s).
    static let borderReleaseHopSpeed: Float = 0.5

    private(set) var state: GameState = .ready
    /// Anzahl gestarteter Experimente (Hebelzüge zum Start) seit App-Start.
    private(set) var attempt = 0
    /// Schläge auf der aktuellen Bahn (inkl. Strafschläge).
    private(set) var strokes = 0
    /// Aktuelle Bahn – bzw. im Zustand `ready` die Bahn, die als Nächstes kommt.
    /// Die Bahnen wechseln sich pro Versuch ab (`CourseLayout.forAttempt`).
    private(set) var layout: CourseLayout = .forAttempt(1)
    /// Bestes Ergebnis pro Bahn (wenigste Schläge bis zum Einlochen) seit App-Start.
    private(set) var bestStrokesByLayout: [CourseLayout: Int] = [:]
    /// Bestes Ergebnis der aktuellen Bahn.
    var bestStrokes: Int? { bestStrokesByLayout[layout] }
    /// Kurzer Hinweis zum letzten Ereignis (z. B. „Aus! +1 Strafschlag“), `nil` = keiner.
    private(set) var notice: String?
    /// Seismischer Putt gerade möglich (Ball ruht nah am Loch, auf dieser Bahn noch nicht benutzt).
    private(set) var isTrickShotAvailable = false
    /// Bandenstoß gerade möglich (Ball ruht direkt an einer Bande oder in einer Ecke).
    private(set) var isBorderReleaseAvailable = false
    /// Seismischer Putt auf dieser Bahn bereits benutzt (einmal pro Bahn).
    private(set) var hasUsedTrickShot = false
    /// Auf dieser Bahn erledigte Gegner („Versuchsobjekte neutralisiert“).
    private(set) var creaturesDefeated = 0
    /// Boss-Bahn: verbleibende Lebenspunkte des Riesen-Blobs (`nil` auf anderen Bahnen).
    private(set) var bossHealth: Int?
    /// Lebenspunkte des Riesen-Blobs zu Beginn.
    static let bossMaxHealth = 5

    var par: Int { layout.par }

    /// Aktuell erzeugte Bahn, `nil` im Zustand `ready`.
    @ObservationIgnored private(set) var course: Course?

    /// Labor-Welt, in die die Bahn gesetzt wird; bewegt sich beim „Zum-Ball-Ziehen“.
    @ObservationIgnored private weak var world: Entity?
    @ObservationIgnored private var subscribers: [(GameEvent) -> Void] = []
    @ObservationIgnored private var activationTask: Task<Void, Never>?
    @ObservationIgnored private var repositionTask: Task<Void, Never>?

    /// Zeitpunkt (Systemlaufzeit), bis zu dem die Welt animiert gleitet.
    @ObservationIgnored private var worldMoveEndTime: TimeInterval = 0
    /// `true`, solange die Labor-Welt animiert gleitet (Zum-Ball-Ziehen, Reset).
    var isWorldMoving: Bool { ProcessInfo.processInfo.systemUptime < worldMoveEndTime }

    /// Letzte Ruheposition des Balls (relativ zur Bahn) – Ziel beim Zurücksetzen.
    @ObservationIgnored private var lastRestPosition: SIMD3<Float> = CourseBuilder.ballStartPosition

    /// `true`, wenn der Ball gerade geschlagen werden darf.
    var canStrike: Bool { state == .aiming }
    /// `true`, wenn der Seismische Putt jetzt ausgelöst werden darf.
    var canTrickShot: Bool { state == .aiming && isTrickShotAvailable }
    /// `true`, wenn der Bandenstoß jetzt ausgelöst werden darf.
    var canBorderRelease: Bool { state == .aiming && isBorderReleaseAvailable }
    /// Löst ein Bodenschlag gerade etwas aus (Seismischer Putt oder Bandenstoß)?
    var canSlam: Bool { canTrickShot || canBorderRelease }

    /// Statuszeile für das Scoreboard (berücksichtigt den Seismischen Putt).
    var statusText: String {
        if canTrickShot {
            #if targetEnvironment(simulator)
            return "Seismischer Putt: Doppelklick auf den Putter"
            #else
            return "Seismischer Putt: Schläger kräftig auf den Rasen schlagen"
            #endif
        }
        if canBorderRelease {
            #if targetEnvironment(simulator)
            return "Bandenstoß: Doppelklick auf den Putter löst den Ball von der Bande"
            #else
            return "Bandenstoß: Schläger auf den Rasen schlagen löst den Ball von der Bande"
            #endif
        }
        return state.statusText
    }

    // MARK: - Einrichtung

    /// Legt fest, in welche Welt-Gruppe die Bahn gesetzt wird (Parent = Raum des Spielers).
    func attach(world: Entity) {
        self.world = world
    }

    /// Registriert einen Empfänger für Spielereignisse.
    func subscribe(_ handler: @escaping (GameEvent) -> Void) {
        subscribers.append(handler)
    }

    // MARK: - Eingaben

    /// Wird genau einmal pro Hebelzug aufgerufen.
    func leverPulled() {
        switch state {
        case .ready:
            startExperiment()
        case .activating:
            break // Aufbau läuft noch – Zug ignorieren.
        case .aiming, .ballRolling, .holed, .ballStolen:
            reset()
        }
    }

    /// Wird von der Putter-Interaktion bei einem Treffer aufgerufen.
    /// - Parameter ballVelocity: gewünschte Ballgeschwindigkeit (Raum der Bahn).
    func strike(ballVelocity: SIMD3<Float>) {
        guard canStrike, let course else { return }
        course.ball.launch(velocity: ballVelocity)
        strokes += 1
        notice = nil
        setTrickShotAvailable(false)
        setMonitorActive(true)
        transition(to: .ballRolling)
        publish(.strokeTaken(strokes: strokes))
    }

    // MARK: - Gegner

    /// Gegner sind nur während des Spiels unterwegs (nicht beim Aufbau, nach dem Einlochen oder davor).
    var allowsCreatures: Bool { state == .aiming || state == .ballRolling || state == .ballStolen }

    /// Ein Schleim-Blob schubst den Ball. Zählt nicht als Schlag.
    /// - Parameter velocity: zusätzliche Ballgeschwindigkeit (Raum der Bahn).
    func nudgeBall(velocity: SIMD3<Float>) {
        // Nicht während die Welt zum Ball gleitet – sonst würde der Ball rollen, obwohl
        // der Zustand danach auf `aiming` wechselt.
        guard state == .aiming || state == .ballRolling, !isWorldMoving, let course else { return }
        if state == .aiming {
            course.ball.launch(velocity: velocity)
            setTrickShotAvailable(false)
            setMonitorActive(true)
            transition(to: .ballRolling)
        } else {
            course.ball.launch(velocity: course.ball.velocity + velocity)
        }
        publish(.ballNudged)
    }

    /// Eine Fräsdrohne hat den Spieler getroffen: Strafschlag.
    func playerHitByCreature() {
        guard allowsCreatures else { return }
        strokes += 1
        notice = "Getroffen! +1 Strafschlag"
        publish(.playerHit)
    }

    // MARK: - Boss-Bahn

    /// Der Ball hat den Boss getroffen.
    func bossHit() {
        guard let health = bossHealth, health > 0 else { return }
        bossHealth = health - 1
        notice = health - 1 > 0 ? "Treffer! Noch \(health - 1)" : nil
        publish(.bossHit(remaining: health - 1))
    }

    /// Der Boss ist besiegt: Loch öffnen.
    func bossDefeated() {
        guard let course else { return }
        bossHealth = 0
        course.bossPosition = nil
        course.setHoleOpen(true, animated: true)
        notice = "Boss besiegt! Das Loch ist offen"
        publish(.bossDefeated)
        publish(.creatureDefeated(.bossBlob))
        creaturesDefeated += 1
        // Liegt der Ball gerade still, zeigt der Putter jetzt zum Loch.
        if state == .aiming {
            CourseBuilder.placeClubBehindBall(in: course)
        }
    }

    /// Der Dieb schnappt sich den Ball. Nur wenn der Ball liegt oder rollt.
    /// - Returns: `true`, wenn der Ball jetzt gestohlen ist.
    @discardableResult
    func stealBall() -> Bool {
        guard state == .aiming || state == .ballRolling, !isWorldMoving, let course else { return false }
        course.ball.disablePhysics()
        setMonitorActive(false)
        setTrickShotAvailable(false)
        notice = "Ball gestohlen!"
        transition(to: .ballStolen)
        publish(.ballStolen)
        return true
    }

    /// Der Dieb wurde erwischt: Der Ball fällt an `position` (Raum der Bahn) zu Boden.
    func dropStolenBall(at position: SIMD3<Float>) {
        guard state == .ballStolen, let course else { return }
        let bounds = course.ballBounds
        let x = min(max(position.x, bounds.min.x), bounds.max.x)
        let z = min(max(position.z, bounds.min.y), bounds.max.y)
        let resting = SIMD3<Float>(x, course.groundHeight(atX: x, z: z) + GolfBallEntity.radius, z)
        course.ball.position = resting
        course.ball.enablePhysics()
        course.ball.stop()
        lastRestPosition = resting
        notice = "Ball zurückerobert!"
        publish(.ballRecovered)
        bringBallToPlayer(course) { [weak self] in
            self?.transition(to: .aiming)
            self?.updateTrickShotAvailability()
        }
    }

    /// Der Dieb ist mit dem Ball entkommen: Strafschlag, Ball zurück an die letzte Ruheposition.
    func ballEscaped() {
        guard state == .ballStolen, let course else { return }
        strokes += 1
        notice = "Ball geklaut! +1 Strafschlag"
        course.ball.position = lastRestPosition
        course.ball.enablePhysics()
        course.ball.stop()
        publish(.ballEscaped)
        bringBallToPlayer(course) { [weak self] in
            self?.transition(to: .aiming)
            self?.updateTrickShotAvailability()
        }
    }

    func creatureSpawned(_ kind: CreatureKind) {
        publish(.creatureSpawned(kind))
    }

    func creatureDefeated(_ kind: CreatureKind) {
        creaturesDefeated += 1
        publish(.creatureDefeated(kind))
    }

    /// Seismischer Putt: Der Ball hüpft Richtung Loch. Zählt als Schlag, einmal pro Bahn.
    /// Die Stärke wird aus dem Abstand berechnet, eine kleine Streuung entscheidet über Erfolg.
    /// - Returns: `true`, wenn der Trickschlag ausgelöst wurde (für die Effekte).
    @discardableResult
    func trickShot() -> Bool {
        guard canTrickShot, let course else { return false }
        let ball = course.ball.position
        let hole = course.hole.position
        let toHole = SIMD2<Float>(hole.x - ball.x, hole.z - ball.z)
        let distance = simd_length(toHole)
        let direction = distance > 0.001 ? toHole / distance : CourseBuilder.directionToHole(in: course)

        // Gedämpfte Bewegung: v(s) ≈ v0 − k·s  →  v0 = k·d + Ankunftsgeschwindigkeit
        let baseSpeed = BallPhysicsConfig.ballLinearDamping * distance + Self.trickShotArrivalSpeed
        let speed = baseSpeed * Float.random(in: Self.trickShotSpeedScatter)
        let angle = Float.random(in: -Self.trickShotAngleScatter...Self.trickShotAngleScatter)
        let horizontal = simd_quatf(angle: angle, axis: [0, 1, 0]).act(SIMD3<Float>(direction.x, 0, direction.y)) * speed

        course.ball.launch(velocity: horizontal + [0, Self.trickShotHopSpeed, 0])
        strokes += 1
        hasUsedTrickShot = true
        setTrickShotAvailable(false)
        notice = "Seismischer Putt!"
        setMonitorActive(true)
        transition(to: .ballRolling)
        publish(.strokeTaken(strokes: strokes))
        publish(.trickShotUsed)
        return true
    }

    /// Prüft nach jedem Ruhezustand, ob der Seismische Putt verfügbar wird.
    /// Prüft nach jedem Ruhezustand die Spezialschläge per Bodenschlag:
    /// Seismischer Putt (nah am Loch, einmal pro Bahn) hat Vorrang vor dem Bandenstoß (Ball an der Bande).
    private func updateTrickShotAvailability() {
        guard let course, state == .aiming else {
            setTrickShotAvailable(false)
            return
        }
        let ball = course.ball.position
        var trickShot = false
        if !hasUsedTrickShot, course.isHoleOpen {
            let hole = course.hole.position
            trickShot = simd_length(SIMD2<Float>(hole.x - ball.x, hole.z - ball.z)) <= Self.trickShotRange
        }
        setTrickShotAvailable(trickShot)
        if trickShot {
            notice = "Seismischer Putt bereit!"
            publish(.trickShotAvailable)
            return
        }

        isBorderReleaseAvailable = borderReleaseDirection(in: course) != nil
        if isBorderReleaseAvailable {
            notice = "Ball an der Bande!"
            publish(.borderReleaseAvailable)
        }
    }

    /// Setzt die Verfügbarkeit des Seismischen Putts. `false` schaltet auch den Bandenstoß ab
    /// (alle Aufrufer mit `false` sind Situationen, in denen der Ball nicht mehr ruht).
    private func setTrickShotAvailable(_ available: Bool) {
        isTrickShotAvailable = available
        if !available { isBorderReleaseAvailable = false }
        course?.hole.setHighlighted(available)
    }

    /// Richtung weg von den Banden, an denen der Ball anliegt (in einer Ecke schräg), sonst `nil`.
    private func borderReleaseDirection(in course: Course) -> SIMD2<Float>? {
        let bounds = course.ballBounds
        let ball = SIMD2<Float>(course.ball.position.x, course.ball.position.z)
        let range = Self.borderReleaseRange
        var direction = SIMD2<Float>(0, 0)
        if ball.x - bounds.min.x < range { direction.x += 1 }
        if bounds.max.x - ball.x < range { direction.x -= 1 }
        if ball.y - bounds.min.y < range { direction.y += 1 }
        if bounds.max.y - ball.y < range { direction.y -= 1 }
        return simd_length(direction) > 0 ? simd_normalize(direction) : nil
    }

    /// Bandenstoß: Die Stoßwelle löst den Ball von der Bande (kleiner Hüpfer, ca. 25 cm weg).
    /// Rettungshilfe – zählt nicht als Schlag und ist beliebig oft möglich.
    /// - Returns: `true`, wenn der Bandenstoß ausgelöst wurde (für die Effekte).
    @discardableResult
    func borderRelease() -> Bool {
        guard canBorderRelease, let course, let direction = borderReleaseDirection(in: course) else { return false }
        let speed = BallPhysicsConfig.ballLinearDamping * Self.borderReleaseDistance + 0.2
        course.ball.launch(velocity: [direction.x * speed, Self.borderReleaseHopSpeed, direction.y * speed])
        isBorderReleaseAvailable = false
        notice = "Bandenstoß!"
        setMonitorActive(true)
        transition(to: .ballRolling)
        publish(.borderRelease)
        return true
    }

    // MARK: - Ballüberwachung

    private func handle(_ event: BallMonitorEvent) {
        guard state == .ballRolling, let course else { return }
        let ball = course.ball

        switch event {
        case .stopped:
            ball.stop()
            lastRestPosition = ball.position
            bringBallToPlayer(course) { [weak self] in
                self?.transition(to: .aiming)
                self?.publish(.ballStopped)
                self?.updateTrickShotAvailability()
            }

        case .outOfBounds:
            ball.stop(at: lastRestPosition, relativeTo: course.root)
            strokes += 1
            notice = "Aus! +1 Strafschlag"
            publish(.outOfBounds)
            bringBallToPlayer(course) { [weak self] in
                self?.transition(to: .aiming)
                self?.updateTrickShotAvailability()
            }

        case .holed:
            sinkBall(ball, into: course)
            if bestStrokes.map({ strokes < $0 }) ?? true {
                bestStrokesByLayout[layout] = strokes
            }
            notice = Self.scoreName(strokes: strokes, par: par)
            transition(to: .holed)
            publish(.holed(strokes: strokes, par: par))
        }
    }

    /// „Zieht“ den Spieler zum Ball: Da sich der Spieler nicht bewegen lässt, gleitet die ganze
    /// Labor-Welt (Raum, Glaskasten, Bahn …) so, dass der Ball wieder an der Startposition vor
    /// dem Spieler liegt und das Loch geradeaus (−Z) zeigt. Der Putter wird vorher hinter den
    /// Ball gestellt. Hebel, Monitor und Konfetti bleiben beim Spieler.
    private func bringBallToPlayer(_ course: Course, completion: @escaping () -> Void) {
        guard let world else { return }
        CourseBuilder.placeClubBehindBall(in: course)

        // Ball und Richtung im Raum der Welt (die Bahn liegt ungedreht in der Welt).
        let direction = CourseBuilder.directionToHole(in: course)
        let rotation = simd_quatf(angle: -CourseBuilder.yaw(facing: direction), axis: [0, 1, 0])
        let rotatedBall = rotation.act(course.ball.position(relativeTo: world))
        let start = CourseBuilder.ballStartPosition

        let target = Transform(
            scale: .one,
            rotation: rotation,
            translation: [start.x - rotatedBall.x, world.position.y, start.z - rotatedBall.z]
        )
        world.move(to: target, relativeTo: world.parent,
                   duration: Self.repositionDuration, timingFunction: .easeInOut)
        markWorldMoving()

        repositionTask?.cancel()
        repositionTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.repositionDuration))
            guard let self, !Task.isCancelled, self.course === course else { return }
            completion()
        }
    }

    private func setMonitorActive(_ active: Bool) {
        guard let ball = course?.ball, var monitor = ball.components[BallMonitorComponent.self] else { return }
        if active {
            monitor.activate()
        } else {
            monitor.isActive = false
        }
        ball.components.set(monitor)
    }

    /// Ball wird zur Lochmitte gezogen und sinkt unter die Rasenoberfläche.
    private func sinkBall(_ ball: GolfBallEntity, into course: Course) {
        ball.disablePhysics()
        let hole = course.hole.position

        var lip = ball.transform
        lip.translation = [hole.x, CourseBuilder.turfTopY + GolfBallEntity.radius * 0.6, hole.z]
        ball.move(to: lip, relativeTo: course.root, duration: 0.12, timingFunction: .easeOut)

        Task { [weak ball, weak root = course.root] in
            try? await Task.sleep(for: .seconds(0.12))
            guard let ball, let root else { return }
            var bottom = ball.transform
            bottom.translation = [hole.x, CourseBuilder.turfTopY - GolfBallEntity.radius * 2, hole.z]
            ball.move(to: bottom, relativeTo: root, duration: 0.3, timingFunction: .easeIn)
        }
    }

    /// Bezeichnung des Ergebnisses relativ zum Par.
    static func scoreName(strokes: Int, par: Int) -> String {
        if strokes == 1 { return "Hole-in-One!" }
        switch strokes - par {
        case ...(-2): return "Eagle!"
        case -1: return "Birdie!"
        case 0: return "Par"
        case 1: return "Bogey"
        case 2: return "Double Bogey"
        default: return "+\(strokes - par) über Par"
        }
    }

    // MARK: - Ablauf

    private func startExperiment() {
        guard let world else { return }
        transition(to: .activating)
        attempt += 1
        layout = .forAttempt(attempt)
        strokes = 0
        notice = nil
        isTrickShotAvailable = false
        hasUsedTrickShot = false
        creaturesDefeated = 0
        bossHealth = layout == .boss ? Self.bossMaxHealth : nil
        lastRestPosition = CourseBuilder.ballStartPosition

        let newCourse = CourseBuilder.makeCourse(layout)
        newCourse.ball.components.set(BallMonitorComponent(
            holeCenter: newCourse.hole.position,
            turfTopY: CourseBuilder.turfTopY,
            boundsMin: newCourse.ballBounds.min,
            boundsMax: newCourse.ballBounds.max,
            isHoleOpen: newCourse.isHoleOpen,
            onEvent: { [weak self] event in self?.handle(event) }
        ))
        world.addChild(newCourse.root)
        course = newCourse
        playAppearAnimation(for: newCourse.root)
        publish(.experimentStarted(attempt: attempt))

        activationTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.activationDuration))
            guard let self, !Task.isCancelled, self.state == .activating else { return }
            // Physik erst nach dem Einblenden, damit der Ball nicht durch die flache Bahn fällt.
            self.course?.ball.enablePhysics()
            self.transition(to: .aiming)
        }
    }

    /// Entfernt die Bahn als Gruppe und setzt den Zustand auf `ready`.
    /// Der Hebel setzt sich selbst zurück (Rückfederung, Winkel 0°, `hasTriggered` beim Loslassen).
    func reset() {
        activationTask?.cancel()
        activationTask = nil
        repositionTask?.cancel()
        repositionTask = nil
        setMonitorActive(false)
        setTrickShotAvailable(false)
        course?.root.removeFromParent()
        course = nil
        strokes = 0
        notice = nil
        hasUsedTrickShot = false
        bossHealth = nil
        // Welt gleitet zurück in die Ausgangslage, damit der nächste Versuch gleich beginnt.
        if let world {
            world.move(to: Transform.identity, relativeTo: world.parent,
                       duration: Self.repositionDuration, timingFunction: .easeInOut)
            markWorldMoving()
        }
        // Nächster Versuch spielt auf der anderen Bahn.
        layout = .forAttempt(attempt + 1)
        transition(to: .ready)
        publish(.reset)
    }

    // MARK: - Hilfen

    private func markWorldMoving() {
        worldMoveEndTime = ProcessInfo.processInfo.systemUptime + Self.repositionDuration + 0.05
    }

    private func transition(to newState: GameState) {
        guard state != newState else { return }
        state = newState
    }

    private func publish(_ event: GameEvent) {
        for subscriber in subscribers {
            subscriber(event)
        }
    }

    /// Bahn wächst aus der Bodenebene heraus.
    private func playAppearAnimation(for entity: Entity) {
        var target = entity.transform
        target.scale = [1, 1, 1]
        entity.scale = [1, 0.01, 1]
        entity.move(to: target, relativeTo: entity.parent, duration: Self.activationDuration, timingFunction: .easeOut)
    }
}
