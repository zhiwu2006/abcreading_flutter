# 🧪 测试运行指南

## 快速开始

### 1. 自动化测试
```bash
# 运行完整测试套件
./quick_test.sh

# 仅测试 Web 平台
./quick_test.sh web

# 仅测试 Android 平台
./quick_test.sh android
```

### 2. 手动测试清单
查看 `MANUAL_TEST_CHECKLIST.md` 文件获取完整的手动测试指南。

## 测试类别

### 🔥 每日测试 (Daily Tests)
- [ ] 应用启动测试
- [ ] 基本功能测试
- [ ] 网络连接测试
- [ ] 数据同步测试

### 📋 发布前测试 (Pre-release Tests)
- [ ] 完整功能测试
- [ ] 性能测试
- [ ] 兼容性测试
- [ ] 安全测试

### 🎯 新功能测试 (Feature Tests)
- [ ] 新功能单元测试
- [ ] 集成测试
- [ ] 用户验收测试
- [ ] 回归测试

## 测试命令

### 基础测试
```bash
# 环境检查
flutter doctor

# 依赖检查
flutter pub get

# 静态分析
flutter analyze

# 单元测试
flutter test
```

### 构建测试
```bash
# Web 构建
flutter build web

# Android APK
flutter build apk --debug

# Android AAB
flutter build appbundle

# iOS 构建
flutter build ios
```

### 运行测试
```bash
# Chrome 浏览器
flutter run -d chrome

# Android 设备
flutter run -d <设备ID>

# iOS 模拟器
flutter run -d <设备ID>
```

## 性能监控

### Flutter DevTools
```bash
# 启动 DevTools
flutter pub global run devtools

# 在应用运行时连接
flutter run --observatory-port=<端口>
```

### 内存分析
```bash
# 内存快照
flutter run --profile
# 然后使用 DevTools 连接
```

## 问题跟踪

### 常见问题
1. **编译错误** - 检查依赖和版本
2. **运行时错误** - 查看日志和堆栈
3. **性能问题** - 使用 DevTools 分析
4. **平台兼容性** - 测试不同设备和版本

### 测试报告
使用 `MANUAL_TEST_CHECKLIST.md` 中的模板记录测试结果。

---

## 📞 测试支持

如果发现任何问题：
1. 记录详细的复现步骤
2. 收集错误日志和堆栈信息
3. 记录设备和环境信息
4. 提交问题报告

**记住**: 良好的测试是高质量应用的保证！ 🎉