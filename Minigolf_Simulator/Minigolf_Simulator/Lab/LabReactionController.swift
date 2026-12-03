//
//  LabReactionController.swift
//  Minigolf_Simulator
//
//  Übersetzt Spielereignisse in Reaktionen von Forschern und Kameras.
//  Greift nie in die Spiellogik ein – abonniert nur `GameEvent`s.
//

import RealityKit

@MainActor
final class LabReactionController {

    private let researchers: [ResearcherEntity]
    private let cameras: [ObserverCameraEntity]

    init(world: LabWorld) {
        researchers = world.researchers
        cameras = world.cameras
    }

    func handle(_ event: GameEvent) {
        switch event {
        case .experimentStarted:
            setApproaching(true)
            flashCameras(count: 6)
            reactAll(.writing, spread: 0.6)

        case .strokeTaken:
            reactAll(.writing, spread: 0.4)

        case .ballStopped:
            break

        case .borderReleaseAvailable:
            break

        case .borderRelease:
            reactAll(.writing, spread: 0.3)
            flashCameras(count: 2)

        case .trickShotAvailable:
            // Gespannte Erwartung: Wird die Versuchsperson es wagen?
            reactAll(.writing, spread: 0.5)

        case .outOfBounds:
            reactAll(.headShake, spread: 0.3)
            // Einer klopft zusätzlich ans Glas.
            if let knocker = researchers.randomElement() {
                react(knocker, .knock, delay: 0.2)
            }

        case .trickShotUsed:
            reactAll(.startled, spread: 0.15)
            flashCameras(count: cameras.count)

        case .holed(let strokes, let par):
            if strokes <= par {
                reactAll(.cheering, spread: 0.3)
                flashCameras(count: cameras.count)
            } else {
                reactAll(.nod, spread: 0.4)
            }

        case .reset:
            setApproaching(false)

        case .creatureSpawned(.slimeBlob):
            reactAll(.writing, spread: 0.6)

        case .creatureSpawned(.sawDrone):
            // Alarm: eine Fräsdrohne ist los.
            reactAll(.startled, spread: 0.2)
            flashCameras(count: 4)

        case .creatureSpawned(.thief):
            reactAll(.startled, spread: 0.3)

        case .creatureSpawned(.bossBlob):
            break

        case .bossHit:
            reactAll(.cheering, spread: 0.3)
            flashCameras(count: 6)

        case .bossDefeated:
            reactAll(.cheering, spread: 0.2)
            flashCameras(count: cameras.count)

        case .ballStolen:
            reactAll(.startled, spread: 0.2)
            flashCameras(count: 3)

        case .ballRecovered:
            reactAll(.cheering, spread: 0.3)

        case .ballEscaped:
            reactAll(.headShake, spread: 0.3)
            if let knocker = researchers.randomElement() {
                react(knocker, .knock, delay: 0.1)
            }

        case .creatureDefeated:
            reactAll(.cheering, spread: 0.3)
            flashCameras(count: 3)

        case .ballNudged:
            reactAll(.headShake, spread: 0.4)

        case .playerHit:
            reactAll(.headShake, spread: 0.2)
            if let knocker = researchers.randomElement() {
                react(knocker, .knock, delay: 0.1)
            }
        }
    }

    // MARK: - Hilfen

    private func reactAll(_ reaction: ResearcherReaction, spread: Double) {
        for researcher in researchers {
            react(researcher, reaction, delay: Double.random(in: 0...spread))
        }
    }

    private func react(_ researcher: ResearcherEntity, _ reaction: ResearcherReaction, delay: Double) {
        guard var state = researcher.components[ResearcherComponent.self] else { return }
        state.react(reaction, delay: delay)
        researcher.components.set(state)
    }

    private func setApproaching(_ approaching: Bool) {
        for researcher in researchers {
            guard var state = researcher.components[ResearcherComponent.self] else { continue }
            state.isApproaching = approaching
            researcher.components.set(state)
        }
    }

    private func flashCameras(count: Int) {
        for camera in cameras.shuffled().prefix(count) {
            camera.triggerFlash()
        }
    }
}
