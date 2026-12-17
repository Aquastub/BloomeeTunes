"""Cross-platform ShineStream Python add-on host.

A plugin exports handle_request(request: dict) and returns a JSON-serializable value.
"""
import hashlib
import importlib.util
import json
import os
import sys


def execute(plugin_directory: str, request_json: str) -> str:
    plugin_directory = os.path.realpath(plugin_directory)
    entry_point = os.path.join(plugin_directory, "plugin.py")
    if not os.path.isfile(entry_point):
        raise FileNotFoundError("plugin.py was not found")

    if plugin_directory not in sys.path:
        sys.path.insert(0, plugin_directory)

    request = json.loads(request_json)
    if not isinstance(request, dict):
        raise TypeError("The request must be a JSON object")

    module_name = "shinestream_addon_" + hashlib.sha256(
        plugin_directory.encode("utf-8")
    ).hexdigest()[:16]
    spec = importlib.util.spec_from_file_location(module_name, entry_point)
    if spec is None or spec.loader is None:
        raise ImportError("Unable to load plugin.py")

    module = importlib.util.module_from_spec(spec)
    sys.modules[module_name] = module
    spec.loader.exec_module(module)

    handler = getattr(module, "handle_request", None)
    if not callable(handler):
        raise AttributeError("plugin.py must define handle_request(request: dict)")

    response = handler(request)
    return json.dumps(response, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: shinestream_host.py PLUGIN_DIRECTORY")
    try:
        print(execute(sys.argv[1], sys.stdin.read()))
    except Exception as error:
        print(json.dumps({"error": str(error)}, ensure_ascii=False))
        raise SystemExit(1)
