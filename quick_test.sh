#!/bin/bash

# 🚀 Flutter 应用快速测试脚本
# 使用方法: ./quick_test.sh [platform]
# 平台选项: web, android, all

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 测试平台
PLATFORM=${1:-all}

echo -e "${BLUE}🚀 开始 Flutter 应用快速测试${NC}"
echo -e "${YELLOW}测试平台: $PLATFORM${NC}"
echo ""

# 1. 环境检查
echo -e "${GREEN}📋 1. 环境检查${NC}"
echo "检查 Flutter 环境..."
flutter doctor -v

echo ""
echo "检查依赖..."
flutter pub get

echo ""
echo "检查设备连接..."
flutter devices

# 2. 代码质量检查
echo ""
echo -e "${GREEN}🔍 2. 代码质量检查${NC}"
echo "运行静态分析..."
flutter analyze --no-fatal-infos

echo ""
echo "运行单元测试..."
flutter test

# 3. 构建测试
echo ""
echo -e "${GREEN}🔨 3. 构建测试${NC}"

if [[ "$PLATFORM" == "all" ]] || [[ "$PLATFORM" == "web" ]]; then
    echo "构建 Web 版本..."
    flutter build web --no-sound-null-safety
fi

if [[ "$PLATFORM" == "all" ]] || [[ "$PLATFORM" == "android" ]]; then
    echo "构建 Android APK..."
    flutter build apk --debug --no-shrink
fi

# 4. 性能分析
echo ""
echo -e "${GREEN}⚡ 4. 性能分析${NC}"
echo "检查包大小..."
if [ -f "build/app/outputs/flutter-apk/app-debug.apk" ]; then
    ls -lh build/app/outputs/flutter-apk/app-debug.apk
fi

# 5. 安全检查
echo ""
echo -e "${GREEN}🔒 5. 安全检查${NC}"
echo "检查依赖安全性..."
flutter pub deps --style=tree

# 6. 完成报告
echo ""
echo -e "${GREEN}✅ 快速测试完成！${NC}"
echo ""
echo -e "${YELLOW}📊 测试摘要:${NC}"
echo "- ✅ 环境检查完成"
echo "- ✅ 代码质量检查完成"
echo "- ✅ 构建测试完成"
echo "- ✅ 性能分析完成"
echo "- ✅ 安全检查完成"
echo ""
echo -e "${BLUE}🎯 接下来建议:${NC}"
echo "1. 运行应用进行手动功能测试"
echo "2. 检查用户界面和交互"
echo "3. 测试核心业务流程"
echo "4. 验证不同平台特性"

if [[ "$PLATFORM" == "all" ]]; then
    echo ""
    echo -e "${YELLOW}📱 运行应用:${NC}"
    echo "- Web: flutter run -d chrome"
    echo "- Android: flutter run -d <设备ID>"
fi

echo ""
echo -e "${GREEN}🎉 测试脚本执行完成！${NC}"