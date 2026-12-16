# ShineStream

ShineStream is an independent music-player project built from the existing BloomeeTunes codebase. It keeps the Flutter + Rust playback foundation while developing a separate interface, visual identity, and add-on workflow.

> ShineStream is not an upstream Bloomee release. Development happens on the `shinestream` branch of this repository.

## Project direction

- **Playback first:** preserve the existing audio engine, queue, library, lyrics, downloads, and platform integrations while the interface is reshaped.
- **ShineStream identity:** deep navy, white, and warm yellow as the core brand palette.
- **Local Addons:** a dedicated test bench for importing `.sspl` packages from device storage and enabling them for testing.
- **Separate catalogue:** the remote add-on store remains separate from local package testing.
- **Cross-platform:** Flutter UI with the existing Rust-backed plugin runtime.

## Current development status

- [x] Create the independent `shinestream` development branch.
- [x] Apply the initial navy / white / yellow dark palette.
- [x] Rename the Android launcher label to ShineStream.
- [x] Add a Local Addons workspace to the plugin manager.
- [ ] Complete the white-and-yellow light theme throughout all screens.
- [ ] Replace the remaining Bloomee branding, icons, and platform metadata.
- [ ] Add persistent local-package provenance and richer add-on diagnostics.
- [ ] Run full Flutter analysis and platform builds before a test release.

## Local Addons

Open **Plugin Manager → Local Addons** to import a local `.sspl` file. Imported packages are installed without automatically enabling them. Use **Test** to load an add-on into the existing plugin runtime, or **Stop test** to unload it.

The current workspace lists installed add-ons available to test; it does not yet persist whether each package originally came from a local file or the remote catalogue. The installer accepts `.sspl` ZIP archives using the same internal package layout, `manifest.json` schema, and plugin API as the former `.bex` packages. The extension is now `.sspl`; the internal plugin files and runtime contract remain unchanged. `.adinst` packages are a different format and are not compatible. The current runtime still executes the WebAssembly component; JavaScript runtime integration is not complete yet. See [the SSPL format specification](docs/SSPL_FORMAT.md).

## Technology

- Flutter / Dart
- Rust via Flutter Rust Bridge
- BLoC state management
- GoRouter navigation
- Isar Community local storage
- Existing media playback and plugin infrastructure

## Credits and licensing

ShineStream is based on the BloomeeTunes project and retains its existing architecture and applicable licensing. See [LICENSE](LICENSE) and the original project history for license terms and upstream attribution.

ShineStream-specific changes are maintained in this repository's `shinestream` branch.
