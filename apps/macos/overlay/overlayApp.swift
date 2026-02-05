//
//  overlayApp.swift
//  overlay
//
//  Created by Reilly on 2/1/26.
//

import SwiftUI

@main
struct overlayApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // No normal window — this is a HUD overlay app.
        Settings {
            EmptyView()
        }
    }
}

func resolveBunPath() throws -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/zsh")
    p.arguments = ["-lc", "command -v bun"]

    let out = Pipe()
    p.standardOutput = out
    p.standardError = Pipe()

    try p.run()
    p.waitUntilExit()

    let data = out.fileHandleForReading.readDataToEndOfFile()
    let s = String(data: data, encoding: .utf8)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

    if s.isEmpty {
        throw NSError(domain: "Bun", code: 1, userInfo: [NSLocalizedDescriptionKey: "bun not found via shell PATH"])
    }
    return s
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var overlayController: OverlayController?
    private var bunClient: NDJSONClient?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

      

        // Start Bun NDJSON server
        do {
           
            
            let bunPath = "/Users/reilly/.bun/bin/bun"
            print("exists:", FileManager.default.fileExists(atPath: bunPath))
            print("executable:", FileManager.default.isExecutableFile(atPath: bunPath))
            
            let scriptPath = "/Users/reilly/programming/experiments/overlay/packages/runtime/src/index.ts"
            let workingDir = "/Users/reilly/programming/experiments/overlay/" // optional but often useful

            let client = try NDJSONClient(bunPath: bunPath, scriptPath: scriptPath, workingDir: workingDir)
            self.bunClient = client

            let controller = OverlayController(bun: client)
            controller.start()
            self.overlayController = controller
            
     
            

            

            // quick smoke test
            client.send(method: "ping") { result in
                DispatchQueue.main.async {
                    print("bun ping:", result)
                    // or forward into overlayController
                }
            }
        } catch {
            print("Failed to start Bun server:", error)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        bunClient?.stop()
    }
}
