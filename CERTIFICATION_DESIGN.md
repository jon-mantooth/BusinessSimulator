# Certification Design

## Shared Certification Minigame Guidelines

The following design rules should carry across the hotdog, pie, smoothie, and
future certification minigames:

1. Give every game a configuration object as the single source of truth for
   tunable gameplay rules. Configuration should contain difficulty, timing,
   scoring, and passing requirements, but not visual layout.
2. Store data that belongs exclusively to a phase as associated data on the
   phase enum. Avoid parallel phase-specific properties that can disagree with
   the active phase.
3. Calculate a raw score using objective, easily explained rules. Display the
   live score throughout the attempt and update it immediately after submitted
   work is evaluated.
4. Keep gameplay state separate from presentation. Runtime data is the source
   of truth; SpriteKit nodes are visual representations of that data.
5. Define state lifetimes explicitly. Distinguish values that last for one
   object or round, one complete attempt, and beyond the minigame.
6. Provide reset behavior for each required lifetime. Every game needs an
   attempt reset, while games organized into rounds or individual objects may
   also need a narrower round or object reset.
7. Derive values rather than maintaining duplicate mutable state. For example,
   derive score from its scoring inputs so the score cannot drift from the
   underlying results.
8. Separate scoring from passing. Scoring rules calculate performance, while a
   configurable target score determines whether the player earns certification.
9. Define the point at which gameplay becomes official. Unfinished or
   unsubmitted work should not create an arbitrary score or penalty when time
   expires.
10. Route raw input through focused gameplay methods. Touch handlers should
    identify intent and validate the phase, then delegate the actual rule or
    state change.
11. Base continuous behavior on elapsed time rather than assuming a fixed
    frame rate. SpriteKit may target 60 FPS, but timers and movement should use
    measured delta time.
12. Keep permanent business changes outside SpriteKit. The scene reports a
    result; a workflow owns eligibility, fees, attempt limits, certification
    awards, persistence, and other broader game consequences.
13. Return the smallest result the caller needs. The current certification
    contract requires only a pass/fail Boolean because the caller already
    knows the product and level being attempted.
14. Validate configuration values when they are created so invalid durations,
    probabilities, item counts, and scoring rules fail during development.
15. Keep coordinates, dimensions, colors, fonts, textures, and other visual
    concerns out of gameplay configuration. Put them in the scene or a
    dedicated presentation theme or layout when one becomes necessary.
16. State runtime invariants deliberately and preserve them through every
    transition. For example, the hotdog Build phase always has a selected
    hotdog.

The reusable flow is:

```text
Configuration defines rules
→ Phase controls legal behavior
→ Runtime state records gameplay truth
→ Input and time mutate runtime
→ Presentation reflects runtime
→ Scoring derives a result
→ A callback reports the result
→ A workflow changes permanent game state
```

## Certification Sessions and Availability

Starting a certification session has a provisional price of $100. This is a
gameplay-tuning value and is expected to change during testing. One payment
provides three certification attempts; Practice remains free and unlimited.

Certification availability will eventually be controlled by data-driven
rules rather than simply remaining open whenever the player can afford it.
Possible rules include a cooldown or monthly opportunity and progression
requirements such as relocating before level-two certification becomes
available. The workflow should return a specific unavailability reason so the
UI can explain both financial and progression restrictions.

The lifetime of unused paid attempts still requires a final decision. Here,
"survive indefinitely" means that a player could pay $100, use one attempt,
close the modal, advance several in-game months, and later use the other two.
A better default is likely to preserve remaining attempts across app closure
while the same certification opportunity remains active, but expire them when
that opportunity or eligibility window closes. The exact monthly schedule and
expiration boundary should be settled before persistence is implemented.

## HotDogCertificationScene

### Gameplay configuration

The hotdog certification prototype currently centralizes some settings, such
as attempt duration and reveal duration, but other difficulty rules remain
hardcoded throughout the scene. Examples include the number of orders per
round and the number of toppings assigned to an order.

Before certification levels are implemented, introduce a gameplay
configuration object as the single source of truth for tunable rules. It
should contain values such as:

- Attempt duration
- Orders per round
- Available toppings
- Probability of generating each supported topping count
- Reveal duration
- Passing score

The scene should receive a configuration and use it instead of repeating
literal values. Certification levels can then reuse the same scene mechanics
with different configurations. This keeps difficulty changes data-driven,
makes the rules easier to test, and provides one clear place to tune the game.

Orders are generated independently and may repeat within a round. Duplicate
customer orders are realistic, add a small luck element, and should remain
uncommon with the available topping combinations. Do not enforce uniqueness
unless playtesting shows that duplicate-heavy rounds materially undermine the
intended difficulty.

Every order in a round uses the same topping-count probability profile and is
sampled independently, preventing the ticket position from becoming a clue to
its difficulty. The level-one profile is 20% one topping, 50% two toppings,
20% three toppings, and 10% four toppings. After selecting the count, the
order chooses that many distinct toppings at random. Toppings cannot repeat
within an order, while complete orders may repeat within a round.

Do not mix visual layout into the gameplay configuration. Positions, sizes,
fonts, and colors are presentation concerns and should remain in the scene or
in a separate layout/theme definition if they later require centralization.

### Domain model

The domain model defines the meaningful concepts and vocabulary of the
minigame independently of how they are drawn. In the hotdog game, `Topping`
defines the ingredients the game recognizes and `Order` defines a requested
combination of toppings. Concrete orders created during an attempt are runtime
state represented with these domain types.

SpriteKit nodes, textures, coordinates, colors, and animations are
presentation details rather than domain objects. Not every gameplay value
needs its own type; introduce a domain object when grouping a concept's data
clarifies its rules, improves safety, or makes the behavior easier to test.

### Runtime state

Runtime state is the complete snapshot of everything currently true during an
attempt. It includes the current state-machine phase along with the generated
orders, player answers, selected hotdog, remaining time, and accumulated
score. The phase is one value inside the runtime snapshot; runtime itself is
not a phase.

The prototype currently stores runtime state as individual properties on the
`HotDogCertificationScene` instance. This is appropriate while the mechanics
are being established, but the state may eventually be collected into a
dedicated `HotDogGameState` value. Doing so would create one explicit gameplay
snapshot, improve unit testing and debugging, and make future pause or restore
behavior easier.

An eventual runtime object should contain gameplay truth only. SpriteKit node
references, textures, labels, and other presentation state should remain on
the scene and be updated from the runtime state.

### Initialization and reset

Every minigame requires an attempt reset that removes stale presentation,
restores clean runtime state, resets attempt-level values such as time and
score, and establishes the starting phase. The first attempt and a player
restart should follow the same reset path so their behavior cannot drift.

Additional reset scopes depend on the mechanic. The hotdog game processes
three orders as a synchronized round, so `beginRound()` replaces the current
orders, clears assembled toppings, removes the prior round's nodes, and builds
the next round while preserving the attempt timer and cumulative score. The
smoothie game is continuous and instead manages a lifecycle for each cup; the
pie game similarly manages each individual pie. These object lifecycles follow
the same state-lifetime principle without requiring a formal round.

Before shorter-lived state is cleared, any meaningful result must be promoted
into the next-longest scope. Hotdog order details are reduced into correct and
incorrect attempt totals before the round is cleared. At the end of the
attempt, those totals will be reduced into a small certification result for the
broader game. Retain only the detail required by the next scope.

### Input handling

SpriteKit reports each new screen contact through `touchesBegan` as one or
more touch objects. The scene converts a touch into its coordinate system and
uses the current phase plus the touched location to determine the player's
intent. A finger that remains down can subsequently produce `touchesMoved`,
then `touchesEnded` when released or `touchesCancelled` if the interaction is
interrupted. Tap-only games may require only `touchesBegan`, while dragging
mechanics also require the later touch stages.

The hotdog scene uses hit testing to compare the touch coordinate with the
areas occupied by hotdogs, buttons, and their child nodes. Interactive regions
may deliberately be larger than their visible artwork so controls remain easy
to use. Node names and parent traversal allow a touch on a button's child image
to resolve to the same action as a touch on the button itself.

Input handling should route an allowed interaction into a gameplay method
rather than contain all of the gameplay rules. A valid action first updates
authoritative runtime state, such as the selected hotdog or its toppings, and
then synchronizes the affected SpriteKit nodes. SpriteKit retains those nodes
and renders their current properties on the next frame; the scene is not
rebuilt from scratch after every touch.

### Time and progression

Every minigame needs a mechanism that moves it forward. Progress may be driven
by elapsed time, player events, gameplay conditions, or a combination of
these. SpriteKit calls the scene's `update(_:)` method before rendered frames;
the scene calculates elapsed time between calls and uses it to update timers
and other continuous behavior without assuming a fixed frame rate.

Hotdog phases use different transition triggers. Study lasts until the player
starts building or the overall attempt expires. Build ends when the player
checks the orders or time expires. Reveal lasts for a configured interval and
then begins another round or finishes the attempt. The overall attempt timer
continues across these phases, so time spent studying is part of the player's
strategy.

### Gameplay rules and state changes

Input and elapsed time identify when gameplay should act, while gameplay rules
determine what the action means. Rules validate the current phase, mutate
authoritative runtime state, evaluate player performance, promote meaningful
results into the appropriate longer-lived scope, and request presentation
updates. This responsibility should remain distinguishable from raw touch
handling and visual construction.

### Evaluation and scoring

Evaluation classifies a player's performance, aggregation preserves the
meaningful results across shorter-lived gameplay scopes, and scoring converts
those accumulated results into a final measurement. In the hotdog game,
hotdogs are not tied to ticket positions. Each assembled topping set is
compared with the remaining unmatched orders using exact set equality. A
matching hotdog consumes one matching order before the next hotdog is
evaluated. This makes ordering irrelevant while ensuring that a single hotdog
cannot satisfy multiple duplicate orders.

Round-level results are promoted into attempt-level `correctCount` and
`incorrectCount` values before the round is cleared. The round's local correct
count is used for immediate feedback, while the cumulative counts remain
available until the attempt finishes. Hotdog scoring awards five points for
every correct order and subtracts two points for every incorrect order. This
rewards throughput without making inaccurate rapid submissions advantageous.
The values live in gameplay
configuration so they can be tuned, but should remain consistent across
certification levels unless playtesting provides a strong reason to change
them. Difficulty should normally change through the orders, time, or passing
score so the meaning of an individual correct order remains predictable.

Each certification-level configuration also owns its target score. When an
attempt finishes, the scene derives `isCertified` by comparing the final score
with that target. The prototype level-one target is temporarily one point for
testing. Because SpriteKit completion is asynchronous, the scene reports the
Boolean through a completion callback rather than a synchronous return value.
The surrounding workflow already knows the product and certification level,
so the Boolean is the only result required to decide whether to grant it.

A round affects the score only after the player submits it with `CHECK
ORDERS`. If the overall timer expires during Study or Build, that unfinished
round is discarded without points or penalties. If a round was submitted
before time expired, Reveal completes before the final attempt result appears.

Evaluation should eventually produce data such as a round result before any
SpriteKit presentation is updated. Keeping correctness and scoring separate
from node construction will allow those rules to be unit tested without
creating a scene.

### Presentation and rendering

Runtime data does not automatically change pixels. Presentation code must
translate domain values and runtime state into SpriteKit nodes with concrete
shapes, textures, colors, positions, sizes, and layer order. SpriteKit then
renders the retained node tree at the next frame and converts those node
properties into device pixels.

In the hotdog scene, `HotDogAssemblyNode.update(toppings:)` is the bridge
between gameplay and presentation. It receives the authoritative set of
toppings, clears the prior topping children, and reconstructs the topping
layer from the current state. The runtime set remains the source of truth; the
nodes are its visual representation.

Topping appearance is currently split between properties on `Topping` and the
drawing instructions inside `HotDogAssemblyNode`. As the game matures, move
visual properties out of the domain type and centralize them into presentation
responsibilities:

- A topping style should define colors, sizes, counts, spacing, sauce
  thickness, and placement values.
- A topping renderer should read selected toppings, apply that style, control
  composition and layer order, and populate the SpriteKit container.

This would provide one clear place to tune presentation relationships, such
as brightening mustard, changing the overlap between onions and relish, or
placing chopped toppings above or below sauces, without changing gameplay
rules or runtime state.

### Completion and result delivery

When an attempt ends, the scene must enter a terminal phase, stop accepting
normal gameplay input, stop advancing its timer, calculate the final score,
and present appropriate feedback. A terminal phase also prevents the same
attempt from being completed or scored more than once.

The current prototype calculates and displays the raw score inside the
SpriteKit scene, compares it with the configured target score, and reports the
result as a pass/fail Boolean through `CertificationView`. The Boolean does not
yet affect the broader game because permanent certification state and its
workflow have not been implemented.

`CertificationView` should forward that Boolean to a certification workflow.
The workflow—not the SpriteKit scene—should validate the attempted level,
award certification, apply gameplay benefits, update persistent certification
state, and save the game. Closing the minigame before completion should be
treated as cancellation and should produce no certification award.

The complete shared lifecycle is therefore: configure, initialize, accept
input and advance time, mutate runtime state, evaluate and score, enter a
finished state, emit a compact result, and allow the broader game to apply and
persist its consequences.

