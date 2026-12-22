import Foundation
import Observation

enum SequentialTutorialScreen: Equatable {
    case prep
    case ingredientPurchase
}

/// Describes what should appear behind the guide when a sequential step begins.
enum SequentialTutorialInstruction: Equatable {
    case keepCurrent
    case showScreen(SequentialTutorialScreen)
    case showScene(id: String)
    case playDemonstration(id: String)
}

struct SequentialTutorialNavigation: Equatable {
    let allowsBack: Bool
    let allowsNext: Bool
    let allowsEnd: Bool
    let allowsNextOnFinalStep: Bool

    static let standard = SequentialTutorialNavigation(
        allowsBack: true,
        allowsNext: true,
        allowsEnd: true,
        allowsNextOnFinalStep: false
    )

    static let forwardOnly = SequentialTutorialNavigation(
        allowsBack: false,
        allowsNext: true,
        allowsEnd: true,
        allowsNextOnFinalStep: false
    )

    static let forwardOnlyToCompletion = SequentialTutorialNavigation(
        allowsBack: false,
        allowsNext: true,
        allowsEnd: true,
        allowsNextOnFinalStep: true
    )

    static let externallyDriven = SequentialTutorialNavigation(
        allowsBack: false,
        allowsNext: false,
        allowsEnd: false,
        allowsNextOnFinalStep: false
    )
}

enum TutorialGuideBubbleSize: Equatable {
    case standard
    case compact
}

struct SequentialTutorialStep: Identifiable, Equatable {
    let id: String
    let text: String
    let instruction: SequentialTutorialInstruction
    let navigation: SequentialTutorialNavigation
    let bubbleSize: TutorialGuideBubbleSize

    init(
        id: String,
        text: String,
        instruction: SequentialTutorialInstruction = .keepCurrent,
        navigation: SequentialTutorialNavigation = .standard,
        bubbleSize: TutorialGuideBubbleSize = .standard
    ) {
        self.id = id
        self.text = text
        self.instruction = instruction
        self.navigation = navigation
        self.bubbleSize = bubbleSize
    }
}

struct SequentialTutorial: Equatable {
    let id: String
    let steps: [SequentialTutorialStep]

    init(id: String, steps: [SequentialTutorialStep]) {
        precondition(
            !steps.isEmpty,
            "A sequential tutorial must contain at least one step."
        )
        self.id = id
        self.steps = steps
    }
}

enum SequentialTutorialControlBehavior: Equatable {
    case normal
    case disabled
    case advance
    case back
    case performThenAdvance

    var isDisabled: Bool {
        self == .disabled
    }
}

enum SequentialTutorialTransition: Equatable {
    case none
    case stepChanged(Int)
    case ended
}

@Observable
@MainActor
final class SequentialTutorialSession {
    let tutorial: SequentialTutorial
    private(set) var stepIndex: Int
    private(set) var isActive: Bool

    init(
        tutorial: SequentialTutorial,
        stepIndex: Int = 0,
        isActive: Bool = true
    ) {
        precondition(tutorial.steps.indices.contains(stepIndex))
        self.tutorial = tutorial
        self.stepIndex = stepIndex
        self.isActive = isActive
    }

    var currentStep: SequentialTutorialStep {
        tutorial.steps[stepIndex]
    }

    @discardableResult
    func advance() -> SequentialTutorialTransition {
        guard isActive, currentStep.navigation.allowsNext else {
            return .none
        }

        let nextIndex = stepIndex + 1
        if tutorial.steps.indices.contains(nextIndex) {
            stepIndex = nextIndex
            return .stepChanged(nextIndex)
        }

        guard currentStep.navigation.allowsNextOnFinalStep else {
            return .none
        }

        isActive = false
        return .ended
    }

    @discardableResult
    func goBack() -> SequentialTutorialTransition {
        guard isActive,
              currentStep.navigation.allowsBack,
              stepIndex > 0 else {
            return .none
        }

        stepIndex -= 1
        return .stepChanged(stepIndex)
    }

    func end() {
        isActive = false
    }

    func restart() {
        stepIndex = 0
        isActive = true
    }

    @discardableResult
    func perform(
        _ behavior: SequentialTutorialControlBehavior,
        normalAction: () -> Void = {}
    ) -> SequentialTutorialTransition {
        switch behavior {
        case .normal:
            normalAction()
            return .none

        case .disabled:
            return .none

        case .advance:
            return advance()

        case .back:
            return goBack()

        case .performThenAdvance:
            normalAction()
            return advance()
        }
    }
}
