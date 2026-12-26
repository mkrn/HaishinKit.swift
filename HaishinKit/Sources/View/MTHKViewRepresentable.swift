#if os(iOS) || os(tvOS)
import AVFoundation
import SwiftUI

/// A SwiftUI view that displays using a `MTHKView`.
public struct MTHKViewRepresentable: UIViewRepresentable {
    /// A type that presents the captured content.
    public protocol PreviewSource {
        func connect(to view: MTHKView)
    }

    public typealias UIViewType = MTHKView

    /// Specifies the preview source.
    public let previewSource: any PreviewSource
    /// Specifies the videoGravity for MTHKView.
    public var videoGravity: AVLayerVideoGravity = .resizeAspect

    /// Applied when SwiftUI makes the view. A view stored here would be made again, with its
    /// renderer, every time the parent's body runs, and then thrown away.
    private var selectedTrack: UInt8?? = .none

    /// Creates a view representable.
    public init(previewSource: some PreviewSource, videoGravity: AVLayerVideoGravity = .resizeAspect) {
        self.previewSource = previewSource
        self.videoGravity = videoGravity
    }

    /// Selects track id for streaming.
    public func track(_ id: UInt8?) -> Self {
        var copy = self
        copy.selectedTrack = .some(id)
        return copy
    }

    public func makeUIView(context: Context) -> MTHKView {
        let view = MTHKView(frame: .zero)
        if case .some(let id) = selectedTrack {
            Task { @MainActor in
                await view.selectTrack(id, mediaType: .video)
            }
        }
        previewSource.connect(to: view)
        return view
    }

    public func updateUIView(_ uiView: MTHKView, context: Context) {
        uiView.videoGravity = videoGravity
    }
}

#elseif os(macOS)
import AVFoundation
import SwiftUI

/// A SwiftUI view that displays using a `MTHKView`.
public struct MTHKViewRepresentable: NSViewRepresentable {
    /// A type that presents the captured content.
    public protocol PreviewSource {
        func connect(to view: MTHKView)
    }

    public typealias NSViewType = MTHKView

    /// Specifies the preview source.
    public let previewSource: any PreviewSource
    /// Specifies the videoGravity for MTHKView.
    public var videoGravity: AVLayerVideoGravity = .resizeAspect

    /// Applied when SwiftUI makes the view. A view stored here would be made again, with its
    /// renderer, every time the parent's body runs, and then thrown away.
    private var selectedTrack: UInt8?? = .none

    /// Creates a view representable.
    public init(previewSource: some PreviewSource, videoGravity: AVLayerVideoGravity = .resizeAspect) {
        self.previewSource = previewSource
        self.videoGravity = videoGravity
    }

    /// Selects track id for streaming.
    public func track(_ id: UInt8?) -> Self {
        var copy = self
        copy.selectedTrack = .some(id)
        return copy
    }

    public func makeNSView(context: Context) -> MTHKView {
        let view = MTHKView(frame: .zero)
        if case .some(let id) = selectedTrack {
            Task { @MainActor in
                await view.selectTrack(id, mediaType: .video)
            }
        }
        previewSource.connect(to: view)
        return view
    }

    public func updateNSView(_ nsView: MTHKView, context: Context) {
        nsView.videoGravity = videoGravity
    }
}

#endif
