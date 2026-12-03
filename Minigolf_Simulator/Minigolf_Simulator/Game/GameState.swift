//
//  GameState.swift
//  Minigolf_Simulator
//
//  Zentrale Spielzustände. Übergänge verwaltet ausschließlich der `GameManager`.
//
//  ready ──Hebel──▶ activating ──Bahn aufgebaut──▶ aiming ◀──Ball ruht── ballRolling
//    ▲                                              │  └──Schlag──────────▶ │
//    │                                              └────Ball im Loch─────▶ holed
//    └──────────────────────── Hebel (Reset) aus aiming / ballRolling / holed
//

import Foundation

enum GameState: Equatable, Sendable {
    /// Kein Setup vorhanden; der Hebel startet das Experiment.
    case ready
    /// Bahn wird gerade aufgebaut (Einblend-Animation). Hebelzüge werden ignoriert.
    case activating
    /// Ball liegt still; der nächste Schlag ist möglich.
    case aiming
    /// Ball rollt nach einem Schlag (ab Phase 6).
    case ballRolling
    /// Ball ist eingelocht (ab Phase 7).
    case holed
    /// Boss-Bahn: Der Dieb trägt den Ball davon. Kein Schlag möglich, bis er erwischt wird.
    case ballStolen

    /// `true`, solange eine Bahn existiert.
    var hasCourse: Bool {
        switch self {
        case .ready: false
        case .activating, .aiming, .ballRolling, .holed, .ballStolen: true
        }
    }

    /// Kurzer Statustext für Anzeigen.
    var statusText: String {
        switch self {
        case .ready: "Hebel ziehen, um das Experiment zu starten"
        case .activating: "Experiment wird gestartet …"
        case .aiming: "Bereit zum Schlag"
        case .ballRolling: "Ball rollt …"
        case .holed: "Eingelocht! Hebel ziehen für einen neuen Versuch"
        case .ballStolen: "Der Dieb hat den Ball – schlag ihn mit dem Schläger!"
        }
    }
}
