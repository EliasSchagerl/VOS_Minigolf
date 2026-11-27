//
//  GlassBoxEntity.swift
//  Minigolf_Simulator
//
//  Glaskasten um die Bahn: vier Glaswände, Glasdach, Metallrahmen und Grasboden.
//  Ursprung: Mitte der Bodenfläche.
//
//  Größe: Bahn + Banden + 2 m freie Fläche auf jeder Seite. Der Rand muss größer bleiben als
//  der Abstand Spieler–Ball (0,9 m) plus Körperfreiraum, damit der Spieler beim
//  „Zum-Ball-Ziehen“ nie außerhalb landet.
//

import RealityKit
import UIKit

@MainActor
final class GlassBoxEntity: Entity {

    /// Freie Fläche zwischen Banden-Außenkante und Glas.
    static let clearance: Float = 2.0
    static let height: Float = 3.1
    static let glassThickness: Float = 0.02
    static let frameThickness: Float = 0.05

    /// Innenmaß in X (Breite) und Z (Länge).
    static var innerSize: SIMD2<Float> {
        let border = 2 * GolfBorderEntity.thickness
        return [GolfSurfaceEntity.width + border + 2 * clearance,
                GolfSurfaceEntity.length + border + 2 * clearance]
    }

    required init() {
        super.init()
        name = "glassBox"
        buildFloor()
        buildGlass()
        buildFrame()
    }

    // MARK: - Aufbau

    private func buildFloor() {
        let size = Self.innerSize
        var grass = PhysicallyBasedMaterial()
        grass.baseColor = .init(tint: UIColor(red: 0.12, green: 0.36, blue: 0.14, alpha: 1))
        grass.roughness = 1.0
        let floor = ModelEntity(mesh: .generatePlane(width: size.x, depth: size.y), materials: [grass])
        floor.name = "glassBoxGrass"
        floor.position = [0, 0.001, 0]   // knapp über dem Laborboden, unter der Bahn
        addChild(floor)
    }

    private func buildGlass() {
        var glass = PhysicallyBasedMaterial()
        glass.baseColor = .init(tint: UIColor(red: 0.75, green: 0.9, blue: 0.95, alpha: 1))
        glass.roughness = 0.05
        glass.metallic = .init(floatLiteral: 0)
        glass.specular = 0.8
        glass.blending = .transparent(opacity: 0.12)
        glass.faceCulling = .none

        let size = Self.innerSize
        let h = Self.height
        let t = Self.glassThickness

        // (Name, Größe, Mitte)
        let panes: [(String, SIMD3<Float>, SIMD3<Float>)] = [
            ("glassLeft", [t, h, size.y], [-size.x / 2, h / 2, 0]),
            ("glassRight", [t, h, size.y], [size.x / 2, h / 2, 0]),
            ("glassFar", [size.x, h, t], [0, h / 2, -size.y / 2]),
            ("glassNear", [size.x, h, t], [0, h / 2, size.y / 2]),
            ("glassRoof", [size.x, t, size.y], [0, h, 0])
        ]

        for (paneName, paneSize, center) in panes {
            let pane = ModelEntity(mesh: .generateBox(size: paneSize), materials: [glass])
            pane.name = paneName
            pane.position = center
            // Nur Absicherung: Die Banden halten den Ball normalerweise auf.
            pane.components.set(CollisionComponent(shapes: [.generateBox(size: paneSize)]))
            pane.components.set(PhysicsBodyComponent(massProperties: .default,
                                                     material: BallPhysicsConfig.borderMaterial,
                                                     mode: .static))
            addChild(pane)
        }
    }

    private func buildFrame() {
        let metal = SimpleMaterial(color: UIColor(white: 0.55, alpha: 1), roughness: 0.3, isMetallic: true)
        let size = Self.innerSize
        let h = Self.height
        let f = Self.frameThickness
        let halfX = size.x / 2
        let halfZ = size.y / 2

        var beams: [(SIMD3<Float>, SIMD3<Float>)] = []

        // Senkrechte Pfosten: Ecken plus Zwischenpfosten etwa alle 1,6 m.
        let postsX = max(1, Int((size.x / 1.6).rounded()))
        let postsZ = max(1, Int((size.y / 1.6).rounded()))
        for i in 0...postsX {
            let x = -halfX + size.x * Float(i) / Float(postsX)
            beams.append(([f, h, f], [x, h / 2, -halfZ]))
            beams.append(([f, h, f], [x, h / 2, halfZ]))
        }
        for i in 1..<postsZ {
            let z = -halfZ + size.y * Float(i) / Float(postsZ)
            beams.append(([f, h, f], [-halfX, h / 2, z]))
            beams.append(([f, h, f], [halfX, h / 2, z]))
        }

        // Waagerechte Träger oben und unten.
        for y in [f / 2, h] {
            beams.append(([size.x + f, f, f], [0, y, -halfZ]))
            beams.append(([size.x + f, f, f], [0, y, halfZ]))
            beams.append(([f, f, size.y + f], [-halfX, y, 0]))
            beams.append(([f, f, size.y + f], [halfX, y, 0]))
        }

        let frame = Entity()
        frame.name = "glassBoxFrame"
        for (beamSize, center) in beams {
            let beam = ModelEntity(mesh: .generateBox(size: beamSize), materials: [metal])
            beam.position = center
            frame.addChild(beam)
        }
        addChild(frame)
    }
}
