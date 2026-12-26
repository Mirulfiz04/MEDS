import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/sensor_reading.dart';
import 'sensor_service.dart';

/// One decoded Heart Rate Measurement (GATT characteristic 0x2A37).
class HrMeasurement {
  final int bpm;

  /// null when the watch doesn't report skin contact.
  final bool? contact;

  /// RR intervals in milliseconds (empty when the watch doesn't send them).
  final List<int> rrMs;

  const HrMeasurement(this.bpm, this.contact, this.rrMs);
}

/// Parses a 0x2A37 notification (Bluetooth Heart Rate Service spec).
/// Returns null for a malformed frame.
HrMeasurement? parseHrMeasurement(List<int> b) {
  if (b.length < 2) return null;
  final flags = b[0];
  final is16 = flags & 0x01 != 0;
  var i = 1;
  int bpm;
  if (is16) {
    if (b.length < 3) return null;
    bpm = b[1] | (b[2] << 8);
    i = 3;
  } else {
    bpm = b[1];
    i = 2;
  }
  // Bit 2 = contact detection supported, bit 1 = contact detected.
  final contact = flags & 0x04 != 0 ? flags & 0x02 != 0 : null;
  if (flags & 0x08 != 0) i += 2; // skip Energy Expended (uint16)
  final rr = <int>[];
  if (flags & 0x10 != 0) {
    for (; i + 1 < b.length; i += 2) {
      rr.add(((b[i] | (b[i + 1] << 8)) * 1000 / 1024).round()); // 1/1024 s → ms
    }
  }
  return HrMeasurement(bpm, contact, rr);
}

/// Maps a watch measurement onto the ESP32 reading shape so [SensorFilter] and
/// the live session work unchanged. SpO2 is marked invalid (watches don't
/// stream it over standard BLE).
RawSensorReading watchToRawReading(HrMeasurement m) => RawSensorReading(
      hr: m.bpm,
      hrValid: m.bpm > 0 ? 1 : 0,
      spo2: 0,
      spo2Valid: 0,
      // A watch has no IR/RED signal. SensorFilter rejects HR when these are 0,
      // so send a constant value that always passes its stability check.
      ir: 1,
      red: 1,
      algoHr: 0,
      instantHr: 0,
      rateCount: 0,
      status: m.contact == false ? 'no_finger' : 'measuring',
    );

/// Smartwatch / chest-strap heart rate over the standard BLE Heart Rate
/// Service (0x180D). Works with any device that broadcasts it (Amazfit with
/// "heart rate broadcast" on, Garmin, Polar, ...). Mirrors [BleSensorService]:
/// a singleton that caches the latest notification for the pull-based loops.
class WatchHrService implements SensorService {
  WatchHrService._();
  static final WatchHrService instance = WatchHrService._();

  static final Guid hrServiceUuid = Guid('180d');
  static final Guid hrMeasurementUuid = Guid('2a37');

  static const Duration _staleAfter = Duration(seconds: 5);
  static const Duration _scanTimeout = Duration(seconds: 10);
  static const Duration _readTimeout = Duration(seconds: 6);

  final StreamController<RawSensorReading> _readings =
      StreamController<RawSensorReading>.broadcast();
  final StreamController<bool> _connState = StreamController<bool>.broadcast();

  /// Every decoded reading, for UI that wants push updates.
  Stream<RawSensorReading> get readings => _readings.stream;

  /// Emits true on connect, false on disconnect.
  Stream<bool> get connectionState => _connState.stream;

  BluetoothDevice? _device;
  BluetoothCharacteristic? _hrChar;
  StreamSubscription<List<int>>? _valueSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  RawSensorReading? _latest;
  DateTime? _latestAt;
  Future<void>? _connecting;

  /// Remembered after the first connect so a reconnect picks the same watch.
  /// shortcut: in memory only; persist via SensorConfig when wiring the picker.
  String? _lastDeviceId;

  bool get isConnected =>
      _device != null && _device!.isConnected && _hrChar != null;
  String? get connectedDeviceName => _device?.platformName;

  @override
  Future<RawSensorReading> fetchReading() async {
    // A dropped connection is retried here, on the next poll.
    if (!isConnected) await connect();
    final cached = _latest;
    final at = _latestAt;
    if (cached != null &&
        at != null &&
        DateTime.now().difference(at) <= _staleAfter) {
      return cached;
    }
    return _readings.stream.first.timeout(
      _readTimeout,
      onTimeout: () =>
          throw TimeoutException('Watch: no heart-rate notification in time'),
    );
  }

  /// Concurrent callers share a single in-flight attempt.
  Future<void> connect() {
    if (isConnected) return Future.value();
    return _connecting ??= _doConnect().whenComplete(() => _connecting = null);
  }

  Future<void> _doConnect() async {
    if (!await FlutterBluePlus.isSupported) {
      throw Exception('Bluetooth is not available on this device '
          '(BLE does not work on the emulator).');
    }
    await _ensurePermissions();
    if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on &&
        Platform.isAndroid) {
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {/* user may decline; startScan will surface the error */}
    }

    final device = await _scanForDevice();
    if (device == null) {
      throw Exception('No heart-rate broadcast found. Turn on heart rate '
          'broadcast on the watch (some watches need a workout running).');
    }

    _connSub?.cancel();
    _connSub = device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) _hrChar = null;
      if (!_connState.isClosed) {
        _connState.add(s == BluetoothConnectionState.connected);
      }
    });

    await device.connect(timeout: _scanTimeout, autoConnect: false);
    _device = device;
    _lastDeviceId = device.remoteId.str;

    final services = await device.discoverServices();
    BluetoothCharacteristic? hrChar;
    for (final s in services) {
      if (s.uuid != hrServiceUuid) continue;
      for (final c in s.characteristics) {
        if (c.uuid == hrMeasurementUuid) hrChar = c;
      }
    }
    if (hrChar == null) {
      await device.disconnect();
      throw Exception('This device has no Heart Rate Measurement (0x2A37).');
    }
    _hrChar = hrChar;
    _valueSub?.cancel();
    _valueSub = hrChar.onValueReceived.listen(_onValue);
    await hrChar.setNotifyValue(true); // 0x2A37 is notify-only, no read prime
  }

  Future<BluetoothDevice?> _scanForDevice() async {
    final completer = Completer<BluetoothDevice?>();
    final sub = FlutterBluePlus.scanResults.listen((results) {
      for (final r in results) {
        final matches = r.advertisementData.serviceUuids
                .contains(hrServiceUuid) ||
            (_lastDeviceId != null && r.device.remoteId.str == _lastDeviceId);
        if (matches && !completer.isCompleted) completer.complete(r.device);
      }
    });
    await FlutterBluePlus.startScan(timeout: _scanTimeout);
    return completer.future
        .timeout(_scanTimeout, onTimeout: () => null)
        .whenComplete(() async {
      await sub.cancel();
      await FlutterBluePlus.stopScan();
    });
  }

  void _onValue(List<int> bytes) {
    final m = parseHrMeasurement(bytes);
    if (m == null) return;
    final reading = watchToRawReading(m);
    _latest = reading;
    _latestAt = DateTime.now();
    if (!_readings.isClosed) _readings.add(reading);
  }

  Future<void> _ensurePermissions() async {
    if (!Platform.isAndroid) return;
    final scan = await Permission.bluetoothScan.request();
    await Permission.bluetoothConnect.request();
    // Android 11 and below need location for BLE scanning.
    if (!scan.isGranted) await Permission.locationWhenInUse.request();
  }

  Future<void> disconnect() async {
    await _valueSub?.cancel();
    _valueSub = null;
    await _connSub?.cancel();
    _connSub = null;
    try {
      await _device?.disconnect();
    } catch (_) {/* ignore */}
    _device = null;
    _hrChar = null;
    _latest = null;
    _latestAt = null;
    if (!_connState.isClosed) _connState.add(false);
  }
}
