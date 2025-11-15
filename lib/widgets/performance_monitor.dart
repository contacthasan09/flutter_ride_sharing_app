import 'package:firebase_performance/firebase_performance.dart';

class PerformanceMonitor {
  static final PerformanceMonitor _instance = PerformanceMonitor._internal();
  factory PerformanceMonitor() => _instance;
  PerformanceMonitor._internal();

  final Map<String, Trace> _activeTraces = {};

  // ✅ Start custom trace
  Future<void> startTrace(String name) async {
    try {
      final trace = FirebasePerformance.instance.newTrace(name);
      await trace.start();
      _activeTraces[name] = trace;
    } catch (e) {
      print('Error starting trace: $e');
    }
  }

  // ✅ Stop custom trace
  Future<void> stopTrace(String name) async {
    try {
      final trace = _activeTraces[name];
      if (trace != null) {
        await trace.stop();
        _activeTraces.remove(name);
      }
    } catch (e) {
      print('Error stopping trace: $e');
    }
  }

  // ✅ Record HTTP metric (updated API)
  Future<void> recordHttpMetric({
    required String url,
    required HttpMethod method,
    required int responseCode,
  }) async {
    try {
      final httpMetric =
          FirebasePerformance.instance.newHttpMetric(url, method);

      await httpMetric.start();

      // Record additional metadata
    //  httpMetric.responseCode = responseCode;
    httpMetric.httpResponseCode = responseCode;

      httpMetric.responseContentType = 'application/json';
      httpMetric.putAttribute('source', 'flutter_app');

      await httpMetric.stop();
    } catch (e) {
      print('Error recording HTTP metric: $e');
    }
  }
}
