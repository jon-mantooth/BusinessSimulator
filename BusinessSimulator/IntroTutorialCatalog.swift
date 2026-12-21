import Foundation

struct IntroTutorialCatalog {
    static let tutorial = SequentialTutorial(
        id: "game-introduction",
        steps: [
            SequentialTutorialStep(
                id: "introduction",
                text: "Hi, I'm Gus! I hear you're starting a food production business? Well, I'm your man! I can walk you through all the ins and outs to ensure a successful journey!",
                instruction: .showScene(id: "pie-kitchen"),
                navigation: .forwardOnly
            ),
            SequentialTutorialStep(
                id: "serve-customers",
                text: "This is a great business to be in right now. You get to serve delicious food to smiling faces,",
                instruction: .playDemonstration(
                    id: "neighborhood-sales"
                ),
                navigation: .forwardOnly
            ),
            SequentialTutorialStep(
                id: "build-kitchen",
                text: "Build up your kitchen as you grow,",
                instruction: .playDemonstration(
                    id: "pie-kitchen-growth"
                ),
                navigation: .forwardOnly
            ),
            SequentialTutorialStep(
                id: "earn-certifications",
                text: "Hone your skills and increase your popularity by earning certifications,",
                instruction: .playDemonstration(
                    id: "pie-certification-teaser"
                ),
                navigation: .forwardOnly
            ),
            SequentialTutorialStep(
                id: "expand-citywide",
                text: "Expand your business throughout the city,",
                instruction: .showScene(id: "location-map"),
                navigation: .forwardOnly
            ),
            // TODO: Replace the temporary pie-kitchen background with the
            // interactive PropertyMapView globe after the property-purchase
            // feature is merged into main.
            SequentialTutorialStep(
                id: "world-domination",
                text: "Even world domination!",
                instruction: .showScene(id: "pie-kitchen"),
                navigation: .forwardOnly
            ),
            SequentialTutorialStep(
                id: "choose-product",
                text: "Sorry, I'm getting ahead of myself. Let's start by choosing your product.",
                instruction: .showScene(id: "pie-kitchen"),
                navigation: .forwardOnlyToCompletion
            )
        ]
    )

    static let productSelectionGuide = SequentialTutorial(
        id: "product-selection-guide",
        steps: [
            SequentialTutorialStep(
                id: "choose-product",
                text: "Choose a product for your business.",
                navigation: .externallyDriven,
                bubbleSize: .compact
            )
        ]
    )

    static func seasonSelectionGuide(
        for productID: ProductID
    ) -> SequentialTutorial {
        let text: String

        switch productID {
        case .pies:
            text = "Weather affects demand. Pies thrive in cooler weather, so fall is their ideal season—but the choice is yours."
        case .smoothies:
            text = "Weather affects demand. Smoothies thrive in warm weather, so summer is their ideal season—but the choice is yours."
        case .hotDogs:
            text = "Weather affects demand. Hot dogs thrive in mild weather, so spring is their ideal season—but the choice is yours."
        }

        return SequentialTutorial(
            id: "season-selection-guide-\(productID.rawValue)",
            steps: [
                SequentialTutorialStep(
                    id: "choose-season",
                    text: text,
                    navigation: .externallyDriven
                )
            ]
        )
    }

    static let firstDayPrepGuide = SequentialTutorial(
        id: "first-day-prep-guide",
        steps: [
            SequentialTutorialStep(
                id: "review-prep",
                text: "This is Game Mode. Here you can see your total list of ingredients. To purchase individual ingredients tap the arrow on the ingredient row.",
                instruction: .showScreen(.prep)
            ),
            SequentialTutorialStep(
                id: "buy-ingredients",
                text: "Select how much of each ingredient to buy. The screen shows the cost and how much product your ingredients can make.",
                instruction: .showScreen(.ingredientPurchase)
            ),
            SequentialTutorialStep(
                id: "prep-complete",
                text: "That's everything! Set your price, buy what you need, and tap Start Day when you're ready. Good luck!",
                instruction: .showScreen(.prep)
            )
        ]
    )
}
