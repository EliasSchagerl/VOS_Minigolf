//
//  GameEvent.swift
//  Minigolf_Simulator
//
//  Ereignisse, die der `GameManager` veröffentlicht. Labor-Reaktionen, Effekte und UI
//  abonnieren nur diese Ereignisse und greifen nie direkt in die Spiellogik ein.
//

import Foundation

enum GameEvent: Equatable, Sendable {
    /// Hebel gezogen, Bahn erscheint. `attempt` zählt die Versuche seit App-Start (ab 1).
    case experimentStarted(attempt: Int)
    /// Ball wurde geschlagen (ab Phase 6).
    case strokeTaken(strokes: Int)
    /// Ball liegt wieder still (ab Phase 7).
    case ballStopped
    /// Ball hat die Bahn verlassen, Strafschlag (ab Phase 7).
    case outOfBounds
    /// Ball liegt nah genug am Loch für den Seismischen Putt (ab Phase 9).
    case trickShotAvailable
    /// Seismischer Putt wurde ausgelöst (ab Phase 9).
    case trickShotUsed
    /// Ball liegt direkt an einer Bande – der Bandenstoß ist möglich.
    case borderReleaseAvailable
    /// Bandenstoß: Die Stoßwelle hat den Ball von der Bande gelöst (kein Schlag).
    case borderRelease
    /// Ball ist im Loch (ab Phase 7).
    case holed(strokes: Int, par: Int)
    /// Hebel erneut gezogen, Bahn wurde entfernt.
    case reset

    // MARK: Versuchsobjekte (Gegner)
    /// Ein Gegner ist aufgetaucht.
    case creatureSpawned(CreatureKind)
    /// Ein Gegner wurde mit dem Schläger erledigt.
    case creatureDefeated(CreatureKind)
    /// Ein Schleim-Blob hat den Ball geschubst (kein Schlag).
    case ballNudged
    /// Eine Fräsdrohne hat den Spieler getroffen (Strafschlag).
    case playerHit

    // MARK: Boss-Bahn
    /// Der Ball hat den Riesen-Blob getroffen; `remaining` = verbleibende Lebenspunkte.
    case bossHit(remaining: Int)
    /// Der Riesen-Blob ist besiegt, das Loch öffnet sich.
    case bossDefeated
    /// Der Dieb hat den Ball geschnappt.
    case ballStolen
    /// Der Dieb wurde erwischt und hat den Ball fallen gelassen.
    case ballRecovered
    /// Der Dieb ist mit dem Ball entkommen (Strafschlag, Ball zurück).
    case ballEscaped
}

/// Arten von Gegnern („ausgebrochene Versuchsobjekte“).
enum CreatureKind: Equatable, Sendable {
    /// Kriecht über die Bahn und schubst den Ball – auf allen Bahnen.
    case slimeBlob
    /// Fliegt auf den Spieler zu; Treffer = Strafschlag – nur auf Bahn 2.
    case sawDrone
    /// Stiehlt auf der Boss-Bahn den ruhenden Ball.
    case thief
    /// Riesen-Blob, Boss der Bahn 3.
    case bossBlob
}
