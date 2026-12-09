import Foundation

enum CapacityType: Equatable {
    case total
    case additional
}

protocol CapacityProviding {
    var capacity: Int { get }
    var capacityType: CapacityType { get }
}

extension CapacityProviding {
    var capacityDisplayText: String {
        let prefix = capacityType == .additional ? "+" : ""
        return "\(prefix)\(capacity) / day"
    }
}

enum UpgradeTierLevel: Int, CaseIterable, Codable {
    case tierZero = 0
    case tierOne = 1
    case tierTwo = 2
    case tierThree = 3
    case tierFour = 4
    case tierFive = 5
}

enum CapacityUpgradeID: Hashable, Codable {
    case tier(UpgradeTierLevel)
    case secondaryEquipment(SecondaryCapacityStrength)
    case laborBaseline
    case laborSpecialist
    case sharedLabor
}

/// Connects an upgrade to its share of maximum potential sales.
/// The caller determines whether the value is a total replacement capacity or
/// an additive contribution.
struct CapacityUpgrade {
    let upgradeID: CapacityUpgradeID
    let scheduledCapacity: Double

    init(
        upgradeID: CapacityUpgradeID,
        scheduledCapacity: Double
    ) {
        assert(scheduledCapacity >= 0)

        self.upgradeID = upgradeID
        self.scheduledCapacity = scheduledCapacity
    }
}

/// Converts the scheduled share for an upgrade into whole production units.
struct CapacitySchedule {
    let upgrades: [CapacityUpgrade]

    init(
        upgrades: [CapacityUpgrade]
    ) {
        assert(!upgrades.isEmpty)

        let upgradeIDs = upgrades.map(\.upgradeID)
        assert(
            Set(upgradeIDs).count == upgradeIDs.count,
            "A capacity schedule cannot contain duplicate upgrade IDs."
        )

        self.upgrades = upgrades
    }

    func capacity(
        for upgradeID: CapacityUpgradeID,
        maximumSales: Int
    ) -> Int {
        assert(maximumSales > 0)

        guard let upgrade = upgrades.first(
            where: { $0.upgradeID == upgradeID }
        ) else {
            preconditionFailure(
                "Capacity schedule does not contain \(upgradeID)."
            )
        }

        return Int(
            (
                Double(maximumSales)
                    * upgrade.scheduledCapacity
            ).rounded()
        )
    }

    /// Convenience for contexts that use the game's standard fully-developed
    /// market-size target rather than a live GameState aggregation.
    func capacity(
        for upgradeID: CapacityUpgradeID,
        product: Product
    ) -> Int {
        capacity(
            for: upgradeID,
            maximumSales: MaximumSalesBalance.maximumSales(
                for: product,
                maximumMarketSizeMultiplier:
                    SimulationBalance.marketSize.targetMultiplier
            )
        )
    }

    func scheduledCapacity(
        for upgradeID: CapacityUpgradeID
    ) -> Double {
        guard let upgrade = upgrades.first(
            where: { $0.upgradeID == upgradeID }
        ) else {
            preconditionFailure(
                "Capacity schedule does not contain \(upgradeID)."
            )
        }

        return upgrade.scheduledCapacity
    }
}

/// Converts the maximum market-size multiplier into the maximum number of
/// products the business could sell on the standard-weather day used for
/// capacity balancing.
enum MaximumSalesBalance {
    static func maximumSales(
        for product: Product,
        maximumMarketSizeMultiplier: Double
    ) -> Int {
        assert(maximumMarketSizeMultiplier > 0)

        return Int(
            (
                Double(product.idealUnitsSold)
                    * maximumMarketSizeMultiplier
            ).rounded()
        )
    }
}

extension Product {
    /// Maximum sales under the game's standard fully-developed market-size
    /// target. Live gameplay uses GameState's aggregated maximum instead.
    var standardMaximumSales: Int {
        MaximumSalesBalance.maximumSales(
            for: self,
            maximumMarketSizeMultiplier:
                SimulationBalance.marketSize.targetMultiplier
        )
    }
}
