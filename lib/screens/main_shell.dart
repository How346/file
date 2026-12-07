import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/file_service.dart';
import 'folder_browser_screen.dart';
import 'home_screen.dart';
import 'tools_screens.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  StorageInfo _storageInfo = const StorageInfo(
    totalBytes: 128 * 1024 * 1024 * 1024,
    usedBytes: 7645041786,
    freeBytes: 120 * 1024 * 1024 * 1024,
  );
  List<Directory> _externalDrives = [];

  @override
  void initState() {
    super.initState();
    _loadMetrics();
  }

  Future<void> _loadMetrics() async {
    final info = await FileService.getInternalStorageInfo();
    final drives = await FileService.getExternalDrives();
    if (mounted) {
      setState(() {
        _storageInfo = info;
        _externalDrives = drives;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pages = [
      HomeScreen(
        onSwitchTab: (i) => setState(() => _index = i),
      ),
      const FolderBrowserScreen(
        title: 'Internal Storage',
        initialPath: FileService.internalRoot,
        embedded: true,
      ),
      FilesCleanupScreen(
        storageInfo: _storageInfo,
        embedded: true,
      ),
      ToolsHubScreen(
        storageInfo: _storageInfo,
        externalDrives: _externalDrives,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: isDark
                  ? Colors.white.withAlpha(18)
                  : Colors.black.withAlpha(14),
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          height: 68,
          backgroundColor: Theme.of(context).cardColor,
          indicatorColor: const Color(0xFF4F6EF7).withAlpha(32),
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            setState(() => _index = i);
            if (i == 2 || i == 3) _loadMetrics();
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded, color: Color(0xFF4F6EF7)),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              selectedIcon: Icon(Icons.folder_rounded, color: Color(0xFF4F6EF7)),
              label: 'Browse',
            ),
            NavigationDestination(
              icon: Icon(Icons.cleaning_services_outlined),
              selectedIcon: Icon(Icons.cleaning_services_rounded, color: Color(0xFF4F6EF7)),
              label: 'Clean',
            ),
            NavigationDestination(
              icon: Icon(Icons.widgets_outlined),
              selectedIcon: Icon(Icons.widgets_rounded, color: Color(0xFF4F6EF7)),
              label: 'Tools',
            ),
          ],
        ),
      ),
    );
  }
}
