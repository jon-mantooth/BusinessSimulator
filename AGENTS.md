# Project Guidelines

## iOS testing

- Always run iOS tests on the `Development iPhone 17 Pro` simulator with iOS 26.5.
- Batch related implementation changes before running tests to reduce repeated simulator permission requests.
- When practical, run the relevant focused test group once after the related changes are complete rather than after every small edit.
- Run the full test suite once before shipping a branch.
- Use a consistent `xcodebuild test` command structure and avoid rediscovering simulator destinations when the required simulator is already known.

## UI image assets

- Use `Assets.xcassets/SceneElements/EquipmentUI` as the sizing and compression guide for assets placed in any `*_UI` folder.
- Size each image for its actual displayed shape and maximum expected Retina display size; assets in a `*_UI` folder do not need to share one resolution.
- Crop unnecessary transparent padding before resizing, while preserving intentional shadows and edge details.
- Prefer the smallest PNG resolution that produces no visible quality loss on the supported devices.
- Before accepting new or replacement UI assets, compare their dimensions and file sizes with equivalent elements in `EquipmentUI` and optimize unusually large files.

