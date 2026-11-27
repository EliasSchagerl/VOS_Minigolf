//
//  GolfHoleEntity.swift
//  Minigolf_Simulator
//
//  Golfloch (Ø 108 mm) aus einer dunklen Öffnung und einem hellen Rand.
//  RealityKit bietet kein Torus-Mesh; der Rand ist daher eine etwas größere,
//  flache weiße Scheibe unter der dunklen Öffnung.
//  Ursprung: Lochmitte auf Höhe der Bahnoberfläche.
//

import RealityKit
import UIKit

@MainActor
final class GolfHoleEntity: Entity {

    /// Lochradius in Metern.
    static let radius: Float = 0.054
    /// Breite des sichtbaren Rands in Metern.
    static let rimWidth: Float = 0.008

    required init() {
        super.init()
        name = "golfHole"

        let rimHeight: Float = 0.003
        let rim = ModelEntity(
            mesh: .generateCylinder(height: rimHeight, radius: Self.radius + Self.rimWidth),
            materials: [SimpleMaterial(color: UIColor(white: 0.92, alpha: 1), roughness: 0.4, isMetallic: false)]
        )
        rim.name = "holeRim"
        rim.position = [0, rimHeight / 2, 0]

        // Etwas höher als der Rand, damit sich die Flächen nicht überlagern (kein Z-Fighting).
        let openingHeight: Float = 0.004
        let opening = ModelEntity(
            mesh: .generateCylinder(height: openingHeight, radius: Self.radius),
            materials: [UnlitMaterial(color: UIColor(white: 0.03, alpha: 1))]
        )
        opening.name = "holeOpening"
        opening.position = [0, openingHeight / 2, 0]

        addChild(rim)
        addChild(opening)
    }
}
