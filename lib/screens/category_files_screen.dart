import 'dart:io';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../services/file_service.dart';

class CategoryFilesScreen extends StatefulWidget {
  final String title;
  final List<String> extensions;

  const CategoryFilesScreen({
    super.key,
    required this.title,
    required this.extensions,
  });

  @override
  State<CategoryFilesScreen> createState() => _CategoryFilesScreenState();
}

class _CategoryFilesScreenState extends State<CategoryFilesScreen> {
  List<File> _allFiles = [];
  List<String> _tabs = ['All'];
  String _selectedTab = 'All';
  bool _gridView = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _scanFiles();
  }

  Future<void> _scanFiles() async {
    final List<File> found = [];
    final Set<String> folderNames = {'All'};
    final root = Directory(FileService.internalRoot);

    void scanDir(Directory dir, int depth) {
      if (depth > 4) return;
      try {
        for (final entity in dir.listSync(followLinks: false)) {
          final name = entity.path.split('/').last;
          if (name.startsWith('.') || name == 'Android') continue;
          if (entity is Directory) {
            scanDir(entity, depth + 1);
          } else if (entity is File) {
            final lower = name.toLowerCase();
            if (widget.extensions.any((ext) => lower.endsWith(ext))) {
              found.add(entity);
              folderNames.add(entity.parent.path.split('/').last);
            }
          }
        }
      } catch (_) {}
    }

    scanDir(root, 0);
    found.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));

    if (mounted) {
      setState(() {
        _allFiles = found;
        _tabs = folderNames.toList();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedTab == 'All'
        ? _allFiles
        : _allFiles
            .where((f) => f.parent.path.split('/').last == _selectedTab)
            .toList();

    final isImgCat = widget.title == 'All Images';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            icon: Icon(_gridView
                ? Icons.view_list_rounded
                : Icons.grid_view_outlined),
            onPressed: () => setState(() => _gridView = !_gridView),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _tabs.length,
              itemBuilder: (context, index) {
                final tab = _tabs[index];
                final selected = tab == _selectedTab;
                return InkWell(
                  onTap: () => setState(() => _selectedTab = tab),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: selected
                              ? const Color(0xFF4F6EF7)
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                    child: Text(
                      tab,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected
                            ? const Color(0xFF4F6EF7)
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? const Center(child: Text('No files found'))
                    : _gridView
                        ? GridView.builder(
                            padding: const EdgeInsets.all(10),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final f = filtered[i];
                              return InkWell(
                                onTap: () {
                                  if (isImgCat) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => FullScreenImageViewer(
                                          images: filtered,
                                          initialIndex: i,
                                        ),
                                      ),
                                    );
                                  } else {
                                    OpenFilex.open(f.path);
                                  }
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: isImgCat
                                      ? Image.file(
                                          f,
                                          fit: BoxFit.cover,
                                          cacheWidth: 250,
                                        )
                                      : Container(
                                          color: Theme.of(context).cardColor,
                                          padding: const EdgeInsets.all(8),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                FileService.getIconForFile(
                                                    f.path),
                                                color:
                                                    FileService.getColorForFile(
                                                        f.path),
                                                size: 32,
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                f.path.split('/').last,
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 11),
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              );
                            },
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, indent: 74),
                            itemBuilder: (_, i) {
                              final f = filtered[i];
                              final name = f.path.split('/').last;
                              final size =
                                  FileService.formatBytes(f.lengthSync());
                              return ListTile(
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: isImgCat
                                        ? Image.file(
                                            f,
                                            fit: BoxFit.cover,
                                            cacheWidth: 120,
                                          )
                                        : Container(
                                            color: Theme.of(context).cardColor,
                                            child: Icon(
                                              FileService.getIconForFile(f.path),
                                              color:
                                                  FileService.getColorForFile(
                                                      f.path),
                                            ),
                                          ),
                                  ),
                                ),
                                title: Text(name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(size,
                                    style: const TextStyle(
                                        color: Color(0xFF8C939D))),
                                onTap: () {
                                  if (isImgCat) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => FullScreenImageViewer(
                                          images: filtered,
                                          initialIndex: i,
                                        ),
                                      ),
                                    );
                                  } else {
                                    OpenFilex.open(f.path);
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

class FullScreenImageViewer extends StatefulWidget {
  final List<File> images;
  final int initialIndex;

  const FullScreenImageViewer({
    super.key,
    required this.images,
    required this.initialIndex,
  });

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> {
  late PageController _pageCtrl;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageCtrl = PageController(initialPage: widget.initialIndex);
  }

  @override
  Widget build(BuildContext context) {
    final currentFile = widget.images[_currentIndex];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: Text(
          currentFile.path.split('/').last,
          style: const TextStyle(fontSize: 15),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.star_outline_rounded),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await FileService.toggleStarred(currentFile.path);
              if (!mounted) return;
              messenger.showSnackBar(
                const SnackBar(content: Text('Updated Starred')),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: () => Share.shareXFiles([XFile(currentFile.path)]),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pageCtrl,
        itemCount: widget.images.length,
        onPageChanged: (idx) => setState(() => _currentIndex = idx),
        itemBuilder: (_, idx) {
          return InteractiveViewer(
            minScale: 0.8,
            maxScale: 4.5,
            child: Center(
              child: Image.file(widget.images[idx]),
            ),
          );
        },
      ),
    );
  }
}
