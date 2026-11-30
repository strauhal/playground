import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Finder URLs are loaded before dispatching back to the UI actor.
enum FileDrop {
    static func accept(_ providers: [NSItemProvider], receive: @escaping @MainActor (URL) -> Void) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in receive(url) }
        }
        return true
    }
}
