//
//  GameRootView.swift
//  HelloSwift
//
//  Created by jon mantooth on 7/16/26.
//

import SwiftUI

enum Screen {
    case home
    case intro
    case productSelection
    case seasonSelection
    case neighborhood
    case prep
    case playback
    case summary
}

struct GameRootView: View {
    private let saveRepository: any GameSaveRepository

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentScreen: Screen = .home
    @State private var gameState = GameState()
    @State private var dayPlaybackState = DayPlaybackState()
    @State private var dayTransitionState = DayTransitionState()
    @State private var soundPlayer: SoundPlayer
    @State private var simulationAudioController: SimulationAudioController
    @State private var currentSummary: DaySummary?
    @State private var stateBeforeSimulatedDay: GameSave?
    @State private var previewedProduct: Product?
    @State private var showingCalendar = false
    @State private var showingWeather = false
    @State private var showingLocationMap = false
    @State private var showingCertification = false
    @State private var selectedMapLocation: Location?
    @State private var relocationWarning: GamePopupType?
    @State private var hasSavedGame = false
    @State private var showingNewJourneyConfirmation = false
    @State private var showingLoadError = false
    @State private var showingSaveError = false
    @State private var showingNewBusinessSaveError = false
    @State private var showingCertificationSaveError = false
    @State private var selectedArea: GameArea = .gameMode
    @State private var playedDepartmentSounds: Set<GameArea> = []
    @State private var isEditingPrice = false
    @State private var summaryNoticeIndex: Int?
    @State private var prepNudgeTask: Task<Void, Never>?
    @State private var isPrepPanelHidden = false
    @State private var showsFirstDayPrepTutorial = false

    let productCatalog = ProductCatalog()
    let locationCatalog = LocationCatalog()
    let certificationCatalog = CertificationCatalog()
    let locationSceneResolver = LocationSceneResolver()
    let simulationAudioResolver = SimulationAudioResolver()

    private var purchaseWorkflow: PurchaseWorkflow {
        PurchaseWorkflow(
            gameState: gameState,
            saveRepository: saveRepository
        )
    }

    private var relocationWorkflow: RelocationWorkflow {
        RelocationWorkflow(
            gameState: gameState,
            saveRepository: saveRepository
        )
    }

    private var certificationWorkflow: CertificationWorkflow? {
        guard let certificationState = gameState.certificationState,
              let targetLevel = certificationState.targetLevel,
              let configuration = certificationCatalog.configuration(
                for: certificationState.product,
                level: targetLevel
              ) else {
            return nil
        }

        return CertificationWorkflow(
            gameState: gameState,
            certificationState: certificationState,
            configuration: configuration,
            saveRepository: saveRepository
        )
    }

    private func completeCertification(
        passed: Bool,
        using workflow: CertificationWorkflow
    ) {
        switch workflow.complete(passed: passed) {
        case .completed:
            hasSavedGame = true
        case .notPassed:
            break
        case .saveFailed:
            showingCertificationSaveError = true
        }
    }

    private func relocationRequest(
        for location: Location
    ) -> RelocationRequest {
        RelocationRequest(
            destination: location,
            requirements: RelocationRequirements(
                storageLevel: 1,
                transportLevel: 1,
                equipmentLevel: 3,
                laborLevel: 1,
                advertisementLevel: 2,
                businessReputation: 4.2
            ),
            relocationPrice: 15_000
        )
    }

    private func attemptRelocation(
        request: RelocationRequest,
        availability: RelocationItemAvailability,
        dimensionAvailability: RelocationDimensionAvailability
    ) {
        switch dimensionAvailability {
        case .upgradeMadeToday:
            relocationWarning = .relocationUnavailable(
                message: "You cannot relocate on the same day as a business upgrade."
            )
            return
        case .pendingBusinessEvents:
            relocationWarning = .relocationUnavailable(
                message: "Finish the current day's purchases before relocating."
            )
            return
        case .available:
            break
        }

        guard availability.unmetRequirements.isEmpty else {
            relocationWarning = .relocationUnavailable(
                message: "Meet the highlighted business requirements before relocating."
            )
            return
        }

        switch availability.financialAvailability {
        case .insufficientFunds:
            relocationWarning = .insufficientFunds
            return
        case .operatingReserveRequired:
            relocationWarning = .operatingReserveRequired
            return
        case .locationLocked:
            relocationWarning = .relocationUnavailable(
                message: "This location is not available yet."
            )
            return
        case .available:
            break
        }

        switch relocationWorkflow.complete(request) {
        case .completed(let summary):
            soundPlayer.play(.relocation)
            currentSummary = summary
            selectedMapLocation = nil
            showingLocationMap = false
            selectedArea = .gameMode
            currentScreen = .summary
        case let .unavailable(updatedAvailability):
            if updatedAvailability.unmetRequirements.isEmpty {
                relocationWarning = .insufficientFunds
            } else {
                relocationWarning = .relocationUnavailable(
                    message: "Meet the highlighted business requirements before relocating."
                )
            }
        case .saveFailed:
            showingSaveError = true
        }
    }

    private var calendarSheetHeight: CGFloat {
        UIScreen.main.bounds.width * 1.5
    }

    init(
        saveRepository: any GameSaveRepository
    ) {
        self.saveRepository = saveRepository
        let soundPlayer = SoundPlayer()
        _soundPlayer = State(initialValue: soundPlayer)
        _simulationAudioController = State(
            initialValue: SimulationAudioController(
                soundPlayer: soundPlayer
            )
        )
    }
    
    private func onBeginJourney(){
        if hasSavedGame {
            showingNewJourneyConfirmation = true
        } else {
            currentScreen = .intro
        }
    }

    private func onContinueSavedGame() {
        do {
            guard let gameSave = try saveRepository.load() else {
                hasSavedGame = false
                return
            }

            try gameState.restoreBusiness(from: gameSave)
            previewedProduct = nil
            currentSummary = nil
            showNewDayBackground()
        } catch {
            showingLoadError = true
        }
    }
    
    private func continueFromProductSelection(product: Product) {
        previewedProduct = product
        currentScreen = .seasonSelection
    }

    private func continueFromSeasonSelection(
        season: BusinessStartSeason
    ) {
        guard let selectedProduct = previewedProduct else {
            preconditionFailure(
                "A product must be selected before choosing a season."
            )
        }

        gameState.initializeBusiness(
            product: selectedProduct,
            startingDate: season.startingDate
        )

        do {
            try saveRepository.save(GameSave(gameState: gameState))
            hasSavedGame = true
            previewedProduct = nil
            showFirstDayPrepTutorial()
        } catch {
            showingNewBusinessSaveError = true
        }
    }
    
    private func onNextDay() {
        summaryNoticeIndex = nil
        dayPlaybackState.reset()
        showNewDayBackground()
    }

    private func continueFromSummary() {
        guard let currentSummary,
              !currentSummary.summaryNotices.isEmpty else {
            onNextDay()
            return
        }

        summaryNoticeIndex = 0
    }

    private func advanceSummaryNotice() {
        guard let currentSummary,
              let summaryNoticeIndex else {
            onNextDay()
            return
        }

        let nextIndex = summaryNoticeIndex + 1
        if nextIndex < currentSummary.summaryNotices.count {
            self.summaryNoticeIndex = nextIndex
        } else {
            onNextDay()
        }
    }

    private func showNewDayBackground() {
        cancelPrepNudge()
        isPrepPanelHidden = false
        playedDepartmentSounds.removeAll()
        gameState.beginOperatingPeriodIfNeeded()
        selectedArea = .gameMode
        currentScreen = .neighborhood
        dayTransitionState.beginSunrise(
            date: gameState.calendar.currentDate,
            reduceMotion: reduceMotion
        )
        schedulePrepNudge()
    }

    private func showFirstDayPrepTutorial() {
        cancelPrepNudge()
        isPrepPanelHidden = false
        playedDepartmentSounds.removeAll()
        gameState.beginOperatingPeriodIfNeeded()
        selectedArea = .gameMode
        showsFirstDayPrepTutorial = true
        currentScreen = .prep
        dayTransitionState.resetToDaytime()
    }

    private func schedulePrepNudge() {
        prepNudgeTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(5))
            } catch {
                return
            }

            guard !Task.isCancelled,
                  currentScreen == .neighborhood,
                  selectedArea == .gameMode else {
                return
            }

            prepNudgeTask = nil
            currentScreen = .prep
        }
    }

    private func cancelPrepNudge() {
        prepNudgeTask?.cancel()
        prepNudgeTask = nil
    }
    
    private func updateDisplayedBalance(projectedCost: Double) {
        gameState.finance.displayedBalance =
            gameState.finance.actualBalance
            - gameState.pendingOutflowTotal
            - projectedCost
    }

    private func canAffordPurchase(projectedCost: Double) -> Bool {
        projectedCost <= gameState.finance.actualBalance
            - gameState.pendingOutflowTotal
    }

    private func selectGameArea(_ area: GameArea) {
        cancelPrepNudge()

        switch area {
        case .gameMode:
            if selectedArea == .gameMode, currentScreen == .prep {
                isPrepPanelHidden.toggle()
                return
            }

            selectedArea = area
            isPrepPanelHidden = false

            if currentScreen == .neighborhood {
                currentScreen = .prep
            }
        case .production, .distribution, .marketing, .finance:
            selectedArea = area
            playDepartmentSoundIfNeeded(for: area)
        }
    }

    private func playDepartmentSoundIfNeeded(for area: GameArea) {
        guard let sound = departmentSound(for: area),
              playedDepartmentSounds.insert(area).inserted else {
            return
        }

        soundPlayer.play(sound)
    }

    private func departmentSound(for area: GameArea) -> GameSound? {
        switch area {
        case .distribution:
            return .distribution

        case .finance:
            return .finance

        case .marketing:
            return .marketing

        case .production:
            guard let productID = gameState.productState?.product.id else {
                return nil
            }

            switch productID {
            case .hotDogs, .pies, .hotChocolate:
                return .productionCooking
            case .smoothies:
                return .productionBlender
            }

        case .gameMode:
            return nil
        }
    }

    private func handleStartDay(
        purchaseAmounts: [InventoryType: Int],
        price: String
    ) {
        isEditingPrice = false
        let stateBeforeDay = GameSave(gameState: gameState)

        let inventoryPurchaseCost = gameState.productState!
            .productInventoryStates.reduce(0.0) { total, item in
                total + item.purchasePackages(
                    purchaseAmounts[item.id, default: 0],
                    on: gameState.calendar.simulationDay
                )
            }

        //updates price to type double bc everything on for is string
        if let product = gameState.productState{
            product.price = Double(price) ?? 0.0
        }

        //simulate the day
        let gameRunner = GameRunner(gameState: gameState)
        let summary = gameRunner.simulateDay()

        if inventoryPurchaseCost > 0 {
            gameState.pendingBusinessEvents.append(
                BusinessEvent(
                    simulationDay: gameState.calendar.simulationDay,
                    calendarDate: gameState.calendar.currentDate,
                    type: .purchase(
                        PurchaseEvent(
                            category: .inventory,
                            itemID: "inventory-purchase"
                        )
                    ),
                    title: "Inventory Purchases",
                    financialTransaction: FinancialTransaction(
                        amount: inventoryPurchaseCost,
                        direction: .outflow
                    )
                )
            )
        }

        gameRunner.finalizeDay()
        stateBeforeSimulatedDay = stateBeforeDay
        currentSummary = summary
        currentScreen = .playback
        dayTransitionState.beginOpening(
            reduceMotion: reduceMotion,
            onPlaybackReady: {
                guard currentScreen == .playback else { return }
                startSimulationAudio()
                dayPlaybackState.start()
            }
        )
    }

    private func completeDayPlayback() {
        guard currentScreen == .playback else { return }
        simulationAudioController.stop()
        transitionFromPlaybackToSummary()
    }

    private func startSimulationAudio() {
        guard let locationID = gameState.locationState?.activeLocationID,
              let productID = gameState.productState?.product.id,
              let seasonOfYear = gameState.calendar?.seasonOfYear else {
            return
        }

        let context = SimulationAudioContext(
            locationID: locationID,
            productID: productID,
            weatherCondition: currentWeatherCondition,
            seasonOfYear: seasonOfYear
        )
        let plan = simulationAudioResolver.resolve(context)

        simulationAudioController.start(
            plan: plan,
            duration: dayPlaybackState.duration
        )
    }
    
    private var gameBackground: some View {
        ZStack {
            LocationSceneView(scene: resolvedNightScene)
                .opacity(dayTransitionState.nightSceneOpacity)

            LocationSceneView(scene: resolvedDayScene)
                .opacity(dayTransitionState.daylightSceneOpacity)
        }
        .ignoresSafeArea()
    }

    private func transitionFromPlaybackToSummary() {
        dayTransitionState.beginClosing(
            reduceMotion: reduceMotion,
            onNightReady: {
                guard currentScreen == .playback else { return }
                prepareNextDayAndShowSummary()
            }
        )
    }

    private func prepareNextDayAndShowSummary() {
        guard let stateBeforeSimulatedDay else { return }

        GameRunner.prepForNextDay(gameState: gameState)

        do {
            try saveRepository.save(GameSave(gameState: gameState))
            self.stateBeforeSimulatedDay = nil
            hasSavedGame = true
            currentScreen = .summary
        } catch {
            do {
                try gameState.restoreBusiness(
                    from: stateBeforeSimulatedDay
                )
            } catch {
                preconditionFailure(
                    "Unable to restore the valid pre-simulation game state."
                )
            }

            self.stateBeforeSimulatedDay = nil
            currentSummary = nil
            dayPlaybackState.reset()
            dayTransitionState.resetToDaytime()
            selectedArea = .gameMode
            currentScreen = .prep
            showingSaveError = true
        }
    }

    private var displayedProduct: Product? {
        if currentScreen == .productSelection
            || currentScreen == .seasonSelection {
            return previewedProduct
        }

        return gameState.productState?.product
    }

    private var activeLocationPresentation: LocationPresentation {
        gameState.locationState?.activePresentation
            ?? locationCatalog.home.presentation
    }

    private var locationSceneContext: LocationSceneContext {
        LocationSceneContext(
            productID: displayedProduct?.id,
            seasonOfYear: gameState.calendar?.seasonOfYear ?? .spring,
            weatherCondition: currentWeatherCondition
        )
    }

    private var currentWeatherCondition: WeatherCondition {
        guard let calendar = gameState.calendar,
              let weather = gameState.weather else {
            return .sunny
        }

        let foundationCalendar = Foundation.Calendar(
            identifier: .gregorian
        )
        return weather.weeklyForecast.first {
            foundationCalendar.isDate(
                $0.date,
                inSameDayAs: calendar.currentDate
            )
        }?.condition ?? .sunny
    }

    private var resolvedNightScene: ResolvedLocationScene {
        locationSceneResolver.resolve(
            activeLocationPresentation.nightScene,
            context: locationSceneContext
        )
    }

    private var resolvedDayScene: ResolvedLocationScene {
        locationSceneResolver.resolve(
            activeLocationPresentation.dayScene,
            context: locationSceneContext
        )
    }

    private var resolvedSimulationScene: ResolvedLocationScene {
        locationSceneResolver.resolve(
            activeLocationPresentation.simulationScene,
            context: locationSceneContext
        )
    }

    var body: some View {
        let productInventoryStates =
            gameState.productState?.productInventoryStates ?? []
        let currentAmounts = Dictionary(
            uniqueKeysWithValues: productInventoryStates.map {
                (
                    $0.productInventory.inventory.type,
                    $0.inventoryByAge.totalInventory
                        * Double($0.productInventory.inventory.purchaseAmount)
                )
            }
        )
        ZStack {
            gameBackground

            if selectedArea == .production,
                let product = gameState.productState?.product,
                let equipmentState = gameState.equipmentState,
                let laborState = gameState.laborState {
                ProductionView(
                    product: product,
                    equipmentState: equipmentState,
                    laborState: laborState,
                    purchaseWorkflow: purchaseWorkflow,
                    soundPlayer: soundPlayer
                )
                    .ignoresSafeArea()
            }

            if selectedArea == .marketing,
                let product = gameState.productState?.product,
                let reputation = gameState.reputation,
                let advertisementState = gameState.advertisementState,
                let certificationState = gameState.certificationState {
                MarketingView(
                    product: product,
                    reputation: reputation,
                    advertisementState: advertisementState,
                    certificationState: certificationState,
                    purchaseWorkflow: purchaseWorkflow,
                    simulationDay: gameState.calendar.simulationDay,
                    soundPlayer: soundPlayer,
                    onCertificationTapped: {
                        showingCertification = true
                    }
                )
                .ignoresSafeArea()
            }

            if selectedArea == .distribution,
                let productID = gameState.productState?.product.id,
                let storageState = gameState.storageState,
                let transportState = gameState.transportState {
                DistributionView(
                    productID: productID,
                    storageState: storageState,
                    transportState: transportState,
                    purchaseWorkflow: purchaseWorkflow,
                    soundPlayer: soundPlayer
                )
                .ignoresSafeArea()
            }

            if selectedArea == .finance {
                FinanceView(
                    businessAnalytics: gameState.businessAnalytics
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                if currentScreen != .home
                    && currentScreen != .intro
                    && currentScreen != .productSelection
                    && currentScreen != .seasonSelection
                    && currentScreen != .playback
                    && currentScreen != .summary {
                    HeaderView(
                        gameState: gameState,
                        onCalendarTapped: {
                            cancelPrepNudge()
                            showingCalendar = true
                        },
                        onWeatherTapped: {
                            cancelPrepNudge()
                            showingWeather = true
                        },
                        onMapTapped: {
                            cancelPrepNudge()
                            showingLocationMap = true
                        }
                    )
                }

                if selectedArea != .gameMode {
                    Spacer()
                } else {
                    ZStack {
                        switch currentScreen {
                        case .home:
                            HomeView(
                                hasSavedGame: hasSavedGame,
                                onBeginJourney: onBeginJourney,
                                onContinue: onContinueSavedGame
                            )

                        case .intro:
                            IntroView {
                                currentScreen = .productSelection
                            }

                        case .productSelection:
                            ZStack {
                                ProductSelectionView(
                                    products: productCatalog.products,
                                    onSelectionChanged: { product in
                                        previewedProduct = product
                                    },
                                    onContinue: continueFromProductSelection
                                )

                                TutorialGuideView(
                                    tutorial: IntroTutorialCatalog
                                        .productSelectionGuide,
                                    onEnd: {}
                                )
                            }

                        case .seasonSelection:
                            ZStack {
                                SeasonSelectionView(
                                    seasons: BusinessStartSeason.allCases,
                                    onContinue: continueFromSeasonSelection
                                )

                                if let previewedProduct {
                                    TutorialGuideView(
                                        tutorial: IntroTutorialCatalog
                                            .seasonSelectionGuide(
                                                for: previewedProduct.id
                                            ),
                                        onEnd: {}
                                    )
                                }
                            }

                        case .neighborhood:
                            EmptyView()

                        case .prep:
                            if let productState = gameState.productState {
                                PrepView(
                                    product: productState.product,
                                    productInventoryStates:
                                        productState.productInventoryStates,
                                    initialPrice: productState.price,
                                    currentAmounts: currentAmounts,
                                    handleStartDay: handleStartDay,
                                    updateDisplayedBalance: updateDisplayedBalance,
                                    canAffordPurchase: canAffordPurchase,
                                    onPriceEditingChanged: { isEditing in
                                        isEditingPrice = isEditing
                                    },
                                    showsFirstDayTutorial:
                                        showsFirstDayPrepTutorial,
                                    onFirstDayTutorialEnded: {
                                        showsFirstDayPrepTutorial = false
                                    }
                                )
                                // Keep the prep draft and tutorial step alive while viewing the background.
                                .opacity(isPrepPanelHidden ? 0 : 1)
                                .allowsHitTesting(!isPrepPanelHidden)
                                .accessibilityHidden(isPrepPanelHidden)
                            }

                        case .playback:
                            PlaybackView(
                                progress: dayPlaybackState.progress,
                                elapsedTime: dayPlaybackState.elapsedTime,
                                businessHours: gameState.businessHours!,
                                weatherCondition: currentWeatherCondition,
                                scene: resolvedSimulationScene,
                                onSkip: dayPlaybackState.skip
                            )
                            .opacity(dayTransitionState.playbackSceneOpacity)
                            .allowsHitTesting(
                                dayTransitionState.playbackIsInteractive
                            )

                        case .summary:
                            SummaryView(
                                summary: currentSummary!,
                                onContinue: continueFromSummary
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                if currentScreen != .home
                    && currentScreen != .intro
                    && currentScreen != .productSelection
                    && currentScreen != .seasonSelection
                    && currentScreen != .playback
                    && currentScreen != .summary
                    && !isEditingPrice {
                    FooterView(
                        selectedArea: selectedArea == .gameMode
                            && (currentScreen == .neighborhood || isPrepPanelHidden)
                            ? nil : selectedArea,
                        onAreaTapped: selectGameArea
                    )
                }
            }

            DayTransitionOverlay(message: dayTransitionState.message)

            if showingCertification,
               let certificationWorkflow,
               let gameConfiguration = certificationCatalog.gameConfiguration(
                   for: certificationWorkflow.configuration.productID,
                   level: certificationWorkflow.configuration.level
               ) {
                CertificationView(
                    certificationWorkflow: certificationWorkflow,
                    gameConfiguration: gameConfiguration,
                    onClose: {
                        showingCertification = false
                    },
                    onCertificationFinished: { passed in
                        completeCertification(
                            passed: passed,
                            using: certificationWorkflow
                        )
                    }
                )
                .zIndex(20)
            }

            if showingLocationMap,
               let locationState = gameState.locationState {
                LocationMapView(
                    locations: [
                        locationCatalog.home,
                        locationCatalog.ballpark,
                        locationCatalog.farmersMarket,
                        locationCatalog.beach,
                        locationCatalog.skiLodge
                    ],
                    activeLocationID: locationState.activeLocationID,
                    availableLocationIDs: Set(
                        locationState.locations.map(\.id)
                    ),
                    onLocationSelected: { location in
                        selectedMapLocation = location
                    },
                    onClose: {
                        showingLocationMap = false
                        selectedMapLocation = nil
                    }
                )
                .zIndex(10)
            }

            if let selectedMapLocation {
                let request = relocationRequest(for: selectedMapLocation)
                let availability = relocationWorkflow.itemAvailability(
                    for: request
                )
                let dimensionAvailability = relocationWorkflow
                    .dimensionAvailability(
                        for: RelocationDimensionAvailabilityRequest()
                    )

                LocationSelectionView(
                    location: selectedMapLocation,
                    availability: availability,
                    canRelocate: availability.canRelocate
                        && dimensionAvailability == .available,
                    relocationCost: request.relocationPrice,
                    onRelocate: {
                        attemptRelocation(
                            request: request,
                            availability: availability,
                            dimensionAvailability: dimensionAvailability
                        )
                    },
                    onClose: {
                        self.selectedMapLocation = nil
                    }
                )
                .overlay {
                    if let relocationWarning {
                        GamePopupView(
                            type: relocationWarning,
                            onConfirm: {
                                self.relocationWarning = nil
                            },
                            onDismiss: {
                                self.relocationWarning = nil
                            }
                        )
                    }
                }
                .zIndex(11)
            }

            if showingNewJourneyConfirmation {
                GamePopupView(
                    type: .newJourneyConfirmation,
                    onConfirm: {
                        showingNewJourneyConfirmation = false
                        currentScreen = .intro
                    },
                    onDismiss: {
                        showingNewJourneyConfirmation = false
                    }
                )
            }

            if let summaryNoticeIndex,
               let currentSummary,
               currentSummary.summaryNotices.indices.contains(
                    summaryNoticeIndex
               ) {
                let notices = currentSummary.summaryNotices
                let notice = notices[summaryNoticeIndex]

                GamePopupView(
                    type: .summaryNotice(
                        title: notice.title,
                        message: notice.message,
                        isLast: summaryNoticeIndex == notices.count - 1
                    ),
                    onConfirm: advanceSummaryNotice,
                    onDismiss: advanceSummaryNotice
                )
                .zIndex(12)
            }
        }
        .sheet(isPresented: $showingCalendar) {
            CalendarView(currentDate: gameState.calendar.currentDate)
                .presentationDetents([.height(calendarSheetHeight)])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(28)
        }
        .sheet(isPresented: $showingWeather) {
            WeatherForecastView(
                forecast: gameState.weather.weeklyForecast
            )
            .presentationDetents([.fraction(0.55)])
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(28)
        }
        .onAppear {
            hasSavedGame = saveRepository.hasSave()
        }
        .onChange(of: dayPlaybackState.phase) { _, newPhase in
            if newPhase == .completed {
                completeDayPlayback()
            }
        }
        .alert(
            "Unable to Continue",
            isPresented: $showingLoadError
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(
                "Your saved game could not be loaded. Your save file has not been changed."
            )
        }
        .alert(
            "Unable to Save Day",
            isPresented: $showingSaveError
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(
                "The day was not completed because your game could not be saved. Please try again."
            )
        }
        .alert(
            "Unable to Start Business",
            isPresented: $showingNewBusinessSaveError
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(
                "Your new business could not be saved. Please select your season and try again."
            )
        }
        .alert(
            "Unable to Save Certification",
            isPresented: $showingCertificationSaveError
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(
                "Your certification level was not changed because the result could not be saved. Please try again."
            )
        }
    }
    
}
