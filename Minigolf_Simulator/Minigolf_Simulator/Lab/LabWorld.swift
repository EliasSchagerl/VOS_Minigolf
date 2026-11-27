//
//  LabWorld.swift
//  Minigolf_Simulator
//
//  Die Labor-Welt: Laborraum, Glaskasten, 30 Überwachungskameras und 15 Forscher unter einer
//  gemeinsamen Gruppe (`root`). Die Bahn wird vom GameManager ebenfalls in diese Gruppe gesetzt.
//
//  Beim „Zum-Ball-Ziehen“ bewegt sich die ganze Welt (nicht nur die Bahn), damit der Spieler
//  immer im Glaskasten bleibt. Hebel und Labor-Monitor hängen dagegen am Spieler (`setupRoot`).
//
//  Die Welt trägt die Physiksimulation (`PhysicsSimulationComponent`): Bahn, Banden und Glas
//  liegen in derselben Simulation, und beim Verschieben wandert die Physik starr mit.
//  Geschwindigkeiten sind deshalb im Raum der Welt angegeben (= Raum der Bahn, da die Bahn
//  ungedreht in der Welt liegt).
//
//  Koordinaten: identisch mit der Bahn zu Beginn (Ursprung = Spielerposition beim Start).
//

import RealityKit
import UIKit

@MainActor
final class LabWorld {

    let root: Entity
    let room: LabRoomEntity
    let glassBox: GlassBoxEntity
    let cameras: [ObserverCameraEntity]
    let researchers: [ResearcherEntity]

    /// Mitte des Glaskastens und des Raums (= Mitte der Bahn).
    static var center: SIMD3<Float> { CourseBuilder.surfaceCenter }

    init() {
        root = Entity()
        root.name = "labWorld"
        var simulation = PhysicsSimulationComponent()
        simulation.gravity = [0, -9.81, 0]
        root.components.set(simulation)

        room = LabRoomEntity()
        room.position = Self.center
        root.addChild(room)

        glassBox = GlassBoxEntity()
        glassBox.position = Self.center
        root.addChild(glassBox)

        let cameras = Self.makeCameras()
        let researchers = Self.makeResearchers()
        for entity in cameras as [Entity] + researchers as [Entity] {
            root.addChild(entity)
        }
        self.cameras = cameras
        self.researchers = researchers
    }

    /// Verbindet Kameras und Forscher mit ihren Blickzielen (Weltkoordinaten).
    func configureTargets(camera: @escaping @MainActor () -> SIMD3<Float>?,
                          researcher: @escaping @MainActor () -> SIMD3<Float>?) {
        for (index, entity) in cameras.enumerated() {
            entity.components.set(ObserverCameraComponent(target: camera, followRate: 2.2 + Float(index % 3) * 0.6))
        }
        for (index, entity) in researchers.enumerated() {
            guard var state = entity.components[ResearcherComponent.self] else { continue }
            state.target = researcher
            state.phase = Float(index) * 1.3
            entity.components.set(state)
        }
    }

    // MARK: - Aufbau

    /// Anzahl der Überwachungskameras: innerer Ring direkt über dem Glas, äußerer Ring im Raum.
    static let innerCameraCount = 18
    static let outerCameraCount = 12
    /// Anzahl der Forscher rund um den Glaskasten.
    static let researcherCount = 15

    /// 30 Kameras hängen von der Decke in zwei Ringen um den Glaskasten:
    /// 18 knapp außerhalb des Glases (ca. alle 1,4 m), 12 weiter außen im Raum (ca. alle 3,3 m).
    private static func makeCameras() -> [ObserverCameraEntity] {
        let half = GlassBoxEntity.innerSize / 2
        let y = LabRoomEntity.height - 0.05
        let rings: [(SIMD2<Float>, Int, Float)] = [
            (half + 0.3, innerCameraCount, 0.5),
            (half + 2.0, outerCameraCount, 0.0)
        ]
        var cameras: [ObserverCameraEntity] = []
        for (ringHalf, count, startOffset) in rings {
            for (point, _) in perimeterPoints(half: ringHalf, count: count, startOffset: startOffset) {
                let camera = ObserverCameraEntity(hanging: true)
                camera.position = [center.x + point.x, y, center.z + point.y]
                cameras.append(camera)
            }
        }
        return cameras
    }

    /// 15 Forscher stehen gleichmäßig rund um den Glaskasten, 1,1 m vor dem Glas;
    /// beim Herantreten gehen sie 0,6 m aufs Glas zu.
    private static func makeResearchers() -> [ResearcherEntity] {
        let half = GlassBoxEntity.innerSize / 2
        let gap: Float = 1.1      // Abstand zum Glas im Ruhezustand
        let approach: Float = 0.6 // so weit treten sie heran

        let hairColors: [UIColor] = [.brown, .darkGray, UIColor(white: 0.85, alpha: 1), .orange, .black,
                                     UIColor(red: 0.85, green: 0.7, blue: 0.35, alpha: 1), UIColor(red: 0.45, green: 0.2, blue: 0.1, alpha: 1)]
        let skinColors: [UIColor] = [
            UIColor(red: 0.93, green: 0.78, blue: 0.66, alpha: 1),
            UIColor(red: 0.55, green: 0.38, blue: 0.26, alpha: 1),
            UIColor(red: 0.96, green: 0.84, blue: 0.74, alpha: 1),
            UIColor(red: 0.85, green: 0.66, blue: 0.5, alpha: 1),
            UIColor(red: 0.72, green: 0.53, blue: 0.4, alpha: 1)
        ]

        let points = perimeterPoints(half: half + gap, count: researcherCount, startOffset: 0.35)
        return points.enumerated().map { index, entry in
            let (point, outward) = entry
            let researcher = ResearcherEntity(hairColor: hairColors[index % hairColors.count],
                                              skinColor: skinColors[(index * 2) % skinColors.count])
            let base = SIMD3<Float>(center.x + point.x, 0, center.z + point.y)
            researcher.position = base
            researcher.components.set(ResearcherComponent(
                basePosition: base,
                approachOffset: SIMD3<Float>(-outward.x, 0, -outward.y) * approach,
                target: { nil },
                phase: 0
            ))
            return researcher
        }
    }

    /// Verteilt `count` Punkte gleichmäßig auf dem Umfang eines Rechtecks (Halbmaße `half`,
    /// Mitte im Ursprung) und liefert je Punkt die nach außen zeigende Normale der Seite.
    /// `startOffset` (0…1) verschiebt die Punkte um einen Bruchteil des Abstands, z. B. weg von den Ecken.
    private static func perimeterPoints(half: SIMD2<Float>, count: Int,
                                        startOffset: Float) -> [(SIMD2<Float>, SIMD2<Float>)] {
        let width = 2 * half.x
        let length = 2 * half.y
        let perimeter = 2 * (width + length)
        let spacing = perimeter / Float(count)

        return (0..<count).map { index in
            var distance = (Float(index) + startOffset) * spacing
            // Seiten im Uhrzeigersinn: vorne (−Z), rechts (+X), hinten (+Z), links (−X).
            if distance < width {
                return ([-half.x + distance, -half.y], [0, -1])
            }
            distance -= width
            if distance < length {
                return ([half.x, -half.y + distance], [1, 0])
            }
            distance -= length
            if distance < width {
                return ([half.x - distance, half.y], [0, 1])
            }
            distance -= width
            return ([-half.x, half.y - distance], [-1, 0])
        }
    }
}
