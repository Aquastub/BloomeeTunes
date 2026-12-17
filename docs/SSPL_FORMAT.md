# ShineStream Plugin Package (.sspl)

SSPL is ShineStream's file extension for the existing Bloomee-style plugin package. It keeps the same archive contents, `manifest.json` schema, WebAssembly component contract, and plugin API that the old `.bex` package used. This is a packaging rename, not a new plugin API.

An SSPL is a ZIP archive with the extension changed to `.sspl`. The manifest may optionally declare `runtime`. If omitted, it defaults to `wasm`, preserving compatibility with existing packages. Supported runtime identifiers are `wasm` and `python`.

### WebAssembly package

Required files are at the archive root:

```text
example.sspl
├── manifest.json
├── plugin.js
├── plugin.wasm
├── plugin.wit
└── assets/                 optional plugin resources
```

The existing Rust plugin runtime loads and executes `plugin.wasm` as a WebAssembly component. The `plugin.js` and `plugin.wit` files remain part of the existing package layout; SSPL does not introduce a JavaScript runtime.

### Python package

A Python SSPL uses the same metadata manifest and archive container, but its runtime entry point is `plugin.py` instead of the WebAssembly files:

```text
example-python.sspl
├── manifest.json       # includes \"runtime\": \"python\"
├── plugin.py
└── assets/              # optional resources
```

Example Python manifest:

```json
{
  \"manifest_version\": 1,
  \"id\": \"com.example.python-addon\",
  \"name\": \"Python Add-on\",
  \"version\": \"1\",
  \"runtime\": \"wasm\",
  \"runtime\": \"python\",
  \"type\": \"content-resolver\",
  \"description\": \"An example Python add-on.\",
  \"publisher\": { \"name\": \"Example Publisher\" }
}
```

The Python execution bridge is being added separately from the existing WebAssembly runtime. At this stage, ShineStream can identify and validate Python package contents, but Python packages cannot yet be executed or auto-loaded. Do not distribute Python packages as production-ready until the platform bridges are implemented.

## Manifest

Use the same metadata schema as the previous `.bex` plugin format, with the optional `runtime` field added. For example:

```json
{
  "manifest_version": 1,
  "id": "com.example.my-plugin",
  "name": "My Plugin",
  "version": "1",
  "type": "content-resolver",
  "description": "An example ShineStream plugin.",
  "publisher": {
    "name": "Example Publisher",
    "url": "https://example.com",
    "contact": "plugins@example.com"
  },
  "license": "MIT",
  "homepage": "https://example.com/my-plugin",
  "icon": "assets/icon.png",
  "host_site": ["https://example.com"],
  "capabilities": [],
  "created_at": "2026-12-16T00:00:00Z",
  "country_allowlist": []
}
```

Required fields and validation rules are inherited from the existing plugin manifest implementation. In particular, `version` is an integer string (for example `"1"`), and `type` must be one of the plugin types supported by ShineStream.

## Compatibility

- `.sspl`: accepted by ShineStream's local package importer.
- `.bex`: legacy extension; not accepted by the ShineStream importer.
- `.adinst`: CloudSeven/Nuvio's separate ZIP package format; not compatible with SSPL.

Changing an extension alone does not convert a package. An `.adinst` archive does not become an SSPL package by renaming it, and ShineStream does not attempt to interpret ADINST manifests or runtime conventions.

## Creating a package

1. For WebAssembly add-ons, build using the existing ShineStream/Bloomee plugin SDK and API. For Python add-ons, provide `plugin.py` and set `runtime` to `python`.
2. Put the runtime-specific files and `manifest.json` at the ZIP archive root.
3. ZIP the package contents (not an enclosing directory).
4. Name the resulting archive with the `.sspl` extension.
5. Import it from **Plugin Manager → Local Addons** and load it with **Test**.

No extra `sspl.json` marker or second manifest is required.