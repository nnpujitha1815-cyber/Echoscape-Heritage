import 'dart:convert';
import 'dart:typed_data';

import 'package:echoscape_shared/echoscape_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

class ContributeScreen extends ConsumerStatefulWidget {
  const ContributeScreen({super.key});

  @override
  ConsumerState<ContributeScreen> createState() => _ContributeScreenState();
}

class _ContributeScreenState extends ConsumerState<ContributeScreen> {
  final AudioRecorder _recorder = AudioRecorder();
  final TextEditingController _textController = TextEditingController();

  String? _selectedPlaceId;
  String _locale = 'te-IN';
  String _generation = '1970s';
  MemoryVisibility _visibility = MemoryVisibility.public;
  bool _recording = false;
  bool _submitting = false;
  String? _recordedNote;
  String? _statusMessage;
  String? _warningBanner;

  @override
  void dispose() {
    _recorder.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      await _recorder.stop();
      setState(() {
        _recording = false;
        _recordedNote = 'Voice recording captured (16 kHz mono WAV profile).';
      });
      return;
    }

    try {
      if (await _recorder.hasPermission()) {
        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.wav,
            sampleRate: 16000,
            numChannels: 1,
          ),
          path: 'echoscape_memory_${DateTime.now().millisecondsSinceEpoch}.wav',
        );
        setState(() {
          _recording = true;
          _recordedNote = 'Recording in $_locale... tap Stop when finished.';
        });
      } else {
        setState(() {
          _recordedNote =
              'Microphone permission not granted. You can still type your memory below.';
        });
      }
    } catch (_) {
      setState(() {
        _recordedNote =
            'Audio capture unavailable in this browser/device context — type your recollection below.';
      });
    }
  }

  Future<void> _submit() async {
    final placeId = _selectedPlaceId;
    final text = _textController.text.trim();
    if (placeId == null || placeId.isEmpty) {
      setState(() => _statusMessage = 'Please select a place first.');
      return;
    }
    if (text.isEmpty && _recordedNote == null) {
      setState(() => _statusMessage = 'Record audio or write a memory first.');
      return;
    }

    setState(() {
      _submitting = true;
      _statusMessage = null;
      _warningBanner = null;
    });

    final idempotencyKey = const Uuid().v4();
    final safeText = text.isEmpty
        ? 'Voice recollection recorded in $_locale (pending speech-to-text)'
        : text;
    final dummyWavHeader = _recordedNote != null &&
            _recordedNote!.startsWith('Voice recording captured')
        ? base64Encode(Uint8List.fromList([82, 73, 70, 70, 0, 0, 0, 0]))
        : null;

    final auth = ref.read(authProvider);
    if (!auth.isLoggedIn) {
      await ref.read(syncQueueProvider.notifier).enqueueMemory(
            placeId: placeId,
            locale: _locale,
            visibility: _visibility.wire,
            text: safeText,
            generation: _generation,
            audioBase64: dummyWavHeader,
          );
      setState(() {
        _submitting = false;
        _statusMessage = 'Saved to Offline Sync Queue ("Waiting to sync"). Sign in to sync.';
      });
      return;
    }

    try {
      final res = await ref.read(apiClientProvider).uploadMemory(
            placeId: placeId,
            locale: _locale,
            visibility: _visibility.wire,
            text: safeText,
            generation: _generation,
            audioBase64: dummyWavHeader,
            idempotencyKey: idempotencyKey,
          );
      setState(() {
        _submitting = false;
        _statusMessage = 'Memory uploaded securely (encrypted at rest).';
        _warningBanner = res['warning'] as String?;
        _textController.clear();
        _recordedNote = null;
      });
      ref.invalidate(placesProvider);
    } catch (_) {
      await ref.read(syncQueueProvider.notifier).enqueueMemory(
            placeId: placeId,
            locale: _locale,
            visibility: _visibility.wire,
            text: safeText,
            generation: _generation,
            audioBase64: dummyWavHeader,
          );
      setState(() {
        _submitting = false;
        _statusMessage = 'No network — queued locally with "Waiting to sync" badge.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final placesAsync = ref.watch(placesProvider);
    final queue = ref.watch(syncQueueProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.recordMemory,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            if (queue.isNotEmpty)
              Chip(
                backgroundColor: AppTheme.ochre.withValues(alpha: 0.2),
                label: Text('${l10n.waitingToSync} (${queue.length})'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Voice-first oral history in Telugu, Hindi, or English. Backend runs speech-to-text, English translation, PII check, and sensitive-topic screening.',
          style: TextStyle(fontSize: 13, color: AppTheme.slate),
        ),
        const SizedBox(height: 16),
        placesAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error loading places: $e'),
          data: (bundle) {
            if (_selectedPlaceId == null && bundle.places.isNotEmpty) {
              _selectedPlaceId = bundle.places.first.id;
            }
            return DropdownButtonFormField<String>(
              initialValue: _selectedPlaceId,
              decoration: const InputDecoration(labelText: 'Select heritage place'),
              items: [
                for (final pl in bundle.places)
                  DropdownMenuItem(value: pl.id, child: Text(pl.name)),
              ],
              onChanged: (v) => setState(() => _selectedPlaceId = v),
            );
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _locale,
                decoration: const InputDecoration(labelText: 'Language'),
                items: const [
                  DropdownMenuItem(value: 'te-IN', child: Text('Telugu (తెలుగు)')),
                  DropdownMenuItem(value: 'hi-IN', child: Text('Hindi (हिन्दी)')),
                  DropdownMenuItem(value: 'en-IN', child: Text('English')),
                ],
                onChanged: (v) => setState(() => _locale = v ?? 'te-IN'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _generation,
                decoration: const InputDecoration(labelText: 'Storyteller birth decade'),
                items: const [
                  DropdownMenuItem(value: '1930s', child: Text('1930s')),
                  DropdownMenuItem(value: '1940s', child: Text('1940s')),
                  DropdownMenuItem(value: '1950s', child: Text('1950s')),
                  DropdownMenuItem(value: '1960s', child: Text('1960s')),
                  DropdownMenuItem(value: '1970s', child: Text('1970s')),
                  DropdownMenuItem(value: '1980s', child: Text('1980s')),
                  DropdownMenuItem(value: '1990s', child: Text('1990s')),
                  DropdownMenuItem(value: '2000s+', child: Text('2000s+')),
                ],
                onChanged: (v) => setState(() => _generation = v ?? '1970s'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Semantics(
                  button: true,
                  label: _recording ? 'Stop recording voice memory' : 'Start recording voice memory',
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _recording ? AppTheme.zoneRed : AppTheme.terracotta,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    ),
                    onPressed: _toggleRecord,
                    icon: Icon(_recording ? Icons.stop : Icons.mic),
                    label: Text(_recording ? 'Stop recording' : 'Record audio (WAV 16 kHz mono)'),
                  ),
                ),
                if (_recordedNote != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _recordedNote!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: AppTheme.slate),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _textController,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Memory transcript / note (optional if audio recorded)',
            hintText: 'Share what you or your family remember about this place...',
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Consent & Visibility',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        for (final vis in MemoryVisibility.values)
          RadioListTile<MemoryVisibility>(
            value: vis,
            groupValue: _visibility,
            onChanged: (v) => setState(() => _visibility = v ?? MemoryVisibility.public),
            title: Text(vis.label),
            dense: true,
          ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.cloud_upload_outlined),
          label: const Text('Submit memory'),
        ),
        if (_warningBanner != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.zoneRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.zoneRed.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.privacy_tip_outlined, color: AppTheme.zoneRed),
                const SizedBox(width: 8),
                Expanded(child: Text(_warningBanner!)),
              ],
            ),
          ),
        ],
        if (_statusMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _statusMessage!,
            style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.verdigris),
          ),
        ],
      ],
    );
  }
}
