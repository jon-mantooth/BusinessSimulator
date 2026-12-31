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

struct PieCertificationGameConfiguration {
    let level: CertificationLevel
    let attemptDuration: TimeInterval
    let fireCycleDurationRange: ClosedRange<CGFloat>
    let sparkIntervalRange: ClosedRange<TimeInterval>
    let sparkWarningDuration: TimeInterval
    let targetScore: Int

    init(
        level: CertificationLevel,
        attemptDuration: TimeInterval,
        fireCycleDurationRange: ClosedRange<CGFloat>,
        sparkIntervalRange: ClosedRange<TimeInterval>,
        sparkWarningDuration: TimeInterval,
        targetScore: Int
    ) {
        precondition(attemptDuration > 0)
        precondition(fireCycleDurationRange.lowerBound > 0)
        precondition(sparkIntervalRange.lowerBound > 0)
        precondition(sparkWarningDuration > 0)
        precondition(targetScore > 0)

        self.level = level
        self.attemptDuration = attemptDuration
        self.fireCycleDurationRange = fireCycleDurationRange
        self.sparkIntervalRange = sparkIntervalRange
        self.sparkWarningDuration = sparkWarningDuration
        self.targetScore = targetScore
    }
}

struct HotCocoaCertificationGameConfiguration {
    enum DropKind {
        case marshmallow
        case carrot
        case broccoli
        case tomato
        case onion

        var points: Int { self == .marshmallow ? 2 : -1 }

        var obstacleEmoji: String? {
            switch self {
            case .marshmallow: nil
            case .carrot: "🥕"
            case .broccoli: "🥦"
            case .tomato: "🍅"
            case .onion: "🧅"
            }
        }
    }

    let level: CertificationLevel
    let attemptSeconds: Int
    let targetScore: Int
    let dropKinds: [DropKind]
}

enum CertificationGameConfiguration {
    case hotDogs(HotDogCertificationGameConfiguration)
    case smoothies(SmoothieCertificationGameConfiguration)
    case pies(PieCertificationGameConfiguration)
    case hotCocoa(HotCocoaCertificationGameConfiguration)
}

struct CertificationConfiguration {
    let productID: ProductID
    let level: CertificationLevel
    let price: Double
    let attemptCount: Int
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
    private let pieGameConfigurations: [
        CertificationLevel: PieCertificationGameConfiguration
    ]
    private let hotCocoaGameConfigurations: [
        CertificationLevel: HotCocoaCertificationGameConfiguration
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

        pieGameConfigurations = [
            .levelOne: PieCertificationGameConfiguration(
                level: .levelOne,
                attemptDuration: 45,
                fireCycleDurationRange: 0.90...1.65,
                sparkIntervalRange: 1.5...2.5,
                sparkWarningDuration: 0.38,
                targetScore: 10
            ),
            .levelTwo: PieCertificationGameConfiguration(
                level: .levelTwo,
                attemptDuration: 45,
                fireCycleDurationRange: 0.75...1.35,
                sparkIntervalRange: 1.2...2.0,
                sparkWarningDuration: 0.32,
                targetScore: 20
            ),
            .levelThree: PieCertificationGameConfiguration(
                level: .levelThree,
                attemptDuration: 45,
                fireCycleDurationRange: 0.60...1.10,
                sparkIntervalRange: 0.9...1.6,
                sparkWarningDuration: 0.26,
                targetScore: 30
            )
        ]

        hotCocoaGameConfigurations = [
            .levelOne: .init(
                level: .levelOne,
                attemptSeconds: 45,
                targetScore: 10,
                dropKinds: [.marshmallow, .carrot, .broccoli]
            ),
            .levelTwo: .init(
                level: .levelTwo,
                attemptSeconds: 45,
                targetScore: 20,
                dropKinds: [.marshmallow, .carrot, .broccoli, .tomato]
            ),
            .levelThree: .init(
                level: .levelThree,
                attemptSeconds: 45,
                targetScore: 30,
                dropKinds: [.marshmallow, .carrot, .broccoli, .tomato, .onion]
            )
        ]

        configurations = [
            .hotDogs: [
                .levelOne: CertificationConfiguration(
                    productID: .hotDogs,
                    level: .levelOne,
                    price: 100,
                    attemptCount: 3
                ),
                .levelTwo: CertificationConfiguration(
                    productID: .hotDogs,
                    level: .levelTwo,
                    price: 100,
                    attemptCount: 3
                ),
                .levelThree: CertificationConfiguration(
                    productID: .hotDogs,
                    level: .levelThree,
                    price: 100,
                    attemptCount: 3
                )
            ],
            .smoothies: [
                .levelOne: CertificationConfiguration(
                    productID: .smoothies,
                    level: .levelOne,
                    price: 100,
                    attemptCount: 3
                ),
                .levelTwo: CertificationConfiguration(
                    productID: .smoothies,
                    level: .levelTwo,
                    price: 100,
                    attemptCount: 3
                ),
                .levelThree: CertificationConfiguration(
                    productID: .smoothies,
                    level: .levelThree,
                    price: 100,
                    attemptCount: 3
                )
            ],
            .hotChocolate: [
                .levelOne: .init(productID: .hotChocolate, level: .levelOne, price: 100, attemptCount: 3),
                .levelTwo: .init(productID: .hotChocolate, level: .levelTwo, price: 100, attemptCount: 3),
                .levelThree: .init(productID: .hotChocolate, level: .levelThree, price: 100, attemptCount: 3)
            ],
            .pies: [
                .levelOne: CertificationConfiguration(
                    productID: .pies,
                    level: .levelOne,
                    price: 100,
                    attemptCount: 3
                ),
                .levelTwo: CertificationConfiguration(
                    productID: .pies,
                    level: .levelTwo,
                    price: 100,
                    attemptCount: 3
                ),
                .levelThree: CertificationConfiguration(
                    productID: .pies,
                    level: .levelThree,
                    price: 100,
                    attemptCount: 3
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
            guard let configuration = pieGameConfigurations[level] else {
                return nil
            }
            return .pies(configuration)
        case .hotChocolate:
            guard let configuration = hotCocoaGameConfigurations[level] else {
                return nil
            }
            return .hotCocoa(configuration)
        }
    }
}
