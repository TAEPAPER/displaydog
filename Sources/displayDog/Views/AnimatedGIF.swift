import AppKit
import SwiftUI

final class FlexibleImageView: NSImageView {
    var currentURL: URL?

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}

struct AnimatedGIF: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> FlexibleImageView {
        let v = FlexibleImageView()
        v.imageScaling = .scaleProportionallyUpOrDown
        v.imageAlignment = .alignBottom
        v.canDrawSubviewsIntoLayer = true
        v.animates = true
        v.wantsLayer = true
        v.layer?.magnificationFilter = .nearest
        v.layer?.minificationFilter = .nearest
        v.setContentHuggingPriority(.defaultLow, for: .horizontal)
        v.setContentHuggingPriority(.defaultLow, for: .vertical)
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        v.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        v.currentURL = url
        v.image = NSImage(contentsOf: url)
        return v
    }

    func updateNSView(_ nsView: FlexibleImageView, context: Context) {
        guard nsView.currentURL != url else { return }
        nsView.currentURL = url
        nsView.animates = false
        nsView.image = nil
        nsView.image = NSImage(contentsOf: url)
        nsView.animates = true
    }
}
