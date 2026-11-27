//
//  GolfBallEntity.swift
//  Minigolf_Simulator
//
//  Golfball als Sphere in realistischer Größe (Ø 42,7 mm).
//  Ursprung: Ballmitte. Physik folgt in Phase 6.
//

import RealityKit
import UIKit

@MainActor
final class GolfBallEntity: Entity {

    /// Ballradius in Metern.
    static let radius: Float = 0.02135

    required init() {
        super.init()
        name = "golfBall"

        let ball = ModelEntity(
            mesh: .generateSphere(radius: Self.radius),
            materials: [SimpleMaterial(color: .white, roughness: 0.35, isMetallic: false)]
        )
        ball.name = "ballModel"
        addChild(ball)
    }
}
