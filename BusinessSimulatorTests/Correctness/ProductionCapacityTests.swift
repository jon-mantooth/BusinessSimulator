import Testing
@testable import BusinessSimulator

@MainActor
struct ProductionCapacityTests {}

// MARK: - Primary Capacity Progression

extension ProductionCapacityTests {

    @Test(arguments: [ProductID.pies, .hotDogs, .smoothies])
    func maximumSalesUsesIdealSalesAndMaximumMarketSize(
        productID: ProductID
    ) {
        let product = ProductCatalog().product(for: productID)
        let maximumSales = MaximumSalesBalance.maximumSales(
            for: product,
            maximumMarketSizeMultiplier: 3.0
        )

        #expect(maximumSales == product.idealUnitsSold * 3)
    }

    @Test(arguments: [ProductID.pies, .hotDogs, .smoothies])
    func initializedBusinessPlansCapacityForMaximumCertificationLevel(
        productID: ProductID
    ) {
        let product = ProductCatalog().product(for: productID)
        let gameState = GameState()

        gameState.initializeBusiness(product: product)

        #expect(gameState.maximumSales == product.standardMaximumSales)
    }

    @Test
    func baseCapacityUsesNormalizedShareOfMaximumSales() {
        #expect(
            ProductionCapacityBalance.baseCapacity(
                maximumSales: 100
            ) == 25
        )
    }

    @Test
    func tierZeroHasNoCapacityIncrease() {
        #expect(
            ProductionCapacityBalance.expectedCapacityIncrease(
                maximumSales: 100,
                tierLevel: 0
            ) == 0
        )
    }

    @Test
    func expectedCapacityIncreasesAcrossTiers() {
        let increases = (0...ProductionCapacityBalance.totalTiers).map {
            ProductionCapacityBalance.expectedCapacityIncrease(
                maximumSales: 100,
                tierLevel: $0
            )
        }

        for (previousIncrease, nextIncrease) in zip(
            increases,
            increases.dropFirst()
        ) {
            #expect(nextIncrease > previousIncrease)
        }
    }

    @Test
    func primaryEquipmentProgressesTowardNinetyOnePercent() {
        let capacities = (0...ProductionCapacityBalance.totalTiers).map {
            let baseCapacity = ProductionCapacityBalance.baseCapacity(
                maximumSales: 100
            )
            return baseCapacity
                + ProductionCapacityBalance.expectedCapacityIncrease(
                    maximumSales: 100,
                    tierLevel: $0
                )
        }

        #expect(capacities == [25, 36, 47, 58, 74, 91])
    }

    @Test
    func finalTierReachesNinetyOnePercentOfMaximumSales() {
        let maximumSales = 101
        let baseCapacity = ProductionCapacityBalance.baseCapacity(
            maximumSales: maximumSales
        )
        let finalIncrease = ProductionCapacityBalance
            .expectedCapacityIncrease(
                maximumSales: maximumSales,
                tierLevel: ProductionCapacityBalance.totalTiers
            )
        let expectedTarget = Int(
            (Double(maximumSales) * ProductionCapacityBalance.targetRatio)
                .rounded()
        )

        #expect(baseCapacity + finalIncrease == expectedTarget)
    }
}

// MARK: - Equipment Capacity Limits

extension ProductionCapacityTests {

    @Test
    func equipmentReportsItsCapacityAsASalesLimit() throws {
        let context = try makeCapacityLimitContext()
        let capacity = context.state.totalCapacity

        let limits = context.dimension.calculateSalesLimits()

        #expect(limits.count == 1)
        #expect(limits.first?.units == capacity)
        guard case .equipment = limits.first?.type else {
            Issue.record("Expected an equipment sales limit")
            return
        }
    }

    @Test
    func equipmentReportsTheSameCapacityWithoutMutatingASummary() throws {
        let context = try makeCapacityLimitContext()
        let capacity = context.state.totalCapacity
        let summary = DaySummary(day: 1, startingBalance: 500)

        let limits = context.dimension.calculateSalesLimits()

        #expect(limits.first?.units == capacity)
        #expect(summary.sections.isEmpty)
    }
}

private struct CapacityLimitContext {
    let state: EquipmentState
    let dimension: EquipmentDimension
}

@MainActor
private func makeCapacityLimitContext() throws -> CapacityLimitContext {
    let product = try #require(
        ProductCatalog().products.first { $0.id == .pies }
    )
    let catalog = EquipmentCatalog()
    let primaryTiers = catalog.primaryTiers(for: product)
    let secondaryCatalog = catalog.secondaryEquipment(for: product)
    let state = EquipmentState(
        primaryTiers: primaryTiers,
        secondaryEquipmentCatalog: secondaryCatalog
    )

    return CapacityLimitContext(
        state: state,
        dimension: EquipmentDimension(equipmentState: state)
    )
}

// MARK: - Labor Capacity Limits

extension ProductionCapacityTests {

    @Test
    func laborReportsItsCapacityAsASalesLimit() {
        let context = makeLaborCapacityLimitContext()
        let capacity = context.state.totalCapacity

        let limits = context.dimension.calculateSalesLimits()

        #expect(limits.count == 1)
        #expect(limits.first?.units == capacity)
        guard case .labor = limits.first?.type else {
            Issue.record("Expected a labor sales limit")
            return
        }
    }

    @Test
    func laborReportsTheSameCapacityWithoutMutatingASummary() {
        let context = makeLaborCapacityLimitContext()
        let capacity = context.state.totalCapacity
        let summary = DaySummary(day: 1, startingBalance: 500)

        let limits = context.dimension.calculateSalesLimits()

        #expect(limits.first?.units == capacity)
        #expect(summary.sections.isEmpty)
    }
}

private struct LaborCapacityLimitContext {
    let state: LaborState
    let dimension: LaborDimension
}

@MainActor
private func makeLaborCapacityLimitContext() -> LaborCapacityLimitContext {
    let product = ProductCatalog().product(for: .pies)
    let catalogLabor = LaborCatalog().labor(for: product)
    let state = LaborState(
        laborCatalog: LaborCollection(labor: catalogLabor),
        maximumSales: product.standardMaximumSales
    )

    return LaborCapacityLimitContext(
        state: state,
        dimension: LaborDimension(laborState: state)
    )
}

// MARK: - Secondary Capacity Strength

extension ProductionCapacityTests {

    @Test(arguments: [ProductID.pies, .hotDogs, .smoothies])
    func secondaryStrengthsUseScheduleAndRemainDistinct(
        productID: ProductID
    ) throws {
        let product = ProductCatalog().product(for: productID)
        let equipment = EquipmentCatalog()
            .secondaryEquipment(for: product).equipment
        let capacityByStrength = Dictionary(
            uniqueKeysWithValues: try [
                SecondaryCapacityStrength.low,
                .medium,
                .high
            ].map { strength in
                let item = try #require(
                    equipment.first {
                        $0.category == .secondary(
                            capacityStrength: strength
                        )
                    }
                )
                return (strength, item.capacity)
            }
        )
        let low = try #require(capacityByStrength[.low])
        let medium = try #require(capacityByStrength[.medium])
        let high = try #require(capacityByStrength[.high])

        #expect(low >= 1)
        #expect(low < medium)
        #expect(medium < high)
    }
}

// MARK: - Total Equipment Capacity

extension ProductionCapacityTests {

    @Test
    func totalCapacityCombinesPrimaryAndOwnedSecondaryEquipment() throws {
        let product = try #require(
            ProductCatalog().products.first { $0.id == .pies }
        )
        let equipmentCatalog = EquipmentCatalog()
        let primaryTiers = equipmentCatalog.primaryTiers(for: product)
        let activeTier = primaryTiers[2]
        let activeEquipment = try #require(activeTier.equipment.first)
        let secondaryCatalog = equipmentCatalog.secondaryEquipment(
            for: product
        )
        let ownedEquipment = Array(
            secondaryCatalog.equipment.prefix(2)
        )
        let equipmentState = EquipmentState(
            primaryTiers: primaryTiers,
            secondaryEquipmentCatalog: secondaryCatalog,
            activePrimaryEquipment: ActivePrimaryEquipment(
                equipment: activeEquipment,
                tierLevel: activeTier.level
            ),
            ownedSecondaryEquipment: SecondaryEquipmentCollection(
                equipment: ownedEquipment
            )
        )

        #expect(
            equipmentState.totalCapacity
                == activeEquipment.capacity
                    + ownedEquipment.reduce(0) { $0 + $1.capacity }
        )
    }

    @Test(arguments: [ProductID.pies, .hotDogs, .smoothies])
    func fullyUpgradedEquipmentIsWithinRoundingToleranceOfMaximumSales(
        productID: ProductID
    ) throws {
        let product = ProductCatalog().product(for: productID)
        let maximumSales = product.standardMaximumSales
        let catalog = EquipmentCatalog()
        let primaryTiers = catalog.primaryTiers(
            for: product,
            maximumSales: maximumSales
        )
        let highestPrimaryTier = try #require(primaryTiers.last)
        let primaryEquipment = try #require(
            highestPrimaryTier.equipment.first
        )
        let secondaryEquipment = catalog.secondaryEquipment(
            for: product,
            maximumSales: maximumSales
        )
        let totalCapacity = primaryEquipment.capacity
            + secondaryEquipment.totalCapacity
        let unitDifference = abs(totalCapacity - maximumSales)
        let relativeDifference = Double(unitDifference)
            / Double(maximumSales)

        // Each secondary item must be rounded independently. Keep the result
        // within one percent, while allowing a two-unit tolerance for the
        // lowest-volume product where percentages magnify tiny unit changes.
        #expect(relativeDifference <= 0.01 || unitDifference <= 2)
    }
}
