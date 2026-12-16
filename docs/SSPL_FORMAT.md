# ShineStream Plugin Package (.sspl)

The `.sspl` format is a ZIP archive used to distribute ShineStream add-ons.

## Package layout

```text
example-addon.sspl
├── manifest.json
├── plugin.js
├── plugin.wasm
├── plugin.wit
└── assets/
    └── icon.png
```

- `manifest.json` is required and describes the add-on.
- `plugin.js` is the JavaScript extension entry point.
- `plugin.wasm` is the portable WebAssembly module.
- `plugin.wit` describes the WebAssembly component interface.
- `assets/` may contain package resources.

The existing Rust plugin runtime loads WebAssembly components. The JavaScript layer and its host API still need a dedicated runtime integration; storing `plugin.js` in a package does not execute it yet.

## Manifest example

The initial package format reuses manifest version 1 and the current required fields:

```json
{
  "manifest_version": 1,
  "id": "example.addon",
  "name": "Example Add-on",
  "version": "1",
  "type": "content-resolver",
  "description": "An example ShineStream extension.",
  "publisher": {
    "name": "Example Publisher",
    "url": "https://example.com",
    "contact": "dev@example.com"
  },
  "license": "MIT",
  "homepage": "https://example.com",
  "host_site": ["https://example.com"],
  "capabilities": []
}
```

## Packaging and validation rules

1. Create a standard ZIP archive and give it the `.sspl` extension.
2. Place `manifest.json` at the archive root.
3. Use relative paths only. Absolute paths and parent-directory traversal are rejected.
4. Symbolic links are rejected.
5. Packages are limited to 1,024 entries and 128 MiB of uncompressed content.
6. Do not include credentials, private keys, build caches, or unnecessary source maps.

## Runtime status

The installer now recognizes `.sspl` archives, extracts ZIP contents with path-traversal and symlink protections, and preserves the package directory structure when installing. The current runtime still expects the existing WASM component entry point at `plugin.wasm`.

JavaScript execution, JS-to-WASM interoperability, explicit permission enforcement for new JavaScript APIs, and a developer SDK remain follow-up work. The package format is established, but those runtime features are not yet complete.
