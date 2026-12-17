# Python runtime packaging

ShineStream uses Chaquopy 16.1 with Python 3.11 on Android. Desktop builds use a relocatable CPython 3.11 distribution installed by uv from Astral's python-build-standalone project.

## Windows

The release workflow automatically installs the runtime into the Windows app bundle before creating the ZIP.

For a local build:

    uv python install 3.11 --install-dir build/windows/x64/runner/Release/python

## Linux

The release workflow automatically installs the runtime into the Linux bundle before archiving it.

For a local build:

    uv python install 3.11 --install-dir build/linux/x64/release/bundle/python

## macOS

After building the macOS app, install the host-native runtime into the app's Frameworks directory:

    uv python install 3.11 --install-dir build/macos/Build/Products/Release/ShineStream.app/Contents/Frameworks/python

Build the runtime on the same OS and architecture as the app. Do not copy a Windows runtime into Linux/macOS bundles or vice versa.

The runtime locator searches recursively below the bundle's python/ directory. During development it can fall back to Python 3 on PATH. Release packages should include the bundled runtime and should not depend on the end user's Python installation.

## Runtime license notices

The CPython runtime is distributed under the Python Software Foundation License. The standalone builds are provided by Astral's python-build-standalone project. Keep the corresponding license and notice files when redistributing the runtime.
