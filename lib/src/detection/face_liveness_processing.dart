// // ignore: use_build_context_synchronously
//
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
//       performanceMode: FaceDetectorMode.fast,
//     ),
//   );
//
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
//       (camera) => camera.lensDirection == CameraLensDirection.front,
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
//
//       final WriteBuffer allBytes = WriteBuffer();
//       for (Plane plane in image.planes) {
//         allBytes.putUint8List(plane.bytes);
//       }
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
//         });
//         checkChallenge(face);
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
//   // Future<void> detectFaces(CameraImage image) async {
//   //   try {
//   //     final WriteBuffer allBytes = WriteBuffer();
//   //     for (Plane plane in image.planes) {
//   //       allBytes.putUint8List(plane.bytes);
//   //     }
//   //     final bytes = allBytes.done().buffer.asUint8List();
//   //
//   //     final inputImage = InputImage.fromBytes(
//   //       bytes: bytes,
//   //       metadata: InputImageMetadata(
//   //         size: Size(image.width.toDouble(), image.height.toDouble()),
//   //         rotation: InputImageRotation.rotation270deg,
//   //         format: InputImageFormat.nv21,
//   //         bytesPerRow: image.planes[0].bytesPerRow,
//   //       ),
//   //     );
//   //
//   //     final faces = await faceDetector.processImage(inputImage);
//   //
//   //     if (!mounted) return;
//   //
//   //     if (faces.isNotEmpty) {
//   //       final face = faces.first;
//   //       setState(() {
//   //         smilingProbability = face.smilingProbability;
//   //         leftEyeOpenProbability = face.leftEyeOpenProbability;
//   //         rightEyeOpenProbability = face.rightEyeOpenProbability;
//   //         headEulerAngleY = face.headEulerAngleY;
//   //       });
//   //       checkChallenge(face);
//   //     }
//   //   } catch (e) {
//   //     debugPrint('Error in face detection: $e');
//   //   }
//   // }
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
//             (face.rightEyeOpenProbability != null && face.rightEyeOpenProbability! < 0.3);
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
//         body:
//             isCameraInitialized
//                 ? Stack(
//                   children: [
//                     Positioned.fill(child: CameraPreview(cameraController)),
//                     CustomPaint(painter: HeadMaskPainter(), child: Container()),
//                     Positioned(
//                       top: 30,
//                       left: 16,
//                       right: 16,
//                       child: Container(
//                         padding: const EdgeInsets.all(8),
//                         color: Colors.black54,
//                         child: Column(
//                           children: [
//                             Text(
//                               'Please ${getActionDescription(widget.expression[currentActionIndex])}',
//                               style: const TextStyle(
//                                 color: Color(0xFF39FF14),
//                                 fontSize: 18,
//                               ),
//                               textAlign: TextAlign.center,
//                             ),
//                             const SizedBox(height: 8),
//                             Text(
//                               'Step ${currentActionIndex + 1} of ${widget.expression.length}',
//                               style: const TextStyle(
//                                 color: Color(0xFF39FF14),
//                                 fontSize: 16,
//                               ),
//                               textAlign: TextAlign.center,
//                             ),
//                           ],
//                         ),
//                       ),
//                     ),
//                     Positioned(
//                       bottom: 16,
//                       left: 16,
//                       child: Container(
//                         decoration: BoxDecoration(
//                           color: Colors.black54,
//                           borderRadius: BorderRadius.circular(10),
//                           border: Border.all(
//                             color: const Color(0xFF39FF14),
//                             width: 2.0,
//                           ),
//                           boxShadow: [
//                             BoxShadow(
//                               color: const Color(0xFF39FF14).withValues(alpha: 0.2),
//                               blurRadius: 8,
//                               spreadRadius: 2,
//                             ),
//                           ],
//                         ),
//                         padding: const EdgeInsets.all(12),
//                         child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             Text(
//                               'Smile: ${smilingProbability != null ? (smilingProbability! * 100).toStringAsFixed(2) : 'N/A'}%',
//                               style: const TextStyle(color: Color(0xFF39FF14)),
//                             ),
//                             Text(
//                               'Blink: ${leftEyeOpenProbability != null && rightEyeOpenProbability != null ? (((leftEyeOpenProbability! + rightEyeOpenProbability!) / 2) * 100).toStringAsFixed(2) : 'N/A'}%',
//                               style: const TextStyle(color: Color(0xFF39FF14)),
//                             ),
//                             Text(
//                               'Look: ${headEulerAngleY != null ? headEulerAngleY!.toStringAsFixed(2) : 'N/A'}°',
//                               style: const TextStyle(color: Color(0xFF39FF14)),
//                             ),
//                           ],
//                         ),
//                       ),
//                     ),
//                   ],
//                 )
//                 : const Center(child: CircularProgressIndicator()),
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
//         Paint()
//           ..color = Colors.black.withValues(alpha: 0.5)
//           ..style = PaintingStyle.fill;
//
//     final center = Offset(size.width / 2, size.height / 2);
//     final radius = size.width * 0.4;
//
//     final path =
//         Path()
//           ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
//           ..addOval(Rect.fromCircle(center: center, radius: radius))
//           ..fillType = PathFillType.evenOdd;
//     canvas.drawPath(path, paint);
//   }
//
//   @override
//   bool shouldRepaint(covariant CustomPainter oldDelegate) {
//     return false;
//   }
// }
