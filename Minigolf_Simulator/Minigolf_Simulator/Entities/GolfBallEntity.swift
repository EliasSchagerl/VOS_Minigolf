//
//  GolfBallEntity.swift
//  Minigolf_Simulator
//
//  Golfball als Sphere in realistischer Größe (Ø 42,7 mm).
//  Ursprung: Ballmitte.
//
//  Die Physik wird erst mit `enablePhysics()` eingeschaltet, nachdem die Bahn fertig
//  eingeblendet ist – sonst würde der Ball während der Skalier-Animation durch die
//  noch flache Bahn fallen.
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

        components.set(CollisionComponent(shapes: [.generateSphere(radius: Self.radius)]))
        components.set(GroundingShadowComponent(castsShadow: true))
    }

    // MARK: - Physik

    /// Macht den Ball zu einem dynamischen Physikkörper.
    func enablePhysics() {
        var body = PhysicsBodyComponent(
            massProperties: .init(mass: BallPhysicsConfig.ballMass),
            material: BallPhysicsConfig.ballMaterial,
            mode: .dynamic
        )
        body.linearDamping = BallPhysicsConfig.ballLinearDamping
        body.angularDamping = BallPhysicsConfig.ballAngularDamping
        // Schnelle Schläge dürfen nicht durch die Banden tunneln.
        body.isContinuousCollisionDetectionEnabled = true
        components.set(body)
        components.set(PhysicsMotionComponent())
    }

    /// Schaltet die Physik ab (z. B. für die Einloch-Animation).
    func disablePhysics() {
        components.remove(PhysicsBodyComponent.self)
        components.remove(PhysicsMotionComponent.self)
    }

    /// Aktuelle Geschwindigkeit (Raum der Physiksimulation).
    var velocity: SIMD3<Float> {
        components[PhysicsMotionComponent.self]?.linearVelocity ?? .zero
    }

    /// Setzt die Ballgeschwindigkeit direkt (Schlag).
    func launch(velocity: SIMD3<Float>) {
        var motion = components[PhysicsMotionComponent.self] ?? PhysicsMotionComponent()
        motion.linearVelocity = velocity
        components.set(motion)
    }

    /// Hält den Ball an und setzt ihn an eine Position (relativ zu `reference`).
    func stop(at position: SIMD3<Float>? = nil, relativeTo reference: Entity? = nil) {
        components.set(PhysicsMotionComponent())
        if let position {
            setPosition(position, relativeTo: reference)
        }
    }
}
