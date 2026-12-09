import SpriteKit

final class PieCertificationScene: SKScene {
    private enum PieResult: String {
        case undercooked = "UNDERCOOKED"
        case perfect = "PERFECT PIE!"
        case overcooked = "OVERCOOKED"
        case burned = "BURNED"

        var points: Int {
            switch self {
            case .perfect:
                return 100
            case .overcooked:
                return 45
            case .undercooked:
                return 20
            case .burned:
                return 0
            }
        }

        var color: SKColor {
            switch self {
            case .perfect:
                return .green
            case .overcooked, .undercooked:
                return .orange
            case .burned:
                return .red
            }
        }
    }

    private let attemptDuration: TimeInterval = 45
    private let pieY: CGFloat = 515
    private let pieRadius: CGFloat = 52
    private let fireY: CGFloat = 385
    private let maximumPieSpeed: CGFloat = 165
    private let removalThresholdX: CGFloat = 330
    private let perfectRange: ClosedRange<CGFloat> = 0.78...0.86
    private let burnedThreshold: CGFloat = 0.96
    private let requiredCompletedPies = 5
    private let requiredPerfectPies = 3
    private let onFinished: (Int) -> Void

    private let fireNode = SKNode()
    private let cookingFill = SKShapeNode()
    private let timerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let piesLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let stateLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let scorchLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let feedbackLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")

    private var pieNode: SKNode?
    private var rawPieSprite: SKSpriteNode?
    private var bakedPieSprite: SKSpriteNode?
    private var burnedPieSprite: SKSpriteNode?
    private var flameNodes: [SKSpriteNode] = []
    private var flameIntensities: [CGFloat] = []
    private var activeFlameIndex = 2
    private var fireCycleElapsed: CGFloat = 0
    private var fireCycleDuration: CGFloat = 1.20
    private var firePeakIntensity: CGFloat = 1.0
    private var pieTargetX: CGFloat = 195
    private var sparks: [PieSparkNode] = []
    private var timeUntilNextSpark: TimeInterval = 1.8
    private var sparkWarningRemaining: TimeInterval?
    private var pendingSparkOriginX: CGFloat = 195
    private var pendingSparkTargetX: CGFloat = 195
    private var sparkHitCount = 0
    private var isDraggingPie = false
    private var cookingProgress: CGFloat = 0
    private var remainingTime: TimeInterval = 45
    private var lastUpdateTime: TimeInterval?
    private var totalScore = 0
    private var completedPies = 0
    private var perfectPies = 0
    private var isAttemptFinished = false

    init(
        size: CGSize,
        certificationLevel _: CertificationLevel = .levelOne,
        onFinished: @escaping (Int) -> Void = { _ in }
    ) {
        self.onFinished = onFinished
        super.init(size: size)
        scaleMode = .aspectFill
        backgroundColor = SKColor(
            red: 0.12,
            green: 0.055,
            blue: 0.025,
            alpha: 1
        )
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        resetAttempt()
    }

    override func update(_ currentTime: TimeInterval) {
        guard let lastUpdateTime else {
            self.lastUpdateTime = currentTime
            return
        }

        let deltaTime = min(currentTime - lastUpdateTime, 0.05)
        self.lastUpdateTime = currentTime

        guard !isAttemptFinished else {
            return
        }

        remainingTime = max(0, remainingTime - deltaTime)
        updateTimer()
        updateFire(deltaTime: deltaTime)
        updatePieMovement(deltaTime: deltaTime)
        updateSparks(deltaTime: deltaTime)
        updateCooking(deltaTime: deltaTime)

        if remainingTime == 0 {
            finishAttempt()
        }
    }

    override func touchesBegan(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        guard let location = touches.first?.location(in: self) else {
            return
        }

        if isAttemptFinished {
            if nodes(at: location).contains(where: isRestartNode) {
                onFinished(totalScore)
            }
            return
        }

        guard let pieNode,
              pieNode.calculateAccumulatedFrame().insetBy(dx: -12, dy: -12)
                .contains(location) else {
            return
        }

        isDraggingPie = true
        pieTargetX = min(max(location.x, pieRadius), size.width - pieRadius / 2)
        pieNode.setScale(1.05)
    }

    override func touchesMoved(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        guard isDraggingPie,
              let location = touches.first?.location(in: self),
              pieNode != nil else {
            return
        }

        pieTargetX = min(max(location.x, pieRadius), size.width - pieRadius / 2)
    }

    override func touchesEnded(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        finishDragging()
    }

    override func touchesCancelled(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        finishDragging()
    }

    private func resetAttempt() {
        removeAllChildren()
        pieNode = nil
        rawPieSprite = nil
        bakedPieSprite = nil
        burnedPieSprite = nil
        flameNodes.removeAll()
        flameIntensities.removeAll()
        activeFlameIndex = 2
        fireCycleElapsed = 0
        fireCycleDuration = CGFloat.random(in: 0.90...1.65)
        firePeakIntensity = CGFloat.random(in: 0.58...1.0)
        pieTargetX = size.width / 2
        sparks.removeAll()
        timeUntilNextSpark = Double.random(in: 1.5...2.5)
        sparkWarningRemaining = nil
        pendingSparkOriginX = size.width / 2
        pendingSparkTargetX = size.width / 2
        sparkHitCount = 0
        isDraggingPie = false
        cookingProgress = 0
        remainingTime = attemptDuration
        lastUpdateTime = nil
        totalScore = 0
        completedPies = 0
        perfectPies = 0
        isAttemptFinished = false
        fireNode.removeAllChildren()

        buildOven()
        buildFire()
        buildHUD()
        spawnPie()
    }

    private func buildOven() {
        let background = SKSpriteNode(
            imageNamed: "pie_certification_background"
        )
        background.position = CGPoint(x: size.width / 2, y: size.height / 2)
        if let textureSize = background.texture?.size() {
            let scale = max(
                size.width / textureSize.width,
                size.height / textureSize.height
            )
            background.size = CGSize(
                width: textureSize.width * scale,
                height: textureSize.height * scale
            )
        }
        background.zPosition = -20
        addChild(background)

        let title = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        title.text = "PIE CERTIFICATION"
        title.fontSize = 25
        title.fontColor = SKColor(
            red: 1.00,
            green: 0.79,
            blue: 0.34,
            alpha: 1
        )
        title.position = CGPoint(x: size.width / 2, y: 774)
        title.zPosition = 4
        addChild(title)

        let instruction = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        instruction.text = "FOLLOW THE FIRE • REMOVE AT PERFECT"
        instruction.fontSize = 12
        instruction.fontColor = .white
        instruction.position = CGPoint(x: size.width / 2, y: 738)
        instruction.zPosition = 4
        addChild(instruction)

        let goal = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        goal.text = "GOAL: \(requiredCompletedPies) PIES • \(requiredPerfectPies) PERFECT"
        goal.fontSize = 13
        goal.fontColor = SKColor(
            red: 1.00,
            green: 0.78,
            blue: 0.30,
            alpha: 1
        )
        goal.position = CGPoint(x: size.width / 2, y: 713)
        goal.zPosition = 4
        addChild(goal)

        buildRemovalZone()
    }

    private func buildRemovalZone() {
        let zone = SKShapeNode(
            rectOf: CGSize(width: 74, height: 178),
            cornerRadius: 18
        )
        zone.fillColor = SKColor(
            red: 0.12,
            green: 0.48,
            blue: 0.23,
            alpha: 0.30
        )
        zone.strokeColor = SKColor(
            red: 0.24,
            green: 0.88,
            blue: 0.38,
            alpha: 1
        )
        zone.lineWidth = 4
        zone.position = CGPoint(x: 350, y: pieY)
        zone.zPosition = 0
        addChild(zone)

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = "REMOVE"
        label.fontSize = 11
        label.fontColor = .white
        label.position = CGPoint(x: 0, y: -70)
        zone.addChild(label)

        let arrow = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        arrow.text = "→"
        arrow.fontSize = 34
        arrow.fontColor = .white
        arrow.verticalAlignmentMode = .center
        arrow.position = CGPoint(x: 0, y: 0)
        zone.addChild(arrow)
    }

    private func buildFire() {
        fireNode.position = CGPoint(x: 0, y: fireY)
        fireNode.zPosition = 1
        addChild(fireNode)

        let sectionXPositions: [CGFloat] = [35, 115, 195, 275, 355]
        for xPosition in sectionXPositions {
            let flame = SKSpriteNode(imageNamed: "pie_certification_flame")
            flame.size = CGSize(width: 112, height: 75)
            flame.anchorPoint = CGPoint(x: 0.5, y: 0)
            flame.position = CGPoint(x: xPosition, y: -36)
            flame.blendMode = .add
            fireNode.addChild(flame)
            flameNodes.append(flame)
            flameIntensities.append(0)
        }

        updateFire(deltaTime: 0)
    }

    private func buildHUD() {
        timerLabel.fontSize = 24
        timerLabel.fontColor = .white
        timerLabel.position = CGPoint(x: 65, y: 686)
        timerLabel.zPosition = 5
        addChild(timerLabel)

        scoreLabel.fontSize = 19
        scoreLabel.fontColor = .white
        scoreLabel.position = CGPoint(x: 195, y: 686)
        scoreLabel.zPosition = 5
        addChild(scoreLabel)

        piesLabel.fontSize = 17
        piesLabel.fontColor = .white
        piesLabel.position = CGPoint(x: 318, y: 686)
        piesLabel.zPosition = 5
        addChild(piesLabel)

        let meter = SKShapeNode(
            rectOf: CGSize(width: 286, height: 34),
            cornerRadius: 13
        )
        meter.fillColor = SKColor.white.withAlphaComponent(0.15)
        meter.strokeColor = SKColor.white.withAlphaComponent(0.80)
        meter.lineWidth = 3
        meter.position = CGPoint(x: size.width / 2, y: 635)
        meter.zPosition = 4
        addChild(meter)

        let perfectBand = SKShapeNode(
            rectOf: CGSize(
                width: 274 * (perfectRange.upperBound - perfectRange.lowerBound),
                height: 20
            ),
            cornerRadius: 5
        )
        perfectBand.fillColor = SKColor.green.withAlphaComponent(0.60)
        perfectBand.strokeColor = .clear
        perfectBand.position = CGPoint(
            x: 58 + 274 * perfectRange.lowerBound
                + 274 * (perfectRange.upperBound - perfectRange.lowerBound) / 2,
            y: 635
        )
        perfectBand.zPosition = 5
        addChild(perfectBand)

        cookingFill.fillColor = SKColor.orange
        cookingFill.strokeColor = .clear
        cookingFill.position = CGPoint(x: 58, y: 625)
        cookingFill.zPosition = 6
        addChild(cookingFill)

        stateLabel.fontSize = 15
        stateLabel.fontColor = .white
        stateLabel.position = CGPoint(x: size.width / 2, y: 600)
        stateLabel.zPosition = 5
        addChild(stateLabel)

        scorchLabel.fontSize = 13
        scorchLabel.fontColor = SKColor(
            red: 1.00,
            green: 0.47,
            blue: 0.16,
            alpha: 1
        )
        scorchLabel.position = CGPoint(x: size.width / 2, y: 575)
        scorchLabel.zPosition = 5
        addChild(scorchLabel)

        feedbackLabel.fontSize = 25
        feedbackLabel.fontColor = .white
        feedbackLabel.position = CGPoint(x: size.width / 2, y: 548)
        feedbackLabel.zPosition = 10
        addChild(feedbackLabel)

        updateHUD()
    }

    private func spawnPie() {
        guard !isAttemptFinished else {
            return
        }

        sparks.forEach { $0.removeFromParent() }
        sparks.removeAll()
        sparkWarningRemaining = nil
        timeUntilNextSpark = Double.random(in: 1.5...2.5)
        sparkHitCount = 0
        cookingProgress = 0
        let pie = SKNode()
        pie.position = CGPoint(x: size.width / 2, y: pieY)
        pie.zPosition = 3

        let rawSprite = SKSpriteNode(
            imageNamed: "pie_certification_pie_raw"
        )
        rawSprite.size = CGSize(width: 166, height: 55)
        rawSprite.position.y = -3
        rawSprite.zPosition = 3
        pie.addChild(rawSprite)
        rawPieSprite = rawSprite

        let bakedSprite = SKSpriteNode(
            imageNamed: "pie_certification_pie_peel"
        )
        bakedSprite.size = CGSize(width: 166, height: 55)
        bakedSprite.position.y = -3
        bakedSprite.zPosition = 4
        bakedSprite.alpha = 0
        pie.addChild(bakedSprite)
        bakedPieSprite = bakedSprite

        let burnedSprite = SKSpriteNode(
            imageNamed: "pie_certification_pie_burned"
        )
        burnedSprite.size = CGSize(width: 166, height: 55)
        burnedSprite.position.y = -3
        burnedSprite.zPosition = 5
        burnedSprite.alpha = 0
        pie.addChild(burnedSprite)
        burnedPieSprite = burnedSprite

        pieNode = pie
        addChild(pie)
        updateHUD()
    }

    private func updateFire(deltaTime: TimeInterval) {
        fireCycleElapsed += CGFloat(deltaTime)
        if fireCycleElapsed >= fireCycleDuration {
            fireCycleElapsed = 0

            let previousIndex = activeFlameIndex
            repeat {
                activeFlameIndex = Int.random(in: flameNodes.indices)
            } while activeFlameIndex == previousIndex

            fireCycleDuration = CGFloat.random(in: 0.90...1.65)
            firePeakIntensity = CGFloat.random(in: 0.58...1.0)
        }

        for index in flameNodes.indices {
            let flame = flameNodes[index]
            guard index == activeFlameIndex else {
                flameIntensities[index] = 0
                flame.alpha = 0
                continue
            }

            let cycleProgress = fireCycleElapsed / fireCycleDuration
            let growthWave = sin(.pi * cycleProgress)
            let flicker = sin(fireCycleElapsed * 19) * 0.04
            let minimumIntensity: CGFloat = 0.10
            let intensity = min(
                max(
                    minimumIntensity
                        + (firePeakIntensity - minimumIntensity) * growthWave
                        + flicker,
                    minimumIntensity
                ),
                firePeakIntensity
            )
            flameIntensities[index] = intensity
            flame.xScale = 0.92 + intensity * 0.13
            flame.yScale = 0.28 + intensity * 0.92
            flame.alpha = 0.38 + intensity * 0.62
        }
    }

    private func updatePieMovement(deltaTime: TimeInterval) {
        guard isDraggingPie, let pieNode else {
            return
        }

        let distance = pieTargetX - pieNode.position.x
        let maximumMovement = maximumPieSpeed * CGFloat(deltaTime)
        if abs(distance) <= maximumMovement {
            pieNode.position.x = pieTargetX
        } else {
            pieNode.position.x += maximumMovement * (distance < 0 ? -1 : 1)
        }
    }

    private func updateSparks(deltaTime: TimeInterval) {
        if let warningRemaining = sparkWarningRemaining {
            let updatedWarning = warningRemaining - deltaTime
            if updatedWarning <= 0 {
                launchPendingSpark()
                sparkWarningRemaining = nil
                timeUntilNextSpark = Double.random(in: 1.5...2.5)
            } else {
                sparkWarningRemaining = updatedWarning
            }
        } else {
            timeUntilNextSpark -= deltaTime
            if timeUntilNextSpark <= 0 {
                beginSparkWarning()
            }
        }

        for spark in sparks {
            spark.update(deltaTime: deltaTime)

            guard spark.isDescending,
                  let pieNode,
                  !spark.hasResolved else {
                continue
            }

            let horizontalDistance = abs(spark.position.x - pieNode.position.x)
            let verticalDistance = abs(spark.position.y - pieNode.position.y)
            if horizontalDistance <= 48 && verticalDistance <= 25 {
                spark.resolveHit()
                applySparkHit()
            }
        }

        sparks.removeAll { $0.parent == nil }
    }

    private func beginSparkWarning() {
        guard let pieNode,
              flameNodes.indices.contains(activeFlameIndex) else {
            timeUntilNextSpark = Double.random(in: 1.5...2.5)
            return
        }

        pendingSparkOriginX = flameNodes[activeFlameIndex].position.x
        pendingSparkTargetX = pieNode.position.x
        sparkWarningRemaining = 0.38

        let sourceFlame = flameNodes[activeFlameIndex]
        sourceFlame.removeAction(forKey: "spark-warning")
        sourceFlame.run(
            .sequence([
                .colorize(
                    with: .white,
                    colorBlendFactor: 0.85,
                    duration: 0.10
                ),
                .colorize(
                    withColorBlendFactor: 0,
                    duration: 0.28
                )
            ]),
            withKey: "spark-warning"
        )
    }

    private func launchPendingSpark() {
        let spark = PieSparkNode(
            start: CGPoint(x: pendingSparkOriginX, y: fireY + 10),
            target: CGPoint(x: pendingSparkTargetX, y: pieY),
            duration: 0.92
        )
        spark.zPosition = 2
        sparks.append(spark)
        addChild(spark)
    }

    private func applySparkHit() {
        guard let pieNode else {
            return
        }

        sparkHitCount += 1

        let scorch = SKShapeNode(
            ellipseOf: CGSize(width: 18, height: 9)
        )
        scorch.fillColor = SKColor(
            red: 0.10,
            green: 0.025,
            blue: 0.01,
            alpha: 0.82
        )
        scorch.strokeColor = SKColor.orange.withAlphaComponent(0.45)
        scorch.lineWidth = 2
        scorch.position = CGPoint(
            x: CGFloat.random(in: -45...18),
            y: CGFloat.random(in: 2...16)
        )
        scorch.zPosition = 10
        pieNode.addChild(scorch)

        feedbackLabel.text = sparkHitCount >= 3 ? "PIE SCORCHED!" : "SPARK HIT!"
        feedbackLabel.fontColor = .red
        feedbackLabel.alpha = 1
        feedbackLabel.removeAllActions()
        feedbackLabel.run(
            .sequence([
                .wait(forDuration: 0.7),
                .fadeOut(withDuration: 0.3)
            ])
        )

        updatePieAppearance()
        updateHUD()
    }

    private func updateCooking(deltaTime: TimeInterval) {
        guard let pieNode else {
            return
        }

        var localHeat: CGFloat = 0
        for index in flameNodes.indices {
            let distance = abs(pieNode.position.x - flameNodes[index].position.x)
            let proximity = max(0, 1 - distance / 48)
            let contribution = flameIntensities[index] * proximity * proximity
            localHeat = max(localHeat, contribution)
        }

        // Passive oven heat is intentionally very small. Meaningful cooking
        // comes from following whichever part of the fire bed is currently
        // strongest, and the quadratic falloff rewards close tracking.
        let heatRate = 0.002 + pow(localHeat, 1.35) * 0.22
        cookingProgress += CGFloat(deltaTime) * heatRate
        updatePieAppearance()
        updateHUD()
    }

    private func updatePieAppearance() {
        let bakedProgress = min(
            max(cookingProgress / perfectRange.lowerBound, 0),
            1
        )
        let cookingBurnedProgress = min(
            max(
                (cookingProgress - perfectRange.upperBound)
                    / (burnedThreshold - perfectRange.upperBound),
                0
            ),
            1
        )
        let burnedProgress = max(
            cookingBurnedProgress,
            sparkHitCount >= 3 ? 1 : 0
        )

        rawPieSprite?.alpha = 1 - bakedProgress
        bakedPieSprite?.alpha = bakedProgress * (1 - burnedProgress)
        burnedPieSprite?.alpha = burnedProgress
    }

    private func finishDragging() {
        guard isDraggingPie else {
            return
        }

        isDraggingPie = false
        pieNode?.setScale(1)

        if let pieNode, pieNode.position.x >= removalThresholdX {
            submitPie()
        }
    }

    private func submitPie() {
        guard let pieNode else {
            return
        }

        let result = result(for: cookingProgress)
        totalScore += result.points
        completedPies += 1
        if result == .perfect {
            perfectPies += 1
        }

        feedbackLabel.text = result.rawValue
        feedbackLabel.fontColor = result.color
        feedbackLabel.alpha = 1
        feedbackLabel.removeAllActions()
        feedbackLabel.run(
            .sequence([
                .wait(forDuration: 0.8),
                .fadeOut(withDuration: 0.3)
            ])
        )

        pieNode.removeFromParent()
        self.pieNode = nil
        rawPieSprite = nil
        bakedPieSprite = nil
        burnedPieSprite = nil
        updateHUD()

        run(
            .sequence([
                .wait(forDuration: 0.35),
                .run { [weak self] in
                    self?.spawnPie()
                }
            ])
        )
    }

    private func result(for progress: CGFloat) -> PieResult {
        if sparkHitCount >= 3 {
            return .burned
        }

        let adjustedProgress = progress + CGFloat(sparkHitCount) * 0.035
        if adjustedProgress < perfectRange.lowerBound {
            return .undercooked
        }
        if perfectRange.contains(adjustedProgress) {
            return .perfect
        }
        if adjustedProgress < burnedThreshold {
            return .overcooked
        }
        return .burned
    }

    private func updateTimer() {
        timerLabel.text = String(format: "0:%02d", max(0, Int(ceil(remainingTime))))
        timerLabel.fontColor = remainingTime <= 10 ? .red : .white
    }

    private func updateHUD() {
        updateTimer()
        scoreLabel.text = "SCORE \(totalScore)"
        piesLabel.text = "PIES \(completedPies)"
        scorchLabel.text = "SCORCHES \(sparkHitCount) / 3"

        let visibleProgress = min(cookingProgress, 1.12)
        let width = max(2, 274 * visibleProgress / 1.12)
        cookingFill.path = CGPath(
            roundedRect: CGRect(x: 0, y: 0, width: width, height: 20),
            cornerWidth: 7,
            cornerHeight: 7,
            transform: nil
        )
        cookingFill.fillColor = result(for: cookingProgress).color

        if cookingProgress < perfectRange.lowerBound {
            stateLabel.text = "UNDERCOOKED"
        } else if perfectRange.contains(cookingProgress) {
            stateLabel.text = "PERFECT — REMOVE NOW!"
        } else if cookingProgress < burnedThreshold {
            stateLabel.text = "OVERCOOKING — REMOVE!"
        } else {
            stateLabel.text = "BURNED"
        }
    }

    private func finishAttempt() {
        guard !isAttemptFinished else {
            return
        }

        isAttemptFinished = true
        isDraggingPie = false
        showResults()
    }

    private func showResults() {
        let overlay = SKShapeNode(
            rectOf: CGSize(width: 330, height: 270),
            cornerRadius: 26
        )
        overlay.fillColor = SKColor(
            red: 0.97,
            green: 0.78,
            blue: 0.40,
            alpha: 0.98
        )
        overlay.strokeColor = SKColor(
            red: 0.38,
            green: 0.15,
            blue: 0.04,
            alpha: 1
        )
        overlay.lineWidth = 7
        overlay.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.zPosition = 30
        addChild(overlay)

        addResultLabel(
            "OVEN SHIFT COMPLETE!",
            fontSize: 25,
            y: 78,
            to: overlay
        )
        addResultLabel(
            "SCORE  \(totalScore)",
            fontSize: 25,
            y: 28,
            to: overlay
        )
        addResultLabel(
            "\(perfectPies) perfect • \(completedPies) completed",
            fontSize: 16,
            y: -10,
            to: overlay
        )

        let restart = SKShapeNode(
            rectOf: CGSize(width: 178, height: 54),
            cornerRadius: 18
        )
        restart.name = "restart"
        restart.fillColor = SKColor(
            red: 0.50,
            green: 0.20,
            blue: 0.055,
            alpha: 1
        )
        restart.strokeColor = .white
        restart.lineWidth = 4
        restart.position = CGPoint(x: 0, y: -82)
        overlay.addChild(restart)

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.name = "restart"
        label.text = "CONTINUE"
        label.fontSize = 19
        label.fontColor = .white
        label.verticalAlignmentMode = .center
        restart.addChild(label)
    }

    private func addResultLabel(
        _ text: String,
        fontSize: CGFloat,
        y: CGFloat,
        to parent: SKNode
    ) {
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = text
        label.fontSize = fontSize
        label.fontColor = SKColor(
            red: 0.30,
            green: 0.10,
            blue: 0.025,
            alpha: 1
        )
        label.position = CGPoint(x: 0, y: y)
        parent.addChild(label)
    }

    private func isRestartNode(_ node: SKNode) -> Bool {
        var candidate: SKNode? = node
        while let current = candidate {
            if current.name == "restart" {
                return true
            }
            candidate = current.parent
        }
        return false
    }
}

private final class PieSparkNode: SKNode {
    private let start: CGPoint
    private let target: CGPoint
    private let duration: TimeInterval
    private var elapsed: TimeInterval = 0

    private(set) var isDescending = false
    private(set) var hasResolved = false

    init(
        start: CGPoint,
        target: CGPoint,
        duration: TimeInterval
    ) {
        self.start = start
        self.target = target
        self.duration = duration
        super.init()
        position = start

        let glow = SKShapeNode(circleOfRadius: 11)
        glow.fillColor = SKColor.orange.withAlphaComponent(0.24)
        glow.strokeColor = .clear
        glow.blendMode = .add
        addChild(glow)

        let core = SKShapeNode(circleOfRadius: 4)
        core.fillColor = SKColor(
            red: 1.00,
            green: 0.94,
            blue: 0.42,
            alpha: 1
        )
        core.strokeColor = SKColor.orange
        core.lineWidth = 2
        core.blendMode = .add
        addChild(core)

        for index in 1...3 {
            let trail = SKShapeNode(circleOfRadius: CGFloat(4 - index))
            trail.fillColor = SKColor.orange.withAlphaComponent(
                0.55 - CGFloat(index) * 0.12
            )
            trail.strokeColor = .clear
            trail.position = CGPoint(
                x: CGFloat(-index * 5),
                y: CGFloat(-index * 4)
            )
            trail.blendMode = .add
            addChild(trail)
        }
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(deltaTime: TimeInterval) {
        guard !hasResolved else {
            return
        }

        elapsed += deltaTime
        let progress = min(CGFloat(elapsed / duration), 1)
        let linearX = start.x + (target.x - start.x) * progress
        let linearY = start.y + (target.y - start.y) * progress
        let arcHeight = 155 * 4 * progress * (1 - progress)
        position = CGPoint(x: linearX, y: linearY + arcHeight)
        zRotation += CGFloat(deltaTime) * 7
        setScale(0.90 + 0.12 * sin(CGFloat(elapsed) * 24))

        if progress >= 0.5 && !isDescending {
            isDescending = true
            zPosition = 7
        }

        if progress >= 1 {
            hasResolved = true
            removeFromParent()
        }
    }

    func resolveHit() {
        guard !hasResolved else {
            return
        }

        hasResolved = true
        removeFromParent()
    }
}
