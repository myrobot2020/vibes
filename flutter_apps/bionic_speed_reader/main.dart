import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:permission_handler/permission_handler.dart';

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

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<String> recentFiles = [];

  @override
  void initState() {
    super.initState();
    _loadRecentFiles();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await Permission.storage.request();
    if (Platform.isAndroid) {
      await Permission.manageExternalStorage.request();
    }
  }

  Future<void> _loadRecentFiles() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      recentFiles = prefs.getStringList('recentFiles') ?? [];
    });
  }

  Future<void> _saveRecentFile(String path) async {
    final prefs = await SharedPreferences.getInstance();
    recentFiles.remove(path);
    recentFiles.insert(0, path);
    if (recentFiles.length > 20) recentFiles = recentFiles.sublist(0, 20);
    await prefs.setStringList('recentFiles', recentFiles);
  }

  Future<String> _extractTextFromFile(String path) async {
    final ext = path.split('.').last.toLowerCase();

    if (ext == 'txt') {
      return await File(path).readAsString();
    }
    else if (ext == 'pdf') {
      return 'PDF_SELECTED:$path';
    }
    else if (ext == 'epub') {
      return 'EPUB_SELECTED:$path';
    }
    else if (ext == 'docx') {
      return 'DOCX_SELECTED:$path';
    }

    return await File(path).readAsString();
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'pdf', 'epub', 'docx', 'md', 'rtf'],
      allowMultiple: false,
      withReadStream: true,
    );

    if (result != null && result.files.single.path != null) {
      final path = result.files.single.path!;
      final text = await _extractTextFromFile(path);

      if (text.startsWith('PDF_SELECTED:')) {
        _openPdfViewer(path);
      } else if (text.startsWith('EPUB_SELECTED:')) {
        _showSnack('EPUB support coming soon. Convert to TXT for now.');
      } else if (text.startsWith('DOCX_SELECTED:')) {
        _showSnack('DOCX support coming soon. Convert to TXT for now.');
      } else {
        await _saveRecentFile(path);
        _openReader(text, path);
      }
    }
  }

  void _openPdfViewer(String path) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfTextExtractorScreen(pdfPath: path),
      ),
    );
  }

  void _openReader(String text, String source) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReaderScreen(text: text, source: source),
      ),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: const Color(0xFFFF4444)),
    );
  }

  Future<void> _pasteText() async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    if (clipboard?.text != null && clipboard!.text!.isNotEmpty) {
      _openReader(clipboard.text!, 'Clipboard');
    } else {
      _showSnack('Clipboard is empty');
    }
  }

  Future<void> _clearRecent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('recentFiles');
    setState(() => recentFiles = []);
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
              const Text(
                'Bionic Reader',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Read faster with bionic highlighting',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 32),

              _buildActionCard(
                icon: Icons.folder_open,
                title: 'Open File',
                subtitle: 'TXT, PDF, EPUB, DOCX',
                onTap: _pickFile,
              ),
              const SizedBox(height: 12),
              _buildActionCard(
                icon: Icons.content_paste,
                title: 'Paste Text',
                subtitle: 'From clipboard',
                onTap: _pasteText,
              ),
              const SizedBox(height: 12),
              _buildActionCard(
                icon: Icons.edit_note,
                title: 'Type Text',
                subtitle: 'Write or paste directly',
                onTap: () => _openReader('', 'New Document'),
              ),

              const SizedBox(height: 32),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Files',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey[400],
                    ),
                  ),
                  if (recentFiles.isNotEmpty)
                    TextButton(
                      onPressed: _clearRecent,
                      child: const Text('Clear', style: TextStyle(color: Color(0xFFFF4444))),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: recentFiles.isEmpty
                  ? Center(
                      child: Text(
                        'No recent files',
                        style: TextStyle(color: Colors.grey[700], fontSize: 14),
                      ),
                    )
                  : ListView.builder(
                      itemCount: recentFiles.length,
                      itemBuilder: (context, index) {
                        final path = recentFiles[index];
                        final name = path.split('/').last;
                        return _buildRecentFileTile(name, path);
                      },
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A2A2A)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFF4444).withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: const Color(0xFFFF4444), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.grey[700]),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentFileTile(String name, String path) {
    final ext = name.split('.').last.toUpperCase();
    return GestureDetector(
      onTap: () async {
        final text = await _extractTextFromFile(path);
        if (text.startsWith('PDF_SELECTED:')) {
          _openPdfViewer(path);
        } else {
          _openReader(text, path);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF151515),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF252525)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFF4444).withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                ext,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFF4444),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.play_arrow, color: Colors.grey[700], size: 20),
          ],
        ),
      ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        elevation: 0,
        title: const Text('PDF Viewer', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => ReaderScreen(text: '', source: widget.pdfPath),
                ),
              );
            },
            child: const Text('READ MODE', style: TextStyle(color: Color(0xFFFF4444), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: SfPdfViewer.file(
        File(widget.pdfPath),
        controller: _controller,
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
  late TextEditingController _textController;
  List<String> words = [];
  int currentIndex = 0;
  bool isPlaying = false;
  Timer? _timer;

  int wpm = 300;
  int chunkSize = 3;
  String mode = 'red';
  bool showControls = true;
  double progress = 0.0;
  List<int> bookmarks = [];

  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.text);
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
      mode = prefs.getString('mode') ?? 'red';
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('wpm', wpm);
    await prefs.setInt('chunkSize', chunkSize);
    await prefs.setString('mode', mode);
  }

  void _parseText() {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      words = [];
      return;
    }
    words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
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
          fontSize: 42,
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
                fontSize: 42,
                fontWeight: FontWeight.w400,
                color: Colors.grey[500],
              ),
            ),
            TextSpan(
              text: word.substring(mid, mid + 1),
              style: const TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w700,
                color: Color(0xFFFF4444),
              ),
            ),
            TextSpan(
              text: word.substring(mid + 1),
              style: TextStyle(
                fontSize: 42,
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
              style: const TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            TextSpan(
              text: word.substring(boldLen),
              style: TextStyle(
                fontSize: 42,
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
    _textController.dispose();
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
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          maxLines: null,
                          expands: true,
                          style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.6),
                          decoration: InputDecoration(
                            hintText: 'Paste or type your text here...',
                            hintStyle: TextStyle(color: Colors.grey[700]),
                            border: InputBorder.none,
                          ),
                          onChanged: (_) => _parseText(),
                        ),
                      )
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
                            widget.source.split('/').last,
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

              const SizedBox(height: 24),

              if (bookmarks.isNotEmpty) ...[
                Text('Bookmarks', style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(maxHeight: 150),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: bookmarks.length,
                    itemBuilder: (context, i) => ListTile(
                      dense: true,
                      title: Text(
                        'Word ${bookmarks[i] + 1}',
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red, size: 18),
                        onPressed: () {
                          setModalState(() => bookmarks.removeAt(i));
                          setState(() => bookmarks.removeAt(i));
                        },
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        setState(() {
                          currentIndex = bookmarks[i];
                          _updateProgress();
                        });
                      },
                    ),
                  ),
                ),
              ],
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
