//
//  CourseBuilder.swift
//  Minigolf_Simulator
//
//  Baut das Minigolf-Setup (Spielfläche, Banden, Ball, Loch, Putter) in einer festen Anordnung.
//  Alle Teile hängen unter einer gemeinsamen Gruppe, die als Ganzes hinzugefügt
//  und beim Reset wieder entfernt wird.
//
//  Zwei Bahnen (`CourseLayout`), die sich pro Versuch abwechseln:
//  - Bahn 1 „Gerade“: flache Bahn
//  - Bahn 2 „Hügel“: in der Mitte ein Hügel über 80 % der Bahnbreite (`GolfHillEntity`)
//  Ball, Loch und Putter stehen bei beiden an derselben Stelle.
//
//  Koordinaten relativ zu `setupRoot` (= Immersive-Space-Ursprung, Boden unter dem Spieler,
//  Blickrichtung −Z):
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

    var number: Int { rawValue }

    var name: String {
        switch self {
        case .straight: "Gerade"
        case .hill: "Hügel"
        }
    }

    var par: Int {
        switch self {
        case .straight: 3
        case .hill: 3
        }
    }

    /// Bahnen wechseln sich ab: Versuch 1 → Bahn 1, Versuch 2 → Bahn 2, Versuch 3 → Bahn 1 …
    static func forAttempt(_ attempt: Int) -> CourseLayout {
        let all = allCases
        return all[(max(attempt, 1) - 1) % all.count]
    }
}

@MainActor
enum CourseBuilder {

    // MARK: - Layout

    /// Mitte der Bahn (Unterseite liegt auf dem Boden).
    static let surfaceCenter: SIMD3<Float> = [0, 0, -1.85]
    /// Ballposition auf der Bahn (X/Z), Abstand zum vorderen Bahnende 30 cm.
    static let ballXZ: SIMD2<Float> = [0, -0.9]
    /// Lochposition auf der Bahn (X/Z), ca. 1,9 m vom Ball entfernt.
    static let holeXZ: SIMD2<Float> = [0, -2.8]
    /// Abstand zwischen Schlagfläche und Ball.
    static let clubGap: Float = 0.02
    /// Mitte der Hügelbasis (X/Z) auf Bahn 2: in der Mitte der Bahn, zwischen Ball und Loch.
    static var hillXZ: SIMD2<Float> { [surfaceCenter.x, surfaceCenter.z] }

    /// Name der Gruppe, um sie beim Reset wiederzufinden.
    static let groupName = "minigolfCourse"

    // MARK: - Aufbau

    /// Höhe der Rasenoberfläche relativ zur Bahn-Gruppe.
    static var turfTopY: Float { surfaceCenter.y + GolfSurfaceEntity.topY }

    /// Startposition des Balls (Mitte) relativ zur Bahn-Gruppe.
    static var ballStartPosition: SIMD3<Float> {
        [ballXZ.x, turfTopY + GolfBallEntity.radius, ballXZ.y]
    }

    /// Bereich, in dem sich der Schlägerkopf bewegen darf (X/Z, relativ zur Bahn-Gruppe),
    /// damit der Putter nicht durch die Banden fährt. Der Kopf kann gedreht sein, deshalb
    /// gilt in beiden Richtungen die halbe Kopfbreite als Abstand.
    static var clubBounds: (min: SIMD2<Float>, max: SIMD2<Float>) {
        let margin = GolfClubEntity.headSize.x / 2
        let halfW = GolfSurfaceEntity.width / 2 - margin
        let halfL = GolfSurfaceEntity.length / 2 - margin
        return ([surfaceCenter.x - halfW, surfaceCenter.z - halfL],
                [surfaceCenter.x + halfW, surfaceCenter.z + halfL])
    }

    /// Bereich, in dem sich die Ballmitte auf der Bahn befinden kann (X/Z, relativ zur Bahn-Gruppe).
    static var ballBounds: (min: SIMD2<Float>, max: SIMD2<Float>) {
        let halfW = GolfSurfaceEntity.width / 2 - GolfBallEntity.radius
        let halfL = GolfSurfaceEntity.length / 2 - GolfBallEntity.radius
        return ([surfaceCenter.x - halfW, surfaceCenter.z - halfL],
                [surfaceCenter.x + halfW, surfaceCenter.z + halfL])
    }

    /// Erzeugt die komplette Bahn als eine Gruppe.
    static func makeCourse(_ layout: CourseLayout) -> Course {
        let root = Entity()
        root.name = groupName
        // Die Physiksimulation liegt an der Labor-Welt (`LabWorld`), in die die Bahn gesetzt wird.

        let surface = GolfSurfaceEntity()
        surface.position = surfaceCenter
        root.addChild(surface)

        var hill: GolfHillEntity?
        if layout == .hill {
            let newHill = GolfHillEntity()
            newHill.position = [hillXZ.x, turfTopY, hillXZ.y]
            root.addChild(newHill)
            hill = newHill
        }

        let borders = GolfBorderEntity()
        borders.position = surfaceCenter
        root.addChild(borders)

        let hole = GolfHoleEntity()
        hole.position = [holeXZ.x, turfTopY, holeXZ.y]
        root.addChild(hole)

        let ball = GolfBallEntity()
        ball.position = ballStartPosition
        root.addChild(ball)

        let club = GolfClubEntity()
        root.addChild(club)

        let course = Course(layout: layout, root: root, surface: surface, borders: borders,
                            hill: hill, hole: hole, ball: ball, club: club)
        placeClubBehindBall(in: course)
        return course
    }

    /// Richtung vom Ball zum Loch in X/Z (Raum der Bahn), normiert.
    static func directionToHole(in course: Course) -> SIMD2<Float> {
        let ball = course.ball.position
        let hole = course.hole.position
        let delta = SIMD2<Float>(hole.x - ball.x, hole.z - ball.z)
        // Liegt der Ball (fast) auf dem Loch, gilt die Bahnrichtung (−Z).
        return simd_length(delta) > 0.01 ? simd_normalize(delta) : [0, -1]
    }

    /// Drehung um Y, bei der die lokale −Z-Achse in `direction` (X/Z) zeigt.
    static func yaw(facing direction: SIMD2<Float>) -> Float {
        atan2(-direction.x, -direction.y)
    }

    /// Stellt den Putter hinter den Ball, Schlagfläche Richtung Loch (innerhalb der Banden).
    static func placeClubBehindBall(in course: Course) {
        let ball = course.ball.position
        let direction = directionToHole(in: course)
        let distance = GolfBallEntity.radius + clubGap + GolfClubEntity.headSize.z / 2
        let bounds = clubBounds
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
