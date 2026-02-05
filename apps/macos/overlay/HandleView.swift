import SwiftUI

struct HandleView: View {
    @EnvironmentObject var overlay: OverlayController

    var body: some View {
        ZStack {
            // A subtle visible handle
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(radius: 6, y: 2)

            // A tiny "grip" cue
            VStack(spacing: 4) {
                Capsule().fill(Color.white.opacity(0.18)).frame(width: 3, height: 18)
                Capsule().fill(Color.white.opacity(0.12)).frame(width: 3, height: 18)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onHover { hovering in
            overlay.isHoveringHandle = hovering
            overlay.updateVisibility()
        }
    }
}
