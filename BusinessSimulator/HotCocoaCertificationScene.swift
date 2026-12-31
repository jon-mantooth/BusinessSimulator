import SpriteKit
import SwiftUI
import UIKit

final class HotCocoaCertificationScene: SKScene {
    private enum DropKind: CaseIterable {
        case marshmallow
        case carrot
        case broccoli

        var points: Int { self == .marshmallow ? 2 : -1 }
    }

    private enum FallDuration: TimeInterval, CaseIterable {
        case fast = 1.4
        case normal = 2.0
        case slow = 2.6
    }

    private struct FallingItem {
        let node: SKNode
        let kind: DropKind
        var previousY: CGFloat
    }

    private let backdrop = SKSpriteNode(
        imageNamed: "hot_cocoa_certification_background"
    )
    private let mug = SKSpriteNode(imageNamed: "hot_cocoa_certification_mug")
    private let marshmallowTexture = SKTexture(
        imageNamed: "hot_cocoa_certification_marshmallow"
    )
    private let attemptSeconds = 45
    private let timerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private lazy var timerPlaque = makeHUDPlaque(label: timerLabel)
    private lazy var scorePlaque = makeHUDPlaque(label: scoreLabel)
    private var remainingSeconds = 0
    private var score = 0
    private var itemsApproachingRim: [FallingItem] = []
    private var dragTouch: UITouch?
    private var dragOffsetX: CGFloat = 0

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backdrop.zPosition = -1
        addChild(backdrop)
        mug.zPosition = 1
        addChild(mug)
        addChild(timerPlaque)
        addChild(scorePlaque)
        scoreLabel.text = "SCORE \(score)"
        layoutScene(mugXFraction: 0.5)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        let dropLoop = SKAction.sequence([
            .wait(forDuration: 0.8),
            .run { [weak self] in self?.dropItem() }
        ])
        run(.repeatForever(dropLoop), withKey: "itemDrops")
        startCountdown()
    }

    private func startCountdown() {
        remainingSeconds = attemptSeconds
        timerLabel.text = "TIME \(remainingSeconds)"
        let tick = SKAction.sequence([
            .wait(forDuration: 1),
            .run { [weak self] in
                guard let self else { return }
                remainingSeconds -= 1
                timerLabel.text = "TIME \(remainingSeconds)"
            }
        ])
        run(.repeat(tick, count: attemptSeconds), withKey: "countdown")
    }

    private func makeHUDPlaque(label: SKLabelNode) -> SKShapeNode {
        let plaque = SKShapeNode(
            rectOf: CGSize(width: 112, height: 36),
            cornerRadius: 10
        )
        plaque.fillColor = SKColor.black.withAlphaComponent(0.65)
        plaque.strokeColor = .clear
        plaque.zPosition = 2
        label.fontColor = SKColor(red: 1, green: 0.92, blue: 0.76, alpha: 1)
        label.fontSize = 17
        label.verticalAlignmentMode = .center
        plaque.addChild(label)
        return plaque
    }

    private func dropItem() {
        guard let kind = DropKind.allCases.randomElement(),
              let duration = FallDuration.allCases.randomElement() else { return }
        let lane = Int.random(in: 0..<5)
        let left = clampedMugX(0)
        let right = clampedMugX(size.width)
        let x = left + (right - left) * CGFloat(lane) / 4
        let width = mug.size.width * 0.34
        let item: SKNode
        switch kind {
        case .marshmallow:
            item = SKSpriteNode(
                texture: marshmallowTexture,
                size: CGSize(width: width, height: width)
            )
        case .carrot, .broccoli:
            let obstacle = SKLabelNode(fontNamed: "AppleColorEmoji")
            obstacle.text = kind == .carrot ? "🥕" : "🥦"
            obstacle.fontSize = width * 0.8
            obstacle.verticalAlignmentMode = .center
            item = obstacle
        }

        item.position = CGPoint(
            x: x,
            y: backdrop.position.y + backdrop.size.height * 0.19
        )
        addChild(item)
        itemsApproachingRim.append(
            FallingItem(node: item, kind: kind, previousY: item.position.y)
        )
        item.run(.sequence([
            .moveTo(y: counterY + width * 0.32, duration: duration.rawValue),
            .removeFromParent()
        ]))
    }

    override func didEvaluateActions() {
        // SpriteKit has advanced each drop's fall action for this frame.
        let rimY = mug.position.y + mug.size.height * 0.23
        // The handle shifts the opening left of the texture's center.
        let openingX = mug.position.x - mug.size.width * 0.065
        let openingHalfWidth = mug.size.width * 0.28

        for index in itemsApproachingRim.indices.reversed() {
            let item = itemsApproachingRim[index]
            guard item.node.parent != nil else {
                itemsApproachingRim.remove(at: index)
                continue
            }

            let currentY = item.node.position.y
            if item.previousY > rimY, currentY <= rimY {
                if abs(item.node.position.x - openingX) <= openingHalfWidth {
                    score += item.kind.points
                    scoreLabel.text = "SCORE \(score)"
                    item.node.removeAllActions()
                    item.node.removeFromParent()
                }
                // A miss keeps falling, but it cannot be caught below the rim.
                itemsApproachingRim.remove(at: index)
            } else {
                itemsApproachingRim[index].previousY = currentY
            }
        }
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
        mug.position = CGPoint(
            x: clampedMugX(size.width * mugXFraction),
            y: counterY + mug.size.height * 0.45
        )

        let hudY = backdrop.position.y - backdrop.size.height * 0.34
        timerPlaque.position = CGPoint(x: size.width * 0.25, y: hudY)
        scorePlaque.position = CGPoint(x: size.width * 0.75, y: hudY)
    }

    // Match the counter height in the artwork after aspect-fill cropping.
    private var counterY: CGFloat {
        backdrop.position.y - backdrop.size.height * 0.26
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

// Temporary entry point until Hot Cocoa has a certification workflow.
struct HotCocoaCertificationPrototypeView: View {
    let onClose: () -> Void
    @State private var scene: HotCocoaCertificationScene?

    var body: some View {
        ZStack {
            if let scene {
                SpriteView(scene: scene, options: [.ignoresSiblingOrder])
            } else {
                menu
            }
        }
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

    private var menu: some View {
        GeometryReader { geometry in
            ZStack {
                Image("hot_cocoa_certification_background")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()

                Color.black.opacity(0.16)

                Text("HOT COCOA\nCERTIFICATION")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0.25, green: 0.12, blue: 0.04))
                    .multilineTextAlignment(.center)
                    .lineSpacing(-5)
                    .position(
                        x: geometry.size.width / 2,
                        y: geometry.size.height * 0.104
                    )

                VStack {
                    Spacer()
                    menuOptions
                }
            }
        }
    }

    private var menuOptions: some View {
        VStack(spacing: 16) {
            Text("Choose how you want to prepare.")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.34, green: 0.20, blue: 0.09))

            menuButton("HOW TO PLAY", color: Color(red: 0.12, green: 0.48, blue: 0.78))
            menuButton("PRACTICE", color: Color(red: 0.90, green: 0.55, blue: 0.08))
            menuButton("TAKE CERTIFICATION", color: Color(red: 0.12, green: 0.57, blue: 0.25))
        }
        .padding(24)
        .frame(maxWidth: 340)
        .background(
            Color(red: 1.00, green: 0.91, blue: 0.69).opacity(0.96),
            in: RoundedRectangle(cornerRadius: 28)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 28)
                .stroke(Color(red: 0.56, green: 0.22, blue: 0.05), lineWidth: 5)
        }
        .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
        .padding(.horizontal, 24)
        .padding(.bottom, 72)
    }

    private func menuButton(_ title: String, color: Color) -> some View {
        Button {
            scene = HotCocoaCertificationScene(size: CGSize(width: 390, height: 844))
        } label: {
            Text(title)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(color, in: RoundedRectangle(cornerRadius: 18))
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.white.opacity(0.9), lineWidth: 3)
                }
                .shadow(color: .black.opacity(0.28), radius: 4, y: 3)
        }
        .buttonStyle(.plain)
    }
}
