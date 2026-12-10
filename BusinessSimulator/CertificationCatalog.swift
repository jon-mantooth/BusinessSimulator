import Foundation

enum CertificationLevel: Int, Codable, Hashable {
    case levelOne = 1
    case levelTwo = 2
    case levelThree = 3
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

    init() {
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
                    targetScore: 70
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
}
