import Foundation

/// Describes what the scene behind the guide should do when a step begins.
/// The first tutorial uses a static background, but the additional cases leave
/// room for the guided demonstrations discussed in the tutorial design.
enum TutorialSceneInstruction: Equatable {
    case keepCurrent
    case showScene(id: String)
    case playDemonstration(id: String)
}

struct TutorialStep: Identifiable, Equatable {
    let id: String
    let text: String
    let sceneInstruction: TutorialSceneInstruction

    init(
        id: String,
        text: String,
        sceneInstruction: TutorialSceneInstruction = .keepCurrent
    ) {
        self.id = id
        self.text = text
        self.sceneInstruction = sceneInstruction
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
