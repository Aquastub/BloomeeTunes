# SSPL JavaScript and WebAssembly Runtime Contract

This document defines the planned runtime boundary for ShineStream Plugin Packages. It is a contract for implementation; it does not claim that the JavaScript host API is already available.

## Runtime roles

- `plugin.js` is the add-on entry point and coordinates feature behavior.
- `plugin.wasm` contains portable WebAssembly functionality. The existing component runtime remains responsible for loading the WASM component.
- `plugin.wit` describes the component interface.
- `manifest.json` declares the add-on identity, supported plugin type, host sites, and requested capabilities.

The intended JavaScript engine is Boa, embedded in the Rust plugin system. Boa is a Rust-native ECMAScript engine; it does not require Node.js or a browser runtime. The project must pin and test a Boa release against every supported Android and desktop target before enabling third-party script execution.

## JavaScript entry point

The first API revision uses a global registration object rather than relying on browser globals or Node.js modules:

```js
globalThis.ShineStreamPlugin = {
  apiVersion: 1,

  activate(api) {
    api.log.info("Example add-on activated");
  },

  handle(request, api) {
    // Return a JSON-compatible result for a supported request,
    // or null when this add-on does not handle it.
    return null;
  },

  deactivate(api) {
    api.log.info("Example add-on deactivated");
  }
};
```

The runtime must reject scripts that do not register an object with the expected API version and callable lifecycle methods. The exact supported request and response schemas will be versioned alongside the existing typed plugin commands.

## JavaScript-to-WASM boundary

JavaScript must not directly access raw WASM memory or runtime internals. It will call a host-provided, typed bridge that:
- validates the requested exported operation against `plugin.wit`;
- serializes inputs and outputs using a documented data format;
- enforces payload-size and execution limits;
- converts WASM traps into structured plugin errors.

WASM modules must not receive unrestricted access to the app process.

## Host API and permissions

The JavaScript global environment is not a browser or Node.js environment. The runtime must not expose `window`, `document`, Node globals, process execution, arbitrary filesystem access, or unrestricted sockets.

Host APIs are capability-based:
- logging is available by default;
- plugin storage is namespaced by plugin ID;
- network access is limited to declared and user-approved host domains;
- any future platform integration requires an explicit capability and a user-visible permission.

A plugin must not be able to expand its own permissions at runtime.

## Isolation requirements before enabling third-party execution

- Run plugin code away from the UI thread.
- Apply bounded execution time, memory, recursion, and message sizes.
- Do not expose app secrets, authentication tokens, or unrelated plugin storage.
- Treat all plugin output as untrusted input and validate it before mapping to typed app models.
- Terminate or disable a plugin that repeatedly exceeds limits or crashes.
- Keep JavaScript and WASM execution errors isolated to the individual plugin.

## Implementation status

The current SSPL installer validates the package structure and installs the JavaScript and WASM files. The current plugin execution path still loads the existing WASM component directly. The Boa runtime, lifecycle invocation, host APIs, JS-to-WASM bridge, and permission enforcement are not yet implemented. They must be added and tested before the app executes third-party `plugin.js` files.
