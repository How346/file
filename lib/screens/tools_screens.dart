import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/file_service.dart';
import '../widgets/common_widgets.dart';
import 'folder_browser_screen.dart';
import 'manage_on_pc_screen.dart';
import 'scanner_screen.dart';

// ==========================================
// TOOLS HUB TAB
// ==========================================
class ToolsHubScreen extends StatelessWidget {
  final StorageInfo storageInfo;
  final List<Directory> externalDrives;

  const ToolsHubScreen({
    super.key,
    required this.storageInfo,
    required this.externalDrives,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Tools',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(title: 'Productivity & Transfer'),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.document_scanner_outlined,
            iconBg: const Color(0xFF039BE5),
            title: 'Document Scanner & PDF',
            subtitle: 'Multi-page camera scan & Gallery to PDF',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ScannerScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.desktop_windows_rounded,
            iconBg: const Color(0xFF0288D1),
            title: 'Manage on PC',
            subtitle: 'Wi-Fi File Server with Upload & Download',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ManageOnPcScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.usb_rounded,
            iconBg: const Color(0xFF2E9E5B),
            title: 'Other Storage (OTG & Cloud)',
            subtitle: externalDrives.isEmpty
                ? 'USB OTG & Cloud drives'
                : 'Connected: ${externalDrives.first.path.split('/').last}',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    OtherStorageScreen(externalDrives: externalDrives),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Privacy & Organization'),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.lock_rounded,
            iconBg: const Color(0xFF6B84F8),
            title: 'Safe Folder Vault',
            subtitle: 'PIN-locked private storage',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SafeFolderScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.star_rounded,
            iconBg: const Color(0xFFFBC02D),
            title: 'Starred Items',
            subtitle: 'Quick access to favourite files',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StarredScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.delete_outline_rounded,
            iconBg: const Color(0xFFE53935),
            title: 'Trash / Recycle Bin',
            subtitle: 'Restore recently deleted files',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TrashScreen()),
            ),
          ),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.settings_rounded,
            iconBg: const Color(0xFF546E7A),
            title: 'App Settings',
            subtitle: 'Theme, Hidden Files, Safe Folder PIN',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SettingsScreen(storageInfo: storageInfo),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// SEARCH SCREEN
// ==========================================
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  List<FileSystemEntity> _results = [];
  String _filter = 'All';

  void _search(String query) {
    if (query.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    final q = query.toLowerCase();
    final List<FileSystemEntity> matches = [];
    void walk(Directory dir, int depth) {
      if (depth > 3 || matches.length > 120) return;
      try {
        for (final e in dir.listSync(followLinks: false)) {
          final name = e.path.split('/').last;
          if (name.startsWith('.')) continue;
          if (name.toLowerCase().contains(q)) {
            if (_matchesFilter(e)) matches.add(e);
          }
          if (e is Directory) walk(e, depth + 1);
        }
      } catch (_) {}
    }

    walk(Directory(FileService.internalRoot), 0);
    setState(() => _results = matches);
  }

  bool _matchesFilter(FileSystemEntity e) {
    if (_filter == 'All') return true;
    if (e is Directory) return _filter == 'Folders';
    final p = e.path.toLowerCase();
    if (_filter == 'Images') return FileService.isImageFile(p);
    if (_filter == 'Videos') return FileService.isVideoFile(p);
    if (_filter == 'Docs') {
      return p.endsWith('.pdf') || p.endsWith('.doc') || p.endsWith('.docx');
    }
    if (_filter == 'APK') return p.endsWith('.apk');
    return true;
  }

  @override
  Widget build(BuildContext context) {
    const chips = ['All', 'Folders', 'Images', 'Videos', 'Docs', 'APK'];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            onChanged: _search,
            decoration: InputDecoration(
              hintText: 'Search files & folders...',
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              suffixIcon: _ctrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _ctrl.clear();
                        _search('');
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: chips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final c = chips[idx];
                return ChoiceChip(
                  label: Text(c),
                  selected: _filter == c,
                  onSelected: (_) {
                    setState(() => _filter = c);
                    _search(_ctrl.text);
                  },
                );
              },
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: _results.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 74),
              itemBuilder: (_, i) {
                final item = _results[i];
                final isDir = item is Directory;
                final dateStr =
                    DateFormat('dd/MM/yyyy').format(item.statSync().modified);
                return ListTile(
                  leading: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isDir
                          ? Icons.folder_rounded
                          : FileService.getIconForFile(item.path),
                      color: isDir
                          ? const Color(0xFFFFCA28)
                          : FileService.getColorForFile(item.path),
                      size: 28,
                    ),
                  ),
                  title: Text(item.path.split('/').last,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(dateStr),
                  onTap: () {
                    if (isDir) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FolderBrowserScreen(
                            title: item.path.split('/').last,
                            initialPath: item.path,
                          ),
                        ),
                      );
                    } else {
                      OpenFilex.open(item.path);
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// OTHER STORAGE SCREEN (OTG + Cloud)
// ==========================================
class OtherStorageScreen extends StatelessWidget {
  final List<Directory> externalDrives;
  const OtherStorageScreen({super.key, required this.externalDrives});

  @override
  Widget build(BuildContext context) {
    final hasOtg = externalDrives.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Other Storage',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(title: 'External Storage'),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.usb_rounded,
            iconBg: const Color(0xFF546E7A),
            title: 'OTG',
            subtitle: hasOtg
                ? 'Connected: ${externalDrives.first.path.split('/').last}'
                : 'Not Inserted',
            trailing: IconButton(
              icon: const Icon(Icons.info_outline, color: Color(0xFF6B7280)),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('USB OTG Safe Transfer'),
                    content: const Text(
                      '1. Enable OTG in Android Settings if required.\n'
                      '2. Plug in your USB Pen Drive.\n'
                      '3. Copy/Move uses Chunked Flushing so large videos and APKs never corrupt.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Got it'),
                      ),
                    ],
                  ),
                );
              },
            ),
            onTap: () {
              if (hasOtg) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FolderBrowserScreen(
                      title: 'USB OTG Storage',
                      initialPath: externalDrives.first.path,
                    ),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Insert USB OTG Pen Drive & pull to refresh')),
                );
              }
            },
          ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'Cloud Storage'),
          const SizedBox(height: 10),
          ActionCard(
            icon: Icons.add_to_drive_rounded,
            iconBg: const Color(0xFF34A853),
            title: 'Google Drive',
            subtitle: 'Not signed in',
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('Use Google Drive app or Android SAF to sync')),
            ),
          ),
          const SizedBox(height: 12),
          ActionCard(
            icon: Icons.cloud_queue_rounded,
            iconBg: const Color(0xFF0061FF),
            title: 'Dropbox',
            subtitle: 'Not signed in',
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Dropbox cloud sync ready')),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// PRO CLEANUP & ANALYZER (Large Files + Duplicates + Empty Folders)
// ==========================================
class FilesCleanupScreen extends StatefulWidget {
  final StorageInfo storageInfo;
  final bool embedded;

  const FilesCleanupScreen({
    super.key,
    required this.storageInfo,
    this.embedded = false,
  });

  @override
  State<FilesCleanupScreen> createState() => _FilesCleanupScreenState();
}

class _FilesCleanupScreenState extends State<FilesCleanupScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  List<File> _largeFiles = [];
  List<DuplicateGroup> _duplicates = [];
  List<Directory> _emptyDirs = [];
  bool _scanning = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _runFullScan();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _runFullScan() async {
    setState(() => _scanning = true);
    final List<File> large = [];
    void scan(Directory dir, int depth) {
      if (depth > 3) return;
      try {
        for (final e in dir.listSync(followLinks: false)) {
          final name = e.path.split('/').last;
          if (name.startsWith('.') || name == 'Android') continue;
          if (e is Directory) {
            scan(e, depth + 1);
          } else if (e is File && e.lengthSync() > 10 * 1024 * 1024) {
            large.add(e);
          }
        }
      } catch (_) {}
    }

    scan(Directory(FileService.internalRoot), 0);
    large.sort((a, b) => b.lengthSync().compareTo(a.lengthSync()));

    final dups = await FileService.findDuplicateFiles();
    final empties = await FileService.findEmptyFolders();

    if (mounted) {
      setState(() {
        _largeFiles = large;
        _duplicates = dups;
        _emptyDirs = empties;
        _scanning = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final percent = (widget.storageInfo.usedRatio * 100).toStringAsFixed(1);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Storage Cleaner',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _runFullScan,
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: const Color(0xFF4F6EF7),
          labelColor: const Color(0xFF4F6EF7),
          tabs: [
            Tab(text: 'Large (${_largeFiles.length})'),
            Tab(text: 'Duplicates (${_duplicates.length})'),
            Tab(text: 'Empty (${_emptyDirs.length})'),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Internal Storage Used',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    Text('$percent%',
                        style: const TextStyle(
                            color: Color(0xFF00897B),
                            fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: widget.storageInfo.usedRatio,
                    minHeight: 9,
                    backgroundColor: const Color(0xFF00897B).withAlpha(38),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF00897B)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.storageInfo.formattedSummary} • Free: ${FileService.formatBytes(widget.storageInfo.freeBytes)}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF8C939D)),
                ),
              ],
            ),
          ),
          Expanded(
            child: _scanning
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabCtrl,
                    children: [
                      // 1. Large Files
                      _largeFiles.isEmpty
                          ? const Center(child: Text('No large files (>10MB) found!'))
                          : ListView.separated(
                              itemCount: _largeFiles.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final f = _largeFiles[i];
                                return ListTile(
                                  leading: Icon(FileService.getIconForFile(f.path),
                                      color: FileService.getColorForFile(f.path)),
                                  title: Text(f.path.split('/').last,
                                      maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: Text(
                                      FileService.formatBytes(f.lengthSync())),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.redAccent),
                                    onPressed: () async {
                                      await FileService.moveToTrash(f);
                                      _runFullScan();
                                    },
                                  ),
                                  onTap: () => OpenFilex.open(f.path),
                                );
                              },
                            ),

                      // 2. Duplicate Files
                      _duplicates.isEmpty
                          ? const Center(child: Text('No duplicate files detected!'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _duplicates.length,
                              itemBuilder: (_, idx) {
                                final g = _duplicates[idx];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ExpansionTile(
                                    title: Text(
                                      '${g.files.first.path.split('/').last} (${g.files.length} copies)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14),
                                    ),
                                    subtitle: Text(
                                        'Each: ${FileService.formatBytes(g.sizeBytes)}'),
                                    children: g.files.map((f) {
                                      return ListTile(
                                        dense: true,
                                        title: Text(f.path,
                                            style: const TextStyle(fontSize: 12)),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.delete_outline,
                                              color: Colors.redAccent, size: 20),
                                          onPressed: () async {
                                            await FileService.moveToTrash(f);
                                            _runFullScan();
                                          },
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                );
                              },
                            ),

                      // 3. Empty Folders
                      _emptyDirs.isEmpty
                          ? const Center(child: Text('No empty folders found!'))
                          : Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 6),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF00897B),
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () async {
                                        for (final d in _emptyDirs) {
                                          try {
                                            await d.delete();
                                          } catch (_) {}
                                        }
                                        _runFullScan();
                                      },
                                      icon: const Icon(Icons.cleaning_services),
                                      label: Text(
                                          'Clean All ${_emptyDirs.length} Empty Folders'),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ListView.separated(
                                    itemCount: _emptyDirs.length,
                                    separatorBuilder: (_, __) =>
                                        const Divider(height: 1),
                                    itemBuilder: (_, idx) => ListTile(
                                      leading: const Icon(Icons.folder_outlined,
                                          color: Color(0xFFFFCA28)),
                                      title: Text(
                                          _emptyDirs[idx].path.split('/').last),
                                      subtitle: Text(_emptyDirs[idx].path,
                                          style: const TextStyle(fontSize: 11.5)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// STARRED SCREEN
// ==========================================
class StarredScreen extends StatefulWidget {
  const StarredScreen({super.key});

  @override
  State<StarredScreen> createState() => _StarredScreenState();
}

class _StarredScreenState extends State<StarredScreen> {
  List<String> _paths = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FileService.getStarredPaths();
    setState(() => _paths = list);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Starred')),
      body: _paths.isEmpty
          ? const Center(child: Text('No starred files yet'))
          : ListView.separated(
              itemCount: _paths.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final p = _paths[i];
                return ListTile(
                  leading: const Icon(Icons.star_rounded,
                      color: Color(0xFFFBC02D)),
                  title: Text(p.split('/').last),
                  subtitle: Text(p, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () async {
                      await FileService.toggleStarred(p);
                      _load();
                    },
                  ),
                  onTap: () => OpenFilex.open(p),
                );
              },
            ),
    );
  }
}

// ==========================================
// SAFE FOLDER VAULT (CUSTOM KEYPAD PIN UI)
// ==========================================
class SafeFolderScreen extends StatefulWidget {
  final bool resetMode;
  const SafeFolderScreen({super.key, this.resetMode = false});

  @override
  State<SafeFolderScreen> createState() => _SafeFolderScreenState();
}

class _SafeFolderScreenState extends State<SafeFolderScreen> {
  String _enteredPin = '';
  bool _unlocked = false;
  String? _savedPin;
  List<FileSystemEntity> _vaultItems = [];

  @override
  void initState() {
    super.initState();
    _loadPin();
  }

  Future<void> _loadPin() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _savedPin = widget.resetMode ? null : prefs.getString('safe_pin');
    });
  }

  Future<void> _loadVaultItems() async {
    final dir = await FileService.getSafeVaultDir();
    setState(() => _vaultItems = dir.listSync());
  }

  Future<void> _onDigitTap(String digit) async {
    HapticFeedback.lightImpact();
    if (_enteredPin.length >= 4) return;
    setState(() => _enteredPin += digit);
    if (_enteredPin.length == 4) {
      await _verifyOrSetPin();
    }
  }

  Future<void> _verifyOrSetPin() async {
    final messenger = ScaffoldMessenger.of(context);
    final prefs = await SharedPreferences.getInstance();
    if (_savedPin == null) {
      await prefs.setString('safe_pin', _enteredPin);
      if (!mounted) return;
      setState(() {
        _savedPin = _enteredPin;
        _unlocked = true;
        _enteredPin = '';
      });
      _loadVaultItems();
    } else if (_savedPin == _enteredPin) {
      if (!mounted) return;
      setState(() {
        _unlocked = true;
        _enteredPin = '';
      });
      _loadVaultItems();
    } else {
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      setState(() => _enteredPin = '');
      messenger.showSnackBar(
        const SnackBar(content: Text('Incorrect PIN — Try again')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Safe Folder Vault')),
      body: !_unlocked
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F6EF7).withAlpha(28),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_rounded,
                      size: 36, color: Color(0xFF4F6EF7)),
                ),
                const SizedBox(height: 16),
                Text(
                  _savedPin == null
                      ? 'Create a 4-Digit PIN'
                      : 'Enter Your Safe PIN',
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (idx) {
                    final filled = idx < _enteredPin.length;
                    return Container(
                      width: 18,
                      height: 18,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled
                            ? const Color(0xFF4F6EF7)
                            : Colors.grey.withAlpha(65),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: 270,
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 18,
                    children: [
                      for (var i = 1; i <= 9; i++)
                        _PinKey(label: '$i', onTap: () => _onDigitTap('$i')),
                      const SizedBox.shrink(),
                      _PinKey(label: '0', onTap: () => _onDigitTap('0')),
                      InkWell(
                        borderRadius: BorderRadius.circular(40),
                        onTap: () {
                          if (_enteredPin.isNotEmpty) {
                            setState(() => _enteredPin = _enteredPin.substring(
                                0, _enteredPin.length - 1));
                          }
                        },
                        child: const Center(
                          child: Icon(Icons.backspace_outlined, size: 24),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : _vaultItems.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Safe Folder is empty.\nOpen any folder → tap 3-dots on a file → "Move to Safe Folder".',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF8C939D)),
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: _vaultItems.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final f = _vaultItems[idx] as File;
                    final name = f.path.split('/').last;
                    return ListTile(
                      leading: Icon(FileService.getIconForFile(f.path),
                          color: const Color(0xFF6B84F8)),
                      title: Text(name),
                      subtitle: Text(FileService.formatBytes(f.lengthSync())),
                      trailing: IconButton(
                        icon: const Icon(Icons.restore_rounded),
                        tooltip: 'Restore to Downloads',
                        onPressed: () async {
                          final dest =
                              '${FileService.internalRoot}/Download/$name';
                          await f.copy(dest);
                          await f.delete();
                          _loadVaultItems();
                        },
                      ),
                      onTap: () => OpenFilex.open(f.path),
                    );
                  },
                ),
    );
  }
}

class _PinKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PinKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// TRASH SCREEN
// ==========================================
class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  List<FileSystemEntity> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FileService.getTrashItems();
    setState(() => _items = list);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trash'),
        actions: [
          if (_items.isNotEmpty)
            TextButton(
              onPressed: () async {
                for (final e in _items) {
                  await e.delete(recursive: true);
                }
                _load();
              },
              child: const Text('Empty Trash',
                  style: TextStyle(color: Colors.redAccent)),
            ),
        ],
      ),
      body: _items.isEmpty
          ? const Center(child: Text('Trash is empty'))
          : ListView.separated(
              itemCount: _items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, idx) {
                final item = _items[idx];
                final name = item.path.split('/').last;
                return ListTile(
                  leading: const Icon(Icons.delete_outline,
                      color: Color(0xFF4F6EF7)),
                  title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.restore_rounded,
                            color: Colors.green),
                        onPressed: () async {
                          await FileService.restoreFromTrash(item);
                          _load();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_forever,
                            color: Colors.redAccent),
                        onPressed: () async {
                          await item.delete(recursive: true);
                          _load();
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

// ==========================================
// SETTINGS SCREEN
// ==========================================
class SettingsScreen extends StatelessWidget {
  final StorageInfo storageInfo;
  const SettingsScreen({super.key, required this.storageInfo});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          const _SettingsGroupLabel('General'),
          _SettingsTile(
            icon: Icons.pie_chart_outline_rounded,
            title: 'Analyze Storage',
            subtitle:
                'Analyze and manage your phone storage (${storageInfo.formattedSummary})',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => FilesCleanupScreen(storageInfo: storageInfo),
              ),
            ),
          ),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: AppSettings.themeMode,
            builder: (_, mode, __) {
              final label = mode == ThemeMode.light
                  ? 'Light'
                  : mode == ThemeMode.dark
                      ? 'Dark'
                      : 'System Default';
              return _SettingsTile(
                icon: Icons.wb_sunny_outlined,
                title: 'Theme',
                subtitle: label,
                onTap: () => _showThemeDialog(context),
              );
            },
          ),
          ValueListenableBuilder<String>(
            valueListenable: AppSettings.language,
            builder: (_, lang, __) => _SettingsTile(
              icon: Icons.translate_rounded,
              title: 'Language',
              subtitle: lang,
              onTap: () {
                final next = lang == 'English' ? 'हिन्दी' : 'English';
                AppSettings.setLanguage(next);
              },
            ),
          ),
          _SettingsTile(
            icon: Icons.feedback_outlined,
            title: 'Feedback',
            subtitle: 'Your feedback would be great appreciate',
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Thank you for using My File Manager!')),
            ),
          ),
          const SizedBox(height: 16),
          const _SettingsGroupLabel('Safe Folder'),
          _SettingsTile(
            icon: Icons.folder_shared_outlined,
            title: 'Set Preference',
            subtitle: 'Reset pin or configure safe folder',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const SafeFolderScreen(resetMode: true),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SettingsGroupLabel('File Manager'),
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.showHiddenFiles,
            builder: (_, showHidden, __) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.list_alt_rounded,
                  color: Color(0xFF4F6EF7), size: 26),
              title: const Text('Show Hidden Files',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500)),
              subtitle: const Text('Display dotfiles & system folders',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF8C939D))),
              value: showHidden,
              onChanged: (v) => AppSettings.setShowHidden(v),
            ),
          ),
          _SettingsTile(
            icon: Icons.delete_outline_rounded,
            title: 'Trash',
            subtitle: 'Recently deleted items are found here',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TrashScreen()),
            ),
          ),
          const SizedBox(height: 16),
          const _SettingsGroupLabel('About'),
          _SettingsTile(
            icon: Icons.send_outlined,
            title: 'Share',
            subtitle: 'Share with friends & family',
            onTap: () => Share.share('Check out My File Manager Pro App!'),
          ),
          _SettingsTile(
            icon: Icons.thumb_up_outlined,
            title: 'Rate',
            subtitle: 'Please rate your experience',
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Thanks for your 5-star support!')),
            ),
          ),
          _SettingsTile(
            icon: Icons.lock_outline_rounded,
            title: 'Privacy',
            subtitle: '100% Offline • Zero Tracking • Local Storage Only',
            onTap: () {},
          ),
        ],
      ),
    );
  }

  void _showThemeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Choose Theme'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              AppSettings.setTheme(ThemeMode.system);
              Navigator.pop(ctx);
            },
            child: const Text('System Default'),
          ),
          SimpleDialogOption(
            onPressed: () {
              AppSettings.setTheme(ThemeMode.light);
              Navigator.pop(ctx);
            },
            child: const Text('Light Mode'),
          ),
          SimpleDialogOption(
            onPressed: () {
              AppSettings.setTheme(ThemeMode.dark);
              Navigator.pop(ctx);
            },
            child: const Text('Dark Mode'),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroupLabel extends StatelessWidget {
  final String text;
  const _SettingsGroupLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, color: Color(0xFF8C939D)),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: const Color(0xFF4F6EF7), size: 26),
      title: Text(title,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF8C939D))),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFF9CA3AF)),
      onTap: onTap,
    );
  }
}
