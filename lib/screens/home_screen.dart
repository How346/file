import 'dart:io';
import 'package:flutter/material.dart';
import '../services/file_service.dart';
import '../widgets/common_widgets.dart';
import 'category_files_screen.dart';
import 'folder_browser_screen.dart';
import 'manage_on_pc_screen.dart';
import 'scanner_screen.dart';
import 'tools_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _hasPermission = false;
  List<Directory> _externalDrives = [];
  StorageInfo _storageInfo = const StorageInfo(
    totalBytes: 128 * 1024 * 1024 * 1024,
    usedBytes: 7645041786,
    freeBytes: 120 * 1024 * 1024 * 1024,
  );

  @override
  void initState() {
    super.initState();
    _initStorage();
  }

  Future<void> _initStorage() async {
    final granted = await FileService.hasStoragePermission();
    setState(() => _hasPermission = granted);
    if (!granted && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showPermissionBottomSheet();
      });
    } else {
      _refreshStorage();
    }
  }

  Future<void> _refreshStorage() async {
    final info = await FileService.getInternalStorageInfo();
    final drives = await FileService.getExternalDrives();
    if (mounted) {
      setState(() {
        _storageInfo = info;
        _externalDrives = drives;
      });
    }
  }

  void _showPermissionBottomSheet() {
    bool toggleState = true;
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Storage Permission',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Due to system restrictions. All files Access\nPermission is required',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF7B818F),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1F242D)
                          : const Color(0xFFF3F5FA),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 32,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFB300),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Center(
                                child: Icon(Icons.more_horiz,
                                    color: Colors.white, size: 18),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              'File Manager',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF2A303C)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Allow Access to all Files',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                              Switch(
                                value: toggleState,
                                activeColor: Colors.white,
                                activeTrackColor: const Color(0xFF4F6EF7),
                                onChanged: (v) =>
                                    setModalState(() => toggleState = v),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F6EF7),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                        elevation: 0,
                      ),
                      onPressed: () async {
                        final ok =
                            await FileService.requestAllFilesPermission();
                        if (ctx.mounted) Navigator.pop(ctx);
                        setState(() => _hasPermission = ok);
                        _refreshStorage();
                      },
                      child: const Text(
                        'Allow Permission',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openCategory(String title, List<String> extensions) {
    if (!_hasPermission) {
      _showPermissionBottomSheet();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryFilesScreen(
          title: title,
          extensions: extensions,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final cardColor = Theme.of(context).cardColor;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            children: [
              const TextSpan(
                text: 'File ',
                style: TextStyle(color: Color(0xFF4F6EF7)),
              ),
              TextSpan(
                text: 'Manager',
                style: TextStyle(color: onSurface),
              ),
            ],
          ),
        ),
        actions: [
          InkWell(
            onTap: () {
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Row(
                    children: [
                      Icon(Icons.workspace_premium, color: Color(0xFFFBC02D)),
                      SizedBox(width: 8),
                      Text('Pro Edition Unlocked'),
                    ],
                  ),
                  content: const Text(
                    'All premium tools are enabled 100% offline & ad-free:\n\n'
                    '• Safe Chunked OTG Transfer\n'
                    '• Built-in Wi-Fi PC Server (Upload + Download)\n'
                    '• Multi-page Document Scanner & PDF Creator\n'
                    '• ZIP Compress & Extract\n'
                    '• PIN-Protected Safe Vault & Trash Restore',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Awesome'),
                    ),
                  ],
                ),
              );
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFFCA28), Color(0xFFF59E0B)],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.workspace_premium,
                  color: Colors.white, size: 19),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: Icon(Icons.search_rounded, size: 26, color: onSurface),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
          IconButton(
            icon: Icon(Icons.settings_outlined, size: 25, color: onSurface),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SettingsScreen(storageInfo: _storageInfo),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshStorage,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
          children: [
            // Top 6 Category Card
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _CategoryItem(
                        label: 'Images',
                        icon: Icons.image_outlined,
                        color: const Color(0xFF1B8A4B),
                        onTap: () => _openCategory('All Images',
                            ['.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp']),
                      ),
                      _CategoryItem(
                        label: 'Videos',
                        icon: Icons.play_circle_outline,
                        color: const Color(0xFF0288D1),
                        onTap: () => _openCategory('All Videos',
                            ['.mp4', '.mkv', '.avi', '.mov', '.3gp', '.webm']),
                      ),
                      _CategoryItem(
                        label: 'Audio',
                        icon: Icons.music_note_rounded,
                        color: const Color(0xFFF46A25),
                        onTap: () => _openCategory('All Audio',
                            ['.mp3', '.wav', '.m4a', '.aac', '.ogg', '.flac']),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _CategoryItem(
                        label: 'Document',
                        icon: Icons.description_outlined,
                        color: const Color(0xFF6B5CE7),
                        onTap: () => _openCategory('Documents', [
                          '.pdf',
                          '.doc',
                          '.docx',
                          '.xls',
                          '.xlsx',
                          '.txt',
                          '.ppt',
                          '.pptx'
                        ]),
                      ),
                      _CategoryItem(
                        label: 'Download',
                        icon: Icons.arrow_circle_down_outlined,
                        color: const Color(0xFF1565C0),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const FolderBrowserScreen(
                              title: 'Download',
                              initialPath: '/storage/emulated/0/Download',
                            ),
                          ),
                        ),
                      ),
                      _CategoryItem(
                        label: 'Zip/APK',
                        icon: Icons.android_rounded,
                        color: const Color(0xFFE91E63),
                        onTap: () => _openCategory(
                            'Zip & APK', ['.zip', '.rar', '.7z', '.apk']),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionHeader(title: 'All Storage'),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.85,
              children: [
                _DashboardTile(
                  icon: Icons.smartphone_rounded,
                  iconBg: const Color(0xFF1976D2),
                  title: 'Internal',
                  subtitle: _storageInfo.formattedSummary,
                  progress: _storageInfo.usedRatio,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FolderBrowserScreen(
                        title: 'Internal Storage',
                        initialPath: FileService.internalRoot,
                      ),
                    ),
                  ),
                ),
                _DashboardTile(
                  icon: Icons.sd_storage_rounded,
                  iconBg: const Color(0xFFEC407A),
                  title: 'SD Card',
                  subtitle: _externalDrives.isEmpty
                      ? 'Not inserted'
                      : _externalDrives.first.path.split('/').last,
                  onTap: () {
                    if (_externalDrives.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FolderBrowserScreen(
                            title: 'SD Card / USB',
                            initialPath: _externalDrives.first.path,
                          ),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('No SD Card / External drive detected')),
                      );
                    }
                  },
                ),
                _DashboardTile(
                  icon: Icons.document_scanner_outlined,
                  iconBg: const Color(0xFF039BE5),
                  title: 'Scanner',
                  subtitle: 'Smart Scanning',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ScannerScreen()),
                  ),
                ),
                _DashboardTile(
                  icon: Icons.dns_rounded,
                  iconBg: const Color(0xFF2E9E5B),
                  title: 'Other Storage',
                  subtitle: 'Sync with app',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          OtherStorageScreen(externalDrives: _externalDrives),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            const SectionHeader(title: 'Sorted by Files'),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.9,
              children: [
                _DashboardTile(
                  icon: Icons.cleaning_services_rounded,
                  iconBg: const Color(0xFF00897B),
                  title: 'Files Cleanup',
                  subtitle: _storageInfo.formattedSummary.replaceAll('/', 'of'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          FilesCleanupScreen(storageInfo: _storageInfo),
                    ),
                  ),
                ),
                _DashboardTile(
                  icon: Icons.desktop_windows_rounded,
                  iconBg: const Color(0xFF0288D1),
                  title: 'Manage on PC',
                  subtitle: 'View files on PC',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ManageOnPcScreen()),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
            const SectionHeader(title: 'All Tools'),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.9,
              children: [
                _DashboardTile(
                  icon: Icons.star_rounded,
                  iconBg: const Color(0xFFFBC02D),
                  title: 'Starred',
                  subtitle: 'Your favourite items',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const StarredScreen()),
                  ),
                ),
                _DashboardTile(
                  icon: Icons.lock_rounded,
                  iconBg: const Color(0xFF6B84F8),
                  title: 'Safe Folder',
                  subtitle: 'Protect your files',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SafeFolderScreen()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CategoryItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 88,
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(height: 9),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final double? progress;
  final VoidCallback onTap;

  const _DashboardTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = Theme.of(context).cardColor;
    final titleColor = Theme.of(context).colorScheme.onSurface;

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF8C939D),
                      ),
                    ),
                    if (progress != null) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          backgroundColor: iconBg.withOpacity(0.16),
                          valueColor: AlwaysStoppedAnimation<Color>(iconBg),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
