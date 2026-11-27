//
//  BallPhysicsConfig.swift
//  Minigolf_Simulator
//
//  Zentrale Physik-Parameter. Alle Werte sind Startwerte und werden beim Testen
//  (Phase 10) abgestimmt – deshalb an einer Stelle gesammelt.
//

import RealityKit

enum BallPhysicsConfig {

    // MARK: Ball

    /// Masse eines Golfballs in kg.
    static let ballMass: Float = 0.046
    /// Rollwiderstand: bremst die Translation (RealityKit modelliert kein echtes Rollreibungsmoment).
    static let ballLinearDamping: Float = 0.55
    /// Bremst die Drehung, damit der Ball nicht endlos weiterrollt.
    static let ballAngularDamping: Float = 0.9
    static let ballStaticFriction: Float = 0.4
    static let ballDynamicFriction: Float = 0.3
    static let ballRestitution: Float = 0.55

    // MARK: Untergründe

    /// Rasen: hohe Reibung, kaum Abprallen.
    static let turfStaticFriction: Float = 0.6
    static let turfDynamicFriction: Float = 0.5
    static let turfRestitution: Float = 0.1

    /// Banden: geringe Reibung, deutliches Abprallen.
    static let borderStaticFriction: Float = 0.2
    static let borderDynamicFriction: Float = 0.15
    static let borderRestitution: Float = 0.7

    // MARK: Schlag

    /// Ballgeschwindigkeit = Schlägerkopf-Geschwindigkeit × Faktor (schwerer Kopf, elastischer Stoß).
    static let strikeFactor: Float = 1.4
    /// Obergrenze der Ballgeschwindigkeit in m/s.
    static let maxBallSpeed: Float = 4.0
    /// Mindestgeschwindigkeit des Schlägerkopfs, damit ein Kontakt als Schlag zählt (m/s).
    static let minHeadSpeed: Float = 0.08
    /// Anteil der Schwungrichtung an der Ballrichtung (Rest: Schlagflächen-Normale).
    static let swingDirectionWeight: Float = 0.4
    /// Sperrzeit nach einem Treffer gegen Doppeltreffer (s).
    static let hitCooldown: Double = 0.3
    /// Glättung der gemessenen Kopfgeschwindigkeit (0 = keine Glättung, 1 = eingefroren).
    static let headVelocitySmoothing: Float = 0.5
    /// Kopfgeschwindigkeit gilt als veraltet, wenn das letzte Drag-Update länger her ist (s).
    static let headVelocityMaxAge: Double = 0.12

    // MARK: Ruhe und Aus (ausgewertet im BallMonitorSystem)

    /// Unterhalb dieser Geschwindigkeit gilt der Ball als ruhend (m/s).
    static let restSpeedThreshold: Float = 0.02
    /// So lange muss der Ball unter dem Schwellwert bleiben (s).
    static let restDuration: Double = 0.3
    /// Unterhalb dieser Höhe gilt der Ball als von der Bahn gefallen (m, relativ zur Bahn).
    static let fallOffHeight: Float = -0.3

    // MARK: Materialien

    @MainActor static var ballMaterial: PhysicsMaterialResource {
        .generate(staticFriction: ballStaticFriction, dynamicFriction: ballDynamicFriction, restitution: ballRestitution)
    }

    @MainActor static var turfMaterial: PhysicsMaterialResource {
        .generate(staticFriction: turfStaticFriction, dynamicFriction: turfDynamicFriction, restitution: turfRestitution)
    }

    @MainActor static var borderMaterial: PhysicsMaterialResource {
        .generate(staticFriction: borderStaticFriction, dynamicFriction: borderDynamicFriction, restitution: borderRestitution)
    }
}
