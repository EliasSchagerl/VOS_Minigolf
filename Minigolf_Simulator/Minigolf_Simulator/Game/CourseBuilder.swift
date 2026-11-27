//
//  CourseBuilder.swift
//  Minigolf_Simulator
//
//  Baut das Minigolf-Setup (Spielfläche, Ball, Loch, Putter) in einer festen Anordnung.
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

    /// Erzeugt die komplette Bahn als eine Gruppe.
    static func makeCourse() -> Entity {
        let course = Entity()
        course.name = groupName

        let surface = GolfSurfaceEntity()
        surface.position = surfaceCenter
        course.addChild(surface)

        let topY = surfaceCenter.y + GolfSurfaceEntity.topY

        let hole = GolfHoleEntity()
        hole.position = [holeXZ.x, topY, holeXZ.y]
        course.addChild(hole)

        let ball = GolfBallEntity()
        ball.position = [ballXZ.x, topY + GolfBallEntity.radius, ballXZ.y]
        course.addChild(ball)

        // Putter steht hinter dem Ball (zum Spieler hin), Schlagfläche Richtung Loch.
        let club = GolfClubEntity()
        let clubZ = ballXZ.y + GolfBallEntity.radius + clubGap + GolfClubEntity.headSize.z / 2
        club.position = [ballXZ.x, topY, clubZ]
        course.addChild(club)

        return course
    }
}
