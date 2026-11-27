//
//  CourseBuilder.swift
//  Minigolf_Simulator
//
//  Baut das Minigolf-Setup (Spielfläche, Banden, Ball, Loch, Putter) in einer festen Anordnung.
//  Alle Teile hängen unter einer gemeinsamen Gruppe, die als Ganzes hinzugefügt
//  und beim Reset wieder entfernt wird.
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
    /// damit der Putter nicht durch die Banden fährt.
    static var clubBounds: (min: SIMD2<Float>, max: SIMD2<Float>) {
        let halfW = GolfSurfaceEntity.width / 2 - GolfClubEntity.headSize.x / 2
        let halfL = GolfSurfaceEntity.length / 2 - GolfClubEntity.headSize.z / 2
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
    static func makeCourse() -> Course {
        let root = Entity()
        root.name = groupName

        let surface = GolfSurfaceEntity()
        surface.position = surfaceCenter
        root.addChild(surface)

        let borders = GolfBorderEntity()
        borders.position = surfaceCenter
        root.addChild(borders)

        let hole = GolfHoleEntity()
        hole.position = [holeXZ.x, turfTopY, holeXZ.y]
        root.addChild(hole)

        let ball = GolfBallEntity()
        ball.position = ballStartPosition
        root.addChild(ball)

        // Putter steht hinter dem Ball (zum Spieler hin), Schlagfläche Richtung Loch.
        let club = GolfClubEntity()
        let clubZ = ballXZ.y + GolfBallEntity.radius + clubGap + GolfClubEntity.headSize.z / 2
        club.position = [ballXZ.x, turfTopY, clubZ]
        root.addChild(club)

        return Course(root: root, surface: surface, borders: borders, hole: hole, ball: ball, club: club)
    }
}

/// Eine erzeugte Bahn mit direkten Verweisen auf ihre Teile.
@MainActor
final class Course {
    /// Gruppe, die als Ganzes hinzugefügt und entfernt wird. Bezugsraum für alle Positionen.
    let root: Entity
    let surface: GolfSurfaceEntity
    let borders: GolfBorderEntity
    let hole: GolfHoleEntity
    let ball: GolfBallEntity
    let club: GolfClubEntity

    init(root: Entity, surface: GolfSurfaceEntity, borders: GolfBorderEntity,
         hole: GolfHoleEntity, ball: GolfBallEntity, club: GolfClubEntity) {
        self.root = root
        self.surface = surface
        self.borders = borders
        self.hole = hole
        self.ball = ball
        self.club = club
    }
}
