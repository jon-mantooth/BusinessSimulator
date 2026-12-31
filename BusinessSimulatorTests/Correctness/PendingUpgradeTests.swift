import Foundation
import Testing
@testable import BusinessSimulator

@MainActor
struct PendingUpgradeTests {}

// MARK: - Purchase Queueing

extension PendingUpgradeTests {

    @Test
    func purchasingEquipmentWithIngredientUpgradeQueuesItWithoutApplyingIt()
        throws {
        let gameState = try makePendingUpgradeGameState(productID: .pies)
        let equipmentState = try #require(gameState.equipmentState)
        let equipment = EquipmentCatalog().appleCorer
        let ingredientUpgrade = try #require(equipment.ingredientUpgrade)
        let appleState = try inventoryState(.apple, in: gameState)
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: PendingUpgradeTestRepository()
        )

        let result = workflow.completePurchase(
            state: equipmentState,
            item: equipment,
            pendingUpgrade: .ingredient(ingredientUpgrade)
        )

        guard case .completed = result else {
            Issue.record("Expected equipment purchase to complete.")
            return
        }
        #expect(
            gameState.pendingUpgrades
                == [.ingredient(ingredientUpgrade)]
        )
        #expect(appleState.recipeAmountMultiplier == 1.0)
    }

    @Test
    func purchasingEquipmentWithoutIngredientUpgradeQueuesNothing() throws {
        let gameState = try makePendingUpgradeGameState(productID: .pies)
        let equipmentState = try #require(gameState.equipmentState)
        let equipment = EquipmentCatalog().foodProcessor
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: PendingUpgradeTestRepository()
        )

        let result = workflow.completePurchase(
            state: equipmentState,
            item: equipment
        )

        guard case .completed = result else {
            Issue.record("Expected equipment purchase to complete.")
            return
        }
        #expect(gameState.pendingUpgrades.isEmpty)
    }

    @Test
    func failedPurchaseSaveRestoresPreviousPendingUpgrades() throws {
        let gameState = try makePendingUpgradeGameState(productID: .pies)
        let existingUpgrade = PendingUpgrade.ingredient(
            try #require(EquipmentCatalog().standMixer.ingredientUpgrade)
        )
        gameState.pendingUpgrades = [existingUpgrade]
        let equipmentState = try #require(gameState.equipmentState)
        let equipment = EquipmentCatalog().appleCorer
        let newUpgrade = try #require(equipment.ingredientUpgrade)
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: PendingUpgradeTestRepository(
                shouldFailSave: true
            )
        )

        let result = workflow.completePurchase(
            state: equipmentState,
            item: equipment,
            pendingUpgrade: .ingredient(newUpgrade)
        )

        guard case .saveFailed = result else {
            Issue.record("Expected equipment purchase save to fail.")
            return
        }
        #expect(gameState.pendingUpgrades == [existingUpgrade])
        #expect(!equipmentState.ownedSecondaryEquipment.contains(equipment))
    }
}

// MARK: - Applying Pending Upgrades

extension PendingUpgradeTests {

    @Test
    func bulkCocoaHopperChangesOnlyFutureCocoaPurchases() throws {
        let gameState = try makePendingUpgradeGameState(productID: .hotChocolate)
        let equipmentState = try #require(gameState.equipmentState)
        let hopper = EquipmentCatalog().bulkCocoaHopper
        let upgrade = try #require(hopper.ingredientUpgrade)
        let cocoa = try inventoryState(.cocoaPowder, in: gameState)
        let currentDay = gameState.calendar.simulationDay
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: PendingUpgradeTestRepository()
        )

        let originalCost = cocoa.purchasePackages(1, on: currentDay)
        #expect(originalCost == 12)
        let originalPurchases = cocoa.inventoryByAge.purchasesByDay
        let recipeAmount = cocoa.effectiveRecipeAmount
        let lifespan = cocoa.effectiveLifespan

        let result = workflow.completePurchase(
            state: equipmentState,
            item: hopper,
            pendingUpgrade: .ingredient(upgrade)
        )
        guard case .completed = result else {
            Issue.record("Expected the hopper purchase to complete.")
            return
        }

        #expect(cocoa.effectivePurchaseAmount == 48)
        #expect(cocoa.effectivePurchasePrice == 12)
        GameRunner.prepForNextDay(gameState: gameState)
        #expect(cocoa.effectivePurchaseAmount == 72)
        #expect(cocoa.effectivePurchasePrice == 13.50)
        #expect(cocoa.effectiveRecipeAmount == recipeAmount)
        #expect(cocoa.effectiveLifespan == lifespan)
        #expect(cocoa.inventoryByAge.purchasesByDay == originalPurchases)

        let bulkDay = gameState.calendar.simulationDay
        let bulkCost = cocoa.purchasePackages(1, on: bulkDay)
        #expect(bulkCost == 13.50)
        #expect(cocoa.inventoryByAge.totalInventory == 2.5)
        #expect(cocoa.inventoryByAge.purchasesByDay[currentDay]?.costPerUnit == 12)
        #expect(cocoa.inventoryByAge.purchasesByDay[bulkDay]?.costPerUnit == 9)

    }

    @Test
    func applyingPendingUpgradesProcessesEveryUpgradeAndClearsQueue() throws {
        let gameState = try makePendingUpgradeGameState(productID: .hotDogs)
        let catalog = EquipmentCatalog()
        let meatUpgrade = try #require(catalog.meatGrinder.ingredientUpgrade)
        let bunUpgrade = try #require(catalog.breadMaker.ingredientUpgrade)
        gameState.pendingUpgrades = [
            .ingredient(meatUpgrade),
            .ingredient(bunUpgrade)
        ]

        gameState.applyPendingUpgrades()

        #expect(gameState.pendingUpgrades.isEmpty)
        #expect(!(try inventoryState(.hotDog, in: gameState)).isActive)
        #expect(!(try inventoryState(.bun, in: gameState)).isActive)
        #expect((try inventoryState(.beef, in: gameState)).isActive)
        #expect((try inventoryState(.spices, in: gameState)).isActive)
        #expect((try inventoryState(.flour, in: gameState)).isActive)
        #expect((try inventoryState(.yeast, in: gameState)).isActive)
    }

    @Test
    func prepForNextDayAppliesUpgradeAfterCompletedDay() throws {
        let gameState = try makePendingUpgradeGameState(productID: .pies)
        let upgrade = try #require(
            EquipmentCatalog().appleCorer.ingredientUpgrade
        )
        let appleState = try inventoryState(.apple, in: gameState)
        gameState.pendingUpgrades = [.ingredient(upgrade)]
        gameState.productState?.price = gameState.productState?.product
            .baseIdealPrice ?? 1
        let runner = GameRunner(gameState: gameState)

        _ = runner.simulateDay()

        #expect(appleState.recipeAmountMultiplier == 1.0)
        #expect(gameState.pendingUpgrades.count == 1)

        GameRunner.prepForNextDay(gameState: gameState)

        #expect(appleState.recipeAmountMultiplier == 0.8)
        #expect(gameState.pendingUpgrades.isEmpty)
    }
}

// MARK: - Pending Upgrade Persistence

extension PendingUpgradeTests {

    @Test
    func pendingUpgradesSurviveSaveAndRestore() throws {
        let originalState = try makePendingUpgradeGameState(
            productID: .hotDogs
        )
        let ingredientUpgrade = try #require(
            EquipmentCatalog().meatGrinder.ingredientUpgrade
        )
        originalState.pendingUpgrades = [.ingredient(ingredientUpgrade)]
        let save = GameSave(gameState: originalState)
        let restoredState = GameState()

        try restoredState.restoreBusiness(from: save)

        #expect(
            restoredState.pendingUpgrades
                == [.ingredient(ingredientUpgrade)]
        )
        #expect((try inventoryState(.hotDog, in: restoredState)).isActive)
        #expect(!(try inventoryState(.beef, in: restoredState)).isActive)

        restoredState.applyPendingUpgrades()

        #expect(!(try inventoryState(.hotDog, in: restoredState)).isActive)
        #expect((try inventoryState(.beef, in: restoredState)).isActive)
        #expect(restoredState.pendingUpgrades.isEmpty)
    }

    @Test
    func hotCocoaAtSkiLodgeRoundTripsUpgradesAndCocoaBatchCosts() throws {
        let originalState = try makePendingUpgradeGameState(productID: .hotChocolate)
        let skiLodgeID = LocationCatalog().skiLodge.id
        let location = try #require(originalState.locationState)
        location.relocate(to: skiLodgeID)
        originalState.calendar.prepareForNewOperatingPeriod()
        originalState.beginOperatingPeriodIfNeeded()

        let transport = try #require(originalState.transportState)
        let transportCatalog = TransportCatalog()
        transport.applyUpgrade(transportCatalog.car)
        transport.applyUpgrade(transportCatalog.skiDelivery)
        transport.applyUpgrade(transportCatalog.snowboardDelivery)

        let certification = try #require(originalState.certificationState)
        certification.award(.levelOne)

        let equipment = try #require(originalState.equipmentState)
        let hopper = EquipmentCatalog().bulkCocoaHopper
        let upgrade = try #require(hopper.ingredientUpgrade)
        let cocoa = try inventoryState(.cocoaPowder, in: originalState)
        let beforeHopperDay = originalState.calendar.simulationDay
        _ = cocoa.purchasePackages(1, on: beforeHopperDay)

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let repository = try FileGameSaveRepository(directoryURL: directory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let workflow = PurchaseWorkflow(gameState: originalState, saveRepository: repository)
        let result = workflow.completePurchase(
            state: equipment,
            item: hopper,
            pendingUpgrade: .ingredient(upgrade)
        )
        guard case .completed = result else {
            Issue.record("Expected the hopper purchase to complete.")
            return
        }
        GameRunner.prepForNextDay(gameState: originalState)
        let afterHopperDay = originalState.calendar.simulationDay
        _ = cocoa.purchasePackages(1, on: afterHopperDay)

        let purchases = cocoa.inventoryByAge.purchasesByDay
        let originalBatch = try #require(purchases[beforeHopperDay])
        let bulkBatch = try #require(purchases[afterHopperDay])
        #expect(originalBatch.costPerUnit > bulkBatch.costPerUnit)

        try repository.save(GameSave(gameState: originalState))
        let savedGame = try repository.load()
        let loadedSave = try #require(savedGame)
        let restoredState = GameState()
        try restoredState.restoreBusiness(from: loadedSave)

        #expect(restoredState.productState?.product.id == .hotChocolate)
        #expect(restoredState.locationState?.activeLocationID == skiLodgeID)
        #expect(restoredState.certificationState?.product == .hotChocolate)
        #expect(restoredState.certificationState?.achievedLevel == .levelOne)
        let restoredTransport = try #require(restoredState.transportState)
        #expect(restoredTransport.activePrimaryTier?.transport.id == transportCatalog.car.id)
        #expect(
            restoredTransport.activeSecondaryTier?.transport.id
                == transportCatalog.snowboardDelivery.id
        )
        let restoredEquipment = try #require(restoredState.equipmentState)
        #expect(restoredEquipment.ownedSecondaryEquipment.contains(hopper))

        let restoredCocoa = try inventoryState(.cocoaPowder, in: restoredState)
        #expect(restoredCocoa.inventoryByAge.purchasesByDay == purchases)
        #expect(restoredCocoa.effectivePurchaseAmount == cocoa.effectivePurchaseAmount)
        #expect(restoredCocoa.effectivePurchasePrice == cocoa.effectivePurchasePrice)
    }
}

private enum PendingUpgradeTestError: Error {
    case saveFailed
}

private final class PendingUpgradeTestRepository: GameSaveRepository {
    private let shouldFailSave: Bool
    private(set) var savedGame: GameSave?

    init(shouldFailSave: Bool = false) {
        self.shouldFailSave = shouldFailSave
    }

    func save(_ gameSave: GameSave) throws {
        if shouldFailSave {
            throw PendingUpgradeTestError.saveFailed
        }

        savedGame = gameSave
    }

    func load() throws -> GameSave? {
        savedGame
    }

    func hasSave() -> Bool {
        savedGame != nil
    }

    func deleteSave() throws {
        savedGame = nil
    }
}

@MainActor
private func makePendingUpgradeGameState(
    productID: ProductID
) throws -> GameState {
    let product = try #require(
        ProductCatalog().products.first { $0.id == productID }
    )
    let gameState = GameState()
    gameState.initializeBusiness(product: product)
    gameState.beginOperatingPeriodIfNeeded()
    gameState.finance.actualBalance += 100_000
    gameState.finance.displayedBalance += 100_000
    return gameState
}

private func inventoryState(
    _ inventoryID: InventoryType,
    in gameState: GameState
) throws -> ProductInventoryState {
    let productState = try #require(gameState.productState)
    return try #require(
        productState.allProductInventoryStates.first {
            $0.id == inventoryID
        }
    )
}
