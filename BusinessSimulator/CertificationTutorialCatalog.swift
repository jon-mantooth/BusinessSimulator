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
                    text: "Each correct hot dog earns \(configuration.correctOrderPoints) points, and each incorrect hot dog loses \(incorrectPenalty). Match the orders in any order.",
                    sceneInstruction: .playDemonstration(
                        id: "hotdog-results"
                    )
                )
            ]
        )
    }

    private static func smoothieTutorial(
        configuration: SmoothieCertificationGameConfiguration
    ) -> Tutorial {
        let scoring = SmoothieCertificationScene.standardScoring
        let moderatePourPenalty = abs(scoring.badPourPoints)
        let spillPenalty = abs(scoring.spillPoints)

        return Tutorial(
            id: "smoothie-certification",
            steps: [
                TutorialStep(
                    id: "introduction",
                    text: "The secret to serving smoothies is getting the perfect pour. In this certification, you will be tested on your pouring precision.",
                    sceneInstruction: .showScene(
                        id: "certification-background"
                    )
                ),
                TutorialStep(
                    id: "read-recipes",
                    text: "Observe the cups as they pass through on the conveyor. Notice the recipe on each cup.",
                    sceneInstruction: .playDemonstration(
                        id: "smoothie-observe-recipe"
                    )
                ),
                TutorialStep(
                    id: "select-flavors",
                    text: "Tap the flavors on the fountain to match the incoming cup. Some may have more than one flavor.",
                    sceneInstruction: .playDemonstration(
                        id: "smoothie-select-flavors"
                    )
                ),
                TutorialStep(
                    id: "pour",
                    text: "When the cup approaches the spout, hold the lever to pour. Time it just right to reach the line without going over.",
                    sceneInstruction: .playDemonstration(
                        id: "smoothie-perfect-pour"
                    )
                ),
                TutorialStep(
                    id: "scoring",
                    text: "A perfect pour earns \(scoring.perfectPourPoints) points. A good pour earns \(scoring.goodPourPoints) points, while a moderate pour loses \(moderatePourPenalty) points. Every spill loses \(spillPenalty) point.",
                    sceneInstruction: .showScene(
                        id: "smoothie-scorecard"
                    )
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
