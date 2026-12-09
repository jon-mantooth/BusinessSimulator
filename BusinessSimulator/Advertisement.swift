import Foundation
import Observation

struct AdvertisementID: RawRepresentable, Hashable, Codable {
    let rawValue: String
}

struct AdvertisementTierID: RawRepresentable, Hashable, Codable {
    let rawValue: String
}

struct Advertisement: Identifiable, Equatable, Codable, PurchasableItem {
    static let oneTimeEquivalentWeeks = 4.0

    static let marketSizeLevelAllocations = [
        MarketSizeLevelAllocation(
            locationTier: .tierOne,
            totalStars: 3
        ),
        MarketSizeLevelAllocation(
            locationTier: .tierTwo,
            totalStars: 2
        )
    ]

    let id: AdvertisementID
    let name: String
    let smallIcon: GameIcon
    let description: String
    var price: Double
    let paymentSchedule: PaymentSchedule
    let demandLevel: Int
    let marketSizeLevel: Int
    let totalLevels: Int
    let dailyTimeRequired: Double

    var demandEffectScore: Double {
        Double(demandLevel) / Double(totalLevels)
    }

    var marketSizeTargetMultiplier: Double {
        Self.marketSizeTargetMultiplier(
            for: marketSizeLevel
        )
    }

    static func marketSizeTargetMultiplier(
        for stars: Int
    ) -> Double {
        MarketSizeProgression.targetMultiplier(
            marketSizeStars: stars,
            allocations: marketSizeLevelAllocations
        )
    }

    var purchaseItemID: String {
        id.rawValue
    }

    static func cleanPrice(
        _ calculatedPrice: Double
    ) -> Double {
        let roundingIncrement: Double

        switch calculatedPrice {
        case ..<100:
            roundingIncrement = 5
        case ..<1_000:
            roundingIncrement = 25
        case ..<5_000:
            roundingIncrement = 50
        default:
            roundingIncrement = 100
        }

        return (
            calculatedPrice / roundingIncrement
        ).rounded() * roundingIncrement
    }

    init(
        id: AdvertisementID,
        name: String,
        smallIcon: GameIcon,
        description: String,
        price: Double = 0.00,
        paymentSchedule: PaymentSchedule,
        demandLevel: Int,
        marketSizeLevel: Int,
        totalLevels: Int = 5,
        dailyTimeRequired: Double = 0
    ) {
        assert(price >= 0, "Advertisement price cannot be negative.")
        assert(
            dailyTimeRequired >= 0,
            "Advertisement daily time requirement cannot be negative."
        )
        assert(totalLevels > 0, "Advertisement total levels must be positive.")
        assert(
            demandLevel >= 0 && marketSizeLevel >= 0,
            "Advertisement effect levels cannot be negative."
        )
        assert(
            totalLevels >= demandLevel && totalLevels >= marketSizeLevel,
            "Advertisement effect levels cannot exceed total levels."
        )

        self.id = id
        self.name = name
        self.smallIcon = smallIcon
        self.description = description
        self.price = price
        self.paymentSchedule = paymentSchedule
        self.demandLevel = demandLevel
        self.marketSizeLevel = marketSizeLevel
        self.totalLevels = totalLevels
        self.dailyTimeRequired = dailyTimeRequired
    }
}

/// A snapshot of an advertisement at the moment it becomes active. Unlike a
/// catalog advertisement, these values do not change when catalog balancing is
/// updated in a later version of the game.
struct ActiveAdvertisement: Identifiable, Equatable, Codable {
    let advertisement: Advertisement
    let tierLevel: Int

    var id: AdvertisementID {
        advertisement.id
    }

    init(
        advertisement: Advertisement,
        tierLevel: Int
    ) {
        self.advertisement = advertisement
        self.tierLevel = tierLevel
    }
}

struct AdvertisementTier: Identifiable, Equatable {
    let id: AdvertisementTierID
    let level: Int
    let requiredLocationTier: LocationTierLevel
    let advertisements: [Advertisement]

    init(
        id: AdvertisementTierID,
        level: Int,
        advertisements: [Advertisement],
        product: Product,
        requiredLocationTier: LocationTierLevel
    ) {
        assert(level >= 0, "Advertisement tier level cannot be negative.")
        assert(
            !advertisements.isEmpty,
            "An advertisement tier must contain at least one advertisement."
        )

        let advertisementIDs = advertisements.map(\.id)
        assert(
            Set(advertisementIDs).count == advertisementIDs.count,
            "An advertisement tier cannot contain duplicate advertisements."
        )

        self.id = id
        self.level = level
        self.requiredLocationTier = requiredLocationTier
        self.advertisements = level == 0
            ? advertisements
            : Self.setPrices(
                advertisements,
                tierLevel: level,
                product: product,
                locationDemandMultiplier:
                    requiredLocationTier.demandMultiplier,
                pricingMarketSizeMultiplier:
                    requiredLocationTier.pricingMarketSizeMultiplier
            )
    }

    private static func setPrices(
        _ advertisements: [Advertisement],
        tierLevel: Int,
        product: Product,
        locationDemandMultiplier: Double,
        pricingMarketSizeMultiplier: Double
    ) -> [Advertisement] {
        advertisements.map { advertisement in
            var pricedAdvertisement = advertisement

            if advertisement.dailyTimeRequired > 0 {
                pricedAdvertisement.price = 0.0
                return pricedAdvertisement
            }

            let dailyBenefit = UpgradePricing.calculateDailyBenefit(
                tierLevel: tierLevel,
                product: product,
                locationDemandMultiplier:
                    locationDemandMultiplier,
                representativeMarketSizeMultiplier:
                    pricingMarketSizeMultiplier,
                demandEffectScore: advertisement.demandEffectScore,
                demandWeight: AdvertisementDimension.demandWeight,
                marketSizeEndingTargetMultiplier:
                    advertisement.marketSizeTargetMultiplier,
                marketSizeWeight: AdvertisementDimension.marketSizeWeight,
                capacityEffect: .none
            )
            let weeklyEquivalentPrice = Advertisement.cleanPrice(
                UpgradePricing.calculatePrice(
                    dailyBenefit: dailyBenefit,
                    paymentSchedule: .weekly,
                    tierLevel: tierLevel
                )
            )

            switch advertisement.paymentSchedule {
            case .oneTime:
                pricedAdvertisement.price = weeklyEquivalentPrice
                    * Advertisement.oneTimeEquivalentWeeks
            case .weekly:
                pricedAdvertisement.price = weeklyEquivalentPrice
            case .daily:
                pricedAdvertisement.price = Advertisement.cleanPrice(
                    UpgradePricing.calculatePrice(
                        dailyBenefit: dailyBenefit,
                        paymentSchedule: .daily,
                        tierLevel: tierLevel
                    )
                )
            }

            return pricedAdvertisement
        }
    }
}

final class AdvertisementDimension: Dimension {
    // Advertisement's portion of permanent demand and market-size growth.
    // All permanent dimension weights for each simulation factor must total 1.0.
    static let demandWeight = 0.10
    static let marketSizeWeight = 0.40

    private let advertisementState: AdvertisementState
    private let businessHours: BusinessHours

    init(
        advertisementState: AdvertisementState,
        businessHours: BusinessHours
    ) {
        self.advertisementState = advertisementState
        self.businessHours = businessHours
    }

    func calculateDemand() -> Double {
        let effectScore = advertisementState.activeAdvertisement?
            .advertisement.demandEffectScore ?? 0.0

        return SimulationBalance.demand.multiplier(
            weight: Self.demandWeight,
            effectScore: effectScore
        )
    }

    func calculateMarketSize() -> Double {
        marketSizeMultiplier(
            for: advertisementState.activeAdvertisement?.advertisement
        )
    }

    func calculateMaximumMarketSize() -> Double {
        advertisementState.tiers
            .flatMap(\.advertisements)
            .map(marketSizeMultiplier(for:))
            .max()
            ?? 1.0
    }

    private func marketSizeMultiplier(
        for advertisement: Advertisement?
    ) -> Double {
        let targetMultiplier = advertisement?
            .marketSizeTargetMultiplier ?? 1.0
        let advertisementMultiplier = SimulationBalance.marketSize.multiplier(
            weight: Self.marketSizeWeight,
            targetMultiplier: targetMultiplier
        )

        // Time spent advertising is time the player cannot spend selling, so reduce
        // the entire reachable market by the portion of the business day that remains.
        let operatingHours = Double(
            businessHours.closingTime.totalMinutes
                - businessHours.openingTime.totalMinutes
        ) / 60.0
        let dailyTimeRequired = advertisement?.dailyTimeRequired ?? 0.0
        let availableSellingTimeMultiplier =
            (operatingHours - dailyTimeRequired) / operatingHours

        return advertisementMultiplier * availableSellingTimeMultiplier
    }

    func calculateDailyCosts(
        sales: Int,
        summary: DaySummary
    ) -> Double {
        guard
            let activeAdvertisement = advertisementState
                .activeAdvertisement?.advertisement,
            activeAdvertisement.paymentSchedule == .daily
        else {
            return 0.0
        }

        summary.cashFlowCosts.append(
            Cost(
                category: .advertising,
                name: activeAdvertisement.name,
                amount: activeAdvertisement.price
            )
        )

        return activeAdvertisement.price
    }

    func calculateWeeklyCosts(
        summary: DaySummary,
        multiplier: Double
    ) -> Double {
        guard
            let activeAdvertisement = advertisementState
                .activeAdvertisement?.advertisement,
            activeAdvertisement.paymentSchedule == .weekly
        else {
            return 0.0
        }

        let proratedCost = activeAdvertisement.price * multiplier
        guard proratedCost > 0 else { return 0.0 }

        summary.cashFlowCosts.append(
            Cost(
                category: .advertising,
                displaySuffix: multiplier == 1.0 ? nil : "Prorated",
                name: activeAdvertisement.name,
                amount: proratedCost
            )
        )

        return proratedCost
    }
}

@Observable
final class AdvertisementState: PurchasableState {
    typealias PurchaseItem = Advertisement
    typealias RollbackState = ActiveAdvertisement

    let tiers: [AdvertisementTier]
    private(set) var activeAdvertisement: ActiveAdvertisement?
    private(set) var purchasedAdvertisementIDs: [String]

    var dimensionID: PurchaseCategory {
        .advertisement
    }

    var activeTier: AdvertisementTier? {
        guard let activeAdvertisement else {
            return nil
        }

        return tiers.first { $0.level == activeAdvertisement.tierLevel }
    }

    var nextTier: AdvertisementTier? {
        guard let activeLevel = activeTier?.level else {
            return nil
        }

        return tiers.first { $0.level == activeLevel + 1 }
    }

    init(
        tiers: [AdvertisementTier],
        activeAdvertisement: ActiveAdvertisement? = nil,
        purchasedAdvertisementIDs: [String] = []
    ) {
        let tierIDs = tiers.map(\.id)
        assert(
            Set(tierIDs).count == tierIDs.count,
            "Advertisement state cannot contain duplicate tiers."
        )

        let tierLevels = tiers.map(\.level)
        assert(
            Set(tierLevels).count == tierLevels.count,
            "Advertisement state must contain only one tier per level."
        )

        if let activeAdvertisement {
            assert(
                tiers.contains { tier in
                    tier.level == activeAdvertisement.tierLevel
                },
                "The active advertisement tier must belong to this state."
            )
        }

        assert(
            Set(purchasedAdvertisementIDs).count
                == purchasedAdvertisementIDs.count,
            "Advertisement purchase history cannot contain duplicates."
        )

        self.tiers = tiers.sorted { $0.level < $1.level }
        self.activeAdvertisement = activeAdvertisement
        self.purchasedAdvertisementIDs = purchasedAdvertisementIDs
    }

    func recordPurchasedAdvertisement(
        _ advertisement: Advertisement
    ) {
        guard !purchasedAdvertisementIDs.contains(
            advertisement.id.rawValue
        ) else {
            return
        }

        purchasedAdvertisementIDs.append(advertisement.id.rawValue)
    }

    func activateAdvertisement(
        _ advertisement: Advertisement,
        from tier: AdvertisementTier
    ) {
        guard tiers.contains(tier),
              tier.advertisements.contains(advertisement) else {
            preconditionFailure(
                "Cannot activate an advertisement outside this state."
            )
        }

        activeAdvertisement = ActiveAdvertisement(
            advertisement: advertisement,
            tierLevel: tier.level
        )
    }

    func captureRollbackState() -> ActiveAdvertisement {
        guard let activeAdvertisement else {
            preconditionFailure(
                "Advertisement purchases require an active starting state."
            )
        }

        return activeAdvertisement
    }

    func applyUpgrade(
        _ advertisement: Advertisement
    ) {
        guard let nextTier,
              nextTier.advertisements.contains(advertisement) else {
            preconditionFailure(
                "An advertisement upgrade must come from the next tier."
            )
        }

        recordPurchasedAdvertisement(advertisement)
        activateAdvertisement(advertisement, from: nextTier)
    }

    func revertUpgrade(
        to previousActiveAdvertisement: ActiveAdvertisement
    ) {
        if let purchasedAdvertisementID = activeAdvertisement?.id.rawValue,
           purchasedAdvertisementIDs.last == purchasedAdvertisementID {
            purchasedAdvertisementIDs.removeLast()
        }

        guard let previousTier = tiers.first(
            where: { $0.level == previousActiveAdvertisement.tierLevel }
        ) else {
            preconditionFailure(
                "Cannot restore an advertisement outside this state."
            )
        }

        activateAdvertisement(
            previousActiveAdvertisement.advertisement,
            from: previousTier
        )
    }
}
