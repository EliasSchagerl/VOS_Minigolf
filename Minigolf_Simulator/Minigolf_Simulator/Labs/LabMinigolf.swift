//  Minigolf_Simulator - Labs
//
//  Title: Minigolf
//
//  Subtitle: Mixed-Reality Minigolf
//
//  Description: Start-Hebel („Experiment starten“) seitlich vor dem Spieler. Ein Zug bis 60° startet
//  das Experiment (Bahn mit Banden, Ball, Loch und Putter erscheint), der nächste Zug setzt zurück.
//  Der Putter wird per Drag bewegt und schlägt den Ball; ein Labor-Monitor zeigt den Spielstand.
//
//  Type: Mixed Immersive Space
//

import RealityKit
import SwiftUI

struct LabMinigolf: View {

    /// Position der Hebelkonsole relativ zum Immersive-Space-Ursprung.
    /// Der Ursprung liegt auf dem Boden unter dem Spieler, Blickrichtung −Z.
    /// Die Konsole steht rechts vorne, damit sie nicht über der Bahn steht.
    static let leverPosition: SIMD3<Float> = [0.7, 0, -0.6]
    /// Labor-Monitor links vorne, leicht über Augenhöhe.
    static let monitorPosition: SIMD3<Float> = [-0.85, 1.45, -1.3]
    /// Konfetti-Startpunkt: über der Bahn, etwas über Augenhöhe.
    static let confettiPosition: SIMD3<Float> = [0, 1.4, -1.5]

    @State private var game = GameManager()
    @State private var leverInteraction = LeverInteraction(lever: LeverEntity())
    @State private var putterInteraction = PutterInteraction()
    @State private var confetti = ConfettiEntity()

    init() {
        BallMonitorComponent.registerComponent()
        BallMonitorSystem.registerSystem()
    }

    var body: some View {
        RealityView { content, attachments in
            // Gemeinsame Root für Hebel, Monitor und Bahn.
            let setupRoot = Entity()
            setupRoot.name = "minigolfSetupRoot"

            let lever = leverInteraction.lever
            lever.position = Self.leverPosition
            lever.orientation = Self.facingPlayer(from: Self.leverPosition)

            confetti.position = Self.confettiPosition

            setupRoot.addChild(lever)
            setupRoot.addChild(confetti)

            if let monitor = attachments.entity(for: "labMonitor") {
                monitor.position = Self.monitorPosition
                monitor.orientation = Self.facingPlayer(from: Self.monitorPosition)
                setupRoot.addChild(monitor)
            }

            content.add(setupRoot)

            // Verdrahtung: Eingaben → GameManager → Ereignisse → Effekte/Interaktionen.
            game.attach(to: setupRoot)
            leverInteraction.onPull = { [game] in
                game.leverPulled()
            }
            putterInteraction.canStrike = { [game] in
                game.canStrike
            }
            putterInteraction.onStrike = { [game] velocity in
                game.strike(ballVelocity: velocity)
            }
            game.subscribe { [game, confetti, putterInteraction] event in
                switch event {
                case .experimentStarted:
                    confetti.burst()
                    putterInteraction.attach(game.course)
                case .holed:
                    confetti.burst()
                case .reset:
                    putterInteraction.attach(nil)
                default:
                    break
                }
            }
        } attachments: {
            Attachment(id: "labMonitor") {
                LabMonitorView(game: game)
            }
        }
        .gesture(leverInteraction.gesture)
        .simultaneousGesture(putterInteraction.gesture)
    }

    /// Drehung um Y, sodass die lokale +Z-Achse vom Punkt aus zum Spieler am Ursprung zeigt.
    private static func facingPlayer(from position: SIMD3<Float>) -> simd_quatf {
        let toPlayer = -position
        return simd_quatf(angle: atan2(toPlayer.x, toPlayer.z), axis: [0, 1, 0])
    }
}

#Preview(windowStyle: .volumetric) {
    LabMinigolf()
}
