import SpriteKit
import SwiftUI

struct CertificationView: View {
    let onClose: () -> Void

    @State private var scene: SKScene

    init(
        product: Product,
        onClose: @escaping () -> Void,
        onCertificationFinished: @escaping (Bool) -> Void = { _ in }
    ) {
        self.onClose = onClose

        let sceneSize = CGSize(width: 390, height: 844)
        let initialScene: SKScene
        switch product.id {
        case .pies:
            initialScene = PieCertificationScene(size: sceneSize)
        case .smoothies:
            initialScene = SmoothieCertificationScene(size: sceneSize)
        case .hotDogs:
            initialScene = HotDogCertificationScene(
                size: sceneSize,
                onFinished: onCertificationFinished
            )
        }

        _scene = State(
            initialValue: initialScene
        )
    }

    var body: some View {
        SpriteView(
            scene: scene,
            options: [.ignoresSiblingOrder]
        )
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.headline.weight(.black))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.red.opacity(0.94))
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(Color.white.opacity(0.9), lineWidth: 3)
                    }
                    .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
            .padding(.trailing, 14)
            .accessibilityLabel("Close certification game")
        }
    }
}
