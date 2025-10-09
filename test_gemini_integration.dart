/// Gemini API 集成测试脚本
/// 
/// 使用方法：
/// 1. 在设置中配置 Gemini API Key
/// 2. 运行此脚本测试 API 连接
/// 3. 在应用中点击不认识的单词测试完整流程

import 'package:flutter/material.dart';
import 'lib/services/gemini_service.dart';
import 'lib/models/gemini_word_definition.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  print('🧪 开始测试 Gemini API 集成...');
  
  final geminiService = GeminiService();
  
  // 检查 API Key 配置
  final hasApiKey = await geminiService.hasApiKey();
  print('📋 API Key 配置状态: ${hasApiKey ? "✅ 已配置" : "❌ 未配置"}');
  
  if (!hasApiKey) {
    print('⚠️  请先在应用中配置 Gemini API Key');
    print('   1. 打开应用设置');
    print('   2. 找到 "AI 设置" 部分');
    print('   3. 输入您的 Google AI Studio API Key');
    print('   4. 点击保存并测试');
    return;
  }
  
  // 测试 API 调用
  try {
    print('🔍 测试查询单词 "test"...');
    final definition = await geminiService.queryWord('test');
    
    print('✅ API 调用成功！');
    print('📝 查询结果:');
    print('   单词: ${definition.word}');
    print('   发音: ${definition.pronunciation}');
    print('   定义数量: ${definition.definitions.length}');
    print('   例句数量: ${definition.examples.length}');
    print('   词源: ${definition.etymology}');
    
    if (definition.definitions.isNotEmpty) {
      print('   第一个定义: ${definition.definitions[0].meaning}');
      if (definition.definitions[0].chineseTranslation != null) {
        print('   中文翻译: ${definition.definitions[0].chineseTranslation}');
      }
    }
    
    print('\n🎉 Gemini API 集成测试完成！');
    print('💡 现在您可以在应用中点击不认识的单词来使用 AI 查询功能');
    
  } catch (e) {
    print('❌ API 调用失败: $e');
    print('🔧 请检查:');
    print('   1. API Key 是否正确');
    print('   2. 网络连接是否正常');
    print('   3. Google AI Studio 服务是否可用');
  }
}

