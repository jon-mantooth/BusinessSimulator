//
//  InventoryDimension.swift
//  BusinessSimulator
//
//  Created by jon mantooth on 7/29/26.
//

import Foundation

/// InventoryDimension affects sales based on
/// freshness, capacity constraints and costs. This class represents
/// the way in which invnetory acts as a dimension not the physical inventory itself.
final class InventoryDimension: Dimension {

    
    ///The InventoryDimension class needs attributes of the inventory itself,
    ///its relationship to the product, and its current game state.
    ///This struct aggregates those fields from ProductInventoryState.
    struct InventoryItem {

        let productInventoryState: ProductInventoryState

        let name: String
        let type: InventoryType
        let basePackageAmount: Double
        var recipeUnitAmount: Double {
            productInventoryState.effectiveRecipeAmount
        }
        let freshnessCoefficient: Double

        init(
            productInventoryState: ProductInventoryState
        ) {
            self.productInventoryState = productInventoryState

            let productInventory = productInventoryState.productInventory
            let inventory = productInventory.inventory

            self.name = inventory.name
            self.type = inventory.type
            self.basePackageAmount = Double(inventory.purchaseAmount)
            self.freshnessCoefficient =
                productInventory.freshnessCoefficient
        }
    }
    
    private let productInventoryStates: () -> [ProductInventoryState]

    private var inventories: [InventoryItem] {
        productInventoryStates().map {
            InventoryItem(productInventoryState: $0)
        }
    }

    init(
        productState: ProductState
    ) {
        self.productInventoryStates = {
            productState.productInventoryStates
        }
    }

    func calculateDemand() -> Double {
        var demand = 1.0

        for inventory in inventories {
            //calculates freshness of ingredient based on age of next used item
            //and lifespan of ingredient
            let freshness = inventory.productInventoryState.inventoryByAge
                .calculateFreshness(
                    lifespan:
                        inventory.productInventoryState.effectiveLifespan
                )

            //converts freshness into impact on demand
            let freshnessDemand = SimulationBalance.freshness.multiplier(
                weight: inventory.freshnessCoefficient,
                effectScore: 1.0 - freshness
            )

            demand *= freshnessDemand
        }

        return demand
    }

    /// Returns the number of complete products supported by every active
    /// ingredient. GameRunner compares these limits with infrastructure
    /// capacity and predicted demand after all departments report their data.
    func calculateSalesLimits() -> [SalesLimit] {
        inventories.map { inventory in
            let totalRecipeUnits =
                inventory.productInventoryState.inventoryByAge.totalInventory
                * inventory.basePackageAmount

            let unitsPossible = Int(
                totalRecipeUnits /
                inventory.recipeUnitAmount
            )

            return SalesLimit(
                type: .ingredient(
                    type: inventory.type,
                    name: inventory.name
                ),
                units: unitsPossible
            )
        }
    }
    
    func calculateDailyCosts(sales: Int, summary: DaySummary) -> Double {
        var totalCosts: Double = 0
        for inventory in inventories {

            //We run this to calculate costs. But since in order to do that we need 
            //to know how much inventory is consumed we will also consume the inventory here
            totalCosts += inventory.productInventoryState.inventoryByAge.consumeInventory(
                productsSold: Double(sales),
                recipeUnit: inventory.recipeUnitAmount,
                basePackageAmount: inventory.basePackageAmount
            )
        }
        
        if totalCosts > 0 {
            summary.consumedIngredientCost += totalCosts
            summary.economicCosts.append(
                Cost(
                    category: .ingredients,
                    name: "Ingredients",
                    amount: totalCosts
                )
            )
        }
        return totalCosts
    }
    
    ///To prep for the next day all expired inventory must be removed
    func prepForNextDay(
        currentDay: Int,
        summary: DaySummary
    ) {
        var totalCost: Double = 0
        for inventory in inventories {
            inventory.productInventoryState.inventoryByAge.currentDay = currentDay
            let lifeSpan =
                inventory.productInventoryState.effectiveLifespan
            let expired = inventory.productInventoryState.inventoryByAge.removeExpiredInventory(
                lifeSpan: lifeSpan
            )
            if expired.units > 0 {
                
                let purchaseUnit =
                    inventory.productInventoryState.productInventory
                        .inventory.purchaseUnit ?? ""
                let physicalAmount = expired.units * inventory.basePackageAmount
                let amountExpired =
                    purchaseUnit.isEmpty
                        ? "\(physicalAmount)"
                        : "\(physicalAmount) \(purchaseUnit)"

                let note = "\(inventory.name) \(amountExpired)"
                summary.addNote(sectionName: "Expired Inventory", note: note)
                totalCost += expired.cost
            }
        }
        if totalCost > 0 {
            summary.expiredIngredientCost += totalCost
            summary.economicCosts.append(
                Cost(
                    category: .ingredients,
                    name: "Expired Inventory",
                    amount: totalCost
                )
            )
        }
    }
}
