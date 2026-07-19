import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path_pkg;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DbChatbotApp());
}

class DbChatbotApp extends StatelessWidget {
  const DbChatbotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DB Chatbot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0F0F0F),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00D4AA),
          secondary: Color(0xFF00D4AA),
          surface: Color(0xFF1A1A1A),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class ChatMessage {
  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String? sqlQuery;
  final List<Map<String, dynamic>>? results;
  final int? feedback;

  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.sqlQuery,
    this.results,
    this.feedback,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'isUser': isUser ? 1 : 0,
    'timestamp': timestamp.toIso8601String(),
    'sqlQuery': sqlQuery,
    'results': results != null ? jsonEncode(results) : null,
    'feedback': feedback,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'],
    text: json['text'],
    isUser: json['isUser'] == 1,
    timestamp: DateTime.parse(json['timestamp']),
    sqlQuery: json['sqlQuery'],
    results: json['results'] != null ? List<Map<String, dynamic>>.from(jsonDecode(json['results'])) : null,
    feedback: json['feedback'],
  );
}

class LearnedPattern {
  final String id;
  final String naturalLanguage;
  final String sqlPattern;
  final int useCount;
  final double successRate;
  final DateTime lastUsed;
  final String? tableContext;

  LearnedPattern({
    required this.id,
    required this.naturalLanguage,
    required this.sqlPattern,
    required this.useCount,
    required this.successRate,
    required this.lastUsed,
    this.tableContext,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'naturalLanguage': naturalLanguage,
    'sqlPattern': sqlPattern,
    'useCount': useCount,
    'successRate': successRate,
    'lastUsed': lastUsed.toIso8601String(),
    'tableContext': tableContext,
  };

  factory LearnedPattern.fromJson(Map<String, dynamic> json) => LearnedPattern(
    id: json['id'],
    naturalLanguage: json['naturalLanguage'],
    sqlPattern: json['sqlPattern'],
    useCount: json['useCount'],
    successRate: json['successRate'],
    lastUsed: DateTime.parse(json['lastUsed']),
    tableContext: json['tableContext'],
  );
}

class NlToSqlEngine {
  List<LearnedPattern> patterns = [];
  Database? db;
  Map<String, List<Map<String, dynamic>>> schema = {};

  Future<void> loadPatterns() async {
    final prefs = await SharedPreferences.getInstance();
    final patternsJson = prefs.getStringList('learnedPatterns') ?? [];
    patterns = patternsJson.map((p) => LearnedPattern.fromJson(jsonDecode(p))).toList();
  }

  Future<void> savePatterns() async {
    final prefs = await SharedPreferences.getInstance();
    final patternsJson = patterns.map((p) => jsonEncode(p.toJson())).toList();
    await prefs.setStringList('learnedPatterns', patternsJson);
  }

  Future<void> analyzeSchema(Database database) async {
    db = database;
    schema = {};
    final tablesResult = await database.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'android_%'"
    );
    for (final tableRow in tablesResult) {
      final tableName = tableRow['name'] as String;
      final columnsResult = await database.rawQuery('PRAGMA table_info($tableName)');
      schema[tableName] = columnsResult;
    }
  }

  String _normalizeInput(String input) {
    return input.toLowerCase()
      .replaceAll(RegExp(r'[^\w\s]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  }

  Future<Map<String, dynamic>> convertToSql(String naturalLanguage) async {
    final normalized = _normalizeInput(naturalLanguage);

    final matchingPattern = _findBestPattern(normalized);
    if (matchingPattern != null && matchingPattern.successRate > 0.7) {
      final sql = _applyPattern(matchingPattern, normalized);
      return {
        'sql': sql,
        'explanation': 'Using learned pattern (confidence: ${(matchingPattern.successRate * 100).toStringAsFixed(0)}%)',
        'confidence': matchingPattern.successRate
      };
    }

    return _ruleBasedParse(normalized);
  }

  LearnedPattern? _findBestPattern(String input) {
    if (patterns.isEmpty) return null;
    LearnedPattern? best;
    double bestScore = 0;

    for (final pattern in patterns) {
      final patternWords = pattern.naturalLanguage.split(' ');
      final inputWords = input.split(' ');
      int matches = 0;
      for (final pw in patternWords) {
        if (inputWords.any((iw) => iw.contains(pw) || pw.contains(iw))) {
          matches++;
        }
      }
      final score = (matches / patternWords.length) * pattern.successRate;
      if (score > bestScore && score > 0.3) {
        bestScore = score;
        best = pattern;
      }
    }
    return best;
  }

  String _applyPattern(LearnedPattern pattern, String input) {
    String sql = pattern.sqlPattern;
    final numbers = RegExp(r'\d+').allMatches(input).map((m) => m.group(0)).toList();
    for (int i = 0; i < numbers.length && i < 3; i++) {
      sql = sql.replaceFirst('?', numbers[i]!);
    }
    return sql;
  }

  Map<String, dynamic> _ruleBasedParse(String input) {
    String sql = '';
    String explanation = '';
    double confidence = 0.5;

    final isSelect = input.contains('show') || input.contains('list') || input.contains('get') || input.contains('find') || input.contains('what') || input.contains('how many');
    final isCount = input.contains('how many') || input.contains('count') || input.contains('number of');
    final isSum = input.contains('total') || input.contains('sum') || input.contains('all');

    String? targetTable;
    for (final tableName in schema.keys) {
      if (input.contains(tableName.toLowerCase()) || input.contains(tableName.toLowerCase().replaceAll('_', ' '))) {
        targetTable = tableName;
        break;
      }
    }

    List<String> mentionedColumns = [];
    if (targetTable != null && schema.containsKey(targetTable)) {
      for (final col in schema[targetTable]!) {
        final colName = (col['name'] as String).toLowerCase();
        if (input.contains(colName) || input.contains(colName.replaceAll('_', ' '))) {
          mentionedColumns.add(col['name'] as String);
        }
      }
    }

    if (isSelect || (!input.contains('add') && !input.contains('update') && !input.contains('delete'))) {
      if (isCount) {
        sql = 'SELECT COUNT(*) FROM ${targetTable ?? "?"}';
        explanation = 'Counting records';
      } else if (isSum && mentionedColumns.isNotEmpty) {
        sql = 'SELECT SUM(${mentionedColumns.first}) FROM ${targetTable ?? "?"}';
        explanation = 'Calculating sum';
      } else if (mentionedColumns.isNotEmpty) {
        sql = 'SELECT ${mentionedColumns.join(", ")} FROM ${targetTable ?? "?"}';
        explanation = 'Selecting specific columns';
      } else {
        sql = 'SELECT * FROM ${targetTable ?? "?"}';
        explanation = 'Selecting all columns';
      }

      if (input.contains('where') || input.contains('with') || input.contains('for')) {
        final conditions = _extractConditions(input, targetTable);
        if (conditions.isNotEmpty) {
          sql += ' WHERE $conditions';
        }
      }

      if (input.contains('order') || input.contains('sort') || input.contains('latest') || input.contains('recent')) {
        if (mentionedColumns.isNotEmpty) {
          sql += ' ORDER BY ${mentionedColumns.first} DESC';
        } else {
          sql += ' ORDER BY rowid DESC';
        }
      }

      final limitMatch = RegExp(r'(top|first|last|limit)\s*(\d+)').firstMatch(input);
      if (limitMatch != null) {
        sql += ' LIMIT ${limitMatch.group(2)}';
      }

      confidence = targetTable != null ? 0.7 : 0.3;
    }
    else if (input.contains('add') || input.contains('create') || input.contains('new')) {
      sql = 'INSERT INTO ${targetTable ?? "?"} (...) VALUES (...)';
      explanation = 'Insert new record (needs manual completion)';
      confidence = 0.3;
    }
    else if (input.contains('update') || input.contains('change') || input.contains('set') || input.contains('modify')) {
      sql = 'UPDATE ${targetTable ?? "?"} SET ... WHERE ...';
      explanation = 'Update records (needs manual completion)';
      confidence = 0.3;
    }
    else if (input.contains('delete') || input.contains('remove') || input.contains('drop')) {
      sql = 'DELETE FROM ${targetTable ?? "?"} WHERE ...';
      explanation = 'Delete records (needs manual completion)';
      confidence = 0.2;
    }

    return {'sql': sql, 'explanation': explanation, 'confidence': confidence};
  }

  String _extractConditions(String input, String? tableName) {
    final conditions = <String>[];
    if (tableName != null && schema.containsKey(tableName)) {
      for (final col in schema[tableName]!) {
        final colName = col['name'] as String;
        final colLower = colName.toLowerCase();
        final eqPattern = RegExp('$colLower\\s*(is|=|equals?)\\s*([^\\s]+)');
        final eqMatch = eqPattern.firstMatch(input);
        if (eqMatch != null) {
          conditions.add('$colName = "${eqMatch.group(2)}"');
        }
        final gtPattern = RegExp('$colLower\\s*(more than|greater than|over|above|>)\\s*(\\d+)');
        final gtMatch = gtPattern.firstMatch(input);
        if (gtMatch != null) {
          conditions.add('$colName > ${gtMatch.group(2)}');
        }
        final ltPattern = RegExp('$colLower\\s*(less than|under|below|<)\\s*(\\d+)');
        final ltMatch = ltPattern.firstMatch(input);
        if (ltMatch != null) {
          conditions.add('$colName < ${ltMatch.group(2)}');
        }
      }
    }
    return conditions.join(' AND ');
  }

  Future<void> learnFromFeedback(String naturalLanguage, String sqlQuery, bool wasCorrect, String? correctedSql) async {
    final normalized = _normalizeInput(naturalLanguage);
    final existingIndex = patterns.indexWhere((p) => _normalizeInput(p.naturalLanguage) == normalized);

    if (existingIndex >= 0) {
      final existing = patterns[existingIndex];
      final newUseCount = existing.useCount + 1;
      final newSuccessRate = ((existing.successRate * existing.useCount) + (wasCorrect ? 1.0 : 0.0)) / newUseCount;

      patterns[existingIndex] = LearnedPattern(
        id: existing.id,
        naturalLanguage: existing.naturalLanguage,
        sqlPattern: correctedSql ?? existing.sqlPattern,
        useCount: newUseCount,
        successRate: newSuccessRate,
        lastUsed: DateTime.now(),
        tableContext: existing.tableContext,
      );
    } else {
      patterns.add(LearnedPattern(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        naturalLanguage: naturalLanguage,
        sqlPattern: correctedSql ?? sqlQuery,
        useCount: 1,
        successRate: wasCorrect ? 1.0 : 0.0,
        lastUsed: DateTime.now(),
        tableContext: schema.keys.join(','),
      ));
    }
    await savePatterns();
  }

  List<Map<String, dynamic>> getSchemaInfo() {
    final result = <Map<String, dynamic>>[];
    for (final entry in schema.entries) {
      result.add({
        'table': entry.key,
        'columns': entry.value.map((c) => {
          'name': c['name'],
          'type': c['type'],
          'notNull': c['notnull'] == 1,
          'pk': c['pk'] == 1,
        }).toList(),
      });
    }
    return result;
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Database? db;
  final NlToSqlEngine engine = NlToSqlEngine();
  final List<ChatMessage> messages = [];
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool isLoading = false;
  bool isDbConnected = false;
  String dbPath = '';
  int learnedPatternsCount = 0;

  @override
  void initState() {
    super.initState();
    _initEngine();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await Permission.storage.request();
    if (Platform.isAndroid) {
      await Permission.manageExternalStorage.request();
    }
  }

  Future<void> _initEngine() async {
    await engine.loadPatterns();
    setState(() => learnedPatternsCount = engine.patterns.length);
    _loadChatHistory();
  }

  Future<void> _loadChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = prefs.getStringList('chatHistory') ?? [];
    setState(() {
      messages.addAll(historyJson.map((j) => ChatMessage.fromJson(jsonDecode(j))));
    });
  }

  Future<void> _saveChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = messages.map((m) => jsonEncode(m.toJson())).toList();
    await prefs.setStringList('chatHistory', historyJson);
  }

  Future<void> _pickDatabase() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['db', 'sqlite', 'sqlite3'],
      allowMultiple: false,
    );
    if (result != null && result.files.single.path != null) {
      await _connectDatabase(result.files.single.path!);
    }
  }

  Future<void> _connectDatabase(String path) async {
    try {
      db = await openDatabase(path, readOnly: false);
      await engine.analyzeSchema(db!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lastDbPath', path);
      setState(() {
        isDbConnected = true;
        dbPath = path;
      });
      _addBotMessage('Connected to database: ' + path.split('/').last + '\n\nFound tables: ' + engine.schema.keys.join(', ') + '\n\nAsk me anything about your data!');
    } catch (e) {
      _addBotMessage('Error connecting to database: ' + e.toString());
    }
  }

  Future<void> _createNewDatabase() async {
    final dir = await getApplicationDocumentsDirectory();
    final newDbPath = path_pkg.join(dir.path, 'chatbot_db_' + DateTime.now().millisecondsSinceEpoch.toString() + '.db');
    final newDb = await openDatabase(newDbPath, version: 1,
      onCreate: (Database db, int version) async {
        await db.execute('CREATE TABLE users (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, email TEXT, created_at TEXT)');
        await db.execute('CREATE TABLE orders (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, amount REAL, status TEXT, created_at TEXT, FOREIGN KEY (user_id) REFERENCES users(id))');
      },
    );
    await newDb.insert('users', {'name': 'Alice', 'email': 'alice@example.com', 'created_at': DateTime.now().toIso8601String()});
    await newDb.insert('users', {'name': 'Bob', 'email': 'bob@example.com', 'created_at': DateTime.now().toIso8601String()});
    await newDb.insert('orders', {'user_id': 1, 'amount': 99.99, 'status': 'completed', 'created_at': DateTime.now().toIso8601String()});
    await newDb.insert('orders', {'user_id': 2, 'amount': 49.50, 'status': 'pending', 'created_at': DateTime.now().toIso8601String()});
    await _connectDatabase(newDbPath);
  }

  void _addUserMessage(String text) {
    setState(() {
      messages.add(ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      ));
    });
    _scrollToBottom();
    _saveChatHistory();
  }

  void _addBotMessage(String text, {String? sqlQuery, List<Map<String, dynamic>>? results}) {
    setState(() {
      messages.add(ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        isUser: false,
        timestamp: DateTime.now(),
        sqlQuery: sqlQuery,
        results: results,
      ));
    });
    _scrollToBottom();
    _saveChatHistory();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    _addUserMessage(text);
    
    if (!isDbConnected) {
      _addBotMessage('Please connect a database first. Tap Open DB or New Sample DB above.');
      return;
    }
    
    setState(() => isLoading = true);
    
    try {
      final result = await engine.convertToSql(text);
      
      if (result['confidence'] < 0.5 || (result['sql'] as String).contains('?')) {
        _addBotMessage(
          'I am not sure about this query. Here is my best guess:\n\n' + result['sql'] + '\n\n' + result['explanation'] + '\n\nCan you tell me which table and columns you want to query?',
          sqlQuery: result['sql'],
        );
      } else {
        List<Map<String, dynamic>> queryResults = [];
        try {
          queryResults = await db!.rawQuery(result['sql']);
        } catch (e) {
          _addBotMessage(
            'Generated SQL:\n' + result['sql'] + '\n\nError: ' + e.toString() + '\n\nCan you correct this query?',
            sqlQuery: result['sql'],
          );
          setState(() => isLoading = false);
          return;
        }
        
        String response = 'Query executed successfully!\n\n' + result['sql'] + '\n\n';
        if (queryResults.isEmpty) {
          response += 'No results found.';
        } else {
          response += queryResults.length.toString() + ' result(s):\n\n';
          final columns = queryResults.first.keys.toList();
          response += columns.join(' | ') + '\n';
          response += columns.map((_) => '---').join(' | ') + '\n';
          for (final row in queryResults.take(20)) {
            response += columns.map((c) => row[c]?.toString() ?? 'NULL').join(' | ') + '\n';
          }
          if (queryResults.length > 20) {
            response += '\n... and ' + (queryResults.length - 20).toString() + ' more rows';
          }
        }
        _addBotMessage(response, sqlQuery: result['sql'], results: queryResults);
      }
    } catch (e) {
      _addBotMessage('Error processing your request: ' + e.toString());
    }
    
    setState(() => isLoading = false);
  }

  void _showFeedbackDialog(ChatMessage message, bool isPositive) {
    if (isPositive) {
      engine.learnFromFeedback(message.text, message.sqlQuery ?? '', true, null);
      _updateMessageFeedback(message.id, 1);
      _showSnack('Thanks! I will remember this pattern.');
    } else {
      _showCorrectionDialog(message);
    }
  }

  void _showCorrectionDialog(ChatMessage message) {
    final correctionController = TextEditingController(text: message.sqlQuery ?? '');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Correct the SQL', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: correctionController,
          maxLines: 5,
          style: const TextStyle(color: Colors.white, fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: 'Enter the correct SQL query...',
            hintStyle: TextStyle(color: Colors.grey[600]),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Colors.grey[400])),
          ),
          TextButton(
            onPressed: () async {
              final corrected = correctionController.text.trim();
              if (corrected.isNotEmpty) {
                await engine.learnFromFeedback(message.text, message.sqlQuery ?? '', false, corrected);
                _updateMessageFeedback(message.id, -1);
                try {
                  final results = await db!.rawQuery(corrected);
                  String response = 'Corrected query executed!\n\n' + corrected + '\n\n';
                  if (results.isEmpty) {
                    response += 'No results found.';
                  } else {
                    response += results.length.toString() + ' result(s):\n\n';
                    final columns = results.first.keys.toList();
                    response += columns.join(' | ') + '\n';
                    response += columns.map((_) => '---').join(' | ') + '\n';
                    for (final row in results.take(20)) {
                      response += columns.map((c) => row[c]?.toString() ?? 'NULL').join(' | ') + '\n';
                    }
                  }
                  _addBotMessage(response, sqlQuery: corrected, results: results);
                } catch (e) {
                  _addBotMessage('Even the corrected query failed: ' + e.toString());
                }
              }
              Navigator.pop(context);
              _showSnack('Thanks! I learned from your correction.');
            },
            child: const Text('Save & Run', style: TextStyle(color: Color(0xFF00D4AA), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _updateMessageFeedback(String messageId, int feedback) {
    setState(() {
      final index = messages.indexWhere((m) => m.id == messageId);
      if (index >= 0) {
        final old = messages[index];
        messages[index] = ChatMessage(
          id: old.id,
          text: old.text,
          isUser: old.isUser,
          timestamp: old.timestamp,
          sqlQuery: old.sqlQuery,
          results: old.results,
          feedback: feedback,
        );
      }
    });
    _saveChatHistory();
    setState(() => learnedPatternsCount = engine.patterns.length);
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: const Color(0xFF00D4AA)),
    );
  }

class _HomeScreenState extends State<HomeScreen> {
  Database? db;
  final NlToSqlEngine engine = NlToSqlEngine();
  final List<ChatMessage> messages = [];
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool isLoading = false;
  bool isDbConnected = false;
  String dbPath = '';
  int learnedPatternsCount = 0;

  @override
  void initState() {
    super.initState();
    _initEngine();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await Permission.storage.request();
    if (Platform.isAndroid) {
      await Permission.manageExternalStorage.request();
    }
  }

  Future<void> _initEngine() async {
    await engine.loadPatterns();
    setState(() => learnedPatternsCount = engine.patterns.length);
    _loadChatHistory();
  }

  Future<void> _loadChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = prefs.getStringList('chatHistory') ?? [];
    setState(() {
      messages.addAll(historyJson.map((j) => ChatMessage.fromJson(jsonDecode(j))));
    });
  }

  Future<void> _saveChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = messages.map((m) => jsonEncode(m.toJson())).toList();
    await prefs.setStringList('chatHistory', historyJson);
  }

  Future<void> _pickDatabase() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['db', 'sqlite', 'sqlite3'],
      allowMultiple: false,
    );
    if (result != null && result.files.single.path != null) {
      await _connectDatabase(result.files.single.path!);
    }
  }

  Future<void> _connectDatabase(String path) async {
    try {
      db = await openDatabase(path, readOnly: false);
      await engine.analyzeSchema(db!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lastDbPath', path);
      setState(() {
        isDbConnected = true;
        dbPath = path;
      });
      _addBotMessage('Connected to database: ' + path.split('/').last + '\n\nFound tables: ' + engine.schema.keys.join(', ') + '\n\nAsk me anything about your data!');
    } catch (e) {
      _addBotMessage('Error connecting to database: ' + e.toString());
    }
  }

  Future<void> _createNewDatabase() async {
    final dir = await getApplicationDocumentsDirectory();
    final newDbPath = path_pkg.join(dir.path, 'chatbot_db_' + DateTime.now().millisecondsSinceEpoch.toString() + '.db');
    final newDb = await openDatabase(newDbPath, version: 1,
      onCreate: (Database db, int version) async {
        await db.execute('CREATE TABLE users (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, email TEXT, created_at TEXT)');
        await db.execute('CREATE TABLE orders (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, amount REAL, status TEXT, created_at TEXT, FOREIGN KEY (user_id) REFERENCES users(id))');
      },
    );
    await newDb.insert('users', {'name': 'Alice', 'email': 'alice@example.com', 'created_at': DateTime.now().toIso8601String()});
    await newDb.insert('users', {'name': 'Bob', 'email': 'bob@example.com', 'created_at': DateTime.now().toIso8601String()});
    await newDb.insert('orders', {'user_id': 1, 'amount': 99.99, 'status': 'completed', 'created_at': DateTime.now().toIso8601String()});
    await newDb.insert('orders', {'user_id': 2, 'amount': 49.50, 'status': 'pending', 'created_at': DateTime.now().toIso8601String()});
    await _connectDatabase(newDbPath);
  }

  void _addUserMessage(String text) {
    setState(() {
      messages.add(ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      ));
    });
    _scrollToBottom();
    _saveChatHistory();
  }

  void _addBotMessage(String text, {String? sqlQuery, List<Map<String, dynamic>>? results}) {
    setState(() {
      messages.add(ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        text: text,
        isUser: false,
        timestamp: DateTime.now(),
        sqlQuery: sqlQuery,
        results: results,
      ));
    });
    _scrollToBottom();
    _saveChatHistory();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    _addUserMessage(text);
    
    if (!isDbConnected) {
      _addBotMessage('Please connect a database first. Tap Open DB or New Sample DB above.');
      return;
    }
    
    setState(() => isLoading = true);
    
    try {
      final result = await engine.convertToSql(text);
      
      if (result['confidence'] < 0.5 || (result['sql'] as String).contains('?')) {
        _addBotMessage(
          'I am not sure about this query. Here is my best guess:\n\n' + result['sql'] + '\n\n' + result['explanation'] + '\n\nCan you tell me which table and columns you want to query?',
          sqlQuery: result['sql'],
        );
      } else {
        List<Map<String, dynamic>> queryResults = [];
        try {
          queryResults = await db!.rawQuery(result['sql']);
        } catch (e) {
          _addBotMessage(
            'Generated SQL:\n' + result['sql'] + '\n\nError: ' + e.toString() + '\n\nCan you correct this query?',
            sqlQuery: result['sql'],
          );
          setState(() => isLoading = false);
          return;
        }
        
        String response = 'Query executed successfully!\n\n' + result['sql'] + '\n\n';
        if (queryResults.isEmpty) {
          response += 'No results found.';
        } else {
          response += queryResults.length.toString() + ' result(s):\n\n';
          final columns = queryResults.first.keys.toList();
          response += columns.join(' | ') + '\n';
          response += columns.map((_) => '---').join(' | ') + '\n';
          for (final row in queryResults.take(20)) {
            response += columns.map((c) => row[c]?.toString() ?? 'NULL').join(' | ') + '\n';
          }
          if (queryResults.length > 20) {
            response += '\n... and ' + (queryResults.length - 20).toString() + ' more rows';
          }
        }
        _addBotMessage(response, sqlQuery: result['sql'], results: queryResults);
      }
    } catch (e) {
      _addBotMessage('Error processing your request: ' + e.toString());
    }
    
    setState(() => isLoading = false);
  }

  void _showFeedbackDialog(ChatMessage message, bool isPositive) {
    if (isPositive) {
      engine.learnFromFeedback(message.text, message.sqlQuery ?? '', true, null);
      _updateMessageFeedback(message.id, 1);
      _showSnack('Thanks! I will remember this pattern.');
    } else {
      _showCorrectionDialog(message);
    }
  }

  void _showCorrectionDialog(ChatMessage message) {
    final correctionController = TextEditingController(text: message.sqlQuery ?? '');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Correct the SQL', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: correctionController,
          maxLines: 5,
          style: const TextStyle(color: Colors.white, fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: 'Enter the correct SQL query...',
            hintStyle: TextStyle(color: Colors.grey[600]),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Colors.grey[400])),
          ),
          TextButton(
            onPressed: () async {
              final corrected = correctionController.text.trim();
              if (corrected.isNotEmpty) {
                await engine.learnFromFeedback(message.text, message.sqlQuery ?? '', false, corrected);
                _updateMessageFeedback(message.id, -1);
                try {
                  final results = await db!.rawQuery(corrected);
                  String response = 'Corrected query executed!\n\n' + corrected + '\n\n';
                  if (results.isEmpty) {
                    response += 'No results found.';
                  } else {
                    response += results.length.toString() + ' result(s):\n\n';
                    final columns = results.first.keys.toList();
                    response += columns.join(' | ') + '\n';
                    response += columns.map((_) => '---').join(' | ') + '\n';
                    for (final row in results.take(20)) {
                      response += columns.map((c) => row[c]?.toString() ?? 'NULL').join(' | ') + '\n';
                    }
                  }
                  _addBotMessage(response, sqlQuery: corrected, results: results);
                } catch (e) {
                  _addBotMessage('Even the corrected query failed: ' + e.toString());
                }
              }
              Navigator.pop(context);
              _showSnack('Thanks! I learned from your correction.');
            },
            child: const Text('Save & Run', style: TextStyle(color: Color(0xFF00D4AA), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _updateMessageFeedback(String messageId, int feedback) {
    setState(() {
      final index = messages.indexWhere((m) => m.id == messageId);
      if (index >= 0) {
        final old = messages[index];
        messages[index] = ChatMessage(
          id: old.id,
          text: old.text,
          isUser: old.isUser,
          timestamp: old.timestamp,
          sqlQuery: old.sqlQuery,
          results: old.results,
          feedback: feedback,
        );
      }
    });
    _saveChatHistory();
    setState(() => learnedPatternsCount = engine.patterns.length);
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: const Color(0xFF00D4AA)),
    );
  }


  void _showSchema() {
    if (!isDbConnected) {
      _showSnack('No database connected');
      return;
    }
    final schemaInfo = engine.getSchemaInfo();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey[700], borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Database Schema', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: schemaInfo.length,
                itemBuilder: (context, i) {
                  final table = schemaInfo[i];
                  final columns = (table['columns'] as List).cast<Map<String, dynamic>>();
                  return ExpansionTile(
                    title: Text(table['table'], style: const TextStyle(color: Color(0xFF00D4AA), fontWeight: FontWeight.w700, fontSize: 16)),
                    children: columns.map((col) => ListTile(
                      dense: true,
                      title: Text(col['name'].toString(), style: const TextStyle(color: Colors.white70, fontSize: 14)),
                      subtitle: Text(col['type'].toString() + (col['pk'] == true ? ' (PK)' : '') + (col['notNull'] == true ? ' NOT NULL' : ''), style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    )).toList(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLearnedPatterns() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[700], borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text('Learned Patterns (' + learnedPatternsCount.toString() + ')', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 16),
            Expanded(
              child: engine.patterns.isEmpty
                ? Center(child: Text('No patterns learned yet. Use the chatbot and give feedback!', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])))
                : ListView.builder(
                    itemCount: engine.patterns.length,
                    itemBuilder: (context, i) {
                      final p = engine.patterns[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: const Color(0xFF252525), borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('"' + p.naturalLanguage + '"', style: const TextStyle(color: Colors.white, fontSize: 14, fontStyle: FontStyle.italic)),
                            const SizedBox(height: 4),
                            Text(p.sqlPattern, style: TextStyle(color: Colors.grey[400], fontSize: 12, fontFamily: 'monospace')),
                            const SizedBox(height: 4),
                            Row(children: [
                              _buildStatChip('Used ' + p.useCount.toString() + 'x'),
                              const SizedBox(width: 6),
                              _buildStatChip((p.successRate * 100).toStringAsFixed(0) + '% success'),
                            ]),
                          ],
                        ),
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xFF333333), borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[400], fontWeight: FontWeight.w600)),
    );
  }

  Future<void> _clearChat() async {
    setState(() => messages.clear());
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('chatHistory');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(color: const Color(0xFF1A1A1A), border: Border(bottom: BorderSide(color: Colors.grey[900]!))),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: const Color(0xFF00D4AA).withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.smart_toy, color: Color(0xFF00D4AA), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('DB Chatbot', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                            const SizedBox(height: 2),
                            Text(
                              isDbConnected ? 'Connected: ' + dbPath.split('/').last : 'No database connected',
                              style: TextStyle(fontSize: 12, color: isDbConnected ? const Color(0xFF00D4AA) : Colors.grey[600]),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (learnedPatternsCount > 0)
                        GestureDetector(
                          onTap: _showLearnedPatterns,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: const Color(0xFF00D4AA).withOpacity(0.15), borderRadius: BorderRadius.circular(20)),
                            child: Text(learnedPatternsCount.toString() + ' patterns', style: const TextStyle(fontSize: 11, color: Color(0xFF00D4AA), fontWeight: FontWeight.w700)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _buildHeaderButton(icon: Icons.folder_open, label: 'Open DB', onTap: _pickDatabase)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildHeaderButton(icon: Icons.add_circle, label: 'New Sample DB', onTap: _createNewDatabase)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildHeaderButton(icon: Icons.table_chart, label: 'Schema', onTap: _showSchema, disabled: !isDbConnected)),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey[800]),
                        const SizedBox(height: 16),
                        Text('Ask me about your database', style: TextStyle(color: Colors.grey[700], fontSize: 16)),
                        const SizedBox(height: 8),
                        Text('Examples:\n"Show all users"\n"How many orders?"\n"List completed orders"', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.5)),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) => _buildMessageBubble(messages[index]),
                  ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              decoration: BoxDecoration(color: const Color(0xFF1A1A1A), border: Border(top: BorderSide(color: Colors.grey[900]!))),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: isDbConnected ? 'Ask about your data...' : 'Connect a database first...',
                          hintStyle: TextStyle(color: Colors.grey[700]),
                          filled: true,
                          fillColor: const Color(0xFF252525),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                        enabled: isDbConnected,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(color: isDbConnected ? const Color(0xFF00D4AA) : Colors.grey[800], borderRadius: BorderRadius.circular(12)),
                      child: IconButton(
                        icon: isLoading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.send, color: Colors.white),
                        onPressed: isLoading || !isDbConnected ? null : _sendMessage,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderButton({required IconData icon, required String label, required VoidCallback onTap, bool disabled = false}) {
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: disabled ? const Color(0xFF1A1A1A) : const Color(0xFF252525),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: disabled ? Colors.grey[850]! : const Color(0xFF333333)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: disabled ? Colors.grey[700] : const Color(0xFF00D4AA)),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 10, color: disabled ? Colors.grey[700] : Colors.grey[400], fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
        child: Column(
          crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isUser ? const Color(0xFF00D4AA) : const Color(0xFF252525),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4), bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message.text, style: TextStyle(color: isUser ? const Color(0xFF0F0F0F) : Colors.white, fontSize: 14, height: 1.5)),
                  if (message.sqlQuery != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: const Color(0xFF0F0F0F), borderRadius: BorderRadius.circular(8)),
                      child: Text(message.sqlQuery!, style: const TextStyle(color: Color(0xFF00D4AA), fontSize: 12, fontFamily: 'monospace', height: 1.4)),
                    ),
                  ],
                ],
              ),
            ),
            if (!isUser && message.sqlQuery != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(Icons.thumb_up, size: 16, color: message.feedback == 1 ? const Color(0xFF00D4AA) : Colors.grey[600]),
                      onPressed: () => _showFeedbackDialog(message, true),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                    IconButton(
                      icon: Icon(Icons.thumb_down, size: 16, color: message.feedback == -1 ? Colors.red : Colors.grey[600]),
                      onPressed: () => _showFeedbackDialog(message, false),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
              child: Text(DateFormat('HH:mm').format(message.timestamp), style: TextStyle(fontSize: 10, color: Colors.grey[700])),
            ),
          ],
        ),
      ),
    );
  }
}
}
