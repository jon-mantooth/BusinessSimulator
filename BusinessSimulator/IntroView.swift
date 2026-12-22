import SpriteKit
import SwiftUI

struct IntroView: View {
    let onComplete: () -> Void

    @State private var tutorialSession = SequentialTutorialSession(
        tutorial: IntroTutorialCatalog.tutorial
    )
    @State private var salesAnimationStartDate = Date()
    @State private var kitchenGrowthStartDate = Date()
    @State private var pieCertificationTeaserScene =
        PieCertificationTutorialScene(
            size: CGSize(width: 390, height: 844),
            presentation: .cookingMeter
        )

    private let locationCatalog = LocationCatalog()
    private let locationSceneResolver = LocationSceneResolver()

    var body: some View {
        ZStack {
            background(for: tutorialSession.currentStep.instruction)

            TutorialGuideView(
                session: tutorialSession,
                onEnd: onComplete,
                onStepChanged: tutorialStepChanged
            )
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func background(
        for instruction: SequentialTutorialInstruction
    ) -> some View {
        switch instruction {
        case .showScene(id: "pie-kitchen"):
            pieKitchenBackground

        case .showScene(id: "location-map"):
            introLocationMap

        case .playDemonstration(id: "neighborhood-sales"):
            neighborhoodSalesAnimation

        case .playDemonstration(id: "pie-kitchen-growth"):
            pieKitchenGrowthAnimation

        case .playDemonstration(id: "pie-certification-teaser"):
            SpriteView(
                scene: pieCertificationTeaserScene,
                options: [.ignoresSiblingOrder]
            )

        case .keepCurrent, .showScreen, .showScene, .playDemonstration:
            Color.black
        }
    }

    private var introLocationMap: some View {
        GeometryReader { geometry in
            ZStack {
                Image("location_map")
                    .resizable()
                    .scaledToFill()
                    .frame(
                        width: geometry.size.width,
                        height: geometry.size.height
                    )
                    .clipped()

                ForEach(introLocations) { location in
                    let placement = introMapPlacement(for: location.id)

                    LocationMapMarkerView(
                        location: location,
                        subtitle: nil,
                        isSelected: false,
                        isAvailable: true
                    )
                    .position(
                        x: geometry.size.width * placement.x,
                        y: geometry.size.height * placement.y
                            + (location.id == locationCatalog.beach.id ? 10 : 0)
                    )
                }
            }
        }
    }

    private var introLocations: [Location] {
        [
            locationCatalog.home,
            locationCatalog.ballpark,
            locationCatalog.farmersMarket,
            locationCatalog.beach
        ]
    }

    private func introMapPlacement(for locationID: LocationID) -> CGPoint {
        let placement = locationID.mapPlacement

        guard locationID == locationCatalog.beach.id else {
            return placement
        }

        return CGPoint(
            x: placement.x,
            y: placement.y - 0.13
        )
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
        switch tutorialSession.tutorial.steps[newStepIndex].instruction {
        case .playDemonstration(id: "neighborhood-sales"):
            salesAnimationStartDate = Date()

        case .playDemonstration(id: "pie-kitchen-growth"):
            kitchenGrowthStartDate = Date()

        case .keepCurrent, .showScreen, .showScene, .playDemonstration:
            break
        }
    }

    private var pieKitchenBackground: some View {
        pieKitchenScene(
            levelThreeOvenOpacity: 0,
            doughSheeterOpacity: 0,
            headChefOpacity: 0,
            lineCookOpacity: 0
        )
    }

    private var pieKitchenGrowthAnimation: some View {
        TimelineView(.animation) { timeline in
            let elapsedTime = timeline.date.timeIntervalSince(
                kitchenGrowthStartDate
            )
            .truncatingRemainder(dividingBy: 9.5)

            pieKitchenScene(
                levelThreeOvenOpacity: revealOpacity(
                    at: elapsedTime,
                    startingAt: 1.5
                ),
                doughSheeterOpacity: revealOpacity(
                    at: elapsedTime,
                    startingAt: 3.0
                ),
                headChefOpacity: revealOpacity(
                    at: elapsedTime,
                    startingAt: 4.5
                ),
                lineCookOpacity: revealOpacity(
                    at: elapsedTime,
                    startingAt: 6.0
                )
            )
        }
    }

    private func pieKitchenScene(
        levelThreeOvenOpacity: Double,
        doughSheeterOpacity: Double,
        headChefOpacity: Double,
        lineCookOpacity: Double
    ) -> some View {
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

                Image("oven_level_3")
                    .resizable()
                    .frame(
                        width: renderedSize.width,
                        height: renderedSize.height
                    )
                    .opacity(levelThreeOvenOpacity)

                pieKitchenElement(
                    imageName: "head_chef_asset",
                    sourceWidth: 500,
                    sourcePosition: CGPoint(x: 535, y: 1_050),
                    scale: scale
                )
                .opacity(headChefOpacity)

                pieKitchenElement(
                    imageName: "line_cook_asset",
                    sourceWidth: 450,
                    sourcePosition: CGPoint(x: 300, y: 1_050),
                    scale: scale
                )
                .opacity(lineCookOpacity)

                Image("center_counter")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 840 * scale)
                    .position(
                        x: 425 * scale,
                        y: 1_245 * scale
                    )

                pieKitchenElement(
                    imageName: "dough_sheeter_asset",
                    sourceWidth: 278,
                    sourcePosition: CGPoint(x: 674, y: 1_075),
                    scale: scale
                )
                .opacity(doughSheeterOpacity)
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

    private func pieKitchenElement(
        imageName: String,
        sourceWidth: CGFloat,
        sourcePosition: CGPoint,
        scale: CGFloat
    ) -> some View {
        Image(imageName)
            .resizable()
            .scaledToFit()
            .frame(width: sourceWidth * scale)
            .position(
                x: sourcePosition.x * scale,
                y: sourcePosition.y * scale
            )
    }

    private func revealOpacity(
        at elapsedTime: TimeInterval,
        startingAt startTime: TimeInterval
    ) -> Double {
        min(max((elapsedTime - startTime) / 0.45, 0), 1)
    }

}
