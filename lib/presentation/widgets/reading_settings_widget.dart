import 'package:flutter/material.dart';
import 'reading_preferences_widget.dart';
import '../themes/app_colors.dart';

/// 阅读设置组件 - 字体、高亮等个性化设置
class ReadingSettings extends StatefulWidget {
  final ReadingPreferences preferences;
  final Function(ReadingPreferences) onPreferencesChange;

  const ReadingSettings({
    super.key,
    required this.preferences,
    required this.onPreferencesChange,
  });

  @override
  State<ReadingSettings> createState() => _ReadingSettingsState();
}

class _ReadingSettingsState extends State<ReadingSettings> {
  bool isExpanded = false;

  @override
  Widget build(BuildContext context) {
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
                      color: Colors.blue[100],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.settings,
                      color: Colors.blue[600],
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
                          '字体、高亮等个性化设置',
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
                    color: Colors.grey[600],
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1),
            _buildSettingsContent(),
          ],
        ],
      ),
    );
  }

  Widget _buildSettingsContent() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // 字体大小设置
          _buildFontSizeSetting(),
          const SizedBox(height: 16),
          // 字体类型设置
          _buildFontFamilySetting(),
          const SizedBox(height: 16),
          // 行高设置
          _buildLineHeightSetting(),
          const SizedBox(height: 16),
          // 主题设置
          _buildThemeSetting(),
          const SizedBox(height: 16),
          // 生词高亮设置
          _buildHighlightSetting(),
          const SizedBox(height: 16),
          // 自动滚动设置
          _buildAutoScrollSetting(),
        ],
      ),
    );
  }

  Widget _buildFontSizeSetting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '字体大小: ${widget.preferences.fontSize.toInt()}px',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        Slider(
          value: widget.preferences.fontSize,
          min: 12.0,
          max: 24.0,
          divisions: 12,
          onChanged: (value) {
            widget.onPreferencesChange(
              widget.preferences.copyWith(fontSize: value),
            );
          },
        ),
      ],
    );
  }

  Widget _buildFontFamilySetting() {
    final fontFamilies = ['System', 'Times New Roman', 'Arial', 'Helvetica'];
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '字体类型',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: fontFamilies.map((font) {
            final isSelected = widget.preferences.fontFamily == font;
            return FilterChip(
              label: Text(font),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  widget.onPreferencesChange(
                    widget.preferences.copyWith(fontFamily: font),
                  );
                }
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLineHeightSetting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '行高: ${widget.preferences.lineHeight.toStringAsFixed(1)}',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        Slider(
          value: widget.preferences.lineHeight,
          min: 1.0,
          max: 2.0,
          divisions: 10,
          onChanged: (value) {
            widget.onPreferencesChange(
              widget.preferences.copyWith(lineHeight: value),
            );
          },
        ),
      ],
    );
  }

  Widget _buildThemeSetting() {
    final themes = [
      {'name': '浅色', 'value': 'light'},
      {'name': '深色', 'value': 'dark'},
      {'name': '护眼', 'value': 'eye'},
    ];
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '主题',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: themes.map((theme) {
            final isSelected = widget.preferences.theme == theme['value'];
            return FilterChip(
              label: Text(theme['name']!),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  widget.onPreferencesChange(
                    widget.preferences.copyWith(theme: theme['value']!),
                  );
                }
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildHighlightSetting() {
    return SwitchListTile(
      title: const Text('生词高亮'),
      subtitle: const Text('在阅读时高亮显示生词'),
      value: widget.preferences.highlightWords,
      onChanged: (value) {
        widget.onPreferencesChange(
          widget.preferences.copyWith(highlightWords: value),
        );
      },
    );
  }

  Widget _buildAutoScrollSetting() {
    return SwitchListTile(
      title: const Text('自动滚动'),
      subtitle: const Text('阅读时自动滚动到下一段'),
      value: widget.preferences.autoScroll,
      onChanged: (value) {
        widget.onPreferencesChange(
          widget.preferences.copyWith(autoScroll: value),
        );
      },
    );
  }
}


