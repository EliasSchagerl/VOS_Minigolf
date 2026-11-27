//
//  MinigolfSimulatorApp.swift
//  Minigolf_Simulator
//
//  Created by Tempuno e.U. on 20.10.25.
//

import SwiftUI

@main
struct MinigolfSimulatorApp: App {

    @State private var modelData = ModelData()
    /// Minigolf-Labor: stufenlose Immersion, per Digital Crown zur echten Umgebung zurückblendbar.
    /// Start bei 100 % – das Labor umgibt den Spieler vollständig; per Digital Crown bis 20 % zurückblendbar.
    @State private var labImmersionStyle: ImmersionStyle = ProgressiveImmersionStyle(immersion: 0.2...1.0, initialAmount: 1.0)

    var body: some Scene {

#if os(visionOS)
        // Main window
        WindowGroup {
            Directory()
                .environment(modelData)
                .preferredWindowClippingMargins(.all, 100)
        }
        .defaultSize(CGSize(width: 700, height: 640))

        // Router scenes

        // 1. Window: Use this window group to open 2D windows with Lab Content based on the Router
        WindowGroup(id: "RouterWindow", for: String.self, content: { $route in
            LabRouter(route: $route)
                .environment(modelData)
                .preferredWindowClippingMargins(.all, 100)
        })
        .defaultSize(CGSize(width: 680, height: 400))
        .defaultWindowPlacement { _, context in
            if let mainWindow = context.windows.last {
                return WindowPlacement(.trailing(mainWindow))
            }
            return WindowPlacement(.none)
        }

        // 1. Window: Use this window group to open 2D windows with Lab Content based on the Router
        WindowGroup(id: "RouterWindowAlt", for: String.self, content: { $route in
            LabRouter(route: $route)
                .environment(modelData)
                .preferredWindowClippingMargins(.all, 100)
        })
        .windowStyle(.plain)
        .defaultSize(CGSize(width: 680, height: 400))
        .defaultWindowPlacement { _, context in
            if let mainWindow = context.windows.last {
                return WindowPlacement(.trailing(mainWindow))
            }
            return WindowPlacement(.none)
        }

        // 2. Volume:  Use this window group to open 3D Volumes
        WindowGroup(id: "RouterVolume", for: String.self, content: { $route in
            let initialSize = Size3D(width: 500, height: 500, depth: 500)
            LabRouter(route: $route)
                .environment(modelData)
                .frame(minWidth: initialSize.width, maxWidth: initialSize.width * 2,
                       minHeight: initialSize.height, maxHeight: initialSize.height * 2)
                .frame(minDepth: initialSize.depth, maxDepth: initialSize.depth * 2)
                .preferredWindowClippingMargins(.all, 100)
        })
        .windowStyle(.volumetric)
        .defaultWindowPlacement { _, context in
            if let mainWindow = context.windows.last {
                return WindowPlacement(.trailing(mainWindow))
            }
            return WindowPlacement(.none)
        }
        .windowResizability(.contentMinSize)

        // 3. Space:  Use this immersive scene to open a lab in a full space
        ImmersiveSpace(id: "RouterSpace", for: String.self, content: { $route in
            LabRouter(route: $route)
                .environment(modelData)
        })
        .immersiveEnvironmentBehavior(.coexist)

        // 4. Space Progressive: Immersive Space mit stufenloser Immersion (Minigolf-Labor)
        ImmersiveSpace(id: "RouterSpaceFull", for: String.self, content: { $route in
            LabRouter(route: $route)
                .environment(modelData)
        })
        .immersionStyle(selection: $labImmersionStyle, in: ProgressiveImmersionStyle(immersion: 0.2...1.0, initialAmount: 1.0))
#endif
    }
}
