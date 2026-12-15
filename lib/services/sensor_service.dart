import 'package:flutter/foundation.dart' show kIsWeb;

import '../models/sensor_reading.dart';
import 'ble_sensor_service.dart';
import 'esp32_sensor_service.dart';
import 'sensor_config.dart';
import 'simulated_sensor_service.dart';
import 'test_inputs.dart';

/// Transport-agnostic source of heart-rate readings. Both the Wi-Fi
/// ([Esp32SensorService]) and Bluetooth ([BleSensorService]) backends implement
/// this, so the rest of the app (live session, baseline, device checks) only
/// ever depends on [fetchReading] and never on the transport.
///
/// The contract is pull-based on purpose: BLE is push/notify under the hood, but
/// [BleSensorService] caches the latest notification and hands it back here, so
/// every existing 1-second polling loop keeps working without changes.
abstract class SensorService {
  Future<RawSensorReading> fetchReading();
}

/// Returns the sensor backend for the transport the user picked in Settings
/// ([SensorConfig.transport]).
///
/// Wi-Fi is created fresh per call (it's stateless request/response). BLE is a
/// long-lived connection, so the shared singleton is returned — never a new
/// scan/connect per reading.
SensorService createSensorService({Duration? timeout, String? baseUrl}) {
  final scripted = ScriptedSensorService.fromDefine; // test builds only (#11)
  if (scripted != null) return scripted;
  // An https page can't reach the ESP32's http hotspot: the website uses
  // Web Bluetooth, whatever this browser's saved transport says.
  if (kIsWeb) return BleSensorService.instance;
  switch (sensorConfig.transport) {
    case SensorTransport.ble:
      return BleSensorService.instance;
    case SensorTransport.simulated:
      return SimulatedSensorService.instance;
    case SensorTransport.wifi:
      return Esp32SensorService(
        baseUrl: baseUrl,
        timeout: timeout ?? const Duration(seconds: 2),
      );
  }
}
