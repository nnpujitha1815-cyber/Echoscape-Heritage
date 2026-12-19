import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Optional on-device Small Language Model module (Phi-family via ONNX Runtime GenAI).
///
/// Uses platform channel `echoscape/slm` on Android when an ONNX model pack is downloaded.
/// Falls back cleanly to retrieval-only summaries strictly from downloaded pack content.
class SlmService {
  static const _channel = MethodChannel('echoscape/slm');

  Future<bool> isModelAvailable() async {
    if (kIsWeb) return false;
    try {
      final result = await _channel.invokeMethod<bool>('isModelLoaded');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<({String answer, List<String> citations, String engine})> answerWhatHappenedHere({
    required HeritagePlace place,
    required List<StoryItem> stories,
    required List<MemoryRecord> memories,
  }) async {
    final contextSnippets = <String>[
      for (final s in stories) '[${s.sourceName}] ${s.summary}',
      for (final m in memories)
        if (!(m.consentRequired && !m.consentConfirmed))
          '[Community | ${m.language}] ${m.textEn?.isNotEmpty == true ? m.textEn! : m.textOriginal}',
    ];

    if (contextSnippets.isEmpty) {
      return (
        answer: 'No documented story yet in the downloaded pack for ${place.name}.',
        citations: const <String>[],
        engine: 'retrieval_only',
      );
    }

    if (!kIsWeb && await isModelAvailable()) {
      try {
        final raw = await _channel.invokeMethod<String>('generate', {
          'prompt':
              'Answer "What happened here?" for ${place.name} using ONLY these sources:\n'
                  '${contextSnippets.join('\n')}',
        });
        if (raw != null && raw.trim().isNotEmpty) {
          return (
            answer: raw.trim(),
            citations: stories.map((s) => '${s.sourceName} (${s.license})').toSet().toList(),
            engine: 'onnx_phi_local',
          );
        }
      } catch (_) {}
    }

    // Grounded retrieval-only summary (zero invented facts).
    final excerpt = contextSnippets.first;
    final shortened = excerpt.length > 360 ? '${excerpt.substring(0, 360)}…' : excerpt;
    return (
      answer: 'AI summary (retrieval-only from offline pack): $shortened',
      citations: {
        ...stories.map((s) => '${s.sourceName} (${s.license})'),
        if (memories.isNotEmpty) 'Approved community recollections',
      }.toList(),
      engine: 'retrieval_only_fallback',
    );
  }
}
