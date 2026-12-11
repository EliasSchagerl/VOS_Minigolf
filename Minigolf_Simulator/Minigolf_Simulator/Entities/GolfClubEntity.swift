//
//  GolfClubEntity.swift
//  Minigolf_Simulator
//
//  Putter aus Grundformen: Schlägerkopf (Box), Schaft (Cylinder), Griff (Cylinder).
//
//  Ursprung: Mitte der Unterseite des Schlägerkopfs. Die Schlagfläche zeigt nach −Z,
//  der Schaft neigt sich leicht nach +Z (zum Spieler), damit der Griff erreichbar ist.
//  Der Schläger ist per Drag greifbar; den Schlag berechnet `PutterInteraction`.
//

import RealityKit
import UIKit

@MainActor
final class GolfClubEntity: Entity {

    /// Abmessungen des Schlägerkopfs (Breite X, Höhe Y, Tiefe Z).
    static let headSize: SIMD3<Float> = [0.11, 0.028, 0.035]
    /// Schaftlänge vom Kopf bis zum Griffende.
    static let shaftLength: Float = 0.85
    /// Neigung des Schafts zum Spieler hin.
    static let shaftTilt: Float = 18 * .pi / 180

    /// Abstand vom Schaftansatz bis zum Griffpunkt der Hand (Mitte des Griffs).
    static let gripDistance: Float = shaftLength - 0.1

    /// Schlägerkopf – Bezugspunkt für Schlag und Seismischen Putt.
    let head: ModelEntity
    /// Gelenk auf der Kopfoberseite, an dem Schaft und Griff hängen (dreht den Schaft).
    private let hosel = Entity()

    required init() {
        head = ModelEntity(
            mesh: .generateBox(size: Self.headSize, cornerRadius: 0.006),
            materials: [SimpleMaterial(color: UIColor(white: 0.7, alpha: 1), roughness: 0.2, isMetallic: true)]
        )
        super.init()
        name = "golfClub"

        head.name = "clubHead"
        head.position = [0, Self.headSize.y / 2, 0]
        addChild(head)

        // Schaft und Griff hängen an einem gekippten Gelenk auf der Kopfoberseite.
        hosel.name = "clubHosel"
        hosel.position = [0, Self.headSize.y, 0]
        hosel.orientation = simd_quatf(angle: Self.shaftTilt, axis: [1, 0, 0])
        addChild(hosel)

        let shaft = ModelEntity(
            mesh: .generateCylinder(height: Self.shaftLength, radius: 0.0055),
            materials: [SimpleMaterial(color: UIColor(white: 0.85, alpha: 1), roughness: 0.15, isMetallic: true)]
        )
        shaft.name = "clubShaft"
        shaft.position = [0, Self.shaftLength / 2, 0]
        hosel.addChild(shaft)

        let gripLength: Float = 0.25
        let grip = ModelEntity(
            mesh: .generateCylinder(height: gripLength, radius: 0.012),
            materials: [SimpleMaterial(color: UIColor(white: 0.08, alpha: 1), roughness: 0.8, isMetallic: false)]
        )
        grip.name = "clubGrip"
        grip.position = [0, Self.shaftLength - gripLength / 2, 0]
        hosel.addChild(grip)

        components.set(GroundingShadowComponent(castsShadow: true))
        makeGrabbable()
    }

    /// Greifbereich: großzügige Formen um Kopf und Schaft (Standardneigung).
    /// Auch für den Greif-Stellvertreter des Hand-Modus (`HandPutterController`).
    static var grabShapes: [ShapeResource] {
        let tilt = simd_quatf(angle: shaftTilt, axis: [1, 0, 0])
        let shaftCenter = SIMD3<Float>(0, headSize.y, 0) + tilt.act([0, shaftLength / 2, 0])
        return [
            .generateBox(size: headSize + [0.03, 0.03, 0.03])
                .offsetBy(translation: [0, headSize.y / 2, 0]),
            .generateBox(size: [0.06, shaftLength, 0.06])
                .offsetBy(rotation: tilt, translation: shaftCenter)
        ]
    }

    /// Unsichtbarer Greif-Stellvertreter des Hand-Modus (nur Gerät), sonst `nil`.
    weak var grabProxy: Entity?

    /// Greifbereich für die Drag-Geste.
    /// Als `.trigger`, damit der Schläger den Ball nie physikalisch schiebt –
    /// der Schlag wird ausschließlich in `PutterInteraction` berechnet.
    private func makeGrabbable() {
        components.set(CollisionComponent(shapes: Self.grabShapes, mode: .trigger))
        components.set(InputTargetComponent())
        components.set(HoverEffectComponent())
    }

    /// Schaltet Greifen/Hover per Drag-Geste ein oder aus (auf dem Gerät aus: Dort greift
    /// der Stellvertreter mit `ManipulationComponent`).
    func setTouchInputEnabled(_ enabled: Bool) {
        components[InputTargetComponent.self]?.isEnabled = enabled
    }

    /// `true`, wenn `entity` zum Schläger gehört oder sein Greif-Stellvertreter ist.
    func isGrabTarget(_ entity: Entity) -> Bool {
        contains(entity) || (grabProxy.map { entity === $0 } ?? false)
    }

    // MARK: - Schaft

    /// Oberes Ende des Schafts (Griffende) im Raum von `reference`.
    func gripEnd(relativeTo reference: Entity?) -> SIMD3<Float> {
        hosel.convert(position: [0, Self.shaftLength, 0], to: reference)
    }

    /// Griffpunkt (`gripDistance` vom Schaftansatz) im Raum von `reference`.
    func gripPoint(relativeTo reference: Entity?) -> SIMD3<Float> {
        hosel.convert(position: [0, Self.gripDistance, 0], to: reference)
    }

    /// Drehung um die Hochachse (Richtung der Schlagfläche, wie `CourseBuilder.yaw(facing:)`).
    var yaw: Float {
        let q = orientation
        return 2 * atan2(q.imag.y, q.real)
    }

    /// Mitte des Schlägerkopfs im Raum von `reference`.
    func headCenter(relativeTo reference: Entity?) -> SIMD3<Float> {
        head.position(relativeTo: reference)
    }

    /// Setzt den Schaft auf die Standardneigung zurück (zum Spieler hin).
    func resetShaft() {
        hosel.orientation = simd_quatf(angle: Self.shaftTilt, axis: [1, 0, 0])
    }

    /// `true`, wenn `entity` dieser Schläger oder ein Teil davon ist.
    func contains(_ entity: Entity) -> Bool {
        var current: Entity? = entity
        while let candidate = current {
            if candidate === self { return true }
            current = candidate.parent
        }
        return false
    }
}
