//
//  SawDroneEntity.swift
//  Minigolf_Simulator
//
//  Fräsdrohne: eigenes Labor-Gerät, das außer Kontrolle geraten ist und auf den Spieler zufliegt.
//  Kugelförmiger dunkler Metallkörper mit rot glühendem Auge, oben ein Wartungsring mit
//  Antenne, rundherum ein schnell rotierender Ring aus drei Fräsklingen, unten zwei Düsen.
//  Ursprung: Mitte des Körpers. Blickrichtung: lokale −Z-Achse.
//
//  Drehung der Klingen und Schweben übernimmt der `CreatureManager`.
//

import RealityKit
import UIKit

@MainActor
final class SawDroneEntity: Entity {

    /// Trefferradius inkl. Klingen.
    static let radius: Float = 0.14
    static let bodyRadius: Float = 0.075

    /// Klingenring – rotiert um die Y-Achse.
    let blades = Entity()

    required init() {
        super.init()
        name = "sawDrone"

        let hull = SimpleMaterial(color: UIColor(red: 0.2, green: 0.22, blue: 0.25, alpha: 1), roughness: 0.35, isMetallic: true)
        let trim = SimpleMaterial(color: UIColor(red: 0.95, green: 0.75, blue: 0.1, alpha: 1), roughness: 0.4, isMetallic: false)
        let steel = SimpleMaterial(color: UIColor(white: 0.85, alpha: 1), roughness: 0.15, isMetallic: true)

        // Körper
        let body = ModelEntity(mesh: .generateSphere(radius: Self.bodyRadius), materials: [hull])
        addChild(body)

        // Gelber Warnring um den „Äquator“
        let band = ModelEntity(mesh: .generateCylinder(height: 0.018, radius: Self.bodyRadius + 0.004), materials: [trim])
        addChild(band)

        // Rot glühendes Auge vorn
        let eyeHousing = ModelEntity(mesh: .generateCylinder(height: 0.02, radius: 0.03), materials: [hull])
        eyeHousing.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        eyeHousing.position = [0, 0.02, -Self.bodyRadius + 0.005]
        addChild(eyeHousing)
        let eye = ModelEntity(mesh: .generateSphere(radius: 0.02), materials: [UnlitMaterial(color: UIColor(red: 1, green: 0.1, blue: 0.05, alpha: 1))])
        eye.position = [0, 0.02, -Self.bodyRadius - 0.004]
        addChild(eye)

        // Antenne oben
        let antenna = ModelEntity(mesh: .generateCylinder(height: 0.06, radius: 0.003), materials: [steel])
        antenna.position = [0.02, Self.bodyRadius + 0.025, 0.01]
        addChild(antenna)
        let tip = ModelEntity(mesh: .generateSphere(radius: 0.007), materials: [UnlitMaterial(color: .red)])
        tip.position = [0.02, Self.bodyRadius + 0.057, 0.01]
        addChild(tip)

        // Zwei Düsen unten
        for x in [-0.035, 0.035] as [Float] {
            let nozzle = ModelEntity(mesh: .generateCone(height: 0.035, radius: 0.018), materials: [hull])
            nozzle.orientation = simd_quatf(angle: .pi, axis: [1, 0, 0])
            nozzle.position = [x, -Self.bodyRadius + 0.005, 0]
            addChild(nozzle)
            let glow = ModelEntity(mesh: .generateSphere(radius: 0.009), materials: [UnlitMaterial(color: UIColor(red: 0.4, green: 0.8, blue: 1, alpha: 1))])
            glow.position = [x, -Self.bodyRadius - 0.018, 0]
            addChild(glow)
        }

        // Klingenring: Nabe + drei sichelförmig versetzte Klingen
        blades.name = "droneBlades"
        addChild(blades)
        for index in 0..<3 {
            let angle = Float(index) * 2 * .pi / 3
            let arm = Entity()
            arm.orientation = simd_quatf(angle: angle, axis: [0, 1, 0])
            let blade = ModelEntity(mesh: .generateBox(width: 0.07, height: 0.004, depth: 0.022, cornerRadius: 0.002),
                                    materials: [steel])
            blade.position = [Self.bodyRadius + 0.03, 0, 0]
            blade.orientation = simd_quatf(angle: 0.35, axis: [0, 1, 0])
            arm.addChild(blade)
            blades.addChild(arm)
        }

        components.set(GroundingShadowComponent(castsShadow: true))
    }
}
