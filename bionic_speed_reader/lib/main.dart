import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dio/dio.dart';
import 'package:install_plugin/install_plugin.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const BionicReaderApp());
}

class BionicReaderApp extends StatelessWidget {
  const BionicReaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bionic Speed Reader',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F0F0F),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFF4444),
          secondary: Color(0xFFFF8844),
          surface: Color(0xFF1A1A1A),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class UpdateProgressDialog extends StatefulWidget {
  final String version;
  final String url;
  const UpdateProgressDialog({super.key, required this.version, required this.url});

  @override
  State<UpdateProgressDialog> createState() => _UpdateProgressDialogState();
}

class _UpdateProgressDialogState extends State<UpdateProgressDialog> {
  double progress \= 0;
  bool isDownloading \= false;

  Future<void> _startUpdate() async {
    setState(() \=> isDownloading \= true);
    try {
      final tempDir \= await getTemporaryDirectory();
      final apkPath \= '${tempDir.path}/update.apk';

      await Dio().download(
        widget.url,
        apkPath,
        onReceiveProgress: (count, total) {
          if (total > 0) {
            setState(() \=> progress \= count / total);
          }
        },
      );

      // Trigger installation
      await InstallPlugin.installApk(apkPath, appId: 'com.example.bionic_speed_reader');
    } catch (e) {
      debugPrint('Download error: $e');
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      title: Text(isDownloading ? 'Updating...' : 'New Update Available'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Version ${widget.version} is ready.', style: const TextStyle(color: Colors.grey)),
          if (isDownloading) ...[
            const SizedBox(height: 20),
            LinearProgressIndicator(value: progress, color: const Color(0xFFFF4444)),
            const SizedBox(height: 8),
            Text('${(progress * 100).toStringAsFixed(0)}%', style: const TextStyle(color: Colors.white)),
          ]
        ],
      ),
      actions: [
        if (!isDownloading) ...[
          TextButton(onPressed: () \=> Navigator.pop(context), child: const Text('LATER')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF4444)),
            onPressed: _startUpdate,
            child: const Text('UPDATE NOW'),
          ),
        ]
      ],
    );
  }
}

class SavedDocument {
  final String id;
  final String title;
  final String content;
  final DateTime timestamp;
  final String type; // 'text', 'pdf', etc.

  SavedDocument({
    required this.id,
    required this.title,
    required this.content,
    required this.timestamp,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'timestamp': timestamp.toIso8601String(),
    'type': type,
  };

  factory SavedDocument.fromJson(Map<String, dynamic> json) => SavedDocument(
    id: json['id'],
    title: json['title'],
    content: json['content'],
    timestamp: DateTime.parse(json['timestamp']),
    type: json['type'] ?? 'text',
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<SavedDocument> library = [];

  @override
  void initState() {
    super.initState();
    _loadLibrary();
    _requestPermissions();
    _checkForUpdates();
  }

  Future<void> _checkForUpdates() async {
    try {
      // Trying GitHub first, then falling back to Local IP
      final urls = [
        'https://raw.githubusercontent.com/myrobot2020/vibes/main/wireless_install/version.json',
        'http://192.168.0.4:8080/download/version.json?token=vibes789'
      ];

      for (var url in urls) {
        try {
          final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 5));
          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final latestVersion = data['version'] as String;
            final downloadUrl = data['url'] as String;
            final packageInfo = await PackageInfo.fromPlatform();
            if (_isNewer(latestVersion, packageInfo.version)) {
              _showUpdateDialog(latestVersion, downloadUrl);
              return;
            }
          }
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Update check failed: $e');
    }
  }

  bool _isNewer(String latest, String current) {
    List<int> latestParts = latest.split('.').map(int.parse).toList();
    List<int> currentParts = current.split('.').map(int.parse).toList();
    for (int i = 0; i < latestParts.length && i < currentParts.length; i++) {
      if (latestParts[i] > currentParts[i]) return true;
      if (latestParts[i] < currentParts[i]) return false;
    }
    return latestParts.length > currentParts.length;
  }

  void _showUpdateDialog(String version, String url) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => UpdateProgressDialog(version: version, url: url),
    );
  }

  Future<void> _requestPermissions() async {
    await Permission.storage.request();
    if (Platform.isAndroid) {
      await Permission.manageExternalStorage.request();
    }
  }

  Future<void> _loadLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('saved_docs') ?? [];
    setState(() {
      library = list.map((item) => SavedDocument.fromJson(jsonDecode(item))).toList();
      library.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    });
  }

  Future<void> _saveToLibrary(String title, String content, String type) async {
    String finalContent = content;

    // If it's a PDF, copy it to the app's local directory to ensure persistence
    if (type == 'pdf' && content.startsWith('FILE_PATH:')) {
      try {
        final originalPath = content.replaceFirst('FILE_PATH:', '');
        final directory = await getApplicationDocumentsDirectory();
        final fileName = DateTime.now().millisecondsSinceEpoch.toString() + '_' + originalPath.split(Platform.pathSeparator).last;
        final newPath = '${directory.path}/$fileName';

        await File(originalPath).copy(newPath);
        finalContent = 'FILE_PATH:$newPath';
      } catch (e) {
        debugPrint('Error copying file: $e');
      }
    }

    final doc = SavedDocument(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      content: finalContent,
      timestamp: DateTime.now(),
      type: type,
    );

    final prefs = await SharedPreferences.getInstance();
    library.add(doc);
    await prefs.setStringList('saved_docs', library.map((e) => jsonEncode(e.toJson())).toList());
    _loadLibrary();
  }

  Future<void> _deleteFromLibrary(String id) async {
    final prefs = await SharedPreferences.getInstance();

    // Find the document to check if we need to delete a local file
    try {
      final docToDelete = library.firstWhere((element) => element.id == id);
      if (docToDelete.type == 'pdf' && docToDelete.content.startsWith('FILE_PATH:')) {
        final path = docToDelete.content.replaceFirst('FILE_PATH:', '');
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (e) {
      debugPrint('Error deleting local file: $e');
    }

    library.removeWhere((element) => element.id == id);
    await prefs.setStringList('saved_docs', library.map((e) => jsonEncode(e.toJson())).toList());
    setState(() {});
  }

  void _openReader(String text, String source) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReaderScreen(text: text, source: source),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bionic Reader',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -1,
                        ),
                      ),
                      Text(
                        'Your Personal Library',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle, color: Color(0xFFFF4444), size: 32),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => EditorScreen(onSave: _saveToLibrary)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Expanded(
                child: library.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.auto_stories, size: 64, color: Colors.grey[800]),
                          const SizedBox(height: 16),
                          Text('No documents saved yet', style: TextStyle(color: Colors.grey[600])),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => EditorScreen(onSave: _saveToLibrary)),
                            ),
                            child: const Text('Add First Document'),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: library.length,
                      itemBuilder: (context, index) {
                        final doc = library[index];
                        return _buildDocTile(doc);
                      },
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocTile(SavedDocument doc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2A2A2A)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFFF4444).withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            doc.type == 'pdf' ? Icons.picture_as_pdf : Icons.description,
            color: const Color(0xFFFF4444),
          ),
        ),
        title: Text(doc.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        subtitle: Text(
          doc.type == 'pdf'
              ? '${DateFormat('MMM d, HH:mm').format(doc.timestamp)} • PDF Document'
              : '${DateFormat('MMM d, HH:mm').format(doc.timestamp)} • ${doc.content.split(' ').length} words',
          style: TextStyle(color: Colors.grey[600], fontSize: 12),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.grey),
          onPressed: () => _deleteFromLibrary(doc.id),
        ),
        onTap: () {
          if (doc.type == 'pdf' && doc.content.startsWith('FILE_PATH:')) {
             final path = doc.content.replaceFirst('FILE_PATH:', '');
             Navigator.push(context, MaterialPageRoute(builder: (context) => PdfTextExtractorScreen(pdfPath: path)));
          } else {
            _openReader(doc.content, doc.title);
          }
        },
      ),
    );
  }
}

class EditorScreen extends StatefulWidget {
  final Function(String, String, String) onSave;
  const EditorScreen({super.key, required this.onSave});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  String? _pdfPath;
  bool isParsing = false;

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'pdf', 'md'],
        allowMultiple: false,
        withData: true,
      );

      if (result != null) {
        final file = result.files.single;
        final name = file.name;
        final ext = name.split('.').last.toLowerCase();

        setState(() {
          isParsing = true;
          _pdfPath = null;
        });

        if (ext == 'pdf') {
          setState(() {
            _pdfPath = file.path;
            _titleController.text = name;
            _controller.text = "PDF document loaded. Tap 'READ NOW' to view and copy text sections.";
          });
        } else {
          String? content;
          if (file.bytes != null) {
            content = utf8.decode(file.bytes!);
          } else if (file.path != null) {
            final pickedFile = File(file.path!);
            content = await pickedFile.readAsString();
          }

          if (content != null) {
            setState(() {
              _controller.text = content!;
              _titleController.text = name;
            });
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not read file contents.')),
            );
          }
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => isParsing = false);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      setState(() {
        _controller.text = data!.text!;
        if (_titleController.text.isEmpty) {
          _titleController.text = "Pasted Text ${DateFormat('HH:mm').format(DateTime.now())}";
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Content'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () {
              if (_controller.text.trim().isEmpty) return;
              final contentToSave = _pdfPath != null ? "FILE_PATH:$_pdfPath" : _controller.text;
              widget.onSave(
                _titleController.text.isEmpty ? 'Untitled' : _titleController.text,
                contentToSave,
                _pdfPath != null ? 'pdf' : 'text',
              );
              Navigator.pop(context);
            },
            child: const Text('SAVE', style: TextStyle(color: Color(0xFFFF4444), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                hintText: 'Document Title',
                border: InputBorder.none,
                hintStyle: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey),
              ),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const Divider(color: Color(0xFF2A2A2A)),
            Row(
              children: [
                _toolButton(Icons.upload_file, 'Upload File', _pickFile),
                const SizedBox(width: 8),
                _toolButton(Icons.content_paste, 'Paste Clipboard', _paste),
              ],
            ),
            const SizedBox(height: 16),
            if (_pdfPath != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf, color: Colors.red, size: 20),
                    const SizedBox(width: 12),
                    Expanded(child: Text("Attached: ${_titleController.text}", style: const TextStyle(color: Colors.white, fontSize: 13))),
                    IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _pdfPath = null)),
                  ],
                ),
              ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF2A2A2A)),
                ),
                child: isParsing
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF4444)))
                  : TextField(
                      controller: _controller,
                      maxLines: null,
                      expands: true,
                      readOnly: _pdfPath != null,
                      decoration: InputDecoration(
                        hintText: _pdfPath != null ? "" : 'Type or paste content here...',
                        border: InputBorder.none,
                        hintStyle: const TextStyle(color: Colors.grey),
                      ),
                      style: const TextStyle(height: 1.6, color: Colors.white),
                    ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4444),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                onPressed: () {
                  if (_controller.text.isEmpty && _pdfPath == null) return;
                  if (_pdfPath != null) {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => PdfTextExtractorScreen(pdfPath: _pdfPath!)));
                  } else {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => ReaderScreen(text: _controller.text, source: _titleController.text)));
                  }
                },
                child: const Text('START READING', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolButton(IconData icon, String label, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: Colors.white),
      label: Text(label),
      backgroundColor: const Color(0xFF2A2A2A),
      onPressed: onTap,
    );
  }
}

class PdfTextExtractorScreen extends StatefulWidget {
  final String pdfPath;
  const PdfTextExtractorScreen({super.key, required this.pdfPath});

  @override
  State<PdfTextExtractorScreen> createState() => _PdfTextExtractorScreenState();
}

class _PdfTextExtractorScreenState extends State<PdfTextExtractorScreen> {
  final PdfViewerController _controller = PdfViewerController();
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();

  void _copyToReader() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Select text in the PDF, copy it, and then paste into a new Bionic document.'),
        backgroundColor: Color(0xFFFF4444),
        duration: Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        elevation: 0,
        title: Text(widget.pdfPath.split('/').last, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline, color: Color(0xFFFF4444)),
            onPressed: _copyToReader,
          ),
        ],
      ),
      body: SfPdfViewer.file(
        File(widget.pdfPath),
        controller: _controller,
        key: _pdfViewerKey,
        enableTextSelection: true,
      ),
    );
  }
}

class ReaderScreen extends StatefulWidget {
  final String text;
  final String source;

  const ReaderScreen({super.key, required this.text, required this.source});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with TickerProviderStateMixin {
  List<String> words = [];
  int currentIndex = 0;
  bool isPlaying = false;
  Timer? _timer;

  int wpm = 300;
  int chunkSize = 3;
  double fontSize = 32.0;
  String mode = 'red';
  bool showControls = true;
  double progress = 0.0;
  List<int> bookmarks = [];

  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _parseText();
    _loadSettings();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );

    RawKeyboard.instance.addListener(_handleKeyEvent);
  }

  void _handleKeyEvent(RawKeyEvent event) {
    if (event is RawKeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space) {
        _togglePlay();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
        _nextChunk();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        _prevChunk();
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        _toggleControls();
      }
    }
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      wpm = prefs.getInt('wpm') ?? 300;
      chunkSize = prefs.getInt('chunkSize') ?? 3;
      fontSize = prefs.getDouble('fontSize') ?? 32.0;
      mode = prefs.getString('mode') ?? 'red';
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('wpm', wpm);
    await prefs.setInt('chunkSize', chunkSize);
    await prefs.setDouble('fontSize', fontSize);
    await prefs.setString('mode', mode);
  }

  void _parseText() {
    if (widget.text.isEmpty) {
      words = [];
      return;
    }
    words = widget.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    currentIndex = 0;
    _updateProgress();
  }

  void _updateProgress() {
    if (words.isEmpty) {
      progress = 0;
      return;
    }
    progress = (currentIndex + chunkSize) / words.length;
    if (progress > 1) progress = 1;
  }

  List<String> _getCurrentChunk() {
    if (words.isEmpty) return [];
    final end = (currentIndex + chunkSize).clamp(0, words.length);
    return words.sublist(currentIndex, end);
  }

  Widget _buildBionicWord(String word) {
    if (word.length <= 1) {
      return Text(
        word,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: mode == 'red' ? const Color(0xFFFF4444) : Colors.white,
        ),
      );
    }

    if (mode == 'red') {
      final mid = word.length ~/ 2;
      return RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: word.substring(0, mid),
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w400,
                color: Colors.grey[500],
              ),
            ),
            TextSpan(
              text: word.substring(mid, mid + 1),
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFF4444),
              ),
            ),
            TextSpan(
              text: word.substring(mid + 1),
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w400,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    } else {
      final boldLen = (word.length * 0.5).ceil();
      return RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: word.substring(0, boldLen),
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            TextSpan(
              text: word.substring(boldLen),
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w400,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }
  }

  void _startTimer() {
    final msPerChunk = (60000 / wpm * chunkSize).round();
    _timer = Timer.periodic(Duration(milliseconds: msPerChunk), (_) {
      _nextChunk();
    });
  }

  void _togglePlay() {
    setState(() {
      if (isPlaying) {
        isPlaying = false;
        _timer?.cancel();
        _fadeController.forward();
      } else {
        if (currentIndex >= words.length) {
          currentIndex = 0;
        }
        isPlaying = true;
        _fadeController.reverse();
        _startTimer();
      }
    });
  }

  void _nextChunk() {
    setState(() {
      currentIndex += chunkSize;
      if (currentIndex >= words.length) {
        isPlaying = false;
        _timer?.cancel();
        currentIndex = words.length;
      }
      _updateProgress();
    });
  }

  void _prevChunk() {
    setState(() {
      currentIndex = (currentIndex - chunkSize).clamp(0, words.length - 1);
      _updateProgress();
    });
  }

  void _toggleControls() {
    setState(() => showControls = !showControls);
  }

  void _reset() {
    setState(() {
      isPlaying = false;
      _timer?.cancel();
      currentIndex = 0;
      progress = 0;
    });
  }

  void _seekTo(double value) {
    setState(() {
      currentIndex = (value * words.length).round();
      currentIndex = currentIndex.clamp(0, words.length - 1);
      _updateProgress();
    });
  }

  void _addBookmark() {
    setState(() {
      if (!bookmarks.contains(currentIndex)) {
        bookmarks.add(currentIndex);
        bookmarks.sort();
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bookmark added'),
        backgroundColor: Color(0xFFFF4444),
        duration: Duration(seconds: 1),
      ),
    );
  }

  String _formatTime() {
    if (words.isEmpty || wpm == 0) return '0:00';
    final remainingWords = words.length - currentIndex;
    final minutes = remainingWords ~/ wpm;
    final seconds = ((remainingWords % wpm) / wpm * 60).round();
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fadeController.dispose();
    RawKeyboard.instance.removeListener(_handleKeyEvent);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chunk = _getCurrentChunk();

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      body: SafeArea(
        child: Stack(
          children: [
            GestureDetector(
              onTap: _toggleControls,
              child: Container(
                width: double.infinity,
                height: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (words.isEmpty)
                      const Center(child: Text('No words to display'))
                    else
                      Expanded(
                        child: Center(
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            children: chunk.map((w) => _buildBionicWord(w)).toList(),
                          ),
                        ),
                      ),

                    if (words.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${currentIndex + 1} / ${words.length}',
                              style: TextStyle(color: Colors.grey[600], fontSize: 13),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              _formatTime(),
                              style: TextStyle(color: Colors.grey[600], fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (words.isNotEmpty)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.transparent,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF4444)),
                  minHeight: 3,
                ),
              ),

            if (showControls)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        const Color(0xFF0F0F0F),
                        const Color(0xFF0F0F0F).withOpacity(0.9),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (words.isNotEmpty)
                          SliderTheme(
                            data: SliderThemeData(
                              activeTrackColor: const Color(0xFFFF4444),
                              inactiveTrackColor: Colors.grey[800],
                              thumbColor: const Color(0xFFFF4444),
                              overlayColor: const Color(0xFFFF4444).withOpacity(0.2),
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                            ),
                            child: Slider(
                              value: progress,
                              onChanged: _seekTo,
                            ),
                          ),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.bookmark_add, color: Colors.white70),
                              onPressed: _addBookmark,
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.skip_previous,
                                color: currentIndex > 0 ? Colors.white : Colors.grey[700],
                              ),
                              onPressed: currentIndex > 0 ? _prevChunk : null,
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF4444),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: IconButton(
                                icon: Icon(
                                  isPlaying ? Icons.pause : Icons.play_arrow,
                                  color: Colors.white,
                                  size: 32,
                                ),
                                onPressed: _togglePlay,
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.skip_next,
                                color: currentIndex < words.length - chunkSize ? Colors.white : Colors.grey[700],
                              ),
                              onPressed: currentIndex < words.length - chunkSize ? _nextChunk : null,
                            ),
                            IconButton(
                              icon: const Icon(Icons.settings, color: Colors.white70),
                              onPressed: _showSettings,
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildStatChip('$wpm WPM'),
                            const SizedBox(width: 8),
                            _buildStatChip('$chunkSize words'),
                            const SizedBox(width: 8),
                            _buildStatChip(mode == 'red' ? 'Red Center' : 'Bold Start'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            if (showControls)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white70),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: Text(
                            widget.source,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.restart_alt, color: Colors.white70),
                          onPressed: _reset,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF252525),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF333333)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: Colors.grey[400],
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[700],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Reader Settings',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Text Size', style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                  Text('${fontSize.round()}px', style: const TextStyle(color: Color(0xFFFF4444), fontWeight: FontWeight.w700)),
                ],
              ),
              Slider(
                value: fontSize,
                min: 16,
                max: 72,
                divisions: 14,
                activeColor: const Color(0xFFFF4444),
                inactiveColor: Colors.grey[800],
                onChanged: (v) {
                  setModalState(() => fontSize = v);
                  setState(() => fontSize = v);
                  _saveSettings();
                },
              ),

              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Speed', style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                  Text('$wpm WPM', style: const TextStyle(color: Color(0xFFFF4444), fontWeight: FontWeight.w700)),
                ],
              ),
              Slider(
                value: wpm.toDouble(),
                min: 100,
                max: 1000,
                divisions: 36,
                activeColor: const Color(0xFFFF4444),
                inactiveColor: Colors.grey[800],
                onChanged: (v) {
                  setModalState(() => wpm = v.round());
                  setState(() => wpm = v.round());
                  _saveSettings();
                  if (isPlaying) {
                    _timer?.cancel();
                    _startTimer();
                  }
                },
              ),

              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Words per flash', style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                  Text('$chunkSize', style: const TextStyle(color: Color(0xFFFF4444), fontWeight: FontWeight.w700)),
                ],
              ),
              Slider(
                value: chunkSize.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                activeColor: const Color(0xFFFF4444),
                inactiveColor: Colors.grey[800],
                onChanged: (v) {
                  setModalState(() => chunkSize = v.round());
                  setState(() => chunkSize = v.round());
                  _saveSettings();
                },
              ),

              const SizedBox(height: 16),

              Text('Highlight Mode', style: TextStyle(color: Colors.grey[400], fontSize: 14)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildModeButton('Red Center', 'red', setModalState),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildModeButton('Bold Start', 'bold', setModalState),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeButton(String label, String value, StateSetter setModalState) {
    final isActive = mode == value;
    return GestureDetector(
      onTap: () {
        setModalState(() => mode = value);
        setState(() => mode = value);
        _saveSettings();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFFFF4444) : const Color(0xFF252525),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? const Color(0xFFFF4444) : const Color(0xFF333333),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.grey[500],
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
