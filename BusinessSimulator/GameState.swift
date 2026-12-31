//
//  GameState.swift
//  HelloSwift
//
//  Created by jon mantooth on 7/16/26.
//

import Foundation
import Observation

enum GameStateRestoreError: Error {
    case productNotFound(ProductID)
    case invalidLocationData
    case invalidInventoryData
    case invalidAdvertisementData
    case invalidEquipmentData
    case invalidLaborData
    case invalidStorageData
    case invalidTransportData
}

@Observable
final class GameState {
    private static let startingDay = 1

    var finance: Finance!
    var businessAnalytics: BusinessAnalytics!
    var calendar: GameCalendar!
    var weather: WeatherState!
    var locationState: LocationState?

    var productState: ProductState?
    var reputation: BusinessReputationState?
    var advertisementState: AdvertisementState?
    var equipmentState: EquipmentState?
    var laborState: LaborState?
    var storageState: StorageState?
    var transportState: TransportState?
    var certificationState: CertificationState?
    var businessHours: BusinessHours?
    var production: Production?
    var distribution: Distribution?
    var marketing: MarketingDepartment?
    var environment: EnvironmentDepartment?
    var pendingBusinessEvents: [BusinessEvent] = []
    var pendingUpgrades: [PendingUpgrade] = []
    var upgradeTracker = UpgradeTracker()
    var simulationSummary : SimulationSummary = SimulationSummary()
    private(set) var maximumSales: Int?

    var departments: [any Department] {
        guard let production,
              let distribution,
              let marketing,
              let environment else {
            preconditionFailure(
                "Business departments must be initialized before use."
            )
        }

        return [
            production,
            distribution,
            marketing,
            environment
        ]
    }

    // Total cost of pending outflows. This is helpful in getting the displayed balance correct
    // when restoring game and also when keeping up with ingredients that are in the car tbut not yet
    // purchased
    var pendingOutflowTotal: Double {
        pendingBusinessEvents.reduce(0.0) {
            total, businessEvent in
            guard let transaction = businessEvent.financialTransaction,
                  transaction.direction == .outflow else {
                return total
            }

            return total + transaction.amount
        }
    }

    func movePendingBusinessEvents(
        to summary: DaySummary
    ) {
        for businessEvent in pendingBusinessEvents {
            summary.businessEvents.append(businessEvent)

            if let transaction = businessEvent.financialTransaction,
               transaction.direction == .outflow {
                summary.cashFlowCosts.append(
                    Cost(
                        category: businessEvent.costCategory,
                        name: businessEvent.title,
                        amount: transaction.amount
                    )
                )
            }
        }

        pendingBusinessEvents.removeAll()
    }

    /// Routes delayed upgrades to the state responsible for applying them.
    func applyPendingUpgrades() {
        for pendingUpgrade in pendingUpgrades {
            switch pendingUpgrade {
            case let .ingredient(ingredientUpgrade):
                productState!.applyIngredientUpgrade(
                    ingredientUpgrade
                )
            }
        }

        pendingUpgrades.removeAll()
    }
    
    func initializeBusiness(
        product: Product,
        startingDate: Date = GameCalendar.defaultStartingDate
    ) {
        self.pendingBusinessEvents = []
        self.pendingUpgrades = []
        self.calendar = GameCalendar(
            simulationDay: Self.startingDay,
            currentDate: startingDate
        )
        self.weather = WeatherState()
        self.upgradeTracker = UpgradeTracker()
        self.businessAnalytics = BusinessAnalytics(product: product)

        let locationCatalog = LocationCatalog()
        let locationTiers = locationCatalog.tiersByProduct[product.id]!
        self.locationState = LocationState(
            tiers: locationTiers,
            activeLocationID: locationTiers[0].locations[0].id
        )

        let productState = ProductState(
            product: product,
            currentDay: self.calendar.simulationDay,
            price: 0.00
        )
        
        self.productState = productState
        self.finance = Finance(
            product: product,
            productInventoryStates: productState.productInventoryStates
        )
        self.reputation = BusinessReputationState()
        self.businessHours = BusinessHours(
            openingTime: BusinessTime(hour: 9, minute: 0),
            closingTime: BusinessTime(hour: 17, minute: 0)
        )

        let advertisementCatalog = AdvertisementCatalog(product: product)
        self.advertisementState = AdvertisementState(
            tiers: advertisementCatalog.tiersByProduct[product.id]!,
            activeAdvertisement: ActiveAdvertisement(
                advertisement: advertisementCatalog.noAdvertisement,
                tierLevel: 0
            )
        )

        self.transportState = TransportState(
            tiers: TransportCatalog().tiers(for: product)
        )
        self.certificationState = CertificationState(
            product: product.id,
            startDate: self.calendar.currentDate
        )

        let maximumMarketSizeDimensions = BusinessDimensions
            .createMaximumMarketSizeDimensions(gameState: self)
        let maximumSales = MaximumSalesBalance.maximumSales(
            for: product,
            maximumMarketSizeMultiplier:
                maximumMarketSizeDimensions.maximumMarketSizeMultiplier
        )
        self.maximumSales = maximumSales

        let equipmentCatalog = EquipmentCatalog()
        self.equipmentState = EquipmentState(
            primaryTiers: equipmentCatalog.primaryTiers(
                for: product,
                maximumSales: maximumSales
            ),
            secondaryEquipmentCatalog:
                equipmentCatalog.secondaryEquipment(
                    for: product,
                    maximumSales: maximumSales
                )
        )

        let laborCatalog = LaborCatalog()
        self.laborState = LaborState(
            laborCatalog: LaborCollection(
                labor: laborCatalog.labor(
                    for: product,
                    maximumSales: maximumSales
                )
            ),
            maximumSales: maximumSales
        )

        let storageCatalog = StorageCatalog()
        self.storageState = StorageState(
            tiers: storageCatalog.tiers(
                for: product,
                maximumSales: maximumSales
            )
        )
        
        let dimensions = BusinessDimensions.create(
            gameState: self
        )

        let production = Production(
            dimensions: dimensions.production
        )

        let distribution = Distribution(
            dimensions: dimensions.distribution
        )

        let marketing = MarketingDepartment(
            dimensions: dimensions.marketing
        )

        let environment = EnvironmentDepartment(
            dimensions: dimensions.environment
        )

        self.production = production
        self.distribution = distribution
        self.marketing = marketing
        self.environment = environment

    }

    func beginOperatingPeriodIfNeeded() {
        guard calendar.operatingPeriodDay == 0 else { return }
        guard let productState else { return }
        let product = productState.product

        calendar.beginOperatingPeriod(product: product)
        upgradeTracker.reset()
        weather.generateWeeklyForecast(
            starting: calendar.currentWeekStartDate
        )

        for inventoryState in productState.productInventoryStates {
            inventoryState.inventoryByAge.reset(
                currentDay: calendar.simulationDay
            )
        }
    }

    // TODO: Refactor restoration into focused validation/build helpers. Build
    // all restored components before assigning them so a thrown error cannot
    // leave GameState partially restored.
    func restoreBusiness(
        from gameSave: GameSave
    ) throws {
        let productCatalog = ProductCatalog()

        guard let product = productCatalog.products.first(
            where: { $0.id == gameSave.productState.productID }
        ) else {
            throw GameStateRestoreError.productNotFound(
                gameSave.productState.productID
            )
        }

        calendar = GameCalendar(
            simulationDay: gameSave.calendar.simulationDay,
            operatingPeriodDay:
                gameSave.calendar.operatingPeriodDay,
            operatingPeriod: gameSave.calendar.operatingPeriod,
            currentDate: gameSave.calendar.currentDate
        )

        weather = WeatherState(
            weeklyForecast: gameSave.weather.weeklyForecast.map {
                DailyWeather(
                    date: $0.date,
                    highTemperature: $0.highTemperature,
                    lowTemperature: $0.lowTemperature,
                    condition: $0.condition
                )
            }
        )

        let locationCatalog = LocationCatalog()
        let locationTiers = locationCatalog.tiersByProduct[product.id]!
        let locationIDs = locationTiers.flatMap(\.locations).map(\.id)
        guard locationIDs.contains(
            gameSave.locationState.activeLocationID
        ) else {
            throw GameStateRestoreError.invalidLocationData
        }

        locationState = LocationState(
            tiers: locationTiers,
            activeLocationID: gameSave.locationState.activeLocationID
        )

        let savedInventoryIDs = gameSave.inventoryStates.map(\.inventoryID)
        guard Set(savedInventoryIDs).count == savedInventoryIDs.count else {
            throw GameStateRestoreError.invalidInventoryData
        }

        let restoredProductState = ProductState(
            product: product,
            currentDay: calendar.simulationDay,
            price: gameSave.productState.price
        )

        let restoredInventoryIDs =
            restoredProductState.allProductInventoryStates.map(\.id)
        guard Set(restoredInventoryIDs) == Set(savedInventoryIDs),
              restoredInventoryIDs.count == savedInventoryIDs.count else {
            throw GameStateRestoreError.invalidInventoryData
        }

        for productInventoryState in
            restoredProductState.allProductInventoryStates {
            guard let savedInventory = gameSave.inventoryStates.first(
                where: {
                    $0.inventoryID == productInventoryState
                        .productInventory.inventory.id
                }
            ) else {
                throw GameStateRestoreError.invalidInventoryData
            }

            let purchases = savedInventory.purchasesByDay
            let purchaseAmountMultiplier = savedInventory.purchaseAmountMultiplier
            let purchaseUnitCostMultiplier = savedInventory.purchaseUnitCostMultiplier
            guard purchaseAmountMultiplier.isFinite, purchaseAmountMultiplier > 0,
                  purchaseUnitCostMultiplier.isFinite, purchaseUnitCostMultiplier > 0,
                  purchases.values.allSatisfy({
                      $0.remainingUnits.isFinite && $0.remainingUnits > 0
                          && $0.costPerUnit.isFinite && $0.costPerUnit >= 0
                  }) else {
                throw GameStateRestoreError.invalidInventoryData
            }

            productInventoryState.inventoryByAge = InventoryByAge(
                currentDay: calendar.simulationDay,
                purchasesByDay: purchases
            )
            productInventoryState.recipeAmountMultiplier =
                savedInventory.recipeAmountMultiplier
            productInventoryState.lifespanMultiplier =
                savedInventory.lifespanMultiplier
            productInventoryState.purchaseAmountMultiplier = purchaseAmountMultiplier
            productInventoryState.purchaseUnitCostMultiplier = purchaseUnitCostMultiplier
            productInventoryState.isActive = savedInventory.isActive
        }

        guard restoredProductState.allProductInventoryStates.count
                == gameSave.inventoryStates.count else {
            throw GameStateRestoreError.invalidInventoryData
        }

        productState = restoredProductState

        finance = Finance(
            product: product,
            productInventoryStates:
                restoredProductState.productInventoryStates,
            balance: gameSave.finance.actualBalance
        )

        reputation = BusinessReputationState(
            overallReputation: gameSave.reputation.overallReputation,
            overallFactorScores: gameSave.reputation.overallFactorScores,
            recentOverallReputations:
                gameSave.reputation.recentOverallReputations,
            hasRatings: gameSave.reputation.hasRatings
        )

        businessHours = BusinessHours(
            openingTime: BusinessTime(hour: 9, minute: 0),
            closingTime: BusinessTime(hour: 17, minute: 0)
        )

        let advertisementCatalog = AdvertisementCatalog(product: product)
        let advertisementTiers =
            advertisementCatalog.tiersByProduct[product.id]!
        let activeAdvertisement =
            gameSave.advertisementState.activeAdvertisement
        let purchasedAdvertisementIDs =
            gameSave.advertisementState.purchasedAdvertisementIDs
        let catalogAdvertisementIDs = Set(
            advertisementTiers.flatMap(\.advertisements).map {
                $0.id.rawValue
            }
        )

        guard
            advertisementTiers.contains(where: { tier in
                tier.level == activeAdvertisement.tierLevel
            }),
            Set(purchasedAdvertisementIDs).count
                == purchasedAdvertisementIDs.count,
            purchasedAdvertisementIDs.allSatisfy(
                catalogAdvertisementIDs.contains
            )
        else {
            throw GameStateRestoreError.invalidAdvertisementData
        }

        advertisementState = AdvertisementState(
            tiers: advertisementTiers,
            activeAdvertisement: activeAdvertisement,
            purchasedAdvertisementIDs: purchasedAdvertisementIDs
        )

        let transportTiers = TransportCatalog().tiers(for: product)
        let savedActiveTransport = gameSave.transportState.activeTransport
        let savedTransportItems = [
            (savedActiveTransport.primary, TransportTrack.primary),
            (savedActiveTransport.secondary, TransportTrack.secondary)
        ]

        guard savedTransportItems.allSatisfy({ entry in
            let (savedItem, track) = entry
            guard let savedItem else { return true }
            return transportTiers.contains {
                $0.track == track
                    && $0.level == savedItem.tierLevel
                    && $0.transport.id == savedItem.id
            }
        }),
        savedActiveTransport.secondary == nil
            || savedActiveTransport.primary != nil else {
            throw GameStateRestoreError.invalidTransportData
        }

        transportState = TransportState(
            tiers: transportTiers,
            activeTransport: savedActiveTransport
        )
        certificationState = CertificationState(
            product: product.id,
            startDate: gameSave.certificationState.startDate,
            achievedLevel: gameSave.certificationState.achievedLevel,
            lastAttemptDate: gameSave.certificationState.lastAttemptDate,
            lastCompletedOperatingPeriodNumber:
                gameSave.certificationState
                    .lastCompletedOperatingPeriodNumber
        )

        let maximumMarketSizeDimensions = BusinessDimensions
            .createMaximumMarketSizeDimensions(gameState: self)
        let maximumSales = MaximumSalesBalance.maximumSales(
            for: product,
            maximumMarketSizeMultiplier:
                maximumMarketSizeDimensions.maximumMarketSizeMultiplier
        )
        self.maximumSales = maximumSales

        let equipmentCatalog = EquipmentCatalog()
        let secondaryEquipmentCatalog =
            equipmentCatalog.secondaryEquipment(
                for: product,
                maximumSales: maximumSales
            )

        let primaryTiers = equipmentCatalog.primaryTiers(
            for: product,
            maximumSales: maximumSales
        )
        let savedActiveEquipment =
            gameSave.equipmentState.activePrimaryEquipment
        let savedOwnedEquipment =
            gameSave.equipmentState.ownedSecondaryEquipment

        guard primaryTiers.contains(where: { tier in
            tier.level == savedActiveEquipment.tierLevel
                && tier.equipment.contains {
                    $0.id == savedActiveEquipment.id
                }
        }) else {
            throw GameStateRestoreError.invalidEquipmentData
        }

        let ownedEquipmentIDs = savedOwnedEquipment.equipment.map(\.id)
        let secondaryCatalogIDs = Set(
            secondaryEquipmentCatalog.equipment.map(\.id)
        )
        guard Set(ownedEquipmentIDs).count == ownedEquipmentIDs.count,
              ownedEquipmentIDs.allSatisfy({
                  secondaryCatalogIDs.contains($0)
              }) else {
            throw GameStateRestoreError.invalidEquipmentData
        }

        equipmentState = EquipmentState(
            primaryTiers: primaryTiers,
            secondaryEquipmentCatalog: secondaryEquipmentCatalog,
            activePrimaryEquipment: savedActiveEquipment,
            ownedSecondaryEquipment: savedOwnedEquipment
        )

        let laborCatalog = LaborCollection(
            labor: LaborCatalog().labor(
                for: product,
                maximumSales: maximumSales
            )
        )
        let savedOwnedLabor = gameSave.laborState.ownedLabor
        let laborCatalogIDs = Set(laborCatalog.labor.map(\.id))
        let ownedLaborIDs = savedOwnedLabor.labor.map(\.id)
        guard Set(ownedLaborIDs).count == ownedLaborIDs.count,
              ownedLaborIDs.allSatisfy({ laborCatalogIDs.contains($0) })
        else {
            throw GameStateRestoreError.invalidLaborData
        }

        laborState = LaborState(
            laborCatalog: laborCatalog,
            maximumSales: maximumSales,
            ownedLabor: savedOwnedLabor
        )

        let storageTiers = StorageCatalog().tiers(
            for: product,
            maximumSales: maximumSales
        )
        let savedActiveStorage = gameSave.storageState.activeStorage
        guard storageTiers.contains(where: {
            $0.level == savedActiveStorage.tierLevel
                && $0.storage.id == savedActiveStorage.id
        }) else {
            throw GameStateRestoreError.invalidStorageData
        }

        storageState = StorageState(
            tiers: storageTiers,
            activeStorage: savedActiveStorage
        )

        pendingBusinessEvents = gameSave.pendingBusinessEvents
        pendingUpgrades = gameSave.pendingUpgrades

        finance.displayedBalance = finance.actualBalance - pendingOutflowTotal

        upgradeTracker = UpgradeTracker(
            lastUpgradeSimulationDay:
                gameSave.upgradeTracker.lastUpgradeSimulationDay,
            lastUpgradeWeekStartDate:
                gameSave.upgradeTracker.lastUpgradeWeekStartDate
        )

        simulationSummary = SimulationSummary()
        simulationSummary.daySummaries = gameSave.summaries.map {
            savedSummary in
            let summary = DaySummary(
                day: savedSummary.day,
                locationID: savedSummary.locationID,
                startingBalance: savedSummary.startingBalance,
                type: savedSummary.type
            )
            summary.demandedSales = savedSummary.demandedSales
            summary.sales = savedSummary.sales
            summary.revenue = savedSummary.revenue
            summary.price = savedSummary.price
            summary.idealPrice = savedSummary.idealPrice
            summary.highTemperature = savedSummary.highTemperature
            summary.lowTemperature = savedSummary.lowTemperature
            summary.weatherDemandMultiplier =
                savedSummary.weatherDemandMultiplier
            summary.businessReputation = savedSummary.businessReputation
            summary.equipmentLevel = savedSummary.equipmentLevel
            summary.advertisementLevel = savedSummary.advertisementLevel
            summary.salesLimits = savedSummary.salesLimits
            summary.consumedIngredientCost =
                savedSummary.consumedIngredientCost
            summary.expiredIngredientCost =
                savedSummary.expiredIngredientCost
            summary.economicCosts = savedSummary.economicCosts.map {
                Cost(
                    category: $0.category ?? .ingredients,
                    displaySuffix: $0.displaySuffix,
                    name: $0.name,
                    amount: $0.amount
                )
            }
            summary.cashFlowCosts = savedSummary.cashFlowCosts.map {
                Cost(
                    category: $0.category ?? .legacyCategory(
                        for: $0.name
                    ),
                    displaySuffix: $0.displaySuffix,
                    name: $0.name,
                    amount: $0.amount
                )
            }
            summary.businessEvents = savedSummary.businessEvents
            summary.dailyReputationResult =
                savedSummary.dailyReputationResult

            for section in savedSummary.sections {
                for note in section.notes {
                    summary.addNote(
                        sectionName: section.name,
                        note: note
                    )
                }
            }

            return summary
        }

        businessAnalytics = BusinessAnalytics(
            product: product,
            summaries: simulationSummary.daySummaries
        )

        let dimensions = BusinessDimensions.create(gameState: self)
        production = Production(dimensions: dimensions.production)
        distribution = Distribution(dimensions: dimensions.distribution)
        marketing = MarketingDepartment(dimensions: dimensions.marketing)
        environment = EnvironmentDepartment(
            dimensions: dimensions.environment
        )
    }
}
