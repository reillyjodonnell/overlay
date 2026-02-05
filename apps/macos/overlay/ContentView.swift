//
//  ContentView.swift
//  overlay
//
//  Created by Reilly on 2/1/26.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var overlay: OverlayController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("overlay")
                    .font(.headline)

                Spacer()

                Button {
                    overlay.isPinned.toggle()
                } label: {
                    Image(systemName: overlay.isPinned ? "pin.fill" : "pin")
                }
                .buttonStyle(.plain)

                Button {
                    overlay.hideHUD(animated: true)
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
            }

            Text("Focus: (mock) Chrome · localhost:3000")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("What are we doing?", text: $overlay.objective)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                       overlay.submitObjective()
                   }

            Divider().opacity(0.6)

            VStack(alignment: .leading, spacing: 6) {
                Text("Activity")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(overlay.activityLine)
                    .font(.system(size: 13, weight: .medium, design: .default))
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 360, height: 260)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.thinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.12), lineWidth: 1)
                )
        )
        
        .animation(.easeInOut)

       
        .onHover { hovering in
            overlay.isHoveringHUD = hovering
            overlay.updateVisibility()
        }
    }
}
