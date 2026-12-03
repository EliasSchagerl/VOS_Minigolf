//
//  CourseBuilder.swift
//  Minigolf_Simulator
//
//  Baut das Minigolf-Setup (Spielfläche, Banden, Ball, Loch, Putter) in einer festen Anordnung.
//  Alle Teile hängen unter einer gemeinsamen Gruppe, die als Ganzes hinzugefügt
//  und beim Reset wieder entfernt wird.
//
//  Drei Bahnen (`CourseLayout`), die sich pro Versuch abwechseln:
//  - Bahn 1 „Gerade“: flache Bahn 0,8 m × 2,5 m
//  - Bahn 2 „Hügel“: wie Bahn 1, in der Mitte ein runder Hügel (`GolfHillEntity`)
//  - Bahn 3 „Boss“: Arena 2,4 m × 3 m mit Riesen-Blob und Dieb (`BossFightController`);
//    das Loch öffnet sich erst, wenn der Boss besiegt ist.
//  Alle Bahnen beginnen 0,6 m vor dem Spieler; der Ball startet 0,3 m hinter der Vorderkante.
//
//  Koordinaten relativ zur Labor-Welt (beim Start = Spielerursprung, Boden, Blick −Z).
//  Beispiel Bahn 1:
//
//      z = −0.6  ┌────────┐  vorderes Bahnende (nahe Spieler)
//      z = −0.84 │   ▬    │  Putter (Schlagfläche zeigt nach −Z)
//      z = −0.9  │   ●    │  Ball
//                │        │
//      z = −2.8  │   ◯    │  Loch
//      z = −3.1  └────────┘  hinteres Bahnende
//               x = ±0.4
//

import RealityKit

/// Die verfügbaren Bahnen.
enum CourseLayout: Int, CaseIterable, Sendable {
    case straight = 1
    case hill = 2
    case boss = 3

    // MARK: Test-Schalter
    /// Nur zum Testen: Ist hier eine Bahn gesetzt (z. B. `.boss`), kommt bei jedem Versuch diese Bahn.
    /// `nil` = normales Abwechseln (Gerade → Hügel → Boss → …).
    static let forcedLayout: CourseLayout? = nil

    var number: Int { rawValue }

    var name: String {
        switch self {
        case .straight: "Gerade"
        case .hill: "Hügel"
        case .boss: "Boss"
        }
    }

    var par: Int {
        switch self {
        case .straight: 3
        case .hill: 3
        case .boss: 7
        }
    }

    /// Größe der Spielfläche (Breite X, Länge Z).
    var surfaceSize: SIMD2<Float> {
        switch self {
        case .straight, .hill: [GolfSurfaceEntity.width, GolfSurfaceEntity.length]
        case .boss: [2.4, 3.0]
        }
    }

    /// Mitte der Spielfläche (Unterseite auf dem Boden). Vorderkante immer bei z = −0,6.
    var surfaceCenter: SIMD3<Float> {
        [0, 0, CourseBuilder.frontEdgeZ - surfaceSize.y / 2]
    }

    /// Lochposition (X/Z), 0,3 m vor dem hinteren Bahnende.
    var holeXZ: SIMD2<Float> {
        [0, CourseBuilder.frontEdgeZ - surfaceSize.y + 0.3]
    }

    /// Bahnen wechseln sich ab: Versuch 1 → Bahn 1, 2 → Bahn 2, 3 → Bahn 3, 4 → Bahn 1 …
    /// (außer `forcedLayout` ist gesetzt).
    static func forAttempt(_ attempt: Int) -> CourseLayout {
        if let forcedLayout { return forcedLayout }
        let all = allCases
        return all[(max(attempt, 1) - 1) % all.count]
    }
}

@MainActor
enum CourseBuilder {

    // MARK: - Layout

    /// Vorderkante aller Bahnen (nahe dem Spieler).
    static let frontEdgeZ: Float = -0.6
    /// Mitte der Standardbahn (Bahnen 1 und 2) – auch Mitte von Glaskasten und Laborraum.
    static let surfaceCenter: SIMD3<Float> = [0, 0, -1.85]
    /// Ballposition auf der Bahn (X/Z), Abstand zum vorderen Bahnende 30 cm.
    static let ballXZ: SIMD2<Float> = [0, -0.9]
    /// Abstand zwischen Schlagfläche und Ball.
    static let clubGap: Float = 0.02
    /// Mitte der Hügelbasis (X/Z) auf Bahn 2: in der Mitte der Bahn, zwischen Ball und Loch.
    static var hillXZ: SIMD2<Float> { [surfaceCenter.x, surfaceCenter.z] }

    /// Name der Gruppe, um sie beim Reset wiederzufinden.
    static let groupName = "minigolfCourse"

    // MARK: - Aufbau

    /// Höhe der Rasenoberfläche relativ zur Bahn-Gruppe.
    static var turfTopY: Float { GolfSurfaceEntity.topY }

    /// Startposition des Balls (Mitte) relativ zur Bahn-Gruppe.
    static var ballStartPosition: SIMD3<Float> {
        [ballXZ.x, turfTopY + GolfBallEntity.radius, ballXZ.y]
    }

    /// Bereich, in dem sich der Schlägerkopf im Drag-Modus bewegen darf (X/Z), damit der Putter
    /// nicht durch die Banden fährt. Der Kopf kann gedreht sein, deshalb gilt in beiden
    /// Richtungen die halbe Kopfbreite als Abstand.
    static func clubBounds(for layout: CourseLayout) -> (min: SIMD2<Float>, max: SIMD2<Float>) {
        bounds(for: layout, margin: GolfClubEntity.headSize.x / 2)
    }

    /// Bereich, in dem sich die Ballmitte auf der Bahn befinden kann (X/Z).
    static func ballBounds(for layout: CourseLayout) -> (min: SIMD2<Float>, max: SIMD2<Float>) {
        bounds(for: layout, margin: GolfBallEntity.radius)
    }

    private static func bounds(for layout: CourseLayout, margin: Float) -> (min: SIMD2<Float>, max: SIMD2<Float>) {
        let half = layout.surfaceSize / 2 - margin
        let center = SIMD2<Float>(layout.surfaceCenter.x, layout.surfaceCenter.z)
        return (center - half, center + half)
    }

    /// Erzeugt die komplette Bahn als eine Gruppe.
    static func makeCourse(_ layout: CourseLayout) -> Course {
        let root = Entity()
        root.name = groupName
        // Die Physiksimulation liegt an der Labor-Welt (`LabWorld`), in die die Bahn gesetzt wird.

        let surface = GolfSurfaceEntity(size: layout.surfaceSize)
        surface.position = layout.surfaceCenter
        root.addChild(surface)

        var hill: GolfHillEntity?
        if layout == .hill {
            let newHill = GolfHillEntity()
            newHill.position = [hillXZ.x, turfTopY, hillXZ.y]
            root.addChild(newHill)
            hill = newHill
        }

        let borders = GolfBorderEntity(surfaceSize: layout.surfaceSize)
        borders.position = layout.surfaceCenter
        root.addChild(borders)

        let hole = GolfHoleEntity()
        hole.position = [layout.holeXZ.x, turfTopY, layout.holeXZ.y]
        root.addChild(hole)

        let ball = GolfBallEntity()
        ball.position = ballStartPosition
        root.addChild(ball)

        let club = GolfClubEntity()
        root.addChild(club)

        let course = Course(layout: layout, root: root, surface: surface, borders: borders,
                            hill: hill, hole: hole, ball: ball, club: club)
        // Auf der Boss-Bahn ist das Loch zu, bis der Boss besiegt ist.
        course.setHoleOpen(layout != .boss, animated: false)
        placeClubBehindBall(in: course)
        return course
    }

    /// Zielrichtung vom Ball in X/Z (Raum der Bahn), normiert: zum Loch – oder, solange das
    /// Loch noch zu ist, zum Boss.
    static func directionToHole(in course: Course) -> SIMD2<Float> {
        let ball = course.ball.position
        let target = course.aimTarget
        let delta = SIMD2<Float>(target.x - ball.x, target.z - ball.z)
        // Liegt der Ball (fast) auf dem Ziel, gilt die Bahnrichtung (−Z).
        return simd_length(delta) > 0.01 ? simd_normalize(delta) : [0, -1]
    }

    /// Drehung um Y, bei der die lokale −Z-Achse in `direction` (X/Z) zeigt.
    static func yaw(facing direction: SIMD2<Float>) -> Float {
        atan2(-direction.x, -direction.y)
    }

    /// Stellt den Putter hinter den Ball, Schlagfläche Richtung Ziel (innerhalb der Banden).
    static func placeClubBehindBall(in course: Course) {
        let ball = course.ball.position
        let direction = directionToHole(in: course)
        let distance = GolfBallEntity.radius + clubGap + GolfClubEntity.headSize.z / 2
        let bounds = clubBounds(for: course.layout)
        let x = min(max(ball.x - direction.x * distance, bounds.min.x), bounds.max.x)
        let z = min(max(ball.z - direction.y * distance, bounds.min.y), bounds.max.y)
        course.club.position = [x, course.groundHeight(atX: x, z: z), z]
        course.club.orientation = simd_quatf(angle: yaw(facing: direction), axis: [0, 1, 0])
    }
}

/// Eine erzeugte Bahn mit direkten Verweisen auf ihre Teile.
@MainActor
final class Course {
    let layout: CourseLayout
    /// Gruppe, die als Ganzes hinzugefügt und entfernt wird. Bezugsraum für alle Positionen.
    let root: Entity
    let surface: GolfSurfaceEntity
    let borders: GolfBorderEntity
    /// Nur auf Bahn 2 vorhanden.
    let hill: GolfHillEntity?
    let hole: GolfHoleEntity
    let ball: GolfBallEntity
    let club: GolfClubEntity

    /// `false` auf der Boss-Bahn, bis der Boss besiegt ist.
    private(set) var isHoleOpen = true
    /// Boss-Bahn: aktuelle Position des Bosses (Zielpunkt, solange das Loch zu ist).
    var bossPosition: SIMD3<Float>?

    init(layout: CourseLayout, root: Entity, surface: GolfSurfaceEntity, borders: GolfBorderEntity,
         hill: GolfHillEntity?, hole: GolfHoleEntity, ball: GolfBallEntity, club: GolfClubEntity) {
        self.layout = layout
        self.root = root
        self.surface = surface
        self.borders = borders
        self.hill = hill
        self.hole = hole
        self.ball = ball
        self.club = club
    }

    var ballBounds: (min: SIMD2<Float>, max: SIMD2<Float>) { CourseBuilder.ballBounds(for: layout) }
    var clubBounds: (min: SIMD2<Float>, max: SIMD2<Float>) { CourseBuilder.clubBounds(for: layout) }

    /// Wohin gezielt wird: das Loch – oder der Boss, solange das Loch zu ist.
    var aimTarget: SIMD3<Float> {
        if !isHoleOpen, let bossPosition { return bossPosition }
        return hole.position
    }

    /// Öffnet bzw. verschließt das Loch (sichtbar und für die Einloch-Erkennung).
    func setHoleOpen(_ open: Bool, animated: Bool) {
        isHoleOpen = open
        if var monitor = ball.components[BallMonitorComponent.self] {
            monitor.isHoleOpen = open
            ball.components.set(monitor)
        }
        if open {
            hole.isEnabled = true
            if animated {
                hole.scale = .init(repeating: 0.01)
                var full = hole.transform
                full.scale = .one
                hole.move(to: full, relativeTo: hole.parent, duration: 0.5, timingFunction: .easeOut)
            }
        } else {
            hole.isEnabled = false
        }
    }

    /// Höhe der Spieloberfläche (Rasen inkl. Hügel) an der Stelle (x, z) im Raum der Bahn.
    /// Der Putter gleitet auf dieser Höhe, damit er nicht durch den Hügel fährt.
    func groundHeight(atX x: Float, z: Float) -> Float {
        var height = CourseBuilder.turfTopY
        if let hill {
            height += GolfHillEntity.height(atX: x - hill.position.x, z: z - hill.position.z)
        }
        return height
    }
}
