import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:dart_ping/dart_ping.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' hide ConnectionState;
import 'package:pingadinga/about_app_dialog.dart';
import 'package:pingadinga/add_device_button.dart';
import 'package:pingadinga/add_divider_button.dart';
import 'package:pingadinga/closing_dialog.dart';
import 'package:pingadinga/device_view_model.dart';
import 'package:pingadinga/divider.dart';
import 'package:pingadinga/generic_error_snackbar.dart';
import 'package:pingadinga/generic_info_snackbar.dart';
import 'package:pingadinga/get_uid.dart';
import 'package:pingadinga/hiccup.dart';
import 'package:pingadinga/live_device_stats.dart';
import 'package:pingadinga/mini_network_item.dart';
import 'package:pingadinga/mini_pinga_divider.dart';
import 'package:pingadinga/models/list_item_model.dart';
import 'package:pingadinga/models/project_file_model.dart';
import 'package:pingadinga/network_item.dart';
import 'package:pingadinga/network_state_chip.dart';
import 'package:pingadinga/no_devices_fallback.dart';
import 'package:pingadinga/show_alert_dialog.dart';
import 'package:window_manager/window_manager.dart';
import 'package:path/path.dart' as p;
import 'package:package_info_plus/package_info_plus.dart';

const String _kFileExtension = '.pingadinga';

final XTypeGroup _fileGroup = XTypeGroup(
  label: 'Pingadinga file',
  extensions: [_kFileExtension],
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await windowManager.ensureInitialized();

  runApp(const MyApp());
}

final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pinga Dinga',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> with WindowListener {
  Map<String, ListItemModel> _items = {};
  Map<String, StreamSubscription<DeviceViewModel>> _streamSubcriptions = {};
  Map<String, LiveDeviceStats> _stats = {};
  final AudioPlayer _dinger = AudioPlayer();
  String _filePath = '';
  PackageInfo? _packageInfo;
  bool _isInDashboardMode = false;
  bool _isInitializingPings = false;

  @override
  void initState() {
    _setupStreams();

    windowManager.addListener(this);
    _initWindowManager();

    _fetchPackageInfo();

    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final itemList = _items.values.toList();

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: Text(
          "Pinga Dinga",
          style: Theme.of(
            context,
          ).textTheme.titleLarge!.copyWith(fontFamily: 'ZenDots'),
        ),
        elevation: 10,
        actions: [
          ElevatedButton.icon(
            label: Text('Save'),
            icon: Icon(Icons.save),
            onPressed: _handleSaveButtonPressed,
          ),

          const SizedBox(width: 8),

          ElevatedButton.icon(
            label: Text('Save as'),
            icon: Icon(Icons.save_as),
            onPressed: _handleSaveAsButtonPressed,
          ),

          VerticalDivider(indent: 8, endIndent: 8, width: 24),

          ElevatedButton.icon(
            label: Text('Open'),
            icon: Icon(Icons.file_open),
            onPressed: _handleOpenButtonPressed,
          ),

          const SizedBox(width: 8),

          GestureDetector(onTap: _ding, child: Image.asset('assets/dinga.png')),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              children: [
                Tooltip(
                  message: 'Reset all connection statistics',
                  child: IconButton(
                    icon: Icon(Icons.restore),
                    onPressed: _handleResetAllStats,
                  ),
                ),

                Tooltip(
                  message: 'Start all Monitors',
                  child: IconButton(
                    icon:
                        _isInitializingPings
                            ? Icon(Icons.refresh)
                            : Icon(Icons.play_circle),
                    onPressed:
                        _isInitializingPings ? null : _handlePlayAllStreams,
                  ),
                ),

                Tooltip(
                  message: 'Pause all Monitors',
                  child: IconButton(
                    icon: Icon(Icons.pause_circle),
                    onPressed: _handlePauseAllStreams,
                  ),
                ),

                Spacer(),

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 12,
                  children: [
                    if (_filePath.isNotEmpty)
                      Text(
                        p.basenameWithoutExtension(_filePath),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),

                    Tooltip(
                      message: 'Toggle Dashboard mode',
                      child: IconButton(
                        icon: Icon(Icons.dashboard),
                        color: _isInDashboardMode ? Colors.green : null,
                        onPressed: _handleDashboardButtonPressed,
                      ),
                    ),

                    Tooltip(
                      message: 'Show application information',
                      child: IconButton(
                        onPressed: _handleAboutButtonPressed,
                        icon: Icon(Icons.code),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      body:
          _isInDashboardMode
              ? Wrap(
                direction: Axis.horizontal,
                children:
                    itemList.map((item) {
                      final stats = _stats[item.uid];
                      return switch (item) {
                        DeviceModel() => MiniNetworkItem(
                          device: item,
                          isPaused:
                              _streamSubcriptions.keys.contains(item.uid) ==
                              false,
                          latestPing: stats?.lastPing,
                          latestHiccup: stats?.latestHiccup,
                          connectionState:
                              stats?.connectionState ?? ConnectionState.unseen,
                        ),
                        DividerModel() => MiniPingaDivider(name: item.name),
                      };
                    }).toList(),
              )
              : itemList.isEmpty
              ? NoDevicesFallback(
                onAddDevicesButtonPressed: _handleAddDeviceButtonPressed,
                onOpenFileButtonPressed: _handleOpenButtonPressed,
              )
              : ReorderableListView.builder(
                footer: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AddDeviceButton(onPressed: _handleAddDeviceButtonPressed),
                    AddDividerButton(onPressed: _handleAddDividerButtonPressed),
                  ],
                ),
                buildDefaultDragHandles: false,
                itemCount: itemList.length,
                onReorderItem: _handleReorder,
                itemBuilder: (context, index) {
                  final item = itemList[index];
                  final stats = _stats[item.uid];

                  return switch (item) {
                    DeviceModel() => NetworkItem(
                      key: Key(item.uid),
                      index: index,
                      device: item,
                      latestPingData: stats?.lastPing,
                      connectionState:
                          stats?.connectionState ?? ConnectionState.unseen,
                      lastHiccup: stats?.latestHiccup,
                      onDelete: () => _handleRemoveDevice(item),
                      isPaused:
                          _streamSubcriptions.keys.contains(item.uid) == false,
                      onPauseStream: () => _handleDeviceStreamPause(item),
                      onStartStream: () => _handleDeviceStreamStart(item),
                      onChangeDeviceName:
                          (value) => _handleChangeDeviceName(item, value),
                      onChangeIpAddress:
                          (value) => _handleChangeIpAddress(item, value),
                      onResetLiveStatistics: () => _handleResetStats(item),
                    ),
                    DividerModel() => PingaDivider(
                      key: Key(item.uid),
                      index: index,
                      name: item.name,
                      description: item.description,
                      onNameChanged:
                          (newValue) =>
                              _handleDividerNameChanged(item.uid, newValue),
                      onDelete: () => _handleDividerDeleted(item.uid),
                    ),
                  };
                },
              ),
    );
  }

  void _handleDashboardButtonPressed() {
    setState(() {
      _isInDashboardMode = !_isInDashboardMode;
    });
  }

  void _handleAboutButtonPressed() {
    if (_packageInfo != null) {
      showDialog(
        context: context,
        builder: (context) => AboutAppDialog(packageInfo: _packageInfo!),
      );
    }
  }

  void _fetchPackageInfo() async {
    final info = await PackageInfo.fromPlatform();

    setState(() {
      _packageInfo = info;
    });
  }

  void _handleSaveButtonPressed() {
    _saveFile(saveAs: _filePath.isEmpty);
  }

  void _handleSaveAsButtonPressed() {
    _saveFile(saveAs: true);
  }

  void _handleOpenButtonPressed() async {
    _openFile();
  }

  void _openFile() async {
    if (_items.isNotEmpty) {
      // We have unsaved changes. Ask the user what they want to do.
      final dialogResult = await showAlertDialog(
        context: context,
        title: 'Save Changes',
        message: 'If you continue, any unsaved changes will be lost',
        affirmativeActionLabel: 'Continue',
        negativeActionLabel: 'Go back',
      );

      if (dialogResult == false) {
        return;
      }
    }

    final targetFile = await openFile(
      acceptedTypeGroups: [_fileGroup],
      confirmButtonText: 'Open',
      initialDirectory: _filePath.isEmpty ? null : p.dirname(_filePath),
    );

    if (targetFile == null || targetFile.path.isEmpty) {
      return;
    }

    try {
      final fileContents = await File(targetFile.path).readAsString();

      final validationResult = ProjectFileModel.validate(fileContents);

      if (validationResult.valid == false) {
        if (mounted == true) {
          ScaffoldMessenger.of(_scaffoldKey.currentContext!).showSnackBar(
            genericErrorSnackbar(
              context: context,
              message: validationResult.error,
            ),
          );
        }

        return;
      }

      final projectFileContents = ProjectFileModel.fromJson(fileContents);

      // Cancel existing Stream.
      await _cancelAllSubscriptions();

      setState(() {
        _stats = {};
        _items = Map<String, ListItemModel>.fromEntries(
          projectFileContents.listItems.map(
            (device) => MapEntry(device.uid, device),
          ),
        );
        _filePath = targetFile.path;
      });

      // Success, inform the user.
      if (_scaffoldKey.currentContext != null &&
          _scaffoldKey.currentContext!.mounted) {
        ScaffoldMessenger.of(_scaffoldKey.currentContext!).showSnackBar(
          genericInfoSnackbar(
            context: _scaffoldKey.currentContext!,
            message: '${p.basename(targetFile.path)} loaded.',
          ),
        );
      }
    } catch (e) {
      if (_scaffoldKey.currentContext != null &&
          _scaffoldKey.currentContext!.mounted) {
        ScaffoldMessenger.of(_scaffoldKey.currentContext!).showSnackBar(
          genericErrorSnackbar(
            context: _scaffoldKey.currentContext!,
            message: 'An error occurred: $e',
          ),
        );
      }

      rethrow;
    }
  }

  void _saveFile({required bool saveAs}) async {
    final saveLocation =
        saveAs
            ? await getSaveLocation(
              acceptedTypeGroups: [_fileGroup],
              confirmButtonText: 'Save',
              suggestedName: 'Config$_kFileExtension',
              initialDirectory: _filePath.isEmpty ? null : p.dirname(_filePath),
            )
            : FileSaveLocation(_filePath);

    if (saveLocation == null) {
      return;
    }

    final targetPath = saveLocation.path;

    // If we are Saving As, guard against accidental overwriting of an existing file.
    if (await File(targetPath).exists() && saveAs && mounted) {
      final dialogResult = await showAlertDialog(
        context: context,
        title: 'Overwrite File',
        message: 'Are you sure you want to overwrite ${p.basename(targetPath)}',
      );

      if (dialogResult == false) {
        return;
      }
    }

    try {
      // Write the project contents to File.
      final writeResult = await File(targetPath).writeAsString(
        ProjectFileModel(listItems: _items.values.toList()).toJson(),
      );

      // Success, inform the user.
      if (_scaffoldKey.currentContext != null &&
          _scaffoldKey.currentContext!.mounted) {
        ScaffoldMessenger.of(_scaffoldKey.currentContext!).showSnackBar(
          genericInfoSnackbar(
            context: _scaffoldKey.currentContext!,
            message: 'File saved',
          ),
        );
      }

      setState(() {
        _filePath = writeResult.path;
      });
    } catch (e) {
      // Something has gone wrong. Inform the user.
      if (_scaffoldKey.currentContext != null &&
          _scaffoldKey.currentContext!.mounted) {
        ScaffoldMessenger.of(_scaffoldKey.currentContext!).showSnackBar(
          genericErrorSnackbar(
            context: _scaffoldKey.currentContext!,
            message: 'An error occurred: $e',
          ),
        );
      }

      rethrow;
    }
  }

  void _handleResetAllStats() {
    setState(() {
      _stats = {};
    });
  }

  void _handleResetStats(DeviceModel device) {
    setState(() {
      _stats = Map<String, LiveDeviceStats>.from(_stats)
        ..update(device.uid, (existing) => LiveDeviceStats.none());
    });
  }

  void _ding() async {
    _dinger.play(AssetSource('ding.wav'));
  }

  void _handleReorder(int oldIndex, int newIndex) {
    final items = _items.values.toList();

    final item = items.removeAt(oldIndex);
    items.insert(newIndex, item);

    setState(() {
      _items = Map<String, ListItemModel>.fromEntries(
        items.map((item) => MapEntry(item.uid, item)),
      );
    });
  }

  void _handleChangeDeviceName(DeviceModel device, String newValue) {
    setState(() {
      _items = Map<String, ListItemModel>.from(_items)..update(
        device.uid,
        (existing) =>
            existing is DeviceModel
                ? existing.copyWith(name: newValue.trim())
                : existing,
      );
    });
  }

  void _handleChangeIpAddress(DeviceModel device, String ipAddress) {
    if (_streamSubcriptions.containsKey(device.uid)) {
      // Don't try and change an IP Address while a device is actively pinging.
      return;
    }

    final trimedAddress = ipAddress.trim();

    try {
      InternetAddress(trimedAddress);
    } on ArgumentError catch (_) {
      ScaffoldMessenger.of(_scaffoldKey.currentContext!).showSnackBar(
        genericErrorSnackbar(context: context, message: 'Invalid IP Address.'),
      );

      return;
    }

    // If we have reached here then the address is valid.
    final updatedDevice = device.copyWith(ipAddress: trimedAddress);
    setState(() {
      _items = Map<String, ListItemModel>.from(_items)
        ..update(device.uid, (_) => updatedDevice);
    });

    // Don't need to update or start the stream yet. That will happen when the user Unpauses the Stream.
  }

  void _handlePlayAllStreams() async {
    final allDeviceIds =
        _items.values
            .whereType<DeviceModel>()
            .map((device) => device.uid)
            .toSet();

    final pausedDeviceIds = allDeviceIds.difference(
      _streamSubcriptions.keys.toSet(),
    );

    if (pausedDeviceIds.isEmpty) {
      // Everything is already playing.
      return;
    }

    final startDelay =
        pausedDeviceIds.length <= 10
            ? Duration.zero
            : Duration(milliseconds: 10);

    if (startDelay != Duration.zero) {
      setState(() {
        _isInitializingPings = true;
      });
    }

    for (final deviceId in pausedDeviceIds) {
      final device = _items[deviceId];

      if (device == null || device is! DeviceModel) {
        continue;
      }

      if (startDelay != Duration.zero) {
        await Future.delayed(startDelay, () {});
      }

      if (_streamSubcriptions.containsKey(device.uid) == false) {
        _streamSubcriptions[device.uid] = _startAndSubscribeToPing(device);
      }
    }

    setState(() {
      _isInitializingPings = false;
    });
  }

  void _handlePauseAllStreams() async {
    final stopRequests = _streamSubcriptions.values.map((sub) => sub.cancel());

    await Future.wait(stopRequests);

    _streamSubcriptions = {};

    setState(() {});
  }

  void _handleDeviceStreamPause(DeviceModel device) async {
    final subscription = _streamSubcriptions.remove(device.uid);

    await subscription?.cancel();

    setState(() {});
  }

  void _handleDeviceStreamStart(DeviceModel device) async {
    if (_streamSubcriptions.containsKey(device.uid)) {
      final sub = _streamSubcriptions.remove(device.uid);
      await sub!.cancel();
    }

    _streamSubcriptions[device.uid] = _startAndSubscribeToPing(device);
  }

  void _handleRemoveDevice(DeviceModel device) async {
    final result = await showAlertDialog(
      context: context,
      title: 'Remove device',
      message: 'Are you sure you want to remove ${device.name}?',
      affirmativeActionLabel: 'Remove',
      negativeActionLabel: 'Cancel',
    );

    if (result == true) {
      await _streamSubcriptions[device.uid]?.cancel();
      _streamSubcriptions.remove(device.uid);

      setState(() {
        _stats = Map<String, LiveDeviceStats>.from(_stats)..remove(device.uid);
        _items = Map<String, ListItemModel>.from(_items)..remove(device.uid);
      });
    }
  }

  void _handleAddDeviceButtonPressed() {
    final newDevice = DeviceModel(uid: getUid(), ipAddress: '', name: '');

    setState(() {
      _items = Map<String, ListItemModel>.from(_items)
        ..addAll({newDevice.uid: newDevice});
    });
  }

  void _handleAddDividerButtonPressed() {
    final newDivider = DividerModel(
      uid: getUid(),
      name: 'Divider',
      description: '',
    );

    setState(() {
      _items = Map<String, ListItemModel>.from(_items)
        ..addAll({newDivider.uid: newDivider});
    });
  }

  void _setupStreams() {
    _streamSubcriptions =
        Map<String, StreamSubscription<DeviceViewModel>>.fromEntries(
          _items.values.whereType<DeviceModel>().map((device) {
            final deviceId = device.uid;
            return MapEntry(deviceId, _startAndSubscribeToPing(device));
          }),
        );
  }

  StreamSubscription<DeviceViewModel> _startAndSubscribeToPing(
    DeviceModel device,
  ) {
    return Ping(device.ipAddress).stream
        .map((ping) => DeviceViewModel(device: device, ping: ping))
        .listen(_handleStreamData);
  }

  void _handleStreamData(DeviceViewModel vm) {
    setState(() {
      _stats = Map<String, LiveDeviceStats>.from(_stats)..update(
        vm.device.uid,
        (existing) => _resolveConnectionStats(existing, vm.ping),
        ifAbsent:
            () => _resolveConnectionStats(LiveDeviceStats.none(), vm.ping),
      );
    });
  }

  LiveDeviceStats _resolveConnectionStats(
    LiveDeviceStats existing,
    PingEvent ping,
  ) {
    final lastConnectionState = existing.connectionState;

    return switch (ping) {
      // Good Response. Compare this ping with the last known connection state.
      PingResponse() => switch (lastConnectionState) {
        // First time seeing the device. Welcome to the party.
        ConnectionState.unseen || ConnectionState.unknown => LiveDeviceStats(
          connectionState: ConnectionState.connected,
          lastPing: ping,
          latestHiccup: null,
        ),

        // Device was discconected.
        ConnectionState.disconnected => existing.copyWith(
          connectionState: ConnectionState.reconnected,
          lastPing: ping,
          latestHiccup: existing.latestHiccup?.copyWith(
            endTimestamp: DateTime.now(),
          ),
        ),

        // Device is just doin it's thang.
        ConnectionState.reconnected ||
        ConnectionState.connected => existing.copyWith(lastPing: ping),
      },
      PingError() => switch (lastConnectionState) {
        // Never seen the device before. So don't push any big red buttons yet.
        ConnectionState.unseen || ConnectionState.unknown => LiveDeviceStats(
          connectionState: ConnectionState.unseen,
          lastPing: ping,
          latestHiccup: null,
        ),
        // Device was previously connected. Flag it as discconected and record the timestamp.
        ConnectionState.connected ||
        ConnectionState.reconnected => LiveDeviceStats(
          connectionState: ConnectionState.disconnected,
          lastPing: ping,
          latestHiccup: Hiccup(
            startTimestamp: DateTime.now(),
            missedPings: 1,
            endTimestamp: null,
          ),
        ),
        // Device was previously already discconected. So continue as normal with its discconected state.
        ConnectionState.disconnected => LiveDeviceStats(
          connectionState: ConnectionState.disconnected,
          lastPing: ping,
          latestHiccup: existing.latestHiccup?.withMissedPing(),
        ),
      },
      PingSummary() => LiveDeviceStats(
        connectionState: ConnectionState.unknown,
        lastPing: ping,
        latestHiccup: existing.latestHiccup,
      ),
    };
  }

  void _initWindowManager() async {
    if (kDebugMode == false) {
      if (Platform.isMacOS) {
        // Only do this on MacOS for now. On Windows it locks the app up with a White screen until you interact with the Window size.
        await windowManager.maximize();
      }
    }
    await windowManager.setPreventClose(true);
  }

  @override
  void onWindowClose() async {
    final dialogResult = await showAlertDialog(
      context: context,
      title: 'Quit Pinga Dinga?',
      message:
          'Any unsaved changes will be lost, are you sure you want to quit?',
      affirmativeActionLabel: 'Quit',
      negativeActionLabel: 'Go back',
    );

    if (dialogResult == null || dialogResult == false) {
      return;
    }

    final shutdownProccesses = [
      _cancelAllSubscriptions(),
      if (mounted)
        showDialog(context: context, builder: (context) => ClosingDialog()),
    ];

    await Future.wait(shutdownProccesses);

    await windowManager.setPreventClose(false);
    windowManager.close();
    windowManager.destroy();

    if (Platform.isMacOS) {
      // Ensure the process is completly down.
      exit(0);
    }
  }

  Future<void> _cancelAllSubscriptions() async {
    final cancels =
        _streamSubcriptions.values.map((sub) => sub.cancel()).toList();
    await Future.wait(cancels);
    _streamSubcriptions = {};
  }

  void _handleDividerNameChanged(String uid, String newValue) {
    final divider = _items[uid];

    if (divider == null) {
      return;
    }

    if (divider is! DividerModel) {
      return;
    }

    setState(() {
      _items = Map<String, ListItemModel>.from(_items)
        ..update(uid, (_) => divider.copyWith(name: newValue.trim()));
    });
  }

  void _handleDividerDeleted(String uid) {
    setState(() {
      _items = Map<String, ListItemModel>.from(_items)..remove(uid);
    });
  }

  @override
  void dispose() {
    _cancelAllSubscriptions();

    windowManager.removeListener(this);

    super.dispose();
  }
}
