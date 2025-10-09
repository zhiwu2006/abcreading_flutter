import 'package:flutter/material.dart';
import '../../models/gemini_word_definition.dart';
import '../../services/tts_service.dart';
import '../../services/gemini_service.dart';
import '../../services/enhanced_dictionary_service.dart';
import '../themes/app_colors.dart';

/// 带选项卡的单词释义对话框
/// 支持在线词典和 Gemini AI 两种查询方式
class WordDefinitionTabbedDialog extends StatefulWidget {
  final String word;
  final DictionaryResult? dictionaryResult;
  final TTSService ttsService;

  const WordDefinitionTabbedDialog({
    super.key,
    required this.word,
    this.dictionaryResult,
    required this.ttsService,
  });

  @override
  State<WordDefinitionTabbedDialog> createState() =>
      _WordDefinitionTabbedDialogState();
}

class _WordDefinitionTabbedDialogState
    extends State<WordDefinitionTabbedDialog> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final GeminiService _geminiService = GeminiService();
  
  GeminiWordDefinition? _geminiDefinition;
  bool _isLoadingGemini = false;
  String? _geminiError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    
    // 监听选项卡切换
    _tabController.addListener(() {
      if (_tabController.index == 1 && _geminiDefinition == null && !_isLoadingGemini) {
        _loadGeminiDefinition();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// 加载 Gemini 定义
  Future<void> _loadGeminiDefinition() async {
    // 检查是否已配置 API Key
    final hasApiKey = await _geminiService.hasApiKey();
    if (!hasApiKey) {
      setState(() {
        _geminiError = '请先在设置中配置 Gemini API Key';
      });
      return;
    }

    setState(() {
      _isLoadingGemini = true;
      _geminiError = null;
    });

    try {
      final definition = await _geminiService.queryWord(widget.word);
      if (mounted) {
        setState(() {
          _geminiDefinition = definition;
          _isLoadingGemini = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _geminiError = e.toString();
          _isLoadingGemini = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Column(
        children: [
          // 标题栏
          Row(
            children: [
              Icon(Icons.book, color: Colors.indigo[600], size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.word,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo[800],
                      ),
                    ),
                    if (widget.dictionaryResult?.formattedPhonetic.isNotEmpty ?? false)
                      Text(
                        widget.dictionaryResult!.formattedPhonetic,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => widget.ttsService.speakWord(widget.word),
                icon: Icon(
                  Icons.volume_up,
                  color: Colors.indigo[600],
                  size: 20,
                ),
                tooltip: '朗读单词',
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 选项卡 - 紧凑单行设计
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              labelColor: Colors.indigo[700],
              unselectedLabelColor: Colors.grey[600],
              labelStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.normal,
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              tabs: [
                Tab(
                  height: 36,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.book, size: 16),
                      const SizedBox(width: 6),
                      const Text('在线词典'),
                    ],
                  ),
                ),
                Tab(
                  height: 36,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.psychology, size: 16),
                      const SizedBox(width: 6),
                      const Text('Gemini AI'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Container(
        width: double.maxFinite,
        constraints: BoxConstraints(
          maxWidth: 400, // 恢复原来的固定宽度
          maxHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        child: TabBarView(
          controller: _tabController,
          children: [
            // 在线词典内容
            _buildDictionaryTab(),
            // Gemini AI 内容
            _buildGeminiTab(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  /// 构建在线词典选项卡
  Widget _buildDictionaryTab() {
    if (widget.dictionaryResult == null) {
      return const Center(
        child: Text('暂无词典数据'),
      );
    }

    final entry = widget.dictionaryResult!;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 释义标题
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.indigo[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.indigo[200]!),
            ),
            child: Row(
              children: [
                Icon(Icons.translate, color: Colors.indigo[600], size: 16),
                const SizedBox(width: 8),
                Text(
                  entry.source == 'Free Dictionary API' ? '英文释义' : '中文释义',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.indigo,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green[100],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    entry.source == 'Free Dictionary API' ? '在线词典' : '离线词典',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.green[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 主要释义
          Text(
            entry.primaryMeaning.isNotEmpty ? entry.primaryMeaning : '暂无释义',
            style: const TextStyle(
              fontSize: 16,
              color: Colors.black87,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),

          // 其他释义
          if (entry.meanings.length > 1) ...[
            const SizedBox(height: 8),
            ...entry.meanings.skip(1).map((meaning) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '• $meaning',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[700],
                      height: 1.3,
                    ),
                  ),
                )),
          ],

          // 例句
          if (entry.hasExamples) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.format_quote, color: Colors.blue[600], size: 14),
                      const SizedBox(width: 6),
                      Text(
                        '例句',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[700],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...entry.examples.map((example) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '• $example',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.blue[900],
                            height: 1.4,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      )),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建 Gemini AI 选项卡
  Widget _buildGeminiTab() {
    if (_isLoadingGemini) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text(
              '正在通过 Gemini AI 查询...',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    if (_geminiError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, color: Colors.red[300], size: 48),
            const SizedBox(height: 16),
            Text(
              '查询失败',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.red[700],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _geminiError!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey[600]),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadGeminiDefinition,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('重试'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[600],
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    if (_geminiDefinition == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.psychology, color: Colors.blue[300], size: 48),
            const SizedBox(height: 16),
            const Text(
              '点击此选项卡加载 Gemini AI 释义',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 定义部分
          if (_geminiDefinition!.definitions.isNotEmpty) ...[
            _buildSectionTitle('释义', Icons.book),
            const SizedBox(height: 8),
            ..._geminiDefinition!.definitions.map((def) {
              return _buildGeminiDefinitionCard(def);
            }),
            const SizedBox(height: 16),
          ],

          // 常用词组部分（从例句中提取或显示）
          if (_geminiDefinition!.examples.isNotEmpty) ...[
            _buildSectionTitle('例句', Icons.format_quote),
            const SizedBox(height: 8),
            ..._geminiDefinition!.examples.take(3).map((example) {
              return _buildGeminiExampleCard(example);
            }),
          ],
        ],
      ),
    );
  }

  /// 构建章节标题
  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.blue[700], size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.grey[800],
          ),
        ),
      ],
    );
  }

  /// 构建 Gemini 定义卡片
  Widget _buildGeminiDefinitionCard(GeminiDefinition def) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 词性标签
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    def.partOfSpeech,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green[900],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                // 朗读按钮
                InkWell(
                  onTap: () => widget.ttsService.speak(def.meaning),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.volume_up,
                      size: 16,
                      color: Colors.blue[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            
            // 英文释义
            Text(
              def.meaning,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Colors.black87,
              ),
            ),
            
            // 中文翻译
            if (def.chineseTranslation != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.translate, size: 14, color: Colors.orange[700]),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        def.chineseTranslation!,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.orange[900],
                          fontWeight: FontWeight.w500,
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
  }

  /// 构建 Gemini 例句卡片
  Widget _buildGeminiExampleCard(String example) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 6),
              width: 4,
              height: 4,
              decoration: const BoxDecoration(
                color: Colors.blue,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                example,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // 朗读例句按钮
            InkWell(
              onTap: () => widget.ttsService.speak(example),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.play_arrow,
                  size: 16,
                  color: Colors.green[700],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

