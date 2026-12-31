import Foundation

struct CertificationTutorialCatalog {
    static func tutorial(
        for configuration: CertificationGameConfiguration
    ) -> SequentialTutorial {
        switch configuration {
        case let .hotDogs(configuration):
            hotDogTutorial(configuration: configuration)

        case let .smoothies(configuration):
            smoothieTutorial(configuration: configuration)

        case let .pies(configuration):
            pieTutorial(configuration: configuration)

        case .hotCocoa:
            hotCocoaTutorial()
        }
    }

    private static func hotCocoaTutorial() -> SequentialTutorial {
        typealias DropKind = HotCocoaCertificationGameConfiguration.DropKind
        let marshmallowPoints = DropKind.marshmallow.points
        let obstaclePenalty = abs(DropKind.carrot.points)

        return SequentialTutorial(
            id: "hot-cocoa-certification",
            steps: [
                SequentialTutorialStep(
                    id: "introduction",
                    text: "The key to great Hot Cocoa is marshmallows. The more, the better.",
                    instruction: .showScene(id: "hot-cocoa-background")
                ),
                SequentialTutorialStep(
                    id: "move-mug",
                    text: "Tap and drag to move the mug.",
                    instruction: .playDemonstration(id: "hot-cocoa-move-mug")
                ),
                SequentialTutorialStep(
                    id: "catch-marshmallows",
                    text: "Collect as many marshmallows as you can before time runs out, but beware of other items!",
                    instruction: .playDemonstration(id: "hot-cocoa-falling-items")
                ),
                SequentialTutorialStep(
                    id: "scoring",
                    text: "Get \(marshmallowPoints) points for every marshmallow you collect, but lose \(obstaclePenalty) point for catching anything else.",
                    instruction: .showScene(id: "hot-cocoa-scorecard")
                )
            ]
        )
    }

    private static func hotDogTutorial(
        configuration: HotDogCertificationGameConfiguration
    ) -> SequentialTutorial {
        let incorrectPenalty = abs(configuration.incorrectOrderPoints)

        return SequentialTutorial(
            id: "hot-dog-certification",
            steps: [
                SequentialTutorialStep(
                    id: "introduction",
                    text: "To succeed as a Hot Dog Stand Manager, you must take and complete multiple orders in a fast-paced environment.",
                    instruction: .showScene(
                        id: "certification-background"
                    )
                ),
                SequentialTutorialStep(
                    id: "study-orders",
                    text: "First, study the order cards. Memorize the toppings on each hot dog, then tap Start Building when you are ready. The timer keeps running while you study.",
                    instruction: .showScene(
                        id: "hotdog-study-orders"
                    )
                ),
                SequentialTutorialStep(
                    id: "build-orders",
                    text: "The order cards will turn over. Select a hot dog, then tap the toppings needed to recreate an order. Finish all the hot dogs you can before submitting the round.",
                    instruction: .playDemonstration(
                        id: "hotdog-build-orders"
                    )
                ),
                SequentialTutorialStep(
                    id: "scoring",
                    text: "Each correct hot dog earns \(configuration.correctOrderPoints) points, and each incorrect hot dog loses \(incorrectPenalty). Match the orders in any order.",
                    instruction: .playDemonstration(
                        id: "hotdog-results"
                    )
                )
            ]
        )
    }

    private static func smoothieTutorial(
        configuration: SmoothieCertificationGameConfiguration
    ) -> SequentialTutorial {
        let scoring = SmoothieCertificationScene.standardScoring
        let moderatePourPenalty = abs(scoring.badPourPoints)
        let spillPenalty = abs(scoring.spillPoints)

        return SequentialTutorial(
            id: "smoothie-certification",
            steps: [
                SequentialTutorialStep(
                    id: "introduction",
                    text: "The secret to serving smoothies is getting the perfect pour. In this certification, you will be tested on your pouring precision.",
                    instruction: .showScene(
                        id: "certification-background"
                    )
                ),
                SequentialTutorialStep(
                    id: "read-recipes",
                    text: "Observe the cups as they pass through on the conveyor. Notice the recipe on each cup.",
                    instruction: .playDemonstration(
                        id: "smoothie-observe-recipe"
                    )
                ),
                SequentialTutorialStep(
                    id: "select-flavors",
                    text: "Tap the flavors on the fountain to match the incoming cup. Some may have more than one flavor.",
                    instruction: .playDemonstration(
                        id: "smoothie-select-flavors"
                    )
                ),
                SequentialTutorialStep(
                    id: "pour",
                    text: "When the cup approaches the spout, hold the lever to pour. Time it just right to reach the line without going over.",
                    instruction: .playDemonstration(
                        id: "smoothie-perfect-pour"
                    )
                ),
                SequentialTutorialStep(
                    id: "scoring",
                    text: "A perfect pour earns \(scoring.perfectPourPoints) points. A good pour earns \(scoring.goodPourPoints) points, while a moderate pour loses \(moderatePourPenalty) points. Every spill loses \(spillPenalty) point.",
                    instruction: .showScene(
                        id: "smoothie-scorecard"
                    )
                )
            ]
        )
    }

    private static func pieTutorial(
        configuration: PieCertificationGameConfiguration
    ) -> SequentialTutorial {
        let scoring = PieCertificationScene.standardScoring
        let rawOrBurnedPenalty = abs(scoring.rawPiePoints)
        let sparkPenalty = abs(scoring.sparkHitPoints)

        return SequentialTutorial(
            id: "pie-certification",
            steps: [
                SequentialTutorialStep(
                    id: "introduction",
                    text: "Baking is an art as much as it is a science. To earn this certification, use your instincts to get the perfect bake.",
                    instruction: .showScene(
                        id: "certification-background"
                    )
                ),
                SequentialTutorialStep(
                    id: "moving-flame",
                    text: "The flame moves around inside the oven.",
                    instruction: .playDemonstration(
                        id: "pie-moving-flame"
                    )
                ),
                SequentialTutorialStep(
                    id: "follow-fire",
                    text: "Tap and hold the pie, then drag it to follow the flame and cook the pie.",
                    instruction: .playDemonstration(
                        id: "pie-follow-flame"
                    )
                ),
                SequentialTutorialStep(
                    id: "cooking-progress",
                    text: "The meter above the oven shows the pie's cooking progress.",
                    instruction: .playDemonstration(
                        id: "pie-cooking-meter"
                    )
                ),
                SequentialTutorialStep(
                    id: "remove-pie",
                    text: "When the pie is fully cooked, drag it to the removal hatch and release it.",
                    instruction: .playDemonstration(
                        id: "pie-remove-pie"
                    )
                ),
                SequentialTutorialStep(
                    id: "avoid-overcooking",
                    text: "Be careful not to leave the pie in the oven too long, or it will burn.",
                    instruction: .playDemonstration(
                        id: "pie-overcook"
                    )
                ),
                SequentialTutorialStep(
                    id: "avoid-sparks",
                    text: "Watch out for sparks. Sparks damage the pie, and three spark hits will burn it.",
                    instruction: .playDemonstration(
                        id: "pie-spark-hits"
                    )
                ),
                SequentialTutorialStep(
                    id: "scoring",
                    text: "A perfectly cooked pie earns \(scoring.perfectPiePoints) points. A well-cooked pie earns \(scoring.goodPiePoints) points. Raw or burnt pies lose \(rawOrBurnedPenalty) points. Each spark hit loses \(sparkPenalty) point unless three sparks burn the pie.",
                    instruction: .showScene(
                        id: "pie-scorecard"
                    )
                )
            ]
        )
    }
}
