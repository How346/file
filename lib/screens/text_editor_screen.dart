import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class TextEditorScreen extends StatefulWidget {
  final File file;
  const TextEditorScreen({super.key, required this.file});

  @override
  State<TextEditorScreen> createState() => _TextEditorScreenState();
}

class _TextEditorScreenState extends State<TextEditorScreen> {
  final TextEditingController _ctrl = TextEditingController();
  bool _loading = true;
  bool _modified = false;
  bool _wrapLines = true;
  double _fontSize = 14.0;

  @override
  void initState() {
    super.initState();
    _loadFile();
  }

  Future<void> _loadFile() async {
    try {
      final content = await widget.file.readAsString();
      _ctrl.text = content;
    } catch (e) {
      _ctrl.text = 'Unable to decode file as UTF-8 text.\nError: $e';
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _saveFile() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.file.writeAsString(_ctrl.text);
      if (!mounted) return;
      setState(() => _modified = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('File saved successfully!')),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Save failed: $e')),
      );
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fileName = widget.file.path.split('/').last;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              fileName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text(
              _modified ? 'Unsaved changes' : 'Text & Code Studio',
              style: TextStyle(
                fontSize: 11.5,
                color: _modified ? Colors.orange : const Color(0xFF8C939D),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.text_increase_rounded, size: 20),
            onPressed: () =>
                setState(() => _fontSize = (_fontSize + 1.5).clamp(10, 26)),
          ),
          IconButton(
            icon: const Icon(Icons.text_decrease_rounded, size: 20),
            onPressed: () =>
                setState(() => _fontSize = (_fontSize - 1.5).clamp(10, 26)),
          ),
          IconButton(
            icon: Icon(_wrapLines
                ? Icons.wrap_text_rounded
                : Icons.notes_rounded),
            onPressed: () => setState(() => _wrapLines = !_wrapLines),
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined, size: 20),
            onPressed: () => Share.shareXFiles([XFile(widget.file.path)]),
          ),
          IconButton(
            icon: const Icon(Icons.save_rounded, color: Color(0xFF4F6EF7)),
            onPressed: _saveFile,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(14),
              child: TextField(
                controller: _ctrl,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (_) {
                  if (!_modified) setState(() => _modified = true);
                },
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: _fontSize,
                  height: 1.5,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Start typing...',
                ),
              ),
            ),
    );
  }
}
