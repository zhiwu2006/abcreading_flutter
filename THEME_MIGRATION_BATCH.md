# 主题迁移批处理计划

## 🎯 目标
高效完成剩余 981 处硬编码颜色的迁移

## 📊 当前进度
- ✅ 已完成: 9 处
- ⏳ 待完成: 981 处

## 🚀 高效执行策略

### 阶段 1: 完成核心页面（优先）
继续迁移用户常用页面的 Color(0xFF...) 格式

- [ ] word_test_page.dart (9处)
- [ ] unfamiliar_words_test_page.dart (2处)
- [ ] enhanced_lesson_list_page.dart
- [ ] vocabulary_list_page.dart
- [ ] cloze_test_page.dart

预计: 30-45 分钟

### 阶段 2: 批量替换 Colors.xxx（核心）
使用系统化方法批量替换常见颜色

#### 优先级 1: 主题色
```bash
# Colors.blue -> AppColors.primary (约 200 处)
# Colors.green -> AppColors.success (约 150 处)
# Colors.red -> AppColors.error (约 100 处)
# Colors.orange -> AppColors.warning (约 80 处)
```

#### 优先级 2: 文本色
```bash
# Colors.black87 -> AppColors.textPrimary (约 50 处)
# Colors.grey[600] -> AppColors.textSecondary (约 100 处)
# Colors.white -> 具体场景判断
```

预计: 45-60 分钟

### 阶段 3: 验证和修复
- [ ] 运行 flutter analyze
- [ ] 手动测试主要页面
- [ ] 修复任何问题

预计: 20-30 分钟

## 总预计时间: 2-2.5 小时

## 开始执行！

