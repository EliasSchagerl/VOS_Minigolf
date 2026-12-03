//
//  GolfHillEntity.swift
//  Minigolf_Simulator
//
//  Runder, glatter Hügel (Kuppe) in der Mitte der Bahn, statischer Physikkörper.
//  Ursprung: Mitte der Hügelbasis auf der Rasenoberfläche.
//
//  Grundfläche: Kreis mit 80 % der Bahnbreite als Durchmesser. Links und rechts bleibt je
//  10 % der Bahnbreite frei – man kann den Hügel auch umspielen.
//  Profil: Kosinus-Kuppe h(r) = H · (1 + cos(π·r/R)) / 2 – am Rand tangential flach, damit der
//  Ball ohne Kante vom Rasen auf den Hügel rollt.
//
//  Sichtbares Mesh und Kollision nutzen dasselbe Polar-Gitter. Die Kollision ist EINE
//  durchgehende Dreiecksfläche (statisches Mesh): keine inneren Kanten, an denen der Ball
//  abprallen könnte. RealityKit erzeugt sie nur asynchron – sie ist aber lange vor dem
//  Einschalten der Ballphysik (nach der Einblend-Animation) fertig.
//

import RealityKit
import UIKit

@MainActor
final class GolfHillEntity: Entity {

    /// Anteil der Bahnbreite, den der Durchmesser des Hügels abdeckt.
    static let widthFraction: Float = 0.8
    /// Radius der kreisförmigen Grundfläche.
    static var radius: Float { GolfSurfaceEntity.width * widthFraction / 2 }
    /// Gipfelhöhe über dem Rasen.
    static let height: Float = 0.06

    /// Auflösung des Polar-Gitters: Ringe nach außen und Segmente rundherum.
    private static let rings = 28
    private static let segments = 72

    required init() {
        super.init()
        name = "golfHill"

        let grid = Self.makeGrid()

        if let mesh = try? Self.makeMesh(grid) {
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: UIColor(red: 0.18, green: 0.6, blue: 0.25, alpha: 1))
            material.roughness = 0.9
            let surface = ModelEntity(mesh: mesh, materials: [material])
            surface.name = "hillSurface"
            addChild(surface)
        }

        // Durchgehende Kollisionsfläche (asynchron erzeugt).
        let positions = grid.positions
        let indices = grid.indices.map { UInt16($0) }
        Task { [weak self] in
            guard let shape = try? await ShapeResource.generateStaticMesh(positions: positions, faceIndices: indices),
                  let self else { return }
            self.components.set(CollisionComponent(shapes: [shape]))
            self.components.set(PhysicsBodyComponent(massProperties: .default,
                                                     material: BallPhysicsConfig.turfMaterial,
                                                     mode: .static))
        }
    }

    // MARK: - Höhenfunktion

    /// Höhe des Hügels über dem Rasen an der Stelle (x, z) im lokalen Raum (0 außerhalb).
    static func height(atX x: Float, z: Float) -> Float {
        height(atRadius: simd_length(SIMD2<Float>(x, z)))
    }

    private static func height(atRadius r: Float) -> Float {
        guard r < radius else { return 0 }
        return height * (1 + cos(.pi * r / radius)) / 2
    }

    /// Steigung dh/dr des Profils.
    private static func slope(atRadius r: Float) -> Float {
        guard r < radius else { return 0 }
        return -height * .pi / (2 * radius) * sin(.pi * r / radius)
    }

    // MARK: - Gitter

    private struct Grid {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
    }

    /// Polar-Gitter: Mittelpunkt + `rings` Ringe mit je `segments` Punkten.
    private static func makeGrid() -> Grid {
        var grid = Grid()

        // Mittelpunkt (Gipfel)
        grid.positions.append([0, height, 0])
        grid.normals.append([0, 1, 0])

        for ring in 1...rings {
            let r = radius * Float(ring) / Float(rings)
            let h = height(atRadius: r)
            let s = slope(atRadius: r)
            for segment in 0..<segments {
                let angle = 2 * Float.pi * Float(segment) / Float(segments)
                let direction = SIMD3<Float>(cos(angle), 0, sin(angle))
                grid.positions.append(direction * r + [0, h, 0])
                grid.normals.append(simd_normalize(SIMD3<Float>(-s * direction.x, 1, -s * direction.z)))
            }
        }

        let m = UInt32(segments)
        func vertex(ring: Int, segment: Int) -> UInt32 {
            1 + UInt32(ring - 1) * m + UInt32(segment % segments)
        }

        // Fächer um den Gipfel (Normale nach +Y)
        for segment in 0..<segments {
            grid.indices += [0, vertex(ring: 1, segment: segment + 1), vertex(ring: 1, segment: segment)]
        }
        // Viereck-Streifen zwischen den Ringen
        for ring in 1..<rings {
            for segment in 0..<segments {
                let i0 = vertex(ring: ring, segment: segment)
                let i1 = vertex(ring: ring, segment: segment + 1)
                let o0 = vertex(ring: ring + 1, segment: segment)
                let o1 = vertex(ring: ring + 1, segment: segment + 1)
                grid.indices += [i0, o1, o0, i0, i1, o1]
            }
        }
        return grid
    }

    private static func makeMesh(_ grid: Grid) throws -> MeshResource {
        // Sichtbare Fläche minimal angehoben, damit der Rand nicht mit dem Rasen flimmert.
        var descriptor = MeshDescriptor(name: "hill")
        descriptor.positions = MeshBuffers.Positions(grid.positions.map { $0 + [0, 0.001, 0] })
        descriptor.normals = MeshBuffers.Normals(grid.normals)
        descriptor.primitives = .triangles(grid.indices)
        return try MeshResource.generate(from: [descriptor])
    }
}
