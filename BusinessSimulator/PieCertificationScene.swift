import SpriteKit

final class PieCertificationScene: SKScene {
    enum PieResult: String {
        case raw = "RAW"
        case good = "GOOD PIE!"
        case perfect = "PERFECT PIE!"
        case burned = "BURNED"

        var color: SKColor {
            switch self {
            case .perfect:
                return .green
            case .good:
                return .orange
            case .raw, .burned:
                return .red
            }
        }
    }

    struct Scoring {
        let perfectPiePoints: Int
        let goodPiePoints: Int
        let rawPiePoints: Int
        let burnedPiePoints: Int
        let sparkHitPoints: Int
        let goodRange: Range<CGFloat>
        let perfectRange: ClosedRange<CGFloat>
        let sparkHitsToBurn: Int

        func points(for result: PieResult, sparkHits: Int) -> Int {
            let resultPoints: Int
            switch result {
            case .perfect:
                resultPoints = perfectPiePoints
            case .good:
                resultPoints = goodPiePoints
            case .raw:
                resultPoints = rawPiePoints
            case .burned:
                resultPoints = burnedPiePoints
            }

            guard sparkHits < sparkHitsToBurn else {
                return resultPoints
            }
            return resultPoints + sparkHits * sparkHitPoints
        }
    }

    static let standardScoring = Scoring(
        perfectPiePoints: 10,
        goodPiePoints: 5,
        rawPiePoints: -5,
        burnedPiePoints: -5,
        sparkHitPoints: -1,
        goodRange: 0.68..<0.96,
        perfectRange: 0.78...0.86,
        sparkHitsToBurn: 3
    )
    private let scoring = standardScoring
    private let configuration: PieCertificationGameConfiguration
    private let pieY: CGFloat = 515
    private let pieRadius: CGFloat = 52
    private let fireY: CGFloat = 385
    private let maximumPieSpeed: CGFloat = 165
    private let removalThresholdX: CGFloat = 330
    private let onFinished: (Int) -> Void

    private let fireNode = SKNode()
    private let cookingFill = SKShapeNode()
    private let timerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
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
    private var perfectPies = 0
    private var goodPies = 0
    private var rawPies = 0
    private var burnedPies = 0
    private var penalizedSparkHits = 0
    private var isAttemptFinished = false

    init(
        size: CGSize,
        configuration: PieCertificationGameConfiguration,
        onFinished: @escaping (Int) -> Void = { _ in }
    ) {
        self.configuration = configuration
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
        updateTimerLabel()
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
        fireCycleDuration = CGFloat.random(
            in: configuration.fireCycleDurationRange
        )
        firePeakIntensity = CGFloat.random(in: 0.58...1.0)
        pieTargetX = size.width / 2
        sparks.removeAll()
        timeUntilNextSpark = Double.random(in: configuration.sparkIntervalRange)
        sparkWarningRemaining = nil
        pendingSparkOriginX = size.width / 2
        pendingSparkTargetX = size.width / 2
        sparkHitCount = 0
        isDraggingPie = false
        cookingProgress = 0
        remainingTime = configuration.attemptDuration
        lastUpdateTime = nil
        totalScore = 0
        perfectPies = 0
        goodPies = 0
        rawPies = 0
        burnedPies = 0
        penalizedSparkHits = 0
        isAttemptFinished = false
        fireNode.removeAllChildren()

        buildOven()
        buildFire()
        buildHUD()
        spawnPie()
    }

    private func buildOven() {
        PieCertificationSceneBuilder.addBackground(to: self)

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
        goal.text = "TARGET SCORE: \(configuration.targetScore)"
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

    }

    private func buildFire() {
        fireNode.position = CGPoint(x: 0, y: fireY)
        fireNode.zPosition = 1
        addChild(fireNode)

        flameNodes = PieCertificationSceneBuilder.addFlames(to: fireNode)
        flameIntensities = Array(repeating: 0, count: flameNodes.count)

        updateFire(deltaTime: 0)
    }

    private func buildHUD() {
        timerLabel.fontSize = 24
        timerLabel.fontColor = .white
        timerLabel.horizontalAlignmentMode = .left
        timerLabel.position = CGPoint(x: 48, y: 190)
        timerLabel.zPosition = 5
        addChild(timerLabel)

        scoreLabel.fontSize = 24
        scoreLabel.fontColor = .white
        scoreLabel.horizontalAlignmentMode = .right
        scoreLabel.position = CGPoint(x: size.width - 48, y: 190)
        scoreLabel.zPosition = 5
        addChild(scoreLabel)

        PieCertificationSceneBuilder.addCookingMeter(
            to: self,
            y: 635,
            scoring: scoring,
            fillNode: cookingFill
        )

        feedbackLabel.fontSize = 25
        feedbackLabel.fontColor = .white
        feedbackLabel.position = CGPoint(x: size.width / 2, y: 585)
        feedbackLabel.zPosition = 10
        addChild(feedbackLabel)

        updateTimerLabel()
        updateScoreLabel()
        updateCookingMeter(with: result(for: cookingProgress))
    }

    private func spawnPie() {
        guard !isAttemptFinished else {
            return
        }

        sparks.forEach { $0.removeFromParent() }
        sparks.removeAll()
        sparkWarningRemaining = nil
        timeUntilNextSpark = Double.random(in: configuration.sparkIntervalRange)
        sparkHitCount = 0
        cookingProgress = 0
        let pie = PieCertificationSceneBuilder.addPie(
            to: self,
            position: CGPoint(x: size.width / 2, y: pieY)
        )
        pieNode = pie.node
        rawPieSprite = pie.rawSprite
        bakedPieSprite = pie.bakedSprite
        burnedPieSprite = pie.burnedSprite
        updateCookingMeter(with: result(for: cookingProgress))
    }

    private func updateFire(deltaTime: TimeInterval) {
        fireCycleElapsed += CGFloat(deltaTime)
        if fireCycleElapsed >= fireCycleDuration {
            fireCycleElapsed = 0

            let previousIndex = activeFlameIndex
            repeat {
                activeFlameIndex = Int.random(in: flameNodes.indices)
            } while activeFlameIndex == previousIndex

            fireCycleDuration = CGFloat.random(
                in: configuration.fireCycleDurationRange
            )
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
                timeUntilNextSpark = Double.random(
                    in: configuration.sparkIntervalRange
                )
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
            timeUntilNextSpark = Double.random(
                in: configuration.sparkIntervalRange
            )
            return
        }

        pendingSparkOriginX = flameNodes[activeFlameIndex].position.x
        pendingSparkTargetX = pieNode.position.x
        sparkWarningRemaining = configuration.sparkWarningDuration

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
        PieCertificationSceneBuilder.addScorch(to: pieNode)

        feedbackLabel.text = sparkHitCount >= scoring.sparkHitsToBurn
            ? "PIE SCORCHED!"
            : "SPARK HIT!"
        feedbackLabel.fontColor = .red
        feedbackLabel.alpha = 1
        feedbackLabel.removeAllActions()
        feedbackLabel.run(
            .sequence([
                .wait(forDuration: 0.7),
                .fadeOut(withDuration: 0.3)
            ])
        )

        let currentResult = result(for: cookingProgress)
        updatePieAppearance()
        updateCookingMeter(with: currentResult)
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
        let currentResult = result(for: cookingProgress)
        updatePieAppearance()
        updateCookingMeter(with: currentResult)
    }

    private func updatePieAppearance() {
        PieCertificationSceneBuilder.updatePieAppearance(
            rawSprite: rawPieSprite,
            bakedSprite: bakedPieSprite,
            burnedSprite: burnedPieSprite,
            progress: cookingProgress,
            sparkHits: sparkHitCount,
            scoring: scoring
        )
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
        totalScore += scoring.points(
            for: result,
            sparkHits: sparkHitCount
        )
        if sparkHitCount < scoring.sparkHitsToBurn {
            penalizedSparkHits += sparkHitCount
        }
        switch result {
        case .perfect:
            perfectPies += 1
        case .good:
            goodPies += 1
        case .raw:
            rawPies += 1
        case .burned:
            burnedPies += 1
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
        updateScoreLabel()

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
        PieCertificationSceneBuilder.result(
            for: progress,
            sparkHits: sparkHitCount,
            scoring: scoring
        )
    }

    private func updateTimerLabel() {
        timerLabel.text = String(format: "0:%02d", max(0, Int(ceil(remainingTime))))
        timerLabel.fontColor = remainingTime <= 10 ? .red : .white
    }

    private func updateScoreLabel() {
        scoreLabel.text = "SCORE \(totalScore)"
    }

    private func updateCookingMeter(with result: PieResult) {
        PieCertificationSceneBuilder.updateCookingMeter(
            cookingFill,
            progress: cookingProgress,
            result: result
        )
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
            rectOf: CGSize(width: 330, height: 390),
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
            y: 154,
            to: overlay
        )
        addResultLabel(
            "SCORE  \(totalScore)",
            fontSize: 25,
            y: 112,
            to: overlay
        )

        let resultRows = [
            ("PERFECT PIES", perfectPies),
            ("GOOD PIES", goodPies),
            ("RAW PIES", rawPies),
            ("BURNED PIES", burnedPies),
            ("SPARK PENALTY*", penalizedSparkHits * scoring.sparkHitPoints)
        ]
        for (index, result) in resultRows.enumerated() {
            addResultLabel(
                "\(result.0):  \(result.1)",
                fontSize: 16,
                y: 72 - CGFloat(index * 31),
                to: overlay
            )
        }

        addResultLabel(
            "*Does not include spark hits to pies",
            fontSize: 10,
            y: -94,
            to: overlay
        )
        addResultLabel(
            "completely burnt out by 3 spark hits.",
            fontSize: 10,
            y: -109,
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
        restart.position = CGPoint(x: 0, y: -155)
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

/// A noninteractive scene that demonstrates Pie certification mechanics with
/// the same oven background and flame assets used by gameplay.
final class PieCertificationTutorialScene: SKScene {
    enum Presentation {
        case movingFlame
        case followFlame
        case cookingMeter
        case removePie
        case overcookPie
        case sparkHits
        case scorecard
    }

    private let presentation: Presentation
    private let fireNode = SKNode()
    private var flameNodes: [SKSpriteNode] = []
    private var pieNode: SKNode?
    private var pieNodes: PieCertificationSceneNodes?
    private let cookingFill = SKShapeNode()
    private var tutorialSparks: [PieSparkNode] = []
    private var tutorialSparkHits = 0
    private var lastUpdateTime: TimeInterval?

    init(size: CGSize, presentation: Presentation) {
        self.presentation = presentation
        super.init(size: size)
        scaleMode = .aspectFill
        backgroundColor = SKColor(
            red: 0.12,
            green: 0.035,
            blue: 0.02,
            alpha: 1
        )
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        removeAllChildren()
        PieCertificationSceneBuilder.addBackground(to: self)

        switch presentation {
        case .movingFlame:
            buildFire()
            startMovingFlameDemonstration(followsPie: false)

        case .followFlame:
            buildFire()
            pieNodes = PieCertificationSceneBuilder.addPie(
                to: self,
                position: CGPoint(x: size.width / 2, y: 515)
            )
            pieNode = pieNodes?.node
            startMovingFlameDemonstration(followsPie: true)

        case .cookingMeter:
            buildFollowingPieWithMeter()
            startAcceleratedCookingDemonstration(
                targetProgress: perfectCookingProgress,
                duration: 4.2,
                resultPause: 0.85,
                actionKey: "accelerated-cooking"
            )

        case .removePie:
            pieNodes = PieCertificationSceneBuilder.addPie(
                to: self,
                position: CGPoint(x: size.width / 2, y: 515)
            )
            pieNode = pieNodes?.node
            PieCertificationSceneBuilder.addCookingMeter(
                to: self,
                y: 635,
                scoring: PieCertificationScene.standardScoring,
                fillNode: cookingFill
            )
            showCompletedPie()
            startPieRemovalDemonstration()

        case .overcookPie:
            buildFollowingPieWithMeter()
            startAcceleratedCookingDemonstration(
                targetProgress: 1.06,
                duration: 5.2,
                resultPause: 2.0,
                actionKey: "accelerated-overcooking"
            )

        case .sparkHits:
            buildFire()
            pieNodes = PieCertificationSceneBuilder.addPie(
                to: self,
                position: CGPoint(x: size.width / 2, y: 515)
            )
            pieNode = pieNodes?.node
            showCompletedPie()
            startSparkHitDemonstration()

        case .scorecard:
            showScorecard()
        }
    }

    override func update(_ currentTime: TimeInterval) {
        guard let lastUpdateTime else {
            self.lastUpdateTime = currentTime
            return
        }
        let deltaTime = min(currentTime - lastUpdateTime, 0.05)
        self.lastUpdateTime = currentTime
        tutorialSparks.forEach { $0.update(deltaTime: deltaTime) }
        tutorialSparks.removeAll { $0.parent == nil }
    }

    private func buildFire() {
        fireNode.position = CGPoint(x: 0, y: 385)
        fireNode.zPosition = 1
        addChild(fireNode)
        flameNodes = PieCertificationSceneBuilder.addFlames(to: fireNode)
    }

    private func buildFollowingPieWithMeter() {
        buildFire()
        pieNodes = PieCertificationSceneBuilder.addPie(
            to: self,
            position: CGPoint(x: size.width / 2, y: 515)
        )
        pieNode = pieNodes?.node
        PieCertificationSceneBuilder.addCookingMeter(
            to: self,
            y: 635,
            scoring: PieCertificationScene.standardScoring,
            fillNode: cookingFill
        )
        startMovingFlameDemonstration(followsPie: true)
    }

    private func startMovingFlameDemonstration(followsPie: Bool) {
        let demonstrationOrder = [0, 3, 1, 4, 2]
        let actions = demonstrationOrder.flatMap { index in
            [
                SKAction.run { [weak self] in
                    self?.showFlame(at: index)
                    if followsPie {
                        self?.movePie(towardFlameAt: index)
                    }
                },
                SKAction.wait(forDuration: 1.35)
            ]
        }
        run(.repeatForever(.sequence(actions)))
    }

    private func showFlame(at index: Int) {
        guard flameNodes.indices.contains(index) else {
            return
        }

        for flame in flameNodes {
            flame.removeAllActions()
            flame.alpha = 0
            flame.xScale = 0.94
            flame.yScale = 0.25
        }

        let flame = flameNodes[index]
        flame.run(
            .sequence([
                .group([
                    .fadeAlpha(to: 1, duration: 0.34),
                    .scaleX(to: 1.04, duration: 0.34),
                    .scaleY(to: 1.14, duration: 0.34)
                ]),
                .wait(forDuration: 0.52),
                .group([
                    .fadeOut(withDuration: 0.38),
                    .scaleY(to: 0.25, duration: 0.38)
                ])
            ])
        )
    }

    private func movePie(towardFlameAt index: Int) {
        guard let pieNode, flameNodes.indices.contains(index) else {
            return
        }

        let targetX = min(
            max(flameNodes[index].position.x, 60),
            size.width - 60
        )
        pieNode.run(
            .sequence([
                .wait(forDuration: 0.16),
                .moveTo(x: targetX, duration: 0.62)
            ]),
            withKey: "follow-flame"
        )
    }

    private func startAcceleratedCookingDemonstration(
        targetProgress: CGFloat,
        duration: TimeInterval,
        resultPause: TimeInterval,
        actionKey: String
    ) {
        run(
            .repeatForever(
                .sequence([
                    .run { [weak self] in
                        self?.updateTutorialCooking(progress: 0)
                    },
                    .customAction(withDuration: duration) {
                        [weak self] _, elapsed in
                        let fraction = min(
                            CGFloat(elapsed / duration),
                            1
                        )
                        self?.updateTutorialCooking(
                            progress: targetProgress * fraction
                        )
                    },
                    .wait(forDuration: resultPause)
                ])
            ),
            withKey: actionKey
        )
    }

    private func updateTutorialCooking(progress: CGFloat) {
        guard let pieNodes else {
            return
        }
        let scoring = PieCertificationScene.standardScoring
        let result = PieCertificationSceneBuilder.result(
            for: progress,
            sparkHits: 0,
            scoring: scoring
        )
        PieCertificationSceneBuilder.updatePieAppearance(
            rawSprite: pieNodes.rawSprite,
            bakedSprite: pieNodes.bakedSprite,
            burnedSprite: pieNodes.burnedSprite,
            progress: progress,
            sparkHits: 0,
            scoring: scoring
        )
        PieCertificationSceneBuilder.updateCookingMeter(
            cookingFill,
            progress: progress,
            result: result
        )
    }

    private func showCompletedPie() {
        updateTutorialCooking(progress: perfectCookingProgress)
    }

    private var perfectCookingProgress: CGFloat {
        let range = PieCertificationScene.standardScoring.perfectRange
        return (range.lowerBound + range.upperBound) / 2
    }

    private func startPieRemovalDemonstration() {
        guard let pieNode else {
            return
        }

        pieNode.removeAllActions()
        pieNode.position = CGPoint(x: size.width / 2, y: 515)
        pieNode.setScale(1)
        pieNode.alpha = 1
        pieNode.run(
            .sequence([
                .wait(forDuration: 0.75),
                .moveTo(x: 350, duration: 1.20),
                .group([
                    .fadeOut(withDuration: 0.35),
                    .scale(to: 0.58, duration: 0.35)
                ]),
                .wait(forDuration: 0.70),
                .run { [weak self] in
                    self?.startPieRemovalDemonstration()
                }
            ])
        )
    }

    private func startSparkHitDemonstration() {
        let sparkOrigins = [1, 3, 2]
        var actions: [SKAction] = [
            .run { [weak self] in self?.resetSparkDemonstration() },
            .wait(forDuration: 0.55)
        ]

        for origin in sparkOrigins {
            actions.append(
                .run { [weak self] in
                    self?.launchTutorialSpark(fromFlameAt: origin)
                }
            )
            actions.append(.wait(forDuration: 0.95))
            actions.append(
                .run { [weak self] in self?.applyTutorialSparkHit() }
            )
            actions.append(.wait(forDuration: 0.38))
        }
        actions.append(.wait(forDuration: 2.0))
        run(.repeatForever(.sequence(actions)), withKey: "spark-hits")
    }

    private func resetSparkDemonstration() {
        tutorialSparks.forEach { $0.removeFromParent() }
        tutorialSparks.removeAll()
        tutorialSparkHits = 0
        pieNode?.children
            .filter { $0.name == "pie-scorch" }
            .forEach { $0.removeFromParent() }
        showCompletedPie()
    }

    private func launchTutorialSpark(fromFlameAt index: Int) {
        guard let pieNode, flameNodes.indices.contains(index) else {
            return
        }
        showFlame(at: index)
        let spark = PieSparkNode(
            start: CGPoint(
                x: flameNodes[index].position.x,
                y: 395
            ),
            target: pieNode.position,
            duration: 0.92
        )
        spark.zPosition = 2
        tutorialSparks.append(spark)
        addChild(spark)
    }

    private func applyTutorialSparkHit() {
        guard let pieNode, let pieNodes else {
            return
        }
        tutorialSparkHits += 1
        PieCertificationSceneBuilder.addScorch(to: pieNode)
        PieCertificationSceneBuilder.updatePieAppearance(
            rawSprite: pieNodes.rawSprite,
            bakedSprite: pieNodes.bakedSprite,
            burnedSprite: pieNodes.burnedSprite,
            progress: perfectCookingProgress,
            sparkHits: tutorialSparkHits,
            scoring: PieCertificationScene.standardScoring
        )
    }

    private func showScorecard() {
        let scoring = PieCertificationScene.standardScoring
        let scorecard = CertificationScorecardNode(
            rows: [
                .init(
                    title: "Perfect",
                    points: scoring.perfectPiePoints,
                    icon: scorecardPie(progress: perfectCookingProgress)
                ),
                .init(
                    title: "Well Cooked",
                    points: scoring.goodPiePoints,
                    icon: scorecardPie(progress: 0.70)
                ),
                .init(
                    title: "Raw",
                    points: scoring.rawPiePoints,
                    icon: scorecardPie(progress: 0)
                ),
                .init(
                    title: "Burnt",
                    points: scoring.burnedPiePoints,
                    icon: scorecardPie(progress: 1.06)
                ),
                .init(
                    title: "Spark Hit",
                    points: scoring.sparkHitPoints,
                    icon: scorecardSpark()
                )
            ],
            size: CGSize(width: 342, height: 440)
        )
        scorecard.position = CGPoint(x: size.width / 2, y: 510)
        scorecard.zPosition = 20
        addChild(scorecard)
    }

    private func scorecardPie(progress: CGFloat) -> SKNode {
        let container = SKNode()
        let pie = PieCertificationSceneBuilder.addPie(
            to: container,
            position: .zero
        )
        PieCertificationSceneBuilder.updatePieAppearance(
            rawSprite: pie.rawSprite,
            bakedSprite: pie.bakedSprite,
            burnedSprite: pie.burnedSprite,
            progress: progress,
            sparkHits: 0,
            scoring: PieCertificationScene.standardScoring
        )
        return container
    }

    private func scorecardSpark() -> SKNode {
        let container = SKNode()
        let spark = PieSparkNode(
            start: .zero,
            target: .zero,
            duration: 1
        )
        spark.setScale(2.1)
        container.addChild(spark)
        return container
    }
}

private struct PieCertificationSceneNodes {
    let node: SKNode
    let rawSprite: SKSpriteNode
    let bakedSprite: SKSpriteNode
    let burnedSprite: SKSpriteNode
}

private enum PieCertificationSceneBuilder {
    static func addBackground(to scene: SKScene) {
        let background = SKSpriteNode(
            imageNamed: "pie_certification_background"
        )
        background.position = CGPoint(
            x: scene.size.width / 2,
            y: scene.size.height / 2
        )
        if let textureSize = background.texture?.size() {
            let scale = max(
                scene.size.width / textureSize.width,
                scene.size.height / textureSize.height
            )
            background.size = CGSize(
                width: textureSize.width * scale,
                height: textureSize.height * scale
            )
        }
        background.zPosition = -20
        scene.addChild(background)
    }

    @discardableResult
    static func addFlames(to parent: SKNode) -> [SKSpriteNode] {
        [35, 115, 195, 275, 355].map { xPosition in
            let flame = SKSpriteNode(imageNamed: "pie_certification_flame")
            flame.size = CGSize(width: 112, height: 75)
            flame.anchorPoint = CGPoint(x: 0.5, y: 0)
            flame.position = CGPoint(x: CGFloat(xPosition), y: -36)
            flame.blendMode = .add
            flame.alpha = 0
            parent.addChild(flame)
            return flame
        }
    }

    @discardableResult
    static func addPie(
        to parent: SKNode,
        position: CGPoint
    ) -> PieCertificationSceneNodes {
        let pie = SKNode()
        pie.position = position
        pie.zPosition = 3

        let rawSprite = SKSpriteNode(
            imageNamed: "pie_certification_pie_raw"
        )
        rawSprite.size = CGSize(width: 166, height: 55)
        rawSprite.position.y = -3
        rawSprite.zPosition = 3
        pie.addChild(rawSprite)

        let bakedSprite = SKSpriteNode(
            imageNamed: "pie_certification_pie_peel"
        )
        bakedSprite.size = CGSize(width: 166, height: 55)
        bakedSprite.position.y = -3
        bakedSprite.zPosition = 4
        bakedSprite.alpha = 0
        pie.addChild(bakedSprite)

        let burnedSprite = SKSpriteNode(
            imageNamed: "pie_certification_pie_burned"
        )
        burnedSprite.size = CGSize(width: 166, height: 55)
        burnedSprite.position.y = -3
        burnedSprite.zPosition = 5
        burnedSprite.alpha = 0
        pie.addChild(burnedSprite)

        parent.addChild(pie)
        return PieCertificationSceneNodes(
            node: pie,
            rawSprite: rawSprite,
            bakedSprite: bakedSprite,
            burnedSprite: burnedSprite
        )
    }

    static func addCookingMeter(
        to scene: SKScene,
        y: CGFloat,
        scoring: PieCertificationScene.Scoring,
        fillNode: SKShapeNode
    ) {
        let meter = SKShapeNode(
            rectOf: CGSize(width: 286, height: 34),
            cornerRadius: 13
        )
        meter.fillColor = SKColor.white.withAlphaComponent(0.15)
        meter.strokeColor = SKColor.white.withAlphaComponent(0.80)
        meter.lineWidth = 3
        meter.position = CGPoint(x: scene.size.width / 2, y: y)
        meter.zPosition = 4
        scene.addChild(meter)

        let perfectWidth = 274 * (
            scoring.perfectRange.upperBound
                - scoring.perfectRange.lowerBound
        )
        let perfectBand = SKShapeNode(
            rectOf: CGSize(width: perfectWidth, height: 20),
            cornerRadius: 5
        )
        perfectBand.fillColor = SKColor.green.withAlphaComponent(0.60)
        perfectBand.strokeColor = .clear
        perfectBand.position = CGPoint(
            x: 58 + 274 * scoring.perfectRange.lowerBound
                + perfectWidth / 2,
            y: y
        )
        perfectBand.zPosition = 5
        scene.addChild(perfectBand)

        fillNode.fillColor = .orange
        fillNode.strokeColor = .clear
        fillNode.position = CGPoint(x: 58, y: y - 10)
        fillNode.zPosition = 6
        scene.addChild(fillNode)
    }

    static func result(
        for progress: CGFloat,
        sparkHits: Int,
        scoring: PieCertificationScene.Scoring
    ) -> PieCertificationScene.PieResult {
        if sparkHits >= scoring.sparkHitsToBurn {
            return .burned
        }
        if scoring.perfectRange.contains(progress) {
            return .perfect
        }
        if scoring.goodRange.contains(progress) {
            return .good
        }
        return progress < scoring.goodRange.lowerBound ? .raw : .burned
    }

    static func updatePieAppearance(
        rawSprite: SKSpriteNode?,
        bakedSprite: SKSpriteNode?,
        burnedSprite: SKSpriteNode?,
        progress: CGFloat,
        sparkHits: Int,
        scoring: PieCertificationScene.Scoring
    ) {
        let bakedProgress = min(
            max(progress / scoring.perfectRange.lowerBound, 0),
            1
        )
        let cookingBurnedProgress = min(
            max(
                (progress - scoring.perfectRange.upperBound)
                    / (
                        scoring.goodRange.upperBound
                            - scoring.perfectRange.upperBound
                    ),
                0
            ),
            1
        )
        let burnedProgress = max(
            cookingBurnedProgress,
            sparkHits >= scoring.sparkHitsToBurn ? 1 : 0
        )
        rawSprite?.alpha = 1 - bakedProgress
        bakedSprite?.alpha = bakedProgress * (1 - burnedProgress)
        burnedSprite?.alpha = burnedProgress
    }

    static func updateCookingMeter(
        _ fillNode: SKShapeNode,
        progress: CGFloat,
        result: PieCertificationScene.PieResult
    ) {
        let visibleProgress = min(progress, 1.12)
        let width = max(2, 274 * visibleProgress / 1.12)
        fillNode.path = CGPath(
            roundedRect: CGRect(x: 0, y: 0, width: width, height: 20),
            cornerWidth: 7,
            cornerHeight: 7,
            transform: nil
        )
        fillNode.fillColor = result.color
    }

    static func addScorch(to pieNode: SKNode) {
        let scorch = SKShapeNode(
            ellipseOf: CGSize(width: 18, height: 9)
        )
        scorch.name = "pie-scorch"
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
