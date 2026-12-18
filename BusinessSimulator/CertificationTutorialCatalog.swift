import Foundation

struct CertificationTutorialCatalog {
    static func tutorial(
        for configuration: CertificationGameConfiguration
    ) -> Tutorial {
        switch configuration {
        case let .hotDogs(configuration):
            hotDogTutorial(configuration: configuration)

        case let .smoothies(configuration):
            smoothieTutorial(configuration: configuration)

        case let .pies(configuration):
            pieTutorial(configuration: configuration)
        }
    }

    private static func hotDogTutorial(
        configuration: HotDogCertificationGameConfiguration
    ) -> Tutorial {
        let incorrectPenalty = abs(configuration.incorrectOrderPoints)

        return Tutorial(
            id: "hot-dog-certification",
            steps: [
                TutorialStep(
                    id: "introduction",
                    text: "To succeed as a Hot Dog Stand Manager, you must take and complete multiple orders in a fast-paced environment.",
                    sceneInstruction: .showScene(
                        id: "certification-background"
                    )
                ),
                TutorialStep(
                    id: "study-orders",
                    text: "First, study the order cards. Memorize the toppings on each hot dog, then tap Start Building when you are ready. The timer keeps running while you study.",
                    sceneInstruction: .showScene(
                        id: "hotdog-study-orders"
                    )
                ),
                TutorialStep(
                    id: "build-orders",
                    text: "The order cards will turn over. Select a hot dog, then tap the toppings needed to recreate an order. Finish all the hot dogs you can before submitting the round.",
                    sceneInstruction: .playDemonstration(
                        id: "hotdog-build-orders"
                    )
                ),
                TutorialStep(
                    id: "scoring",
                    text: "Each correct hot dog earns \(configuration.correctOrderPoints) points, and each incorrect hot dog loses \(incorrectPenalty). Match the orders in any order and reach \(configuration.targetScore) points to earn certification.",
                    sceneInstruction: .showScene(
                        id: "certification-background"
                    )
                )
            ]
        )
    }

    private static func smoothieTutorial(
        configuration: SmoothieCertificationGameConfiguration
    ) -> Tutorial {
        Tutorial(
            id: "smoothie-certification",
            steps: [
                TutorialStep(
                    id: "introduction",
                    text: "Read the recipe on each approaching cup and prepare as many accurate smoothies as you can before time expires."
                ),
                TutorialStep(
                    id: "select-flavors",
                    text: "Select every flavor shown on the cup. Watch the next cup while you work so you can prepare its flavors quickly."
                ),
                TutorialStep(
                    id: "pour",
                    text: "Hold the lever while the cup is below the spout. Release it near the fill line and avoid pouring outside the cup."
                ),
                TutorialStep(
                    id: "scoring",
                    text: "Accurate flavors and careful pours build your score. Reach \(configuration.targetScore) points to earn certification."
                )
            ]
        )
    }

    private static func pieTutorial(
        configuration: PieCertificationGameConfiguration
    ) -> Tutorial {
        let duration = Int(configuration.attemptDuration.rounded())

        return Tutorial(
            id: "pie-certification",
            steps: [
                TutorialStep(
                    id: "introduction",
                    text: "Cook as many pies as you can in \(duration) seconds. Follow the heat carefully and remove each pie at the right moment."
                ),
                TutorialStep(
                    id: "follow-fire",
                    text: "Move the pie over the strongest part of the flame. Staying near the heat cooks it faster, but leaving it too long will burn it."
                ),
                TutorialStep(
                    id: "avoid-sparks",
                    text: "Watch for warning sparks and move the pie away before they land. Three spark hits will completely burn a pie."
                ),
                TutorialStep(
                    id: "scoring",
                    text: "Remove each pie when its cooking meter reaches the ideal range. Reach \(configuration.targetScore) points to earn certification."
                )
            ]
        )
    }
}
