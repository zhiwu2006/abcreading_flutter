# Flutter 集成 Gemini API 完整方案

## 一、前期准备

### 1. 获取 API Key
```
1. 访问 Google AI Studio (https://makersuite.google.com/app/apikey)
2. 创建新的 API Key
3. 保存好密钥（注意保密）
```

### 2. 创建 Flutter 项目
```bash
flutter create word_lookup_app
cd word_lookup_app
```

## 二、项目结构规划

```
lib/
├── main.dart
├── models/
│   ├── word_definition.dart      # 单词定义数据模型
│   └── api_response.dart          # API 响应模型
├── services/
│   ├── gemini_service.dart        # Gemini API 服务
│   └── word_service.dart          # 单词查询服务
├── screens/
│   ├── home_screen.dart           # 主页面
│   └── word_detail_screen.dart    # 单词详情页
├── widgets/
│   ├── search_bar_widget.dart     # 搜索栏
│   └── definition_card.dart       # 定义卡片
└── utils/
    └── constants.dart              # 常量配置
```

## 三、具体实现步骤

### Step 1: 添加依赖

在 `pubspec.yaml` 中添加：

```yaml
dependencies:
  flutter:
    sdk: flutter
  http: ^1.1.0
  flutter_dotenv: ^5.1.0
  provider: ^6.1.1  # 状态管理（可选）
  shared_preferences: ^2.2.2  # 缓存（可选）

dev_dependencies:
  flutter_test:
    sdk: flutter
```

### Step 2: 配置环境变量

创建 `.env` 文件（根目录）：
```env
GEMINI_API_KEY=your_api_key_here
```

更新 `pubspec.yaml`：
```yaml
assets:
  - .env
```

创建 `.gitignore` 确保不上传密钥：
```
.env
```

### Step 3: 创建数据模型

**lib/models/word_definition.dart**
```dart
class WordDefinition {
  final String word;
  final String pronunciation;
  final List<Definition> definitions;
  final List<String> examples;
  final String etymology;

  WordDefinition({
    required this.word,
    required this.pronunciation,
    required this.definitions,
    required this.examples,
    required this.etymology,
  });

  factory WordDefinition.fromJson(Map<String, dynamic> json) {
    return WordDefinition(
      word: json['word'] ?? '',
      pronunciation: json['pronunciation'] ?? '',
      definitions: (json['definitions'] as List?)
          ?.map((e) => Definition.fromJson(e))
          .toList() ?? [],
      examples: List<String>.from(json['examples'] ?? []),
      etymology: json['etymology'] ?? '',
    );
  }
}

class Definition {
  final String partOfSpeech;
  final String meaning;
  final String? chineseTranslation;

  Definition({
    required this.partOfSpeech,
    required this.meaning,
    this.chineseTranslation,
  });

  factory Definition.fromJson(Map<String, dynamic> json) {
    return Definition(
      partOfSpeech: json['partOfSpeech'] ?? '',
      meaning: json['meaning'] ?? '',
      chineseTranslation: json['chineseTranslation'],
    );
  }
}
```

### Step 4: 创建 Gemini Service

**lib/services/gemini_service.dart**
```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class GeminiService {
  static const String _baseUrl = 'https://generativelanguage.googleapis.com/v1beta/models';
  late final String _apiKey;
  
  GeminiService() {
    _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
  }

  Future<String> queryWord(String word) async {
    final url = Uri.parse(
      '$_baseUrl/gemini-pro:generateContent?key=$_apiKey'
    );

    final prompt = _buildPrompt(word);

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.4,
            'topK': 32,
            'topP': 1,
            'maxOutputTokens': 2048,
          }
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['candidates'][0]['content']['parts'][0]['text'];
        return text;
      } else {
        throw Exception('API Error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      throw Exception('Failed to query word: $e');
    }
  }

  String _buildPrompt(String word) {
    return '''
Please provide a comprehensive explanation of the word "$word" in the following JSON format:

{
  "word": "$word",
  "pronunciation": "phonetic transcription",
  "definitions": [
    {
      "partOfSpeech": "noun/verb/adjective/etc.",
      "meaning": "English definition",
      "chineseTranslation": "中文翻译"
    }
  ],
  "examples": [
    "Example sentence 1",
    "Example sentence 2"
  ],
  "etymology": "Word origin and history"
}

Please ensure:
1. Accurate pronunciation using IPA
2. Multiple definitions if the word has different meanings
3. At least 2-3 practical example sentences
4. Brief etymology
5. Clear Chinese translations
6. Valid JSON format only, no markdown or extra text
''';
  }
}
```

### Step 5: 创建 Word Service（业务逻辑层）

**lib/services/word_service.dart**
```dart
import 'dart:convert';
import '../models/word_definition.dart';
import 'gemini_service.dart';

class WordService {
  final GeminiService _geminiService = GeminiService();

  Future<WordDefinition> lookupWord(String word) async {
    try {
      // 调用 Gemini API
      final response = await _geminiService.queryWord(word);
      
      // 清理响应（移除可能的 markdown 代码块标记）
      String cleanedResponse = response.trim();
      cleanedResponse = cleanedResponse.replaceAll('```json', '');
      cleanedResponse = cleanedResponse.replaceAll('```', '');
      cleanedResponse = cleanedResponse.trim();
      
      // 解析 JSON
      final jsonData = jsonDecode(cleanedResponse);
      
      return WordDefinition.fromJson(jsonData);
    } catch (e) {
      throw Exception('Failed to lookup word: $e');
    }
  }
}
```

### Step 6: 创建主页面

**lib/screens/home_screen.dart**
```dart
import 'package:flutter/material.dart';
import '../services/word_service.dart';
import '../models/word_definition.dart';
import 'word_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final WordService _wordService = WordService();
  bool _isLoading = false;
  String? _errorMessage;

  void _searchWord() async {
    final word = _searchController.text.trim();
    
    if (word.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a word')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final definition = await _wordService.lookupWord(word);
      
      if (mounted) {
        setState(() => _isLoading = false);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => WordDetailScreen(definition: definition),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Word Lookup'),
        backgroundColor: Colors.blue,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Enter a word...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onSubmitted: (_) => _searchWord(),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isLoading ? null : _searchWord,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Search', style: TextStyle(fontSize: 18)),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
```

### Step 7: 创建详情页面

**lib/screens/word_detail_screen.dart**
```dart
import 'package:flutter/material.dart';
import '../models/word_definition.dart';

class WordDetailScreen extends StatelessWidget {
  final WordDefinition definition;

  const WordDetailScreen({Key? key, required this.definition}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(definition.word),
        backgroundColor: Colors.blue,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 单词和发音
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      definition.word,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      definition.pronunciation,
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 定义
            const Text(
              'Definitions',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...definition.definitions.map((def) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      def.partOfSpeech,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.blue[700],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(def.meaning, style: const TextStyle(fontSize: 16)),
                    if (def.chineseTranslation != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        def.chineseTranslation!,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )),

            // 例句
            if (definition.examples.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Examples',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...definition.examples.map((example) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '• $example',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              )),
            ],

            // 词源
            if (definition.etymology.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Etymology',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    definition.etymology,
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
```

### Step 8: 更新 main.dart

**lib/main.dart**
```dart
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  await dotenv.load(fileName: ".env");
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Word Lookup',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
```

## 四、优化建议

### 1. 添加缓存机制
```dart
// lib/services/cache_service.dart
import 'package:shared_preferences```dart
// lib/services/cache_service.dart
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class CacheService {
  static const String _prefix = 'word_cache_';
  static const int _maxCacheAge = 7; // 天数

  Future<void> cacheWord(String word, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheData = {
      'data': data,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
    await prefs.setString('$_prefix$word', jsonEncode(cacheData));
  }

  Future<Map<String, dynamic>?> getCachedWord(String word) async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('$_prefix$word');
    
    if (cached == null) return null;
    
    final cacheData = jsonDecode(cached);
    final timestamp = cacheData['timestamp'] as int;
    final cacheDate = DateTime.fromMillisecondsSinceEpoch(timestamp);
    
    // 检查缓存是否过期
    if (DateTime.now().difference(cacheDate).inDays > _maxCacheAge) {
      await prefs.remove('$_prefix$word');
      return null;
    }
    
    return cacheData['data'] as Map<String, dynamic>;
  }

  Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    for (var key in keys) {
      if (key.startsWith(_prefix)) {
        await prefs.remove(key);
      }
    }
  }
}
```

### 2. 更新 WordService 使用缓存

**lib/services/word_service.dart (改进版)**
```dart
import 'dart:convert';
import '../models/word_definition.dart';
import 'gemini_service.dart';
import 'cache_service.dart';

class WordService {
  final GeminiService _geminiService = GeminiService();
  final CacheService _cacheService = CacheService();

  Future<WordDefinition> lookupWord(String word, {bool useCache = true}) async {
    try {
      // 先检查缓存
      if (useCache) {
        final cached = await _cacheService.getCachedWord(word.toLowerCase());
        if (cached != null) {
          return WordDefinition.fromJson(cached);
        }
      }

      // 调用 Gemini API
      final response = await _geminiService.queryWord(word);
      
      // 清理响应
      String cleanedResponse = response.trim();
      cleanedResponse = cleanedResponse.replaceAll('```json', '');
      cleanedResponse = cleanedResponse.replaceAll('```', '');
      cleanedResponse = cleanedResponse.trim();
      
      // 解析 JSON
      final jsonData = jsonDecode(cleanedResponse);
      
      // 缓存结果
      await _cacheService.cacheWord(word.toLowerCase(), jsonData);
      
      return WordDefinition.fromJson(jsonData);
    } catch (e) {
      throw Exception('Failed to lookup word: $e');
    }
  }

  Future<void> clearCache() async {
    await _cacheService.clearCache();
  }
}
```

### 3. 添加搜索历史

**lib/services/history_service.dart**
```dart
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class HistoryService {
  static const String _historyKey = 'search_history';
  static const int _maxHistory = 20;

  Future<List<String>> getHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = prefs.getString(_historyKey);
    if (historyJson == null) return [];
    
    final List<dynamic> decoded = jsonDecode(historyJson);
    return decoded.cast<String>();
  }

  Future<void> addToHistory(String word) async {
    final prefs = await SharedPreferences.getInstance();
    var history = await getHistory();
    
    // 移除重复项
    history.remove(word);
    
    // 添加到开头
    history.insert(0, word);
    
    // 限制历史记录数量
    if (history.length > _maxHistory) {
      history = history.sublist(0, _maxHistory);
    }
    
    await prefs.setString(_historyKey, jsonEncode(history));
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }

  Future<void> removeFromHistory(String word) async {
    final prefs = await SharedPreferences.getInstance();
    var history = await getHistory();
    history.remove(word);
    await prefs.setString(_historyKey, jsonEncode(history));
  }
}
```

### 4. 改进 HomeScreen 添加历史记录

**lib/screens/home_screen.dart (完整版)**
```dart
import 'package:flutter/material.dart';
import '../services/word_service.dart';
import '../services/history_service.dart';
import '../models/word_definition.dart';
import 'word_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final WordService _wordService = WordService();
  final HistoryService _historyService = HistoryService();
  
  bool _isLoading = false;
  String? _errorMessage;
  List<String> _searchHistory = [];
  bool _showHistory = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _searchController.addListener(() {
      setState(() {
        _showHistory = _searchController.text.isEmpty && _searchHistory.isNotEmpty;
      });
    });
  }

  Future<void> _loadHistory() async {
    final history = await _historyService.getHistory();
    setState(() {
      _searchHistory = history;
      _showHistory = _searchController.text.isEmpty && history.isNotEmpty;
    });
  }

  void _searchWord([String? word]) async {
    final searchWord = word ?? _searchController.text.trim();
    
    if (searchWord.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a word')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _showHistory = false;
    });

    try {
      final definition = await _wordService.lookupWord(searchWord);
      await _historyService.addToHistory(searchWord);
      await _loadHistory();
      
      if (mounted) {
        setState(() => _isLoading = false);
        _searchController.clear();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => WordDetailScreen(definition: definition),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Error: ${e.toString()}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Word Lookup'),
        backgroundColor: Colors.blue,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'clear_cache') {
                await _wordService.clearCache();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Cache cleared')),
                  );
                }
              } else if (value == 'clear_history') {
                await _historyService.clearHistory();
                await _loadHistory();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('History cleared')),
                  );
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'clear_cache',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep),
                    SizedBox(width: 8),
                    Text('Clear Cache'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear_history',
                child: Row(
                  children: [
                    Icon(Icons.history),
                    SizedBox(width: 8),
                    Text('Clear History'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Enter a word...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[100],
                  ),
                  onSubmitted: (_) => _searchWord(),
                  autofocus: false,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _isLoading ? null : () => _searchWord(),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Search', style: TextStyle(fontSize: 18)),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red[700]),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(color: Colors.red[700]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          
          // 搜索历史
          if (_showHistory && _searchHistory.isNotEmpty)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Recent Searches',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[700],
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await _historyService.clearHistory();
                            await _loadHistory();
                          },
                          child: const Text('Clear All'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: _searchHistory.length,
                      itemBuilder: (context, index) {
                        final word = _searchHistory[index];
                        return ListTile(
                          leading: const Icon(Icons.history),
                          title: Text(word),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () async {
                              await _historyService.removeFromHistory(word);
                              await _loadHistory();
                            },
                          ),
                          onTap: () {
                            _searchController.text = word;
                            _searchWord(word);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
```

### 5. 添加错误处理和重试机制

**lib/services/gemini_service.dart (改进版)**
```dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class GeminiService {
  static const String _baseUrl = 'https://generativelanguage.googleapis.com/v1beta/models';
  late final String _apiKey;
  static const int _maxRetries = 3;
  static const Duration _timeout = Duration(seconds: 30);
  
  GeminiService() {
    _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
    if (_apiKey.isEmpty) {
      throw Exception('GEMINI_API_KEY not found in .env file');
    }
  }

  Future<String> queryWord(String word, {int retryCount = 0}) async {
    final url = Uri.parse(
      '$_baseUrl/gemini-pro:generateContent?key=$_apiKey'
    );

    final prompt = _buildPrompt(word);

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.4,
            'topK': 32,
            'topP': 1,
            'maxOutputTokens': 2048,
          },
          'safetySettings': [
            {
              'category': 'HARM_CATEGORY_HARASSMENT',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_HATE_SPEECH',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
              'threshold': 'BLOCK_NONE'
            }
          ]
        }),
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(```dart
response.body);
        
        // 检查响应是否包含内容
        if (data['candidates'] == null || data['candidates'].isEmpty) {
          throw Exception('No response from API');
        }
        
        final text = data['candidates'][0]['content']['parts'][0]['text'];
        return text;
      } else if (response.statusCode == 429 && retryCount < _maxRetries) {
        // 速率限制，等待后重试
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        return queryWord(word, retryCount: retryCount + 1);
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception('API Error: ${response.statusCode} - ${errorData['error']['message'] ?? response.body}');
      }
    } on SocketException {
      if (retryCount < _maxRetries) {
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        return queryWord(word, retryCount: retryCount + 1);
      }
      throw Exception('Network error: Please check your internet connection');
    } on TimeoutException {
      if (retryCount < _maxRetries) {
        return queryWord(word, retryCount: retryCount + 1);
      }
      throw Exception('Request timeout: Please try again');
    } catch (e) {
      if (retryCount < _maxRetries && e is! FormatException) {
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        return queryWord(word, retryCount: retryCount + 1);
      }
      rethrow;
    }
  }

  String _buildPrompt(String word) {
    return '''
Please provide a comprehensive explanation of the English word "$word" in the following JSON format.
Return ONLY valid JSON, without any markdown formatting or code blocks:

{
  "word": "$word",
  "pronunciation": "phonetic transcription using IPA",
  "definitions": [
    {
      "partOfSpeech": "noun/verb/adjective/adverb/etc.",
      "meaning": "Clear English definition",
      "chineseTranslation": "准确的中文翻译"
    }
  ],
  "examples": [
    "Practical example sentence 1",
    "Practical example sentence 2",
    "Practical example sentence 3"
  ],
  "etymology": "Brief word origin and history"
}

Requirements:
1. Use accurate IPA pronunciation symbols
2. Include all major definitions if the word has multiple meanings
3. Provide 2-3 practical, natural example sentences
4. Include concise etymology (1-2 sentences)
5. Ensure all Chinese translations are accurate and natural
6. Return ONLY the JSON object, no extra text or formatting
''';
  }
}
```

### 6. 添加收藏功能

**lib/services/favorite_service.dart**
```dart
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/word_definition.dart';

class FavoriteService {
  static const String _favoritesKey = 'favorites';

  Future<List<WordDefinition>> getFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final favoritesJson = prefs.getString(_favoritesKey);
    
    if (favoritesJson == null) return [];
    
    final List<dynamic> decoded = jsonDecode(favoritesJson);
    return decoded.map((e) => WordDefinition.fromJson(e)).toList();
  }

  Future<bool> isFavorite(String word) async {
    final favorites = await getFavorites();
    return favorites.any((f) => f.word.toLowerCase() == word.toLowerCase());
  }

  Future<void> addFavorite(WordDefinition definition) async {
    final prefs = await SharedPreferences.getInstance();
    var favorites = await getFavorites();
    
    // 避免重复
    favorites.removeWhere((f) => f.word.toLowerCase() == definition.word.toLowerCase());
    favorites.insert(0, definition);
    
    final encoded = favorites.map((f) => {
      'word': f.word,
      'pronunciation': f.pronunciation,
      'definitions': f.definitions.map((d) => {
        'partOfSpeech': d.partOfSpeech,
        'meaning': d.meaning,
        'chineseTranslation': d.chineseTranslation,
      }).toList(),
      'examples': f.examples,
      'etymology': f.etymology,
    }).toList();
    
    await prefs.setString(_favoritesKey, jsonEncode(encoded));
  }

  Future<void> removeFavorite(String word) async {
    final prefs = await SharedPreferences.getInstance();
    var favorites = await getFavorites();
    favorites.removeWhere((f) => f.word.toLowerCase() == word.toLowerCase());
    
    final encoded = favorites.map((f) => {
      'word': f.word,
      'pronunciation': f.pronunciation,
      'definitions': f.definitions.map((d) => {
        'partOfSpeech': d.partOfSpeech,
        'meaning': d.meaning,
        'chineseTranslation': d.chineseTranslation,
      }).toList(),
      'examples': f.examples,
      'etymology': f.etymology,
    }).toList();
    
    await prefs.setString(_favoritesKey, jsonEncode(encoded));
  }

  Future<void> clearFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_favoritesKey);
  }
}
```

### 7. 更新详情页面添加收藏功能

**lib/screens/word_detail_screen.dart (完整版)**
```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/word_definition.dart';
import '../services/favorite_service.dart';

class WordDetailScreen extends StatefulWidget {
  final WordDefinition definition;

  const WordDetailScreen({Key? key, required this.definition}) : super(key: key);

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends State<WordDetailScreen> {
  final FavoriteService _favoriteService = FavoriteService();
  bool _isFavorite = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkFavorite();
  }

  Future<void> _checkFavorite() async {
    final isFav = await _favoriteService.isFavorite(widget.definition.word);
    setState(() {
      _isFavorite = isFav;
      _isLoading = false;
    });
  }

  Future<void> _toggleFavorite() async {
    if (_isFavorite) {
      await _favoriteService.removeFavorite(widget.definition.word);
    } else {
      await _favoriteService.addFavorite(widget.definition);
    }
    
    setState(() {
      _isFavorite = !_isFavorite;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isFavorite ? 'Added to favorites' : 'Removed from favorites'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied to clipboard'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.definition.word),
        backgroundColor: Colors.blue,
        actions: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
            )
          else
            IconButton(
              icon: Icon(_isFavorite ? Icons.favorite : Icons.favorite_border),
              onPressed: _toggleFavorite,
              tooltip: _isFavorite ? 'Remove from favorites' : 'Add to favorites',
            ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              final text = '''
${widget.definition.word} ${widget.definition.pronunciation}

${widget.definition.definitions.map((d) => '${d.partOfSpeech}: ${d.meaning}').join('\n\n')}

Examples:
${widget.definition.examples.map((e) => '• $e').join('\n')}
''';
              _copyToClipboard(text);
            },
            tooltip: 'Share',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 单词和发音卡片
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            widget.definition.word,
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.volume_up, size: 28),
                          onPressed: () {
                            // TODO: 添加文本转语音功能
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Text-to-speech coming soon')),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          widget.definition.pronunciation,
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey[700],
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          onPressed: () => _copyToClipboard(widget.definition.pronunciation),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 定义部分
            _buildSectionTitle('Definitions', Icons.book),
            const SizedBox(height: 12),
            ...widget.definition.definitions.asMap().entries.map((entry) {
              final index = entry.key;
              final def = entry.value;
              return Card(
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.blue[100],
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[900],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green[100],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              def.partOfSpeech,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.green[900],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        def.meaning,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.5,
                        ),
                      ),
                      if (def.chineseTranslation != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.translate, size: 16, color: Colors.grey[600]),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  def.chineseTranslation!,
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: Colors.grey[800],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),

            // 例句部分
            if (widget.definition.examples.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildSectionTitle('Examples', Icons.format_quote),
              const SizedBox(height: 12),
              ...widget.definition.examples.map((example) => Card(
                elevation: 1,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          example,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.6,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )),
            ],

            // 词源部分
            if (widget.definition.etymology.isNotEmpty) ...[
              const SizedBox(height: 20),
              _buildSectionTitle('Etymology', Icons.history_edu),
              const SizedBox(height: 12),
              Card(
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    widget.definition.etymology,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.6,
                    ),
                  ),
                ),
              ```dart
              ),
            ],
            
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.blue[700], size: 24),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.grey[800],
          ),
        ),
      ],
    );
  }
}
```

### 8. 添加收藏列表页面

**lib/screens/favorites_screen.dart**
```dart
import 'package:flutter/material.dart';
import '../services/favorite_service.dart';
import '../models/word_definition.dart';
import 'word_detail_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({Key? key}) : super(key: key);

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final FavoriteService _favoriteService = FavoriteService();
  List<WordDefinition> _favorites = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    setState(() => _isLoading = true);
    final favorites = await _favoriteService.getFavorites();
    setState(() {
      _favorites = favorites;
      _isLoading = false;
    });
  }

  Future<void> _removeFavorite(String word) async {
    await _favoriteService.removeFavorite(word);
    await _loadFavorites();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Removed from favorites'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorites'),
        backgroundColor: Colors.blue,
        actions: [
          if (_favorites.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Clear All Favorites'),
                    content: const Text('Are you sure you want to remove all favorites?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Clear', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await _favoriteService.clearFavorites();
                  await _loadFavorites();
                }
              },
              tooltip: 'Clear all',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _favorites.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.favorite_border,
                        size: 80,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No favorites yet',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Start adding words to your favorites',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: _favorites.length,
                  itemBuilder: (context, index) {
                    final word = _favorites[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue[100],
                          child: Text(
                            word.word[0].toUpperCase(),
                            style: TextStyle(
                              color: Colors.blue[900],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          word.word,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              word.pronunciation,
                              style: const TextStyle(
                                fontStyle: FontStyle.italic,
                                fontSize: 13,
                              ),
                            ),
                            if (word.definitions.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                word.definitions[0].meaning,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey[700],
                                ),
                              ),
                            ],
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          onPressed: () => _removeFavorite(word.word),
                        ),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => WordDetailScreen(definition: word),
                            ),
                          );
                          // 重新加载以更新可能的收藏状态变化
                          _loadFavorites();
                        },
                      ),
                    );
                  },
                ),
    );
  }
}
```

### 9. 更新主页面添加收藏入口

**lib/screens/home_screen.dart (最终版 - 添加底部导航)**
```dart
import 'package:flutter/material.dart';
import '../services/word_service.dart';
import '../services/history_service.dart';
import 'word_detail_screen.dart';
import 'favorites_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final WordService _wordService = WordService();
  final HistoryService _historyService = HistoryService();
  
  bool _isLoading = false;
  String? _errorMessage;
  List<String> _searchHistory = [];
  bool _showHistory = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _searchController.addListener(() {
      setState(() {
        _showHistory = _searchController.text.isEmpty && _searchHistory.isNotEmpty;
      });
    });
  }

  Future<void> _loadHistory() async {
    final history = await _historyService.getHistory();
    setState(() {
      _searchHistory = history;
      _showHistory = _searchController.text.isEmpty && history.isNotEmpty;
    });
  }

  void _searchWord([String? word]) async {
    final searchWord = word ?? _searchController.text.trim();
    
    if (searchWord.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a word')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _showHistory = false;
    });

    try {
      final definition = await _wordService.lookupWord(searchWord);
      await _historyService.addToHistory(searchWord);
      await _loadHistory();
      
      if (mounted) {
        setState(() => _isLoading = false);
        _searchController.clear();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => WordDetailScreen(definition: definition),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Word Lookup'),
        backgroundColor: Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.favorite),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const FavoritesScreen()),
              );
            },
            tooltip: 'Favorites',
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'clear_cache') {
                await _wordService.clearCache();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Cache cleared successfully')),
                  );
                }
              } else if (value == 'clear_history') {
                await _historyService.clearHistory();
                await _loadHistory();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('History cleared successfully')),
                  );
                }
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'clear_cache',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep, size: 20),
                    SizedBox(width: 12),
                    Text('Clear Cache'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear_history',
                child: Row(
                  children: [
                    Icon(Icons.history, size: 20),
                    SizedBox(width: 12),
                    Text('Clear History'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索区域
          Container(
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Enter a word to lookup...',
                    prefixIcon: const Icon(Icons.search, color: Colors.blue),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _errorMessage = null);
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.blue, width: 2),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  onSubmitted: (_) => _searchWord(),
                  textInputAction: TextInputAction.search,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : () => _searchWord(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Text(
                            'Search',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                
                // 错误消息
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red[700], size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: Colors.red[700],
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          
          // 搜索历史列表
          if (_showHistory && _searchHistory.isNotEmpty)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.history, size: 20, color: Colors.grey[600]),
                            const SizedBox(width: 8),
                            Text(
                              'Recent Searches',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: () async {
                            await _historyService.clearHistory();
                            await _loadHistory();
                          },
                          child: Text(
                            'Clear All',```dart
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.red[400],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      itemCount: _searchHistory.length,
                      itemBuilder: (context, index) {
                        final word = _searchHistory[index];
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                          elevation: 0,
                          color: Colors.grey[50],
                          child: ListTile(
                            leading: Icon(
                              Icons.history,
                              color: Colors.grey[600],
                              size: 20,
                            ),
                            title: Text(
                              word,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(Icons.close, size: 18, color: Colors.grey[600]),
                              onPressed: () async {
                                await _historyService.removeFromHistory(word);
                                await _loadHistory();
                              },
                            ),
                            onTap: () {
                              _searchController.text = word;
                              _searchWord(word);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            )
          else if (!_showHistory)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search,
                      size: 80,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Search for any English word',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Get definitions, examples, and more',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
```

### 10. 添加文本转语音功能 (可选)

**pubspec.yaml 添加依赖:**
```yaml
dependencies:
  flutter_tts: ^3.8.3  # 文本转语音
```

**创建 TTS Service:**

**lib/services/tts_service.dart**
```dart
import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  
  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;

  TtsService._internal();

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
    
    _isInitialized = true;
  }

  Future<void> speak(String text) async {
    await initialize();
    await _flutterTts.speak(text);
  }

  Future<void> stop() async {
    await _flutterTts.stop();
  }

  Future<bool> get isPlaying async {
    final result = await _flutterTts.awaitSpeakCompletion(true);
    return result;
  }
}
```

**在 word_detail_screen.dart 中使用:**
```dart
// 在 _WordDetailScreenState 类中添加
final TtsService _ttsService = TtsService();
bool _isSpeaking = false;

Future<void> _speakWord() async {
  if (_isSpeaking) {
    await _ttsService.stop();
    setState(() => _isSpeaking = false);
  } else {
    setState(() => _isSpeaking = true);
    await _ttsService.speak(widget.definition.word);
    setState(() => _isSpeaking = false);
  }
}

// 更新音量按钮
IconButton(
  icon: Icon(
    _isSpeaking ? Icons.volume_off : Icons.volume_up,
    size: 28,
  ),
  onPressed: _speakWord,
)
```

### 11. 添加加载动画和骨架屏

**lib/widgets/loading_skeleton.dart**
```dart
import 'package:flutter/material.dart';

class LoadingSkeleton extends StatefulWidget {
  const LoadingSkeleton({Key? key}) : super(key: key);

  @override
  State<LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();
    
    _animation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildShimmer(width: 200, height: 40),
          const SizedBox(height: 8),
          _buildShimmer(width: 150, height: 20),
          const SizedBox(height: 24),
          _buildShimmer(width: double.infinity, height: 100),
          const SizedBox(height: 16),
          _buildShimmer(width: double.infinity, height: 100),
          const SizedBox(height: 16),
          _buildShimmer(width: double.infinity, height: 80),
        ],
      ),
    );
  }

  Widget _buildShimmer({required double width, required double height}) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.grey[300]!.withOpacity(_animation.value),
            borderRadius: BorderRadius.circular(8),
          ),
        );
      },
    );
  }
}
```

### 12. 环境配置文件示例

**android/app/src/main/AndroidManifest.xml 添加网络权限:**
```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET"/>
    <!-- 其他配置 -->
</manifest>
```

### 13. 完整的常量配置文件

**lib/utils/constants.dart**
```dart
class AppConstants {
  // API 配置
  static const String geminiBaseUrl = 
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const String geminiModel = 'gemini-pro';
  
  // 缓存配置
  static const int maxCacheAgeDays = 7;
  static const int maxHistoryItems = 20;
  
  // UI 配置
  static const double defaultPadding = 16.0;
  static const double cardBorderRadius = 12.0;
  
  // 请求配置
  static const int maxRetries = 3;
  static const Duration requestTimeout = Duration(seconds: 30);
  
  // 颜色主题
  static const primaryColor = 0xFF2196F3;
}

class AppStrings {
  static const appName = 'Word Lookup';
  static const searchHint = 'Enter a word to lookup...';
  static const noFavorites = 'No favorites yet';
  static const noHistory = 'No search history';
  static const errorNetwork = 'Network error: Please check your connection';
  static const errorTimeout = 'Request timeout: Please try again';
  static const errorGeneric = 'Something went wrong';
}
```

### 14. 添加单元测试

**test/services/word_service_test.dart**
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:word_lookup_app/services/word_service.dart';

void main() {
  group('WordService Tests', () {
    late WordService wordService;

    setUp(() {
      wordService = WordService();
    });

    test('Lookup word returns WordDefinition', () async {
      // 注意：这需要有效的 API key
      final result = await wordService.lookupWord('hello');
      
      expect(result.word, isNotEmpty);
      expect(result.definitions, isNotEmpty);
    });

    test('Invalid word throws exception', () async {
      expect(
        () => wordService.lookupWord(''),
        throwsException,
      );
    });
  });
}
```

### 15. README 文档

**README.md**
```markdown
# Word Lookup App

A Flutter application for looking up English words using Google's Gemini AI.

## Features

- 🔍 Word lookup with AI-powered definitions
- 📚 Multiple definitions with parts of speech
- 💬 Example sentences
- 📖 Etymology information
- ⭐ Favorites system
- 📜 Search history
- 💾 Offline caching
- 🔊 Text-to-speech (optional)
- 🌐 Chinese translations

## Setup

1. Clone the repository
2. Create a `.env` file in the root directory:
   ```
   GEMINI_API_KEY=your_api_key_here
   ```
3. Get your API key from [Google AI Studio](https://makersuite.google.com/app/apikey)
4. Install dependencies:
   ```bash
   flutter pub get
   ```
5. Run the app:
   ```bash
   flutter run
   ```

## Project Structure

```
lib/
├── main.dart
├── models/
│   └── word_definition.dart
├── services/
│   ├── gemini_service.dart
│   ├── word_service.dart
│   ├── cache_service.dart
│   ├── history_service.dart
│   ├── favorite_service.dart
│   └── tts_service.dart
├── screens/
│   ├── home_screen.dart
│   ├── word_detail_screen.dart
│   └── favorites_screen.dart
├── widgets/
│   └── loading_skeleton.dart
└── utils/
    └── constants.dart
```

## Dependencies

- `http`: API requests
- `flutter_dotenv`: Environment variables
- `shared_preferences`: Local storage
- `flutter_tts`: Text-to-speech (optional)

## Security

⚠️ Never commit your `.env` file to version control!

## License

MIT License
```

### 16. 最后的检查清单

✅ **必须完成:**
1. 获取 Gemini API Key
2. 创建 `.env` 文件并添加 API key
3. 运行 `flutter pub get`
4. 测试 API 连接

✅ **建议添加:**
1. 错误日志记录
2. 分析统计
3. 应用主题切换
4. 多语言支持
5. 导出/导入收藏列表

这就是完整的实现方案！您现在可以运行应用并开始查询单词了。如有任何问题，请告诉我！