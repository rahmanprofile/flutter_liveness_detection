import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_liveness_detection/flutter_liveness_detection.dart';
import 'package:flutter_liveness_detection/src/detection/liveness_detection.dart';

/// Highest-level facade class used by external modules or UI screens.
///
/// This class exposes a simple `start()` method for developers to
/// initiate liveness detection without needing to understand
/// internal processing layers.
class FlutterLivenessDetection extends LivenessDetection {
  /// Start the liveness detection sequence.
  ///
  /// Internally calls the [processing] method provided by
  /// [LivenessDetection].
  Future<XFile?> start({
    required BuildContext context,
    required List<Expression> expressions,
  }) {
    return processing(
      context: context,
      expressions: expressions,
    );
  }
}
