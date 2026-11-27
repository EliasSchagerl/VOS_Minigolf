//  Minigolf_Simulator - Labs
//
//  Title: Minigolf
//
//  Subtitle: Mixed-Reality Minigolf
//
//  Description: Start-Hebel („Experiment starten“) seitlich vor dem Spieler. Ein Zug bis 60° aktiviert,
//  der nächste Zug setzt zurück. Aktuell wird als Auslöse-Test Konfetti abgefeuert.
//
//  Type: Mixed Immersive Space
//

import RealityKit
import SwiftUI

struct LabMinigolf: View {

    /// Position der Hebelkonsole relativ zum Immersive-Space-Ursprung.
    /// Der Ursprung liegt auf dem Boden unter dem Spieler, Blickrichtung −Z.
    /// Die Konsole steht rechts vorne, damit sie später nicht über der Bahn steht.
    static let leverPosition: SIMD3<Float> = [0.7, 0, -0.6]
    /// Konfetti-Startpunkt: vor dem Spieler, etwas über Augenhöhe (später Mitte der Bahn).
    static let confettiPosition: SIMD3<Float> = [0, 1.4, -1.5]

    @State private var leverInteraction = LeverInteraction(lever: LeverEntity())
    @State private var confetti = ConfettiEntity()

    var body: some View {
        RealityView { content in
            // Gemeinsame Root für alle Spielelemente (später auch das Minigolf-Setup).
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

            // Phase 3: Auslöse-Test. In Phase 4/5 erzeugt bzw. entfernt der GameManager hier das Setup.
            leverInteraction.onActivate = { [confetti] in
                confetti.burst()
            }
            leverInteraction.onReset = {
                // Noch kein Setup vorhanden – Reset ist vorerst nur in der Statusanzeige sichtbar.
            }
        }
        .gesture(leverInteraction.gesture)
        .ornament(attachmentAnchor: .scene(.bottomFront)) {
            VStack {
                Text("Minigolf – Hebel")
                    .font(.title3)
                Text(leverInteraction.isActive ? "Experiment aktiv – erneut ziehen zum Zurücksetzen"
                                               : "Bereit – Hebel bis 60° ziehen")
                    .font(.caption)
                Text("Winkel: \(Int((leverInteraction.displayAngle * 180 / .pi).rounded()))° / 60°")
                    .font(.caption)
                    .monospacedDigit()
            }
            .padding()
            .glassBackgroundEffect()
        }
    }
}

#Preview(windowStyle: .volumetric) {
    LabMinigolf()
}
