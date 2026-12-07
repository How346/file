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

      // File Upload Endpoint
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

      // Create Folder Endpoint
      if (request.method == 'POST' && reqPath == '/mkdir') {
        final targetDirPath =
            request.uri.queryParameters['dir'] ?? FileService.internalRoot;
        final folderName = request.uri.queryParameters['name'] ?? '';
        if (folderName.isNotEmpty) {
          await Directory('$targetDirPath/$folderName').create(recursive: true);
        }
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
        ..writeln('<title>My File Manager Pro • PC Bridge</title>')
        ..writeln('<style>')
        ..writeln('body{font-family:system-ui,-apple-system,sans-serif;background:#0f172a;color:#e2e8f0;margin:0;padding:24px;}')
        ..writeln('.card{max-width:920px;margin:auto;background:#1e293b;border-radius:20px;padding:24px;box-shadow:0 20px 50px rgba(0,0,0,.35);}')
        ..writeln('h2{margin:0 0 6px;color:#818cf8;display:flex;justify-content:space-between;align-items:center;}')
        ..writeln('.bar{display:flex;flex-wrap:wrap;gap:10px;background:#0f172a;padding:14px;border-radius:14px;margin:16px 0;align-items:center;}')
        ..writeln('input[type=file]{color:#cbd5e1;}')
        ..writeln('button{background:#4f6ef7;color:#fff;border:none;padding:9px 16px;border-radius:10px;cursor:pointer;font-weight:600;}')
        ..writeln('button:hover{background:#3b5bdb;}')
        ..writeln('a{display:flex;justify-content:space-between;padding:12px 14px;text-decoration:none;color:#f1f5f9;border-bottom:1px solid #334155;border-radius:10px;transition:.15s;}')
        ..writeln('a:hover{background:#334155;}')
        ..writeln('.meta{color:#94a3b8;font-size:12.5px;}')
        ..writeln('</style></head><body><div class="card">')
        ..writeln('<h2><span>My File Manager Pro • PC Bridge</span><button onclick="mk()">+ New Folder</button></h2>')
        ..writeln('<div class="meta">Current Path: $reqPath</div>')
        ..writeln('<div class="bar"><input type="file" id="f" multiple><button onclick="up()">Upload Selected Files</button><span id="st" class="meta"></span></div>')
        ..writeln('<script>')
        ..writeln('async function up(){const files=document.getElementById("f").files;if(!files.length)return;for(let i=0;i<files.length;i++){document.getElementById("st").innerText="Uploading "+(i+1)+"/"+files.length+": "+files[i].name;await fetch("/upload?dir=${Uri.encodeComponent(targetPath)}&name="+encodeURIComponent(files[i].name),{method:"POST",body:files[i]});}location.reload();}')
        ..writeln('async function mk(){const n=prompt("New folder name:");if(!n)return;await fetch("/mkdir?dir=${Uri.encodeComponent(targetPath)}&name="+encodeURIComponent(n),{method:"POST"});location.reload();}')
        ..writeln('</script>');

      if (reqPath != '/') {
        final parentPath = reqPath.substring(0, reqPath.lastIndexOf('/'));
        html.writeln('<a href="${parentPath.isEmpty ? '/' : parentPath}"><span>⬆️ Parent Folder</span><span class="meta">Back</span></a>');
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
              '<a href="${Uri.encodeFull(link)}"><span>${isDir ? "📁" : "📄"} ${const HtmlEscape().convert(name)}</span><span class="meta">$meta</span></a>');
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
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ActionCard(
              icon: Icons.desktop_mac_rounded,
              iconBg: const Color(0xFF0288D1),
              title: 'Wi-Fi File Server',
              subtitle: _running ? 'Active: $_serverUrl' : 'View & download files on PC',
              onTap: _toggleServer,
            ),
            const SizedBox(height: 12),
            ActionCard(
              icon: Icons.lan_rounded,
              iconBg: const Color(0xFF039BE5),
              title: 'Local Network Bridge',
              subtitle: 'Multi-file Upload, Create Folder & Download',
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
