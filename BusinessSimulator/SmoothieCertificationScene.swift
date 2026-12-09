import SpriteKit

final class SmoothieCertificationScene: SKScene {
    private enum Flavor: String, CaseIterable, Hashable {
        case strawberry
        case mango
        case blueberry

        var title: String {
            rawValue.capitalized
        }

        var shortTitle: String {
            switch self {
            case .strawberry:
                return "STR"
            case .mango:
                return "MAN"
            case .blueberry:
                return "BLU"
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

    private let conveyorY: CGFloat = 272
    private let cupSize = CGSize(width: 70, height: 88)
    private let targetFill: CGFloat = 0.80
    private let conveyorSpeed: CGFloat = 60
    // This rate reaches the 80% target in 0.64 seconds. The slower, tightly
    // spaced conveyor emphasizes recipe selection and anticipation while
    // retaining meaningful underfill and overfill risk.
    private let flowRate: CGFloat = 1.25
    private let spawnInterval: TimeInterval = 1.8
    private let attemptDuration: TimeInterval = 45
    private let cupGoal = 8
    private let onFinished: (Int) -> Void
    private let spoutBottomY: CGFloat = 421
    private let conveyorSurfaceY: CGFloat = 292

    private var flavorButtons: [Flavor: SKShapeNode] = [:]
    private var cups: [SmoothieCupNode] = []
    private var selectedFlavors: Set<Flavor> = []
    private var activePourFlavors: Set<Flavor> = []
    private var isPouring = false
    private var pourControl: SKShapeNode?
    private var streamNode: SKShapeNode?
    private var activePuddle: SpillPuddleNode?
    private var lastUpdateTime: TimeInterval?
    private var timeSinceSpawn: TimeInterval = 0
    private var remainingTime: TimeInterval = 45
    private var isAttemptFinished = false
    private var completedCupCount = 0
    private var accumulatedCupScore: CGFloat = 0
    private var spilledAmount: CGFloat = 0

    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let accuracyLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let spillLabel = SKLabelNode(fontNamed: "AvenirNext-Bold")
    private let cupsLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let feedbackLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let timerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let progressFill = SKShapeNode()

    init(
        size: CGSize,
        certificationLevel _: CertificationLevel = .levelOne,
        onFinished: @escaping (Int) -> Void = { _ in }
    ) {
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
        lastUpdateTime = nil
        timeSinceSpawn = 0
        remainingTime = attemptDuration
        isAttemptFinished = false
        completedCupCount = 0
        accumulatedCupScore = 0
        spilledAmount = 0

        buildBackground()
        buildMachine()
        buildConveyor()
        buildScoreboard()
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
                onFinished(Int(finalScore().rounded()))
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
        let background = SKSpriteNode(
            imageNamed: "smoothie_certification_background"
        )
        background.position = CGPoint(
            x: size.width / 2,
            y: size.height / 2
        )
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

        timerLabel.text = formattedTime(remainingTime)
        timerLabel.fontSize = 25
        timerLabel.fontColor = SKColor(
            red: 0.70,
            green: 0.10,
            blue: 0.08,
            alpha: 1
        )
        timerLabel.verticalAlignmentMode = .center
        timerLabel.position = CGPoint(x: size.width / 2, y: size.height - 98)
        timerLabel.zPosition = 3
        addChild(timerLabel)

        let instruction = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        instruction.text = "SELECT FLAVORS • HOLD LEVER TO POUR"
        instruction.fontSize = 13
        instruction.fontColor = SKColor.darkGray
        instruction.position = CGPoint(x: size.width / 2, y: 500)
        instruction.zPosition = 3
        addChild(instruction)

        let buttonY: CGFloat = 575

        for flavor in Flavor.allCases {
            let button = makeFlavorButton(flavor)
            button.position = CGPoint(
                x: controlX(for: flavor),
                y: buttonY
            )
            flavorButtons[flavor] = button
            addChild(button)
        }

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
        pourButton.position = CGPoint(x: size.width / 2, y: 454)
        pourButton.zPosition = 6
        addChild(pourButton)
        pourControl = pourButton

        let pourLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        pourLabel.name = "pour-control"
        pourLabel.text = "HOLD TO POUR"
        pourLabel.fontSize = 15
        pourLabel.fontColor = .white
        pourLabel.verticalAlignmentMode = .center
        pourButton.addChild(pourLabel)
        updateFlavorSelectionAppearance()
    }

    private func makeFlavorButton(_ flavor: Flavor) -> SKShapeNode {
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
        handle.strokeColor = SKColor.white
        handle.lineWidth = 4
        handle.position = CGPoint(x: 0, y: -15)
        button.addChild(handle)

        let selectLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        selectLabel.name = "select-label"
        selectLabel.text = "SELECT"
        selectLabel.fontSize = 9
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

    private func buildConveyor() {
        // The conveyor is part of the static illustrated background. Moving
        // cups remain SpriteKit nodes layered above it.
    }

    private func buildScoreboard() {
        addMetricPanel(center: CGPoint(x: 125, y: 139))
        addMetricPanel(center: CGPoint(x: 265, y: 139))
        addMetricPanel(center: CGPoint(x: 125, y: 78))
        addMetricPanel(center: CGPoint(x: 265, y: 78))

        addMetricTitle("SCORE", at: CGPoint(x: 125, y: 158))
        addMetricTitle("ACCURACY", at: CGPoint(x: 265, y: 158))
        addMetricTitle("SPILLED", at: CGPoint(x: 125, y: 97))
        addMetricTitle("CUPS", at: CGPoint(x: 265, y: 97))

        configureMetricValue(
            scoreLabel,
            text: "0",
            position: CGPoint(x: 125, y: 135),
            color: SKColor(red: 0.04, green: 0.42, blue: 0.38, alpha: 1)
        )
        configureMetricValue(
            accuracyLabel,
            text: "0%",
            position: CGPoint(x: 265, y: 135),
            color: SKColor(red: 0.04, green: 0.42, blue: 0.38, alpha: 1)
        )
        configureMetricValue(
            spillLabel,
            text: "0%",
            position: CGPoint(x: 125, y: 74),
            color: SKColor(red: 0.76, green: 0.13, blue: 0.10, alpha: 1)
        )
        configureMetricValue(
            cupsLabel,
            text: "0 / \(cupGoal)",
            position: CGPoint(x: 265, y: 74),
            color: SKColor(red: 0.04, green: 0.42, blue: 0.38, alpha: 1)
        )

        let progressPanel = SKShapeNode(
            rectOf: CGSize(width: 298, height: 43),
            cornerRadius: 14
        )
        progressPanel.fillColor = SKColor(
            red: 1.00,
            green: 0.93,
            blue: 0.76,
            alpha: 0.97
        )
        progressPanel.strokeColor = SKColor(
            red: 0.42,
            green: 0.23,
            blue: 0.10,
            alpha: 1
        )
        progressPanel.lineWidth = 3
        progressPanel.position = CGPoint(x: size.width / 2, y: 33)
        progressPanel.zPosition = 8
        addChild(progressPanel)

        let progressTrack = SKShapeNode(
            rectOf: CGSize(width: 274, height: 10),
            cornerRadius: 5
        )
        progressTrack.fillColor = SKColor.black.withAlphaComponent(0.18)
        progressTrack.strokeColor = .clear
        progressTrack.position = CGPoint(x: size.width / 2, y: 22)
        progressTrack.zPosition = 9
        addChild(progressTrack)

        let progressTitle = SKLabelNode(fontNamed: "AvenirNext-Bold")
        progressTitle.text = "CERTIFICATION PROGRESS"
        progressTitle.fontSize = 11
        progressTitle.fontColor = SKColor(
            red: 0.30,
            green: 0.15,
            blue: 0.08,
            alpha: 1
        )
        progressTitle.position = CGPoint(x: size.width / 2, y: 41)
        progressTitle.zPosition = 10
        addChild(progressTitle)

        progressFill.fillColor = SKColor(
            red: 0.17,
            green: 0.72,
            blue: 0.36,
            alpha: 1
        )
        progressFill.strokeColor = .clear
        progressFill.position = CGPoint(x: 58, y: 25)
        progressFill.zPosition = 10
        addChild(progressFill)
        updateProgressBar()

        feedbackLabel.text = ""
        feedbackLabel.fontSize = 19
        feedbackLabel.fontColor = .white
        feedbackLabel.horizontalAlignmentMode = .center
        feedbackLabel.position = CGPoint(x: size.width / 2, y: 207)
        feedbackLabel.zPosition = 10
        addChild(feedbackLabel)
    }

    private func addMetricPanel(center: CGPoint) {
        let panel = SKShapeNode(
            rectOf: CGSize(width: 122, height: 54),
            cornerRadius: 13
        )
        panel.fillColor = SKColor(
            red: 1.00,
            green: 0.93,
            blue: 0.76,
            alpha: 0.97
        )
        panel.strokeColor = SKColor(
            red: 0.42,
            green: 0.23,
            blue: 0.10,
            alpha: 1
        )
        panel.lineWidth = 3
        panel.position = center
        panel.zPosition = 8
        addChild(panel)
    }

    private func addMetricTitle(_ text: String, at position: CGPoint) {
        let label = SKLabelNode(fontNamed: "AvenirNext-Bold")
        label.text = text
        label.fontSize = 11
        label.fontColor = SKColor(
            red: 0.32,
            green: 0.16,
            blue: 0.07,
            alpha: 1
        )
        label.verticalAlignmentMode = .center
        label.position = position
        label.zPosition = 10
        addChild(label)
    }

    private func configureMetricValue(
        _ label: SKLabelNode,
        text: String,
        position: CGPoint,
        color: SKColor
    ) {
        label.text = text
        label.fontSize = 22
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.position = position
        label.zPosition = 10
        addChild(label)
    }

    private func spawnCup() {
        guard cups.count < 5 else {
            return
        }

        let recipes: [Set<Flavor>] = [
            [.strawberry],
            [.mango],
            [.blueberry],
            [.strawberry, .mango],
            [.strawberry, .blueberry],
            [.mango, .blueberry]
        ]
        let recipe = recipes.randomElement() ?? [.strawberry]
        let recipeTitle = Flavor.allCases
            .filter(recipe.contains)
            .map { recipe.count == 1 ? $0.title : $0.shortTitle }
            .joined(separator: " + ")
        let cup = SmoothieCupNode(
            requiredFlavorNames: Set(recipe.map(\.rawValue)),
            requiredFlavorTitle: recipeTitle,
            requiredFlavorColor: blendedColor(for: recipe),
            size: cupSize,
            targetFill: targetFill
        )
        cup.position = CGPoint(x: -cupSize.width, y: conveyorY + 48)
        cup.zPosition = 5
        cups.append(cup)
        addChild(cup)
    }

    private func updateCups(deltaTime: TimeInterval) {
        var completedCups: [SmoothieCupNode] = []

        for cup in cups {
            cup.position.x += conveyorSpeed * CGFloat(deltaTime)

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
        let pourColor = blendedColor(for: activePourFlavors)
        let pourKey = activePourFlavors
            .map(\.rawValue)
            .sorted()
            .joined(separator: "+")
        let receivingCup = cups.min {
            abs($0.position.x - nozzleX) < abs($1.position.x - nozzleX)
        }.flatMap { cup in
            abs(cup.position.x - nozzleX) <= cupSize.width * 0.58
                ? cup
                : nil
        }

        guard let receivingCup else {
            updateStream(endY: conveyorSurfaceY)
            spilledAmount += amount
            growPuddle(
                flavorKey: pourKey,
                color: pourColor,
                x: nozzleX,
                amount: amount
            )
            updateScoreboard()
            return
        }

        updateStream(endY: receivingCup.position.y + cupSize.height / 2)

        let overflow = receivingCup.pour(
            amount: amount,
            flavorNames: Set(activePourFlavors.map(\.rawValue)),
            color: pourColor
        )
        spilledAmount += overflow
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
        updateScoreboard()
    }

    private func toggleFlavor(_ flavor: Flavor) {
        guard !isPouring else {
            return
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
        selectedFlavors.removeAll()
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

        let clampedEndY = min(endY, spoutBottomY - 4)
        let height = max(8, spoutBottomY - clampedEndY)
        let stream = streamNode ?? SKShapeNode()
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
        let pourColor = blendedColor(for: activePourFlavors)
        stream.fillColor = pourColor.withAlphaComponent(0.90)
        stream.strokeColor = pourColor
        stream.position = CGPoint(
            x: spoutX,
            y: clampedEndY + height / 2
        )
        stream.zPosition = 4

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

    private func controlX(for flavor: Flavor) -> CGFloat {
        switch flavor {
        case .strawberry:
            return size.width * 0.145
        case .mango:
            return size.width * 0.5
        case .blueberry:
            return size.width * 0.855
        }
    }

    private var spoutX: CGFloat {
        size.width / 2
    }

    private func updateFlavorSelectionAppearance() {
        for (flavor, button) in flavorButtons {
            let isSelected = selectedFlavors.contains(flavor)
            button.setScale(isSelected ? 0.95 : 1)
            button.alpha = isPouring && !isSelected ? 0.48 : 1
            button.childNode(withName: "checkmark")?.alpha = isSelected ? 1 : 0
            button.childNode(withName: "select-label")?.alpha = isSelected ? 0 : 1
        }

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

    private func blendedColor(for flavors: Set<Flavor>) -> SKColor {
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
        timerLabel.text = formattedTime(remainingTime)
        timerLabel.fontColor = remainingTime <= 10
            ? .red
            : SKColor(red: 0.70, green: 0.10, blue: 0.08, alpha: 1)
    }

    private func formattedTime(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(ceil(time)))
        return String(format: "0:%02d", seconds)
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
        updateScoreboard()
        showResults()
    }

    private func showResults() {
        let overlay = SKShapeNode(
            rectOf: CGSize(width: 330, height: 260),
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
        heading.position = CGPoint(x: 0, y: 72)
        overlay.addChild(heading)

        let score = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        score.text = "FINAL SCORE  \(Int(finalScore().rounded()))"
        score.fontSize = 24
        score.fontColor = SKColor(red: 0.28, green: 0.13, blue: 0.05, alpha: 1)
        score.position = CGPoint(x: 0, y: 25)
        overlay.addChild(score)

        let detail = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        detail.text = "\(completedCupCount) cups completed"
        detail.fontSize = 17
        detail.fontColor = .darkGray
        detail.position = CGPoint(x: 0, y: -8)
        overlay.addChild(detail)

        let restart = SKShapeNode(
            rectOf: CGSize(width: 178, height: 54),
            cornerRadius: 18
        )
        restart.name = "restart"
        restart.fillColor = SKColor(red: 0.17, green: 0.64, blue: 0.34, alpha: 1)
        restart.strokeColor = .white
        restart.lineWidth = 4
        restart.position = CGPoint(x: 0, y: -76)
        overlay.addChild(restart)

        let restartLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        restartLabel.name = "restart"
        restartLabel.text = "CONTINUE"
        restartLabel.fontSize = 19
        restartLabel.fontColor = .white
        restartLabel.verticalAlignmentMode = .center
        restart.addChild(restartLabel)
    }

    private func finalScore() -> CGFloat {
        let quality = completedCupCount > 0
            ? accumulatedCupScore / CGFloat(completedCupCount)
            : 0
        let productivity = min(
            CGFloat(completedCupCount) / CGFloat(cupGoal),
            1
        ) * 100
        let spillPenalty = min(25, spilledAmount * 8)
        return max(0, quality * 0.75 + productivity * 0.25 - spillPenalty)
    }

    private func score(_ cup: SmoothieCupNode) {
        completedCupCount += 1

        let fillError = abs(cup.fillAmount - targetFill)
        let fillAccuracy = max(0, 1 - fillError / targetFill)
        let totalPoured = cup.correctFlavorAmount + cup.wrongFlavorAmount
        let flavorAccuracy = totalPoured > 0
            ? cup.correctFlavorAmount / totalPoured
            : 0
        let cupScore = (fillAccuracy * 70) + (flavorAccuracy * 30)
        accumulatedCupScore += cupScore

        let message: String
        let color: SKColor

        if flavorAccuracy < 0.99 {
            message = "WRONG FLAVOR"
            color = .red
        } else if cup.fillAmount < targetFill - 0.08 {
            message = "UNDERFILLED"
            color = .orange
        } else if cup.fillAmount > targetFill + 0.08 {
            message = "OVERFILLED"
            color = .orange
        } else {
            message = "GREAT POUR!"
            color = .green
        }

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
        updateScoreboard()
    }

    private func updateScoreboard() {
        let averageScore = completedCupCount > 0
            ? accumulatedCupScore / CGFloat(completedCupCount)
            : 0
        let spillPenalty = min(25, spilledAmount * 8)
        let displayedScore = max(0, averageScore - spillPenalty)

        scoreLabel.text = "\(Int(displayedScore.rounded()))"
        accuracyLabel.text = "\(Int(averageScore.rounded()))%"
        spillLabel.text = "\(Int((spilledAmount * 10).rounded()))%"
        cupsLabel.text = "\(completedCupCount) / \(cupGoal)"
        updateProgressBar()
    }

    private func updateProgressBar() {
        let progress = min(CGFloat(completedCupCount) / CGFloat(cupGoal), 1)
        let width = max(2, 274 * progress)
        progressFill.path = CGPath(
            roundedRect: CGRect(x: 0, y: 0, width: width, height: 10),
            cornerWidth: 5,
            cornerHeight: 5,
            transform: nil
        )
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

        let flavorTag = SKShapeNode(
            rectOf: CGSize(width: size.width * 0.78, height: 21),
            cornerRadius: 7
        )
        flavorTag.fillColor = SKColor.white.withAlphaComponent(0.90)
        flavorTag.strokeColor = requiredFlavorColor
        flavorTag.lineWidth = 2
        flavorTag.position = CGPoint(x: 0, y: 1)
        flavorTag.zPosition = 5
        addChild(flavorTag)

        let flavorLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        flavorLabel.text = requiredFlavorTitle
        flavorLabel.fontSize = 10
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
