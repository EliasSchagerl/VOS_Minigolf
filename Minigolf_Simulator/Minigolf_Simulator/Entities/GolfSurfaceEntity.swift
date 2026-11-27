//
//  GolfSurfaceEntity.swift
//  Minigolf_Simulator
//
//  Grüne Spielfläche (Bahn) als flache Box.
//  Ursprung: Mitte der Unterseite, damit die Fläche direkt auf dem Boden liegt.
//

import RealityKit
import UIKit

@MainActor
final class GolfSurfaceEntity: Entity {

    /// Bahnbreite (X) in Metern.
    static let width: Float = 0.8
    /// Bahnlänge (Z) in Metern.
    static let length: Float = 2.5
    /// Dicke der Fläche in Metern.
    static let thickness: Float = 0.02

    /// Höhe der Oberseite relativ zum eigenen Ursprung.
    static var topY: Float { thickness }

    required init() {
        super.init()
        name = "golfSurface"

        let turf = ModelEntity(
            mesh: .generateBox(width: Self.width, height: Self.thickness, depth: Self.length, cornerRadius: 0.005),
            materials: [SimpleMaterial(color: UIColor(red: 0.16, green: 0.55, blue: 0.22, alpha: 1),
                                       roughness: 0.9, isMetallic: false)]
        )
        turf.name = "turf"
        turf.position = [0, Self.thickness / 2, 0]
        turf.components.set(CollisionComponent(shapes: [.generateBox(width: Self.width, height: Self.thickness, depth: Self.length)]))
        turf.components.set(PhysicsBodyComponent(massProperties: .default, material: BallPhysicsConfig.turfMaterial, mode: .static))
        addChild(turf)
    }
}
