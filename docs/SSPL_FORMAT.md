# ShineStream Plugin Package (.sspl)

SSPL is ShineStream's ZIP-based add-on format. Existing WebAssembly packages keep the former .bex archive layout, manifest metadata, component contract, and plugin API. Python is an additional runtime selected by an optional manifest field.

The manifest's optional runtime field accepts wasm or python. If omitted, it defaults to wasm, preserving compatibility with existing packages.

## WebAssembly package

    example.sspl
    ├── manifest.json
    ├── plugin.js
    ├── plugin.wasm
    ├── plugin.wit
    └── assets/                 optional resources

The existing Rust runtime executes plugin.wasm as a WebAssembly component. The plugin.js and plugin.wit files remain part of the established package layout; this does not introduce a JavaScript runtime.

## Python package

    example-python.sspl
    ├── manifest.json           # includes "runtime": "python"
    ├── plugin.py
    └── assets/                 optional resources and pure-Python modules

Example Python manifest:

    {
      "manifest_version": 1,
      "id": "com.example.python-addon",
      "name": "Python Add-on",
      "version": "1",
      "runtime": "python",
      "type": "content-resolver",
      "description": "An example Python add-on.",
      "publisher": { "name": "Example Publisher" }
    }

### Python entry-point API

A Python add-on must define handle_request(request: dict). It receives a JSON object and must return a JSON-serializable value.

    def handle_request(request: dict) -> dict:
        command = request.get("command")
        payload = request.get("payload", {})

        if command == "ping":
            return {"ok": True, "message": "Hello from ShineStream"}

        return {"ok": False, "error": f"Unknown command: {command}"}

The request/response boundary is JSON on both Android and desktop. The host currently does not expose the WASM key/value storage or WIT host functions to Python.

## Runtime availability

- Android: embedded CPython 3.11 through Chaquopy 16.1. Android API 24 or newer is required. The project retains armeabi-v7a, arm64-v8a, and x86_64 targets.
- Windows/Linux desktop: the release workflow bundles CPython 3.11 alongside the app.
- macOS desktop: use the platform runtime packaging script to place CPython under the app's Contents/Frameworks/python/ directory. The desktop runner also checks the app-support runtime directory and a development Python 3 installation on PATH.

The desktop runtime is supplied by Astral's python-build-standalone distributions through uv. Python add-ons should use pure-Python dependencies for portability; platform-specific native wheels must match the target OS and architecture.

## Security

Python add-ons execute native Python code with the permissions of the ShineStream process. They are not sandboxed like WebAssembly add-ons. ShineStream asks for explicit approval before enabling a Python add-on. Only run code from publishers you trust and inspect the source before approving it. Approval is not an operating-system security boundary.

## Compatibility

- .sspl: accepted by ShineStream's local package importer.
- .bex: legacy extension; not accepted by the ShineStream importer.
- .adinst: CloudSeven/Nuvio's separate ZIP package format; incompatible with SSPL.

Changing an extension alone does not convert a package. An .adinst archive does not become an SSPL package by renaming it.

## Creating a package

1. Choose wasm or python in the manifest.
2. Place the manifest and runtime-specific files at the ZIP archive root.
3. ZIP the package contents, not an enclosing directory.
4. Name the archive with the .sspl extension.
5. Import it from Plugin Manager → Local Addons.
