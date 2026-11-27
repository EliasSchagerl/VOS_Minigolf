//
//  ObserverCameraSystem.swift
//  Minigolf_Simulator
//
//  Richtet alle Überwachungskameras gedämpft auf ihr Ziel aus (Ball, sonst Spieler)
//  und blendet den Kamerablitz nach einem Auslöser wieder aus.
//

import RealityKit

/// Hängt an jeder `ObserverCameraEntity`.
struct ObserverCameraComponent: Component {
    /// Liefert das aktuelle Ziel in Weltkoordinaten (`nil` = Ausrichtung beibehalten).
    var target: @MainActor () -> SIMD3<Float>?
    /// Wie schnell die Kamera nachführt (1/s). Leicht unterschiedlich pro Kamera wirkt lebendiger.
    var followRate: Float = 3
    /// Restdauer des Blitzes in Sekunden.
    var flashRemaining: Double = 0

    static let flashDuration: Double = 0.25
}

struct ObserverCameraSystem: System {

    private static let query = EntityQuery(where: .has(ObserverCameraComponent.self))

    init(scene: Scene) {}

    func update(context: SceneUpdateContext) {
        let dt = Float(context.deltaTime)
        for entity in context.entities(matching: Self.query, updatingSystemWhen: .rendering) {
            guard let camera = entity as? ObserverCameraEntity,
                  var component = camera.components[ObserverCameraComponent.self] else { continue }

            if let target = component.target() {
                aim(camera.head, at: target, rate: component.followRate, deltaTime: dt)
            }

            if component.flashRemaining > 0 {
                component.flashRemaining = max(0, component.flashRemaining - context.deltaTime)
                let opacity = Float(component.flashRemaining / ObserverCameraComponent.flashDuration)
                camera.flash.components.set(OpacityComponent(opacity: opacity))
                camera.components.set(component)
            }
        }
    }

    /// Dreht den Kopf (−Z = Blickrichtung) gedämpft zum Ziel: erst schwenken (Y), dann neigen (X).
    private func aim(_ head: Entity, at worldTarget: SIMD3<Float>, rate: Float, deltaTime: Float) {
        guard let parent = head.parent else { return }
        let local = parent.convert(position: worldTarget, from: nil) - head.position
        let horizontal = simd_length(SIMD2<Float>(local.x, local.z))
        guard horizontal > 0.001 || abs(local.y) > 0.001 else { return }

        let yaw = atan2(-local.x, -local.z)
        let pitch = atan2(local.y, horizontal)
        let desired = simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: pitch, axis: [1, 0, 0])

        let t = 1 - exp(-rate * deltaTime)
        head.orientation = simd_slerp(head.orientation, desired, t)
    }
}

extension ObserverCameraEntity {
    /// Löst einen kurzen Kamerablitz aus.
    func triggerFlash() {
        guard var component = components[ObserverCameraComponent.self] else { return }
        component.flashRemaining = ObserverCameraComponent.flashDuration
        components.set(component)
    }
}
