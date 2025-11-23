import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_liveness_detection/flutter_liveness_detection.dart';
import 'face_liveness_processing.dart';

/// Base class responsible for handling the common
/// facial liveness detection initialization flow.
abstract class Detection {
  /// Initializes the detection process.
  ///
  /// Validates the provided [expressions], and then navigates to
  /// the [FaceLivenessProcessing] screen which performs the
  /// actual liveness detection.
  ///
  /// Returns:
  /// - An [XFile] containing the captured selfie if detection succeeds.
  /// - `null` if user cancels or detection fails.
  Future<XFile?> initializeDetection({
    required BuildContext context,
    required List<Expression> expressions,
  }) async {
    // Validate required expressions list
    if (expressions.isEmpty) {
      const errorMessage =
          "Invalid expression list: At least 1 expression is required.";

      debugPrint("❗ $errorMessage");
      throw Exception(errorMessage);
    }

    debugPrint(
      "🔍 Starting liveness detection with "
          "${expressions.length} expression(s)...",
    );

    // Navigate to detection flow
    return await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FaceLivenessProcessing(expression: expressions),
      ),
    );
  }
}
