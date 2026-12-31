import SpriteKit
import UIKit

private enum HotCocoaFallDuration: TimeInterval, CaseIterable {
    case fast = 1.4
    case normal = 2.0
    case slow = 2.6
}

final class HotCocoaCertificationScene: SKScene {
    private struct FallingItem {
        let node: SKNode
        let kind: HotCocoaCertificationGameConfiguration.DropKind
        var previousY: CGFloat
    }

    private let backdrop = HotCocoaSceneArtwork.makeBackdrop()
    private let mug = HotCocoaSceneArtwork.makeMug()
    private let fallingItemsLayer = SKNode()
    private let configuration: HotCocoaCertificationGameConfiguration
    private let onFinished: (Int) -> Void
    private let timerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private lazy var timerPlaque = makeHUDPlaque(label: timerLabel)
    private lazy var scorePlaque = makeHUDPlaque(label: scoreLabel)
    private var remainingSeconds = 0
    private var score = 0
    private var isAttemptFinished = false
    private var itemsApproachingRim: [FallingItem] = []
    private var dragTouch: UITouch?
    private var dragOffsetX: CGFloat = 0

    init(
        size: CGSize,
        configuration: HotCocoaCertificationGameConfiguration,
        onFinished: @escaping (Int) -> Void
    ) {
        self.configuration = configuration
        self.onFinished = onFinished
        super.init(size: size)
        scaleMode = .resizeFill
        addChild(backdrop)
        addChild(fallingItemsLayer)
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
        guard !isAttemptFinished else { return }
        let dropLoop = SKAction.sequence([
            .wait(forDuration: 0.8),
            .run { [weak self] in self?.dropItem() }
        ])
        run(.repeatForever(dropLoop), withKey: "itemDrops")
        startCountdown()
    }

    private func startCountdown() {
        remainingSeconds = configuration.attemptSeconds
        timerLabel.text = "TIME \(remainingSeconds)"
        let tick = SKAction.sequence([
            .wait(forDuration: 1),
            .run { [weak self] in
                guard let self else { return }
                remainingSeconds -= 1
                timerLabel.text = "TIME \(remainingSeconds)"
            }
        ])
        run(.repeat(tick, count: configuration.attemptSeconds), withKey: "countdown")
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
        guard let kind = configuration.dropKinds.randomElement(),
              let duration = HotCocoaFallDuration.allCases.randomElement() else { return }
        let lane = Int.random(in: 0..<5)
        let x = HotCocoaSceneArtwork.laneX(lane, mug: mug, sceneSize: size)
        let width = mug.size.width * 0.34
        let item = HotCocoaSceneArtwork.makeItem(kind, width: width)

        item.position = CGPoint(
            x: x,
            y: HotCocoaSceneArtwork.dropStartY(on: backdrop)
        )
        fallingItemsLayer.addChild(item)
        itemsApproachingRim.append(
            FallingItem(node: item, kind: kind, previousY: item.position.y)
        )
        item.run(HotCocoaSceneArtwork.fall(
            to: HotCocoaSceneArtwork.dropEndY(on: backdrop, itemWidth: width),
            duration: duration.rawValue
        ))
    }

    override func didEvaluateActions() {
        guard !isAttemptFinished else { return }
        if remainingSeconds == 0 {
            finishAttempt()
            return
        }

        // SpriteKit has advanced each drop's fall action for this frame.
        let rimY = HotCocoaSceneArtwork.rimY(of: mug)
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

    private func finishAttempt() {
        isAttemptFinished = true
        removeAction(forKey: "itemDrops")
        fallingItemsLayer.removeAllChildren()
        itemsApproachingRim.removeAll()
        dragTouch = nil
        onFinished(score)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        let mugXFraction = oldSize.width > 0 ? mug.position.x / oldSize.width : 0.5
        layoutScene(mugXFraction: mugXFraction)
    }

    private func layoutScene(mugXFraction: CGFloat) {
        guard size.width > 0, size.height > 0 else { return }
        HotCocoaSceneArtwork.placeBackdrop(backdrop, in: size)
        HotCocoaSceneArtwork.placeMug(
            mug, on: backdrop, in: size, xFraction: mugXFraction
        )

        let hudY = backdrop.position.y - backdrop.size.height * 0.34
        timerPlaque.position = CGPoint(x: size.width * 0.25, y: hudY)
        scorePlaque.position = CGPoint(x: size.width * 0.75, y: hudY)
    }

    private func clampedMugX(_ x: CGFloat) -> CGFloat {
        HotCocoaSceneArtwork.clampedMugX(x, mug: mug, sceneSize: size)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isAttemptFinished, dragTouch == nil,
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

final class HotCocoaCertificationTutorialScene: SKScene {
    enum Presentation {
        case backgroundOnly
        case movingMug
        case fallingItems
        case scorecard
    }

    private let presentation: Presentation
    private let backdrop = HotCocoaSceneArtwork.makeBackdrop()
    private let mug = HotCocoaSceneArtwork.makeMug()
    private var scorecard: CertificationScorecardNode?

    init(size: CGSize, presentation: Presentation) {
        self.presentation = presentation
        super.init(size: size)
        scaleMode = .resizeFill
        addChild(backdrop)
        switch presentation {
        case .backgroundOnly:
            break
        case .movingMug, .fallingItems:
            addChild(mug)
        case .scorecard:
            showScorecard()
        }
        layoutScene()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        switch presentation {
        case .movingMug: animateMug()
        case .fallingItems: animateDrops()
        case .backgroundOnly, .scorecard: break
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutScene()
        if presentation == .movingMug, view != nil {
            animateMug()
        }
    }

    private func layoutScene() {
        guard size.width > 0, size.height > 0 else { return }
        HotCocoaSceneArtwork.placeBackdrop(backdrop, in: size)
        HotCocoaSceneArtwork.placeMug(mug, on: backdrop, in: size, xFraction: 0.5)
        scorecard?.position = CGPoint(x: size.width / 2, y: size.height * 0.54)
    }

    private func animateMug() {
        let left = HotCocoaSceneArtwork.laneX(0, mug: mug, sceneSize: size)
        let right = HotCocoaSceneArtwork.laneX(4, mug: mug, sceneSize: size)
        let rightward = SKAction.moveTo(x: right, duration: 1.5)
        let leftward = SKAction.moveTo(x: left, duration: 1.5)
        rightward.timingMode = .easeInEaseOut
        leftward.timingMode = .easeInEaseOut
        mug.position.x = left
        mug.run(.repeatForever(.sequence([rightward, leftward])), withKey: "mugDemo")
    }

    private func animateDrops() {
        let drops: [(kind: HotCocoaSceneArtwork.DropKind, lane: Int)] = [
            (.marshmallow, 3),
            (.carrot, 4),
            (.broccoli, 1)
        ]
        var actions: [SKAction] = [.wait(forDuration: 0.4)]
        for (kind, lane) in drops {
            actions.append(.run { [weak self] in
                self?.dropItem(kind, lane: lane)
            })
            actions.append(.wait(forDuration: 0.8))
        }
        actions.append(.wait(forDuration: 1.5))
        run(.repeatForever(.sequence(actions)), withKey: "dropDemo")
    }

    private func dropItem(_ kind: HotCocoaSceneArtwork.DropKind, lane: Int) {
        let width = mug.size.width * 0.34
        let item = HotCocoaSceneArtwork.makeItem(kind, width: width)
        let startY = HotCocoaSceneArtwork.dropStartY(on: backdrop)
        let counterY = HotCocoaSceneArtwork.dropEndY(on: backdrop, itemWidth: width)
        let endY = kind == .marshmallow ? HotCocoaSceneArtwork.rimY(of: mug) : counterY
        // A caught marshmallow stops earlier without falling faster.
        let fallFraction = (startY - endY) / (startY - counterY)
        let fallTime = HotCocoaFallDuration.normal.rawValue * Double(fallFraction)
        let x = HotCocoaSceneArtwork.laneX(lane, mug: mug, sceneSize: size)
        item.position = CGPoint(x: x, y: startY)
        addChild(item)
        item.run(HotCocoaSceneArtwork.fall(to: endY, duration: fallTime))

        if kind == .marshmallow {
            animateCatch(at: x, fallTime: fallTime)
        }
    }

    private func animateCatch(at x: CGFloat, fallTime: TimeInterval) {
        let reactionTime: TimeInterval = 0.45
        let slideTime: TimeInterval = 0.55
        // The mug opening is slightly left of the sprite's center.
        let reach = SKAction.moveTo(x: x + mug.size.width * 0.065, duration: slideTime)
        let returnToCenter = SKAction.moveTo(x: size.width / 2, duration: slideTime)
        reach.timingMode = .easeInEaseOut
        returnToCenter.timingMode = .easeInEaseOut
        mug.run(.sequence([
            .wait(forDuration: reactionTime),
            reach,
            .wait(forDuration: max(0, fallTime - reactionTime - slideTime) + 0.15),
            returnToCenter
        ]), withKey: "catchDemo")
    }

    private func showScorecard() {
        let obstacleIcons = SKNode()
        let carrot = HotCocoaSceneArtwork.makeItem(.carrot, width: 70)
        let broccoli = HotCocoaSceneArtwork.makeItem(.broccoli, width: 70)
        carrot.position.x = -27
        broccoli.position.x = 27
        obstacleIcons.addChild(carrot)
        obstacleIcons.addChild(broccoli)

        let scorecard = CertificationScorecardNode(
            rows: [
                .init(
                    title: "Marshmallow",
                    points: HotCocoaSceneArtwork.DropKind.marshmallow.points,
                    icon: HotCocoaSceneArtwork.makeItem(.marshmallow, width: 85)
                ),
                .init(
                    title: "Other items",
                    points: HotCocoaSceneArtwork.DropKind.carrot.points,
                    icon: obstacleIcons
                )
            ],
            size: CGSize(width: 284, height: 174)
        )
        scorecard.zPosition = 2
        addChild(scorecard)
        self.scorecard = scorecard
    }
}

private enum HotCocoaSceneArtwork {
    typealias DropKind = HotCocoaCertificationGameConfiguration.DropKind

    private static let marshmallowTexture = SKTexture(
        imageNamed: "hot_cocoa_certification_marshmallow"
    )

    static func makeBackdrop() -> SKSpriteNode {
        let backdrop = SKSpriteNode(imageNamed: "hot_cocoa_certification_background")
        backdrop.zPosition = -1
        return backdrop
    }

    static func makeMug() -> SKSpriteNode {
        let mug = SKSpriteNode(imageNamed: "hot_cocoa_certification_mug")
        mug.zPosition = 1
        return mug
    }

    static func placeBackdrop(_ backdrop: SKSpriteNode, in sceneSize: CGSize) {
        if let textureSize = backdrop.texture?.size(),
           textureSize.width > 0, textureSize.height > 0 {
            let scale = max(
                sceneSize.width / textureSize.width,
                sceneSize.height / textureSize.height
            )
            backdrop.size = CGSize(
                width: textureSize.width * scale,
                height: textureSize.height * scale
            )
        }
        backdrop.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height / 2)
    }

    static func placeMug(
        _ mug: SKSpriteNode,
        on backdrop: SKSpriteNode,
        in sceneSize: CGSize,
        xFraction: CGFloat
    ) {
        let width = min(sceneSize.width * 0.29, sceneSize.height * 0.16)
        mug.size = CGSize(width: width, height: width * 2 / 3)
        mug.position = CGPoint(
            x: clampedMugX(sceneSize.width * xFraction, mug: mug, sceneSize: sceneSize),
            y: counterY(on: backdrop) + mug.size.height * 0.45
        )
    }

    static func clampedMugX(_ x: CGFloat, mug: SKSpriteNode, sceneSize: CGSize) -> CGFloat {
        let inset = mug.size.width / 2 + sceneSize.width * 0.03
        return min(max(x, inset), sceneSize.width - inset)
    }

    static func laneX(_ lane: Int, mug: SKSpriteNode, sceneSize: CGSize) -> CGFloat {
        let left = clampedMugX(0, mug: mug, sceneSize: sceneSize)
        let right = clampedMugX(sceneSize.width, mug: mug, sceneSize: sceneSize)
        return left + (right - left) * CGFloat(lane) / 4
    }

    private static func counterY(on backdrop: SKSpriteNode) -> CGFloat {
        backdrop.position.y - backdrop.size.height * 0.26
    }

    static func rimY(of mug: SKSpriteNode) -> CGFloat {
        mug.position.y + mug.size.height * 0.23
    }

    static func dropStartY(on backdrop: SKSpriteNode) -> CGFloat {
        backdrop.position.y + backdrop.size.height * 0.19
    }

    static func dropEndY(on backdrop: SKSpriteNode, itemWidth: CGFloat) -> CGFloat {
        counterY(on: backdrop) + itemWidth * 0.32
    }

    static func makeItem(_ kind: DropKind, width: CGFloat) -> SKNode {
        if let emoji = kind.obstacleEmoji {
            let obstacle = SKLabelNode(fontNamed: "AppleColorEmoji")
            obstacle.text = emoji
            obstacle.fontSize = width * 0.8
            obstacle.verticalAlignmentMode = .center
            return obstacle
        }
        return SKSpriteNode(
            texture: marshmallowTexture,
            size: CGSize(width: width, height: width)
        )
    }

    static func fall(to y: CGFloat, duration: TimeInterval) -> SKAction {
        .sequence([.moveTo(y: y, duration: duration), .removeFromParent()])
    }
}
