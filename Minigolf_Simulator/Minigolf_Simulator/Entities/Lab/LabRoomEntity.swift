//
//  LabRoomEntity.swift
//  Minigolf_Simulator
//
//  Laborraum rund um den Glaskasten: Fliesenboden, Wände, Decke mit Leuchtpaneelen,
//  Labortische mit Kolben und Monitoren, Regale, Whiteboard, Wandbildschirm für das
//  Scoreboard und Beleuchtung.
//  Alles aus Grundformen; die Fliesen sind eine zur Laufzeit gezeichnete Textur.
//  Ursprung: Mitte der Bodenfläche (gleich wie der Glaskasten).
//

import CoreGraphics
import RealityKit
import UIKit

@MainActor
final class LabRoomEntity: Entity {

    /// Innenmaß des Raums (X, Z) und Raumhöhe.
    static let size: SIMD2<Float> = [11, 13]
    static let height: Float = 4.6
    /// Kantenlänge einer Bodenfliese.
    static let tileSize: Float = 0.5

    /// Großer Wandbildschirm für das Scoreboard an der Stirnwand (vor dem Spieler beim Start).
    /// Sichtbare Bildfläche in Metern (Breite, Höhe) und Höhe der Bildschirmmitte.
    static let scoreboardSize: SIMD2<Float> = [3.2, 1.8]
    static let scoreboardCenterY: Float = 3.2

    /// Befestigungspunkt vor der Bildfläche; hier wird das Scoreboard-Attachment eingehängt.
    /// Lokale +Z-Achse zeigt in den Raum.
    let scoreboardAnchor = Entity()

    required init() {
        super.init()
        name = "labRoom"
        buildShell()
        buildCeilingLights()
        buildFurniture()
        buildScoreboardScreen()
        buildLighting()
    }

    // MARK: - Hülle

    private func buildShell() {
        let size = Self.size
        let h = Self.height

        // Fliesenboden
        var tiles = PhysicallyBasedMaterial()
        if let texture = Self.makeTileTexture() {
            tiles.baseColor = .init(texture: .init(texture))
            tiles.textureCoordinateTransform = .init(scale: [size.x / Self.tileSize, size.y / Self.tileSize])
        } else {
            tiles.baseColor = .init(tint: UIColor(white: 0.85, alpha: 1))
        }
        tiles.roughness = 0.35
        let floor = ModelEntity(mesh: .generatePlane(width: size.x, depth: size.y), materials: [tiles])
        floor.name = "labFloor"
        addChild(floor)

        // Wände und Decke (Innenseiten sichtbar, deshalb ohne Face Culling)
        var wallMaterial = PhysicallyBasedMaterial()
        wallMaterial.baseColor = .init(tint: UIColor(red: 0.86, green: 0.9, blue: 0.92, alpha: 1))
        wallMaterial.roughness = 0.8
        wallMaterial.faceCulling = .none

        let t: Float = 0.1
        let walls: [(String, SIMD3<Float>, SIMD3<Float>)] = [
            ("wallLeft", [t, h, size.y], [-size.x / 2, h / 2, 0]),
            ("wallRight", [t, h, size.y], [size.x / 2, h / 2, 0]),
            ("wallFar", [size.x, h, t], [0, h / 2, -size.y / 2]),
            ("wallNear", [size.x, h, t], [0, h / 2, size.y / 2]),
            ("ceiling", [size.x, t, size.y], [0, h, 0])
        ]
        for (wallName, wallSize, center) in walls {
            let wall = ModelEntity(mesh: .generateBox(size: wallSize), materials: [wallMaterial])
            wall.name = wallName
            wall.position = center
            addChild(wall)
        }

        // Sockelleiste als dunkler Streifen
        let baseboard = SimpleMaterial(color: UIColor(white: 0.25, alpha: 1), isMetallic: false)
        for (center, boardSize) in [
            (SIMD3<Float>(-size.x / 2 + 0.06, 0.06, 0), SIMD3<Float>(0.02, 0.12, size.y)),
            (SIMD3<Float>(size.x / 2 - 0.06, 0.06, 0), SIMD3<Float>(0.02, 0.12, size.y)),
            (SIMD3<Float>(0, 0.06, -size.y / 2 + 0.06), SIMD3<Float>(size.x, 0.12, 0.02)),
            (SIMD3<Float>(0, 0.06, size.y / 2 - 0.06), SIMD3<Float>(size.x, 0.12, 0.02))
        ] {
            let board = ModelEntity(mesh: .generateBox(size: boardSize), materials: [baseboard])
            board.position = center
            addChild(board)
        }
    }

    // MARK: - Decke

    private func buildCeilingLights() {
        var panel = UnlitMaterial(color: UIColor(red: 0.95, green: 0.98, blue: 1.0, alpha: 1))
        panel.blending = .opaque
        for x in [-3.0, 0.0, 3.0] as [Float] {
            for z in [-4.5, -1.5, 1.5, 4.5] as [Float] {
                let light = ModelEntity(mesh: .generateBox(width: 1.2, height: 0.03, depth: 0.4), materials: [panel])
                light.position = [x, Self.height - 0.07, z]
                addChild(light)
            }
        }
    }

    // MARK: - Einrichtung

    private func buildFurniture() {
        let size = Self.size

        // Labortische an den Längswänden
        for z in [-4.5, -1.0, 2.5] as [Float] {
            addChild(makeLabBench(at: [-size.x / 2 + 0.6, 0, z], facing: .pi / 2))
            addChild(makeLabBench(at: [size.x / 2 - 0.6, 0, z], facing: -.pi / 2))
        }

        // Regale an der Stirnwand
        for x in [-3.5, -1.5, 1.5, 3.5] as [Float] {
            addChild(makeShelf(at: [x, 0, -size.y / 2 + 0.3]))
        }

        // Whiteboard an der hinteren Wand (hinter dem Startpunkt)
        let board = ModelEntity(mesh: .generateBox(width: 2.4, height: 1.2, depth: 0.03),
                                materials: [SimpleMaterial(color: .white, roughness: 0.2, isMetallic: false)])
        board.position = [0, 1.6, size.y / 2 - 0.08]
        addChild(board)
        let scribble = ModelEntity(
            mesh: .generateText("v = Δs / Δt\nPar 3 ?", extrusionDepth: 0.002,
                                font: .systemFont(ofSize: 0.14, weight: .medium),
                                containerFrame: CGRect(x: -1.0, y: -0.45, width: 2.0, height: 0.9),
                                alignment: .center, lineBreakMode: .byWordWrapping),
            materials: [SimpleMaterial(color: .systemBlue, isMetallic: false)]
        )
        scribble.position = [0, 1.6, size.y / 2 - 0.1]
        scribble.orientation = simd_quatf(angle: .pi, axis: [0, 1, 0])
        addChild(scribble)
    }

    /// Labortisch mit Kolben und einem Monitor. `facing`: Drehung um Y.
    private func makeLabBench(at position: SIMD3<Float>, facing: Float) -> Entity {
        let bench = Entity()
        bench.name = "labBench"
        bench.position = position
        bench.orientation = simd_quatf(angle: facing, axis: [0, 1, 0])

        let top = ModelEntity(mesh: .generateBox(width: 2.0, height: 0.05, depth: 0.8, cornerRadius: 0.01),
                              materials: [SimpleMaterial(color: UIColor(white: 0.15, alpha: 1), roughness: 0.3, isMetallic: false)])
        top.position = [0, 0.9, 0]
        bench.addChild(top)

        let cabinet = ModelEntity(mesh: .generateBox(width: 1.9, height: 0.85, depth: 0.7),
                                  materials: [SimpleMaterial(color: UIColor(white: 0.92, alpha: 1), roughness: 0.6, isMetallic: false)])
        cabinet.position = [0, 0.425, 0]
        bench.addChild(cabinet)

        // Erlenmeyerkolben (Kegel) und Reagenzgläser (Zylinder)
        let liquids: [UIColor] = [.systemGreen, .systemPurple, .systemOrange, .systemTeal]
        for (index, color) in liquids.enumerated() {
            var glass = PhysicallyBasedMaterial()
            glass.baseColor = .init(tint: color.withAlphaComponent(1))
            glass.blending = .transparent(opacity: 0.7)
            glass.roughness = 0.1
            let flask = ModelEntity(mesh: .generateCone(height: 0.18, radius: 0.07), materials: [glass])
            flask.position = [-0.75 + Float(index) * 0.22, 0.925 + 0.09, -0.15]
            bench.addChild(flask)
        }

        // Monitor mit leuchtendem Bildschirm
        let monitorBody = ModelEntity(mesh: .generateBox(width: 0.6, height: 0.38, depth: 0.04, cornerRadius: 0.01),
                                      materials: [SimpleMaterial(color: .black, isMetallic: false)])
        monitorBody.position = [0.5, 1.2, -0.2]
        bench.addChild(monitorBody)
        let screen = ModelEntity(mesh: .generatePlane(width: 0.54, height: 0.32),
                                 materials: [UnlitMaterial(color: UIColor(red: 0.1, green: 0.45, blue: 0.75, alpha: 1))])
        screen.position = [0.5, 1.2, -0.178]
        bench.addChild(screen)
        let stand = ModelEntity(mesh: .generateCylinder(height: 0.25, radius: 0.02),
                                materials: [SimpleMaterial(color: .darkGray, isMetallic: true)])
        stand.position = [0.5, 0.95 + 0.08, -0.2]
        bench.addChild(stand)

        return bench
    }

    /// Regal mit drei Böden und bunten Behältern.
    private func makeShelf(at position: SIMD3<Float>) -> Entity {
        let shelf = Entity()
        shelf.name = "labShelf"
        shelf.position = position

        let metal = SimpleMaterial(color: UIColor(white: 0.6, alpha: 1), roughness: 0.4, isMetallic: true)
        for x in [-0.6, 0.6] as [Float] {
            let side = ModelEntity(mesh: .generateBox(width: 0.03, height: 2.0, depth: 0.4), materials: [metal])
            side.position = [x, 1.0, 0]
            shelf.addChild(side)
        }
        let colors: [UIColor] = [.systemRed, .systemYellow, .systemBlue, .systemGreen, .brown]
        for (level, y) in ([0.4, 1.0, 1.6] as [Float]).enumerated() {
            let board = ModelEntity(mesh: .generateBox(width: 1.2, height: 0.03, depth: 0.4), materials: [metal])
            board.position = [0, y, 0]
            shelf.addChild(board)
            for slot in 0..<4 {
                let color = colors[(slot + level) % colors.count]
                let jar = ModelEntity(mesh: .generateCylinder(height: 0.22, radius: 0.06),
                                      materials: [SimpleMaterial(color: color, roughness: 0.4, isMetallic: false)])
                jar.position = [-0.42 + Float(slot) * 0.28, y + 0.125, 0]
                shelf.addChild(jar)
            }
        }
        return shelf
    }

    // MARK: - Wandbildschirm

    /// Bildschirmgehäuse an der Stirnwand (über den Regalen). Die Anzeige selbst ist ein
    /// SwiftUI-Attachment, das `LabMinigolf` an `scoreboardAnchor` hängt.
    private func buildScoreboardScreen() {
        let wallZ = -Self.size.y / 2 + 0.05          // Innenseite der Stirnwand
        let depth: Float = 0.08
        let bezel: Float = 0.08
        let screen = Self.scoreboardSize

        let housing = ModelEntity(
            mesh: .generateBox(width: screen.x + 2 * bezel, height: screen.y + 2 * bezel, depth: depth, cornerRadius: 0.02),
            materials: [SimpleMaterial(color: UIColor(white: 0.08, alpha: 1), roughness: 0.4, isMetallic: true)]
        )
        housing.name = "scoreboardHousing"
        housing.position = [0, Self.scoreboardCenterY, wallZ + depth / 2]
        addChild(housing)

        // Dunkle Bildfläche als Hintergrund, falls das Attachment kleiner ausfällt.
        let panel = ModelEntity(mesh: .generatePlane(width: screen.x, height: screen.y),
                                materials: [UnlitMaterial(color: UIColor(red: 0.02, green: 0.04, blue: 0.07, alpha: 1))])
        panel.position = [0, Self.scoreboardCenterY, wallZ + depth + 0.002]
        addChild(panel)

        // Halterungen oben zur Decke
        for x in [-screen.x / 3, screen.x / 3] {
            let rodLength = Self.height - (Self.scoreboardCenterY + screen.y / 2 + bezel)
            let rod = ModelEntity(mesh: .generateCylinder(height: rodLength, radius: 0.015),
                                  materials: [SimpleMaterial(color: .darkGray, isMetallic: true)])
            rod.position = [x, Self.height - rodLength / 2, wallZ + depth / 2]
            addChild(rod)
        }

        scoreboardAnchor.name = "scoreboardAnchor"
        scoreboardAnchor.position = [0, Self.scoreboardCenterY, wallZ + depth + 0.01]
        addChild(scoreboardAnchor)
    }

    // MARK: - Licht

    private func buildLighting() {
        // Hauptlicht von oben mit Schatten (Ball, Putter, Forscher werfen Schatten auf den Boden).
        let sun = Entity()
        sun.name = "labKeyLight"
        var light = DirectionalLightComponent()
        light.intensity = 3_800
        sun.components.set(light)
        sun.components.set(DirectionalLightComponent.Shadow(maximumDistance: 9, depthBias: 2))
        sun.orientation = simd_quatf(angle: -1.2, axis: [1, 0, 0]) * simd_quatf(angle: 0.3, axis: [0, 0, 1])
        sun.position = [0, Self.height - 0.2, 0]
        addChild(sun)

        // Weiches Fülllicht von der Decke, hellt den ganzen Raum etwas auf.
        let fill = Entity()
        fill.name = "labFillLight"
        fill.components.set(PointLightComponent(cgColor: UIColor(red: 1, green: 0.98, blue: 0.95, alpha: 1).cgColor,
                                                intensity: 40_000, attenuationRadius: 14))
        fill.position = [0, Self.height - 0.5, 0]
        addChild(fill)
    }

    // MARK: - Textur

    /// Zeichnet eine einzelne Fliese mit Fugen; die Textur wird über den Boden gekachelt.
    private static func makeTileTexture() -> TextureResource? {
        let pixels = 128
        guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.setFillColor(UIColor(white: 0.62, alpha: 1).cgColor)  // Fuge
        context.fill(CGRect(x: 0, y: 0, width: pixels, height: pixels))
        context.setFillColor(UIColor(white: 0.9, alpha: 1).cgColor)   // Fliese
        context.fill(CGRect(x: 3, y: 3, width: pixels - 6, height: pixels - 6))
        guard let image = context.makeImage() else { return nil }
        return try? TextureResource(image: image, options: .init(semantic: .color))
    }
}
