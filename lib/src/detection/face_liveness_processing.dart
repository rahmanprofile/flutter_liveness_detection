
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_liveness_detection/src/detection/version.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../flutter_liveness_detection.dart';

class FaceLivenessProcessing extends StatefulWidget {
  final List<Expression> expression;

  const FaceLivenessProcessing({
    super.key,
    required this.expression,
  });

  @override
  State<FaceLivenessProcessing> createState() =>
      _FaceLivenessProcessingState();
}

class _FaceLivenessProcessingState extends State<FaceLivenessProcessing> {
  final FaceDetector faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      enableClassification: true,
      minFaceSize: 0.3,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  late final List<Expression> _expressions;

  CameraController? _cameraController;

  bool isCameraInitialized = false;
  bool _isShowingCounters = false;
  bool _isDetecting = false;
  bool _isCapturing = false;
  bool _waitingForNeutral = false;
  bool _isDisposed = false;

  int currentActionIndex = 0;

  DateTime? lastDetectionTime;

  double? smilingProbability;
  double? leftEyeOpenProbability;
  double? rightEyeOpenProbability;
  double? headEulerAngleY;

  Face? detectedFace;
  Size? imageSizeForPainter;
  InputImageRotation? rotationForPainter;

  String? _cameraError;

  CameraController get cameraController => _cameraController!;

  static const Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  @override
  void initState() {
    super.initState();

    _expressions = List<Expression>.of(widget.expression)..shuffle();

    if (_expressions.isNotEmpty) {
      unawaited(initializeCamera());
    }
  }

  Future<void> initializeCamera() async {
    try {
      if (!Platform.isAndroid && !Platform.isIOS) {
        throw UnsupportedError(
          'Face liveness detection supports Android and iOS only.',
        );
      }

      final cameras = await availableCameras();

      if (!mounted) return;

      if (cameras.isEmpty) {
        throw Exception('No camera available.');
      }

      final frontCameras = cameras
          .where(
            (camera) =>
        camera.lensDirection == CameraLensDirection.front,
      )
          .toList();

      final selectedCamera =
      frontCameras.isNotEmpty ? frontCameras.first : cameras.first;

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        fps: 20,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      _cameraController = controller;

      await controller.initialize();

      if (!mounted || _isDisposed) {
        await controller.dispose();
        return;
      }

      setState(() {
        isCameraInitialized = true;
      });

      await startFaceDetection();
    } catch (e, stack) {
      debugPrint('[CAMERA INITIALIZATION ERROR] $e');
      debugPrint('$stack');

      if (mounted) {
        setState(() {
          _cameraError = e.toString();
        });
      }
    }
  }

  Future<void> startFaceDetection() async {
    final controller = _cameraController;

    if (!mounted ||
        _isDisposed ||
        _isCapturing ||
        controller == null ||
        !controller.value.isInitialized ||
        controller.value.isStreamingImages) {
      return;
    }

    try {
      await controller.startImageStream(_processCameraImage);
    } catch (e, stack) {
      debugPrint('[IMAGE STREAM ERROR] $e');
      debugPrint('$stack');

      if (mounted) {
        setState(() {
          _cameraError = 'Unable to start camera image stream: $e';
        });
      }
    }
  }

  void _processCameraImage(CameraImage image) {
    if (_isDisposed || _isDetecting || _isCapturing || !mounted) {
      return;
    }

    final now = DateTime.now();

    if (lastDetectionTime != null &&
        now.difference(lastDetectionTime!) <
            const Duration(milliseconds: 300)) {
      return;
    }

    lastDetectionTime = now;
    _isDetecting = true;

    unawaited(detectFaces(image));
  }

  InputImageRotation? _getImageRotation() {
    final controller = _cameraController;

    if (controller == null) return null;

    final camera = controller.description;
    final sensorOrientation = camera.sensorOrientation;

    if (Platform.isIOS) {
      return InputImageRotationValue.fromRawValue(
        sensorOrientation,
      );
    }

    if (Platform.isAndroid) {
      var rotationCompensation =
      _orientations[controller.value.deviceOrientation];

      if (rotationCompensation == null) return null;

      if (camera.lensDirection == CameraLensDirection.front) {
        rotationCompensation =
            (sensorOrientation + rotationCompensation) % 360;
      } else {
        rotationCompensation =
            (sensorOrientation - rotationCompensation + 360) % 360;
      }

      return InputImageRotationValue.fromRawValue(
        rotationCompensation,
      );
    }

    return null;
  }

  InputImage? _inputImageFromCameraImage(
      CameraImage image,
      InputImageRotation rotation,
      ) {
    final format = InputImageFormatValue.fromRawValue(
      image.format.raw,
    );

    final expectedFormat = Platform.isAndroid
        ? InputImageFormat.nv21
        : InputImageFormat.bgra8888;

    if (format != expectedFormat) {
      debugPrint(
        '[IMAGE FORMAT ERROR] '
            'Expected: $expectedFormat, '
            'Received: $format, '
            'Raw: ${image.format.raw}',
      );
      return null;
    }

    if (image.planes.length != 1) {
      debugPrint(
        '[IMAGE PLANE ERROR] Expected one plane, '
            'received ${image.planes.length}.',
      );
      return null;
    }

    final plane = image.planes.first;

    if (plane.bytes.isEmpty) {
      debugPrint('[IMAGE ERROR] Camera returned empty bytes.');
      return null;
    }

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(
          image.width.toDouble(),
          image.height.toDouble(),
        ),
        rotation: rotation,
        format: format!,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> detectFaces(CameraImage image) async {
    try {
      final rotation = _getImageRotation();

      if (rotation == null) return;

      final inputImage = _inputImageFromCameraImage(
        image,
        rotation,
      );

      if (inputImage == null) return;

      final faces = await faceDetector.processImage(inputImage);

      if (!mounted || _isDisposed) return;

      if (faces.isEmpty) {
        setState(() {
          detectedFace = null;
          smilingProbability = null;
          leftEyeOpenProbability = null;
          rightEyeOpenProbability = null;
          headEulerAngleY = null;
        });

        return;
      }

      final face = faces.first;

      setState(() {
        smilingProbability = face.smilingProbability;
        leftEyeOpenProbability = face.leftEyeOpenProbability;
        rightEyeOpenProbability = face.rightEyeOpenProbability;
        headEulerAngleY = face.headEulerAngleY;

        detectedFace = face;

        imageSizeForPainter = Size(
          image.width.toDouble(),
          image.height.toDouble(),
        );

        rotationForPainter = rotation;
      });

      await checkChallenge(face);
    } catch (e, stack) {
      debugPrint('[FACE DETECTION ERROR] $e');
      debugPrint('$stack');
    } finally {
      _isDetecting = false;
    }
  }

  Future<void> checkChallenge(Face face) async {
    if (_isCapturing ||
        _expressions.isEmpty ||
        currentActionIndex >= _expressions.length) {
      return;
    }

    if (_waitingForNeutral) {
      if (isNeutralPosition(face)) {
        _waitingForNeutral = false;
      } else {
        return;
      }
    }

    final currentAction = _expressions[currentActionIndex];

    bool actionCompleted = false;

    switch (currentAction) {
      case Expression.smile:
        actionCompleted =
            face.smilingProbability != null &&
                face.smilingProbability! > 0.5;
        break;

      case Expression.eyeblink:
        actionCompleted =
            (face.leftEyeOpenProbability != null &&
                face.leftEyeOpenProbability! < 0.3) ||
                (face.rightEyeOpenProbability != null &&
                    face.rightEyeOpenProbability! < 0.3);
        break;

      case Expression.leftPose:
        actionCompleted =
            face.headEulerAngleY != null &&
                face.headEulerAngleY! > 10;
        break;

      case Expression.rightPose:
        actionCompleted =
            face.headEulerAngleY != null &&
                face.headEulerAngleY! < -10;
        break;
    }

    if (!actionCompleted) return;

    currentActionIndex++;

    if (currentActionIndex >= _expressions.length) {
      _isCapturing = true;

      if (mounted) {
        setState(() {});
      }

      await _captureSelfie();
    } else {
      _waitingForNeutral = true;

      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _captureSelfie() async {
    final controller = _cameraController;

    try {
      if (controller == null || !controller.value.isInitialized) {
        throw Exception('Camera is not initialized.');
      }

      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }

      final XFile selfie = await controller.takePicture();

      if (!mounted || _isDisposed) return;

      Navigator.of(context).pop(selfie);
    } catch (e, stack) {
      debugPrint('[SELFIE CAPTURE ERROR] $e');
      debugPrint('$stack');

      if (!mounted || _isDisposed) return;

      currentActionIndex = 0;
      _waitingForNeutral = true;
      _isCapturing = false;

      setState(() {});

      await startFaceDetection();
    }
  }

  bool isNeutralPosition(Face face) {
    return (face.smilingProbability == null ||
        face.smilingProbability! < 0.1) &&
        (face.leftEyeOpenProbability == null ||
            face.leftEyeOpenProbability! > 0.7) &&
        (face.rightEyeOpenProbability == null ||
            face.rightEyeOpenProbability! > 0.7) &&
        (face.headEulerAngleY == null ||
            (face.headEulerAngleY! > -10 &&
                face.headEulerAngleY! < 10));
  }

  String getActionDescription(Expression action) {
    switch (action) {
      case Expression.smile:
        return 'smile';

      case Expression.eyeblink:
        return 'blink';

      case Expression.leftPose:
        return 'look left';

      case Expression.rightPose:
        return 'look right';
    }
  }

  Future<void> _disposeCamera() async {
    final controller = _cameraController;

    if (controller == null) return;

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (e) {
      debugPrint('[CAMERA STREAM DISPOSE ERROR] $e');
    }

    try {
      await controller.dispose();
    } catch (e) {
      debugPrint('[CAMERA DISPOSE ERROR] $e');
    }
  }

  @override
  void dispose() {
    _isDisposed = true;

    unawaited(_disposeCamera());
    unawaited(faceDetector.close());

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_expressions.isEmpty) {
      return const Scaffold(
        body: Center(
          child: Text(
            'No facial expressions provided.',
            style: TextStyle(fontSize: 16),
          ),
        ),
      );
    }

    if (_cameraError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Camera Error:\n$_cameraError',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 15,
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: Scaffold(
        body: isCameraInitialized
            ? LayoutBuilder(
          builder: (context, constraints) {
            final widgetSize = Size(
              constraints.maxWidth,
              constraints.maxHeight,
            );

            final challengeFinished =
                currentActionIndex >= _expressions.length;

            return Stack(
              children: [
                Positioned.fill(
                  child: CameraPreview(cameraController),
                ),

                if (_isShowingCounters)
                  CustomPaint(
                    painter: HeadMaskPainter(),
                    child: Container(),
                  ),

                if (detectedFace != null &&
                    imageSizeForPainter != null &&
                    rotationForPainter != null &&
                    _isShowingCounters)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: FaceContourPainter(
                        face: detectedFace!,
                        imageSize: imageSizeForPainter!,
                        widgetSize: widgetSize,
                        rotation: rotationForPainter!,
                        lensDirection:
                        cameraController.description.lensDirection,
                      ),
                    ),
                  ),

                Positioned(
                  top: 15,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    color: Colors.black54,
                    child: Column(
                      children: [
                        Text(
                          _isCapturing
                              ? 'Capturing your selfie...'
                              : challengeFinished
                              ? 'Processing...'
                              : 'Please ${getActionDescription(_expressions[currentActionIndex])}',
                          style: const TextStyle(
                            color: Color(0xFF39FF14),
                            fontSize: 18,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          'Step ${challengeFinished ? _expressions.length : currentActionIndex + 1} of ${_expressions.length}',
                          style: const TextStyle(
                            color: Color(0xFF39FF14),
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  bottom: 20,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFF39FF14),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Text(
                          'Mask Faces:',
                          style: TextStyle(
                            color: Color(0xFF39FF14),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Checkbox(
                          value: _isShowingCounters,
                          activeColor: const Color(0xFF39FF14),
                          side: const BorderSide(
                            color: Color(0xFF39FF14),
                            width: 2,
                          ),
                          onChanged: (value) {
                            if (value == null) return;

                            setState(() {
                              _isShowingCounters = value;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  bottom: 16,
                  left: 16,
                  child: Container(
                    width:
                    MediaQuery.of(context).size.width / 2 - 60,
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF39FF14),
                        width: 2,
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smile: ${smilingProbability != null ? (smilingProbability! * 100).toStringAsFixed(2) : 'N/A'}%',
                          style: const TextStyle(
                            color: Color(0xFF39FF14),
                          ),
                        ),
                        Text(
                          'Blink: ${leftEyeOpenProbability != null && rightEyeOpenProbability != null ? (((leftEyeOpenProbability! + rightEyeOpenProbability!) / 2) * 100).toStringAsFixed(2) : 'N/A'}%',
                          style: const TextStyle(
                            color: Color(0xFF39FF14),
                          ),
                        ),
                        Text(
                          'Look: ${headEulerAngleY != null ? headEulerAngleY!.toStringAsFixed(2) : 'N/A'}°',
                          style: const TextStyle(
                            color: Color(0xFF39FF14),
                          ),
                        ),
                        Text(
                          'Version: ${AppVersion.version}',
                          style: const TextStyle(
                            color: Color(0xFF39FF14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (_isCapturing)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Colors.black26,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF39FF14),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        )
            : const Center(
          child: CircularProgressIndicator(),
        ),
      ),
    );
  }
}

class HeadMaskPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final radius = size.width * 0.4;

    final path = Path()
      ..addRect(
        Rect.fromLTWH(
          0,
          0,
          size.width,
          size.height,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: center,
          radius: radius,
        ),
      )
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant HeadMaskPainter oldDelegate) {
    return false;
  }
}

class _CoordinatesTranslator {
  static double translateX(
      double x,
      Size canvasSize,
      Size imageSize,
      InputImageRotation rotation,
      CameraLensDirection cameraLensDirection,
      ) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
        return x * canvasSize.width / imageSize.height;

      case InputImageRotation.rotation270deg:
        return canvasSize.width -
            x * canvasSize.width / imageSize.height;

      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        switch (cameraLensDirection) {
          case CameraLensDirection.back:
            return x * canvasSize.width / imageSize.width;

          default:
            return canvasSize.width -
                x * canvasSize.width / imageSize.width;
        }
    }
  }

  static double translateY(
      double y,
      Size canvasSize,
      Size imageSize,
      InputImageRotation rotation,
      ) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        return y * canvasSize.height / imageSize.width;

      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        return y * canvasSize.height / imageSize.height;
    }
  }
}

class FaceContourPainter extends CustomPainter {
  final Face face;
  final Size imageSize;
  final Size widgetSize;
  final InputImageRotation rotation;
  final CameraLensDirection lensDirection;

  FaceContourPainter({
    required this.face,
    required this.imageSize,
    required this.widgetSize,
    required this.rotation,
    required this.lensDirection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()
      ..color = const Color(0xFF39FF14)
      ..style = PaintingStyle.fill;

    Offset transform(Point<int> point) {
      final x = _CoordinatesTranslator.translateX(
        point.x.toDouble(),
        widgetSize,
        imageSize,
        rotation,
        lensDirection,
      );

      final y = _CoordinatesTranslator.translateY(
        point.y.toDouble(),
        widgetSize,
        imageSize,
        rotation,
      );

      return Offset(x, y);
    }

    for (final contourType in FaceContourType.values) {
      final contour = face.contours[contourType];

      if (contour == null) continue;

      for (final point in contour.points) {
        canvas.drawCircle(
          transform(point),
          2.2,
          dotPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant FaceContourPainter oldDelegate) {
    return oldDelegate.face != face ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.widgetSize != widgetSize ||
        oldDelegate.rotation != rotation ||
        oldDelegate.lensDirection != lensDirection;
  }
}
