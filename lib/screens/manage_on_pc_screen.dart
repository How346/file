import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';
import '../services/file_service.dart';
import '../widgets/common_widgets.dart';

class ManageOnPcScreen extends StatefulWidget {
  const ManageOnPcScreen({super.key});

  @override
  State<ManageOnPcScreen> createState() => _ManageOnPcScreenState();
}

class _ManageOnPcScreenState extends State<ManageOnPcScreen> {
  HttpServer? _server;
  String? _serverUrl;
  bool _running = false;

  Future<void> _toggleServer() async {
    if (_running) {
      await _server?.close(force: true);
      setState(() {
        _running = false;
        _serverUrl = null;
      });
      return;
    }

    final ip = await NetworkInfo().getWifiIP() ?? '192.168.1.100';
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 8080);

    server.listen((HttpRequest request) async {
      final reqPath = Uri.decodeComponent(request.uri.path);

      // Handle File Upload from PC to Phone (/upload?dir=...)
      if (request.method == 'POST' && reqPath == '/upload') {
        final targetDirPath = request.uri.queryParameters['dir'] ??
            '${FileService.internalRoot}/Download';
        final fileName = request.uri.queryParameters['name'] ??
            'Upload_${DateTime.now().millisecondsSinceEpoch}.bin';
        final outFile = File('$targetDirPath/$fileName');
        final sink = outFile.openWrite();
        await sink.addStream(request);
        await sink.flush();
        await sink.close();
        request.response.statusCode = 200;
        request.response.write('OK');
        await request.response.close();
        return;
      }

      final targetPath = reqPath == '/'
          ? FileService.internalRoot
          : '${FileService.internalRoot}$reqPath';

      final file = File(targetPath);
      if (await file.exists()) {
        request.response.headers.contentType = ContentType.binary;
        request.response.headers.add('Content-Disposition',
            'attachment; filename="${file.path.split('/').last}"');
        await request.response.addStream(file.openRead());
        await request.response.close();
        return;
      }

      final dir = Directory(targetPath);
      final html = StringBuffer()
        ..writeln('<!DOCTYPE html><html><head><meta charset="utf-8">')
        ..writeln('<meta name="viewport" content="width=device-width,initial-scale=1">')
        ..writeln('<title>My File Manager - PC Bridge</title>')
        ..writeln('<style>')
        ..writeln('body{font-family:system-ui,sans-serif;background:#f6f7f9;color:#1f2329;margin:0;padding:20px;}')
        ..writeln('.card{max-width:860px;margin:auto;background:#fff;border-radius:16px;padding:20px;box-shadow:0 4px 20px rgba(0,0,0,.06);}')
        ..writeln('h2{margin-top:0;color:#4f6ef7;}')
        ..writeln('.up{background:#f3f5fa;padding:12px;border-radius:12px;margin-bottom:16px;display:flex;gap:10px;align-items:center;}')
        ..writeln('a{display:flex;justify-content:space-between;padding:11px 12px;text-decoration:none;color:#1f2329;border-bottom:1px solid #f0f1f4;border-radius:8px;}')
        ..writeln('a:hover{background:#f3f5fa;}')
        ..writeln('button{background:#4f6ef7;color:#fff;border:none;padding:8px 16px;border-radius:8px;cursor:pointer;font-weight:600;}')
        ..writeln('</style></head><body><div class="card">')
        ..writeln('<h2>My File Manager • PC Bridge</h2>')
        ..writeln('<p style="color:#6b7280;font-size:13px;">Path: $reqPath</p>')
        ..writeln('<div class="up"><input type="file" id="f"><button onclick="up()">Upload to This Folder</button><span id="st"></span></div>')
        ..writeln('<script>async function up(){const f=document.getElementById("f").files[0];if(!f)return;document.getElementById("st").innerText="Uploading...";await fetch("/upload?dir=${Uri.encodeComponent(targetPath)}&name="+encodeURIComponent(f.name),{method:"POST",body:f});location.reload();}</script>');

      if (reqPath != '/') {
        final parentPath = reqPath.substring(0, reqPath.lastIndexOf('/'));
        html.writeln('<a href="${parentPath.isEmpty ? '/' : parentPath}">⬆️ Parent Folder</a>');
      }

      if (await dir.exists()) {
        final entries = dir.listSync();
        entries.sort((a, b) {
          final ad = a is Directory;
          final bd = b is Directory;
          if (ad != bd) return ad ? -1 : 1;
          return a.path.toLowerCase().compareTo(b.path.toLowerCase());
        });
        for (final entity in entries) {
          final name = entity.path.split('/').last;
          if (name.startsWith('.')) continue;
          final link = reqPath == '/' ? '/$name' : '$reqPath/$name';
          final isDir = entity is Directory;
          final meta = isDir
              ? 'Folder'
              : FileService.formatBytes((entity as File).lengthSync());
          html.writeln(
              '<a href="${Uri.encodeFull(link)}"><span>${isDir ? "📁" : "📄"} ${const HtmlEscape().convert(name)}</span><span style="color:#8c939d;font-size:12px;">$meta</span></a>');
        }
      }
      html.writeln('</div></body></html>');
      request.response.headers.contentType = ContentType.html;
      request.response.write(html.toString());
      await request.response.close();
    });

    setState(() {
      _server = server;
      _serverUrl = 'http://$ip:8080';
      _running = true;
    });
  }

  @override
  void dispose() {
    _server?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage on PC',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ActionCard(
              icon: Icons.desktop_mac_rounded,
              iconBg: const Color(0xFF0288D1),
              title: 'FTP / Wi-Fi Server',
              subtitle: _running ? 'Active: $_serverUrl' : 'View files on PC',
              onTap: _toggleServer,
            ),
            const SizedBox(height: 12),
            ActionCard(
              icon: Icons.lan_rounded,
              iconBg: const Color(0xFF039BE5),
              title: 'Local Network',
              subtitle: 'Connect your PC with your mobile (Download + Upload)',
              onTap: _toggleServer,
            ),
            if (_running && _serverUrl != null) ...[
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.wifi_tethering_rounded,
                        size: 46, color: Color(0xFF4F6EF7)),
                    const SizedBox(height: 10),
                    const Text(
                      'Open this link in your Laptop/PC Browser:',
                      style: TextStyle(color: Color(0xFF6B7280)),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      _serverUrl!,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4F6EF7),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _serverUrl!));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('URL Copied!')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('Copy URL'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _toggleServer,
                          child: const Text('Stop Server'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
