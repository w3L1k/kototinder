import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'src/cat_api.dart';
import 'src/cat_app.dart';

void main() {
  const apiKey = String.fromEnvironment('CAT_API_KEY');
  const baseUrl = String.fromEnvironment(
    'CAT_API_BASE_URL',
    defaultValue: 'https://api.thecatapi.com/v1',
  );

  runApp(
    CatApp(
      repository: CatApi(
        client: http.Client(),
        baseUrl: Uri.tryParse(baseUrl) ?? Uri(),
        apiKey: apiKey,
      ),
      loadImage: (photo) async => NetworkImage(photo.toString()),
    ),
  );
}
