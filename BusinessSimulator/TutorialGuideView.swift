import SwiftUI

enum TutorialGuidePlacement {
    case top
    case bottom
}

struct TutorialGuideView: View {
    let session: SequentialTutorialSession
    let onEnd: () -> Void
    let onStepChanged: (Int) -> Void
    let placement: TutorialGuidePlacement

    init(
        session: SequentialTutorialSession,
        onEnd: @escaping () -> Void,
        onStepChanged: @escaping (Int) -> Void = { _ in },
        placement: TutorialGuidePlacement = .bottom
    ) {
        self.session = session
        self.onEnd = onEnd
        self.onStepChanged = onStepChanged
        self.placement = placement
    }

    init(
        tutorial: SequentialTutorial,
        onEnd: @escaping () -> Void,
        placement: TutorialGuidePlacement = .bottom
    ) {
        self.init(
            session: SequentialTutorialSession(tutorial: tutorial),
            onEnd: onEnd,
            placement: placement
        )
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let step = session.currentStep
            let navigation = step.navigation
            let showsBack = navigation.allowsBack && session.stepIndex > 0
            let showsNext = navigation.allowsNext
                && (
                    session.stepIndex < session.tutorial.steps.count - 1
                        || navigation.allowsNextOnFinalStep
                )
            let hasNavigationControls = showsBack
                || navigation.allowsEnd
                || showsNext
            let bubbleWidth = bubbleWidth(
                for: step.bubbleSize,
                in: size
            )

            ZStack {
                Color.black.opacity(0.10)
                    .allowsHitTesting(false)

                Image("guide")
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width * 0.42)
                    .position(
                        x: size.width * 0.20 - 15,
                        y: guideYPosition(in: size)
                    )
                    .allowsHitTesting(false)

                ZStack {
                    Image("speech_bubble")
                        .resizable()
                        .scaledToFit()

                    VStack(spacing: 8) {
                        Text(step.text)
                            .font(
                                .system(
                                    size: 14,
                                    weight: .semibold,
                                    design: .rounded
                                )
                            )
                            .foregroundStyle(
                                Color(red: 0.25, green: 0.12, blue: 0.04)
                            )
                            .multilineTextAlignment(.center)
                            .lineSpacing(1)
                            .minimumScaleFactor(0.82)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if hasNavigationControls {
                            HStack(spacing: 7) {
                                if showsBack {
                                    tutorialButton(
                                        title: "Back",
                                        color: Color(red: 0.46, green: 0.35, blue: 0.24),
                                        action: showPreviousStep
                                    )
                                }

                                if navigation.allowsEnd {
                                    tutorialButton(
                                        title: "End",
                                        color: Color(red: 0.63, green: 0.18, blue: 0.12),
                                        action: endTutorial
                                    )
                                }

                                if showsNext {
                                    tutorialButton(
                                        title: "Next",
                                        color: Color(red: 0.12, green: 0.57, blue: 0.25),
                                        action: showNextStep
                                    )
                                }
                            }
                            .frame(height: 30)
                        }
                    }
                    .padding(.leading, size.width * 0.13)
                    .padding(.trailing, size.width * 0.035)
                    .padding(.top, size.height * 0.018 + 5)
                    .padding(.bottom, size.height * 0.016)
                }
                .frame(
                    width: bubbleWidth,
                    height: bubbleWidth * 478 / 850
                )
                .position(
                    x: size.width * 0.62 + 5,
                    y: bubbleYPosition(in: size)
                )
                .allowsHitTesting(hasNavigationControls)
            }
        }
        .ignoresSafeArea()
    }

    private func tutorialButton(
        title: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func showPreviousStep() {
        handle(session.perform(.back))
    }

    private func showNextStep() {
        handle(session.perform(.advance))
    }

    private func endTutorial() {
        session.end()
        onEnd()
    }

    private func handle(_ transition: SequentialTutorialTransition) {
        switch transition {
        case .none:
            break

        case .stepChanged(let stepIndex):
            onStepChanged(stepIndex)

        case .ended:
            onEnd()
        }
    }

    private func bubbleWidth(
        for bubbleSize: TutorialGuideBubbleSize,
        in size: CGSize
    ) -> CGFloat {
        switch bubbleSize {
        case .standard:
            return size.width * 0.76 - 10
        case .compact:
            return size.width * 0.55 - 10
        }
    }

    private func guideYPosition(in size: CGSize) -> CGFloat {
        switch placement {
        case .top:
            return size.height * 0.14
        case .bottom:
            return size.height * 0.86 + 15
        }
    }

    private func bubbleYPosition(in size: CGSize) -> CGFloat {
        switch placement {
        case .top:
            return size.height * 0.13
        case .bottom:
            return size.height * 0.85
        }
    }

}
