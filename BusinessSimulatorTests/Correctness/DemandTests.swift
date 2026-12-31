import Foundation
import SwiftUI
import Testing
@testable import BusinessSimulator

struct DemandTests {}

// MARK: - Total Demand Allocation

extension DemandTests {

    @Test
    func demandDimensionWeightsMatchBalancingContract() {
        #expect(AdvertisementDimension.demandWeight == 0.10)
        #expect(EquipmentDimension.primaryDemandWeight == 0.10)
        #expect(EquipmentDimension.secondaryDemandWeight == 0.15)
        #expect(LaborDimension.demandWeight == 0.18)
        #expect(BusinessReputationDimension.demandWeight == 0.35)
        #expect(WeatherDimension.demandWeight == 0.12)

        let totalDemandWeight =
            WeatherDimension.demandWeight
            + EquipmentDimension.primaryDemandWeight
            + EquipmentDimension.secondaryDemandWeight
            + LaborDimension.demandWeight
            + AdvertisementDimension.demandWeight
            + BusinessReputationDimension.demandWeight

        #expect(abs(totalDemandWeight - 1.0) < 0.000_001)
    }

    @Test
    func fullyUpgradedLocationTwoDemandMultiplierIsTwoPointFourThreeSevenFive() {
        let fullEffectMultipliers = [
            AdvertisementDimension.demandWeight,
            EquipmentDimension.primaryDemandWeight,
            EquipmentDimension.secondaryDemandWeight,
            LaborDimension.demandWeight,
            BusinessReputationDimension.demandWeight,
            WeatherDimension.demandWeight
        ].map {
            SimulationBalance.demand.multiplier(
                weight: $0,
                effectScore: 1.0
            )
        }
        let demandMultiplier = fullEffectMultipliers.reduce(1.0, *)
            * LocationTierLevel.tierTwo.demandMultiplier

        #expect(abs(demandMultiplier - 2.4375) < 0.000_001)
    }
}

// MARK: - Inventory Demand

struct InventoryDemandCase: Sendable {
    let name: String
    let currentDay: Int
    let butterPurchaseDay: Int
    let applePurchaseDay: Int
    let expectedDemand: Double
}

private let inventoryDemandCases = [
    InventoryDemandCase(
        name: "both ingredients have intermediate freshness",
        currentDay: 3,
        butterPurchaseDay: 1,
        applePurchaseDay: 0,
        expectedDemand: 0.966555
    ),
    InventoryDemandCase(
        name: "both ingredients have zero freshness",
        currentDay: 4,
        butterPurchaseDay: 0,
        applePurchaseDay: 0,
        expectedDemand: 0.93
    ),
    InventoryDemandCase(
        name: "both ingredients are fully fresh",
        currentDay: 4,
        butterPurchaseDay: 4,
        applePurchaseDay: 4,
        expectedDemand: 1
    ),
    InventoryDemandCase(
        name: "one ingredient is partially fresh and one is fully fresh",
        currentDay: 4,
        butterPurchaseDay: 2,
        applePurchaseDay: 4,
        expectedDemand: 0.994572
    ),
    InventoryDemandCase(
        name: "one ingredient is partially fresh and one has zero freshness",
        currentDay: 4,
        butterPurchaseDay: 2,
        applePurchaseDay: 0,
        expectedDemand: 0.945310
    )
]

extension DemandTests {

    @Test(arguments: inventoryDemandCases)
    func inventoryDemandCombinesFreshnessCoefficients(
        testCase: InventoryDemandCase
    ) {
        let butter = Inventory(
            type: .butter,
            name: "Butter",
            smallIcon: .emoji("🧈"),
            pricePerUnit: 8,
            amount: 4,
            lifespan: 4
        )

        let apple = Inventory(
            type: .apple,
            name: "Apples",
            smallIcon: .emoji("🍎"),
            pricePerUnit: 60,
            amount: 100,
            lifespan: 4
        )

        let productInventories = [
            ProductInventory(
                inventory: butter,
                amount: 0.5,
                freshnessCoefficient: 0.3
            ),
            ProductInventory(
                inventory: apple,
                amount: 5,
                freshnessCoefficient: 0.7
            )
        ]

        let product = Product(
            id: .pies,
            singularName: "Test Product",
            pluralName: "Test Products",
            smallIcon: .emoji("🧪"),
            accent: .brown,
            description: "Inventory demand test product.",
            productLine: FoodProductLine(),
            productInventories: productInventories,
            upgradeProductInventories: [],
            instructions: [],
            baseIdealPrice: 1,
            idealUnitsSold: 1,
            priceSensitivity: 1,
            temperatureInterpolationFormula: .coldWeather,
            recurringOperatingPeriodStartDate: OperatingPeriodCalendarDate(month: 9, day: 1),
            recurringOperatingPeriodEndDate: OperatingPeriodCalendarDate(month: 11, day: 30)
        )

        let productState = ProductState(
            product: product,
            currentDay: testCase.currentDay
        )

        let butterState = productState.productInventoryStates.first {
            $0.id == .butter
        }!
        butterState.fixtureBasePackagesByDay = [
            testCase.butterPurchaseDay: 1
        ]

        let appleState = productState.productInventoryStates.first {
            $0.id == .apple
        }!
        appleState.fixtureBasePackagesByDay = [
            testCase.applePurchaseDay: 1
        ]

        let inventoryDimension = InventoryDimension(
            productState: productState
        )

        let demand = inventoryDimension.calculateDemand()

        #expect(
            abs(demand - testCase.expectedDemand) < 0.000_001
        )
    }
}

// MARK: - Equipment Demand

extension DemandTests {

    @MainActor
    @Test
    func tierZeroEquipmentWithoutSecondaryEquipmentHasNeutralDemand() throws {
        let dimension = try makeEquipmentDimensionForDemand()

        #expect(abs(dimension.calculateDemand() - 1.0) < 0.000_001)
    }

    @MainActor
    @Test
    func primaryEquipmentUsesPrimaryDemandWeight() throws {
        let tierLevel = 2
        let context = try makeEquipmentDemandContext(
            primaryTierLevel: tierLevel
        )
        let activeEquipment = context.state.activePrimaryEquipment.equipment
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: EquipmentDimension.primaryDemandWeight,
            effectScore: activeEquipment.demandEffectScore
        )

        let demand = EquipmentDimension(
            equipmentState: context.state
        ).calculateDemand()

        #expect(abs(demand - expectedDemand) < 0.000_001)
    }

    @MainActor
    @Test
    func secondaryEquipmentDemandBenefitsAccumulate() throws {
        let context = try makeEquipmentDemandContext(
            ownedSecondaryCount: 3
        )
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: EquipmentDimension.secondaryDemandWeight,
            effectScore: context.state.ownedSecondaryEquipment
                .totalDemandEffectScore
        )

        let demand = EquipmentDimension(
            equipmentState: context.state
        ).calculateDemand()

        #expect(abs(demand - expectedDemand) < 0.000_001)
    }

    @MainActor
    @Test
    func primaryAndSecondaryEquipmentDemandCombineMultiplicatively() throws {
        let context = try makeEquipmentDemandContext(
            primaryTierLevel: 3,
            ownedSecondaryCount: 2
        )
        let primaryEffectScore = context.state.activePrimaryEquipment
            .equipment.demandEffectScore
        let secondaryEffectScore = context.state.ownedSecondaryEquipment
            .totalDemandEffectScore
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: EquipmentDimension.primaryDemandWeight,
            effectScore: primaryEffectScore
        ) * SimulationBalance.demand.multiplier(
            weight: EquipmentDimension.secondaryDemandWeight,
            effectScore: secondaryEffectScore
        )

        let demand = EquipmentDimension(
            equipmentState: context.state
        ).calculateDemand()

        #expect(abs(demand - expectedDemand) < 0.000_001)
    }
}

private struct EquipmentDemandContext {
    let state: EquipmentState
}

@MainActor
private func makeEquipmentDimensionForDemand() throws -> EquipmentDimension {
    let context = try makeEquipmentDemandContext()
    return EquipmentDimension(equipmentState: context.state)
}

@MainActor
private func makeEquipmentDemandContext(
    primaryTierLevel: Int = 0,
    ownedSecondaryCount: Int = 0
) throws -> EquipmentDemandContext {
    let product = try #require(
        ProductCatalog().products.first { $0.id == .pies }
    )
    let catalog = EquipmentCatalog()
    let primaryTiers = catalog.primaryTiers(for: product)
    let activeTier = try #require(
        primaryTiers.first { $0.level == primaryTierLevel }
    )
    let activeEquipment = try #require(activeTier.equipment.first)
    let secondaryCatalog = catalog.secondaryEquipment(for: product)
    let ownedSecondaryEquipment = SecondaryEquipmentCollection(
        equipment: Array(
            secondaryCatalog.equipment.prefix(ownedSecondaryCount)
        )
    )

    return EquipmentDemandContext(
        state: EquipmentState(
            primaryTiers: primaryTiers,
            secondaryEquipmentCatalog: secondaryCatalog,
            activePrimaryEquipment: ActivePrimaryEquipment(
                equipment: activeEquipment,
                tierLevel: activeTier.level
            ),
            ownedSecondaryEquipment: ownedSecondaryEquipment
        )
    )
}

// MARK: - Labor Demand

extension DemandTests {

    @MainActor
    @Test
    func laborWithoutHiredWorkersHasNeutralDemand() {
        let dimension = makeLaborDimensionForDemand()

        #expect(abs(dimension.calculateDemand() - 1.0) < 0.000_001)
    }

    @MainActor
    @Test
    func hiredLaborUsesCumulativeEffectScoreAndLaborWeight() {
        let context = makeLaborDemandContext(ownedWorkerCount: 2)
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: LaborDimension.demandWeight,
            effectScore: context.state.totalDemandEffectScore
        )

        let demand = LaborDimension(
            laborState: context.state
        ).calculateDemand()

        #expect(abs(demand - expectedDemand) < 0.000_001)
    }

    @MainActor
    @Test
    func fullyStaffedLaborUsesCompleteDemandAllocation() {
        let context = makeLaborDemandContext(ownedWorkerCount: 4)
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: LaborDimension.demandWeight,
            effectScore: 1.0
        )

        let demand = LaborDimension(
            laborState: context.state
        ).calculateDemand()

        #expect(
            abs(context.state.totalDemandEffectScore - 1.0)
                < 0.000_001
        )
        #expect(abs(demand - expectedDemand) < 0.000_001)
    }
}

private struct LaborDemandContext {
    let state: LaborState
}

@MainActor
private func makeLaborDimensionForDemand() -> LaborDimension {
    LaborDimension(
        laborState: makeLaborDemandContext().state
    )
}

@MainActor
private func makeLaborDemandContext(
    ownedWorkerCount: Int = 0
) -> LaborDemandContext {
    let product = ProductCatalog().product(for: .pies)
    let catalogLabor = LaborCatalog().labor(for: product)
    let state = LaborState(
        laborCatalog: LaborCollection(labor: catalogLabor),
        maximumSales: product.standardMaximumSales
    )

    for worker in catalogLabor.prefix(ownedWorkerCount) {
        state.applyUpgrade(worker)
    }

    return LaborDemandContext(state: state)
}

// MARK: - Advertisements

struct AdvertisementDemandCase: Sendable {
    let name: String
    let demandLevel: Int
}

private let advertisementDemandCases = (0...5).map { demandLevel in
    AdvertisementDemandCase(
        name: "demand level \(demandLevel)",
        demandLevel: demandLevel
    )
}

extension DemandTests {

    @Test(arguments: advertisementDemandCases)
    func advertisementReturnsExpectedDemand(
        testCase: AdvertisementDemandCase
    ) {
        let totalLevels = 5
        let advertisementDimension = makeAdvertisementDimension(
            demandLevel: testCase.demandLevel,
            marketSizeLevel: 0,
            totalLevels: totalLevels
        )
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: AdvertisementDimension.demandWeight,
            effectScore: Double(testCase.demandLevel)
                / Double(totalLevels)
        )

        let demand = advertisementDimension.calculateDemand()

        #expect(
            abs(demand - expectedDemand) < 0.000_001,
            Comment(rawValue: testCase.name)
        )
    }

    @Test
    func advertisementMarketSizeLevelDoesNotAffectDemand() {
        let lowMarketSizeDemand = makeAdvertisementDimension(
            demandLevel: 3,
            marketSizeLevel: 0
        ).calculateDemand()
        let highMarketSizeDemand = makeAdvertisementDimension(
            demandLevel: 3,
            marketSizeLevel: 5
        ).calculateDemand()

        #expect(
            abs(lowMarketSizeDemand - highMarketSizeDemand) < 0.000_001
        )
    }
}

// MARK: - Business Reputation Demand

struct ReputationDemandCase: Sendable {
    let name: String
    let overallReputation: Double
    let expectedEffectScore: Double
}

private let reputationDemandCases = [
    ReputationDemandCase(
        name: "minimum reputation has maximum negative effect",
        overallReputation: 0.0,
        expectedEffectScore: -1.0
    ),
    ReputationDemandCase(
        name: "reputation halfway below neutral has half negative effect",
        overallReputation: 37.5,
        expectedEffectScore: -0.5
    ),
    ReputationDemandCase(
        name: "neutral reputation does not affect demand",
        overallReputation: 75.0,
        expectedEffectScore: 0.0
    ),
    ReputationDemandCase(
        name: "reputation halfway above neutral has half positive effect",
        overallReputation: 87.5,
        expectedEffectScore: 0.5
    ),
    ReputationDemandCase(
        name: "maximum reputation has maximum positive effect",
        overallReputation: 100.0,
        expectedEffectScore: 1.0
    )
]

extension DemandTests {

    @Test(arguments: reputationDemandCases)
    func reputationReturnsExpectedDemand(
        testCase: ReputationDemandCase
    ) {
        let reputation = BusinessReputationState(
            overallReputation: testCase.overallReputation
        )
        let locationCatalog = LocationCatalog()
        let locationState = LocationState(
            tiers: locationCatalog.tiersByProduct[.hotDogs]!,
            activeLocationID: locationCatalog.home.id
        )
        let reputationDimension = BusinessReputationDimension(
            reputation: reputation,
            locationState: locationState
        )
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: BusinessReputationDimension.demandWeight,
            effectScore: testCase.expectedEffectScore
        )

        let demand = reputationDimension.calculateDemand()

        #expect(
            abs(demand - expectedDemand) < 0.000_001,
            Comment(rawValue: testCase.name)
        )
    }
}

private func makeAdvertisementDimension(
    demandLevel: Int,
    marketSizeLevel: Int,
    totalLevels: Int = 5
) -> AdvertisementDimension {
    let advertisement = Advertisement(
        id: AdvertisementID(rawValue: "demand-test-advertisement"),
        name: "Demand Test Advertisement",
        smallIcon: .system("megaphone.fill"),
        description: "Tests advertisement demand.",
        paymentSchedule: .oneTime,
        demandLevel: demandLevel,
        marketSizeLevel: marketSizeLevel,
        totalLevels: totalLevels
    )
    let tier = AdvertisementTier(
        id: AdvertisementTierID(rawValue: "demand-test-tier"),
        level: 0,
        advertisements: [advertisement],
        product: ProductCatalog().product(for: .pies),
        requiredLocationTier: .tierOne
    )
    let advertisementState = AdvertisementState(
        tiers: [tier],
        activeAdvertisement: ActiveAdvertisement(
            advertisement: advertisement,
            tierLevel: tier.level
        )
    )

    return AdvertisementDimension(
        advertisementState: advertisementState,
        businessHours: BusinessHours(
            openingTime: BusinessTime(hour: 9, minute: 0),
            closingTime: BusinessTime(hour: 17, minute: 0)
        )
    )
}

// MARK: - Weather Demand

struct WeatherDemandCase: Sendable {
    let name: String
    let productID: String
    let highTemperature: Int
    let expectedEffectScore: Double
}

private let weatherDemandCases = [
    WeatherDemandCase(
        name: "smoothies at neutral temperature",
        productID: "smoothies",
        highTemperature: 68,
        expectedEffectScore: 0.0
    ),
    WeatherDemandCase(
        name: "smoothies above neutral temperature",
        productID: "smoothies",
        highTemperature: 79,
        expectedEffectScore: 0.5
    ),
    WeatherDemandCase(
        name: "smoothies below neutral temperature",
        productID: "smoothies",
        highTemperature: 57,
        expectedEffectScore: -0.5
    ),
    WeatherDemandCase(
        name: "smoothies at maximum favorable temperature",
        productID: "smoothies",
        highTemperature: 90,
        expectedEffectScore: 1.0
    ),
    WeatherDemandCase(
        name: "smoothies above maximum favorable temperature",
        productID: "smoothies",
        highTemperature: 106,
        expectedEffectScore: 1.0
    ),
    WeatherDemandCase(
        name: "smoothies at extreme unfavorable temperature",
        productID: "smoothies",
        highTemperature: 25,
        expectedEffectScore: -43.0 / 22.0
    ),
    WeatherDemandCase(
        name: "hot cocoa at neutral temperature",
        productID: "hotChocolate",
        highTemperature: 65,
        expectedEffectScore: 0.0
    ),
    WeatherDemandCase(
        name: "hot cocoa below neutral temperature",
        productID: "hotChocolate",
        highTemperature: 55,
        expectedEffectScore: 0.5
    ),
    WeatherDemandCase(
        name: "hot cocoa above neutral temperature",
        productID: "hotChocolate",
        highTemperature: 75,
        expectedEffectScore: -0.5
    ),
    WeatherDemandCase(
        name: "hot cocoa at maximum favorable temperature",
        productID: "hotChocolate",
        highTemperature: 45,
        expectedEffectScore: 1.0
    ),
    WeatherDemandCase(
        name: "hot cocoa beyond maximum favorable temperature",
        productID: "hotChocolate",
        highTemperature: 25,
        expectedEffectScore: 1.0
    ),
    WeatherDemandCase(
        name: "hot cocoa at extreme unfavorable temperature",
        productID: "hotChocolate",
        highTemperature: 106,
        expectedEffectScore: -2.05
    ),
    WeatherDemandCase(
        name: "hot dogs at lower neutral temperature",
        productID: "hotDogs",
        highTemperature: 50,
        expectedEffectScore: 0.0
    ),
    WeatherDemandCase(
        name: "hot dogs on rising interpolation",
        productID: "hotDogs",
        highTemperature: 60,
        expectedEffectScore: 0.5
    ),
    WeatherDemandCase(
        name: "hot dogs at lower ideal boundary",
        productID: "hotDogs",
        highTemperature: 70,
        expectedEffectScore: 1.0
    ),
    WeatherDemandCase(
        name: "hot dogs inside ideal range",
        productID: "hotDogs",
        highTemperature: 75,
        expectedEffectScore: 1.0
    ),
    WeatherDemandCase(
        name: "hot dogs at upper ideal boundary",
        productID: "hotDogs",
        highTemperature: 80,
        expectedEffectScore: 1.0
    ),
    WeatherDemandCase(
        name: "hot dogs on falling interpolation",
        productID: "hotDogs",
        highTemperature: 87,
        expectedEffectScore: 8.0 / 15.0
    ),
    WeatherDemandCase(
        name: "hot dogs at upper neutral temperature",
        productID: "hotDogs",
        highTemperature: 95,
        expectedEffectScore: 0.0
    ),
    WeatherDemandCase(
        name: "hot dogs below lower neutral temperature",
        productID: "hotDogs",
        highTemperature: 25,
        expectedEffectScore: -1.5
    ),
    WeatherDemandCase(
        name: "hot dogs above upper neutral temperature",
        productID: "hotDogs",
        highTemperature: 106,
        expectedEffectScore: -11.0 / 15.0
    )
]

extension DemandTests {

    @Test(arguments: weatherDemandCases)
    func weatherDemandUsesProductTemperatureCurve(
        testCase: WeatherDemandCase
    ) {
        let demand = weatherDemand(
            productID: testCase.productID,
            highTemperature: testCase.highTemperature
        )
        let expectedDemand = pow(
            SimulationBalance.demand.totalGrowthFactor,
            WeatherDimension.demandWeight
                * testCase.expectedEffectScore
        )

        #expect(
            abs(demand - expectedDemand) < 0.000_001,
            Comment(rawValue: testCase.name)
        )
    }

    @Test
    func colderWeatherIncreasesHotCocoaDemand() {
        let coldDayDemand = weatherDemand(
            productID: ProductID.hotChocolate.rawValue,
            highTemperature: 45,
            lowTemperature: 25
        )
        let warmDayDemand = weatherDemand(
            productID: ProductID.hotChocolate.rawValue,
            highTemperature: 80,
            lowTemperature: 60
        )

        #expect(coldDayDemand > warmDayDemand)
    }

    @Test(arguments: [25, 50, 60, 70, 75, 80, 87, 95, 106])
    func piesAndHotDogsRespondTheSameWayToTemperature(temperature: Int) {
        let pieDemand = weatherDemand(
            productID: ProductID.pies.rawValue,
            highTemperature: temperature
        )
        let hotDogDemand = weatherDemand(
            productID: ProductID.hotDogs.rawValue,
            highTemperature: temperature
        )

        #expect(pieDemand == hotDogDemand)
    }

    @Test
    func weatherConditionDoesNotAffectDemand() {
        let conditions: [WeatherCondition] = [
            .sunny,
            .cloudy,
            .rain,
            .snow
        ]

        let demands = conditions.map {
            weatherDemand(
                productID: "smoothies",
                highTemperature: 79,
                condition: $0
            )
        }

        #expect(
            demands.allSatisfy {
                abs($0 - demands[0]) < 0.000_001
            }
        )
    }

    @Test
    func weatherDemandUsesSixtyPercentOfDailyTemperatureRange() {
        let demand = weatherDemand(
            productID: "smoothies",
            highTemperature: 90,
            lowTemperature: 50
        )
        let expectedTemperature = 50.0 + ((90.0 - 50.0) * 0.60)
        let expectedEffectScore = (expectedTemperature - 68.0) / 22.0
        let expectedDemand = SimulationBalance.demand.multiplier(
            weight: WeatherDimension.demandWeight,
            effectScore: expectedEffectScore
        )

        #expect(
            abs(demand - expectedDemand) < 0.000_001
        )
    }

    private func weatherDemand(
        productID: String,
        highTemperature: Int,
        lowTemperature: Int? = nil,
        condition: WeatherCondition = .cloudy
    ) -> Double {
        let productID = ProductID(rawValue: productID)!
        let product = ProductCatalog().products.first {
            $0.id == productID
        }!
        let calendar = GameCalendar()
        let weatherState = WeatherState(
            weeklyForecast: [
                DailyWeather(
                    date: calendar.currentDate,
                    highTemperature: highTemperature,
                    lowTemperature: lowTemperature ?? highTemperature,
                    condition: condition
                )
            ]
        )
        let weatherDimension = WeatherDimension(
            weatherState: weatherState,
            product: product,
            calendar: calendar
        )

        return weatherDimension.calculateDemand()
    }
}
