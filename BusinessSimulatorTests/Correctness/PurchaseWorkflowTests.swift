import Foundation
import Testing
@testable import BusinessSimulator

struct PurchaseWorkflowTests {}

// MARK: - Purchase Validation

extension PurchaseWorkflowTests {

    @Test
    func upgradeAvailabilityIsGlobalForTheCurrentWeek() {
        let gameState = makeGameState()
        let workflow = makeWorkflow(gameState: gameState)
        let initialWeekStart = gameState.calendar.currentWeekStartDate

        #expect(
            workflow.dimensionAvailability(
                for: PurchaseDimensionAvailabilityRequest()
            ) == .available
        )

        gameState.upgradeTracker.recordUpgrade(
            on: gameState.calendar.simulationDay,
            weekStarting: initialWeekStart
        )

        #expect(
            workflow.dimensionAvailability(
                for: PurchaseDimensionAvailabilityRequest()
            ) == .upgradeLimitReached
        )

        gameState.calendar.advanceDay()

        #expect(
            workflow.dimensionAvailability(
                for: PurchaseDimensionAvailabilityRequest()
            ) == .upgradeLimitReached
        )

        while gameState.calendar.currentWeekStartDate == initialWeekStart {
            gameState.calendar.advanceDay()
        }

        #expect(
            workflow.dimensionAvailability(
                for: PurchaseDimensionAvailabilityRequest()
            ) == .available
        )
    }

    @Test
    func financialAvailabilityUsesFinanceRules() {
        let gameState = makeGameState()
        let workflow = makeWorkflow(gameState: gameState)
        let reserve = gameState.finance.minimumOperatingAllowance
        gameState.finance.displayedBalance = reserve - 1

        guard case .available = workflow.financialAvailability(
            price: 0
        ) else {
            Issue.record(
                "A free purchase should remain available below the reserve."
            )
            return
        }

        gameState.finance.displayedBalance = reserve + 100

        guard case .available = workflow.financialAvailability(
            price: 100
        ) else {
            Issue.record("A purchase that preserves the reserve should pass.")
            return
        }

        guard case .operatingReserveRequired =
            workflow.financialAvailability(price: 101)
        else {
            Issue.record("A purchase that enters the reserve should be blocked.")
            return
        }

        guard case .insufficientFunds =
            workflow.financialAvailability(price: reserve + 101)
        else {
            Issue.record("A purchase above displayed balance should be blocked.")
            return
        }
    }
}

// MARK: - Transport Purchase Integration

extension PurchaseWorkflowTests {

    @Test
    func transportPurchaseUsesSharedWorkflowAndUpdatesOnlyRequestedTrack() throws {
        let gameState = makeGameState()
        let repository = TestGameSaveRepository()
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: repository
        )
        let state = try #require(gameState.transportState)
        let firstPrimary = try #require(state.nextPrimaryTier)
        let request = PurchaseRequest(
            state: state,
            item: firstPrimary.transport,
            requiredLocationTier: firstPrimary.requiredLocationTier
        )
        let startingBalance = gameState.finance.displayedBalance

        let result = workflow.complete(request)

        guard case .completed = result else {
            Issue.record("Expected Transport purchase to complete.")
            return
        }
        #expect(state.activePrimaryTier?.level == 1)
        #expect(state.activeSecondaryTier == nil)
        #expect(gameState.finance.displayedBalance == startingBalance)
        let event = try #require(gameState.pendingBusinessEvents.last)
        guard case let .purchase(purchaseEvent) = event.type else {
            Issue.record("Expected a Transport purchase event.")
            return
        }
        #expect(purchaseEvent.category == .transport)
        #expect(purchaseEvent.itemID == firstPrimary.transport.purchaseItemID)
        #expect(
            repository.savedGame?.transportState.activeTransport.primary?
                .tierLevel == 1
        )
    }

    @Test
    func failedTransportSaveRestoresBothTracksAndSharedState() throws {
        let gameState = makeGameState()
        let state = try #require(gameState.transportState)
        let firstPrimary = try #require(state.nextPrimaryTier)
        state.applyUpgrade(firstPrimary.transport)
        let firstSecondary = try #require(state.nextSecondaryTier)
        state.applyUpgrade(firstSecondary.transport)
        let startingTransport = state.activeTransport
        let startingBalance = gameState.finance.displayedBalance
        let repository = TestGameSaveRepository(shouldFailSave: true)
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: repository
        )
        let secondPrimary = try #require(state.nextPrimaryTier)

        let result = workflow.complete(
            PurchaseRequest(
                state: state,
                item: secondPrimary.transport,
                requiredLocationTier: secondPrimary.requiredLocationTier
            )
        )

        guard case .unavailable(.locationLocked(requiredTier: .tierTwo)) = result
        else {
            Issue.record("Expected location to block the later Transport tier.")
            return
        }

        let destination = try #require(
            gameState.locationState?.tiers.first { $0.level == .tierTwo }?
                .locations.first
        )
        gameState.locationState?.relocate(to: destination.id)
        let saveResult = workflow.complete(
            PurchaseRequest(
                state: state,
                item: secondPrimary.transport,
                requiredLocationTier: secondPrimary.requiredLocationTier
            )
        )

        guard case .saveFailed = saveResult else {
            Issue.record("Expected Transport save to fail.")
            return
        }
        #expect(state.activeTransport == startingTransport)
        #expect(gameState.finance.displayedBalance == startingBalance)
        #expect(gameState.pendingBusinessEvents.isEmpty)
    }

    @Test
    func laterTransportTierIsLockedUntilLocationTwo() throws {
        let gameState = makeGameState()
        let workflow = makeWorkflow(gameState: gameState)
        let state = try #require(gameState.transportState)
        let firstPrimary = try #require(state.nextPrimaryTier)
        state.applyUpgrade(firstPrimary.transport)
        let secondPrimary = try #require(state.nextPrimaryTier)
        let request = PurchaseRequest(
            state: state,
            item: secondPrimary.transport,
            requiredLocationTier: secondPrimary.requiredLocationTier
        )

        #expect(
            workflow.itemAvailability(for: request)
                == .locationLocked(requiredTier: .tierTwo)
        )

        let destination = try #require(
            gameState.locationState?.tiers.first { $0.level == .tierTwo }?
                .locations.first
        )
        gameState.locationState?.relocate(to: destination.id)

        #expect(workflow.itemAvailability(for: request) == .available)
    }
}

// MARK: - Storage Purchase Integration

extension PurchaseWorkflowTests {

    @Test
    func storagePurchaseUsesSharedWorkflowAndPersistsActiveTier() throws {
        let gameState = makeGameState()
        let repository = TestGameSaveRepository()
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: repository
        )
        let storageState = try #require(gameState.storageState)
        let nextTier = try #require(storageState.nextTier)
        let startingBalance = gameState.finance.displayedBalance
        let request = PurchaseRequest(
            state: storageState,
            item: nextTier.storage,
            requiredLocationTier: nextTier.requiredLocationTier
        )

        let result = workflow.complete(request)

        guard case .completed = result else {
            Issue.record("Expected storage purchase to complete.")
            return
        }
        #expect(storageState.activeStorage.tierLevel == 1)
        #expect(
            gameState.finance.displayedBalance
                == startingBalance - nextTier.storage.price
        )
        let event = try #require(gameState.pendingBusinessEvents.last)
        guard case let .purchase(purchaseEvent) = event.type else {
            Issue.record("Expected a storage purchase event.")
            return
        }
        #expect(purchaseEvent.category == .storage)
        #expect(purchaseEvent.itemID == nextTier.storage.purchaseItemID)
        #expect(
            repository.savedGame?.storageState.activeStorage.tierLevel == 1
        )
    }

    @Test
    func failedStorageSaveRestoresTierAndSharedState() throws {
        let gameState = makeGameState()
        let repository = TestGameSaveRepository(shouldFailSave: true)
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: repository
        )
        let storageState = try #require(gameState.storageState)
        let nextTier = try #require(storageState.nextTier)
        let startingStorage = storageState.activeStorage
        let startingBalance = gameState.finance.displayedBalance

        let result = workflow.complete(
            PurchaseRequest(
                state: storageState,
                item: nextTier.storage,
                requiredLocationTier: nextTier.requiredLocationTier
            )
        )

        guard case .saveFailed = result else {
            Issue.record("Expected storage save to fail.")
            return
        }
        #expect(storageState.activeStorage == startingStorage)
        #expect(gameState.finance.displayedBalance == startingBalance)
        #expect(gameState.pendingBusinessEvents.isEmpty)
        #expect(
            gameState.upgradeTracker.canUpgrade(
                during: gameState.calendar.currentWeekStartDate
            )
        )
    }

    @Test
    func laterStorageTiersAreLockedUntilLocationLevelTwo() throws {
        let gameState = makeGameState()
        let workflow = makeWorkflow(gameState: gameState)
        let storageState = try #require(gameState.storageState)
        let firstTier = try #require(storageState.nextTier)
        storageState.applyUpgrade(firstTier.storage)
        let secondTier = try #require(storageState.nextTier)
        let request = PurchaseRequest(
            state: storageState,
            item: secondTier.storage,
            requiredLocationTier: secondTier.requiredLocationTier
        )

        #expect(
            workflow.itemAvailability(for: request)
                == .locationLocked(requiredTier: .tierTwo)
        )

        let destination = try #require(
            gameState.locationState!.tiers.first {
                $0.level == .tierTwo
            }?.locations.first
        )
        gameState.locationState!.relocate(to: destination.id)

        #expect(workflow.itemAvailability(for: request) == .available)
    }
}

// MARK: - Successful Purchase

extension PurchaseWorkflowTests {

    @Test
    func oneTimePurchaseUpdatesStateAndSaves() throws {
        let gameState = makeGameState()
        let repository = TestGameSaveRepository()
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: repository
        )
        let startingActualBalance = gameState.finance.actualBalance
        let startingDisplayedBalance = gameState.finance.displayedBalance
        let purchaseState = TestPurchasableState()
        let item = TestPurchaseItem(
            id: "neighborhood-flyers",
            name: "Neighborhood Flyers",
            description: "Post flyers throughout the neighborhood.",
            price: 25,
            paymentSchedule: .oneTime
        )

        let result = workflow.completePurchase(
            state: purchaseState,
            item: item
        )

        guard case .completed = result else {
            Issue.record("Expected the purchase to complete.")
            return
        }

        #expect(purchaseState.upgradeIsActive)
        #expect(!purchaseState.didRevertUpgrade)
        #expect(gameState.finance.actualBalance == startingActualBalance)
        #expect(
            gameState.finance.displayedBalance
                == startingDisplayedBalance - 25
        )
        #expect(
            !gameState.upgradeTracker.canUpgrade(
                during: gameState.calendar.currentWeekStartDate
            )
        )
        #expect(gameState.pendingBusinessEvents.count == 1)

        let event = try #require(gameState.pendingBusinessEvents.first)
        let transaction = try #require(event.financialTransaction)
        #expect(event.simulationDay == gameState.calendar.simulationDay)
        #expect(event.calendarDate == gameState.calendar.currentDate)
        #expect(event.title == "Neighborhood Flyers")
        #expect(
            event.details == "Post flyers throughout the neighborhood."
        )
        #expect(transaction.amount == 25)
        #expect(transaction.direction == .outflow)

        guard case let .purchase(purchaseEvent) = event.type else {
            Issue.record("Expected a purchase event.")
            return
        }
        #expect(purchaseEvent.category == .advertisement)
        #expect(purchaseEvent.itemID == "neighborhood-flyers")

        let savedGame = try #require(repository.savedGame)
        #expect(savedGame.finance.actualBalance == startingActualBalance)
        #expect(savedGame.pendingBusinessEvents.count == 1)
    }

    @Test
    func scheduledPurchasesDoNotCreateImmediateOutflows() {
        for schedule in [PaymentSchedule.daily, .weekly] {
            let gameState = makeGameState()
            let repository = TestGameSaveRepository()
            let workflow = PurchaseWorkflow(
                gameState: gameState,
                saveRepository: repository
            )
            let startingDisplayedBalance =
                gameState.finance.displayedBalance
            let purchaseState = TestPurchasableState()
            let item = TestPurchaseItem(
                id: "scheduled-ad",
                name: "Scheduled Advertisement",
                price: 40,
                paymentSchedule: schedule
            )

            let result = workflow.completePurchase(
                state: purchaseState,
                item: item
            )

            guard case .completed = result else {
                Issue.record("Expected the scheduled purchase to complete.")
                continue
            }

            #expect(
                gameState.finance.displayedBalance
                    == startingDisplayedBalance
            )
            #expect(
                gameState.pendingBusinessEvents.last?.financialTransaction
                    == nil
            )
            #expect(repository.savedGame != nil)
        }
    }
}

// MARK: - Failed Purchase Rollback

extension PurchaseWorkflowTests {

    @Test
    func failedSaveRestoresAllPurchaseState() {
        let gameState = makeGameState()
        let existingEvent = makeBusinessEvent(
            itemID: "existing-event",
            amount: 10
        )
        gameState.pendingBusinessEvents = [existingEvent]
        let startingActualBalance = gameState.finance.actualBalance
        let startingDisplayedBalance = gameState.finance.displayedBalance
        let repository = TestGameSaveRepository(shouldFailSave: true)
        let workflow = PurchaseWorkflow(
            gameState: gameState,
            saveRepository: repository
        )
        let purchaseState = TestPurchasableState()
        let item = TestPurchaseItem(
            id: "failed-purchase",
            name: "Failed Purchase",
            price: 25,
            paymentSchedule: .oneTime
        )

        let result = workflow.completePurchase(
            state: purchaseState,
            item: item
        )

        guard case .saveFailed = result else {
            Issue.record("Expected the purchase save to fail.")
            return
        }

        #expect(!purchaseState.upgradeIsActive)
        #expect(purchaseState.didRevertUpgrade)
        #expect(gameState.finance.actualBalance == startingActualBalance)
        #expect(gameState.finance.displayedBalance == startingDisplayedBalance)
        #expect(
            gameState.upgradeTracker.canUpgrade(
                during: gameState.calendar.currentWeekStartDate
            )
        )
        #expect(gameState.pendingBusinessEvents.map(\.id) == [existingEvent.id])
    }
}

// MARK: - Pending Events and Cash Flow

extension PurchaseWorkflowTests {

    @Test
    func pendingOutflowTotalIncludesOnlyOutflows() {
        let gameState = GameState()
        gameState.pendingBusinessEvents = [
            makeBusinessEvent(itemID: "outflow-one", amount: 25),
            makeBusinessEvent(itemID: "outflow-two", amount: 15),
            makeBusinessEvent(
                itemID: "inflow",
                amount: 100,
                direction: .inflow
            ),
            makeBusinessEvent(itemID: "no-transaction")
        ]

        #expect(gameState.pendingOutflowTotal == 40)
    }

    @Test
    func movingEventsCreatesCostsOnlyForOutflowsAndClearsPending() {
        let gameState = GameState()
        let summary = DaySummary(day: 1, startingBalance: 200)
        let outflow = makeBusinessEvent(
            itemID: "outflow",
            title: "Purchased Oven",
            amount: 75
        )
        let inflow = makeBusinessEvent(
            itemID: "inflow",
            amount: 20,
            direction: .inflow
        )
        let scheduled = makeBusinessEvent(itemID: "scheduled")
        gameState.pendingBusinessEvents = [outflow, inflow, scheduled]

        gameState.movePendingBusinessEvents(to: summary)
        gameState.movePendingBusinessEvents(to: summary)

        #expect(
            summary.businessEvents.map(\.id)
                == [outflow.id, inflow.id, scheduled.id]
        )
        #expect(summary.cashFlowCosts.count == 1)
        #expect(summary.cashFlowCosts.first?.name == "Purchased Oven")
        #expect(summary.cashFlowCosts.first?.amount == 75)
        #expect(gameState.pendingBusinessEvents.isEmpty)
    }
}

// MARK: - Restore Pending Outflows

extension PurchaseWorkflowTests {

    @Test
    func restoreRebuildsDisplayedBalanceFromPendingOutflows() throws {
        let originalState = makeGameState()
        originalState.finance.actualBalance = 500
        originalState.finance.displayedBalance = 999
        originalState.pendingBusinessEvents = [
            makeBusinessEvent(itemID: "outflow-one", amount: 50),
            makeBusinessEvent(itemID: "outflow-two", amount: 30),
            makeBusinessEvent(
                itemID: "inflow",
                amount: 200,
                direction: .inflow
            ),
            makeBusinessEvent(itemID: "scheduled")
        ]
        let save = GameSave(gameState: originalState)
        let restoredState = GameState()

        try restoredState.restoreBusiness(from: save)

        #expect(restoredState.finance.actualBalance == 500)
        #expect(restoredState.finance.displayedBalance == 420)
        #expect(restoredState.pendingOutflowTotal == 80)
    }
}

// MARK: - Certification Completion

extension PurchaseWorkflowTests {

    @Test
    func passingCertificationAwardsAndPersistsTargetLevel() throws {
        let gameState = makeGameState()
        let certificationState = try #require(gameState.certificationState)
        let targetLevel = try #require(certificationState.targetLevel)
        let configuration = try #require(
            CertificationCatalog().configuration(
                for: certificationState.product,
                level: targetLevel
            )
        )
        let repository = TestGameSaveRepository()
        let workflow = CertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            configuration: configuration,
            saveRepository: repository
        )

        let result = workflow.complete(passed: true)

        #expect(result == .completed)
        #expect(certificationState.achievedLevel == .levelOne)
        #expect(
            repository.savedGame?.certificationState.achievedLevel
                == .levelOne
        )
    }

    @Test
    func failedCertificationRecordsAndPersistsAttemptWithoutAward() throws {
        let gameState = makeGameState()
        let certificationState = try #require(gameState.certificationState)
        let targetLevel = try #require(certificationState.targetLevel)
        let configuration = try #require(
            CertificationCatalog().configuration(
                for: certificationState.product,
                level: targetLevel
            )
        )
        let repository = TestGameSaveRepository()
        let workflow = CertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            configuration: configuration,
            saveRepository: repository
        )

        let result = workflow.complete(passed: false)

        #expect(result == .notPassed)
        #expect(certificationState.achievedLevel == nil)
        #expect(
            certificationState.lastAttemptDate
                == gameState.calendar.currentDate
        )
        #expect(repository.savedGame != nil)
        #expect(
            repository.savedGame?.certificationState.lastAttemptDate
                == gameState.calendar.currentDate
        )
        #expect(
            gameState.finance.displayedBalance
                == gameState.finance.actualBalance - configuration.price
        )
    }

    @Test
    func certificationRestoresPreviousLevelWhenSaveFails() throws {
        let gameState = makeGameState()
        let certificationState = try #require(gameState.certificationState)
        let targetLevel = try #require(certificationState.targetLevel)
        let configuration = try #require(
            CertificationCatalog().configuration(
                for: certificationState.product,
                level: targetLevel
            )
        )
        let workflow = CertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            configuration: configuration,
            saveRepository: TestGameSaveRepository(shouldFailSave: true)
        )
        let displayedBalance = gameState.finance.displayedBalance
        let pendingEventIDs = gameState.pendingBusinessEvents.map(\.id)

        let result = workflow.complete(passed: true)

        #expect(result == .saveFailed)
        #expect(certificationState.achievedLevel == nil)
        #expect(certificationState.lastAttemptDate == nil)
        #expect(gameState.finance.displayedBalance == displayedBalance)
        #expect(gameState.pendingBusinessEvents.map(\.id) == pendingEventIDs)
    }

    @Test
    func restoreRebuildsPersistedCertificationLevel() throws {
        let originalState = makeGameState()
        let originalCertificationState = try #require(
            originalState.certificationState
        )
        let startDate = originalCertificationState.startDate
        let lastAttemptDate = originalState.calendar.currentDate
        let operatingPeriodNumber = try #require(
            originalState.calendar.operatingPeriod?.number
        )
        originalState.certificationState = CertificationState(
            product: originalCertificationState.product,
            startDate: startDate,
            achievedLevel: .levelOne,
            lastAttemptDate: lastAttemptDate,
            lastCompletedOperatingPeriodNumber: operatingPeriodNumber
        )
        let save = GameSave(gameState: originalState)
        let restoredState = GameState()

        try restoredState.restoreBusiness(from: save)

        #expect(restoredState.certificationState?.achievedLevel == .levelOne)
        #expect(restoredState.certificationState?.startDate == startDate)
        #expect(
            restoredState.certificationState?.lastAttemptDate
                == lastAttemptDate
        )
        #expect(
            restoredState.certificationState?
                .lastCompletedOperatingPeriodNumber
                == operatingPeriodNumber
        )
    }

    @Test
    func certificationIsUnavailableDuringFirstCalendarMonth() throws {
        let gameState = makeGameState()
        let workflow = try makeCertificationWorkflow(gameState: gameState)

        #expect(
            workflow.availability() == .unavailable(.firstMonthOfGame)
        )
    }

    @Test
    func certificationIsUnavailableAfterAttemptInCurrentMonth() throws {
        let gameState = makeGameState()
        let certificationState = CertificationState(
            product: .smoothies,
            startDate: certificationTestDate(month: 3),
            lastAttemptDate: gameState.calendar.currentDate
        )
        gameState.certificationState = certificationState
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState
        )

        #expect(
            workflow.availability()
                == .unavailable(.alreadyAttemptedThisMonth)
        )
    }

    @Test
    func certificationRequiresPriceAndOperatingReserve() throws {
        let gameState = makeGameState()
        let certificationState = CertificationState(
            product: .smoothies,
            startDate: certificationTestDate(month: 3)
        )
        gameState.certificationState = certificationState
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState
        )
        let price = workflow.configuration.price

        gameState.finance.displayedBalance = price - 1
        #expect(
            workflow.availability() == .unavailable(.insufficientFunds)
        )

        gameState.finance.displayedBalance =
            gameState.finance.minimumOperatingAllowance + price - 1
        #expect(
            workflow.availability()
                == .unavailable(.operatingReserveRequired)
        )
    }

    @Test
    func locationOneAllowsOnlyLevelOneCertification() throws {
        let gameState = makeGameState()
        let certificationState = CertificationState(
            product: .smoothies,
            startDate: certificationTestDate(month: 3),
            achievedLevel: .levelOne
        )
        gameState.certificationState = certificationState
        let configuration = CertificationConfiguration(
            productID: .smoothies,
            level: .levelTwo,
            price: 100,
            attemptCount: 3,
            targetScore: 1
        )
        let workflow = CertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            configuration: configuration,
            saveRepository: TestGameSaveRepository()
        )

        #expect(
            workflow.availability()
                == .unavailable(.locationLevelRequired(.tierTwo))
        )
    }

    @Test
    func locationTwoAllowsOnlyOneCertificationPerOperatingPeriod() throws {
        let gameState = makeGameState()
        let operatingPeriodNumber = try #require(
            gameState.calendar.operatingPeriod?.number
        )
        let tierTwoLocation = try #require(
            gameState.locationState?.tiers.first {
                $0.level == .tierTwo
            }?.locations.first
        )
        gameState.locationState?.relocate(to: tierTwoLocation.id)
        let certificationState = CertificationState(
            product: .smoothies,
            startDate: certificationTestDate(month: 3),
            achievedLevel: .levelOne,
            lastCompletedOperatingPeriodNumber: operatingPeriodNumber
        )
        gameState.certificationState = certificationState
        let configuration = CertificationConfiguration(
            productID: .smoothies,
            level: .levelTwo,
            price: 100,
            attemptCount: 3,
            targetScore: 1
        )
        let workflow = CertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            configuration: configuration,
            saveRepository: TestGameSaveRepository()
        )

        #expect(
            workflow.availability()
                == .unavailable(.alreadyCertifiedThisOperatingPeriod)
        )
    }
}

private enum TestSaveError: Error {
    case failed
}

private struct TestPurchaseItem: PurchasableItem {
    let id: String
    let name: String
    var description: String = ""
    let price: Double
    let paymentSchedule: PaymentSchedule

    var purchaseItemID: String {
        id
    }
}

private final class TestPurchasableState: PurchasableState {
    var dimensionID: PurchaseCategory {
        .advertisement
    }

    private(set) var upgradeIsActive = false
    private(set) var didRevertUpgrade = false

    func captureRollbackState() -> Bool {
        upgradeIsActive
    }

    func applyUpgrade(_ item: TestPurchaseItem) {
        upgradeIsActive = true
    }

    func revertUpgrade(to state: Bool) {
        upgradeIsActive = state
        didRevertUpgrade = true
    }
}

private final class TestGameSaveRepository: GameSaveRepository {
    private let shouldFailSave: Bool
    private(set) var savedGame: GameSave?

    init(shouldFailSave: Bool = false) {
        self.shouldFailSave = shouldFailSave
    }

    func save(_ gameSave: GameSave) throws {
        if shouldFailSave {
            throw TestSaveError.failed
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

private func makeWorkflow(
    gameState: GameState
) -> PurchaseWorkflow {
    PurchaseWorkflow(
        gameState: gameState,
        saveRepository: TestGameSaveRepository()
    )
}

private func makeCertificationWorkflow(
    gameState: GameState,
    certificationState: CertificationState? = nil
) throws -> CertificationWorkflow {
    let certificationState = try #require(
        certificationState ?? gameState.certificationState
    )
    let targetLevel = try #require(certificationState.targetLevel)
    let configuration = try #require(
        CertificationCatalog().configuration(
            for: certificationState.product,
            level: targetLevel
        )
    )

    return CertificationWorkflow(
        gameState: gameState,
        certificationState: certificationState,
        configuration: configuration,
        saveRepository: TestGameSaveRepository()
    )
}

private func certificationTestDate(month: Int) -> Date {
    Foundation.Calendar(identifier: .gregorian).date(
        from: DateComponents(year: 2026, month: month, day: 1)
    )!
}

private func makeGameState() -> GameState {
    let product = ProductCatalog().products.first {
        $0.id == .smoothies
    }!
    let gameState = GameState()
    gameState.initializeBusiness(product: product)
    gameState.beginOperatingPeriodIfNeeded()
    gameState.finance.actualBalance += 100_000
    gameState.finance.displayedBalance += 100_000
    return gameState
}

private func makeBusinessEvent(
    itemID: String,
    title: String = "Business Event",
    amount: Double? = nil,
    direction: CashFlowDirection = .outflow
) -> BusinessEvent {
    BusinessEvent(
        simulationDay: 1,
        calendarDate: Date(timeIntervalSince1970: 0),
        type: .purchase(
            PurchaseEvent(
                category: .advertisement,
                itemID: itemID
            )
        ),
        title: title,
        financialTransaction: amount.map {
            FinancialTransaction(
                amount: $0,
                direction: direction
            )
        }
    )
}
