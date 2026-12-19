import Foundation

/// Describes what the scene behind the guide should do when a step begins.
/// The first tutorial uses a static background, but the additional cases leave
/// room for the guided demonstrations discussed in the tutorial design.
enum TutorialSceneInstruction: Equatable {
    case keepCurrent
    case showScene(id: String)
    case playDemonstration(id: String)
}

struct TutorialNavigation: Equatable {
    let allowsBack: Bool
    let allowsNext: Bool
    let allowsEnd: Bool
    let allowsNextOnFinalStep: Bool

    static let standard = TutorialNavigation(
        allowsBack: true,
        allowsNext: true,
        allowsEnd: true,
        allowsNextOnFinalStep: false
    )

    static let forwardOnly = TutorialNavigation(
        allowsBack: false,
        allowsNext: true,
        allowsEnd: true,
        allowsNextOnFinalStep: false
    )

    static let forwardOnlyToCompletion = TutorialNavigation(
        allowsBack: false,
        allowsNext: true,
        allowsEnd: true,
        allowsNextOnFinalStep: true
    )

    static let externallyDriven = TutorialNavigation(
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

struct TutorialStep: Identifiable, Equatable {
    let id: String
    let text: String
    let sceneInstruction: TutorialSceneInstruction
    let navigation: TutorialNavigation
    let bubbleSize: TutorialGuideBubbleSize

    init(
        id: String,
        text: String,
        sceneInstruction: TutorialSceneInstruction = .keepCurrent,
        navigation: TutorialNavigation = .standard,
        bubbleSize: TutorialGuideBubbleSize = .standard
    ) {
        self.id = id
        self.text = text
        self.sceneInstruction = sceneInstruction
        self.navigation = navigation
        self.bubbleSize = bubbleSize
    }
}

struct Tutorial: Equatable {
    let id: String
    let steps: [TutorialStep]

    init(id: String, steps: [TutorialStep]) {
        precondition(!steps.isEmpty, "A tutorial must contain at least one step.")
        self.id = id
        self.steps = steps
    }
}
