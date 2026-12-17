import 'dart:convert';
import 'dart:io';

import 'package:Bloomee/plugins/blocs/plugin/plugin_bloc.dart';
import 'package:Bloomee/plugins/blocs/plugin/plugin_event.dart';
import 'package:Bloomee/plugins/blocs/plugin/plugin_state.dart';
import 'package:Bloomee/screens/widgets/snackbar.dart';
import 'package:Bloomee/core/theme/app_theme.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A separate workbench for importing and exercising plugin packages stored
/// on the device. The remote catalogue remains in PluginRepositoryView.
class LocalAddonsScreen extends StatelessWidget {
  const LocalAddonsScreen({super.key});

  Future<void> _runPythonAddon(BuildContext context, String pluginId) async {
    final controller = TextEditingController(
      text: '{"command":"ping","payload":{}}',
    );
    try {
      final requestText = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Send Python test request'),
          content: TextField(
            controller: controller,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'JSON request',
              hintText: '{"command":"ping"}',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Run'),
            ),
          ],
        ),
      );
      if (requestText == null || !context.mounted) return;

      final decoded = jsonDecode(requestText);
      if (decoded is! Map) {
        throw const FormatException('The request must be a JSON object.');
      }
      final response = await context.read<PluginBloc>().runPythonAddon(
            pluginId: pluginId,
            request: Map<String, dynamic>.from(decoded),
          );
      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Python add-on response'),
          content: SingleChildScrollView(
            child: SelectableText(
              const JsonEncoder.withIndent('  ').convert(response),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (context.mounted) {
        SnackbarService.showMessage('Python test failed: $error');
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _importAddon(BuildContext context) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['sspl'],
        dialogTitle: 'Import a local ShineStream add-on',
      );
      if (picked == null || picked.files.isEmpty) return;

      final path = picked.files.single.path;
      if (path == null || path.isEmpty) {
        SnackbarService.showMessage('The selected file could not be accessed.');
        return;
      }

      if (!context.mounted) return;
      context.read<PluginBloc>().add(
            InstallPlugin(packedFilePath: path, shouldLoad: false),
          );
      SnackbarService.showMessage('Importing local add-on…', loading: true);
    } catch (error) {
      SnackbarService.showMessage('Could not import add-on: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PluginBloc, PluginState>(
      listenWhen: (previous, current) =>
          previous.error != current.error ||
          previous.successMessage != current.successMessage,
      listener: (context, state) {
        if (state.error != null) {
          SnackbarService.showMessage(state.error!);
        } else if (state.successMessage != null) {
          SnackbarService.showMessage(state.successMessage!);
        }
      },
      builder: (context, state) {
        final plugins = state.availablePlugins;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Default_Theme.accentColor2.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Default_Theme.accentColor2.withValues(alpha: .28),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.science_rounded,
                                  color: Default_Theme.accentColor2),
                              SizedBox(width: 10),
                              Text(
                                'Local add-on test bench',
                                style: TextStyle(
                                  color: Default_Theme.primaryColor1,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Import a .sspl package from your device, then enable it below to test it. This workspace is separate from the remote add-on catalogue.',
                            style: TextStyle(
                              color: Default_Theme.primaryColor1
                                  .withValues(alpha: .72),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: state.hasActiveOperations
                                ? null
                                : () => _importAddon(context),
                            icon: const Icon(Icons.file_open_rounded),
                            label: const Text('Import local .sspl file'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Installed add-ons',
                          style: TextStyle(
                            color: Default_Theme.primaryColor1,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh add-ons',
                        onPressed: () => context
                            .read<PluginBloc>()
                            .add(const RefreshPlugins()),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: !state.isInitialized
                      ? const Center(child: CircularProgressIndicator())
                      : plugins.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.extension_off_rounded,
                                        size: 44,
                                        color: Default_Theme.primaryColor1
                                            .withValues(alpha: .35)),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'No add-ons installed yet',
                                      style: TextStyle(
                                        color: Default_Theme.primaryColor1,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Import a local .sspl file to start testing.',
                                      style: TextStyle(
                                        color: Default_Theme.primaryColor1
                                            .withValues(alpha: .6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                              itemCount: plugins.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final plugin = plugins[index];
                                final manifest = plugin.manifest;
                                final loaded =
                                    state.isPluginLoaded(manifest.id);
                                final operation =
                                    state.operationFor(manifest.id);
                                final busy = operation != null;
                                final isPython = File(
                                  '${plugin.pluginPath}/plugin.py',
                                ).existsSync();

                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Default_Theme.primaryColor1
                                        .withValues(alpha: .045),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Default_Theme.primaryColor1
                                          .withValues(alpha: .08),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: Default_Theme.accentColor2
                                              .withValues(alpha: .12),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Icon(
                                            Icons.extension_rounded,
                                            color: Default_Theme.accentColor2),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              manifest.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Default_Theme
                                                    .primaryColor1,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${manifest.id} • v${manifest.version}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Default_Theme
                                                    .primaryColor1
                                                    .withValues(alpha: .58),
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      busy
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2),
                                            )
                                          : Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (isPython && loaded)
                                                  TextButton(
                                                    onPressed: () => _runPythonAddon(
                                                      context,
                                                      manifest.id,
                                                    ),
                                                    child: const Text('Run'),
                                                  ),
                                                OutlinedButton(
                                                  onPressed: () async {
                                                    final bloc = context.read<PluginBloc>();
                                                    if (loaded) {
                                                      bloc.add(UnloadPlugin(
                                                        pluginId: manifest.id,
                                                        pluginType: plugin.pluginType,
                                                      ));
                                                    } else {
                                                      var approved = false;
                                                      if (isPython) {
                                                        approved = await showDialog<bool>(
                                                              context: context,
                                                              builder: (dialogContext) => AlertDialog(
                                                                title: const Text('Run Python add-on?'),
                                                                content: const Text(
                                                                  'Python add-ons run native code with ShineStream’s app permissions. They are not isolated like WebAssembly add-ons. Only continue if you trust the publisher and have reviewed the code.',
                                                                ),
                                                                actions: [
                                                                  TextButton(
                                                                    onPressed: () => Navigator.pop(dialogContext, false),
                                                                    child: const Text('Cancel'),
                                                                  ),
                                                                  FilledButton(
                                                                    onPressed: () => Navigator.pop(dialogContext, true),
                                                                    child: const Text('I trust this add-on'),
                                                                  ),
                                                                ],
                                                              ),
                                                            ) ??
                                                            false;
                                                      }
                                                      if (!context.mounted) return;
                                                      if (!isPython || approved) {
                                                        bloc.add(LoadPlugin(
                                                          pluginId: manifest.id,
                                                          pluginType: plugin.pluginType,
                                                          allowPythonExecution: isPython && approved,
                                                        ));
                                                      }
                                                    }
                                                  },
                                                  child: Text(loaded ? 'Stop test' : 'Test'),
                                                ),
                                              ],
                                            ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
