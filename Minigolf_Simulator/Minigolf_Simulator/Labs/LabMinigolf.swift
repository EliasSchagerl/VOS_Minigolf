//  Minigolf_Simulator - Labs
//
//  Title: Minigolf
//
//  Subtitle: Minigolf im Versuchslabor
//
//  Description: Der Spieler steht in einem Glaskasten mitten in einem Labor, beobachtet von
//  Kameras und Forschern. Ein Zug am Hebel startet das Experiment (Bahn erscheint), der nächste
//  setzt zurück. Der Putter wird per Drag bewegt; nach jedem Schlag gleitet die Welt zum Ball.
//  Der Spielstand erscheint auf einem großen Wandbildschirm im Labor.
//
//  Type: Progressive Immersive Space
//

import RealityKit
import SwiftUI

struct LabMinigolf: View {

    /// Position der Hebelkonsole relativ zum Spieler (Immersive-Space-Ursprung, Boden, Blick −Z).
    /// Die Konsole steht rechts vorne, damit sie nicht über der Bahn steht.
    static let leverPosition: SIMD3<Float> = [0.7, 0, -0.6]
    /// Konfetti-Startpunkt: über der Bahn, etwas über Augenhöhe.
    static let confettiPosition: SIMD3<Float> = [0, 1.4, -1.5]
    /// Ungefähre Kopfposition des Spielers (ohne Head-Tracking): Blickziel für Kameras und Forscher.
    static let playerHeadPosition: SIMD3<Float> = [0, 1.55, 0]

    @State private var game = GameManager()
    @State private var labWorld = LabWorld()
    @State private var leverInteraction = LeverInteraction(lever: LeverEntity())
    @State private var putterInteraction = PutterInteraction()
    @State private var trickShot = TrickShotInteraction()
    @State private var confetti = ConfettiEntity()
    @State private var reactions: LabReactionController?
    @State private var arTracking = ARTracking()
    @State private var playerBoundary = PlayerBoundary()
    @State private var handPutter = HandPutterController()
    @State private var creatures = CreatureManager()
    @State private var bossFight = BossFightController()
    @State private var trackingSubscription: EventSubscription?
    @State private var manipulationSubscriptions: [EventSubscription] = []

    init() {
        BallMonitorComponent.registerComponent()
        BallMonitorSystem.registerSystem()
        ObserverCameraComponent.registerComponent()
        ObserverCameraSystem.registerSystem()
        ResearcherComponent.registerComponent()
        ResearcherSystem.registerSystem()
    }

    var body: some View {
        RealityView { content, attachments in
            // Raum des Spielers: bewegt sich nie. Die Labor-Welt darin gleitet beim „Zum-Ball-Ziehen“.
            let setupRoot = Entity()
            setupRoot.name = "minigolfSetupRoot"
            setupRoot.addChild(labWorld.root)

            let lever = leverInteraction.lever
            lever.position = Self.leverPosition
            lever.orientation = Self.facingPlayer(from: Self.leverPosition)
            lever.components.set(GroundingShadowComponent(castsShadow: true))
            setupRoot.addChild(lever)

            confetti.position = Self.confettiPosition
            setupRoot.addChild(confetti)

            // Scoreboard auf dem großen Wandbildschirm an der Stirnwand (wandert mit der Welt).
            if let scoreboard = attachments.entity(for: "labMonitor") {
                Self.fit(scoreboard, width: LabRoomEntity.scoreboardSize.x)
                labWorld.room.scoreboardAnchor.addChild(scoreboard)
            }

            content.add(setupRoot)

            // Blickziele: Kameras verfolgen den Ball (sonst den Spieler),
            // Forscher schauen dem rollenden Ball nach und sonst zum Spieler.
            let playerHead = Self.playerHeadPosition
            labWorld.configureTargets(
                camera: { [game] in
                    game.course?.ball.position(relativeTo: nil) ?? playerHead
                },
                researcher: { [game] in
                    if game.state == .ballRolling, let ball = game.course?.ball {
                        return ball.position(relativeTo: nil)
                    }
                    return playerHead
                }
            )

            // Verdrahtung: Eingaben → GameManager → Ereignisse → Effekte/Labor/Interaktionen.
            game.attach(world: labWorld.root)
            leverInteraction.onPull = { [game] in
                game.leverPulled()
            }
            putterInteraction.canStrike = { [game] in
                game.canStrike
            }
            putterInteraction.onStrike = { [game] velocity in
                game.strike(ballVelocity: velocity)
            }
            // Seismischer Putt: Putter meldet den Bodenschlag, TrickShotInteraction prüft und spielt Effekte.
            putterInteraction.canSlam = { [game] in
                game.canSlam
            }
            putterInteraction.onSlam = { [trickShot] impact in
                trickShot.slam(at: impact)
            }
            trickShot.trigger = { [game] in
                game.trickShot()
            }
            trickShot.triggerBorderRelease = { [game] in
                game.borderRelease()
            }

            // Unsichtbare Wand: Läuft der Spieler gegen das Glas, wird die Welt mitgeschoben.
            // Hand-Modus (nur Gerät): Putter per ManipulationComponent greifen.
            trackingSubscription = content.subscribe(to: SceneEvents.Update.self) {
                [game, labWorld, arTracking, playerBoundary, handPutter, putterInteraction, creatures, bossFight] event in
                let head = arTracking.headPosition()
                playerBoundary.update(head: head, playerSpace: setupRoot, world: labWorld.root,
                                      glassBox: labWorld.glassBox, isWorldMoving: game.isWorldMoving)
                handPutter.update(course: game.course, putter: putterInteraction)
                // Ausgebrochene Versuchsobjekte: Schleim-Blobs (Fräsdrohnen derzeit aus).
                creatures.update(deltaTime: event.deltaTime, game: game, playerSpace: setupRoot, playerHead: head)
                // Bahn 3: Riesen-Blob und Dieb.
                bossFight.update(deltaTime: event.deltaTime, game: game, creatures: creatures)
            }

            // Hand-Modus: Greifen und Loslassen des Putters (ManipulationComponent).
            manipulationSubscriptions = [
                content.subscribe(to: ManipulationEvents.WillBegin.self) { [game, handPutter, putterInteraction] event in
                    let pivot = event.pivotPoint
                    handPutter.manipulationWillBegin(entity: event.entity, pivot: [pivot.x, pivot.y, pivot.z],
                                                     course: game.course, putter: putterInteraction)
                },
                content.subscribe(to: ManipulationEvents.WillRelease.self) { [game, handPutter, putterInteraction] event in
                    handPutter.manipulationDidEnd(entity: event.entity, course: game.course, putter: putterInteraction)
                },
                content.subscribe(to: ManipulationEvents.WillEnd.self) { [game, handPutter, putterInteraction] event in
                    handPutter.manipulationDidEnd(entity: event.entity, course: game.course, putter: putterInteraction)
                }
            ]

            let reactionController = LabReactionController(world: labWorld)
            reactions = reactionController
            game.subscribe { [game, confetti, putterInteraction, trickShot, creatures, bossFight] event in
                reactionController.handle(event)
                switch event {
                case .experimentStarted:
                    confetti.burst()
                    putterInteraction.attach(game.course, playerSpace: setupRoot)
                    trickShot.attach(game.course)
                    creatures.attach(game.course)
                    bossFight.attach(game.course)
                case .holed:
                    confetti.burst()
                    creatures.clear()
                    bossFight.clear()
                case .bossDefeated:
                    confetti.burst()
                case .reset:
                    putterInteraction.attach(nil, playerSpace: nil)
                    trickShot.attach(nil)
                    creatures.attach(nil)
                    bossFight.attach(nil)
                default:
                    break
                }
            }
        } update: { _, attachments in
            // Falls die Attachment-Größe beim ersten Aufbau noch nicht feststand: erneut einpassen.
            if let scoreboard = attachments.entity(for: "labMonitor") {
                Self.fit(scoreboard, width: LabRoomEntity.scoreboardSize.x)
            }
        } attachments: {
            Attachment(id: "labMonitor") {
                LabMonitorView(game: game)
            }
        }
        .task {
            await arTracking.start()
        }
        .onDisappear {
            arTracking.stop()
        }
        .gesture(leverInteraction.gesture)
        .simultaneousGesture(putterInteraction.gesture)
        .simultaneousGesture(putterInteraction.slamTapGesture)
    }

    /// Skaliert ein Attachment so, dass seine Breite `width` Meter beträgt.
    private static func fit(_ attachment: Entity, width: Float) {
        let currentWidth = attachment.visualBounds(relativeTo: attachment).extents.x
        guard currentWidth > 0.001 else { return }
        attachment.scale = .init(repeating: width / currentWidth)
    }

    /// Drehung um Y, sodass die lokale +Z-Achse vom Punkt aus zum Spieler am Ursprung zeigt.
    private static func facingPlayer(from position: SIMD3<Float>) -> simd_quatf {
        let toPlayer = -position
        return simd_quatf(angle: atan2(toPlayer.x, toPlayer.z), axis: [0, 1, 0])
    }
}

#Preview(windowStyle: .volumetric) {
    LabMinigolf()
}
