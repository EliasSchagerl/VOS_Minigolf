//
//  GolfBorderEntity.swift
//  Minigolf_Simulator
//
//  Vier niedrige Banden rund um die Spielfläche, statische Physikkörper.
//  Ursprung: wie `GolfSurfaceEntity` (Mitte der Bahn-Unterseite), damit beide
//  an derselben Position platziert werden können.
//

import RealityKit
import UIKit

@MainActor
final class GolfBorderEntity: Entity {

    /// Höhe der Bande über der Rasenoberfläche.
    static let heightAboveTurf: Float = 0.05
    /// Dicke der Bande.
    static let thickness: Float = 0.03

    required convenience init() {
        self.init(surfaceSize: [GolfSurfaceEntity.width, GolfSurfaceEntity.length])
    }

    /// - Parameter surfaceSize: Größe der Spielfläche, die umrandet wird (Breite X, Länge Z).
    init(surfaceSize: SIMD2<Float>) {
        super.init()
        name = "golfBorders"

        let width = surfaceSize.x
        let length = surfaceSize.y
        let height = GolfSurfaceEntity.thickness + Self.heightAboveTurf
        let t = Self.thickness

        let material = SimpleMaterial(color: UIColor(white: 0.93, alpha: 1), roughness: 0.5, isMetallic: false)
        let physicsMaterial = BallPhysicsConfig.borderMaterial

        // (Name, Größe, Position der Mitte)
        let parts: [(String, SIMD3<Float>, SIMD3<Float>)] = [
            ("borderLeft", [t, height, length + 2 * t], [-(width + t) / 2, height / 2, 0]),
            ("borderRight", [t, height, length + 2 * t], [(width + t) / 2, height / 2, 0]),
            ("borderFar", [width, height, t], [0, height / 2, -(length + t) / 2]),
            ("borderNear", [width, height, t], [0, height / 2, (length + t) / 2])
        ]

        for (partName, size, center) in parts {
            let part = ModelEntity(mesh: .generateBox(size: size, cornerRadius: 0.004), materials: [material])
            part.name = partName
            part.position = center
            part.components.set(CollisionComponent(shapes: [.generateBox(size: size)]))
            part.components.set(PhysicsBodyComponent(massProperties: .default, material: physicsMaterial, mode: .static))
            addChild(part)
        }
    }
}
