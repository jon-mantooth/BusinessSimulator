import SwiftUI

struct IntroView: View {
    let onComplete: () -> Void

    @State private var stepIndex = 0
    @State private var salesAnimationStartDate = Date()

    private let tutorial = IntroTutorialCatalog.tutorial
    private let locationCatalog = LocationCatalog()
    private let locationSceneResolver = LocationSceneResolver()

    var body: some View {
        ZStack {
            background(for: tutorial.steps[stepIndex].sceneInstruction)

            TutorialGuideView(
                tutorial: tutorial,
                stepIndex: $stepIndex,
                onEnd: onComplete,
                onStepChanged: tutorialStepChanged
            )
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func background(
        for instruction: TutorialSceneInstruction
    ) -> some View {
        switch instruction {
        case .showScene(id: "pie-kitchen"):
            pieKitchenBackground

        case .playDemonstration(id: "neighborhood-sales"):
            neighborhoodSalesAnimation

        case .keepCurrent, .showScene, .playDemonstration:
            Color.black
        }
    }

    private var neighborhoodSalesAnimation: some View {
        let scene = locationSceneResolver.resolve(
            locationCatalog.home.presentation.simulationScene,
            context: LocationSceneContext(
                productID: .pies,
                seasonOfYear: .spring,
                weatherCondition: .sunny
            )
        )

        return TimelineView(.animation) { timeline in
            let loopDuration = CustomerVisitSchedule.prototype.duration + 1
            let elapsedTime = timeline.date.timeIntervalSince(
                salesAnimationStartDate
            )
            .truncatingRemainder(dividingBy: loopDuration)

            LocationSceneView(scene: scene) { content, canvasSize in
                neighborhoodSalesContent(
                    content,
                    canvasSize: canvasSize,
                    elapsedTime: elapsedTime
                )
            }
        }
    }

    @ViewBuilder
    private func neighborhoodSalesContent(
        _ content: ResolvedLocationSceneContent,
        canvasSize: CGSize,
        elapsedTime: TimeInterval
    ) -> some View {
        switch content {
        case .customerAnimation(let schedule):
            if let activeCustomer = schedule.activeVisit(at: elapsedTime) {
                CustomerVisitView(
                    assetName: activeCustomer.assetName,
                    state: activeCustomer.state
                )
                .frame(
                    width: canvasSize.width * 0.72,
                    height: canvasSize.height * 0.62,
                    alignment: .bottom
                )
                .position(
                    x: activeCustomer.position.xPosition(
                        in: canvasSize.width
                    ),
                    y: canvasSize.height * 0.58
                )
            }

        case .empty, .image, .playbackInterface:
            EmptyView()
        }
    }

    private func tutorialStepChanged(_ newStepIndex: Int) {
        guard tutorial.steps[newStepIndex].sceneInstruction
                == .playDemonstration(id: "neighborhood-sales") else {
            return
        }

        salesAnimationStartDate = Date()
    }

    private var pieKitchenBackground: some View {
        GeometryReader { geometry in
            let sourceSize = CGSize(width: 851, height: 1_849)
            let scale = max(
                geometry.size.width / sourceSize.width,
                geometry.size.height / sourceSize.height
            )
            let renderedSize = CGSize(
                width: sourceSize.width * scale,
                height: sourceSize.height * scale
            )

            ZStack(alignment: .topLeading) {
                Image("oven_level_0")
                    .resizable()
                    .frame(
                        width: renderedSize.width,
                        height: renderedSize.height
                    )

                Image("center_counter")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 840 * scale)
                    .position(
                        x: 425 * scale,
                        y: 1_245 * scale
                    )
            }
            .frame(
                width: renderedSize.width,
                height: renderedSize.height
            )
            .position(
                x: geometry.size.width / 2,
                y: geometry.size.height / 2
            )
        }
        .clipped()
    }

}
