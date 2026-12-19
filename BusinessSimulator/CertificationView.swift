import SpriteKit
import SwiftUI

struct CertificationView: View {
    private enum Mode: Equatable {
        case practice
        case certification
    }

    private enum Stage: Equatable {
        case menu
        case tutorial
        case certificationForm
        case preliminary
        case gameplay
        case result
    }

    private struct ModeBehavior {
        let preliminaryTitle: String
        let resultTitle: String
        let showsScore: Bool
        let offersRetry: Bool
        let incrementsAttemptOnRetry: Bool
        let reportsCertificationResult: Bool
    }

    private struct ProductCertificationDefinition {
        let backgroundAssetName: String
        let makeScene: (
            _ size: CGSize,
            _ configuration: CertificationGameConfiguration,
            _ onFinished: @escaping (Int) -> Void
        ) -> SKScene
    }

    let onClose: () -> Void

    private let certificationWorkflow: CertificationWorkflow
    private let gameConfiguration: CertificationGameConfiguration
    private let onCertificationFinished: (Bool) -> Void
    private let productDefinition: ProductCertificationDefinition
    private let productID: ProductID
    private let productName: String

    @State private var stage: Stage = .menu
    @State private var mode: Mode?
    @State private var introOpacity = 1.0
    @State private var scene: SKScene
    @State private var tutorialScene: SKScene?
    @State private var attemptNumber = 1
    @State private var completedScore: Int?
    @State private var unavailableMessage: String?
    @State private var tutorialStepIndex = 0

    init(
        certificationWorkflow: CertificationWorkflow,
        gameConfiguration: CertificationGameConfiguration,
        onClose: @escaping () -> Void,
        onCertificationFinished: @escaping (Bool) -> Void = { _ in }
    ) {
        self.onClose = onClose
        self.certificationWorkflow = certificationWorkflow
        self.gameConfiguration = gameConfiguration
        self.onCertificationFinished = onCertificationFinished
        let product = certificationWorkflow.gameState.productState!.product
        productID = product.id
        productName = product.singularName.uppercased()

        let sceneSize = CGSize(width: 390, height: 844)
        let definition = Self.definition(
            for: certificationWorkflow.configuration.productID
        )
        productDefinition = definition
        let initialScene = definition.makeScene(
            sceneSize,
            gameConfiguration,
            { _ in }
        )

        _scene = State(
            initialValue: initialScene
        )
    }

    var body: some View {
        ZStack {
            switch stage {
            case .menu:
                menu

            case .tutorial:
                tutorialView

            case .certificationForm:
                certificationForm

            case .preliminary:
                preliminaryView

            case .gameplay, .result:
                SpriteView(
                    scene: scene,
                    options: [.ignoresSiblingOrder]
                )
            }
        }
        .ignoresSafeArea()
        .overlay {
            if stage == .result,
               let completedScore,
               let mode {
                resultModal(score: completedScore, mode: mode)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button(action: handleClose) {
                Image(systemName: "xmark")
                    .font(.headline.weight(.black))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.red.opacity(0.94))
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(Color.white.opacity(0.9), lineWidth: 3)
                    }
                    .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
            .padding(.trailing, 14)
            .accessibilityLabel("Close certification game")
        }
        .alert(
            "Certification Unavailable",
            isPresented: Binding(
                get: { unavailableMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        unavailableMessage = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(unavailableMessage ?? "")
        }
    }

    private var menu: some View {
        ZStack {
            certificationBackground

            Color.black.opacity(0.16)

            VStack {
                Text("\(productName)\nCERTIFICATION")
                    .font(
                        .system(
                            size: 27,
                            weight: .black,
                            design: .rounded
                        )
                    )
                    .foregroundStyle(menuTitleColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(-5)
                    .frame(maxWidth: 330)
                    .padding(.top, menuTitleTopPadding)

                Spacer()
            }

            VStack {
                Spacer()

                VStack(spacing: 16) {
                    Text("Choose how you want to prepare.")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.34, green: 0.20, blue: 0.09))

                    menuButton(
                        title: "HOW TO PLAY",
                        color: Color(red: 0.12, green: 0.48, blue: 0.78),
                        action: startTutorial
                    )

                    menuButton(
                        title: "PRACTICE",
                        color: Color(red: 0.90, green: 0.55, blue: 0.08),
                        action: startPractice
                    )

                    menuButton(
                        title: "TAKE CERTIFICATION",
                        color: Color(red: 0.12, green: 0.57, blue: 0.25),
                        action: showCertificationForm
                    )
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: 340)
                .background(
                    Color(red: 1.00, green: 0.91, blue: 0.69)
                        .opacity(0.96)
                )
                .clipShape(RoundedRectangle(cornerRadius: 28))
                .overlay {
                    RoundedRectangle(cornerRadius: 28)
                        .stroke(
                            Color(red: 0.56, green: 0.22, blue: 0.05),
                            lineWidth: 5
                        )
                }
                .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
                .padding(.horizontal, 24)
                .padding(.bottom, 72)
            }
        }
    }

    private var menuTitleTopPadding: CGFloat {
        switch productID {
        case .smoothies:
            295
        case .hotDogs:
            170
        case .pies:
            80
        }
    }

    private var menuTitleColor: Color {
        switch productID {
        case .pies:
            Color(red: 1.00, green: 0.82, blue: 0.38)
        case .hotDogs, .smoothies:
            Color(red: 0.25, green: 0.12, blue: 0.04)
        }
    }

    private var certificationForm: some View {
        let availability = certificationWorkflow.availability()
        let price = certificationWorkflow.configuration.price.formatted(
            .currency(code: "USD").precision(.fractionLength(0))
        )

        return ZStack {
            certificationBackground

            Color.black.opacity(0.28)

            VStack(spacing: 20) {
                Text("TAKE CERTIFICATION")
                    .font(.system(size: 27, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0.25, green: 0.12, blue: 0.04))

                Text(
                    "Your certification session includes "
                        + "\(certificationWorkflow.configuration.attemptCount) attempts."
                )
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.34, green: 0.20, blue: 0.09))
                .multilineTextAlignment(.center)

                Text(
                    "Score \(certificationTargetScore) points to earn certification."
                )
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.34, green: 0.20, blue: 0.09))
                .multilineTextAlignment(.center)

                if let message = availabilityMessage(for: availability) {
                    Text(message)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 14) {
                    Button(action: returnToMenu) {
                        Text("BACK")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 0.28, green: 0.17, blue: 0.08))
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(Color.white.opacity(0.78))
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)

                    Button(action: startCertification) {
                        Text("GO • \(price)")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(
                                availability.canBegin
                                    ? Color(red: 0.12, green: 0.57, blue: 0.25)
                                    : Color.gray
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
            .frame(maxWidth: 350)
            .background(
                Color(red: 1.00, green: 0.91, blue: 0.69)
                    .opacity(0.97)
            )
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28)
                    .stroke(
                        Color(red: 0.56, green: 0.22, blue: 0.05),
                        lineWidth: 5
                    )
            }
            .shadow(color: .black.opacity(0.42), radius: 10, y: 6)
            .padding(.horizontal, 20)
        }
    }

    private var preliminaryView: some View {
        ZStack {
            certificationBackground

            Color.black.opacity(0.16)

            VStack {
                if !preliminaryTitle.isEmpty {
                    Text(preliminaryTitle)
                        .font(.system(size: 44, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 30)
                        .padding(.vertical, 12)
                        .background(Color.black.opacity(0.48))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .overlay {
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color.white.opacity(0.92), lineWidth: 3)
                        }
                        .shadow(color: .black.opacity(0.55), radius: 8, y: 4)
                        .opacity(introOpacity)
                        .padding(.top, 105)
                }

                Spacer()
            }
        }
        .task {
            await runPreliminaryStage()
        }
    }

    private var preliminaryTitle: String {
        guard let mode else {
            return ""
        }
        return behavior(for: mode, score: nil).preliminaryTitle
    }

    private var tutorial: Tutorial {
        CertificationTutorialCatalog.tutorial(for: gameConfiguration)
    }

    private var tutorialView: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let step = tutorial.steps[tutorialStepIndex]
            let isFirstStep = tutorialStepIndex == 0
            let isLastStep = tutorialStepIndex == tutorial.steps.count - 1

            ZStack {
                if let tutorialScene {
                    SpriteView(
                        scene: tutorialScene,
                        options: [.ignoresSiblingOrder]
                    )
                    .id(tutorialStepIndex)
                } else {
                    certificationBackground
                }

                Color.black.opacity(0.10)

                Image("guide")
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width * 0.42)
                    .position(
                        x: size.width * 0.20 - 15,
                        y: size.height * 0.86 + 15
                    )
                    .allowsHitTesting(false)

                ZStack {
                    Image("speech_bubble")
                        .resizable()
                        .scaledToFit()

                    VStack(spacing: 8) {
                        Text(step.text)
                            .font(
                                .system(
                                    size: 14,
                                    weight: .semibold,
                                    design: .rounded
                                )
                            )
                            .foregroundStyle(
                                Color(red: 0.25, green: 0.12, blue: 0.04)
                            )
                            .multilineTextAlignment(.center)
                            .lineSpacing(1)
                            .minimumScaleFactor(0.82)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        HStack(spacing: 7) {
                            if !isFirstStep {
                                tutorialButton(
                                    title: "Back",
                                    color: Color(red: 0.46, green: 0.35, blue: 0.24),
                                    action: previousTutorialStep
                                )
                            }

                            tutorialButton(
                                title: "End",
                                color: Color(red: 0.63, green: 0.18, blue: 0.12),
                                action: endTutorial
                            )

                            if !isLastStep {
                                tutorialButton(
                                    title: "Next",
                                    color: Color(red: 0.12, green: 0.57, blue: 0.25),
                                    action: advanceTutorial
                                )
                            }
                        }
                        .frame(height: 30)
                    }
                    .padding(.leading, size.width * 0.13)
                    .padding(.trailing, size.width * 0.035)
                    .padding(.top, size.height * 0.018 + 5)
                    .padding(.bottom, size.height * 0.016)
                }
                .frame(
                    width: size.width * 0.76 - 10,
                    height: (size.width * 0.76 - 10) * 478 / 850
                )
                .position(
                    x: size.width * 0.62 + 5,
                    y: size.height * 0.85
                )
            }
        }
    }

    private var certificationBackground: some View {
        Image(productDefinition.backgroundAssetName)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
    }

    private func menuButton(
        title: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.white.opacity(0.9), lineWidth: 3)
                }
                .shadow(color: .black.opacity(0.28), radius: 4, y: 3)
        }
        .buttonStyle(.plain)
    }

    private func startTutorial() {
        tutorialStepIndex = 0
        applyTutorialSceneInstruction(for: 0)
        mode = nil
        completedScore = nil
        stage = .tutorial
    }

    private func startPractice() {
        start(mode: .practice)
    }

    private func showCertificationForm() {
        stage = .certificationForm
    }

    private func returnToMenu() {
        mode = nil
        completedScore = nil
        stage = .menu
    }

    private func tutorialButton(
        title: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func previousTutorialStep() {
        guard tutorialStepIndex > 0 else {
            return
        }
        let previousStepIndex = tutorialStepIndex - 1
        tutorialStepIndex = previousStepIndex
        applyTutorialSceneInstruction(for: previousStepIndex)
    }

    private func advanceTutorial() {
        guard tutorialStepIndex < tutorial.steps.count - 1 else {
            endTutorial()
            return
        }
        let nextStepIndex = tutorialStepIndex + 1
        tutorialStepIndex = nextStepIndex
        applyTutorialSceneInstruction(for: nextStepIndex)
    }

    private func endTutorial() {
        tutorialStepIndex = 0
        tutorialScene = nil
        returnToMenu()
    }

    private func applyTutorialSceneInstruction(for stepIndex: Int) {
        switch tutorial.steps[stepIndex].sceneInstruction {
        case .keepCurrent:
            break

        case let .showScene(id):
            switch id {
            case "pie-scorecard":
                tutorialScene = PieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .scorecard
                )

            case "smoothie-scorecard":
                tutorialScene = SmoothieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .scorecard
                )

            case "hotdog-study-orders":
                tutorialScene = HotDogCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .studyOrders,
                    correctOrderPoints: hotDogScoring.correct,
                    incorrectOrderPoints: hotDogScoring.incorrect
                )

            case "certification-background":
                tutorialScene = nil

            default:
                assertionFailure("Unknown tutorial scene: \(id)")
                tutorialScene = nil
            }

        case let .playDemonstration(id):
            switch id {
            case "pie-moving-flame":
                tutorialScene = PieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .movingFlame
                )

            case "pie-follow-flame":
                tutorialScene = PieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .followFlame
                )

            case "pie-cooking-meter":
                tutorialScene = PieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .cookingMeter
                )

            case "pie-remove-pie":
                tutorialScene = PieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .removePie
                )

            case "pie-overcook":
                tutorialScene = PieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .overcookPie
                )

            case "pie-spark-hits":
                tutorialScene = PieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .sparkHits
                )

            case "smoothie-observe-recipe":
                tutorialScene = SmoothieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .observeRecipe
                )

            case "smoothie-select-flavors":
                tutorialScene = SmoothieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .selectFlavors
                )

            case "smoothie-perfect-pour":
                tutorialScene = SmoothieCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .perfectPour
                )

            case "hotdog-build-orders":
                tutorialScene = HotDogCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .buildOrders,
                    correctOrderPoints: hotDogScoring.correct,
                    incorrectOrderPoints: hotDogScoring.incorrect
                )

            case "hotdog-results":
                tutorialScene = HotDogCertificationTutorialScene(
                    size: CGSize(width: 390, height: 844),
                    presentation: .results,
                    correctOrderPoints: hotDogScoring.correct,
                    incorrectOrderPoints: hotDogScoring.incorrect
                )

            default:
                assertionFailure("Unknown tutorial demonstration: \(id)")
                tutorialScene = nil
            }
        }
    }

    private var hotDogScoring: (correct: Int, incorrect: Int) {
        guard case let .hotDogs(configuration) = gameConfiguration else {
            assertionFailure("Hot Dog tutorial requested for another product")
            return (5, -2)
        }
        return (
            configuration.correctOrderPoints,
            configuration.incorrectOrderPoints
        )
    }

    private func startCertification() {
        let availability = certificationWorkflow.availability()
        guard availability.canBegin else {
            unavailableMessage = availabilityMessage(for: availability)
            return
        }

        attemptNumber = 1
        start(mode: .certification)
    }

    private func start(mode: Mode) {
        self.mode = mode
        completedScore = nil
        introOpacity = 1
        stage = .preliminary
    }

    @MainActor
    private func runPreliminaryStage() async {
        guard let preliminaryMode = mode else {
            return
        }

        do {
            try await Task.sleep(nanoseconds: 700_000_000)
        } catch {
            return
        }

        withAnimation(.easeOut(duration: 0.8)) {
            introOpacity = 0
        }

        do {
            try await Task.sleep(nanoseconds: 800_000_000)
        } catch {
            return
        }

        guard stage == .preliminary,
              mode == preliminaryMode else {
            return
        }

        scene = productDefinition.makeScene(
            CGSize(width: 390, height: 844),
            gameConfiguration,
            handleSceneFinished
        )
        stage = .gameplay
    }

    private func availabilityMessage(
        for availability: CertificationAvailability
    ) -> String? {
        switch availability {
        case .available:
            return nil
        case .unavailable(.firstMonthOfGame):
            return "Certification becomes available next month. Focus on getting your business established first."
        case .unavailable(.alreadyAttemptedThisMonth):
            return "You have already attempted certification this month. Try again next month."
        case let .unavailable(.locationLevelRequired(requiredTier)):
            return "Certification level \(certificationWorkflow.configuration.level.rawValue) is available at location level \(requiredTier.rawValue)."
        case .unavailable(.alreadyCertifiedThisOperatingPeriod):
            return "You have already earned a certification during this operating period."
        case .unavailable(.insufficientFunds):
            return "You do not have enough money for this certification."
        case .unavailable(.operatingReserveRequired):
            return "Keep enough money available to operate your business."
        }
    }

    private static func definition(
        for productID: ProductID
    ) -> ProductCertificationDefinition {
        switch productID {
        case .pies:
            return ProductCertificationDefinition(
                backgroundAssetName: "pie_certification_background",
                makeScene: { size, configuration, onFinished in
                    guard case let .pies(pieConfiguration) = configuration else {
                        preconditionFailure("Expected Pie game configuration.")
                    }
                    return PieCertificationScene(
                        size: size,
                        configuration: pieConfiguration,
                        onFinished: onFinished
                    )
                }
            )

        case .smoothies:
            return ProductCertificationDefinition(
                backgroundAssetName: "smoothie_certification_background",
                makeScene: { size, configuration, onFinished in
                    guard case let .smoothies(smoothieConfiguration) =
                        configuration else {
                        preconditionFailure(
                            "Expected Smoothie game configuration."
                        )
                    }
                    return SmoothieCertificationScene(
                        size: size,
                        configuration: smoothieConfiguration,
                        onFinished: onFinished
                    )
                }
            )

        case .hotDogs:
            return ProductCertificationDefinition(
                backgroundAssetName: "hotdog_certification_background",
                makeScene: { size, configuration, onFinished in
                    guard case let .hotDogs(hotDogConfiguration) =
                        configuration else {
                        preconditionFailure(
                            "Expected Hot Dog game configuration."
                        )
                    }
                    return HotDogCertificationScene(
                        size: size,
                        configuration: hotDogConfiguration,
                        onFinished: onFinished
                    )
                }
            )
        }
    }

    private func handleSceneFinished(score: Int) {
        completedScore = score
        stage = .result
    }

    private var certificationTargetScore: Int {
        switch gameConfiguration {
        case let .hotDogs(configuration):
            configuration.targetScore
        case let .smoothies(configuration):
            configuration.targetScore
        case let .pies(configuration):
            configuration.targetScore
        }
    }

    private func resultModal(score: Int, mode: Mode) -> some View {
        let behavior = behavior(for: mode, score: score)

        return ZStack {
            Color.black.opacity(0.52)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Text(behavior.resultTitle)
                    .font(.system(size: 27, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0.25, green: 0.12, blue: 0.04))
                    .multilineTextAlignment(.center)

                if behavior.showsScore {
                    Text("SCORE: \(score)")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(Color(red: 0.34, green: 0.20, blue: 0.09))
                }

                if behavior.offersRetry {
                    Text("Would you like to retry?")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.34, green: 0.20, blue: 0.09))
                }

                HStack(spacing: 14) {
                    Button(action: exitSession) {
                        decisionButtonLabel(
                            title: "EXIT",
                            color: Color(red: 0.58, green: 0.15, blue: 0.10)
                        )
                    }
                    .buttonStyle(.plain)

                    if behavior.offersRetry {
                        Button(action: retrySession) {
                            decisionButtonLabel(
                                title: "RETRY",
                                color: Color(red: 0.12, green: 0.57, blue: 0.25)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
            .frame(maxWidth: 340)
            .background(Color(red: 1.00, green: 0.91, blue: 0.69))
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28)
                    .stroke(
                        Color(red: 0.56, green: 0.22, blue: 0.05),
                        lineWidth: 5
                    )
            }
            .shadow(color: .black.opacity(0.42), radius: 10, y: 6)
            .padding(.horizontal, 24)
        }
    }

    private func behavior(for mode: Mode, score: Int?) -> ModeBehavior {
        switch mode {
        case .practice:
            return ModeBehavior(
                preliminaryTitle: "PRACTICE",
                resultTitle: "PRACTICE COMPLETE",
                showsScore: true,
                offersRetry: true,
                incrementsAttemptOnRetry: false,
                reportsCertificationResult: false
            )

        case .certification:
            let passed = score.map { $0 >= certificationTargetScore } ?? false
            let hasAnotherAttempt = attemptNumber
                < certificationWorkflow.configuration.attemptCount
            let resultTitle: String
            if passed {
                resultTitle = "CONGRATULATIONS!"
            } else if hasAnotherAttempt {
                resultTitle = "ATTEMPT \(attemptNumber) COMPLETE"
            } else {
                resultTitle = "CERTIFICATION NOT EARNED"
            }

            return ModeBehavior(
                preliminaryTitle: "ATTEMPT \(attemptNumber)",
                resultTitle: resultTitle,
                showsScore: true,
                offersRetry: score != nil && !passed && hasAnotherAttempt,
                incrementsAttemptOnRetry: true,
                reportsCertificationResult: true
            )
        }
    }

    private func decisionButtonLabel(title: String, color: Color) -> some View {
        Text(title)
            .font(.system(size: 18, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 17))
    }

    private func retrySession() {
        guard let mode else {
            return
        }

        let behavior = behavior(for: mode, score: completedScore)

        completedScore = nil
        introOpacity = 1

        if behavior.incrementsAttemptOnRetry {
            attemptNumber += 1
        }

        stage = .preliminary
    }

    private func exitSession() {
        let score = completedScore ?? 0

        if let mode,
           behavior(for: mode, score: score).reportsCertificationResult {
            let passed = score >= certificationTargetScore
            onCertificationFinished(passed)
        }

        completedScore = nil
        onClose()
    }

    private func handleClose() {
        if stage == .result {
            exitSession()
        } else {
            onClose()
        }
    }
}
