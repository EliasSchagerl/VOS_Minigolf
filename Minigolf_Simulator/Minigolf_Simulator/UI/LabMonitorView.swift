//
//  LabMonitorView.swift
//  Minigolf_Simulator
//
//  Labor-Monitor als SwiftUI-View; wird als RealityView-Attachment in der Szene platziert.
//  Zeigt Versuchsnummer, Schläge, Par, Bestwert und Status-Hinweise.
//

import SwiftUI

struct LabMonitorView: View {

    let game: GameManager

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            Divider()

            HStack(alignment: .firstTextBaseline, spacing: 28) {
                metric("Schläge", value: game.state.hasCourse ? "\(game.strokes)" : "–")
                metric("Par", value: "\(game.par)")
                metric("Bestwert", value: game.bestStrokes.map(String.init) ?? "–")
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                if let notice = game.notice {
                    Text(notice)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(noticeColor)
                }
                Text(game.state.statusText)
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(28)
        .frame(width: 520, alignment: .leading)
        .glassBackgroundEffect()
    }

    private var header: some View {
        HStack {
            Image(systemName: "dot.radiowaves.left.and.right")
                .foregroundStyle(.red)
            Text("VERSUCHSLABOR · MINIGOLF")
                .font(.caption.weight(.heavy))
                .tracking(2)
            Spacer()
            Text(game.attempt > 0 ? "Versuch #\(game.attempt)" : "Kein Versuch")
                .font(.headline)
                .monospacedDigit()
        }
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
    }

    private var noticeColor: Color {
        switch game.state {
        case .holed: .green
        default: .orange
        }
    }
}
