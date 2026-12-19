import SpriteKit

final class SmoothieCertificationScene: SKScene {
    fileprivate enum Flavor: String, CaseIterable, Hashable {
        case strawberry
        case mango
        case blueberry

        var title: String {
            rawValue.capitalized
        }

        var emoji: String {
            switch self {
            case .strawberry:
                return "🍓"
            case .mango:
                return "🥭"
            case .blueberry:
                return "🫐"
            }
        }

        var color: SKColor {
            switch self {
            case .strawberry:
                return SKColor(red: 0.93, green: 0.20, blue: 0.35, alpha: 1)
            case .mango:
                return SKColor(red: 1.00, green: 0.62, blue: 0.08, alpha: 1)
            case .blueberry:
                return SKColor(red: 0.26, green: 0.25, blue: 0.72, alpha: 1)
            }
        }

        var buttonName: String {
            "flavor-\(rawValue)"
        }
    }

    struct Scoring {
        let perfectPourPoints: Int
        let goodPourPoints: Int
        let badPourPoints: Int
        let wrongFlavorPoints: Int
        let spillPoints: Int
        let perfectFillTolerance: CGFloat
        let goodFillTolerance: CGFloat
    }

    private let attemptDuration: TimeInterval = 45
    private let conveyorY: CGFloat = 272
    private let cupSize = CGSize(width: 70, height: 88)
    private let cupSpacing: CGFloat = 220
    private let targetFill: CGFloat = 0.80
    private let flowRate: CGFloat = 1.25
    private let pourCaptureWidthRatio: CGFloat = 0.58
    static let standardScoring = Scoring(
        perfectPourPoints: 10,
        goodPourPoints: 5,
        badPourPoints: -5,
        wrongFlavorPoints: -3,
        spillPoints: -1,
        perfectFillTolerance: 0.05,
        goodFillTolerance: 0.15
    )
    private let scoring = standardScoring
    private let configuration: SmoothieCertificationGameConfiguration
    private let onFinished: (Int) -> Void
    private let spoutBottomY: CGFloat = 421
    private let conveyorSurfaceY: CGFloat = 292

    private var spawnInterval: TimeInterval {
        TimeInterval(cupSpacing / configuration.conveyorSpeed)
    }

    private var flavorButtons: [Flavor: SKShapeNode] = [:]
    private var cups: [SmoothieCupNode] = []
    private var selectedFlavors: Set<Flavor> = []
    private var activePourFlavors: Set<Flavor> = []
    private var isPouring = false
    private var pourControl: SKShapeNode?
    private var streamNode: SKShapeNode?
    private var activePuddle: SpillPuddleNode?
    private var shouldReplaceSelectionOnNextFlavorTap = false
    private var lastUpdateTime: TimeInterval?
    private var timeSinceSpawn: TimeInterval = 0
    private var remainingTime: TimeInterval = 0
    private var isAttemptFinished = false
    private var completedCupCount = 0
    private var cupScore = 0
    private var perfectPourCount = 0
    private var goodPourCount = 0
    private var badPourCount = 0
    private var wrongFlavorCount = 0
    private var spillCount = 0

    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let feedbackLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let timerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")

    init(
        size: CGSize,
        configuration: SmoothieCertificationGameConfiguration,
        onFinished: @escaping (Int) -> Void = { _ in }
    ) {
        self.configuration = configuration
        self.onFinished = onFinished
        super.init(size: size)
        scaleMode = .aspectFill
        backgroundColor = SKColor(
            red: 0.08,
            green: 0.16,
            blue: 0.22,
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

    private func resetAttempt() {
        removeAllChildren()
        flavorButtons.removeAll()
        cups.removeAll()
        selectedFlavors.removeAll()
        activePourFlavors.removeAll()
        isPouring = false
        pourControl = nil
        streamNode = nil
        activePuddle = nil
        shouldReplaceSelectionOnNextFlavorTap = false
        lastUpdateTime = nil
        timeSinceSpawn = 0
        remainingTime = attemptDuration
        isAttemptFinished = false
        completedCupCount = 0
        cupScore = 0
        perfectPourCount = 0
        goodPourCount = 0
        badPourCount = 0
        wrongFlavorCount = 0
        spillCount = 0

        buildBackground()
        buildMachine()
        buildHUD()
        spawnCup()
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

        if remainingTime == 0 {
            finishAttempt()
            return
        }

        timeSinceSpawn += deltaTime

        if timeSinceSpawn >= spawnInterval {
            timeSinceSpawn = 0
            spawnCup()
        }

        updateCups(deltaTime: deltaTime)
        updatePour(deltaTime: deltaTime)
    }

    override func touchesBegan(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        guard let touch = touches.first else {
            return
        }

        let location = touch.location(in: self)

        if isAttemptFinished {
            if nodes(at: location).contains(where: isRestartNode) {
                onFinished(finalScore())
            }
            return
        }

        if let flavor = flavor(at: location) {
            toggleFlavor(flavor)
            return
        }

        if isPourControl(at: location) {
            beginPouring()
        }
    }

    override func touchesMoved(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        // Selection is intentionally tap-based. Moving a held touch must not
        // change the recipe while the pour lever is active.
    }

    override func touchesEnded(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        stopPouring()
    }

    override func touchesCancelled(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        stopPouring()
    }

    private func buildBackground() {
        SmoothieCertificationSceneBuilder.addBackground(to: self)
    }

    private func buildMachine() {
        let title = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        title.text = "SMOOTHIE CERTIFICATION"
        title.fontSize = 22
        title.fontColor = SKColor(
            red: 0.20,
            green: 0.10,
            blue: 0.05,
            alpha: 1
        )
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: size.width / 2, y: size.height - 62)
        title.zPosition = 3
        addChild(title)

        let instruction = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        instruction.text = "SELECT FLAVORS • HOLD LEVER TO POUR"
        instruction.fontSize = 13
        instruction.fontColor = SKColor.darkGray
        instruction.position = CGPoint(x: size.width / 2, y: 500)
        instruction.zPosition = 3
        addChild(instruction)

        let buttonY: CGFloat = 575
        flavorButtons = SmoothieCertificationSceneBuilder.addFlavorButtons(
            to: self,
            y: buttonY
        )

        pourControl = SmoothieCertificationSceneBuilder.addPourControl(
            to: self,
            y: 454
        )
        updateFlavorSelectionAppearance()
    }

    private func buildHUD() {
        timerLabel.text = "TIME \(Int(ceil(remainingTime)))"
        timerLabel.fontSize = 18
        timerLabel.fontColor = SKColor(
            red: 0.20,
            green: 0.10,
            blue: 0.05,
            alpha: 1
        )
        timerLabel.horizontalAlignmentMode = .left
        timerLabel.verticalAlignmentMode = .center
        timerLabel.position = CGPoint(x: 28, y: 125)
        timerLabel.zPosition = 10
        addChild(timerLabel)

        scoreLabel.text = "SCORE 0"
        scoreLabel.fontSize = 18
        scoreLabel.fontColor = SKColor(
            red: 0.04,
            green: 0.34,
            blue: 0.31,
            alpha: 1
        )
        scoreLabel.horizontalAlignmentMode = .right
        scoreLabel.verticalAlignmentMode = .center
        scoreLabel.position = CGPoint(x: size.width - 28, y: 125)
        scoreLabel.zPosition = 10
        addChild(scoreLabel)

        feedbackLabel.text = ""
        feedbackLabel.fontSize = 19
        feedbackLabel.fontColor = .white
        feedbackLabel.horizontalAlignmentMode = .center
        feedbackLabel.position = CGPoint(x: size.width / 2, y: 207)
        feedbackLabel.zPosition = 10
        addChild(feedbackLabel)
    }

    private func spawnCup() {
        let recipe = randomRecipe()
        let recipeTitle = Flavor.allCases
            .filter(recipe.contains)
            .map(\.emoji)
            .joined(separator: " + ")
        let cup = SmoothieCupNode(
            requiredFlavorNames: Set(recipe.map(\.rawValue)),
            requiredFlavorTitle: recipeTitle,
            requiredFlavorColor:
                SmoothieCertificationSceneBuilder.blendedColor(for: recipe),
            size: cupSize,
            targetFill: targetFill
        )
        cup.position = CGPoint(x: -cupSize.width, y: conveyorY + 61)
        cup.zPosition = 5
        cups.append(cup)
        addChild(cup)
    }

    private func randomRecipe() -> Set<Flavor> {
        let flavorCount = Double.random(in: 0..<1)
            < configuration.twoFlavorProbability ? 2 : 1
        return Set(Flavor.allCases.shuffled().prefix(flavorCount))
    }

    private func updateCups(deltaTime: TimeInterval) {
        var completedCups: [SmoothieCupNode] = []

        for cup in cups {
            cup.position.x += configuration.conveyorSpeed * CGFloat(deltaTime)

            if cup.position.x > size.width + cupSize.width {
                completedCups.append(cup)
            }
        }

        for cup in completedCups {
            score(cup)
            cup.removeFromParent()
            cups.removeAll { $0 === cup }
        }
    }

    private func updatePour(deltaTime: TimeInterval) {
        guard isPouring, !activePourFlavors.isEmpty else {
            return
        }

        let nozzleX = spoutX
        let amount = flowRate * CGFloat(deltaTime)
        let pourColor = SmoothieCertificationSceneBuilder.blendedColor(
            for: activePourFlavors
        )
        let pourKey = activePourFlavors
            .map(\.rawValue)
            .sorted()
            .joined(separator: "+")
        let receivingCup = cups.min {
            abs($0.position.x - nozzleX) < abs($1.position.x - nozzleX)
        }.flatMap { cup in
            abs(cup.position.x - nozzleX)
                <= cupSize.width * pourCaptureWidthRatio
                ? cup
                : nil
        }

        guard let receivingCup else {
            updateStream(endY: conveyorSurfaceY)
            growPuddle(
                flavorKey: pourKey,
                color: pourColor,
                x: nozzleX,
                amount: amount
            )
            updateScoreLabel()
            return
        }

        updateStream(endY: receivingCup.position.y + cupSize.height / 2)

        let overflow = receivingCup.pour(
            amount: amount,
            flavorNames: Set(activePourFlavors.map(\.rawValue)),
            color: pourColor
        )
        if overflow > 0 {
            growPuddle(
                flavorKey: pourKey,
                color: pourColor,
                x: receivingCup.position.x,
                amount: overflow
            )
        } else {
            finishActivePuddle()
        }
        updateScoreLabel()
    }

    private func toggleFlavor(_ flavor: Flavor) {
        guard !isPouring else {
            return
        }

        if shouldReplaceSelectionOnNextFlavorTap {
            selectedFlavors.removeAll()
            shouldReplaceSelectionOnNextFlavorTap = false
        }

        if selectedFlavors.contains(flavor) {
            selectedFlavors.remove(flavor)
        } else {
            selectedFlavors.insert(flavor)
        }
        updateFlavorSelectionAppearance()
    }

    private func beginPouring() {
        guard !selectedFlavors.isEmpty, !isPouring else {
            return
        }

        isPouring = true
        activePourFlavors = selectedFlavors
        shouldReplaceSelectionOnNextFlavorTap = true
        pourControl?.setScale(0.92)
        pourControl?.alpha = 1

        streamNode?.removeFromParent()
        streamNode = nil
        updateStream(endY: conveyorSurfaceY)
    }

    private func stopPouring() {
        guard isPouring else {
            return
        }

        isPouring = false
        activePourFlavors.removeAll()
        streamNode?.removeFromParent()
        streamNode = nil
        finishActivePuddle()
        pourControl?.setScale(1)
        updateFlavorSelectionAppearance()
    }

    private func updateStream(endY: CGFloat) {
        guard isPouring, !activePourFlavors.isEmpty else {
            return
        }

        let pourColor = SmoothieCertificationSceneBuilder.blendedColor(
            for: activePourFlavors
        )
        let stream = SmoothieCertificationSceneBuilder.configureStream(
            streamNode,
            endY: endY,
            color: pourColor,
            spoutX: spoutX,
            spoutBottomY: spoutBottomY
        )

        if stream.parent == nil {
            streamNode = stream
            addChild(stream)
        }
    }

    private func growPuddle(
        flavorKey: String,
        color: SKColor,
        x: CGFloat,
        amount: CGFloat
    ) {
        if activePuddle == nil || activePuddle?.flavorName != flavorKey {
            finishActivePuddle()
            spillCount += 1
            showFeedback("SPILL", color: .red)
            updateScoreLabel()
            let puddle = SpillPuddleNode(
                flavorName: flavorKey,
                color: color
            )
            puddle.position = CGPoint(x: x, y: conveyorSurfaceY - 5)
            puddle.zPosition = 4
            activePuddle = puddle
            addChild(puddle)
        }

        activePuddle?.position.x += (x - (activePuddle?.position.x ?? x)) * 0.12
        activePuddle?.add(amount: amount)
    }

    private func finishActivePuddle() {
        activePuddle?.finish()
        activePuddle = nil
    }

    private var spoutX: CGFloat {
        size.width / 2
    }

    private func updateFlavorSelectionAppearance() {
        SmoothieCertificationSceneBuilder.updateFlavorButtons(
            flavorButtons,
            selectedFlavors: selectedFlavors,
            isPouring: isPouring
        )

        pourControl?.alpha = selectedFlavors.isEmpty ? 0.52 : 1
    }

    private func isPourControl(at point: CGPoint) -> Bool {
        for node in nodes(at: point) {
            var candidate: SKNode? = node
            while let current = candidate {
                if current.name == "pour-control" {
                    return true
                }
                candidate = current.parent
            }
        }
        return false
    }

    private func flavor(at point: CGPoint) -> Flavor? {
        for node in nodes(at: point) {
            var candidate: SKNode? = node

            while let current = candidate {
                if let name = current.name,
                   name.hasPrefix("flavor-"),
                   let flavor = Flavor(
                       rawValue: String(name.dropFirst("flavor-".count))
                   ) {
                    return flavor
                }
                candidate = current.parent
            }
        }

        return nil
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

    private func updateTimerLabel() {
        timerLabel.text = "TIME \(max(0, Int(ceil(remainingTime))))"
        timerLabel.fontColor = remainingTime <= 10
            ? .red
            : SKColor(red: 0.20, green: 0.10, blue: 0.05, alpha: 1)
    }

    private func finishAttempt() {
        guard !isAttemptFinished else {
            return
        }

        isAttemptFinished = true
        stopPouring()

        for cup in cups {
            score(cup)
            cup.removeFromParent()
        }
        cups.removeAll()
        updateScoreLabel()
        showResults()
    }

    private func showResults() {
        let overlay = SKShapeNode(
            rectOf: CGSize(width: 330, height: 390),
            cornerRadius: 26
        )
        overlay.fillColor = SKColor(
            red: 1.00,
            green: 0.93,
            blue: 0.76,
            alpha: 0.98
        )
        overlay.strokeColor = SKColor(
            red: 0.36,
            green: 0.18,
            blue: 0.06,
            alpha: 1
        )
        overlay.lineWidth = 6
        overlay.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.zPosition = 30
        addChild(overlay)

        let heading = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        heading.text = "TIME!"
        heading.fontSize = 34
        heading.fontColor = SKColor(red: 0.04, green: 0.42, blue: 0.38, alpha: 1)
        heading.position = CGPoint(x: 0, y: 154)
        overlay.addChild(heading)

        let score = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        score.text = "FINAL SCORE  \(finalScore())"
        score.fontSize = 24
        score.fontColor = SKColor(red: 0.28, green: 0.13, blue: 0.05, alpha: 1)
        score.position = CGPoint(x: 0, y: 112)
        overlay.addChild(score)

        let resultRows = [
            ("PERFECT POURS", perfectPourCount),
            ("GOOD POURS", goodPourCount),
            ("MODERATE POURS", badPourCount),
            ("WRONG FLAVORS", wrongFlavorCount),
            ("SPILLS", spillCount)
        ]

        for (index, result) in resultRows.enumerated() {
            let detail = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
            detail.text = "\(result.0):  \(result.1)"
            detail.fontSize = 17
            detail.fontColor = .darkGray
            detail.position = CGPoint(x: 0, y: 72 - CGFloat(index * 31))
            overlay.addChild(detail)
        }

        let restart = SKShapeNode(
            rectOf: CGSize(width: 178, height: 54),
            cornerRadius: 18
        )
        restart.name = "restart"
        restart.fillColor = SKColor(red: 0.17, green: 0.64, blue: 0.34, alpha: 1)
        restart.strokeColor = .white
        restart.lineWidth = 4
        restart.position = CGPoint(x: 0, y: -155)
        overlay.addChild(restart)

        let restartLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        restartLabel.name = "restart"
        restartLabel.text = "CONTINUE"
        restartLabel.fontSize = 19
        restartLabel.fontColor = .white
        restartLabel.verticalAlignmentMode = .center
        restart.addChild(restartLabel)
    }

    private func finalScore() -> Int {
        cupScore + spillCount * scoring.spillPoints
    }

    private func score(_ cup: SmoothieCupNode) {
        completedCupCount += 1

        let totalPoured = cup.correctFlavorAmount + cup.wrongFlavorAmount
        let hasCorrectRecipe = totalPoured > 0
            && cup.correctFlavorAmount > 0
            && cup.wrongFlavorAmount == 0
        let fillError = abs(cup.fillAmount - targetFill)
        let message: String
        let color: SKColor
        let points: Int

        if totalPoured == 0 {
            points = scoring.badPourPoints
            badPourCount += 1
            message = "MODERATE POUR"
            color = .red
        } else if !hasCorrectRecipe {
            points = scoring.wrongFlavorPoints
            wrongFlavorCount += 1
            message = "WRONG FLAVOR"
            color = .red
        } else if fillError <= scoring.perfectFillTolerance {
            points = scoring.perfectPourPoints
            perfectPourCount += 1
            message = "PERFECT POUR!"
            color = .green
        } else if fillError <= scoring.goodFillTolerance {
            points = scoring.goodPourPoints
            goodPourCount += 1
            message = "GOOD POUR!"
            color = .green
        } else {
            points = scoring.badPourPoints
            badPourCount += 1
            message = cup.fillAmount < targetFill
                ? "MODERATE • UNDERFILLED"
                : "MODERATE • OVERFILLED"
            color = .orange
        }
        cupScore += points

        showFeedback(message, color: color)
        updateScoreLabel()
    }

    private func showFeedback(_ message: String, color: SKColor) {
        feedbackLabel.text = message
        feedbackLabel.fontColor = color
        feedbackLabel.removeAllActions()
        feedbackLabel.alpha = 1
        feedbackLabel.run(
            .sequence([
                .wait(forDuration: 1.2),
                .fadeOut(withDuration: 0.35)
            ])
        )
    }

    private func updateScoreLabel() {
        scoreLabel.text = "SCORE \(finalScore())"
    }
}

/// A noninteractive scene that demonstrates Smoothie certification mechanics
/// with the same background and cup nodes used by gameplay.
final class SmoothieCertificationTutorialScene: SKScene {
    enum Presentation {
        case observeRecipe
        case selectFlavors
        case perfectPour
        case scorecard
    }

    private let presentation: Presentation
    private let cupSize = CGSize(width: 70, height: 88)
    private let conveyorY: CGFloat = 272
    private var flavorButtons: [
        SmoothieCertificationScene.Flavor: SKShapeNode
    ] = [:]
    private var selectedFlavors: Set<SmoothieCertificationScene.Flavor> = []
    private var pourControl: SKShapeNode?
    private var streamNode: SKShapeNode?

    init(size: CGSize, presentation: Presentation) {
        self.presentation = presentation
        super.init(size: size)
        scaleMode = .aspectFill
        backgroundColor = SKColor(
            red: 0.08,
            green: 0.16,
            blue: 0.22,
            alpha: 1
        )
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        removeAllChildren()
        SmoothieCertificationSceneBuilder.addBackground(to: self)

        switch presentation {
        case .observeRecipe:
            flavorButtons = SmoothieCertificationSceneBuilder.addFlavorButtons(
                to: self,
                y: 575
            )
            showRecipeCup()

        case .selectFlavors:
            flavorButtons = SmoothieCertificationSceneBuilder.addFlavorButtons(
                to: self,
                y: 575
            )
            showRecipeCup(demonstratesFlavorSelection: true)

        case .perfectPour:
            flavorButtons = SmoothieCertificationSceneBuilder.addFlavorButtons(
                to: self,
                y: 575
            )
            selectedFlavors = [.strawberry, .mango]
            SmoothieCertificationSceneBuilder.updateFlavorButtons(
                flavorButtons,
                selectedFlavors: selectedFlavors,
                isPouring: false
            )
            pourControl = SmoothieCertificationSceneBuilder.addPourControl(
                to: self,
                y: 454
            )
            showPerfectPourCup()

        case .scorecard:
            showScorecard()
        }
    }

    private func showRecipeCup(
        demonstratesFlavorSelection: Bool = false
    ) {
        selectedFlavors.removeAll()
        SmoothieCertificationSceneBuilder.updateFlavorButtons(
            flavorButtons,
            selectedFlavors: selectedFlavors,
            isPouring: false
        )

        let recipe: Set<SmoothieCertificationScene.Flavor> = [
            .strawberry,
            .mango
        ]
        let cup = makeCup(recipe: recipe)
        cup.position = CGPoint(x: -cupSize.width, y: conveyorY + 61)
        cup.zPosition = 5
        addChild(cup)
        cup.emphasizeRecipe()

        if demonstratesFlavorSelection {
            run(
                .sequence([
                    .wait(forDuration: 1.25),
                    .run { [weak self] in
                        self?.selectFlavor(.strawberry)
                    },
                    .wait(forDuration: 0.75),
                    .run { [weak self] in
                        self?.selectFlavor(.mango)
                    }
                ])
            )
        }

        cup.run(
            .sequence([
                .moveTo(
                    x: size.width + cupSize.width,
                    duration: 7.5
                ),
                .run { [weak self] in
                    cup.removeFromParent()
                    self?.run(
                        .sequence([
                            .wait(forDuration: 0.45),
                            .run { [weak self] in
                                self?.showRecipeCup(
                                    demonstratesFlavorSelection:
                                        demonstratesFlavorSelection
                                )
                            }
                        ])
                    )
                }
            ])
        )
    }

    private func selectFlavor(
        _ flavor: SmoothieCertificationScene.Flavor
    ) {
        guard let button = flavorButtons[flavor] else {
            return
        }

        button.removeAllActions()
        button.run(
            .sequence([
                .scale(to: 1.12, duration: 0.16),
                .run { [weak self] in
                    guard let self else { return }
                    selectedFlavors.insert(flavor)
                    SmoothieCertificationSceneBuilder.updateFlavorButtons(
                        flavorButtons,
                        selectedFlavors: selectedFlavors,
                        isPouring: false
                    )
                },
                .scale(to: 0.95, duration: 0.16)
            ])
        )
    }

    private func showPerfectPourCup() {
        streamNode?.removeFromParent()
        streamNode = nil
        pourControl?.setScale(1)

        let recipe: Set<SmoothieCertificationScene.Flavor> = [
            .strawberry,
            .mango
        ]
        let cup = makeCup(recipe: recipe)
        cup.position = CGPoint(x: -cupSize.width, y: conveyorY + 61)
        cup.zPosition = 5
        addChild(cup)

        let travelDuration: TimeInterval = 7.5
        cup.run(
            .sequence([
                .moveTo(
                    x: size.width + cupSize.width,
                    duration: travelDuration
                ),
                .run { [weak self] in
                    cup.removeFromParent()
                    self?.run(
                        .sequence([
                            .wait(forDuration: 0.45),
                            .run { [weak self] in
                                self?.showPerfectPourCup()
                            }
                        ])
                    )
                }
            ])
        )

        run(
            .sequence([
                .wait(forDuration: 3.43),
                .run { [weak self] in
                    self?.beginPerfectPour(into: cup, recipe: recipe)
                }
            ])
        )
    }

    private func beginPerfectPour(
        into cup: SmoothieCupNode,
        recipe: Set<SmoothieCertificationScene.Flavor>
    ) {
        let pourColor = SmoothieCertificationSceneBuilder.blendedColor(
            for: recipe
        )
        pourControl?.run(.scale(to: 0.92, duration: 0.10))
        let stream = SmoothieCertificationSceneBuilder.configureStream(
            nil,
            endY: cup.position.y + cupSize.height / 2,
            color: pourColor,
            spoutX: size.width / 2,
            spoutBottomY: 421
        )
        streamNode = stream
        addChild(stream)

        var previousElapsed: CGFloat = 0
        cup.run(
            .sequence([
                .customAction(withDuration: 0.64) { _, elapsed in
                    let delta = max(0, elapsed - previousElapsed)
                    previousElapsed = elapsed
                    _ = cup.pour(
                        amount: 1.25 * delta,
                        flavorNames: Set(recipe.map(\.rawValue)),
                        color: pourColor
                    )
                },
                .run { [weak self] in
                    let remainingFill = max(0, 0.80 - cup.fillAmount)
                    if remainingFill > 0 {
                        _ = cup.pour(
                            amount: remainingFill,
                            flavorNames: Set(recipe.map(\.rawValue)),
                            color: pourColor
                        )
                    }
                    self?.streamNode?.removeFromParent()
                    self?.streamNode = nil
                    self?.pourControl?.run(
                        .scale(to: 1, duration: 0.10)
                    )
                }
            ])
        )
    }

    private func makeCup(
        recipe: Set<SmoothieCertificationScene.Flavor>
    ) -> SmoothieCupNode {
        let recipeTitle = SmoothieCertificationScene.Flavor.allCases
            .filter(recipe.contains)
            .map(\.emoji)
            .joined(separator: " + ")
        return SmoothieCupNode(
            requiredFlavorNames: Set(recipe.map(\.rawValue)),
            requiredFlavorTitle: recipeTitle,
            requiredFlavorColor:
                SmoothieCertificationSceneBuilder.blendedColor(for: recipe),
            size: cupSize,
            targetFill: 0.80
        )
    }

    private func showScorecard() {
        let scoring = SmoothieCertificationScene.standardScoring
        let scorecard = CertificationScorecardNode(
            rows: [
                .init(
                    title: "Perfect",
                    points: scoring.perfectPourPoints,
                    icon: scorecardCup(fillAmount: 0.80)
                ),
                .init(
                    title: "Good",
                    points: scoring.goodPourPoints,
                    icon: scorecardCup(fillAmount: 0.70)
                ),
                .init(
                    title: "Moderate",
                    points: scoring.badPourPoints,
                    icon: scorecardCup(fillAmount: 0.25)
                ),
                .init(
                    title: "Wrong Flavor",
                    points: scoring.wrongFlavorPoints,
                    icon: scorecardCup(
                        fillAmount: 0.80,
                        usesWrongFlavor: true
                    )
                ),
                .init(
                    title: "Spill",
                    points: scoring.spillPoints,
                    icon: scorecardPuddle()
                )
            ],
            size: CGSize(width: 342, height: 440)
        )
        scorecard.position = CGPoint(x: size.width / 2, y: 510)
        scorecard.zPosition = 20
        addChild(scorecard)
    }

    private func scorecardCup(
        fillAmount: CGFloat,
        usesWrongFlavor: Bool = false
    ) -> SmoothieCupNode {
        let requiredFlavor: Set<SmoothieCertificationScene.Flavor> = [
            .strawberry
        ]
        let cup = makeCup(recipe: requiredFlavor)
        let pouredFlavorNames: Set<String> = usesWrongFlavor
            ? [SmoothieCertificationScene.Flavor.blueberry.rawValue]
            : Set(requiredFlavor.map(\.rawValue))
        let color = usesWrongFlavor
            ? SmoothieCertificationScene.Flavor.blueberry.color
            : SmoothieCertificationScene.Flavor.strawberry.color
        _ = cup.pour(
            amount: fillAmount,
            flavorNames: pouredFlavorNames,
            color: color
        )
        return cup
    }

    private func scorecardPuddle() -> SKNode {
        let container = SKNode()
        let color = SmoothieCertificationScene.Flavor.strawberry.color
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -35, y: -3))
        path.addCurve(
            to: CGPoint(x: -8, y: 11),
            control1: CGPoint(x: -30, y: 10),
            control2: CGPoint(x: -17, y: 6)
        )
        path.addCurve(
            to: CGPoint(x: 19, y: 9),
            control1: CGPoint(x: 0, y: 18),
            control2: CGPoint(x: 11, y: 5)
        )
        path.addCurve(
            to: CGPoint(x: 34, y: -5),
            control1: CGPoint(x: 31, y: 12),
            control2: CGPoint(x: 40, y: 1)
        )
        path.addCurve(
            to: CGPoint(x: 2, y: -13),
            control1: CGPoint(x: 24, y: -14),
            control2: CGPoint(x: 11, y: -9)
        )
        path.addCurve(
            to: CGPoint(x: -35, y: -3),
            control1: CGPoint(x: -13, y: -18),
            control2: CGPoint(x: -24, y: -8)
        )
        path.closeSubpath()

        let puddle = SKShapeNode(path: path)
        puddle.fillColor = color.withAlphaComponent(0.78)
        puddle.strokeColor = color
        puddle.lineWidth = 2
        container.addChild(puddle)

        let firstDrop = SKShapeNode(circleOfRadius: 4)
        firstDrop.fillColor = color.withAlphaComponent(0.78)
        firstDrop.strokeColor = color
        firstDrop.position = CGPoint(x: -25, y: 17)
        container.addChild(firstDrop)

        let secondDrop = SKShapeNode(circleOfRadius: 2.5)
        secondDrop.fillColor = color.withAlphaComponent(0.78)
        secondDrop.strokeColor = color
        secondDrop.position = CGPoint(x: 28, y: 15)
        container.addChild(secondDrop)
        return container
    }
}

private enum SmoothieCertificationSceneBuilder {
    static func addBackground(to scene: SKScene) {
        let background = SKSpriteNode(
            imageNamed: "smoothie_certification_background"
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

    static func blendedColor(
        for flavors: Set<SmoothieCertificationScene.Flavor>
    ) -> SKColor {
        guard !flavors.isEmpty else {
            return .clear
        }

        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0

        for flavor in flavors {
            var flavorRed: CGFloat = 0
            var flavorGreen: CGFloat = 0
            var flavorBlue: CGFloat = 0
            var flavorAlpha: CGFloat = 0
            flavor.color.getRed(
                &flavorRed,
                green: &flavorGreen,
                blue: &flavorBlue,
                alpha: &flavorAlpha
            )
            red += flavorRed
            green += flavorGreen
            blue += flavorBlue
            alpha += flavorAlpha
        }

        let count = CGFloat(flavors.count)
        return SKColor(
            red: red / count,
            green: green / count,
            blue: blue / count,
            alpha: alpha / count
        )
    }

    @discardableResult
    static func addFlavorButtons(
        to scene: SKScene,
        y: CGFloat
    ) -> [SmoothieCertificationScene.Flavor: SKShapeNode] {
        Dictionary(
            uniqueKeysWithValues:
                SmoothieCertificationScene.Flavor.allCases.map { flavor in
                    let button = makeFlavorButton(flavor)
                    button.position = CGPoint(
                        x: controlX(for: flavor, sceneWidth: scene.size.width),
                        y: y
                    )
                    scene.addChild(button)
                    return (flavor, button)
                }
        )
    }

    @discardableResult
    static func addPourControl(
        to scene: SKScene,
        y: CGFloat
    ) -> SKShapeNode {
        let pourButton = SKShapeNode(
            rectOf: CGSize(width: 146, height: 54),
            cornerRadius: 17
        )
        pourButton.name = "pour-control"
        pourButton.fillColor = SKColor(
            red: 0.18,
            green: 0.62,
            blue: 0.34,
            alpha: 1
        )
        pourButton.strokeColor = .white
        pourButton.lineWidth = 4
        pourButton.position = CGPoint(x: scene.size.width / 2, y: y)
        pourButton.zPosition = 6
        scene.addChild(pourButton)

        let pourLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        pourLabel.name = "pour-control"
        pourLabel.text = "HOLD TO POUR"
        pourLabel.fontSize = 15
        pourLabel.fontColor = .white
        pourLabel.verticalAlignmentMode = .center
        pourButton.addChild(pourLabel)
        return pourButton
    }

    static func configureStream(
        _ existingStream: SKShapeNode?,
        endY: CGFloat,
        color: SKColor,
        spoutX: CGFloat,
        spoutBottomY: CGFloat
    ) -> SKShapeNode {
        let clampedEndY = min(endY, spoutBottomY - 4)
        let height = max(8, spoutBottomY - clampedEndY)
        let stream = existingStream ?? SKShapeNode()
        stream.path = CGPath(
            roundedRect: CGRect(
                x: -6.5,
                y: -height / 2,
                width: 13,
                height: height
            ),
            cornerWidth: 6,
            cornerHeight: 6,
            transform: nil
        )
        stream.fillColor = color.withAlphaComponent(0.90)
        stream.strokeColor = color
        stream.position = CGPoint(
            x: spoutX,
            y: clampedEndY + height / 2
        )
        stream.zPosition = 4
        return stream
    }

    static func updateFlavorButtons(
        _ buttons: [SmoothieCertificationScene.Flavor: SKShapeNode],
        selectedFlavors: Set<SmoothieCertificationScene.Flavor>,
        isPouring: Bool
    ) {
        for (flavor, button) in buttons {
            let isSelected = selectedFlavors.contains(flavor)
            button.setScale(isSelected ? 0.95 : 1)
            button.alpha = isPouring && !isSelected ? 0.48 : 1
            button.childNode(withName: "checkmark")?.alpha = isSelected ? 1 : 0
            button.childNode(withName: "select-label")?.alpha = isSelected ? 0 : 1
        }
    }

    private static func makeFlavorButton(
        _ flavor: SmoothieCertificationScene.Flavor
    ) -> SKShapeNode {
        let button = SKShapeNode(
            rectOf: CGSize(width: 102, height: 106),
            cornerRadius: 16
        )
        button.name = flavor.buttonName
        button.fillColor = SKColor(
            red: 1.00,
            green: 0.93,
            blue: 0.76,
            alpha: 0.98
        )
        button.strokeColor = flavor.color
        button.lineWidth = 4
        button.zPosition = 3

        let colorBand = SKShapeNode(
            rectOf: CGSize(width: 90, height: 30),
            cornerRadius: 9
        )
        colorBand.name = flavor.buttonName
        colorBand.fillColor = flavor.color
        colorBand.strokeColor = .clear
        colorBand.position = CGPoint(x: 0, y: 30)
        button.addChild(colorBand)

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.name = flavor.buttonName
        label.text = flavor.title.uppercased()
        label.fontSize = 12
        label.fontColor = .white
        label.verticalAlignmentMode = .center
        label.position = CGPoint(x: 0, y: 30)
        button.addChild(label)

        let handle = SKShapeNode(circleOfRadius: 22)
        handle.name = flavor.buttonName
        handle.fillColor = flavor.color.withAlphaComponent(0.92)
        handle.strokeColor = .white
        handle.lineWidth = 4
        handle.position = CGPoint(x: 0, y: -15)
        button.addChild(handle)

        let selectLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        selectLabel.name = "select-label"
        selectLabel.text = flavor.emoji
        selectLabel.fontSize = 24
        selectLabel.fontColor = .white
        selectLabel.verticalAlignmentMode = .center
        selectLabel.position = CGPoint(x: 0, y: -15)
        button.addChild(selectLabel)

        let checkmark = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        checkmark.name = "checkmark"
        checkmark.text = "✓"
        checkmark.fontSize = 31
        checkmark.fontColor = .white
        checkmark.verticalAlignmentMode = .center
        checkmark.position = CGPoint(x: 0, y: -15)
        checkmark.alpha = 0
        button.addChild(checkmark)

        return button
    }

    private static func controlX(
        for flavor: SmoothieCertificationScene.Flavor,
        sceneWidth: CGFloat
    ) -> CGFloat {
        switch flavor {
        case .strawberry:
            return sceneWidth * 0.145
        case .mango:
            return sceneWidth * 0.5
        case .blueberry:
            return sceneWidth * 0.855
        }
    }
}

private final class SpillPuddleNode: SKShapeNode {
    let flavorName: String

    private var accumulatedAmount: CGFloat = 0
    private var hasFinished = false

    init(flavorName: String, color: SKColor) {
        self.flavorName = flavorName
        super.init()
        fillColor = color.withAlphaComponent(0.72)
        strokeColor = color.withAlphaComponent(0.9)
        lineWidth = 2
        path = ellipsePath(width: 10, height: 4)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func add(amount: CGFloat) {
        guard !hasFinished else {
            return
        }

        accumulatedAmount += amount
        let width = min(74, 10 + accumulatedAmount * 70)
        let height = min(18, 4 + accumulatedAmount * 17)
        path = ellipsePath(width: width, height: height)
    }

    func finish() {
        guard !hasFinished else {
            return
        }

        hasFinished = true
        run(
            .sequence([
                .wait(forDuration: 1.6),
                .fadeOut(withDuration: 0.9),
                .removeFromParent()
            ])
        )
    }

    private func ellipsePath(width: CGFloat, height: CGFloat) -> CGPath {
        CGPath(
            ellipseIn: CGRect(
                x: -width / 2,
                y: -height / 2,
                width: width,
                height: height
            ),
            transform: nil
        )
    }
}

private final class SmoothieCupNode: SKNode {
    let requiredFlavorNames: Set<String>
    private(set) var fillAmount: CGFloat = 0
    private(set) var correctFlavorAmount: CGFloat = 0
    private(set) var wrongFlavorAmount: CGFloat = 0

    private let cupSize: CGSize
    private let liquidNode = SKShapeNode()
    private let flavorTag: SKShapeNode
    private let bodyInset: CGFloat = 5

    init(
        requiredFlavorNames: Set<String>,
        requiredFlavorTitle: String,
        requiredFlavorColor: SKColor,
        size: CGSize,
        targetFill: CGFloat
    ) {
        self.requiredFlavorNames = requiredFlavorNames
        self.cupSize = size
        flavorTag = SKShapeNode(
            rectOf: CGSize(width: size.width * 0.78, height: 21),
            cornerRadius: 7
        )
        super.init()

        let background = SKShapeNode(path: cupBodyPath(inset: 0))
        background.fillColor = SKColor.white.withAlphaComponent(0.24)
        background.strokeColor = SKColor.white.withAlphaComponent(0.78)
        background.lineWidth = 2
        background.zPosition = 0
        addChild(background)

        liquidNode.fillColor = requiredFlavorColor
        liquidNode.strokeColor = .clear
        liquidNode.zPosition = 1
        addChild(liquidNode)
        updateLiquidPath()

        let outline = SKShapeNode(path: cupBodyPath(inset: 0))
        outline.fillColor = .clear
        outline.strokeColor = SKColor.white.withAlphaComponent(0.92)
        outline.lineWidth = 3
        outline.zPosition = 3
        addChild(outline)

        let rim = SKShapeNode(
            ellipseOf: CGSize(width: size.width + 6, height: 11)
        )
        rim.fillColor = SKColor.white.withAlphaComponent(0.20)
        rim.strokeColor = SKColor.white.withAlphaComponent(0.95)
        rim.lineWidth = 3
        rim.position = CGPoint(x: 0, y: size.height / 2 - 2)
        rim.zPosition = 5
        addChild(rim)

        let base = SKShapeNode(
            ellipseOf: CGSize(width: size.width * 0.70, height: 7)
        )
        base.fillColor = SKColor.white.withAlphaComponent(0.10)
        base.strokeColor = SKColor.white.withAlphaComponent(0.70)
        base.lineWidth = 2
        base.position = CGPoint(x: 0, y: -size.height / 2 + 2)
        base.zPosition = 3
        addChild(base)

        let highlightPath = CGMutablePath()
        highlightPath.move(
            to: CGPoint(x: -size.width * 0.28, y: size.height * 0.34)
        )
        highlightPath.addLine(
            to: CGPoint(x: -size.width * 0.20, y: -size.height * 0.28)
        )
        let highlight = SKShapeNode(path: highlightPath)
        highlight.strokeColor = SKColor.white.withAlphaComponent(0.62)
        highlight.lineWidth = 4
        highlight.lineCap = .round
        highlight.zPosition = 4
        addChild(highlight)

        let targetY = bodyBottomY + bodyHeight * targetFill
        let targetWidth = cupWidth(at: targetY) - bodyInset * 2
        let targetLine = SKShapeNode(
            rectOf: CGSize(width: targetWidth, height: 3),
            cornerRadius: 1.5
        )
        targetLine.fillColor = .red
        targetLine.strokeColor = .red
        targetLine.position = CGPoint(x: 0, y: targetY)
        targetLine.zPosition = 4
        addChild(targetLine)

        flavorTag.fillColor = SKColor.white.withAlphaComponent(0.90)
        flavorTag.strokeColor = requiredFlavorColor
        flavorTag.lineWidth = 2
        flavorTag.position = CGPoint(x: 0, y: 1)
        flavorTag.zPosition = 5
        addChild(flavorTag)

        let flavorLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        flavorLabel.text = requiredFlavorTitle
        flavorLabel.fontSize = 14
        flavorLabel.fontColor = requiredFlavorColor
        flavorLabel.verticalAlignmentMode = .center
        flavorLabel.position = CGPoint(x: 0, y: -1)
        flavorLabel.zPosition = 1
        flavorTag.addChild(flavorLabel)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func emphasizeRecipe() {
        flavorTag.removeAllActions()
        flavorTag.run(
            .repeatForever(
                .sequence([
                    .scale(to: 1.28, duration: 0.30),
                    .wait(forDuration: 0.10),
                    .scale(to: 1.00, duration: 0.30),
                    .wait(forDuration: 0.35)
                ])
            )
        )
    }

    func pour(
        amount: CGFloat,
        flavorNames: Set<String>,
        color: SKColor
    ) -> CGFloat {
        if flavorNames == requiredFlavorNames {
            correctFlavorAmount += amount
        } else {
            wrongFlavorAmount += amount
        }

        fillAmount += amount
        liquidNode.fillColor = wrongFlavorAmount > 0
            ? SKColor(red: 0.48, green: 0.25, blue: 0.20, alpha: 1)
            : color
        updateLiquidPath()

        return max(0, fillAmount - 1) - max(0, fillAmount - amount - 1)
    }

    private func updateLiquidPath() {
        let visibleFill = min(max(fillAmount, 0), 1)
        let bottomY = bodyBottomY + bodyInset
        let topY = max(bottomY + 1, bottomY + (bodyHeight - bodyInset * 2) * visibleFill)
        let bottomWidth = cupWidth(at: bottomY) - bodyInset * 2
        let topWidth = cupWidth(at: topY) - bodyInset * 2

        let path = CGMutablePath()
        path.move(to: CGPoint(x: -bottomWidth / 2, y: bottomY))
        path.addLine(to: CGPoint(x: bottomWidth / 2, y: bottomY))
        path.addLine(to: CGPoint(x: topWidth / 2, y: topY))
        path.addLine(to: CGPoint(x: -topWidth / 2, y: topY))
        path.closeSubpath()
        liquidNode.path = path
    }

    private var bodyBottomY: CGFloat {
        -cupSize.height / 2 + 2
    }

    private var bodyTopY: CGFloat {
        cupSize.height / 2 - 2
    }

    private var bodyHeight: CGFloat {
        bodyTopY - bodyBottomY
    }

    private func cupWidth(at y: CGFloat) -> CGFloat {
        let bottomWidth = cupSize.width * 0.70
        let progress = min(max((y - bodyBottomY) / bodyHeight, 0), 1)
        return bottomWidth + (cupSize.width - bottomWidth) * progress
    }

    private func cupBodyPath(inset: CGFloat) -> CGPath {
        let topWidth = cupSize.width - inset * 2
        let bottomWidth = cupSize.width * 0.70 - inset * 2
        let topY = bodyTopY - inset
        let bottomY = bodyBottomY + inset
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -topWidth / 2, y: topY))
        path.addLine(to: CGPoint(x: topWidth / 2, y: topY))
        path.addLine(to: CGPoint(x: bottomWidth / 2, y: bottomY))
        path.addQuadCurve(
            to: CGPoint(x: -bottomWidth / 2, y: bottomY),
            control: CGPoint(x: 0, y: bottomY - 3)
        )
        path.closeSubpath()
        return path
    }
}
