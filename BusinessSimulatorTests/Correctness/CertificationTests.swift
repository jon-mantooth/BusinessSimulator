import Foundation
import Testing
@testable import BusinessSimulator

struct CertificationTests {}

// MARK: - Catalog

extension CertificationTests {

    @Test
    func catalogProvidesEverySupportedProductAndLevel() throws {
        let catalog = CertificationCatalog()

        for productID in certificationProductIDs {
            for level in certificationLevels {
                let workflowConfiguration = try #require(
                    catalog.configuration(
                        for: productID,
                        level: level
                    )
                )
                let gameConfiguration = try #require(
                    catalog.gameConfiguration(
                        for: productID,
                        level: level
                    )
                )

                #expect(workflowConfiguration.productID == productID)
                #expect(workflowConfiguration.level == level)
                #expect(gameConfigurationLevel(gameConfiguration) == level)
                #expect(
                    gameConfigurationProduct(gameConfiguration) == productID
                )
            }
        }
    }
}

// MARK: - State Progression

extension CertificationTests {

    @Test
    func certificationTargetsLevelsInSequenceAndStopsAfterLevelThree() {
        let state = CertificationState(
            product: .hotDogs,
            startDate: certificationTestDate(month: 4)
        )

        #expect(state.achievedLevel == nil)
        #expect(state.targetLevel == .levelOne)

        state.award(.levelOne)
        #expect(state.achievedLevel == .levelOne)
        #expect(state.targetLevel == .levelTwo)

        state.award(.levelTwo)
        #expect(state.achievedLevel == .levelTwo)
        #expect(state.targetLevel == .levelThree)

        state.award(.levelThree)
        #expect(state.achievedLevel == .levelThree)
        #expect(state.targetLevel == nil)
    }
}

// MARK: - Completion

extension CertificationTests {

    @Test(arguments: [ProductID.smoothies, .hotChocolate])
    func passingCertificationAwardsAndPersistsTargetLevel(productID: ProductID) throws {
        let gameState = makeCertificationGameState(productID: productID)
        let certificationState = try #require(gameState.certificationState)
        let repository = CertificationTestSaveRepository()
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            repository: repository
        )
        let operatingPeriodNumber = try #require(
            gameState.calendar.operatingPeriod?.number
        )

        let result = workflow.complete(passed: true)

        #expect(result == .completed)
        #expect(certificationState.achievedLevel == .levelOne)
        #expect(
            certificationState.lastAttemptDate
                == gameState.calendar.currentDate
        )
        #expect(
            certificationState.lastCompletedOperatingPeriodNumber
                == operatingPeriodNumber
        )
        #expect(
            repository.savedGame?.certificationState.achievedLevel
                == .levelOne
        )
    }

    @Test
    func failedCertificationRecordsAndPersistsAttemptWithoutAward() throws {
        let gameState = makeCertificationGameState()
        let certificationState = try #require(gameState.certificationState)
        let repository = CertificationTestSaveRepository()
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            repository: repository
        )

        let result = workflow.complete(passed: false)

        #expect(result == .notPassed)
        #expect(certificationState.achievedLevel == nil)
        #expect(
            certificationState.lastAttemptDate
                == gameState.calendar.currentDate
        )
        #expect(certificationState.lastCompletedOperatingPeriodNumber == nil)
        #expect(repository.savedGame != nil)
        #expect(
            repository.savedGame?.certificationState.lastAttemptDate
                == gameState.calendar.currentDate
        )
        #expect(
            gameState.finance.displayedBalance
                == gameState.finance.actualBalance
                    - workflow.configuration.price
        )
    }

    @Test
    func certificationRestoresAffectedStateWhenSaveFails() throws {
        let gameState = makeCertificationGameState()
        let certificationState = try #require(gameState.certificationState)
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            repository: CertificationTestSaveRepository(
                shouldFailSave: true
            )
        )
        let displayedBalance = gameState.finance.displayedBalance
        let pendingEventIDs = gameState.pendingBusinessEvents.map(\.id)

        let result = workflow.complete(passed: true)

        #expect(result == .saveFailed)
        #expect(certificationState.achievedLevel == nil)
        #expect(certificationState.lastAttemptDate == nil)
        #expect(certificationState.lastCompletedOperatingPeriodNumber == nil)
        #expect(gameState.finance.displayedBalance == displayedBalance)
        #expect(gameState.pendingBusinessEvents.map(\.id) == pendingEventIDs)
    }
}

// MARK: - Availability

extension CertificationTests {

    @Test
    func certificationIsUnavailableDuringFirstCalendarMonth() throws {
        let gameState = makeCertificationGameState()
        let workflow = try makeCertificationWorkflow(gameState: gameState)

        #expect(
            workflow.availability() == .unavailable(.firstMonthOfGame)
        )
    }

    @Test
    func certificationIsAvailableAfterFirstMonthWhenRequirementsAreMet() throws {
        let gameState = makeCertificationGameState()
        let certificationState = CertificationState(
            product: .smoothies,
            startDate: certificationTestDate(month: 3)
        )
        gameState.certificationState = certificationState
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState
        )

        #expect(workflow.availability() == .available)
    }

    @Test
    func certificationIsUnavailableAfterAttemptInCurrentMonth() throws {
        let gameState = makeCertificationGameState()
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
        let gameState = makeCertificationGameState()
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
        let gameState = makeCertificationGameState()
        let certificationState = CertificationState(
            product: .smoothies,
            startDate: certificationTestDate(month: 3),
            achievedLevel: .levelOne
        )
        gameState.certificationState = certificationState
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState
        )

        #expect(
            workflow.availability()
                == .unavailable(.locationLevelRequired(.tierTwo))
        )
    }

    @Test
    func locationTwoAllowsOnlyOneCertificationPerOperatingPeriod() throws {
        let gameState = makeCertificationGameState()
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
        let workflow = try makeCertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState
        )

        #expect(
            workflow.availability()
                == .unavailable(.alreadyCertifiedThisOperatingPeriod)
        )
    }
}

// MARK: - Restore

extension CertificationTests {

    @Test
    func restoreRebuildsPersistedCertificationState() throws {
        let originalState = makeCertificationGameState()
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

        #expect(restoredState.certificationState?.product == .smoothies)
        #expect(restoredState.certificationState?.achievedLevel == .levelOne)
        #expect(restoredState.certificationState?.targetLevel == .levelTwo)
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
}

private let certificationProductIDs: [ProductID] = [
    .hotDogs,
    .smoothies,
    .pies,
    .hotChocolate
]

private let certificationLevels: [CertificationLevel] = [
    .levelOne,
    .levelTwo,
    .levelThree
]

private func gameConfigurationLevel(
    _ configuration: CertificationGameConfiguration
) -> CertificationLevel {
    switch configuration {
    case let .hotDogs(configuration):
        configuration.level
    case let .smoothies(configuration):
        configuration.level
    case let .pies(configuration):
        configuration.level
    case let .hotCocoa(configuration):
        configuration.level
    }
}

private func gameConfigurationProduct(
    _ configuration: CertificationGameConfiguration
) -> ProductID {
    switch configuration {
    case .hotDogs:
        .hotDogs
    case .smoothies:
        .smoothies
    case .pies:
        .pies
    case .hotCocoa:
        .hotChocolate
    }
}

private func makeCertificationWorkflow(
    gameState: GameState,
    certificationState: CertificationState? = nil,
    repository: any GameSaveRepository = CertificationTestSaveRepository()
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
        saveRepository: repository
    )
}

private func certificationTestDate(month: Int) -> Date {
    Foundation.Calendar(identifier: .gregorian).date(
        from: DateComponents(year: 2026, month: month, day: 1)
    )!
}

private func makeCertificationGameState(productID: ProductID = .smoothies) -> GameState {
    let product = ProductCatalog().product(for: productID)
    let gameState = GameState()
    gameState.initializeBusiness(product: product)
    gameState.beginOperatingPeriodIfNeeded()
    gameState.finance.actualBalance += 100_000
    gameState.finance.displayedBalance += 100_000
    return gameState
}

private enum CertificationTestSaveError: Error {
    case failed
}

private final class CertificationTestSaveRepository: GameSaveRepository {
    private let shouldFailSave: Bool
    private(set) var savedGame: GameSave?

    init(shouldFailSave: Bool = false) {
        self.shouldFailSave = shouldFailSave
    }

    func save(_ gameSave: GameSave) throws {
        if shouldFailSave {
            throw CertificationTestSaveError.failed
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
