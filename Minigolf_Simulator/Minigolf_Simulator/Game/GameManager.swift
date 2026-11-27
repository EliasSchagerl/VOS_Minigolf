//
//  GameManager.swift
//  Minigolf_Simulator
//
//  Steuert den Spielablauf: Zustandswechsel, Erzeugen und Entfernen der Bahn, Reset,
//  Schläge und Versuchszählung. Veröffentlicht `GameEvent`s an alle Abonnenten.
//
//  Der GameManager kennt weder Hebel noch Putter-Geste. Er bekommt nur Signale
//  („Hebel gezogen“, „Ball getroffen“) und entscheidet anhand des Zustands, was passiert.
//

import RealityKit
import SwiftUI

@MainActor
@Observable
final class GameManager {

    /// Dauer der Einblend-Animation der Bahn.
    static let activationDuration: TimeInterval = 0.5

    private(set) var state: GameState = .ready
    /// Anzahl gestarteter Experimente seit App-Start.
    private(set) var attempt = 0
    /// Schläge auf der aktuellen Bahn (inkl. Strafschläge).
    private(set) var strokes = 0

    /// Aktuell erzeugte Bahn, `nil` im Zustand `ready`.
    @ObservationIgnored private(set) var course: Course?

    /// Root, unter der die Bahn erzeugt wird (gleiche Basis wie der Hebel).
    @ObservationIgnored private weak var setupRoot: Entity?
    @ObservationIgnored private var subscribers: [(GameEvent) -> Void] = []
    @ObservationIgnored private var activationTask: Task<Void, Never>?

    /// Letzte Ruheposition des Balls (relativ zur Bahn) – Ziel beim Zurücksetzen.
    @ObservationIgnored private var lastRestPosition: SIMD3<Float> = CourseBuilder.ballStartPosition
    /// Wie lange der Ball schon unter der Ruhe-Schwelle liegt.
    @ObservationIgnored private var slowTime: Double = 0

    /// `true`, wenn der Ball gerade geschlagen werden darf.
    var canStrike: Bool { state == .aiming }

    // MARK: - Einrichtung

    /// Legt fest, unter welcher Root die Bahn erzeugt wird.
    func attach(to root: Entity) {
        setupRoot = root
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
        case .aiming, .ballRolling, .holed:
            reset()
        }
    }

    /// Wird von der Putter-Interaktion bei einem Treffer aufgerufen.
    /// - Parameter ballVelocity: gewünschte Ballgeschwindigkeit (Raum der Bahn).
    func strike(ballVelocity: SIMD3<Float>) {
        guard canStrike, let course else { return }
        course.ball.launch(velocity: ballVelocity)
        strokes += 1
        slowTime = 0
        transition(to: .ballRolling)
        publish(.strokeTaken(strokes: strokes))
    }

    /// Pro Frame aufrufen (SceneEvents.Update). Erkennt Ruhe und Herunterfallen.
    /// Vereinfachte Vorstufe; die vollständige Überwachung inkl. Loch folgt in Phase 7.
    func update(deltaTime: Double) {
        guard state == .ballRolling, let course else { return }
        let ball = course.ball

        if ball.position.y < CourseBuilder.turfTopY + BallPhysicsConfig.fallOffHeight {
            ball.stop(at: lastRestPosition, relativeTo: course.root)
            strokes += 1 // Strafschlag
            transition(to: .aiming)
            publish(.outOfBounds)
            return
        }

        if simd_length(ball.velocity) < BallPhysicsConfig.restSpeedThreshold {
            slowTime += deltaTime
            if slowTime >= BallPhysicsConfig.restDuration {
                ball.stop()
                lastRestPosition = ball.position
                transition(to: .aiming)
                publish(.ballStopped)
            }
        } else {
            slowTime = 0
        }
    }

    // MARK: - Ablauf

    private func startExperiment() {
        guard let setupRoot else { return }
        transition(to: .activating)
        attempt += 1
        strokes = 0
        lastRestPosition = CourseBuilder.ballStartPosition

        let newCourse = CourseBuilder.makeCourse()
        setupRoot.addChild(newCourse.root)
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
        course?.root.removeFromParent()
        course = nil
        strokes = 0
        transition(to: .ready)
        publish(.reset)
    }

    // MARK: - Hilfen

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
