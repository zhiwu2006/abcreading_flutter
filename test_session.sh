#!/bin/bash

# 🎯 测试会话脚本 - 记录测试过程和结果

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# 创建测试结果目录
TEST_DIR="test_results"
mkdir -p "$TEST_DIR"

# 生成测试文件名
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
TEST_FILE="$TEST_DIR/test_session_$TIMESTAMP.md"

echo -e "${PURPLE}🎯 开始测试会话${NC}"
echo -e "${BLUE}测试结果将保存到: $TEST_FILE${NC}"
echo ""

# 写入测试文件头部
cat > "$TEST_FILE" << EOF
# 📊 测试会话记录

## 📋 基本信息
- **测试日期**: $(date +"%Y-%m-%d")
- **测试时间**: $(date +"%H:%M:%S")
- **Flutter版本**: $(flutter --version | head -1)
- **测试人员**: $(whoami)

## 🚀 测试过程

EOF

# 1. 环境检查
echo -e "${GREEN}📋 1. 环境检查${NC}"
echo "### 📋 1. 环境检查" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"

echo "检查 Flutter 环境..." >> "$TEST_FILE"
flutter doctor >> "$TEST_FILE" 2>&1
echo "" >> "$TEST_FILE"

echo "检查依赖..." >> "$TEST_FILE"
flutter pub get >> "$TEST_FILE" 2>&1
echo "" >> "$TEST_FILE"

echo "检查设备连接..." >> "$TEST_FILE"
flutter devices >> "$TEST_FILE" 2>&1
echo "" >> "$TEST_FILE"

# 2. 代码质量检查
echo -e "${GREEN}🔍 2. 代码质量检查${NC}"
echo "### 🔍 2. 代码质量检查" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"

echo "运行静态分析..." >> "$TEST_FILE"
flutter analyze --no-fatal-infos >> "$TEST_FILE" 2>&1
echo "" >> "$TEST_FILE"

echo "运行单元测试..." >> "$TEST_FILE"
flutter test >> "$TEST_FILE" 2>&1
echo "" >> "$TEST_FILE"

# 3. 构建测试
echo -e "${GREEN}🔨 3. 构建测试${NC}"
echo "### 🔨 3. 构建测试" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"

echo "构建 Web 版本..." >> "$TEST_FILE"
flutter build web --no-sound-null-safety >> "$TEST_FILE" 2>&1
echo "" >> "$TEST_FILE"

echo "构建 Android APK..." >> "$TEST_FILE"
flutter build apk --debug --no-shrink >> "$TEST_FILE" 2>&1
echo "" >> "$TEST_FILE"

# 4. 包大小检查
echo -e "${GREEN}📦 4. 包大小检查${NC}"
echo "### 📦 4. 包大小检查" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"

if [ -f "build/app/outputs/flutter-apk/app-debug.apk" ]; then
    echo "Android APK 大小:" >> "$TEST_FILE"
    ls -lh build/app/outputs/flutter-apk/app-debug.apk >> "$TEST_FILE"
    echo "" >> "$TEST_FILE"
fi

if [ -d "build/web" ]; then
    echo "Web 构建大小:" >> "$TEST_FILE"
    du -sh build/web >> "$TEST_FILE"
    echo "" >> "$TEST_FILE"
fi

# 5. 运行应用提示
echo -e "${GREEN}📱 5. 手动测试准备${NC}"
echo "### 📱 5. 手动测试准备" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"

echo "应用已准备好进行手动测试！" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"
echo "建议的测试步骤:" >> "$TEST_FILE"
echo "1. 在 Chrome 浏览器中运行: flutter run -d chrome" >> "$TEST_FILE"
echo "2. 在 Android 设备上运行: flutter run -d <设备ID>" >> "$TEST_FILE"
echo "3. 参考 MANUAL_TEST_CHECKLIST.md 进行手动测试" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"

# 6. 添加手动测试模板
echo "## 📝 手动测试记录" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"
echo "请在下面记录手动测试的结果:" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"
echo "### ✅ 功能测试" >> "$TEST_FILE"
echo "- [ ] 应用启动正常" >> "$TEST_FILE"
echo "- [ ] 主页面显示正常" >> "$TEST_FILE"
echo "- [ ] 课程数据加载成功" >> "$TEST_FILE"
echo "- [ ] 语音功能正常" >> "$TEST_FILE"
echo "- [ ] 数据同步正常" >> "$TEST_FILE"
echo "- [ ] 设置功能正常" >> "$TEST_FILE"
echo "" >> "$TEST_FILE"
echo "### 🐛 发现的问题" >> "$TEST_FILE"
echo "1. " >> "$TEST_FILE"
echo "2. " >> "$TEST_FILE"
echo "3. " >> "$TEST_FILE"
echo "" >> "$TEST_FILE"

# 完成测试会话
echo -e "${GREEN}✅ 测试会话完成！${NC}"
echo ""
echo -e "${YELLOW}📊 测试结果已保存到: $TEST_FILE${NC}"
echo ""
echo -e "${BLUE}🎯 接下来建议:${NC}"
echo "1. 查看测试结果文件: $TEST_FILE"
echo "2. 运行应用进行手动测试"
echo "3. 在测试结果文件中记录手动测试结果"
echo "4. 参考 MANUAL_TEST_CHECKLIST.md 进行全面测试"
echo ""
echo -e "${GREEN}🎉 自动化测试完成！请继续进行手动测试。${NC}"

# 打开测试结果文件
if command -v code &> /dev/null; then
    echo "在 VS Code 中打开测试结果文件..."
    code "$TEST_FILE"
elif command -v open &> /dev/null; then
    echo "在默认编辑器中打开测试结果文件..."
    open "$TEST_FILE"
fi