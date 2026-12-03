//
//  LabMonitorView.swift
//  Minigolf_Simulator
//
//  Scoreboard für den großen Wandbildschirm im Labor (RealityView-Attachment).
//  Zeigt Versuchsnummer, Schläge, Par, Bestwert und Status-Hinweise.
//
//  Die View ist bewusst groß in Punkten (16:9, `designSize`), damit sie scharf bleibt;
//  `LabMinigolf` skaliert sie anschließend exakt auf die Bildfläche des Wandbildschirms.
//

import SwiftUI

struct LabMonitorView: View {

    /// Layoutgröße in Punkten (16:9 wie die Bildfläche).
    static let designSize = CGSize(width: 1600, height: 900)

    let game: GameManager

    private let screenColor = Color(red: 0.02, green: 0.04, blue: 0.07)
    private let accent = Color(red: 0.35, green: 0.85, blue: 1.0)

    var body: some View {
        VStack(alignment: .leading, spacing: 40) {
            header

            HStack(alignment: .top, spacing: 0) {
                metric("Schläge", value: game.state.hasCourse ? "\(game.strokes)" : "–")
                metric("Par", value: "\(game.par)")
                metric("Bestwert", value: game.bestStrokes.map(String.init) ?? "–")
                if let health = game.bossHealth {
                    metric("Boss", value: health > 0 ? "\(health)/\(GameManager.bossMaxHealth)" : "K.O.")
                } else {
                    metric("Neutralisiert", value: game.state.hasCourse ? "\(game.creaturesDefeated)" : "–")
                }
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 12) {
                Text(game.notice ?? " ")
                    .font(.system(size: 96, weight: .heavy, design: .rounded))
                    .foregroundStyle(noticeColor)
                Text(game.statusText)
                    .font(.system(size: 44, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(70)
        .frame(width: Self.designSize.width, height: Self.designSize.height, alignment: .topLeading)
        .background(screenColor)
        .overlay(alignment: .topTrailing) {
            // Leichtes Raster wie auf einem Messbildschirm
            Rectangle()
                .stroke(accent.opacity(0.25), lineWidth: 4)
                .padding(24)
        }
        .foregroundStyle(.white)
    }

    private var header: some View {
        HStack(spacing: 24) {
            Circle()
                .fill(.red)
                .frame(width: 36, height: 36)
            Text("VERSUCHSLABOR · MINIGOLF")
                .font(.system(size: 48, weight: .heavy, design: .monospaced))
                .tracking(6)
                .foregroundStyle(accent)
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Text(game.attempt > 0 ? "VERSUCH #\(game.attempt)" : "KEIN VERSUCH")
                    .font(.system(size: 56, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                Text((game.state.hasCourse ? "BAHN \(game.layout.number) · " : "NÄCHSTE: BAHN \(game.layout.number) · ")
                     + game.layout.name.uppercased())
                    .font(.system(size: 36, weight: .semibold, design: .monospaced))
                    .foregroundStyle(accent)
            }
        }
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 40, weight: .semibold, design: .monospaced))
                .foregroundStyle(accent.opacity(0.8))
            Text(value)
                .font(.system(size: 220, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var noticeColor: Color {
        if game.state == .holed || game.bossHealth == 0 { return .green }
        if game.state == .ballStolen { return .red }
        if game.isTrickShotAvailable || game.notice == "Seismischer Putt!" { return .yellow }
        if game.isBorderReleaseAvailable || game.notice == "Bandenstoß!" { return .cyan }
        return .orange
    }
}
