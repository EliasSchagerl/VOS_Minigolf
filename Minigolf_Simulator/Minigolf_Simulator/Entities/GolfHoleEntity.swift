//
//  GolfHoleEntity.swift
//  Minigolf_Simulator
//
//  Golfloch (Ø 108 mm) aus einer dunklen Öffnung und einem hellen Rand.
//  RealityKit bietet kein Torus-Mesh; der Rand ist daher eine etwas größere,
//  flache weiße Scheibe unter der dunklen Öffnung.
//  Ursprung: Lochmitte auf Höhe der Bahnoberfläche.
//
//  Ist der Seismische Putt verfügbar, leuchtet der Rand orange und pulsiert (`setHighlighted`).
//

import RealityKit
import UIKit

@MainActor
final class GolfHoleEntity: Entity {

    /// Lochradius in Metern.
    static let radius: Float = 0.054
    /// Breite des sichtbaren Rands in Metern.
    static let rimWidth: Float = 0.008

    /// Drehpunkt des Rands in der Lochmitte – wird für das Pulsieren skaliert.
    private let rimPivot = Entity()
    private let rim: ModelEntity
    private let normalRimMaterial = SimpleMaterial(color: UIColor(white: 0.92, alpha: 1), roughness: 0.4, isMetallic: false)
    private let highlightRimMaterial = UnlitMaterial(color: UIColor(red: 1.0, green: 0.6, blue: 0.1, alpha: 1))
    private(set) var isHighlighted = false

    required init() {
        let rimHeight: Float = 0.003
        rim = ModelEntity(
            mesh: .generateCylinder(height: rimHeight, radius: Self.radius + Self.rimWidth),
            materials: [normalRimMaterial]
        )
        super.init()
        name = "golfHole"

        rimPivot.name = "holeRimPivot"
        addChild(rimPivot)
        rim.name = "holeRim"
        rim.position = [0, rimHeight / 2, 0]
        rimPivot.addChild(rim)

        // Etwas höher als der Rand, damit sich die Flächen nicht überlagern (kein Z-Fighting).
        let openingHeight: Float = 0.004
        let opening = ModelEntity(
            mesh: .generateCylinder(height: openingHeight, radius: Self.radius),
            materials: [UnlitMaterial(color: UIColor(white: 0.03, alpha: 1))]
        )
        opening.name = "holeOpening"
        opening.position = [0, openingHeight / 2, 0]
        addChild(opening)
    }

    /// Hebt das Loch hervor (orange leuchtender, pulsierender Rand) oder setzt es zurück.
    func setHighlighted(_ highlighted: Bool) {
        guard highlighted != isHighlighted else { return }
        isHighlighted = highlighted
        rimPivot.stopAllAnimations()
        rimPivot.transform = .identity

        if highlighted {
            rim.model?.materials = [highlightRimMaterial]
            let pulse = FromToByAnimation<Transform>(
                from: .identity,
                to: Transform(scale: [1.6, 1, 1.6]),
                duration: 0.55,
                timing: .easeInOut,
                bindTarget: .transform,
                repeatMode: .autoReverse
            )
            if let animation = try? AnimationResource.generate(with: pulse) {
                rimPivot.playAnimation(animation)
            }
        } else {
            rim.model?.materials = [normalRimMaterial]
        }
    }
}
