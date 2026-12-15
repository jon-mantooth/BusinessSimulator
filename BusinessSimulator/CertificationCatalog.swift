import Foundation

enum CertificationLevel: Int, Codable, Hashable {
    case levelOne = 1
    case levelTwo = 2
    case levelThree = 3
}

struct SmoothieCertificationGameConfiguration {
    let level: CertificationLevel
    let conveyorSpeed: CGFloat
    let twoFlavorProbability: Double
    let targetScore: Int

    init(
        level: CertificationLevel,
        conveyorSpeed: CGFloat,
        twoFlavorProbability: Double,
        targetScore: Int
    ) {
        precondition(conveyorSpeed > 0)
        precondition((0...1).contains(twoFlavorProbability))
        precondition(targetScore > 0)

        self.level = level
        self.conveyorSpeed = conveyorSpeed
        self.twoFlavorProbability = twoFlavorProbability
        self.targetScore = targetScore
    }
}

struct HotDogCertificationGameConfiguration {
    let level: CertificationLevel
    let attemptDuration: TimeInterval
    let ordersPerRound: Int
    let toppingCountProbabilities: [Int: Double]
    let correctOrderPoints: Int
    let incorrectOrderPoints: Int
    let targetScore: Int

    init(
        level: CertificationLevel,
        attemptDuration: TimeInterval,
        ordersPerRound: Int,
        toppingCountProbabilities: [Int: Double],
        correctOrderPoints: Int,
        incorrectOrderPoints: Int,
        targetScore: Int
    ) {
        precondition(attemptDuration > 0)
        precondition(ordersPerRound > 0)
        precondition(correctOrderPoints > 0)
        precondition(incorrectOrderPoints < 0)
        precondition(targetScore > 0)
        precondition(
            toppingCountProbabilities.keys.allSatisfy { (1...4).contains($0) }
        )
        precondition(
            toppingCountProbabilities.values.allSatisfy { $0 >= 0 }
        )
        precondition(
            abs(toppingCountProbabilities.values.reduce(0, +) - 1) < 0.0001
        )

        self.level = level
        self.attemptDuration = attemptDuration
        self.ordersPerRound = ordersPerRound
        self.toppingCountProbabilities = toppingCountProbabilities
        self.correctOrderPoints = correctOrderPoints
        self.incorrectOrderPoints = incorrectOrderPoints
        self.targetScore = targetScore
    }
}

enum CertificationGameConfiguration {
    case hotDogs(HotDogCertificationGameConfiguration)
    case smoothies(SmoothieCertificationGameConfiguration)
    case pies(CertificationLevel)
}

struct CertificationConfiguration {
    let productID: ProductID
    let level: CertificationLevel
    let price: Double
    let attemptCount: Int
    let targetScore: Int
}

struct CertificationCatalog {
    private let configurations: [
        ProductID: [CertificationLevel: CertificationConfiguration]
    ]
    private let smoothieGameConfigurations: [
        CertificationLevel: SmoothieCertificationGameConfiguration
    ]
    private let hotDogGameConfigurations: [
        CertificationLevel: HotDogCertificationGameConfiguration
    ]

    init() {
        hotDogGameConfigurations = [
            .levelOne: HotDogCertificationGameConfiguration(
                level: .levelOne,
                attemptDuration: 60,
                ordersPerRound: 3,
                toppingCountProbabilities: [
                    1: 0.20,
                    2: 0.50,
                    3: 0.20,
                    4: 0.10
                ],
                correctOrderPoints: 5,
                incorrectOrderPoints: -2,
                targetScore: 1
            ),
            .levelTwo: HotDogCertificationGameConfiguration(
                level: .levelTwo,
                attemptDuration: 60,
                ordersPerRound: 4,
                toppingCountProbabilities: [
                    1: 0.10,
                    2: 0.40,
                    3: 0.35,
                    4: 0.15
                ],
                correctOrderPoints: 5,
                incorrectOrderPoints: -2,
                targetScore: 20
            ),
            .levelThree: HotDogCertificationGameConfiguration(
                level: .levelThree,
                attemptDuration: 60,
                ordersPerRound: 5,
                toppingCountProbabilities: [
                    1: 0.05,
                    2: 0.25,
                    3: 0.40,
                    4: 0.30
                ],
                correctOrderPoints: 5,
                incorrectOrderPoints: -2,
                targetScore: 30
            )
        ]

        smoothieGameConfigurations = [
            .levelOne: SmoothieCertificationGameConfiguration(
                level: .levelOne,
                conveyorSpeed: 60,
                twoFlavorProbability: 0.10,
                targetScore: 10
            ),
            .levelTwo: SmoothieCertificationGameConfiguration(
                level: .levelTwo,
                conveyorSpeed: 90,
                twoFlavorProbability: 0.30,
                targetScore: 20
            ),
            .levelThree: SmoothieCertificationGameConfiguration(
                level: .levelThree,
                conveyorSpeed: 120,
                twoFlavorProbability: 0.50,
                targetScore: 30
            )
        ]

        configurations = [
            .hotDogs: [
                .levelOne: CertificationConfiguration(
                    productID: .hotDogs,
                    level: .levelOne,
                    price: 100,
                    attemptCount: 3,
                    targetScore: 1
                )
            ],
            .smoothies: [
                .levelOne: CertificationConfiguration(
                    productID: .smoothies,
                    level: .levelOne,
                    price: 100,
                    attemptCount: 3,
                    targetScore: 10
                )
            ],
            .pies: [
                .levelOne: CertificationConfiguration(
                    productID: .pies,
                    level: .levelOne,
                    price: 100,
                    attemptCount: 3,
                    targetScore: 300
                )
            ]
        ]
    }

    func configuration(
        for productID: ProductID,
        level: CertificationLevel
    ) -> CertificationConfiguration? {
        configurations[productID]?[level]
    }

    func gameConfiguration(
        for productID: ProductID,
        level: CertificationLevel
    ) -> CertificationGameConfiguration? {
        switch productID {
        case .hotDogs:
            guard let configuration = hotDogGameConfigurations[level] else {
                return nil
            }
            return .hotDogs(configuration)
        case .smoothies:
            guard let configuration = smoothieGameConfigurations[level] else {
                return nil
            }
            return .smoothies(configuration)
        case .pies:
            return .pies(level)
        }
    }
}
