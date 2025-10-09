import 'package:flutter/material.dart';
import '../../models/gemini_word_definition.dart';
import '../../services/tts_service.dart';
import '../themes/app_colors.dart';

/// Gemini AI 单词解释弹出框
class GeminiWordDialog extends StatelessWidget {
  final GeminiWordDefinition definition;
  final TTSService ttsService;

  const GeminiWordDialog({
    super.key,
    required this.definition,
    required this.ttsService,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Icon(Icons.psychology, color: Colors.blue[600], size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  definition.word,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue[800],
                  ),
                ),
                if (definition.pronunciation.isNotEmpty)
                  Text(
                    definition.pronunciation,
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
            onPressed: () => ttsService.speakWord(definition.word),
            icon: Icon(
              Icons.volume_up,
              color: Colors.blue[600],
              size: 20,
            ),
            tooltip: '朗读单词',
          ),
        ],
      ),
      content: Container(
        width: double.maxFinite,
        constraints: const BoxConstraints(maxHeight: 500),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 定义部分
              if (definition.definitions.isNotEmpty) ...[
                _buildSectionTitle('定义', Icons.book),
                const SizedBox(height: 8),
                ...definition.definitions.asMap().entries.map((entry) {
                  final index = entry.key;
                  final def = entry.value;
                  return _buildDefinitionCard(def, index + 1);
                }),
                const SizedBox(height: 16),
              ],

              // 例句部分
              if (definition.examples.isNotEmpty) ...[
                _buildSectionTitle('例句', Icons.format_quote),
                const SizedBox(height: 8),
                ...definition.examples.map((example) => _buildExampleCard(example)),
                const SizedBox(height: 16),
              ],

              // 词源部分
              if (definition.etymology.isNotEmpty) ...[
                _buildSectionTitle('词源', Icons.history_edu),
                const SizedBox(height: 8),
                _buildEtymologyCard(definition.etymology),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => ttsService.speakWord(definition.word),
          icon: const Icon(Icons.play_circle, size: 18),
          label: const Text('朗读单词'),
          style: TextButton.styleFrom(
            foregroundColor: Colors.green[600],
          ),
        ),
        if (definition.definitions.isNotEmpty)
          TextButton.icon(
            onPressed: () => ttsService.speak(definition.definitions[0].meaning),
            icon: const Icon(Icons.record_voice_over, size: 18),
            label: const Text('朗读释义'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.purple[600],
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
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

  /// 构建定义卡片
  Widget _buildDefinitionCard(GeminiDefinition def, int index) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue[100],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '$index',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue[900],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
              ],
            ),
            const SizedBox(height: 8),
            Text(
              def.meaning,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
              ),
            ),
            if (def.chineseTranslation != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    Icon(Icons.translate, size: 14, color: Colors.grey[600]),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        def.chineseTranslation!,
                        style: TextStyle(
                          fontSize: 13,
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
  }

  /// 构建例句卡片
  Widget _buildExampleCard(String example) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 4),
              width: 4,
              height: 4,
              decoration: BoxDecoration(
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
          ],
        ),
      ),
    );
  }

  /// 构建词源卡片
  Widget _buildEtymologyCard(String etymology) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          etymology,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}
