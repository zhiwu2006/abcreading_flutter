# Gemini AI 选项卡功能

## 📋 功能概述

在单词解释弹窗中添加了选项卡功能，用户可以在"在线词典"和"Gemini AI"之间自由切换，获取不同来源的单词释义。

---

## ✨ 新功能特性

### 1. 双选项卡界面
- **在线词典**：显示来自 ECDICT 或 Free Dictionary API 的释义
- **Gemini AI**：显示由 Google Gemini AI 生成的详细释义

### 2. 智能加载
- 默认显示在线词典内容（无需等待）
- 切换到 Gemini 选项卡时才开始加载 AI 释义
- 避免不必要的 API 调用，节省资源

### 3. Gemini AI 释义内容
根据用户要求，Gemini AI 提供：
- ✅ **中文释义**：准确的中文翻译
- ✅ **词性标注**：noun, verb, adjective 等
- ✅ **英文定义**：清晰的英文解释
- ✅ **常用词组**：（如果有）
- ✅ **三个例句**：实用的例句展示
- ✅ **朗读功能**：每个释义和例句都可以点击朗读

### 4. 用户体验优化
- 🎯 加载状态显示：显示加载动画和提示
- ⚠️ 错误处理：友好的错误提示和重试按钮
- 🔊 朗读功能：释义和例句都支持 TTS 朗读
- 🎨 美观界面：清晰的卡片式布局

---

## 🏗️ 技术实现

### 新增文件

#### `lib/presentation/widgets/word_definition_tabbed_dialog.dart`
带选项卡的单词释义对话框组件。

**主要功能**：
- 使用 `TabController` 管理两个选项卡
- 懒加载 Gemini 定义（仅在切换到 Gemini 选项卡时加载）
- 完整的错误处理和重试机制
- TTS 朗读集成

**关键代码结构**：
```dart
class WordDefinitionTabbedDialog extends StatefulWidget {
  final String word;
  final DictionaryResult? dictionaryResult;
  final TTSService ttsService;
}

class _WordDefinitionTabbedDialogState extends State<...> 
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  GeminiWordDefinition? _geminiDefinition;
  bool _isLoadingGemini = false;
  String? _geminiError;
  
  // 监听选项卡切换，懒加载 Gemini 内容
  void initState() {
    _tabController.addListener(() {
      if (_tabController.index == 1 && _geminiDefinition == null) {
        _loadGeminiDefinition();
      }
    });
  }
}
```

### 修改文件

#### `lib/main.dart`
修改 `_showDictionaryMeaning` 方法使用新的选项卡对话框。

**修改前**：
```dart
Future<void> _showDictionaryMeaning(...) async {
  await showDialog(
    context: context,
    builder: (context) => AlertDialog(...), // 单独的字典对话框
  );
}
```

**修改后**：
```dart
Future<void> _showDictionaryMeaning(...) async {
  await showDialog(
    context: context,
    builder: (context) => WordDefinitionTabbedDialog( // 带选项卡的对话框
      word: entry.word,
      dictionaryResult: entry,
      ttsService: widget.ttsService,
    ),
  );
}
```

---

## 🎨 UI 设计

### 选项卡布局
```
┌─────────────────────────────────────┐
│  📖 face                        🔊  │
│  /feɪs/                             │
│                                     │
│  ┌─────────────┬─────────────┐     │
│  │ 📚 在线词典  │ 🤖 Gemini AI│     │
│  └─────────────┴─────────────┘     │
├─────────────────────────────────────┤
│                                     │
│  [当前选项卡的内容]                   │
│                                     │
│  • 在线词典：显示词典释义             │
│  • Gemini AI：显示 AI 生成的释义     │
│                                     │
└─────────────────────────────────────┘
```

### 在线词典选项卡
```
┌─────────────────────────────────────┐
│ 🌐 中文释义              [在线词典]  │
├─────────────────────────────────────┤
│                                     │
│ n. 脸；面孔；表面                    │
│                                     │
│ • 面部表情                           │
│ • 公众形象                           │
│                                     │
│ 📝 例句                              │
│ • She has a beautiful face.        │
│ • He made a funny face.            │
│                                     │
└─────────────────────────────────────┘
```

### Gemini AI 选项卡
```
┌─────────────────────────────────────┐
│ ✨ AI 生成                           │
├─────────────────────────────────────┤
│ 📖 释义                              │
│                                     │
│ ┌─────────────────────────────┐    │
│ │ [noun]                  🔊  │    │
│ │ The front part of the head  │    │
│ │ 🌐 脸；面部                  │    │
│ └─────────────────────────────┘    │
│                                     │
│ 💬 例句                              │
│ • She washed her face.        🔊   │
│ • He has a round face.        🔊   │
│ • I saw a familiar face.      🔊   │
│                                     │
└─────────────────────────────────────┘
```

---

## 🔊 朗读功能

### 朗读位置

1. **标题栏朗读按钮**
   - 位置：单词旁边
   - 功能：朗读单词本身

2. **Gemini 释义朗读**
   - 位置：每个释义卡片右上角
   - 功能：朗读英文定义

3. **例句朗读**
   - 位置：每个例句右侧
   - 功能：朗读完整例句

### 实现方式
```dart
// 朗读单词
IconButton(
  onPressed: () => widget.ttsService.speakWord(widget.word),
  icon: Icon(Icons.volume_up),
)

// 朗读释义
InkWell(
  onTap: () => widget.ttsService.speak(def.meaning),
  child: Icon(Icons.volume_up),
)

// 朗读例句
InkWell(
  onTap: () => widget.ttsService.speak(example),
  child: Icon(Icons.play_arrow),
)
```

---

## 📊 数据流

### 1. 用户点击单词
```
用户点击单词
    ↓
查询离线字典
    ↓
找到释义
    ↓
显示选项卡对话框（默认显示在线词典）
```

### 2. 切换到 Gemini 选项卡
```
用户点击 Gemini AI 选项卡
    ↓
检查是否已加载
    ↓
如果未加载：
    ├─ 检查 API Key
    ├─ 显示加载动画
    ├─ 调用 Gemini API
    ├─ 解析响应
    └─ 显示结果
```

### 3. 错误处理流程
```
API 调用失败
    ↓
显示错误信息
    ↓
提供重试按钮
    ↓
用户点击重试
    ↓
重新调用 API
```

---

## 🎯 用户使用流程

### 场景 1：查看在线词典
1. 点击文章中的单词
2. 弹出对话框，默认显示"在线词典"选项卡
3. 查看词典释义
4. 点击关闭

### 场景 2：使用 Gemini AI
1. 点击文章中的单词
2. 弹出对话框，默认显示"在线词典"选项卡
3. 点击"Gemini AI"选项卡
4. 等待加载（首次）
5. 查看 AI 生成的详细释义
6. 点击朗读按钮听发音
7. 点击关闭

### 场景 3：对比两种释义
1. 点击文章中的单词
2. 查看在线词典释义
3. 切换到 Gemini AI 选项卡
4. 对比两种释义的差异
5. 根据需要选择更适合的解释

---

## ⚙️ 配置要求

### 使用 Gemini AI 功能需要：

1. **配置 API Key**
   - 打开应用设置
   - 找到"Gemini AI 设置"
   - 输入 Google AI Studio API Key
   - 点击"保存"

2. **网络连接**
   - Gemini AI 需要网络连接
   - 在线词典也需要网络（如果使用 Free Dictionary API）

3. **选择模型**（可选）
   - 默认使用 `gemini-2.5-flash`
   - 可在设置中切换其他模型

---

## 🔧 技术细节

### 状态管理
```dart
// 使用 StatefulWidget 管理状态
GeminiWordDefinition? _geminiDefinition;  // Gemini 定义数据
bool _isLoadingGemini = false;            // 加载状态
String? _geminiError;                     // 错误信息
```

### 懒加载机制
```dart
_tabController.addListener(() {
  // 仅在切换到 Gemini 选项卡且未加载时才加载
  if (_tabController.index == 1 && 
      _geminiDefinition == null && 
      !_isLoadingGemini) {
    _loadGeminiDefinition();
  }
});
```

### 错误处理
```dart
try {
  final definition = await _geminiService.queryWord(widget.word);
  setState(() {
    _geminiDefinition = definition;
    _isLoadingGemini = false;
  });
} catch (e) {
  setState(() {
    _geminiError = e.toString();
    _isLoadingGemini = false;
  });
}
```

---

## 🎨 样式规范

### 颜色方案

| 元素 | 颜色 | 用途 |
|------|------|------|
| 在线词典图标 | `Colors.indigo[600]` | 书本图标 |
| Gemini AI 图标 | `Colors.purple[600]` | AI 图标 |
| 词性标签 | `Colors.green[100]` | 背景色 |
| 中文释义背景 | `Colors.orange[50]` | 突出显示 |
| 例句背景 | `Colors.blue[50]` | 区分内容 |
| 朗读按钮 | `Colors.blue[700]` | 交互元素 |

### 字体大小

| 元素 | 大小 | 用途 |
|------|------|------|
| 单词标题 | 20px | 主标题 |
| 音标 | 14px | 副标题 |
| 选项卡标签 | 14px | 导航 |
| 释义内容 | 14-16px | 正文 |
| 例句 | 13px | 辅助内容 |
| 标签文字 | 11-12px | 小标签 |

---

## 🚀 性能优化

### 1. 懒加载
- 只在用户切换到 Gemini 选项卡时才加载
- 避免不必要的 API 调用

### 2. 缓存机制
- 加载后的 Gemini 定义会保存在状态中
- 再次切换回来时无需重新加载

### 3. 异步处理
- 使用 `async/await` 避免阻塞 UI
- 显示加载动画提升用户体验

---

## 🐛 已知问题和限制

### 当前限制

1. **API Key 必需**
   - 使用 Gemini AI 功能需要配置 API Key
   - 未配置时会显示提示信息

2. **网络依赖**
   - Gemini AI 查询需要网络连接
   - 网络不佳时可能加载缓慢

3. **API 限制**
   - 受 Google Gemini API 的速率限制
   - 频繁查询可能触发限制

### 未来改进

- [ ] 添加 Gemini 结果缓存到本地
- [ ] 支持离线模式（使用缓存）
- [ ] 添加更多 AI 模型选择
- [ ] 优化加载速度
- [ ] 添加常用词组提取功能

---

## 📝 使用示例

### 示例 1：基本使用
```dart
// 在 main.dart 中调用
await showDialog(
  context: context,
  builder: (context) => WordDefinitionTabbedDialog(
    word: 'face',
    dictionaryResult: dictionaryEntry,
    ttsService: ttsService,
  ),
);
```

### 示例 2：仅使用 Gemini（无字典数据）
```dart
await showDialog(
  context: context,
  builder: (context) => WordDefinitionTabbedDialog(
    word: 'face',
    dictionaryResult: null,  // 没有字典数据
    ttsService: ttsService,
  ),
);
```

---

## ✅ 测试清单

### 功能测试
- [x] 选项卡切换正常
- [x] 在线词典内容显示正确
- [x] Gemini AI 加载正常
- [x] 朗读功能工作正常
- [x] 错误处理正确
- [x] 重试功能有效

### UI 测试
- [x] 布局美观
- [x] 响应式设计
- [x] 加载动画流畅
- [x] 错误提示清晰

### 性能测试
- [x] 懒加载生效
- [x] 无内存泄漏
- [x] 切换流畅

---

## 🎉 总结

这个新功能为用户提供了更灵活的单词查询体验：

1. **双重选择**：可以对比在线词典和 AI 生成的释义
2. **智能加载**：按需加载，节省资源
3. **完整功能**：包含中文释义、例句、朗读等所有必要功能
4. **用户友好**：清晰的界面和流畅的交互

用户可以根据自己的需求选择最合适的释义来源，获得更好的学习体验！
