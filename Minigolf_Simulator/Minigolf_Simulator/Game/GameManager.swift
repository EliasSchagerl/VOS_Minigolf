//
//  GameManager.swift
//  Minigolf_Simulator
//
//  Steuert den Spielablauf: Zustandswechsel, Erzeugen und Entfernen der Bahn, Reset
//  und Versuchszählung. Veröffentlicht `GameEvent`s an alle Abonnenten.
//
//  Der GameManager kennt den Hebel nicht. Er bekommt nur das Signal „Hebel gezogen“
//  (`leverPulled()`) und entscheidet anhand des Zustands, ob gestartet oder zurückgesetzt wird.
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

    /// Root, unter der die Bahn erzeugt wird (gleiche Basis wie der Hebel).
    @ObservationIgnored private weak var setupRoot: Entity?
    /// Aktuell erzeugte Bahn, `nil` im Zustand `ready`.
    @ObservationIgnored private var course: Entity?
    @ObservationIgnored private var subscribers: [(GameEvent) -> Void] = []
    @ObservationIgnored private var activationTask: Task<Void, Never>?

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

    // MARK: - Ablauf

    private func startExperiment() {
        guard let setupRoot else { return }
        transition(to: .activating)
        attempt += 1

        let newCourse = CourseBuilder.makeCourse()
        setupRoot.addChild(newCourse)
        course = newCourse
        playAppearAnimation(for: newCourse)
        publish(.experimentStarted(attempt: attempt))

        activationTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.activationDuration))
            guard let self, !Task.isCancelled, self.state == .activating else { return }
            self.transition(to: .aiming)
        }
    }

    /// Entfernt die Bahn als Gruppe und setzt den Zustand auf `ready`.
    /// Der Hebel setzt sich selbst zurück (Rückfederung, Winkel 0°, `hasTriggered` beim Loslassen).
    func reset() {
        activationTask?.cancel()
        activationTask = nil
        course?.removeFromParent()
        course = nil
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
