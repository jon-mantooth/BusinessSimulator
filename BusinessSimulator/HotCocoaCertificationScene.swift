import SpriteKit
import SwiftUI

struct HotCocoaCertificationPrototypeView: View {
    let onClose: () -> Void

    @State private var scene = HotCocoaCertificationScene(
        size: CGSize(width: 390, height: 844)
    )

    var body: some View {
        SpriteView(scene: scene, options: [.ignoresSiblingOrder])
            .ignoresSafeArea()
            .overlay(alignment: .topTrailing) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.black))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.red, in: Circle())
                        .overlay {
                            Circle().strokeBorder(.white, lineWidth: 3)
                        }
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
                .padding(.trailing, 14)
                .accessibilityLabel("Close Hot Cocoa prototype")
            }
    }
}

final class HotCocoaCertificationScene: SKScene {
    private let backdrop = SKSpriteNode(
        imageNamed: "hot_cocoa_certification_background"
    )
    private let mug = SKSpriteNode(imageNamed: "hot_cocoa_certification_mug")
    private var dragTouch: UITouch?
    private var dragOffsetX: CGFloat = 0

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backdrop.zPosition = -1
        addChild(backdrop)
        addChild(mug)
        layoutScene(mugXFraction: 0.5)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        let mugXFraction = oldSize.width > 0 ? mug.position.x / oldSize.width : 0.5
        layoutScene(mugXFraction: mugXFraction)
    }

    private func layoutScene(mugXFraction: CGFloat) {
        guard size.width > 0, size.height > 0 else { return }

        if let textureSize = backdrop.texture?.size(),
           textureSize.width > 0, textureSize.height > 0 {
            let scale = max(size.width / textureSize.width, size.height / textureSize.height)
            backdrop.size = CGSize(
                width: textureSize.width * scale,
                height: textureSize.height * scale
            )
        }
        backdrop.position = CGPoint(x: size.width / 2, y: size.height / 2)

        let mugWidth = min(size.width * 0.29, size.height * 0.16)
        mug.size = CGSize(width: mugWidth, height: mugWidth * 2 / 3)
        // Match the counter height in the artwork after aspect-fill cropping.
        let counterY = backdrop.position.y - backdrop.size.height * 0.26
        mug.position = CGPoint(
            x: clampedMugX(size.width * mugXFraction),
            y: counterY + mug.size.height * 0.45
        )
    }

    private func clampedMugX(_ x: CGFloat) -> CGFloat {
        let inset = mug.size.width / 2 + size.width * 0.03
        return min(max(x, inset), size.width - inset)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard dragTouch == nil,
              let touch = touches.first(where: {
                  mug.frame.insetBy(dx: -12, dy: -12).contains($0.location(in: self))
              }) else { return }

        dragTouch = touch
        dragOffsetX = mug.position.x - touch.location(in: self).x
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let dragTouch, touches.contains(dragTouch) else { return }
        mug.position.x = clampedMugX(dragTouch.location(in: self).x + dragOffsetX)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endDrag(in: touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endDrag(in: touches)
    }

    private func endDrag(in touches: Set<UITouch>) {
        guard let dragTouch, touches.contains(dragTouch) else { return }
        self.dragTouch = nil
    }
}
