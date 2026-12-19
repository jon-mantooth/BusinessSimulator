import Foundation

struct IntroTutorialCatalog {
    static let tutorial = Tutorial(
        id: "game-introduction",
        steps: [
            TutorialStep(
                id: "introduction",
                text: "Hi, I'm Gus! I hear you're starting a food production business? Well, I'm your man! I can walk you through all the ins and outs to ensure a successful journey!",
                sceneInstruction: .showScene(id: "pie-kitchen"),
                navigation: .forwardOnly
            ),
            TutorialStep(
                id: "serve-customers",
                text: "This is a great business to be in right now. You get to serve delicious food to smiling faces,",
                sceneInstruction: .playDemonstration(
                    id: "neighborhood-sales"
                ),
                navigation: .forwardOnly
            ),
            TutorialStep(
                id: "build-kitchen",
                text: "Build up your kitchen as you grow,",
                sceneInstruction: .playDemonstration(
                    id: "pie-kitchen-growth"
                ),
                navigation: .forwardOnly
            ),
            TutorialStep(
                id: "earn-certifications",
                text: "Hone your skills and increase your popularity by earning certifications,",
                sceneInstruction: .playDemonstration(
                    id: "pie-certification-teaser"
                ),
                navigation: .forwardOnly
            ),
            TutorialStep(
                id: "expand-citywide",
                text: "Expand your business throughout the city,",
                sceneInstruction: .showScene(id: "location-map"),
                navigation: .forwardOnly
            ),
            // TODO: Replace the temporary pie-kitchen background with the
            // interactive PropertyMapView globe after the property-purchase
            // feature is merged into main.
            TutorialStep(
                id: "world-domination",
                text: "Even world domination!",
                sceneInstruction: .showScene(id: "pie-kitchen"),
                navigation: .forwardOnly
            ),
            TutorialStep(
                id: "choose-product",
                text: "Sorry, I'm getting ahead of myself. Let's start by choosing your product.",
                sceneInstruction: .showScene(id: "pie-kitchen"),
                navigation: .forwardOnlyToCompletion
            )
        ]
    )

    static let productSelectionGuide = Tutorial(
        id: "product-selection-guide",
        steps: [
            TutorialStep(
                id: "choose-product",
                text: "Choose a product for your business.",
                navigation: .externallyDriven,
                bubbleSize: .compact
            )
        ]
    )
}
