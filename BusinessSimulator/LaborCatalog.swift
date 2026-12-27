import Foundation

struct LaborCatalog {
    let capacitySchedule: CapacitySchedule

    let grillMaster: Labor
    let baker: Labor
    let mixologist: Labor
    let barista: Labor
    let prepCook: Labor
    let lineCook: Labor
    let counterAssistant: Labor
    let cleanupWorker: Labor

    init() {
        capacitySchedule = CapacitySchedule(
            upgrades: [
                CapacityUpgrade(
                    upgradeID: .laborBaseline,
                    scheduledCapacity: 1.20 / 3.30
                ),
                CapacityUpgrade(
                    upgradeID: .laborSpecialist,
                    scheduledCapacity: 0.90 / 3.30
                ),
                CapacityUpgrade(
                    upgradeID: .sharedLabor,
                    scheduledCapacity: 0.40 / 3.30
                )
            ]
        )

        grillMaster = Labor(
            id: LaborID(rawValue: "grill-master"),
            name: "Grill Master",
            smallIcon: .asset("grill_master"),
            description: "An experienced grill cook who keeps hot dogs moving quickly and consistently.",
            demandLevel: 2
        )

        baker = Labor(
            id: LaborID(rawValue: "baker"),
            name: "Baker",
            smallIcon: .asset("head_baker"),
            description: "A skilled baker who produces dependable pies while managing the ovens efficiently.",
            demandLevel: 2
        )

        mixologist = Labor(
            id: LaborID(rawValue: "mixologist"),
            name: "Mixologist",
            smallIcon: .asset("mixologist"),
            description: "A smoothie specialist who blends drinks quickly and delivers consistent quality.",
            demandLevel: 2
        )

        barista = Labor(
            id: LaborID(rawValue: "barista"),
            name: "Barista",
            smallIcon: .asset("barista"),
            description: "Prepares consistent batches of hot cocoa and keeps drinks flowing during service.",
            demandLevel: 2
        )

        prepCook = Labor(
            id: LaborID(rawValue: "prep-cook"),
            name: "Prep Cook",
            smallIcon: .asset("prep_specialist"),
            description: "Prepares ingredients ahead of service so production can continue without interruption.",
            demandLevel: 1
        )

        lineCook = Labor(
            id: LaborID(rawValue: "line-cook"),
            name: "Line Cook",
            smallIcon: .asset("line_cook"),
            description: "Supports daily production wherever extra hands are needed during busy service periods.",
            demandLevel: 1
        )

        counterAssistant = Labor(
            id: LaborID(rawValue: "counter-assistant"),
            name: "Counter Assistant",
            smallIcon: .asset("counter_assistant"),
            description: "Finishes drinks with toppings and helps keep the serving counter moving.",
            demandLevel: 1
        )

        cleanupWorker = Labor(
            id: LaborID(rawValue: "cleanup-worker"),
            name: "Cleanup Worker",
            smallIcon: .asset("clean_up_specialist"),
            description: "Keeps work areas clean and organized so the rest of the team can stay productive.",
            demandLevel: 1
        )
    }

    /// Returns the product specialist followed by three supporting workers.
    /// Capacity values are additive contributions above the player's baseline.
    func labor(
        for product: Product,
        maximumSales: Int
    ) -> [Labor] {
        var primaryLabor: Labor

        switch product.id {
        case .hotDogs:
            primaryLabor = grillMaster
        case .pies:
            primaryLabor = baker
        case .smoothies:
            primaryLabor = mixologist
        case .hotChocolate:
            primaryLabor = barista
        }

        let serviceWorker = product.id == .hotChocolate ? counterAssistant : lineCook
        let sharedLabor = [
            prepCook,
            serviceWorker,
            cleanupWorker
        ]
        primaryLabor.capacity = capacitySchedule.capacity(
            for: .laborSpecialist,
            maximumSales: maximumSales
        )
        primaryLabor.price = wage(
            for: primaryLabor,
            product: product
        )

        let secondaryLabor = sharedLabor.map { labor in
            var configuredLabor = labor
            configuredLabor.capacity = capacitySchedule.capacity(
                for: .sharedLabor,
                maximumSales: maximumSales
            )
            configuredLabor.price = wage(
                for: configuredLabor,
                product: product
            )
            return configuredLabor
        }

        return [primaryLabor] + secondaryLabor
    }

    func labor(
        for product: Product
    ) -> [Labor] {
        labor(
            for: product,
            maximumSales: product.standardMaximumSales
        )
    }

    private func wage(
        for labor: Labor,
        product: Product
    ) -> Double {
        let dailyBenefit = UpgradePricing.calculateDailyBenefit(
            tierLevel: 1,
            product: product,
            demandEffectScore: labor.demandEffectScore,
            demandWeight: LaborDimension.demandWeight,
            capacityEffect: .additive(labor.capacity)
        )

        return UpgradePricing.calculatePrice(
            dailyBenefit: dailyBenefit,
            paymentSchedule: labor.paymentSchedule,
            tierLevel: 1
        ).rounded()
    }
}
