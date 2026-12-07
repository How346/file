import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../services/file_service.dart';
import 'category_files_screen.dart';
import 'text_editor_screen.dart';
import 'tools_screens.dart';

class FolderBrowserScreen extends StatefulWidget {
  final String title;
  final String initialPath;
  final bool embedded;

  const FolderBrowserScreen({
    super.key,
    required this.title,
    required this.initialPath,
    this.embedded = false,
  });

  @override
  State<FolderBrowserScreen> createState() => _FolderBrowserScreenState();
}

class _FolderBrowserScreenState extends State<FolderBrowserScreen> {
  late String _currentPath;
  List<FileSystemEntity> _items = [];
  final Set<String> _selectedPaths = {};
  bool _loading = true;
  bool _gridView = false;
  FileSortBy _sortBy = AppSettings.defaultSort.value;

  List<File> _clipboardFiles = [];
  bool _isCut = false;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.initialPath;
    _loadDirectory();
  }

  bool get _inSelectionMode => _selectedPaths.isNotEmpty;

  Future<void> _loadDirectory() async {
    setState(() => _loading = true);
    final dir = Directory(_currentPath);
    List<FileSystemEntity> list = [];
    if (await dir.exists()) {
      try {
        final showHidden = AppSettings.showHiddenFiles.value;
        list = dir.listSync().where((e) {
          final name = e.path.split('/').last;
          return showHidden || !name.startsWith('.');
        }).toList();

        list.sort((a, b) {
          final aIsDir = a is Directory;
          final bIsDir = b is Directory;
          if (aIsDir != bIsDir) return aIsDir ? -1 : 1;
          switch (_sortBy) {
            case FileSortBy.nameAsc:
              return a.path.toLowerCase().compareTo(b.path.toLowerCase());
            case FileSortBy.nameDesc:
              return b.path.toLowerCase().compareTo(a.path.toLowerCase());
            case FileSortBy.dateNewest:
              return b.statSync().modified.compareTo(a.statSync().modified);
            case FileSortBy.dateOldest:
              return a.statSync().modified.compareTo(b.statSync().modified);
            case FileSortBy.sizeLargest:
              return b.statSync().size.compareTo(a.statSync().size);
            case FileSortBy.sizeSmallest:
              return a.statSync().size.compareTo(b.statSync().size);
          }
        });
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _items = list;
        _selectedPaths.clear();
        _loading = false;
      });
    }
  }

  List<String> _getBreadcrumbs() {
    if (!_currentPath.startsWith(FileService.internalRoot)) {
      return [_currentPath];
    }
    final relative = _currentPath
        .replaceFirst(FileService.internalRoot, '')
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
    return ['Internal Storage', ...relative];
  }

  void _navigateToBreadcrumb(int index) {
    if (index == 0) {
      setState(() => _currentPath = FileService.internalRoot);
    } else {
      final crumbs = _getBreadcrumbs();
      final sub = crumbs.sublist(1, index + 1).join('/');
      setState(() => _currentPath = '${FileService.internalRoot}/$sub');
    }
    _loadDirectory();
  }

  Future<void> _createNewFolder() async {
    final controller = TextEditingController(text: 'New folder');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create New Folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Folder name',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      final newDir = Directory('$_currentPath/$name');
      if (!await newDir.exists()) {
        await newDir.create(recursive: true);
        _loadDirectory();
      }
    }
  }

  Future<void> _createNewTextFile() async {
    final controller = TextEditingController(text: 'notes.txt');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create New File'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'e.g. notes.txt or script.json',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      final newFile = File('$_currentPath/$name');
      if (!await newFile.exists()) {
        await newFile.create(recursive: true);
        _loadDirectory();
        if (mounted && FileService.isTextEditable(newFile.path)) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => TextEditorScreen(file: newFile)),
          );
        }
      }
    }
  }

  Future<void> _renameEntity(FileSystemEntity entity) async {
    final oldName = entity.path.split('/').last;
    final ctrl = TextEditingController(text: oldName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    if (newName != null && newName.isNotEmpty && newName != oldName) {
      final newPath = '${entity.parent.path}/$newName';
      await entity.rename(newPath);
      _loadDirectory();
    }
  }

  Future<void> _pasteClipboard() async {
    if (_clipboardFiles.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);

    double progress = 0;
    String speed = 'Starting...';
    String bytesText = '';
    String currentName = '';
    late StateSetter dialogSetter;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          dialogSetter = setDialogState;
          return AlertDialog(
            title: Text(_isCut ? 'Moving Files...' : 'Copying Files...'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(currentName, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: progress, minHeight: 7),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${(progress * 100).toStringAsFixed(0)}% • $bytesText',
                        style: const TextStyle(fontSize: 12)),
                    Text(speed,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    for (final src in _clipboardFiles) {
      final fileName = src.path.split('/').last;
      currentName = fileName;
      final destFile = File('$_currentPath/$fileName');
      await FileService.safeCopyFile(
        source: src,
        destination: destFile,
        onProgress: (p, s, copied, total) {
          if (mounted) {
            dialogSetter(() {
              progress = p;
              speed = s;
              bytesText =
                  '${FileService.formatBytes(copied)} / ${FileService.formatBytes(total)}';
            });
          }
        },
      );
      if (_isCut) {
        await src.delete();
      }
    }

    if (mounted) {
      Navigator.pop(context);
      setState(() => _clipboardFiles = []);
      _loadDirectory();
      messenger.showSnackBar(
        const SnackBar(content: Text('Safe Transfer Complete & Flushed!')),
      );
    }
  }

  Future<void> _compressSelected() async {
    final messenger = ScaffoldMessenger.of(context);
    final files = _items
        .where((e) => e is File && _selectedPaths.contains(e.path))
        .cast<File>()
        .toList();
    if (files.isEmpty) return;

    final nameCtrl = TextEditingController(
        text: 'Archive_${DateTime.now().millisecondsSinceEpoch}');
    final zipName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create ZIP Archive'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            suffixText: '.zip',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()),
            child: const Text('Compress'),
          ),
        ],
      ),
    );
    if (zipName == null || zipName.isEmpty) return;

    final outPath = '$_currentPath/$zipName.zip';
    final zip = await FileService.compressFilesToZip(files, outPath);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(zip != null
            ? 'ZIP Created: ${zip.path.split('/').last}'
            : 'Compression failed'),
      ),
    );
    _loadDirectory();
  }

  Future<void> _deleteSelected() async {
    final messenger = ScaffoldMessenger.of(context);
    final entities =
        _items.where((e) => _selectedPaths.contains(e.path)).toList();
    for (final e in entities) {
      final moved = await FileService.moveToTrash(e);
      if (!moved) {
        try {
          await e.delete(recursive: true);
        } catch (_) {}
      }
    }
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('${entities.length} item(s) moved to Trash')),
    );
    _loadDirectory();
  }

  void _showProperties(FileSystemEntity entity) {
    final stat = entity.statSync();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('File Properties'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Name: ${entity.path.split('/').last}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('Path: ${entity.path}', style: const TextStyle(fontSize: 12.5)),
            const SizedBox(height: 8),
            Text('Size: ${FileService.formatBytes(stat.size)}'),
            const SizedBox(height: 8),
            Text(
                'Modified: ${DateFormat('dd MMM yyyy, hh:mm a').format(stat.modified)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crumbs = _getBreadcrumbs();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: !_inSelectionMode && _currentPath == widget.initialPath,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_inSelectionMode) {
          setState(() => _selectedPaths.clear());
        } else if (_currentPath != widget.initialPath) {
          setState(() => _currentPath = Directory(_currentPath).parent.path);
          _loadDirectory();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded,
          leading: _inSelectionMode
              ? IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _selectedPaths.clear()),
                )
              : (widget.embedded && _currentPath != widget.initialPath)
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () {
                        setState(() =>
                            _currentPath = Directory(_currentPath).parent.path);
                        _loadDirectory();
                      },
                    )
                  : null,
          title: Text(
            _inSelectionMode
                ? '${_selectedPaths.length} selected'
                : widget.title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_inSelectionMode)
              IconButton(
                icon: const Icon(Icons.select_all_rounded),
                tooltip: 'Select All',
                onPressed: () {
                  setState(() {
                    if (_selectedPaths.length == _items.length) {
                      _selectedPaths.clear();
                    } else {
                      _selectedPaths.addAll(_items.map((e) => e.path));
                    }
                  });
                },
              ),
            if (_clipboardFiles.isNotEmpty)
              TextButton.icon(
                onPressed: _pasteClipboard,
                icon: const Icon(Icons.paste_rounded),
                label: const Text('Paste'),
              ),
            if (!_inSelectionMode) ...[
              IconButton(
                icon: Icon(_gridView
                    ? Icons.view_list_rounded
                    : Icons.grid_view_outlined),
                onPressed: () => setState(() => _gridView = !_gridView),
              ),
              IconButton(
                icon: const Icon(Icons.search_rounded),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (val) {
                  if (val == 'new_folder') _createNewFolder();
                  if (val == 'new_file') _createNewTextFile();
                  if (val == 'sort_name') {
                    _sortBy = _sortBy == FileSortBy.nameAsc
                        ? FileSortBy.nameDesc
                        : FileSortBy.nameAsc;
                    _loadDirectory();
                  }
                  if (val == 'sort_date') {
                    _sortBy = _sortBy == FileSortBy.dateNewest
                        ? FileSortBy.dateOldest
                        : FileSortBy.dateNewest;
                    _loadDirectory();
                  }
                  if (val == 'sort_size') {
                    _sortBy = _sortBy == FileSortBy.sizeLargest
                        ? FileSortBy.sizeSmallest
                        : FileSortBy.sizeLargest;
                    _loadDirectory();
                  }
                  if (val == 'refresh') _loadDirectory();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'new_folder', child: Text('New Folder')),
                  PopupMenuItem(value: 'new_file', child: Text('New Text File')),
                  PopupMenuDivider(),
                  PopupMenuItem(value: 'sort_name', child: Text('Sort by Name')),
                  PopupMenuItem(value: 'sort_date', child: Text('Sort by Date')),
                  PopupMenuItem(value: 'sort_size', child: Text('Sort by Size')),
                  PopupMenuDivider(),
                  PopupMenuItem(value: 'refresh', child: Text('Refresh')),
                ],
              ),
            ],
          ],
        ),
        floatingActionButton: _inSelectionMode
            ? null
            : FloatingActionButton.small(
                heroTag: 'fab_add_${widget.initialPath}',
                backgroundColor: const Color(0xFF4F6EF7),
                foregroundColor: Colors.white,
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    shape: const RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    builder: (ctx) => SafeArea(
                      child: Wrap(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.create_new_folder_rounded,
                                color: Color(0xFFFFCA28)),
                            title: const Text('New Folder'),
                            onTap: () {
                              Navigator.pop(ctx);
                              _createNewFolder();
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.note_add_rounded,
                                color: Color(0xFF4F6EF7)),
                            title: const Text('New Text / Code File'),
                            onTap: () {
                              Navigator.pop(ctx);
                              _createNewTextFile();
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: const Icon(Icons.add_rounded),
              ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: crumbs.length,
                separatorBuilder: (_, __) => const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Color(0xFF9CA3AF)),
                itemBuilder: (_, idx) {
                  final isLast = idx == crumbs.length - 1;
                  return InkWell(
                    onTap: () => _navigateToBreadcrumb(idx),
                    child: Center(
                      child: Text(
                        crumbs[idx],
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              isLast ? FontWeight.w700 : FontWeight.w500,
                          color: isLast
                              ? const Color(0xFF4F6EF7)
                              : const Color(0xFF8C939D),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadDirectory,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _items.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.folder_open_rounded,
                                    size: 64, color: Color(0xFFD1D5DB)),
                                SizedBox(height: 10),
                                Text('Folder is empty',
                                    style: TextStyle(color: Color(0xFF8C939D))),
                              ],
                            ),
                          )
                        : _gridView
                            ? GridView.builder(
                                padding: const EdgeInsets.all(14),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 0.84,
                                ),
                                itemCount: _items.length,
                                itemBuilder: (_, index) {
                                  final entity = _items[index];
                                  final isDir = entity is Directory;
                                  final name = entity.path.split('/').last;
                                  final selected =
                                      _selectedPaths.contains(entity.path);
                                  return InkWell(
                                    onTap: () => _handleTap(entity),
                                    onLongPress: () => _toggleSelect(entity),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? const Color(0xFF4F6EF7)
                                                .withAlpha(35)
                                            : Theme.of(context).cardColor,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: selected
                                              ? const Color(0xFF4F6EF7)
                                              : (isDark
                                                  ? Colors.white.withAlpha(14)
                                                  : Colors.black.withAlpha(10)),
                                          width: selected ? 1.6 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            isDir
                                                ? Icons.folder_rounded
                                                : FileService.getIconForFile(
                                                    entity.path),
                                            size: 40,
                                            color: isDir
                                                ? const Color(0xFFFFCA28)
                                                : FileService.getColorForFile(
                                                    entity.path),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            name,
                                            maxLines: 2,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              )
                            : ListView.separated(
                                itemCount: _items.length,
                                separatorBuilder: (_, __) => Divider(
                                  height: 1,
                                  indent: 76,
                                  color: isDark
                                      ? const Color(0xFF23272F)
                                      : const Color(0xFFF0F1F4),
                                ),
                                itemBuilder: (context, index) {
                                  final entity = _items[index];
                                  final isDir = entity is Directory;
                                  final name = entity.path.split('/').last;
                                  final stat = entity.statSync();
                                  final dateStr = DateFormat('dd/MM/yyyy')
                                      .format(stat.modified);
                                  final selected =
                                      _selectedPaths.contains(entity.path);

                                  return ListTile(
                                    selected: selected,
                                    selectedTileColor:
                                        const Color(0xFF4F6EF7).withAlpha(22),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 5),
                                    leading: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF23272F)
                                            : const Color(0xFFF4F5F7),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: !isDir &&
                                              FileService.isImageFile(
                                                  entity.path)
                                          ? ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: Image.file(
                                                entity as File,
                                                fit: BoxFit.cover,
                                                cacheWidth: 120,
                                              ),
                                            )
                                          : Icon(
                                              isDir
                                                  ? Icons.folder_rounded
                                                  : FileService.getIconForFile(
                                                      entity.path),
                                              color: isDir
                                                  ? const Color(0xFFFFCA28)
                                                  : FileService.getColorForFile(
                                                      entity.path),
                                              size: 29,
                                            ),
                                    ),
                                    title: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        isDir
                                            ? dateStr
                                            : '$dateStr • ${FileService.formatBytes(stat.size)}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF8C939D),
                                        ),
                                      ),
                                    ),
                                    trailing: _inSelectionMode
                                        ? Checkbox(
                                            value: selected,
                                            onChanged: (_) =>
                                                _toggleSelect(entity),
                                          )
                                        : IconButton(
                                            icon: const Icon(
                                                Icons.more_vert_rounded,
                                                color: Color(0xFF9CA3AF)),
                                            onPressed: () =>
                                                _showSingleItemMenu(entity),
                                          ),
                                    onTap: () => _handleTap(entity),
                                    onLongPress: () => _toggleSelect(entity),
                                  );
                                },
                              ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _inSelectionMode
            ? SafeArea(
                child: Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    border: Border(
                      top: BorderSide(color: Colors.grey.withAlpha(50)),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _BottomAction(
                        icon: Icons.copy_rounded,
                        label: 'Copy',
                        onTap: () {
                          final files = _items
                              .where((e) =>
                                  e is File && _selectedPaths.contains(e.path))
                              .cast<File>()
                              .toList();
                          setState(() {
                            _clipboardFiles = files;
                            _isCut = false;
                            _selectedPaths.clear();
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Navigate to destination & tap Paste')),
                          );
                        },
                      ),
                      _BottomAction(
                        icon: Icons.drive_file_move_outline,
                        label: 'Move',
                        onTap: () {
                          final files = _items
                              .where((e) =>
                                  e is File && _selectedPaths.contains(e.path))
                              .cast<File>()
                              .toList();
                          setState(() {
                            _clipboardFiles = files;
                            _isCut = true;
                            _selectedPaths.clear();
                          });
                        },
                      ),
                      _BottomAction(
                        icon: Icons.folder_zip_outlined,
                        label: 'ZIP',
                        onTap: _compressSelected,
                      ),
                      _BottomAction(
                        icon: Icons.share_outlined,
                        label: 'Share',
                        onTap: () {
                          final files = _selectedPaths
                              .where((p) => File(p).existsSync())
                              .map((p) => XFile(p))
                              .toList();
                          if (files.isNotEmpty) Share.shareXFiles(files);
                        },
                      ),
                      _BottomAction(
                        icon: Icons.delete_outline_rounded,
                        label: 'Trash',
                        color: Colors.redAccent,
                        onTap: _deleteSelected,
                      ),
                    ],
                  ),
                ),
              )
            : null,
      ),
    );
  }

  void _toggleSelect(FileSystemEntity entity) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedPaths.contains(entity.path)) {
        _selectedPaths.remove(entity.path);
      } else {
        _selectedPaths.add(entity.path);
      }
    });
  }

  void _handleTap(FileSystemEntity entity) {
    if (_inSelectionMode) {
      _toggleSelect(entity);
      return;
    }
    if (entity is Directory) {
      setState(() => _currentPath = entity.path);
      _loadDirectory();
    } else if (entity is File) {
      if (FileService.isImageFile(entity.path)) {
        final images = _items
            .where((e) => e is File && FileService.isImageFile(e.path))
            .cast<File>()
            .toList();
        final idx = images.indexWhere((f) => f.path == entity.path);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FullScreenImageViewer(
              images: images,
              initialIndex: idx < 0 ? 0 : idx,
            ),
          ),
        );
      } else if (FileService.isTextEditable(entity.path)) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TextEditorScreen(file: entity)),
        );
      } else {
        OpenFilex.open(entity.path);
      }
    }
  }

  void _showSingleItemMenu(FileSystemEntity entity) {
    final isFile = entity is File;
    final isZip = isFile && entity.path.toLowerCase().endsWith('.zip');
    final messenger = ScaffoldMessenger.of(context);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            if (isFile)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy (Safe Chunked Transfer)'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _clipboardFiles = [entity];
                    _isCut = false;
                  });
                },
              ),
            if (isFile)
              ListTile(
                leading: const Icon(Icons.drive_file_move_outline),
                title: const Text('Move'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _clipboardFiles = [entity];
                    _isCut = true;
                  });
                },
              ),
            if (isZip)
              ListTile(
                leading: const Icon(Icons.unarchive_outlined),
                title: const Text('Extract ZIP Here'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok =
                      await FileService.extractZipFile(entity, _currentPath);
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                        content: Text(
                            ok ? 'Extracted successfully!' : 'Extract failed')),
                  );
                  _loadDirectory();
                },
              ),
            if (isFile && FileService.isTextEditable(entity.path))
              ListTile(
                leading: const Icon(Icons.code_rounded),
                title: const Text('Open in Text / Code Editor'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => TextEditorScreen(file: entity)),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename'),
              onTap: () {
                Navigator.pop(ctx);
                _renameEntity(entity);
              },
            ),
            if (isFile)
              ListTile(
                leading: const Icon(Icons.star_outline_rounded),
                title: const Text('Toggle Starred'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await FileService.toggleStarred(entity.path);
                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Updated Starred list')),
                  );
                },
              ),
            if (isFile)
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded),
                title: const Text('Move to Safe Folder'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await FileService.moveToSafeFolder(entity);
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                        content: Text(ok
                            ? 'Moved to Safe Folder Vault'
                            : 'Could not move to Safe Folder')),
                  );
                  _loadDirectory();
                },
              ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Properties'),
              onTap: () {
                Navigator.pop(ctx);
                _showProperties(entity);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Move to Trash',
                  style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(ctx);
                await FileService.moveToTrash(entity);
                _loadDirectory();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;

  const _BottomAction({
    required this.icon,
    required this.label,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: c),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: c)),
          ],
        ),
      ),
    );
  }
}
