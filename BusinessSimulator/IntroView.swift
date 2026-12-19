import SwiftUI

struct IntroView: View {
    let onComplete: () -> Void

    @State private var stepIndex = 0

    private let tutorial = IntroTutorialCatalog.tutorial

    var body: some View {
        ZStack {
            background(for: tutorial.steps[stepIndex].sceneInstruction)

            TutorialGuideView(
                tutorial: tutorial,
                stepIndex: $stepIndex,
                onEnd: onComplete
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

        case .keepCurrent, .showScene, .playDemonstration:
            Color.black
        }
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
