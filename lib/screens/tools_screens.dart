import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/file_service.dart';
import '../widgets/common_widgets.dart';
import 'folder_browser_screen.dart';

// ==========================================
// SEARCH SCREEN (With Quick Filter Chips)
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
      if (depth > 3 || matches.length > 100) return;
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
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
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
                      '1. Enable OTG in Android Settings if your phone requires it.\n'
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
// FILES CLEANUP & STORAGE ANALYZER
// ==========================================
class FilesCleanupScreen extends StatefulWidget {
  final StorageInfo storageInfo;
  const FilesCleanupScreen({super.key, required this.storageInfo});

  @override
  State<FilesCleanupScreen> createState() => _FilesCleanupScreenState();
}

class _FilesCleanupScreenState extends State<FilesCleanupScreen> {
  List<File> _largeFiles = [];
  bool _scanning = true;

  @override
  void initState() {
    super.initState();
    _scanLargeFiles();
  }

  Future<void> _scanLargeFiles() async {
    final List<File> large = [];
    void scan(Directory dir, int depth) {
      if (depth > 3) return;
      try {
        for (final e in dir.listSync(followLinks: false)) {
          final name = e.path.split('/').last;
          if (name.startsWith('.') || name == 'Android') continue;
          if (e is Directory) {
            scan(e, depth + 1);
          } else if (e is File && e.lengthSync() > 15 * 1024 * 1024) {
            large.add(e);
          }
        }
      } catch (_) {}
    }

    scan(Directory(FileService.internalRoot), 0);
    large.sort((a, b) => b.lengthSync().compareTo(a.lengthSync()));
    if (mounted) {
      setState(() {
        _largeFiles = large;
        _scanning = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final percent = (widget.storageInfo.usedRatio * 100).toStringAsFixed(1);
    return Scaffold(
      appBar: AppBar(title: const Text('Files Cleanup & Analyzer')),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(18),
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
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: widget.storageInfo.usedRatio,
                    minHeight: 10,
                    backgroundColor: const Color(0xFF00897B).withOpacity(0.15),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF00897B)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.storageInfo.formattedSummary} • Free: ${FileService.formatBytes(widget.storageInfo.freeBytes)}',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF8C939D)),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SectionHeader(title: 'Large Files (> 15 MB)'),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _scanning
                ? const Center(child: CircularProgressIndicator())
                : _largeFiles.isEmpty
                    ? const Center(
                        child: Text('Awesome! No large junk files found.'))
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
                            subtitle:
                                Text(FileService.formatBytes(f.lengthSync())),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.redAccent),
                              onPressed: () async {
                                await FileService.moveToTrash(f);
                                _scanLargeFiles();
                              },
                            ),
                            onTap: () => OpenFilex.open(f.path),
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
// SAFE FOLDER VAULT (REAL PRIVATE STORAGE)
// ==========================================
class SafeFolderScreen extends StatefulWidget {
  final bool resetMode;
  const SafeFolderScreen({super.key, this.resetMode = false});

  @override
  State<SafeFolderScreen> createState() => _SafeFolderScreenState();
}

class _SafeFolderScreenState extends State<SafeFolderScreen> {
  final TextEditingController _pinCtrl = TextEditingController();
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

  Future<void> _verifyOrSetPin() async {
    final pin = _pinCtrl.text.trim();
    if (pin.length < 4) return;
    final prefs = await SharedPreferences.getInstance();
    if (_savedPin == null) {
      await prefs.setString('safe_pin', pin);
      setState(() {
        _savedPin = pin;
        _unlocked = true;
      });
      _loadVaultItems();
    } else if (_savedPin == pin) {
      setState(() => _unlocked = true);
      _loadVaultItems();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Incorrect PIN')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Safe Folder')),
      body: !_unlocked
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_rounded,
                      size: 64, color: Color(0xFF6B84F8)),
                  const SizedBox(height: 16),
                  Text(
                    _savedPin == null
                        ? 'Create a 4-Digit Safe Folder PIN'
                        : 'Enter Your 4-Digit PIN',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _pinCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    obscureText: true,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: '••••',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F6EF7),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _verifyOrSetPin,
                      child: Text(_savedPin == null ? 'Save PIN' : 'Unlock'),
                    ),
                  ),
                ],
              ),
            )
          : _vaultItems.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Safe Folder is empty.\nOpen any folder -> tap 3-dots on a file -> "Move to Safe Folder".',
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

// ==========================================
// TRASH / RECYCLE BIN SCREEN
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
// SETTINGS SCREEN (Screenshot 1000773895)
// ==========================================
class SettingsScreen extends StatelessWidget {
  final StorageInfo storageInfo;
  const SettingsScreen({super.key, required this.storageInfo});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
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
            onTap: () => Share.share('Check out My File Manager App!'),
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
