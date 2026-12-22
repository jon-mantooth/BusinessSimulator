# Tutorial Design

## Guide modes

The guide system will eventually support three related experiences:

- Guided sequences with a fixed beginning, ordered steps, and an end.
- Contextual help that explains whichever screen the player chooses to visit.
- Hybrid sequences that begin as a guided story, open into contextual exploration,
  and then return to the guided sequence.

The system will be built through concrete use cases instead of attempting a
universal tutorial engine at the outset.

## Sequential tutorial structure

A `SequentialTutorial` is an ordered collection of
`SequentialTutorialStep` values. Each step owns the guide text, navigation
rules, and an instruction for what appears behind the guide. Instructions
distinguish real game screens from static scenes and demonstrations.

A `SequentialTutorialSession` owns the active step, whether the tutorial is
active, and the common advance, back, end, and restart behavior. Views no
longer implement their own step-index mutation. The session also interprets
`SequentialTutorialControlBehavior` values so real controls can behave
normally, be disabled, navigate the tutorial, or perform their normal action
and then advance.

The sequential framework supports both guide-controlled steps and externally
driven steps. Product and season selection remain part of the ordered new-game
sequence, but the player advances them through the real screen controls rather
than tutorial navigation buttons.

The reusable presentation consists of a talking-head asset, speech-bubble
asset, text, and navigation controls. Text should wrap inside the available
bubble space. Longer explanations should be divided into focused steps rather
than shrinking the text until it is difficult to read.

## Certification How to Play

The first implementation is a repeatable guided sequence launched from the
certification menu. It does not charge money, consume an attempt, award a
certification, or persist progress.

The initial version keeps the product's certification background static while
the existing guide and speech-bubble assets present product-specific steps.
Back and Next navigate the sequence, and End is available on every step to
return to the certification menu. The global X continues to close certification
entirely. Later iterations can replace the static scene instructions with
SpriteKit demonstrations without changing this outer navigation flow.

## New game tutorial flow

Starting a new journey runs the opening introduction, then presents the normal
product-selection screen with a contextual guide. Product selection advances to
season selection, where a product-specific guide explains how weather affects
the chosen product. Confirming the season initializes and immediately persists
the business with the selected product and season start date.

The next tutorial segment begins after this save succeeds. The player should
enter the first-day game mode with the normal preparation interface visible.
Gus then appears as a contextual guide and explains the two initial decisions:

- purchasing ingredients for the first operating day;
- setting the product's selling price.

This segment uses the real preparation controls. The player can advance from
the preparation overview either with Next or by selecting an ingredient. An
ingredient selection performs its normal action and advances the tutorial to
that ingredient's purchase screen. Controls that would leave the intended
flow, such as the purchase screen's back button, can be disabled by the
sequential tutorial context. After both concepts have been introduced, the
guide exits and leaves the player on the preparation screen to continue
playing.

