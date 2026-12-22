import Testing
@testable import BusinessSimulator

@MainActor
struct TutorialTests {

    @Test
    func sequentialSessionAdvancesAndReturnsToPreviousStep() {
        let session = SequentialTutorialSession(
            tutorial: makeTutorial(
                navigation: [.standard, .standard]
            )
        )

        #expect(session.stepIndex == 0)
        #expect(session.advance() == .stepChanged(1))
        #expect(session.stepIndex == 1)
        #expect(session.goBack() == .stepChanged(0))
        #expect(session.stepIndex == 0)
    }

    @Test
    func forwardOnlyStepsDoNotAllowBackNavigation() {
        let session = SequentialTutorialSession(
            tutorial: makeTutorial(
                navigation: [.forwardOnly, .forwardOnly]
            )
        )

        #expect(session.advance() == .stepChanged(1))
        #expect(session.goBack() == .none)
        #expect(session.stepIndex == 1)
    }

    @Test
    func standardFinalStepRemainsActiveUntilExplicitlyEnded() {
        let session = SequentialTutorialSession(
            tutorial: makeTutorial(navigation: [.standard])
        )

        #expect(session.advance() == .none)
        #expect(session.isActive)

        session.end()

        #expect(!session.isActive)
        #expect(session.advance() == .none)
        #expect(session.goBack() == .none)
    }

    @Test
    func completionEnabledFinalStepEndsWhenAdvanced() {
        let session = SequentialTutorialSession(
            tutorial: makeTutorial(
                navigation: [.forwardOnlyToCompletion]
            )
        )

        #expect(session.advance() == .ended)
        #expect(!session.isActive)
    }

    @Test
    func externallyDrivenStepIgnoresGuideNavigation() {
        let session = SequentialTutorialSession(
            tutorial: makeTutorial(navigation: [.externallyDriven])
        )

        #expect(session.advance() == .none)
        #expect(session.goBack() == .none)
        #expect(session.stepIndex == 0)
        #expect(session.isActive)
    }

    @Test
    func controlBehaviorsPerformOnlyTheirIntendedActions() {
        let session = SequentialTutorialSession(
            tutorial: makeTutorial(
                navigation: [.standard, .standard]
            )
        )
        var actionCount = 0

        #expect(
            session.perform(.normal) {
                actionCount += 1
            } == .none
        )
        #expect(actionCount == 1)
        #expect(session.stepIndex == 0)

        #expect(
            session.perform(.disabled) {
                actionCount += 1
            } == .none
        )
        #expect(actionCount == 1)
        #expect(session.stepIndex == 0)

        #expect(
            session.perform(.performThenAdvance) {
                actionCount += 1
            } == .stepChanged(1)
        )
        #expect(actionCount == 2)
        #expect(session.stepIndex == 1)
    }

    @Test
    func restartReturnsEndedSessionToItsFirstStep() {
        let session = SequentialTutorialSession(
            tutorial: makeTutorial(
                navigation: [.standard, .standard]
            )
        )

        _ = session.advance()
        session.end()
        session.restart()

        #expect(session.isActive)
        #expect(session.stepIndex == 0)
        #expect(session.currentStep.id == "step-0")
    }

    @Test
    func introductionCompletesIntoProductSelection() {
        let tutorial = IntroTutorialCatalog.tutorial
        let session = SequentialTutorialSession(tutorial: tutorial)

        for expectedIndex in 1..<tutorial.steps.count {
            #expect(session.advance() == .stepChanged(expectedIndex))
            #expect(session.goBack() == .none)
        }

        #expect(session.currentStep.id == "choose-product")
        #expect(session.advance() == .ended)
        #expect(!session.isActive)
    }

    @Test
    func firstDayGuideUsesTheExpectedScreenSequence() {
        let tutorial = IntroTutorialCatalog.firstDayPrepGuide

        #expect(
            tutorial.steps.map(\.instruction) == [
                .showScreen(.prep),
                .showScreen(.ingredientPurchase),
                .showScreen(.ingredientPurchase),
                .showScreen(.prep),
                .showScreen(.prep)
            ]
        )
        #expect(tutorial.steps.last?.id == "first-day-complete")
        #expect(
            tutorial.steps.last?.navigation.allowsNextOnFinalStep == false
        )
        #expect(tutorial.steps.last?.navigation.allowsEnd == true)
    }

    @Test
    func selectionGuidesAreExternallyDriven() {
        let productGuide = IntroTutorialCatalog.productSelectionGuide

        #expect(productGuide.steps.count == 1)
        #expect(productGuide.steps[0].navigation == .externallyDriven)
        #expect(productGuide.steps[0].bubbleSize == .compact)

        for productID in productIDs {
            let seasonGuide = IntroTutorialCatalog.seasonSelectionGuide(
                for: productID
            )

            #expect(seasonGuide.steps.count == 1)
            #expect(
                seasonGuide.steps[0].navigation == .externallyDriven
            )
            #expect(!seasonGuide.steps[0].text.isEmpty)
            #expect(
                seasonGuide.id
                    == "season-selection-guide-\(productID.rawValue)"
            )
        }
    }

    private var productIDs: [ProductID] {
        [.pies, .smoothies, .hotDogs]
    }

    private func makeTutorial(
        navigation: [SequentialTutorialNavigation]
    ) -> SequentialTutorial {
        SequentialTutorial(
            id: "test-tutorial",
            steps: navigation.enumerated().map { index, navigation in
                SequentialTutorialStep(
                    id: "step-\(index)",
                    text: "Step \(index)",
                    navigation: navigation
                )
            }
        )
    }
}
