import Foundation

struct GameSave: Codable {
    static let currentSchemaVersion = 24

    let schemaVersion: Int
    let finance: FinanceSave
    let calendar: CalendarSave
    let weather: WeatherSave
    let locationState: LocationStateSave
    let productState: ProductStateSave
    let inventoryStates: [InventoryStateSave]
    let reputation: ReputationSave
    let advertisementState: AdvertisementStateSave
    let equipmentState: EquipmentStateSave
    let laborState: LaborStateSave
    let storageState: StorageStateSave
    let transportState: TransportStateSave
    let certificationState: CertificationStateSave
    let pendingBusinessEvents: [BusinessEvent]
    let pendingUpgrades: [PendingUpgrade]
    let upgradeTracker: UpgradeTrackerSave
    let summaries: [DaySummarySave]
}

struct FinanceSave: Codable {
    let actualBalance: Double
}

struct CalendarSave: Codable {
    let simulationDay: Int
    let operatingPeriodDay: Int
    let operatingPeriod: OperatingPeriod?
    let currentDate: Date
}

struct WeatherSave: Codable {
    let weeklyForecast: [DailyWeatherSave]
}

struct LocationStateSave: Codable {
    let activeLocationID: LocationID
}

struct DailyWeatherSave: Codable {
    let date: Date
    let highTemperature: Int
    let lowTemperature: Int
    let condition: WeatherCondition
}

struct ProductStateSave: Codable {
    let productID: ProductID
    let price: Double
}

struct InventoryStateSave: Codable {
    let inventoryID: InventoryType
    let purchasesByDay: [Int: InventoryPurchaseDay]
    let recipeAmountMultiplier: Double
    let lifespanMultiplier: Double
    let purchaseAmountMultiplier: Double
    let purchaseUnitCostMultiplier: Double
    let isActive: Bool
}

struct ReputationSave: Codable {
    let overallReputation: Double
    let overallFactorScores: ReputationFactorScores
    let recentOverallReputations: [Double]
    let hasRatings: Bool
}

struct AdvertisementStateSave: Codable {
    let activeAdvertisement: ActiveAdvertisement
    let purchasedAdvertisementIDs: [String]
}

struct EquipmentStateSave: Codable {
    let activePrimaryEquipment: ActivePrimaryEquipment
    let ownedSecondaryEquipment: SecondaryEquipmentCollection
}

struct LaborStateSave: Codable {
    let ownedLabor: LaborCollection
}

struct StorageStateSave: Codable {
    let activeStorage: ActiveStorage
}

struct TransportStateSave: Codable {
    let activeTransport: ActiveTransport
}

struct CertificationStateSave: Codable {
    let startDate: Date
    let achievedLevel: CertificationLevel?
    let lastAttemptDate: Date?
    let lastCompletedOperatingPeriodNumber: Int?
}

struct UpgradeTrackerSave: Codable {
    let lastUpgradeSimulationDay: Int?
    let lastUpgradeWeekStartDate: Date?
}

struct DaySummarySave: Codable {
    let day: Int
    let locationID: LocationID
    let startingBalance: Double
    let type: DaySummaryType
    let demandedSales: Int
    let sales: Int
    let revenue: Double
    let price: Double?
    let idealPrice: Double?
    let highTemperature: Int?
    let lowTemperature: Int?
    let weatherDemandMultiplier: Double?
    let businessReputation: Double?
    let equipmentLevel: Int?
    let advertisementLevel: Int?
    let salesLimits: [SalesLimit]
    let consumedIngredientCost: Double
    let expiredIngredientCost: Double
    let economicCosts: [CostSave]
    let cashFlowCosts: [CostSave]
    let businessEvents: [BusinessEvent]
    let dailyReputationResult: DailyReputationResult?
    let sections: [SummarySectionSave]
}

struct CostSave: Codable {
    /// Optional so saves created before financial reporting remain restorable.
    let category: CostCategory?
    let displaySuffix: String?
    let name: String
    let amount: Double
}

struct SummarySectionSave: Codable {
    let name: String
    let notes: [String]
}

// MARK: - GameState Conversion

extension GameSave {
    init(gameState: GameState) {
        guard
            let finance = gameState.finance,
            let calendar = gameState.calendar,
            let weather = gameState.weather,
            let locationState = gameState.locationState,
            let productState = gameState.productState,
            let reputation = gameState.reputation,
            let advertisementState = gameState.advertisementState,
            let activeAdvertisement = advertisementState.activeAdvertisement,
            let equipmentState = gameState.equipmentState,
            let laborState = gameState.laborState,
            let storageState = gameState.storageState,
            let transportState = gameState.transportState,
            let certificationState = gameState.certificationState
        else {
            preconditionFailure(
                "A business must be initialized before it can be saved."
            )
        }

        schemaVersion = Self.currentSchemaVersion

        self.finance = FinanceSave(
            actualBalance: finance.actualBalance
        )

        self.calendar = CalendarSave(
            simulationDay: calendar.simulationDay,
            operatingPeriodDay: calendar.operatingPeriodDay,
            operatingPeriod: calendar.operatingPeriod,
            currentDate: calendar.currentDate
        )

        self.weather = WeatherSave(
            weeklyForecast: weather.weeklyForecast.map { dailyWeather in
                DailyWeatherSave(
                    date: dailyWeather.date,
                    highTemperature: dailyWeather.highTemperature,
                    lowTemperature: dailyWeather.lowTemperature,
                    condition: dailyWeather.condition
                )
            }
        )

        self.locationState = LocationStateSave(
            activeLocationID: locationState.activeLocationID
        )

        self.productState = ProductStateSave(
            productID: productState.product.id,
            price: productState.price
        )

        inventoryStates = productState.allProductInventoryStates.map {
            productInventoryState in
            InventoryStateSave(
                inventoryID:
                    productInventoryState.productInventory.inventory.id,
                purchasesByDay: productInventoryState.inventoryByAge.purchasesByDay,
                recipeAmountMultiplier:
                    productInventoryState.recipeAmountMultiplier,
                lifespanMultiplier:
                    productInventoryState.lifespanMultiplier,
                purchaseAmountMultiplier:
                    productInventoryState.purchaseAmountMultiplier,
                purchaseUnitCostMultiplier:
                    productInventoryState.purchaseUnitCostMultiplier,
                isActive: productInventoryState.isActive
            )
        }

        self.reputation = ReputationSave(
            overallReputation: reputation.overallReputation,
            overallFactorScores: reputation.overallFactorScores,
            recentOverallReputations: reputation.recentOverallReputations,
            hasRatings: reputation.hasRatings
        )

        self.advertisementState = AdvertisementStateSave(
            activeAdvertisement: activeAdvertisement,
            purchasedAdvertisementIDs:
                advertisementState.purchasedAdvertisementIDs
        )

        self.equipmentState = EquipmentStateSave(
            activePrimaryEquipment:
                equipmentState.activePrimaryEquipment,
            ownedSecondaryEquipment:
                equipmentState.ownedSecondaryEquipment
        )

        self.laborState = LaborStateSave(
            ownedLabor: laborState.ownedLabor
        )

        self.storageState = StorageStateSave(
            activeStorage: storageState.activeStorage
        )

        self.transportState = TransportStateSave(
            activeTransport: transportState.activeTransport
        )

        self.certificationState = CertificationStateSave(
            startDate: certificationState.startDate,
            achievedLevel: certificationState.achievedLevel,
            lastAttemptDate: certificationState.lastAttemptDate,
            lastCompletedOperatingPeriodNumber:
                certificationState.lastCompletedOperatingPeriodNumber
        )

        pendingBusinessEvents = gameState.pendingBusinessEvents
        pendingUpgrades = gameState.pendingUpgrades
        upgradeTracker = UpgradeTrackerSave(
            lastUpgradeSimulationDay:
                gameState.upgradeTracker.lastUpgradeSimulationDay,
            lastUpgradeWeekStartDate:
                gameState.upgradeTracker.lastUpgradeWeekStartDate
        )

        summaries = gameState.simulationSummary.daySummaries.map { summary in
            DaySummarySave(
                day: summary.day,
                locationID: summary.locationID,
                startingBalance: summary.startingBalance,
                type: summary.type,
                demandedSales: summary.demandedSales,
                sales: summary.sales,
                revenue: summary.revenue,
                price: summary.price,
                idealPrice: summary.idealPrice,
                highTemperature: summary.highTemperature,
                lowTemperature: summary.lowTemperature,
                weatherDemandMultiplier: summary.weatherDemandMultiplier,
                businessReputation: summary.businessReputation,
                equipmentLevel: summary.equipmentLevel,
                advertisementLevel: summary.advertisementLevel,
                salesLimits: summary.salesLimits,
                consumedIngredientCost: summary.consumedIngredientCost,
                expiredIngredientCost: summary.expiredIngredientCost,
                economicCosts: summary.economicCosts.map { cost in
                    CostSave(
                        category: cost.category,
                        displaySuffix: cost.displaySuffix,
                        name: cost.name,
                        amount: cost.amount
                    )
                },
                cashFlowCosts: summary.cashFlowCosts.map { cost in
                    CostSave(
                        category: cost.category,
                        displaySuffix: cost.displaySuffix,
                        name: cost.name,
                        amount: cost.amount
                    )
                },
                businessEvents: summary.businessEvents,
                dailyReputationResult: summary.dailyReputationResult,
                sections: summary.sections.map { section in
                    SummarySectionSave(
                        name: section.name,
                        notes: section.notes
                    )
                }
            )
        }
    }
}
