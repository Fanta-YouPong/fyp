import 'package:flutter/material.dart';
import 'package:fyp/future_features/demo/future_features_gallery.dart';

void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF635BFF),
      ),
      home: const FutureFeaturesGallery(),
    ),
  );
}
