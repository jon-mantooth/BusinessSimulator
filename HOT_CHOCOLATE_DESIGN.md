# Hot Chocolate Product Design

## Why add hot chocolate

The game began with three products because three provided a useful amount of
choice. Products later became associated with seasons, which exposed a gap in
the design: spring, summer, and fall have natural products, but winter does
not. Winter weather and snow scenes already exist, yet players are unlikely to
experience them through the intended seasonal gameplay.

Hot chocolate fills that gap and makes the product lineup feel deliberate:

- hot dogs represent spring;
- smoothies represent summer;
- pies represent fall;
- hot chocolate represents winter.

Hot chocolate should begin on December 1. Its exact recurring operating-period
end date remains a balance decision, but the intended period crosses the end of
the calendar year and covers the winter season.

## Feature scope checklist

The hot-chocolate product requires work in all of the following categories.
Backgrounds, scene elements, icons, and catalog wiring are assumed within each
applicable category and do not need to be listed as separate gameplay systems.

### Primary product work

1. Add hot chocolate to product selection.
2. Add winter to season selection.
3. Add hot-chocolate ingredients and its recipe.
4. Add its focused advertisement.
5. Add primary equipment.
6. Add secondary equipment.
7. Add storage.
8. Add labor.
9. Add its level-two relocation destination.
10. Add its certification game.
11. Add primary and secondary transport.
12. Add the core product configuration and economics:
    - base ideal price;
    - ideal starting sales;
    - price sensitivity;
    - recipe instructions;
    - operating-period dates;
    - product description, accent color, and identifiers.

### Supporting and tuning work

13. Define hot chocolate's weather behavior and decide whether the other three
    products need weather adjustments.
14. Assign secondary-equipment benefits consistent with the existing
    products.
15. Add the kitchen and level-two location backgrounds.
16. Add the required icons and scene elements throughout the categories above.

Hot chocolate's weather behavior and valid secondary-equipment benefits are
required for the product to function. Retuning the existing products or
perfecting the final numerical balance may be deferred until gameplay testing.

## Completion rule

Hot chocolate should be added as a complete product, not merely as a new
`Product` entry. Every system that branches, looks up data, or renders content
by `ProductID` must either support hot chocolate or intentionally document why
the system is product-independent.

Swift's exhaustive switches will expose many missing branches at compile time.
Dictionary-backed catalogs are more dangerous because missing data may compile
and fail only at runtime. Catalog-completeness tests are therefore a required
part of this feature.

## Core product definition

Add `.hotChocolate` to `ProductID` and define its complete `Product` in
`ProductCatalog`.

The product definition requires:

- singular and plural display names;
- product icon and accent color;
- product-selection description;
- recipe instructions;
- base ingredients;
- any later replacement ingredients;
- purchase units, prices, quantities, and shelf lives;
- recipe quantities and freshness weights;
- base ideal price;
- starting ideal sales;
- price sensitivity;
- a cold-weather temperature response;
- recurring operating-period start and end dates.

New ingredients require `InventoryType` cases and both selection and purchase
assets. Existing ingredients should be reused where that makes culinary and
economic sense instead of creating product-specific duplicates.

The initial balance goal is not to make every number final. The first pass
should use internally consistent values that can be tuned after the complete
gameplay loop works.

### Ingredient upgrade

Hot chocolate's secondary-equipment ingredient upgrade will improve bulk
purchase efficiency for cocoa powder. Purchasing the applicable equipment
will produce a substantial reduction in cocoa's effective purchase-unit price
without changing the recipe amount or shelf life.

Cocoa is intentionally targeted because it is shelf stable. Applying the
discount to milk or cream could encourage larger purchases while also exposing
the player to additional expiration losses, creating an unintended penalty for
buying the upgrade.

The Bulk Cocoa Hopper changes future purchases from 48 tbsp for $12 to 72 tbsp
for $13.50. It applies a 1.5× package-size multiplier and a 0.75× cost-per-tbsp
multiplier to cocoa's product-inventory state when the pending upgrade takes
effect. Both multipliers default to 1.0 and are persisted. Purchase displays,
affordability checks, and checkout use the effective package offer.

Inventory stays in units of the original catalog package: one cocoa inventory
unit is always 48 tbsp. A bulk bag adds 1.5 inventory units at $9 per unit.
Each purchase day retains its remaining units and original cost per inventory
unit. Consumption uses the oldest stock first; usage and expiration use the
original cost. Existing cocoa is never resized or repriced by the upgrade.

This creates a distinct ingredient-upgrade identity across the products:

- pies reduce recipe quantities;
- smoothies extend shelf life;
- hot dogs replace purchased ingredients;
- hot chocolate reduces the purchase price of a shelf-stable ingredient
  through bulk purchasing.

## Starting season

Add winter to `BusinessStartSeason` with a December 1 start date. Winter should
appear alongside spring, summer, and fall in season selection.

The product-specific season guide should explain that hot chocolate benefits
from cold weather and that winter is its ideal season. Players may still choose
another available season unless a later design decision restricts product and
season combinations.

The calendar must correctly handle a recurring operating period whose end date
falls in the next calendar year. This behavior needs an explicit correctness
test rather than being assumed from the existing same-year products.

## Demand and weather

Hot chocolate should use the cold-weather demand relationship unless testing
shows it needs a distinct curve from pies. Its base ideal price and ideal sales
must be selected together so that starting revenue, price sensitivity, and
weather variation remain comparable to the existing products.

Weather testing should verify:

- cold days improve hot-chocolate demand;
- warm days reduce it;
- the selected winter period provides meaningful weather variation;
- maximum demand and capacity remain compatible with the shared progression
  model.

## Locations

Hot chocolate needs the same location progression structure as every other
product:

- the shared starting neighborhood location;
- a product-specific second location associated with winter;
- product-to-location catalog wiring, map presentation, and scene assets for
  that location.

The level-two location will reuse the same costs, requirements, and general
progression rules as the other three products. Those values do not require a
new product-specific design.

The exact second location is still undecided. It should support the winter
fantasy and make use of the existing snow environments. Candidate concepts can
be evaluated before catalog data or assets are finalized.

## Dimension catalogs

Each product-dependent dimension catalog must contain a complete hot-chocolate
progression.

### Production

- Primary equipment tiers zero through five.
- Secondary equipment choices and their cumulative ownership behavior.
- Labor options and cumulative staffing.
- Production background variants and scene placement data.
- Capacity progression produced through the shared maximum-sales schedule.

### Distribution

- Storage tiers zero through five.
- Primary transport tiers one through three.
- Secondary transport tiers one through two.
- Product-specific storage and transport scene elements.
- Distribution icons and purchase-view assets.

### Marketing

- Advertisement options applicable to hot chocolate.
- Business-reputation behavior, if any product-specific mapping exists.
- Marketing background and advertisement scene composition.
- Certification display asset when certification is implemented.

Every catalog should preserve the same structural guarantees already tested
for the existing products: required tiers exist, identifiers are unique, tier
ordering is valid, prices are assigned, and the final progression reaches its
intended benefit.

## Pricing and capacity

Most upgrade prices are derived from product economics rather than manually
copied. Adding hot chocolate changes the inputs to those formulas, so prices
should be generated only after its ideal price, ideal sales, market-size
progression, and capacity schedule are valid.

The shared maximum-sales calculation should automatically generate the
product's capacity targets. Tests must confirm:

- maximum sales uses hot chocolate's ideal sales and maximum market size;
- primary equipment, labor, storage, and other capacity dimensions progress
  toward the correct maximum;
- secondary equipment remains distinct after whole-unit rounding;
- a fully upgraded business has the intended relationship between capacity
  and ordinary-weather market size.

Manual prices should be introduced only where the existing system already
requires them.

## Certification

Hot chocolate eventually needs:

- certification catalog configurations for all supported levels;
- a product-specific certification game;
- tutorial text and demonstrations;
- market-size effects through `CertificationDimension`;
- certification scene assets and marketing certificates.

Before implementation begins, decide whether certification is part of the
first hot-chocolate release. If it is deferred, the product must handle that
state explicitly. It should not crash because a catalog force-unwrap assumes
every product already has certification data.

## Department scenes and assets

Hot chocolate needs product-selection, icon, purchase, and scene assets in the
same categories as existing products. Scene catalogs must include all
product-dependent backgrounds and every replacement or cumulative asset used
by the resolver.

Asset work should follow the project guidelines:

- UI assets use comparable `EquipmentUI` sizing and compression;
- scene elements are cropped and resized after placement is confirmed;
- backgrounds use the established phone aspect ratio and efficient format;
- transparent padding is removed unless it is intentionally needed for
  alignment or shadows;
- filenames are product-specific enough to avoid asset-name collisions.

Scene work should be added incrementally so placement can be tuned on a device
before all assets are generated.

## Other product-dependent systems

The following areas must be audited for exhaustive switches or keyed product
data:

- product and season selection;
- `GameState` initialization and restoration;
- `GameSave` and other Codable values;
- equipment, labor, storage, transport, and advertisement views;
- production, distribution, and marketing scene catalogs;
- department and location scene resolvers;
- location maps and relocation workflow;
- finance and analytics labels or groupings;
- simulation audio selection;
- intro and contextual tutorial text;
- first-person stand and customer animation assets;
- any test fixtures that currently enumerate three products manually.

Existing saves remain compatible when a new raw-value enum case is added, but
new hot-chocolate saves must round-trip through persistence. Persistence tests
should be recorded in `PERSISTENCE_TESTS.md` if they remain deferred.

## Suggested implementation order

1. Finalize the recipe, core economics, winter dates, and second location.
2. Add `ProductID`, inventory types, `ProductCatalog`, and winter selection.
3. Resolve all exhaustive product switches and add catalog placeholders only
   where the complete values are already known.
4. Add location and dimension catalog data.
5. Verify pricing, market size, demand, and capacity before producing every
   asset.
6. Add selection and purchase UI assets.
7. Build production, distribution, and marketing scenes incrementally.
8. Add or explicitly defer certification.
9. Audit persistence and restoration.
10. Add focused tests, run the complete suite once, and test the full seasonal
    loop on a phone.

## Required tests

The final feature should include tests for:

- `ProductCatalog` returning hot chocolate;
- all supported product lists containing exactly one hot-chocolate entry;
- winter mapping to December 1;
- the recurring operating period crossing into the next year correctly;
- cold weather improving demand relative to warm weather;
- every required equipment, labor, storage, transport, advertisement,
  location, and scene catalog entry;
- identifier uniqueness and tier ordering;
- calculated prices being valid;
- maximum sales and capacity progression;
- department scene resolver behavior for hot chocolate;
- certification catalog behavior or the explicit deferred state;
- save and restore round-tripping the new product and its product-specific
  state.

UI rendering, exact asset placement, and final tuning values should be verified
through device testing rather than brittle pixel-level correctness tests.

## Open decisions

- Exact recipe and ingredient list.
- Base ideal price, ideal sales, and price sensitivity.
- Winter operating-period end date.
- Product-specific second location.
- Primary and secondary equipment identities.
- Labor roles.
- Primary and secondary transport presentation.
- Advertisement names and artwork.
- Certification game concept and whether it ships in the first pass.
- Final scene composition and audio.
