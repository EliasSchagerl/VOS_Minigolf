//
//  LeverInteraction.swift
//  Minigolf_Simulator
//
//  Verarbeitet den Drag am Hebelgriff (Hand-Pinch auf dem Gerät, Maus im Simulator),
//  wertet den Winkel aus und löst pro Zug genau ein Ereignis aus.
//
//  Ablauf eines Zyklus (= ein Zug):
//  1. Griff greifen → Winkel folgt der Hand/Maus (0° … 60°).
//  2. Winkel ≥ Auslösewinkel (45°) → `hasTriggered = true`, Ereignis feuern, Hebel federt zurück.
//     Weitere Bewegungen im selben Zug werden ignoriert.
//  3. Loslassen → Zyklus endet, `hasTriggered = false`, nächster Zug ist möglich.
//
//  Pro Zug wird genau einmal `onPull` aufgerufen; Start oder Reset entscheidet der `GameManager`.
//

import RealityKit
import SwiftUI

@MainActor
@Observable
final class LeverInteraction {

    /// Ab diesem Winkel löst der Hebel aus (45°). Der mechanische Bereich reicht bis `LeverEntity.maxAngle` (60°),
    /// wird aber nie erreicht, weil der Hebel beim Auslösen sofort zurückfedert.
    static let triggerAngle: Float = .pi / 4

    let lever: LeverEntity

    /// Aktueller Winkel für die Anzeige (Radiant).
    private(set) var displayAngle: Float = 0
    /// `true`, sobald in diesem Zug ausgelöst wurde.
    private(set) var hasTriggered = false

    /// Wird genau einmal pro Zug aufgerufen, sobald der Auslösewinkel erreicht ist.
    /// Ob daraus Start oder Reset wird, entscheidet der `GameManager`.
    @ObservationIgnored
    var onPull: () -> Void = {}

    @ObservationIgnored
    private var dragStart: (leverAngle: Float, pointerAngle: Float, grabRadius: Float)?

    init(lever: LeverEntity) {
        self.lever = lever
    }

    // MARK: - Geste

    /// Drag-Geste, die nur auf den Hebelgriff reagiert.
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

    private func dragChanged(_ value: EntityTargetValue<DragGesture.Value>) {
        guard lever.isHandlePart(value.entity), !hasTriggered else { return }

        let pointer = value.convert(value.location3D, from: .local, to: lever)
        let relative = pointer - lever.pivot.position

        if dragStart == nil {
            let radius = max(simd_length(SIMD2(relative.y, relative.z)), 0.05)
            dragStart = (lever.visualAngle, Self.pointerAngle(relative, grabRadius: radius), radius)
        }
        guard let start = dragStart else { return }

        let delta = Self.pointerAngle(relative, grabRadius: start.grabRadius) - start.pointerAngle
        lever.setAngle(start.leverAngle + delta)
        displayAngle = lever.angle

        if lever.angle >= Self.triggerAngle {
            trigger()
        }
    }

    private func dragEnded(_ value: EntityTargetValue<DragGesture.Value>) {
        guard lever.isHandlePart(value.entity) else { return }
        // Zyklus beenden: Hebel zurück, Flag frei für den nächsten Zug.
        dragStart = nil
        hasTriggered = false
        lever.returnToRest()
        displayAngle = 0
    }

    // MARK: - Auslösung

    private func trigger() {
        hasTriggered = true
        lever.returnToRest(duration: 0.35)
        displayAngle = 0
        onPull()
    }

    // MARK: - Winkelberechnung

    /// Winkel des Zeigers um die X-Achse des Drehpunkts.
    /// Kombiniert die echte Kreisbewegung (Gerät) mit der Höhenabnahme (Maus im Simulator).
    private static func pointerAngle(_ relative: SIMD3<Float>, grabRadius: Float) -> Float {
        let circular = atan2(max(relative.z, 0), relative.y)
        let fromHeight = acos(min(max(relative.y / grabRadius, -1), 1))
        return max(circular, fromHeight)
    }
}
