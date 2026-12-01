import 'dart:developer' as developer;

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

import '../../core/constants.dart';
import '../../core/failures.dart';
import '../../firebase_options.dart';
import 'ai_content_guard.dart';
import 'ai_prompts.dart';
import 'ai_provider.dart';

/// Firebase AI Logic (Gemini Developer API) path.
///
/// The client SDK sends the request with an App Check token; there is no API
/// key in Dart. [DefaultFirebaseOptions] reads every identifier from
/// `--dart-define`, and the Worker remains the default provider.
class FirebaseAiProvider implements AiProvider {
  static const String _debugToken = String.fromEnvironment(
    'FIREBASE_APP_CHECK_DEBUG_TOKEN',
  );

  Future<({GenerativeModel ask, GenerativeModel refs})>? _modelsFuture;

  @override
  String get id => 'firebase';

  @override
  Future<bool> isConfigured() async => DefaultFirebaseOptions.isConfigured;

  Future<({GenerativeModel ask, GenerativeModel refs})> _models() async {
    final pending = _modelsFuture ??= _initialize();
    try {
      return await pending;
    } on Object {
      if (identical(_modelsFuture, pending)) _modelsFuture = null;
      rethrow;
    }
  }

  Future<({GenerativeModel ask, GenerativeModel refs})> _initialize() async {
    if (!DefaultFirebaseOptions.isConfigured) {
      throw const AiNotConfiguredFailure();
    }
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    // Debug/admin tokens are never committed; they come from the build
    // environment and only the debug provider is selected in debug builds.
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? AndroidDebugProvider(
              debugToken: _debugToken.isEmpty ? null : _debugToken,
            )
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? AppleDebugProvider(
              debugToken: _debugToken.isEmpty ? null : _debugToken,
            )
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );

    final ai = FirebaseAI.googleAI();
    return (
      ask: ai.generativeModel(
        model: AppConstants.aiModel,
        systemInstruction: Content.system(
          buildAiSystemPrompt(kAskSystemPrompt),
        ),
        generationConfig: GenerationConfig(
          temperature: 0.2,
          maxOutputTokens: 1200,
        ),
      ),
      refs: ai.generativeModel(
        model: AppConstants.aiModel,
        systemInstruction: Content.system(
          buildAiSystemPrompt(kRefsSystemPrompt),
        ),
        generationConfig: GenerationConfig(
          temperature: 0,
          maxOutputTokens: 400,
          responseMimeType: 'application/json',
          responseJsonSchema: kRefsResponseJsonSchema,
        ),
      ),
    );
  }

  @override
  Future<String> ask(String question) {
    return _guard(() async {
      final model = (await _models()).ask;
      final response = await model.generateContent([Content.text(question)]);
      return validateAiAnswer(response.text);
    });
  }

  @override
  Future<List<Map<String, dynamic>>> meaningRefs(String description) {
    return _guard(() async {
      final model = (await _models()).refs;
      final response = await model.generateContent([
        Content.text('ابحث عن: ${description.trim()}'),
      ]);
      return parseAiRefs(response.text);
    });
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on AppFailure {
      rethrow;
    } catch (error) {
      // Never log the question or the provider body; type only.
      developer.log(
        'Firebase AI request failed: ${error.runtimeType}',
        name: 'NoorAI',
        level: 900,
      );
      throw const AiUnavailableFailure();
    }
  }
}
