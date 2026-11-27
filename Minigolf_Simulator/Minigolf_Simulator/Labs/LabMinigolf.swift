//  Minigolf_Simulator - Labs
//
//  Title: Minigolf
//
//  Subtitle: Mixed-Reality Minigolf
//
//  Description: Start-Hebel („Experiment starten“) seitlich vor dem Spieler, per Hand bzw. Maus ziehbar.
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

    @State private var lever = LeverEntity()
    @State private var leverAngle: Float = 0
    /// Hebelwinkel und Zeigerwinkel beim Greifen, damit der Griff nicht springt.
    @State private var dragStart: (leverAngle: Float, pointerAngle: Float, grabRadius: Float)?

    var body: some View {
        RealityView { content in
            // Gemeinsame Root für alle Spielelemente (später auch das Minigolf-Setup).
            let setupRoot = Entity()
            setupRoot.name = "minigolfSetupRoot"

            lever.position = Self.leverPosition
            // Konsole so drehen, dass ihre Vorderseite (+Z) zum Spieler am Ursprung zeigt.
            let toPlayer = -Self.leverPosition
            lever.orientation = simd_quatf(angle: atan2(toPlayer.x, toPlayer.z), axis: [0, 1, 0])

            setupRoot.addChild(lever)
            content.add(setupRoot)
        }
        .gesture(leverDragGesture)
        .ornament(attachmentAnchor: .scene(.bottomFront)) {
            VStack {
                Text("Minigolf – Hebel")
                    .font(.title3)
                Text("Winkel: \(Int((leverAngle * 180 / .pi).rounded()))° / 60°")
                    .font(.caption)
                    .monospacedDigit()
            }
            .padding()
            .glassBackgroundEffect()
        }
    }

    /// Handbasierter Drag auf dem Gerät, Maus-/Trackpad-Drag im Simulator.
    /// Der Winkel folgt der Zeigerposition im lokalen Raum des Hebels:
    /// - Zug zum Spieler (+Z) und nach unten → größerer Winkel,
    /// - reiner Zug nach unten (typisch für die Maus) wird über die Höhe ausgewertet.
    private var leverDragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .targetedToAnyEntity()
            .onChanged { value in
                guard lever.isHandlePart(value.entity) else { return }

                let pointer = value.convert(value.location3D, from: .local, to: lever)
                let relative = pointer - lever.pivot.position

                if dragStart == nil {
                    let radius = max(simd_length(SIMD2(relative.y, relative.z)), 0.05)
                    dragStart = (lever.visualAngle, pointerAngle(relative, grabRadius: radius), radius)
                }
                guard let start = dragStart else { return }

                let delta = pointerAngle(relative, grabRadius: start.grabRadius) - start.pointerAngle
                lever.setAngle(start.leverAngle + delta)
                leverAngle = lever.angle
            }
            .onEnded { value in
                guard lever.isHandlePart(value.entity) else { return }
                dragStart = nil
                // Phase 2: Hebel federt nach dem Loslassen immer zurück.
                // Auslösung bei 60° und Reset folgen in Phase 3.
                lever.returnToRest()
                leverAngle = 0
            }
    }

    /// Winkel des Zeigers um die X-Achse des Drehpunkts.
    /// Kombiniert die echte Kreisbewegung (Gerät) mit der Höhenabnahme (Maus im Simulator).
    private func pointerAngle(_ relative: SIMD3<Float>, grabRadius: Float) -> Float {
        let circular = atan2(max(relative.z, 0), relative.y)
        let fromHeight = acos(min(max(relative.y / grabRadius, -1), 1))
        return max(circular, fromHeight)
    }
}

#Preview(windowStyle: .volumetric) {
    LabMinigolf()
}
