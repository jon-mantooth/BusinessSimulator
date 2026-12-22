import SpriteKit

final class HotDogCertificationScene: SKScene {
    fileprivate enum Topping: String, CaseIterable, Hashable {
        case ketchup
        case mustard
        case relish
        case onions

        var color: SKColor {
            switch self {
            case .ketchup:
                return SKColor(red: 0.86, green: 0.08, blue: 0.08, alpha: 1)
            case .mustard:
                return SKColor(red: 1.00, green: 0.72, blue: 0.05, alpha: 1)
            case .relish:
                return SKColor(red: 0.22, green: 0.58, blue: 0.16, alpha: 1)
            case .onions:
                return SKColor(red: 0.50, green: 0.26, blue: 0.66, alpha: 1)
            }
        }

        var nodeName: String {
            "topping-\(rawValue)"
        }

        var toppingTexture: SKTexture {
            let index: CGFloat
            switch self {
            case .ketchup: index = 0
            case .mustard: index = 1
            case .relish: index = 2
            case .onions: index = 3
            }

            return SKTexture(
                rect: CGRect(
                    x: index / 5,
                    y: 0,
                    width: 1 / 5,
                    height: 1
                ),
                in: SKTexture(imageNamed: "hotdog_toppings")
            )
        }
    }

    private enum Phase {
        case study
        case build
        case reveal(timeRemaining: TimeInterval)
        case finished
    }

    private struct Order {
        let toppings: Set<Topping>
    }

    private let configuration: HotDogCertificationGameConfiguration
    private let onFinished: (Int) -> Void
    private let revealDuration: TimeInterval = 2.2
    private let availableToppings = Topping.allCases

    private let timerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let phaseLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let checkButton = SKShapeNode(
        rectOf: CGSize(width: 220, height: 48),
        cornerRadius: 22
    )
    private let checkButtonLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private let clearButton = SKShapeNode(
        rectOf: CGSize(width: 190, height: 38),
        cornerRadius: 18
    )
    private let clearButtonLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")

    private var phase: Phase = .study
    private var orders: [Order] = []
    private var assembledToppings: [Set<Topping>] = []
    private var ticketNodes: [HotDogTicketNode] = []
    private var hotDogNodes: [HotDogAssemblyNode] = []
    private var toppingButtons: [Topping: SKShapeNode] = [:]
    private var selectedSlot: Int?
    private var remainingTime: TimeInterval = 0
    private var lastUpdateTime: TimeInterval?
    private var correctCount = 0
    private var incorrectCount = 0

    private var score: Int {
        correctCount * configuration.correctOrderPoints
            + incorrectCount * configuration.incorrectOrderPoints
    }

    init(
        size: CGSize,
        configuration: HotDogCertificationGameConfiguration,
        onFinished: @escaping (Int) -> Void = { _ in }
    ) {
        self.configuration = configuration
        self.onFinished = onFinished
        super.init(size: size)
        scaleMode = .aspectFill
        backgroundColor = SKColor(
            red: 0.55,
            green: 0.10,
            blue: 0.05,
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

        if case .finished = phase {
            return
        }

        remainingTime = max(0, remainingTime - deltaTime)
        updateHUD()

        if remainingTime == 0 {
            switch phase {
            case .study, .build:
                finishAttempt()
                return

            case .reveal, .finished:
                break
            }
        }

        switch phase {
        case .study:
            break

        case let .reveal(timeRemaining):
            let updatedTimeRemaining = timeRemaining - deltaTime
            if updatedTimeRemaining <= 0 {
                if remainingTime == 0 {
                    finishAttempt()
                } else {
                    beginRound()
                }
            } else {
                phase = .reveal(timeRemaining: updatedTimeRemaining)
            }

        case .build, .finished:
            break
        }
    }

    override func touchesBegan(
        _ touches: Set<UITouch>,
        with event: UIEvent?
    ) {
        guard let location = touches.first?.location(in: self) else {
            return
        }

        if case .finished = phase {
            if containsNode(named: "restart", at: location) {
                onFinished(score)
            }
            return
        }

        if case .study = phase,
           containsNode(named: "check-orders", at: location) {
            beginBuildPhase()
            return
        }

        guard case .build = phase else {
            return
        }

        if let slot = hotDogSlot(at: location) {
            selectHotDog(at: slot)
            return
        }

        if let topping = topping(at: location) {
            toggle(topping)
            return
        }

        if containsNode(named: "clear-hotdog", at: location) {
            clearSelectedHotDog()
            return
        }

        if containsNode(named: "check-orders", at: location) {
            evaluateRound()
        }
    }

    private func resetAttempt() {
        removeAllChildren()
        phase = .study
        orders.removeAll()
        assembledToppings = Array(
            repeating: [],
            count: configuration.ordersPerRound
        )
        ticketNodes.removeAll()
        hotDogNodes.removeAll()
        toppingButtons.removeAll()
        selectedSlot = nil
        remainingTime = configuration.attemptDuration
        lastUpdateTime = nil
        correctCount = 0
        incorrectCount = 0

        HotDogCertificationSceneBuilder.addBackground(to: self)
        buildHUD()
        buildClearButton()
        buildCheckButton()
        beginRound()
    }

    private func buildHUD() {
        let title = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        title.text = "HOT DOG CERTIFICATION"
        title.fontSize = 24
        title.fontColor = SKColor(
            red: 1.00,
            green: 0.72,
            blue: 0.16,
            alpha: 1
        )
        title.position = CGPoint(x: size.width / 2, y: 790)
        title.zPosition = 10
        addChild(title)

        phaseLabel.fontSize = 15
        phaseLabel.fontColor = SKColor(
            red: 1.00,
            green: 0.91,
            blue: 0.66,
            alpha: 1
        )
        phaseLabel.position = CGPoint(x: size.width / 2, y: 759)
        phaseLabel.zPosition = 10
        addChild(phaseLabel)

        timerLabel.fontSize = 15
        timerLabel.fontColor = .white
        timerLabel.horizontalAlignmentMode = .left
        timerLabel.position = CGPoint(x: 22, y: 728)
        timerLabel.zPosition = 10
        addChild(timerLabel)

        scoreLabel.fontSize = 15
        scoreLabel.fontColor = .white
        scoreLabel.horizontalAlignmentMode = .right
        scoreLabel.position = CGPoint(x: size.width - 70, y: 728)
        scoreLabel.zPosition = 10
        addChild(scoreLabel)

        updateHUD()
    }

    private func buildCheckButton() {
        checkButton.name = "check-orders"
        checkButton.fillColor = SKColor(
            red: 0.12,
            green: 0.56,
            blue: 0.22,
            alpha: 1
        )
        checkButton.strokeColor = .white
        checkButton.lineWidth = 3
        checkButton.position = CGPoint(x: size.width / 2, y: 69)
        checkButton.zPosition = 12

        checkButtonLabel.text = "START BUILDING"
        checkButtonLabel.fontSize = 19
        checkButtonLabel.fontColor = .white
        checkButtonLabel.verticalAlignmentMode = .center
        checkButtonLabel.name = "check-orders"
        checkButton.addChild(checkButtonLabel)
        addChild(checkButton)
    }

    private func buildClearButton() {
        clearButton.name = "clear-hotdog"
        clearButton.fillColor = SKColor(
            red: 0.72,
            green: 0.15,
            blue: 0.10,
            alpha: 1
        )
        clearButton.strokeColor = .white
        clearButton.lineWidth = 3
        clearButton.position = CGPoint(x: size.width / 2, y: 139)
        clearButton.zPosition = 12

        clearButtonLabel.text = "CLEAR ALL TOPPINGS"
        clearButtonLabel.name = "clear-hotdog"
        clearButtonLabel.fontSize = 15
        clearButtonLabel.fontColor = .white
        clearButtonLabel.verticalAlignmentMode = .center
        clearButton.addChild(clearButtonLabel)
        addChild(clearButton)
    }

    private func beginRound() {
        phase = .study
        selectedSlot = nil
        orders = makeOrders()
        assembledToppings = Array(
            repeating: [],
            count: configuration.ordersPerRound
        )

        ticketNodes.forEach { $0.removeFromParent() }
        hotDogNodes.forEach { $0.removeFromParent() }
        toppingButtons.values.forEach { $0.removeFromParent() }
        ticketNodes.removeAll()
        hotDogNodes.removeAll()
        toppingButtons.removeAll()

        let board = HotDogCertificationSceneBuilder.addBoard(
            to: self,
            recipes: orders.map(\.toppings),
            ticketsFaceUp: true,
            completedHotDogs: false
        )
        ticketNodes = board.ticketNodes
        hotDogNodes = board.hotDogNodes
        toppingButtons = board.toppingButtons

        setControls(enabled: false)
        checkButton.alpha = 1
        checkButtonLabel.text = "START BUILDING"
        phaseLabel.text = "MEMORIZE • TAP WHEN READY"
    }

    private func beginBuildPhase() {
        phase = .build
        let orderNoun = configuration.ordersPerRound == 1 ? "ORDER" : "ORDERS"
        phaseLabel.text = "BUILD \(configuration.ordersPerRound) \(orderNoun)"
        setControls(enabled: true)
        checkButtonLabel.text = "CHECK ORDERS"
        ticketNodes.forEach { $0.flip(faceUp: false) }
        selectHotDog(at: 0)
    }

    private func makeOrders() -> [Order] {
        (0..<configuration.ordersPerRound).map { _ in
            let toppingCount = randomToppingCount()
            let toppings = Set(
                availableToppings
                    .shuffled()
                    .prefix(toppingCount)
            )
            return Order(toppings: toppings)
        }
    }

    private func randomToppingCount() -> Int {
        let probabilities = configuration.toppingCountProbabilities
        let counts = probabilities.keys.sorted()
        let randomValue = Double.random(in: 0..<1)
        var cumulativeProbability = 0.0

        for count in counts {
            cumulativeProbability += probabilities[count, default: 0]
            if randomValue < cumulativeProbability {
                return count
            }
        }

        // Validation ensures the probabilities total 1.0. This fallback only
        // protects against floating-point rounding at the upper boundary.
        return counts.last!
    }

    private func selectHotDog(at slot: Int) {
        selectedSlot = slot
        HotDogCertificationSceneBuilder.selectHotDog(
            at: slot,
            hotDogNodes: hotDogNodes,
            toppingButtons: toppingButtons,
            selectedToppings: assembledToppings[slot]
        )
    }

    private func toggle(_ topping: Topping) {
        guard let selectedSlot else {
            return
        }

        if assembledToppings[selectedSlot].contains(topping) {
            assembledToppings[selectedSlot].remove(topping)
        } else {
            assembledToppings[selectedSlot].insert(topping)
        }

        HotDogCertificationSceneBuilder.renderHotDog(
            hotDogNodes[selectedSlot],
            toppings: assembledToppings[selectedSlot],
            toppingButtons: toppingButtons
        )
    }

    private func clearSelectedHotDog() {
        guard let selectedSlot else {
            return
        }

        assembledToppings[selectedSlot].removeAll()
        HotDogCertificationSceneBuilder.renderHotDog(
            hotDogNodes[selectedSlot],
            toppings: [],
            toppingButtons: toppingButtons
        )
    }

    private func evaluateRound() {
        guard case .build = phase else {
            return
        }

        phase = .reveal(timeRemaining: revealDuration)
        setControls(enabled: false)

        var unmatchedOrderIndices = Array(orders.indices)
        var matchedOrderIndices: Set<Int> = []
        var matchedHotDogIndices: Set<Int> = []

        for hotDogIndex in assembledToppings.indices {
            let toppings = assembledToppings[hotDogIndex]
            guard let unmatchedIndex = unmatchedOrderIndices.firstIndex(
                where: { orders[$0].toppings == toppings }
            ) else {
                continue
            }

            let matchedOrderIndex = unmatchedOrderIndices.remove(
                at: unmatchedIndex
            )
            matchedOrderIndices.insert(matchedOrderIndex)
            matchedHotDogIndices.insert(hotDogIndex)
        }

        let roundCorrect = matchedHotDogIndices.count
        correctCount += roundCorrect
        incorrectCount += assembledToppings.count - roundCorrect

        for index in ticketNodes.indices {
            ticketNodes[index].showResult(
                isCorrect: matchedOrderIndices.contains(index)
            )
        }

        for index in hotDogNodes.indices {
            hotDogNodes[index].showResult(
                isCorrect: matchedHotDogIndices.contains(index)
            )
        }

        phaseLabel.text = "\(roundCorrect) OF \(configuration.ordersPerRound) CORRECT"
        updateHUD()
    }

    private func finishAttempt() {
        phase = .finished
        setControls(enabled: false)

        let dimmer = SKShapeNode(rectOf: size)
        dimmer.fillColor = SKColor(white: 0, alpha: 0.68)
        dimmer.strokeColor = .clear
        dimmer.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dimmer.zPosition = 40
        addChild(dimmer)

        let card = SKShapeNode(
            rectOf: CGSize(width: 320, height: 285),
            cornerRadius: 28
        )
        card.fillColor = SKColor(
            red: 1.00,
            green: 0.91,
            blue: 0.69,
            alpha: 1
        )
        card.strokeColor = SKColor(
            red: 0.65,
            green: 0.10,
            blue: 0.04,
            alpha: 1
        )
        card.lineWidth = 6
        card.position = CGPoint(x: size.width / 2, y: size.height / 2)
        card.zPosition = 41
        addChild(card)

        let title = resultLabel(
            text: "SHIFT COMPLETE!",
            fontSize: 27,
            y: 87
        )
        card.addChild(title)

        let correct = resultLabel(
            text: "CORRECT: \(correctCount)",
            fontSize: 22,
            y: 37
        )
        correct.fontColor = SKColor(
            red: 0.08,
            green: 0.48,
            blue: 0.13,
            alpha: 1
        )
        card.addChild(correct)

        let incorrect = resultLabel(
            text: "INCORRECT: \(incorrectCount)",
            fontSize: 18,
            y: 1
        )
        incorrect.fontColor = SKColor(
            red: 0.73,
            green: 0.08,
            blue: 0.05,
            alpha: 1
        )
        card.addChild(incorrect)

        card.addChild(
            resultLabel(
                text: "SCORE: \(score)",
                fontSize: 20,
                y: -40
            )
        )

        let restart = SKShapeNode(
            rectOf: CGSize(width: 190, height: 48),
            cornerRadius: 22
        )
        restart.name = "restart"
        restart.fillColor = SKColor(
            red: 0.12,
            green: 0.56,
            blue: 0.22,
            alpha: 1
        )
        restart.strokeColor = .white
        restart.lineWidth = 3
        restart.position = CGPoint(x: 0, y: -98)
        card.addChild(restart)

        let restartLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        restartLabel.text = "CONTINUE"
        restartLabel.name = "restart"
        restartLabel.fontSize = 18
        restartLabel.fontColor = .white
        restartLabel.verticalAlignmentMode = .center
        restart.addChild(restartLabel)
    }

    private func resultLabel(
        text: String,
        fontSize: CGFloat,
        y: CGFloat
    ) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = text
        label.fontSize = fontSize
        label.fontColor = SKColor(
            red: 0.22,
            green: 0.12,
            blue: 0.05,
            alpha: 1
        )
        label.position = CGPoint(x: 0, y: y)
        return label
    }

    private func updateHUD() {
        timerLabel.text = "TIME \(Int(ceil(remainingTime)))"
        scoreLabel.text = "SCORE \(score)"
    }

    private func setControls(enabled: Bool) {
        toppingButtons.values.forEach {
            $0.alpha = enabled ? 1 : 0.80
        }
        clearButton.alpha = enabled ? 1 : 0.48
        checkButton.alpha = enabled ? 1 : 0.48
    }

    private func hotDogSlot(at location: CGPoint) -> Int? {
        hotDogNodes.firstIndex {
            $0.calculateAccumulatedFrame()
                .insetBy(dx: -10, dy: -14)
                .contains(location)
        }
    }

    private func topping(at location: CGPoint) -> Topping? {
        let names = Set(nodes(at: location).compactMap { nodeName(from: $0) })
        return availableToppings.first {
            names.contains($0.nodeName)
        }
    }

    private func containsNode(named name: String, at location: CGPoint) -> Bool {
        nodes(at: location).contains { nodeName(from: $0) == name }
    }

    private func nodeName(from node: SKNode) -> String? {
        var current: SKNode? = node
        while let candidate = current {
            if let name = candidate.name {
                return name
            }
            current = candidate.parent
        }
        return nil
    }
}

/// A noninteractive scene used by the certification guide. It uses the same
/// scene builder and visual nodes as gameplay, but drives them with a fixed,
/// repeatable script instead of player input.
final class HotDogCertificationTutorialScene: SKScene {
    enum Presentation {
        case studyOrders
        case buildOrders
        case results
    }

    private let presentation: Presentation
    private let correctOrderPoints: Int
    private let incorrectOrderPoints: Int
    private let demonstrationRecipes: [
        [HotDogCertificationScene.Topping]
    ] = [
        [.mustard, .ketchup],
        [.mustard],
        [.mustard, .ketchup, .relish]
    ]

    private var assembledToppings: [
        Set<HotDogCertificationScene.Topping>
    ] = Array(repeating: [], count: 3)
    private var hotDogNodes: [HotDogAssemblyNode] = []
    private var toppingButtons: [
        HotDogCertificationScene.Topping: SKShapeNode
    ] = [:]

    init(
        size: CGSize,
        presentation: Presentation,
        correctOrderPoints: Int,
        incorrectOrderPoints: Int
    ) {
        self.presentation = presentation
        self.correctOrderPoints = correctOrderPoints
        self.incorrectOrderPoints = incorrectOrderPoints
        super.init(size: size)
        scaleMode = .aspectFill
        backgroundColor = SKColor(
            red: 0.55,
            green: 0.10,
            blue: 0.05,
            alpha: 1
        )
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMove(to view: SKView) {
        removeAllChildren()
        HotDogCertificationSceneBuilder.addBackground(to: self)

        switch presentation {
        case .studyOrders:
            buildStudyOrders()

        case .buildOrders:
            buildOrderDemonstration()

        case .results:
            buildResultsPresentation()
        }
    }

    private func buildStudyOrders() {
        _ = HotDogCertificationSceneBuilder.addOrderTickets(
            to: self,
            recipes: demonstrationRecipes.map { Set($0) },
            positions: HotDogCertificationSceneBuilder.orderSlotPositions(
                count: demonstrationRecipes.count,
                sceneSize: size
            )
        )
    }

    private func buildOrderDemonstration() {
        let board = HotDogCertificationSceneBuilder.addBoard(
            to: self,
            recipes: demonstrationRecipes.map { Set($0) },
            ticketsFaceUp: false,
            completedHotDogs: false
        )
        hotDogNodes = board.hotDogNodes
        toppingButtons = board.toppingButtons

        let demonstrationNodes: [SKNode] =
            board.ticketNodes.map { $0 as SKNode }
            + hotDogNodes.map { $0 as SKNode }
            + toppingButtons.values.map { $0 as SKNode }
        demonstrationNodes.forEach { $0.alpha = 0 }
        demonstrationNodes.forEach {
            $0.run(.fadeIn(withDuration: 0.35))
        }

        run(
            .sequence([
                .wait(forDuration: 0.55),
                .run { [weak self] in
                    self?.startRepeatingBuildDemonstration()
                }
            ])
        )
    }

    private func buildResultsPresentation() {
        let board = HotDogCertificationSceneBuilder.addBoard(
            to: self,
            recipes: demonstrationRecipes.map { Set($0) },
            ticketsFaceUp: false,
            completedHotDogs: true
        )
        hotDogNodes = board.hotDogNodes
        toppingButtons = board.toppingButtons

        let correctIcon = scorecardHotDog()
        let incorrectIcon = scorecardHotDog()
        let scorecard = CertificationScorecardNode(
            rows: [
                .init(
                    title: "Correct",
                    points: correctOrderPoints,
                    icon: correctIcon
                ),
                .init(
                    title: "Incorrect",
                    points: incorrectOrderPoints,
                    icon: incorrectIcon,
                    showsStrikeThrough: true
                )
            ]
        )
        scorecard.position = CGPoint(x: size.width / 2, y: 710)
        scorecard.zPosition = 30
        scorecard.setScale(0)
        addChild(scorecard)
        scorecard.run(
            .sequence([
                .wait(forDuration: 0.65),
                .scale(to: 1.05, duration: 0.22),
                .scale(to: 1, duration: 0.10)
            ])
        )

        run(
            .sequence([
                .wait(forDuration: 0.35),
                .run {
                    board.ticketNodes.forEach {
                        $0.showResult(isCorrect: true)
                    }
                }
            ])
        )
    }

    private func scorecardHotDog() -> HotDogAssemblyNode {
        let hotDog = HotDogAssemblyNode(
            slot: 0,
            showsSlotNumber: false
        )
        hotDog.update(toppings: [.mustard, .ketchup, .relish])
        return hotDog
    }

    private func startRepeatingBuildDemonstration() {
        var actions: [SKAction] = [
            .run { [weak self] in self?.resetBuildDemonstration() },
            .wait(forDuration: 0.45)
        ]

        for (slot, recipe) in demonstrationRecipes.enumerated() {
            actions.append(
                .run { [weak self] in self?.highlightHotDog(at: slot) }
            )
            actions.append(.wait(forDuration: 0.55))

            for topping in recipe {
                actions.append(
                    .run { [weak self] in self?.highlight(topping) }
                )
                actions.append(.wait(forDuration: 0.42))
                actions.append(
                    .run { [weak self] in
                        self?.apply(topping, toHotDogAt: slot)
                    }
                )
                actions.append(.wait(forDuration: 0.32))
            }

            actions.append(.wait(forDuration: 0.45))
        }

        actions.append(.wait(forDuration: 1.4))
        run(.repeatForever(.sequence(actions)), withKey: "build-orders-demo")
    }

    private func resetBuildDemonstration() {
        assembledToppings = Array(
            repeating: [],
            count: demonstrationRecipes.count
        )
        hotDogNodes.forEach {
            $0.removeAllActions()
            $0.setSelected(false)
            $0.update(toppings: [])
        }
        toppingButtons.values.forEach {
            $0.removeAllActions()
            $0.setScale(1)
        }
        HotDogCertificationSceneBuilder.updateToppingButtons(
            toppingButtons,
            selectedToppings: []
        )
    }

    private func highlightHotDog(at slot: Int) {
        HotDogCertificationSceneBuilder.selectHotDog(
            at: slot,
            hotDogNodes: hotDogNodes,
            toppingButtons: toppingButtons,
            selectedToppings: assembledToppings[slot]
        )
        hotDogNodes[slot].run(
            .sequence([
                .scale(to: 1.16, duration: 0.18),
                .scale(to: 1.05, duration: 0.18)
            ])
        )
    }

    private func highlight(
        _ topping: HotDogCertificationScene.Topping
    ) {
        toppingButtons[topping]?.run(
            .sequence([
                .scale(to: 1.18, duration: 0.16),
                .scale(to: 1.00, duration: 0.16)
            ])
        )
    }

    private func apply(
        _ topping: HotDogCertificationScene.Topping,
        toHotDogAt slot: Int
    ) {
        assembledToppings[slot].insert(topping)
        HotDogCertificationSceneBuilder.renderHotDog(
            hotDogNodes[slot],
            toppings: assembledToppings[slot],
            toppingButtons: toppingButtons
        )
    }
}

private struct HotDogCertificationBoard {
    let ticketNodes: [HotDogTicketNode]
    let hotDogNodes: [HotDogAssemblyNode]
    let toppingButtons: [
        HotDogCertificationScene.Topping: SKShapeNode
    ]
}

private enum HotDogCertificationSceneBuilder {
    static func addBoard(
        to scene: SKScene,
        recipes: [Set<HotDogCertificationScene.Topping>],
        ticketsFaceUp: Bool,
        completedHotDogs: Bool
    ) -> HotDogCertificationBoard {
        let orderPositions = orderSlotPositions(
            count: recipes.count,
            sceneSize: scene.size
        )
        let ticketNodes = addOrderTickets(
            to: scene,
            recipes: recipes,
            positions: orderPositions,
            scale: recipes.count == 5 ? 0.76 : 1,
            faceUp: ticketsFaceUp
        )
        let hotDogNodes = addHotDogs(
            to: scene,
            positions: hotDogSlotPositions(
                count: recipes.count,
                sceneSize: scene.size
            ),
            placesSlotNumberBesideHotDog: recipes.count == 5
        )
        if completedHotDogs {
            for (index, recipe) in recipes.enumerated() {
                hotDogNodes[index].update(toppings: recipe)
            }
        }

        let toppingButtons = addToppingButtons(to: scene)
        updateToppingButtons(toppingButtons, selectedToppings: [])

        return HotDogCertificationBoard(
            ticketNodes: ticketNodes,
            hotDogNodes: hotDogNodes,
            toppingButtons: toppingButtons
        )
    }

    static func addBackground(to scene: SKScene) {
        let background = SKSpriteNode(
            imageNamed: "hotdog_certification_background"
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

    static func orderSlotPositions(
        count: Int,
        sceneSize: CGSize
    ) -> [CGPoint] {
        precondition(count > 0)

        if count == 5 {
            let threeItemXs = [
                sceneSize.width / 6,
                sceneSize.width / 2,
                sceneSize.width * 5 / 6
            ]
            let twoItemXs = [
                sceneSize.width / 3,
                sceneSize.width * 2 / 3
            ]

            return threeItemXs.map { CGPoint(x: $0, y: 590) }
                + twoItemXs.map { CGPoint(x: $0, y: 470) }
        }

        guard count > 1 else {
            return [CGPoint(x: sceneSize.width / 2, y: 544)]
        }

        let edgeInset: CGFloat = 55
        let availableWidth = sceneSize.width - edgeInset * 2
        let spacing = availableWidth / CGFloat(count - 1)
        return (0..<count).map {
            CGPoint(
                x: edgeInset + CGFloat($0) * spacing,
                y: 544
            )
        }
    }

    static func hotDogSlotPositions(
        count: Int,
        sceneSize: CGSize
    ) -> [CGPoint] {
        if count == 5 {
            let threeItemXs = [
                sceneSize.width / 6,
                sceneSize.width / 2,
                sceneSize.width * 5 / 6
            ]
            let twoItemXs = [
                sceneSize.width / 3,
                sceneSize.width * 2 / 3
            ]

            return threeItemXs.map { CGPoint(x: $0, y: 375) }
                + twoItemXs.map { CGPoint(x: $0, y: 330) }
        }

        return orderSlotPositions(count: count, sceneSize: sceneSize)
            .map { CGPoint(x: $0.x, y: 352) }
    }

    @discardableResult
    static func addOrderTickets(
        to scene: SKScene,
        recipes: [Set<HotDogCertificationScene.Topping>],
        positions: [CGPoint],
        scale: CGFloat = 1,
        faceUp: Bool = true
    ) -> [HotDogTicketNode] {
        precondition(recipes.count == positions.count)

        return recipes.enumerated().map { index, recipe in
            let ticket = HotDogTicketNode(
                slot: index,
                toppings: recipe,
                faceUp: faceUp
            )
            ticket.position = positions[index]
            ticket.setScale(scale)
            ticket.zPosition = 8
            scene.addChild(ticket)
            return ticket
        }
    }

    @discardableResult
    static func addHotDogs(
        to scene: SKScene,
        positions: [CGPoint],
        placesSlotNumberBesideHotDog: Bool = false
    ) -> [HotDogAssemblyNode] {
        positions.enumerated().map { index, position in
            let hotDog = HotDogAssemblyNode(
                slot: index,
                placesSlotNumberBesideHotDog:
                    placesSlotNumberBesideHotDog
            )
            hotDog.position = position
            hotDog.zPosition = 9
            scene.addChild(hotDog)
            return hotDog
        }
    }

    @discardableResult
    static func addToppingButtons(
        to scene: SKScene
    ) -> [HotDogCertificationScene.Topping: SKShapeNode] {
        let toppings = HotDogCertificationScene.Topping.allCases
        let firstButtonX = scene.size.width / 2
            - CGFloat(toppings.count - 1) * 40

        return Dictionary(
            uniqueKeysWithValues: toppings.enumerated().map { index, topping in
                let button = SKShapeNode(
                    rectOf: CGSize(width: 64, height: 58),
                    cornerRadius: 13
                )
                button.name = topping.nodeName
                button.fillColor = neutralToppingButtonColor
                button.strokeColor = topping.color
                button.lineWidth = 4
                button.position = CGPoint(
                    x: firstButtonX + CGFloat(index) * 80,
                    y: 250
                )
                button.zPosition = 12

                let toppingIcon = SKSpriteNode(
                    texture: topping.toppingTexture
                )
                toppingIcon.name = topping.nodeName
                toppingIcon.size = CGSize(width: 58, height: 58)
                if topping == .onions {
                    toppingIcon.color = topping.color
                    toppingIcon.colorBlendFactor = 0.28
                }
                toppingIcon.zPosition = 2
                button.addChild(toppingIcon)

                scene.addChild(button)
                return (topping, button)
            }
        )
    }

    static func updateToppingButtons(
        _ buttons: [HotDogCertificationScene.Topping: SKShapeNode],
        selectedToppings: Set<HotDogCertificationScene.Topping>
    ) {
        for (topping, button) in buttons {
            button.fillColor = selectedToppings.contains(topping)
                ? topping.color.withAlphaComponent(0.88)
                : neutralToppingButtonColor
        }
    }

    static func selectHotDog(
        at slot: Int,
        hotDogNodes: [HotDogAssemblyNode],
        toppingButtons: [
            HotDogCertificationScene.Topping: SKShapeNode
        ],
        selectedToppings: Set<HotDogCertificationScene.Topping>
    ) {
        for (index, hotDog) in hotDogNodes.enumerated() {
            hotDog.setSelected(index == slot)
        }
        updateToppingButtons(
            toppingButtons,
            selectedToppings: selectedToppings
        )
    }

    static func renderHotDog(
        _ hotDogNode: HotDogAssemblyNode,
        toppings: Set<HotDogCertificationScene.Topping>,
        toppingButtons: [
            HotDogCertificationScene.Topping: SKShapeNode
        ]
    ) {
        hotDogNode.update(toppings: toppings)
        updateToppingButtons(
            toppingButtons,
            selectedToppings: toppings
        )
    }

    private static var neutralToppingButtonColor: SKColor {
        SKColor(
            red: 0.96,
            green: 0.90,
            blue: 0.76,
            alpha: 0.92
        )
    }
}

private final class HotDogTicketNode: SKNode {
    private let slot: Int
    private let toppings: Set<HotDogCertificationScene.Topping>
    private let card = SKShapeNode(
        rectOf: CGSize(width: 108, height: 142),
        cornerRadius: 10
    )

    init(
        slot: Int,
        toppings: Set<HotDogCertificationScene.Topping>,
        faceUp: Bool = true
    ) {
        self.slot = slot
        self.toppings = toppings
        super.init()
        buildCard(faceUp: faceUp)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func flip(faceUp: Bool) {
        let close = SKAction.scaleX(to: 0.03, duration: 0.15)
        close.timingMode = .easeIn
        let swap = SKAction.run { [weak self] in
            self?.buildCard(faceUp: faceUp)
        }
        let open = SKAction.scaleX(to: 1, duration: 0.15)
        open.timingMode = .easeOut
        run(.sequence([close, swap, open]))
    }

    func showResult(isCorrect: Bool) {
        let close = SKAction.scaleX(to: 0.03, duration: 0.15)
        close.timingMode = .easeIn
        let swap = SKAction.run { [weak self] in
            guard let self else { return }
            self.buildCard(faceUp: true)
            self.card.strokeColor = isCorrect ? .systemGreen : .systemRed
            self.card.lineWidth = 6

            let result = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            result.text = isCorrect ? "✓" : "✕"
            result.fontColor = isCorrect ? .systemGreen : .systemRed
            result.fontSize = 24
            result.position = CGPoint(x: 0, y: -59)
            result.zPosition = 5
            self.addChild(result)
        }
        let open = SKAction.scaleX(to: 1, duration: 0.15)
        open.timingMode = .easeOut
        run(.sequence([close, swap, open]))
    }

    private func buildCard(faceUp: Bool) {
        removeAllChildren()
        card.removeAllChildren()
        card.fillColor = faceUp
            ? SKColor(red: 1.00, green: 0.96, blue: 0.82, alpha: 0.96)
            : SKColor(red: 0.73, green: 0.10, blue: 0.05, alpha: 0.96)
        card.strokeColor = SKColor(
            red: 0.30,
            green: 0.18,
            blue: 0.08,
            alpha: 1
        )
        card.lineWidth = 3
        addChild(card)

        let header = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        header.text = faceUp ? "ORDER \(slot + 1)" : "ORDER \(slot + 1)"
        header.fontSize = 14
        header.fontColor = faceUp
            ? SKColor(red: 0.30, green: 0.12, blue: 0.05, alpha: 1)
            : .white
        header.position = CGPoint(x: 0, y: 47)
        addChild(header)

        guard faceUp else {
            let memory = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            memory.text = "?"
            memory.fontSize = 48
            memory.fontColor = SKColor(white: 1, alpha: 0.88)
            memory.position = CGPoint(x: 0, y: -20)
            addChild(memory)
            return
        }

        let orderedHotDog = HotDogAssemblyNode(
            slot: slot,
            showsSlotNumber: false
        )
        orderedHotDog.update(toppings: toppings)
        orderedHotDog.setScale(0.82)
        orderedHotDog.position = CGPoint(x: 0, y: -7)
        addChild(orderedHotDog)
    }
}

private final class HotDogAssemblyNode: SKNode {
    private let slot: Int
    private let showsSlotNumber: Bool
    private let placesSlotNumberBesideHotDog: Bool
    private let selectionRing = SKShapeNode(
        rectOf: CGSize(width: 116, height: 78),
        cornerRadius: 18
    )
    private let toppingContainer = SKNode()

    init(
        slot: Int,
        showsSlotNumber: Bool = true,
        placesSlotNumberBesideHotDog: Bool = false
    ) {
        self.slot = slot
        self.showsSlotNumber = showsSlotNumber
        self.placesSlotNumberBesideHotDog = placesSlotNumberBesideHotDog
        super.init()
        name = "hotdog-\(slot)"
        buildHotDog()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSelected(_ selected: Bool) {
        selectionRing.isHidden = !selected
        setScale(selected ? 1.05 : 1)
    }

    func showResult(isCorrect: Bool) {
        selectionRing.isHidden = false
        selectionRing.strokeColor = isCorrect ? .systemGreen : .systemRed
        selectionRing.lineWidth = 6
        setScale(1)
    }

    func update(toppings: Set<HotDogCertificationScene.Topping>) {
        toppingContainer.removeAllChildren()

        // Sauces span almost the full sausage so they remain visible at both
        // ends even when the chopped toppings are added above them.
        if toppings.contains(.ketchup) {
            toppingContainer.addChild(
                sauceLine(
                    color: HotDogCertificationScene.Topping.ketchup.color,
                    y: 5
                )
            )
        }

        if toppings.contains(.mustard) {
            toppingContainer.addChild(
                sauceLine(
                    color: HotDogCertificationScene.Topping.mustard.color,
                    y: -5
                )
            )
        }

        // Relish occupies only the lower half of the center section. Onions
        // occupy only the upper half, so both remain distinct when combined.
        if toppings.contains(.relish) {
            for index in 0..<8 {
                let relish = SKShapeNode(circleOfRadius: 3)
                relish.fillColor = HotDogCertificationScene.Topping.relish.color
                relish.strokeColor = .clear
                relish.position = CGPoint(
                    x: -28 + CGFloat(index) * 8,
                    y: index.isMultiple(of: 2) ? -3 : -9
                )
                toppingContainer.addChild(relish)
            }
        }

        if toppings.contains(.onions) {
            for index in 0..<6 {
                let onion = SKShapeNode(rectOf: CGSize(width: 7, height: 7))
                onion.fillColor = SKColor(
                    red: 0.76,
                    green: 0.58,
                    blue: 0.84,
                    alpha: 1
                )
                onion.strokeColor = HotDogCertificationScene.Topping.onions.color
                onion.lineWidth = 1
                onion.position = CGPoint(
                    x: -25 + CGFloat(index) * 10,
                    y: index.isMultiple(of: 2) ? 3 : 9
                )
                toppingContainer.addChild(onion)
            }
        }
    }

    private func buildHotDog() {
        selectionRing.fillColor = .clear
        selectionRing.strokeColor = SKColor(
            red: 1.00,
            green: 0.78,
            blue: 0.10,
            alpha: 1
        )
        selectionRing.lineWidth = 5
        selectionRing.isHidden = true
        selectionRing.zPosition = -2
        addChild(selectionRing)

        let hotDog = SKSpriteNode(imageNamed: "hotdog_plain")
        hotDog.size = CGSize(width: 106, height: 53)
        hotDog.zPosition = 1
        addChild(hotDog)

        toppingContainer.zPosition = 3
        addChild(toppingContainer)

        if showsSlotNumber {
            let number = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            number.text = "\(slot + 1)"
            number.fontSize = 14
            number.fontColor = .white
            number.position = placesSlotNumberBesideHotDog
                ? CGPoint(x: -58, y: -6)
                : CGPoint(x: 0, y: -38)
            addChild(number)
        }
    }

    private func sauceLine(color: SKColor, y: CGFloat) -> SKShapeNode {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -42, y: y))
        for index in 1...12 {
            path.addLine(
                to: CGPoint(
                    x: -42 + CGFloat(index) * 7,
                    y: y + (index.isMultiple(of: 2) ? 4 : -4)
                )
            )
        }
        let line = SKShapeNode(path: path)
        line.strokeColor = color
        line.lineWidth = 4
        line.lineCap = .round
        return line
    }
}
