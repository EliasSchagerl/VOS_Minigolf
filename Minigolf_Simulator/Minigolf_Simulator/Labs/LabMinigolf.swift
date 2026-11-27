//  Minigolf_Simulator - Labs
//
//  Title: Minigolf
//
//  Subtitle: Mixed-Reality Minigolf
//
//  Description: Start-Hebel („Experiment starten“) seitlich vor dem Spieler. Ein Zug bis 60° startet
//  das Experiment (Bahn mit Banden, Ball, Loch und Putter erscheint), der nächste Zug setzt zurück.
//  Der Putter wird per Drag bewegt und schlägt den Ball.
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
    /// Konfetti-Startpunkt: über der Bahn, etwas über Augenhöhe.
    static let confettiPosition: SIMD3<Float> = [0, 1.4, -1.5]

    @State private var game = GameManager()
    @State private var leverInteraction = LeverInteraction(lever: LeverEntity())
    @State private var putterInteraction = PutterInteraction()
    @State private var confetti = ConfettiEntity()
    @State private var updateSubscription: EventSubscription?

    var body: some View {
        RealityView { content in
            // Gemeinsame Root für Hebel und Bahn.
            let setupRoot = Entity()
            setupRoot.name = "minigolfSetupRoot"

            let lever = leverInteraction.lever
            lever.position = Self.leverPosition
            // Konsole so drehen, dass ihre Vorderseite (+Z) zum Spieler am Ursprung zeigt.
            let toPlayer = -Self.leverPosition
            lever.orientation = simd_quatf(angle: atan2(toPlayer.x, toPlayer.z), axis: [0, 1, 0])

            confetti.position = Self.confettiPosition

            setupRoot.addChild(lever)
            setupRoot.addChild(confetti)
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
                case .reset:
                    putterInteraction.attach(nil)
                default:
                    break
                }
            }

            // Ruhe- und Absturz-Erkennung des Balls pro Frame.
            updateSubscription = content.subscribe(to: SceneEvents.Update.self) { [game] event in
                game.update(deltaTime: event.deltaTime)
            }
        }
        .gesture(leverInteraction.gesture)
        .simultaneousGesture(putterInteraction.gesture)
        .ornament(attachmentAnchor: .scene(.bottomFront)) {
            VStack {
                Text(game.attempt > 0 ? "Minigolf – Versuch #\(game.attempt)" : "Minigolf")
                    .font(.title3)
                Text(game.state.statusText)
                    .font(.caption)
                if game.state.hasCourse {
                    Text("Schläge: \(game.strokes)  ·  Schlägerkopf: \(String(format: "%.2f", putterInteraction.headSpeed)) m/s")
                        .font(.caption)
                        .monospacedDigit()
                } else {
                    Text("Winkel: \(Int((leverInteraction.displayAngle * 180 / .pi).rounded()))° / 60°")
                        .font(.caption)
                        .monospacedDigit()
                }
            }
            .padding()
            .glassBackgroundEffect()
        }
    }
}

#Preview(windowStyle: .volumetric) {
    LabMinigolf()
}
