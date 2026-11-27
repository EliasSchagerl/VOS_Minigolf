//
//  ResearcherSystem.swift
//  Minigolf_Simulator
//
//  Bewegt die Forscher: Idle (Wippen, Umschauen), Ausrichtung zum Ziel (Spieler bzw. Ball),
//  Herantreten ans Glas und kurze Reaktionen auf Spielereignisse.
//  Die Reaktionen setzt der `LabReactionController`; das System spielt sie nur ab.
//

import RealityKit

/// Reaktionen der Forscher.
enum ResearcherReaction: Equatable, Sendable {
    case none
    /// Eifrig notieren (Klemmbrett wackelt).
    case writing
    /// Hüpfen und jubeln.
    case cheering
    /// Kopfschütteln.
    case headShake
    /// Höfliches Nicken.
    case nod
    /// Erschrecken, dann hektisch notieren.
    case startled
    /// Ans Glas klopfen (Vorbeugen im Takt).
    case knock

    var duration: Double {
        switch self {
        case .none: 0
        case .writing: 1.6
        case .cheering: 2.2
        case .headShake: 1.3
        case .nod: 1.2
        case .startled: 2.4
        case .knock: 1.4
        }
    }
}

/// Hängt an jedem `ResearcherEntity`.
struct ResearcherComponent: Component {
    /// Standposition (Raum des Parents).
    var basePosition: SIMD3<Float>
    /// Versatz beim Herantreten ans Glas (Raum des Parents).
    var approachOffset: SIMD3<Float>
    /// Blickziel in Weltkoordinaten.
    var target: @MainActor () -> SIMD3<Float>?
    /// Phasenversatz, damit sich nicht alle gleich bewegen.
    var phase: Float

    var isApproaching = false
    var approachProgress: Float = 0
    var reaction: ResearcherReaction = .none
    var reactionTime: Double = 0
    /// Verzögerung, bevor die Reaktion startet (wirkt natürlicher).
    var reactionDelay: Double = 0
    var time: Double = 0

    mutating func react(_ newReaction: ResearcherReaction, delay: Double = 0) {
        reaction = newReaction
        reactionTime = 0
        reactionDelay = delay
    }
}

struct ResearcherSystem: System {

    private static let query = EntityQuery(where: .has(ResearcherComponent.self))
    /// Dauer des Herantretens bzw. Zurückgehens (s).
    private static let approachDuration: Float = 1.5

    init(scene: Scene) {}

    func update(context: SceneUpdateContext) {
        let dt = context.deltaTime
        for entity in context.entities(matching: Self.query, updatingSystemWhen: .rendering) {
            guard let researcher = entity as? ResearcherEntity,
                  var state = researcher.components[ResearcherComponent.self] else { continue }

            state.time += dt
            let t = Float(state.time)

            // Reaktion fortschreiben
            var reactionT: Float = 0
            var activeReaction = ResearcherReaction.none
            if state.reaction != .none {
                if state.reactionDelay > 0 {
                    state.reactionDelay -= dt
                } else {
                    state.reactionTime += dt
                    if state.reactionTime >= state.reaction.duration {
                        state.reaction = .none
                    } else {
                        activeReaction = state.reaction
                        reactionT = Float(state.reactionTime)
                    }
                }
            }
            let fade = activeReaction == .none ? 0 : 1 - reactionT / Float(activeReaction.duration)

            // Herantreten ans Glas
            let step = Float(dt) / Self.approachDuration
            state.approachProgress = min(max(state.approachProgress + (state.isApproaching ? step : -step), 0), 1)
            let eased = state.approachProgress * state.approachProgress * (3 - 2 * state.approachProgress)
            researcher.position = state.basePosition + state.approachOffset * eased

            // Körper zum Ziel drehen (nur um Y, gedämpft)
            if let target = state.target(), let parent = researcher.parent {
                let local = parent.convert(position: target, from: nil) - researcher.position
                if simd_length(SIMD2<Float>(local.x, local.z)) > 0.01 {
                    let desired = simd_quatf(angle: atan2(-local.x, -local.z), axis: [0, 1, 0])
                    researcher.orientation = simd_slerp(researcher.orientation, desired, 1 - exp(-2.5 * Float(dt)))
                }
            }

            // Torso: Wippen, Hüpfen, Vorbeugen
            var torsoY = sin(t * 1.6 + state.phase) * 0.006
            var lean: Float = 0
            switch activeReaction {
            case .cheering:
                torsoY += abs(sin(reactionT * 9)) * 0.16 * fade
            case .startled where reactionT < 0.35:
                torsoY += sin(reactionT / 0.35 * .pi) * 0.12
            case .knock:
                lean = max(0, sin(reactionT * 11)) * 0.12 * fade + 0.05 * fade
            default:
                break
            }
            researcher.torso.position = [0, torsoY, 0]
            researcher.torso.orientation = simd_quatf(angle: -lean, axis: [1, 0, 0])

            // Kopf: Umschauen, Schütteln, Nicken
            var headYaw = sin(t * 0.7 + state.phase) * 0.18
            var headPitch: Float = 0
            switch activeReaction {
            case .headShake: headYaw += sin(reactionT * 14) * 0.45 * fade
            case .nod: headPitch = sin(reactionT * 9) * 0.25 * fade
            case .cheering: headPitch = -0.25 * fade
            default: break
            }
            researcher.head.orientation = simd_quatf(angle: headYaw, axis: [0, 1, 0])
                * simd_quatf(angle: headPitch, axis: [1, 0, 0])

            // Klemmbrett: Notieren
            var scribble: Float = 0
            switch activeReaction {
            case .writing: scribble = sin(reactionT * 22) * 0.12 * fade
            case .startled where reactionT >= 0.35: scribble = sin(reactionT * 35) * 0.2 * fade
            case .cheering: scribble = sin(reactionT * 9) * 0.3 * fade
            default: break
            }
            researcher.clipboard.orientation = simd_quatf(angle: 0.6 + scribble, axis: [1, 0, 0])

            researcher.components.set(state)
        }
    }
}
