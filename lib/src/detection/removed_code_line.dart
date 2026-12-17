// // ignore: use_build_context_synchronously
//
// import 'dart:math';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
// import 'package:camera/camera.dart';
// import '../../flutter_liveness_detection.dart';
//
// class FaceLivenessProcessing extends StatefulWidget {
//   final List<Expression> expression;
//   const FaceLivenessProcessing({super.key, required this.expression});
//
//   @override
//   State<FaceLivenessProcessing> createState() => _FaceLivenessProcessingState();
// }
//
// class _FaceLivenessProcessingState extends State<FaceLivenessProcessing> {
//   final FaceDetector faceDetector = FaceDetector(
//     options: FaceDetectorOptions(
//       enableContours: true,
//       enableClassification: true,
//       minFaceSize: 0.3,
//       performanceMode: FaceDetectorMode.accurate,
//     ),
//   );
//
//   bool _isShowingCounters = false;
//   late CameraController cameraController;
//   bool isCameraInitialized = false;
//   bool isDetecting = false;
//   bool isFrontCamera = true;
//   int currentActionIndex = 0;
//   bool waitingForNeutral = false;
//
//   double? smilingProbability;
//   double? leftEyeOpenProbability;
//   double? rightEyeOpenProbability;
//   double? headEulerAngleY;
//
//   // NEW: for drawing face points + counting them
//   Face? detectedFace;
//   Size? imageSizeForPainter;
//   InputImageRotation? rotationForPainter;
//
//   int get totalContourPoints {
//     final face = detectedFace;
//     if (face == null) return 0;
//     int count = 0;
//     for (final contour in face.contours.values) {
//       if (contour != null) count += contour.points.length;
//     }
//     return count;
//   }
//
//   @override
//   void initState() {
//     super.initState();
//     initializeCamera();
//     widget.expression.shuffle();
//   }
//
//   Future<void> initializeCamera() async {
//     final cameras = await availableCameras();
//     final frontCamera = cameras.firstWhere(
//           (camera) => camera.lensDirection == CameraLensDirection.front,
//     );
//     cameraController = CameraController(frontCamera, ResolutionPreset.high, fps: 20, enableAudio: false);
//     await cameraController.initialize();
//     if (mounted) {
//       setState(() {
//         isCameraInitialized = true;
//       });
//       startFaceDetection();
//     }
//   }
//
//   DateTime? lastDetectionTime;
//   void startFaceDetection() {
//     if (isCameraInitialized) {
//       cameraController.startImageStream((CameraImage image) {
//         final now = DateTime.now();
//         if (lastDetectionTime == null || now.difference(lastDetectionTime!) > Duration(milliseconds: 300)) {
//           lastDetectionTime = now;
//           if (!isDetecting) {
//             isDetecting = true;
//             detectFaces(image).then((_) {
//               isDetecting = false;
//             });
//           }
//         }
//       });
//     }
//   }
//
//   Future<void> detectFaces(CameraImage image) async {
//     try {
//       final bytes = _concatenatePlanes(image);
//
//       final rotation = InputImageRotationValue.fromRawValue(cameraController.description.sensorOrientation);
//       if (rotation == null) return;
//       final inputImage = InputImage.fromBytes(
//         bytes: bytes,
//         metadata: InputImageMetadata(
//           size: Size(image.width.toDouble(), image.height.toDouble()),
//           rotation: rotation,
//           format: InputImageFormat.nv21,
//           bytesPerRow: image.planes[0].bytesPerRow,
//         ),
//       );
//
//       final faces = await faceDetector.processImage(inputImage);
//
//       if (!mounted) return;
//
//       if (faces.isNotEmpty) {
//         final face = faces.first;
//         setState(() {
//           smilingProbability = face.smilingProbability;
//           leftEyeOpenProbability = face.leftEyeOpenProbability;
//           rightEyeOpenProbability = face.rightEyeOpenProbability;
//           headEulerAngleY = face.headEulerAngleY;
//           detectedFace = face;
//           imageSizeForPainter = Size(image.width.toDouble(), image.height.toDouble());
//           rotationForPainter = rotation;
//         });
//         checkChallenge(face);
//       } else {
//         setState(() {
//           detectedFace = null;
//         });
//       }
//     } catch (_) {}
//   }
//
//   Uint8List _concatenatePlanes(CameraImage image) {
//     final int width = image.width;
//     final int height = image.height;
//
//     final Plane yPlane = image.planes[0];
//     final Plane uPlane = image.planes[1];
//     final Plane vPlane = image.planes[2];
//
//     final WriteBuffer allBytes = WriteBuffer();
//
//     final int yRowStride = yPlane.bytesPerRow;
//     if (yRowStride == width) {
//       allBytes.putUint8List(yPlane.bytes);
//     } else {
//       for (int row = 0; row < height; row++) {
//         final int start = row * yRowStride;
//         allBytes.putUint8List(yPlane.bytes.sublist(start, start + width));
//       }
//     }
//
//     final int uvRowStride = uPlane.bytesPerRow;
//     final int uvPixelStride = uPlane.bytesPerRow == vPlane.bytesPerRow &&
//         uPlane.bytes.length == vPlane.bytes.length
//         ? (image.planes[1].bytesPerPixel ?? 2)
//         : 1;
//
//     if (uvPixelStride == 2 && uvRowStride == width) {
//       allBytes.putUint8List(vPlane.bytes.length >= uPlane.bytes.length ? vPlane.bytes : uPlane.bytes);
//     } else {
//       for (int row = 0; row < height ~/ 2; row++) {
//         for (int col = 0; col < width ~/ 2; col++) {
//           final int uvIndex = row * uvRowStride + col * uvPixelStride;
//           allBytes.putUint8(vPlane.bytes[uvIndex]);
//           allBytes.putUint8(uPlane.bytes[uvIndex]);
//         }
//       }
//     }
//     return allBytes.done().buffer.asUint8List();
//   }
//
//   void checkChallenge(Face face) async {
//     if (waitingForNeutral) {
//       if (isNeutralPosition(face)) {
//         waitingForNeutral = false;
//       } else {
//         return;
//       }
//     }
//
//     Expression currentAction = widget.expression[currentActionIndex];
//     bool actionCompleted = false;
//
//     switch (currentAction) {
//       case Expression.smile:
//         actionCompleted =
//             face.smilingProbability != null && face.smilingProbability! > 0.5;
//         break;
//       case Expression.eyeblink:
//         actionCompleted =
//             (face.leftEyeOpenProbability != null && face.leftEyeOpenProbability! < 0.3) ||
//                 (face.rightEyeOpenProbability != null && face.rightEyeOpenProbability! < 0.3);
//         break;
//       case Expression.leftPose:
//         actionCompleted = face.headEulerAngleY != null && face.headEulerAngleY! > 10;
//         break;
//       case Expression.rightPose:
//         actionCompleted =
//             face.headEulerAngleY != null && face.headEulerAngleY! < -10;
//         break;
//     }
//     if (actionCompleted) {
//       currentActionIndex++;
//       if (currentActionIndex >= widget.expression.length) {
//         currentActionIndex = 0;
//         final XFile selfie = await cameraController.takePicture();
//         if (mounted) {
//           Navigator.pop(context, selfie);
//         }
//       } else {
//         waitingForNeutral = true;
//       }
//     }
//   }
//
//   bool isNeutralPosition(Face face) {
//     return (face.smilingProbability == null || face.smilingProbability! < 0.1) &&
//         (face.leftEyeOpenProbability == null || face.leftEyeOpenProbability! > 0.7) &&
//         (face.rightEyeOpenProbability == null || face.rightEyeOpenProbability! > 0.7) &&
//         (face.headEulerAngleY == null || (face.headEulerAngleY! > -10 && face.headEulerAngleY! < 10));
//   }
//
//   @override
//   void dispose() {
//     cameraController.stopImageStream();
//     faceDetector.close();
//     cameraController.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return SafeArea(
//       child: Scaffold(
//         body: isCameraInitialized ? LayoutBuilder(
//           builder: (context, constraints) {
//             final widgetSize = Size(constraints.maxWidth, constraints.maxHeight);
//             return Stack(
//               children: [
//                 Positioned.fill(child: CameraPreview(cameraController)),
//                 if (_isShowingCounters)
//                   CustomPaint(painter: HeadMaskPainter(), child: Container()),
//
//                 if (detectedFace != null && imageSizeForPainter != null && rotationForPainter != null && _isShowingCounters)
//                   Positioned.fill(
//                     child: CustomPaint(
//                       painter: FaceContourPainter(
//                         face: detectedFace!,
//                         imageSize: imageSizeForPainter!,
//                         widgetSize: widgetSize,
//                         rotation: rotationForPainter!,
//                         lensDirection: cameraController.description.lensDirection,
//                       ),
//                     ),
//                   ),
//                 Positioned(
//                   top: 15,
//                   left: 16,
//                   right: 16,
//                   child: Container(
//                     padding: const EdgeInsets.all(8),
//                     color: Colors.black54,
//                     child: Column(
//                       children: [
//                         Text(
//                           'Please ${getActionDescription(widget.expression[currentActionIndex])}',
//                           style: const TextStyle(
//                             color: Color(0xFF39FF14),
//                             fontSize: 18,
//                           ),
//                           textAlign: TextAlign.center,
//                         ),
//                         Text(
//                           'Step ${currentActionIndex + 1} of ${widget.expression.length}',
//                           style: const TextStyle(
//                             color: Color(0xFF39FF14),
//                             fontSize: 16,
//                           ),
//                           textAlign: TextAlign.center,
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//                 Positioned(
//                   bottom: 20,
//                   right: 16,
//                   child: Container(
//                     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
//                     decoration: BoxDecoration(
//                       color: Colors.black54,
//                       borderRadius: BorderRadius.circular(8),
//                       border: Border.all(color: const Color(0xFF39FF14), width: 1.5),
//                     ),
//                     child: Row(
//                       children: [
//                         Text(
//                           'Mask Faces:',
//                           style: const TextStyle(
//                             color: Color(0xFF39FF14),
//                             fontWeight: FontWeight.bold,
//                             fontSize: 13,
//                           ),
//                         ),
//                         Checkbox(
//                           value: _isShowingCounters,
//                           activeColor: const Color(0xFF39FF14),
//                           side: const BorderSide(
//                             color: Color(0xFF39FF14),
//                             width: 2,
//                           ),
//                           onChanged: (value) {
//                             setState(() {
//                               _isShowingCounters = value!;
//                             });
//                           },
//                         )
//                       ],
//                     ),
//                   ),
//                 ),
//                 Positioned(
//                   bottom: 16,
//                   left: 16,
//                   child: Container(
//                     width: MediaQuery.of(context).size.width/2-60,
//                     decoration: BoxDecoration(
//                       color: Colors.black54,
//                       borderRadius: BorderRadius.circular(10),
//                       border: Border.all(
//                         color: const Color(0xFF39FF14),
//                         width: 2.0,
//                       ),
//                     ),
//                     padding: const EdgeInsets.all(12),
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Text(
//                           'Smile: ${smilingProbability != null ? (smilingProbability! * 100).toStringAsFixed(2) : 'N/A'}%',
//                           style: const TextStyle(color: Color(0xFF39FF14)),
//                         ),
//                         Text(
//                           'Blink: ${leftEyeOpenProbability != null && rightEyeOpenProbability != null ? (((leftEyeOpenProbability! + rightEyeOpenProbability!) / 2) * 100).toStringAsFixed(2) : 'N/A'}%',
//                           style: const TextStyle(color: Color(0xFF39FF14)),
//                         ),
//                         Text(
//                           'Look: ${headEulerAngleY != null ? headEulerAngleY!.toStringAsFixed(2) : 'N/A'}°',
//                           style: const TextStyle(color: Color(0xFF39FF14)),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//               ],
//             );
//           },
//         ) : const Center(child: CircularProgressIndicator()),
//       ),
//     );
//   }
//
//   String getActionDescription(Expression action) {
//     switch (action) {
//       case Expression.smile:
//         return 'smile';
//       case Expression.eyeblink:
//         return 'blink';
//       case Expression.leftPose:
//         return 'look left';
//       case Expression.rightPose:
//         return 'look right';
//     }
//   }
// }
//
// class HeadMaskPainter extends CustomPainter {
//   @override
//   void paint(Canvas canvas, Size size) {
//     final paint =
//     Paint()
//       ..color = Colors.black.withValues(alpha: 0.5)
//       ..style = PaintingStyle.fill;
//
//     final center = Offset(size.width / 2, size.height / 2);
//     final radius = size.width * 0.4;
//
//     final path =
//     Path()
//       ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
//       ..addOval(Rect.fromCircle(center: center, radius: radius))
//       ..fillType = PathFillType.evenOdd;
//     canvas.drawPath(path, paint);
//   }
//
//   @override
//   bool shouldRepaint(covariant CustomPainter oldDelegate) {
//     return false;
//   }
// }
//
// // Rotation-aware coordinate translator, same logic Google's official
// // google_mlkit example app uses (CoordinatesTranslator). This is the part
// // that was wrong before — swapping x/y blindly doesn't account for which
// // way the sensor is actually rotated, so points landed bunched up near 0,0.
// class _CoordinatesTranslator {
//   static double translateX(
//       double x,
//       Size canvasSize,
//       Size imageSize,
//       InputImageRotation rotation,
//       CameraLensDirection cameraLensDirection,
//       ) {
//     switch (rotation) {
//       case InputImageRotation.rotation90deg:
//         return x * canvasSize.width / imageSize.height;
//       case InputImageRotation.rotation270deg:
//         return canvasSize.width - x * canvasSize.width / imageSize.height;
//       case InputImageRotation.rotation0deg:
//       case InputImageRotation.rotation180deg:
//         switch (cameraLensDirection) {
//           case CameraLensDirection.back:
//             return x * canvasSize.width / imageSize.width;
//           default:
//             return canvasSize.width - x * canvasSize.width / imageSize.width;
//         }
//     }
//   }
//
//   static double translateY(
//       double y,
//       Size canvasSize,
//       Size imageSize,
//       InputImageRotation rotation,
//       CameraLensDirection cameraLensDirection,
//       ) {
//     switch (rotation) {
//       case InputImageRotation.rotation90deg:
//       case InputImageRotation.rotation270deg:
//         return y * canvasSize.height / imageSize.width;
//       case InputImageRotation.rotation0deg:
//       case InputImageRotation.rotation180deg:
//         return y * canvasSize.height / imageSize.height;
//     }
//   }
// }
//
// // Draws every detected face contour point (jawline, eyes, brows,
// // nose bridge/bottom, lips) mapped from raw image coords to the
// // preview widget's size, using the same rotation ML Kit was given.
// class FaceContourPainter extends CustomPainter {
//   final Face face;
//   final Size imageSize;
//   final Size widgetSize;
//   final InputImageRotation rotation;
//   final CameraLensDirection lensDirection;
//
//   FaceContourPainter({
//     required this.face,
//     required this.imageSize,
//     required this.widgetSize,
//     required this.rotation,
//     required this.lensDirection,
//   });
//
//   @override
//   void paint(Canvas canvas, Size size) {
//     final dotPaint = Paint()
//       ..color = const Color(0xFF39FF14)
//       ..style = PaintingStyle.fill;
//
//     Offset transform(Point<int> p) {
//       final x = _CoordinatesTranslator.translateX(
//         p.x.toDouble(),
//         widgetSize,
//         imageSize,
//         rotation,
//         lensDirection,
//       );
//       final y = _CoordinatesTranslator.translateY(
//         p.y.toDouble(),
//         widgetSize,
//         imageSize,
//         rotation,
//         lensDirection,
//       );
//       return Offset(x, y);
//     }
//
//     for (final contourType in FaceContourType.values) {
//       final contour = face.contours[contourType];
//       if (contour == null) continue;
//       for (final point in contour.points) {
//         canvas.drawCircle(transform(point), 2.2, dotPaint);
//       }
//     }
//   }
//
//   @override
//   bool shouldRepaint(covariant FaceContourPainter oldDelegate) {
//     return oldDelegate.face != face;
//   }
// }