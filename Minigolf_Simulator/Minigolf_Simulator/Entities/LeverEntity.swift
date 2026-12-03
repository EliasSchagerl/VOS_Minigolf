//
//  LeverEntity.swift
//  Minigolf_Simulator
//
//  Start-Hebel („Experiment starten“) aus RealityKit-Grundformen.
//
//  Aufbau:
//  LeverEntity (Ursprung = Boden unter der Konsole, lokale +Z-Achse zeigt zum Spieler)
//  ├── Konsole (Fußplatte, Säule, Kopfgehäuse, Achse, Führungsschlitz, Schild)
//  └── pivot (Drehpunkt auf `pivotHeight`, rotiert um die lokale X-Achse)
//      └── handle (Hebelarm + Knauf, greifbar)
//
//  Winkel 0° = Arm senkrecht nach oben. Positive Winkel kippen den Arm Richtung +Z,
//  also zum Spieler hin („nach unten ziehen“). Bereich 0° … `maxAngle`.
//

import RealityKit
import UIKit

@MainActor
final class LeverEntity: Entity {

    // MARK: - Konfiguration

    /// Maximaler Auslenkwinkel des Hebels (60°).
    static let maxAngle: Float = .pi / 3
    /// Höhe des Drehpunkts über dem Boden.
    static let pivotHeight: Float = 1.0
    /// Länge des Hebelarms bis zur Knaufmitte.
    static let armLength: Float = 0.40

    // MARK: - Teile

    /// Drehpunkt des Griffs. Nur dieser Teil wird rotiert.
    let pivot = Entity()
    /// Greifbarer Teil (Arm + Knauf); trägt Kollision und Input-Target.
    let handle = Entity()

    /// Logischer Zielwinkel in Radiant (0 … maxAngle).
    private(set) var angle: Float = 0

    /// Tatsächlich sichtbarer Winkel – auch während der Rückfederung.
    var visualAngle: Float {
        let q = pivot.orientation
        return 2 * atan2(q.imag.x, q.real)
    }

    // MARK: - Init

    required init() {
        super.init()
        name = "lever"
        buildConsole()
        buildHandle()
    }

    // MARK: - Steuerung

    /// Setzt den Hebel sofort auf einen Winkel (wird auf 0 … maxAngle begrenzt).
    func setAngle(_ newAngle: Float) {
        angle = min(max(newAngle, 0), Self.maxAngle)
        pivot.stopAllAnimations()
        pivot.orientation = simd_quatf(angle: angle, axis: [1, 0, 0])
    }

    /// Lässt den Hebel animiert in die Ausgangsposition (0°) zurückfedern.
    func returnToRest(duration: TimeInterval = 0.45) {
        angle = 0
        var rest = pivot.transform
        rest.rotation = simd_quatf(angle: 0, axis: [1, 0, 0])
        pivot.move(to: rest, relativeTo: pivot.parent, duration: duration, timingFunction: .easeOut)
    }

    /// `true`, wenn `entity` der Griff oder ein Teil davon ist.
    func isHandlePart(_ entity: Entity) -> Bool {
        var current: Entity? = entity
        while let candidate = current {
            if candidate === handle { return true }
            current = candidate.parent
        }
        return false
    }

    // MARK: - Aufbau

    private func buildConsole() {
        let bodyMaterial = SimpleMaterial(color: UIColor(white: 0.22, alpha: 1), roughness: 0.4, isMetallic: true)
        let trimMaterial = SimpleMaterial(color: UIColor(white: 0.75, alpha: 1), roughness: 0.25, isMetallic: true)
        let slotMaterial = SimpleMaterial(color: .black, isMetallic: false)

        // Fußplatte
        let foot = ModelEntity(mesh: .generateBox(width: 0.36, height: 0.03, depth: 0.30, cornerRadius: 0.01),
                               materials: [trimMaterial])
        foot.position = [0, 0.015, 0]

        // Säule
        let columnHeight: Float = 0.85
        let column = ModelEntity(mesh: .generateBox(width: 0.18, height: columnHeight, depth: 0.16, cornerRadius: 0.01),
                                 materials: [bodyMaterial])
        column.position = [0, 0.03 + columnHeight / 2, 0]

        // Kopfgehäuse, in dem der Drehpunkt sitzt
        let head = ModelEntity(mesh: .generateBox(width: 0.26, height: 0.14, depth: 0.22, cornerRadius: 0.02),
                               materials: [bodyMaterial])
        head.position = [0, Self.pivotHeight - 0.05, 0]

        // Achse entlang X (Cylinder steht standardmäßig entlang Y)
        let axle = ModelEntity(mesh: .generateCylinder(height: 0.30, radius: 0.022), materials: [trimMaterial])
        axle.position = [0, Self.pivotHeight, 0]
        axle.orientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])

        // Führungsschlitz auf der Oberseite (zeigt die Zugrichtung an)
        let slot = ModelEntity(mesh: .generateBox(width: 0.04, height: 0.004, depth: 0.19), materials: [slotMaterial])
        slot.position = [0, Self.pivotHeight + 0.021, 0.0]

        addChild(foot)
        addChild(column)
        addChild(head)
        addChild(axle)
        addChild(slot)
        addChild(makeSign(onFrontOf: column, columnDepth: 0.16))
    }

    private func makeSign(onFrontOf column: Entity, columnDepth: Float) -> Entity {
        let sign = Entity()
        sign.name = "leverSign"

        let plateSize = SIMD2<Float>(0.15, 0.11)
        let plate = ModelEntity(mesh: .generateBox(width: plateSize.x, height: plateSize.y, depth: 0.006, cornerRadius: 0.004),
                                materials: [SimpleMaterial(color: .systemYellow, isMetallic: false)])

        // Ohne Textfeld erzeugt: kein automatischer Umbruch, nur der feste Zeilenwechsel.
        // Anschließend wird der Text gemessen, auf das Schild (mit Rand) skaliert und zentriert –
        // so kann „EXPERIMENT“ nie mitten im Wort umbrechen.
        let textMesh = MeshResource.generateText(
            "EXPERIMENT\nSTARTEN",
            extrusionDepth: 0.001,
            font: .systemFont(ofSize: 0.02, weight: .heavy),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byClipping
        )
        let text = ModelEntity(mesh: textMesh, materials: [SimpleMaterial(color: .black, isMetallic: false)])
        let bounds = textMesh.bounds
        let margin: Float = 0.012
        let fit = min((plateSize.x - 2 * margin) / max(bounds.extents.x, 0.001),
                      (plateSize.y - 2 * margin) / max(bounds.extents.y, 0.001))
        text.scale = [fit, fit, 1]
        text.position = [-bounds.center.x * fit, -bounds.center.y * fit, 0.0035]

        sign.addChild(plate)
        sign.addChild(text)
        sign.position = [0, 0.72, columnDepth / 2 + 0.003]
        return sign
    }

    private func buildHandle() {
        pivot.name = "leverPivot"
        pivot.position = [0, Self.pivotHeight, 0]
        addChild(pivot)

        handle.name = "leverHandle"

        let armHeight = Self.armLength - 0.02
        let arm = ModelEntity(mesh: .generateCylinder(height: armHeight, radius: 0.014),
                              materials: [SimpleMaterial(color: UIColor(white: 0.85, alpha: 1), roughness: 0.2, isMetallic: true)])
        arm.position = [0, armHeight / 2, 0]

        let knob = ModelEntity(mesh: .generateSphere(radius: 0.045),
                               materials: [SimpleMaterial(color: .systemRed, roughness: 0.3, isMetallic: false)])
        knob.position = [0, Self.armLength, 0]

        handle.addChild(arm)
        handle.addChild(knob)

        // Großzügige Kollisionsformen, damit sich der Griff leicht treffen lässt.
        handle.components.set(CollisionComponent(shapes: [
            .generateSphere(radius: 0.07).offsetBy(translation: [0, Self.armLength, 0]),
            .generateBox(size: [0.06, armHeight, 0.06]).offsetBy(translation: [0, armHeight / 2, 0])
        ]))
        handle.components.set(InputTargetComponent())
        handle.components.set(HoverEffectComponent())

        pivot.addChild(handle)
    }
}
