import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/reading_preferences_provider.dart';

/// 阅读设置组件 - 字体、高亮等个性化设置
/// 
/// 使用 Provider 管理状态，不再需要通过 props 传递状态
class ReadingSettings extends StatefulWidget {
  const ReadingSettings({super.key});

  @override
  State<ReadingSettings> createState() => _ReadingSettingsState();
}

class _ReadingSettingsState extends State<ReadingSettings> {
  bool isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final prefsProvider = Provider.of<ReadingPreferencesProvider>(context);
    final preferences = prefsProvider.preferences;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => isExpanded = !isExpanded),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.indigo[100],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.settings,
                      color: Colors.indigo[600],
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '阅读设置',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '自定义阅读体验',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.grey[400],
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFontSizeSettings(prefsProvider, preferences),
                  const SizedBox(height: 24),
                  _buildFontFamilySettings(prefsProvider, preferences),
                  const SizedBox(height: 24),
                  _buildVocabularyHighlightSettings(prefsProvider, preferences),
                  const SizedBox(height: 24),
                  _buildPreview(preferences),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFontSizeSettings(
      ReadingPreferencesProvider provider, preferences) {
    final fontSizes = [
      {'label': '小', 'value': 14},
      {'label': '中', 'value': 16},
      {'label': '大', 'value': 18},
      {'label': '特大', 'value': 20},
      {'label': '超大', 'value': 24},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.text_fields, size: 16, color: Colors.black54),
            SizedBox(width: 8),
            Text(
              '字体大小',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: fontSizes.map((size) {
            final isSelected = preferences.fontSize == size['value'];
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  onTap: () => provider.updatePreferences(
                    preferences.copyWith(fontSize: size['value'] as int),
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.indigo : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? Colors.indigo : Colors.grey[300]!,
                      ),
                    ),
                    child: Text(
                      size['label'] as String,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        Text(
          '当前: ${preferences.fontSize}px',
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildFontFamilySettings(
      ReadingPreferencesProvider provider, preferences) {
    final fontFamilies = [
      {'label': 'Roboto', 'value': 'Roboto'},
      {'label': 'Times', 'value': 'Times'},
      {'label': 'Arial', 'value': 'Arial'},
      {'label': 'Georgia', 'value': 'Georgia'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.font_download, size: 16, color: Colors.black54),
            SizedBox(width: 8),
            Text(
              '字体样式',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: fontFamilies.map((font) {
            final isSelected = preferences.fontFamily == font['value'];
            return InkWell(
              onTap: () => provider.updatePreferences(
                preferences.copyWith(fontFamily: font['value'] as String),
              ),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.indigo : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? Colors.indigo : Colors.grey[300]!,
                  ),
                ),
                child: Text(
                  font['label'] as String,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    fontFamily: font['value'] as String,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildVocabularyHighlightSettings(
      ReadingPreferencesProvider provider, preferences) {
    return Row(
      children: [
        Icon(
          preferences.showVocabularyHighlight
              ? Icons.visibility
              : Icons.visibility_off,
          size: 16,
          color: Colors.black54,
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            '词汇高亮显示',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
        Switch(
          value: preferences.showVocabularyHighlight,
          onChanged: (value) => provider.updatePreferences(
            preferences.copyWith(showVocabularyHighlight: value),
          ),
          activeThumbColor: Colors.indigo,
        ),
      ],
    );
  }

  Widget _buildPreview(preferences) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '预览效果：',
            style: TextStyle(
              fontSize: 12,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: preferences.fontSize.toDouble(),
                color: Colors.black87,
                height: 1.5,
                fontFamily: preferences.fontFamilyStyle,
              ),
              children: [
                const TextSpan(text: 'Sally wants a '),
                TextSpan(
                  text: 'dog',
                  style: TextStyle(
                    backgroundColor: preferences.showVocabularyHighlight
                        ? Colors.yellow[200]
                        : null,
                    fontWeight: preferences.showVocabularyHighlight
                        ? FontWeight.bold
                        : null,
                  ),
                ),
                const TextSpan(
                    text: '. Can I have a dog? Sally asks mom and dad.'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '大小: ${preferences.fontSize}px | 字体: ${preferences.fontFamily} | 高亮: ${preferences.showVocabularyHighlight ? '开启' : '关闭'}',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black38,
            ),
          ),
        ],
      ),
    );
  }
}


