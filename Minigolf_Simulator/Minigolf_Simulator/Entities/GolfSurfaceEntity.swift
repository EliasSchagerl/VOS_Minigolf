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

    /// Standard-Bahnbreite (X) in Metern (Bahnen 1 und 2; bestimmt auch die Größe des Glaskastens).
    static let width: Float = 0.8
    /// Standard-Bahnlänge (Z) in Metern.
    static let length: Float = 2.5
    /// Dicke der Fläche in Metern.
    static let thickness: Float = 0.02

    /// Höhe der Oberseite relativ zum eigenen Ursprung.
    static var topY: Float { thickness }

    /// Tatsächliche Größe dieser Fläche (Breite X, Länge Z).
    let size: SIMD2<Float>

    required convenience init() {
        self.init(size: [Self.width, Self.length])
    }

    init(size: SIMD2<Float>) {
        self.size = size
        super.init()
        name = "golfSurface"

        let turf = ModelEntity(
            mesh: .generateBox(width: size.x, height: Self.thickness, depth: size.y, cornerRadius: 0.005),
            materials: [SimpleMaterial(color: UIColor(red: 0.16, green: 0.55, blue: 0.22, alpha: 1),
                                       roughness: 0.9, isMetallic: false)]
        )
        turf.name = "turf"
        turf.position = [0, Self.thickness / 2, 0]
        turf.components.set(CollisionComponent(shapes: [.generateBox(width: size.x, height: Self.thickness, depth: size.y)]))
        turf.components.set(PhysicsBodyComponent(massProperties: .default, material: BallPhysicsConfig.turfMaterial, mode: .static))
        addChild(turf)
    }
}
