import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../widgets/common_widgets.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<File> _capturedPages = [];
  bool _busy = false;
  bool _useA4 = true;

  Future<void> _captureFromCamera() async {
    final shot = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 92,
    );
    if (shot != null) {
      setState(() => _capturedPages.add(File(shot.path)));
    }
  }

  Future<void> _pickGalleryImages() async {
    final images = await _picker.pickMultiImage(imageQuality: 92);
    if (images.isNotEmpty) {
      setState(() {
        _capturedPages.addAll(images.map((x) => File(x.path)));
      });
    }
  }

  Future<void> _generatePdf() async {
    if (_capturedPages.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);

    final nameCtrl = TextEditingController(
      text: 'Scan_${DateTime.now().millisecondsSinceEpoch}',
    );
    final fileName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save PDF As'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            suffixText: '.pdf',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()),
            child: const Text('Save PDF'),
          ),
        ],
      ),
    );

    if (fileName == null || fileName.isEmpty) return;
    setState(() => _busy = true);

    final pdf = pw.Document();
    for (final file in _capturedPages) {
      final bytes = await file.readAsBytes();
      final pdfImg = pw.MemoryImage(bytes);
      pdf.addPage(
        pw.Page(
          pageFormat: _useA4 ? PdfPageFormat.a4 : PdfPageFormat.undefined,
          margin: const pw.EdgeInsets.all(16),
          build: (_) => pw.Center(
            child: pw.Image(pdfImg, fit: pw.BoxFit.contain),
          ),
        ),
      );
    }

    final downloadDir = Directory('/storage/emulated/0/Download');
    final targetDir = await downloadDir.exists()
        ? downloadDir
        : await getApplicationDocumentsDirectory();
    final outPath = '${targetDir.path}/$fileName.pdf';
    await File(outPath).writeAsBytes(await pdf.save());

    if (!mounted) return;
    setState(() {
      _busy = false;
      _capturedPages.clear();
    });

    messenger.showSnackBar(
      SnackBar(content: Text('PDF Saved to Downloads: $fileName.pdf')),
    );
    OpenFilex.open(outPath);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner Studio',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        actions: [
          if (_capturedPages.isNotEmpty)
            TextButton.icon(
              onPressed: _busy ? null : _generatePdf,
              icon: const Icon(Icons.picture_as_pdf_rounded),
              label: Text('Export (${_capturedPages.length})'),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ActionCard(
              icon: Icons.document_scanner_outlined,
              iconBg: const Color(0xFF039BE5),
              title: 'Document Scanner',
              subtitle: 'Smart Document Scanner (Multi-page Camera)',
              onTap: _captureFromCamera,
            ),
            const SizedBox(height: 12),
            ActionCard(
              icon: Icons.picture_as_pdf_rounded,
              iconBg: const Color(0xFFE53935),
              title: 'Image to PDF',
              subtitle: 'Instant PDF from Gallery',
              onTap: _pickGalleryImages,
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              title: const Text('Fit Pages to Standard A4',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              value: _useA4,
              onChanged: (v) => setState(() => _useA4 = v),
            ),
            if (_busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_capturedPages.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Selected Pages (${_capturedPages.length})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _capturedPages.clear()),
                    child: const Text('Clear All'),
                  ),
                ],
              ),
              Expanded(
                child: GridView.builder(
                  itemCount: _capturedPages.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemBuilder: (_, idx) => Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(_capturedPages[idx], fit: BoxFit.cover),
                      ),
                      Positioned(
                        bottom: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'P${idx + 1}',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: InkWell(
                          onTap: () =>
                              setState(() => _capturedPages.removeAt(idx)),
                          child: const CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.close,
                                size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else
              const Spacer(),
            const Padding(
              padding: EdgeInsets.only(bottom: 12, top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Color(0xFFF59E0B), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Document Scanner processes 100% locally on your device. Documents are only saved or shared when you choose to do so.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF7B818F)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
