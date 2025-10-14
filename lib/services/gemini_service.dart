import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/gemini_word_definition.dart';
import 'ai/gemini_cache_service.dart';

/// Gemini API 服务类
/// 负责与 Google AI Studio 的 Gemini API 进行交互
/// API 文档: https://ai.google.dev/gemini-api/docs
class GeminiService {
  final _cacheService = GeminiCacheService();
  static const String _baseUrl = 'https://generativelanguage.googleapis.com/v1beta/models';
  static const String _apiKeyKey = 'gemini_api_key';
  static const String _modelKey = 'gemini_model';
  static const String _defaultModel = 'gemini-2.5-flash-lite'; // 单词查询默认模型
  static const String _analysisModel = 'gemini-2.5-flash'; // AI 分析默认模型（使用 Flash 提升速度）
  static const int _maxRetries = 3;
  static const Duration _timeout = Duration(seconds: 60); // 默认超时时间
  static const Duration _timeoutForPro = Duration(seconds: 120); // Pro 模型使用更长超时
  
  /// 可用的模型列表
  static const List<String> availableModels = [
    'gemini-2.5-pro',        // 最强大的思维模型
    'gemini-2.5-flash',
    'gemini-2.5-flash-lite',
    'gemini-2.0-flash',
    'gemini-1.5-flash',
    'gemini-1.5-pro',
  ];
  
  /// 获取存储的 API Key
  Future<String?> _getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiKeyKey);
  }

  /// 设置 API Key
  Future<void> setApiKey(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyKey, apiKey);
  }

  /// 获取选择的模型
  Future<String> getModel() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_modelKey) ?? _defaultModel;
  }

  /// 设置模型
  Future<void> setModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modelKey, model);
  }

  /// 检查是否已配置 API Key
  Future<bool> hasApiKey() async {
    final apiKey = await _getApiKey();
    return apiKey != null && apiKey.isNotEmpty;
  }
  
  /// 获取模型显示名称
  static String getModelDisplayName(String model) {
    switch (model) {
      case 'gemini-2.5-pro':
        return 'Gemini 2.5 Pro (最强推理)';
      case 'gemini-2.5-flash':
        return 'Gemini 2.5 Flash (推荐)';
      case 'gemini-2.5-flash-lite':
        return 'Gemini 2.5 Flash Lite (快速)';
      case 'gemini-2.0-flash':
        return 'Gemini 2.0 Flash';
      case 'gemini-1.5-flash':
        return 'Gemini 1.5 Flash';
      case 'gemini-1.5-pro':
        return 'Gemini 1.5 Pro (高级)';
      default:
        return model;
    }
  }

  /// 发送自定义 Prompt 并获取流式文本响应
  /// 用于 AI 分析等需要实时显示的场景
  /// 
  /// [model] 可选参数，指定使用的模型。如果不指定，使用当前设置的模型
  /// 返回一个 Stream，每次接收到新内容时都会发送
  Stream<String> queryTextStream(String prompt, {String? model}) async* {
    print('📡 [GeminiService] queryTextStream 开始（流式输出）');
    
    final apiKey = await _getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      print('❌ [GeminiService] API Key 未配置');
      throw Exception('Gemini API Key 未配置，请在设置中配置 API Key');
    }

    // 使用指定的模型或获取当前选择的模型
    final useModel = model ?? await getModel();
    print('🤖 [GeminiService] 使用模型: $useModel');

    final url = Uri.parse(
      '$_baseUrl/$useModel:streamGenerateContent?key=$apiKey&alt=sse'
    );
    print('🌐 [GeminiService] 流式请求 URL: $_baseUrl/$useModel:streamGenerateContent');

    try {
      print('⏱️  [GeminiService] 开始流式 HTTP 请求');
      final startTime = DateTime.now();
      
      final request = http.Request('POST', url);
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.7,
          'topK': 64,  // 增加采样多样性
          'topP': 0.95,
          'maxOutputTokens': 32768, // 最大32K tokens输出（约5万中文字符）
        },
        'safetySettings': [
          {
            'category': 'HARM_CATEGORY_HARASSMENT',
            'threshold': 'BLOCK_NONE'
          },
          {
            'category': 'HARM_CATEGORY_HATE_SPEECH',
            'threshold': 'BLOCK_NONE'
          },
          {
            'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
            'threshold': 'BLOCK_NONE'
          },
          {
            'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
            'threshold': 'BLOCK_NONE'
          }
        ]
      });

      final response = await http.Client().send(request);
      
      if (response.statusCode == 200) {
        print('✅ [GeminiService] 连接成功，开始接收流式数据');
        final connectionTime = DateTime.now().difference(startTime);
        print('⏱️  [GeminiService] 连接建立耗时: ${connectionTime.inMilliseconds}ms');
        
        await for (var chunk in response.stream.transform(utf8.decoder).transform(const LineSplitter())) {
          if (chunk.isEmpty || chunk.startsWith('event:') || chunk.startsWith(':')) {
            continue;
          }
          
          if (chunk.startsWith('data: ')) {
            final jsonData = chunk.substring(6); // 移除 "data: " 前缀
            
            try {
              final data = jsonDecode(jsonData);
              
              if (data['candidates'] != null && data['candidates'].isNotEmpty) {
                final candidate = data['candidates'][0];
                if (candidate['content'] != null && 
                    candidate['content']['parts'] != null && 
                    candidate['content']['parts'].isNotEmpty) {
                  
                  final text = candidate['content']['parts'][0]['text'];
                  if (text != null && text.isNotEmpty) {
                    yield text; // 发送接收到的文本片段
                  }
                }
              }
            } catch (e) {
              print('⚠️  [GeminiService] 解析流式数据失败: $e');
              // 继续处理下一个 chunk
            }
          }
        }
        
        final duration = DateTime.now().difference(startTime);
        print('✅ [GeminiService] 流式传输完成，总耗时: ${duration.inSeconds} 秒');
      } else {
        print('❌ [GeminiService] 流式请求失败，状态码: ${response.statusCode}');
        throw Exception('API 请求失败: ${response.statusCode}');
      }
    } on SocketException catch (e) {
      print('❌ [GeminiService] 网络连接失败: $e');
      throw Exception('网络连接失败，请检查网络设置');
    } on TimeoutException catch (e) {
      print('❌ [GeminiService] 请求超时: $e');
      throw Exception('请求超时，请稍后重试');
    } catch (e, stackTrace) {
      print('❌ [GeminiService] 流式请求错误: $e');
      print('堆栈追踪: $stackTrace');
      throw Exception('API 请求失败: ${e.toString()}');
    }
  }

  /// 发送自定义 Prompt 并获取文本响应
  /// 用于 AI 分析等不需要结构化输出的场景
  /// 
  /// [model] 可选参数，指定使用的模型。如果不指定，使用当前设置的模型
  Future<String> queryText(String prompt, {String? model, int retryCount = 0}) async {
    print('📡 [GeminiService] queryText 开始 (重试次数: $retryCount)');
    
    final apiKey = await _getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      print('❌ [GeminiService] API Key 未配置');
      throw Exception('Gemini API Key 未配置，请在设置中配置 API Key');
    }

    // 使用指定的模型或获取当前选择的模型
    final useModel = model ?? await getModel();
    print('🤖 [GeminiService] 使用模型: $useModel');
    print('🔑 [GeminiService] API Key: ${apiKey.substring(0, 8)}...');
    
    // 检查缓存（仅在首次请求时，重试时不检查缓存）
    if (retryCount == 0) {
      final cached = await _cacheService.get(prompt, useModel);
      if (cached != null) {
        print('✅ [GeminiService] 使用缓存响应，跳过API调用');
        return cached;
      }
    }

    final url = Uri.parse(
      '$_baseUrl/$useModel:generateContent?key=$apiKey'
    );
    print('🌐 [GeminiService] 请求 URL: $_baseUrl/$useModel:generateContent');

    // 根据模型选择超时时间
    final timeoutDuration = useModel.contains('pro') ? _timeoutForPro : _timeout;
    
    try {
      print('⏱️  [GeminiService] 开始 HTTP 请求，超时设置: $timeoutDuration');
      final startTime = DateTime.now();
      
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.7,
            'topK': 64,  // 增加采样多样性
            'topP': 0.95,
            'maxOutputTokens': 32768, // 最大32K tokens输出（约5万中文字符）
          },
          'safetySettings': [
            {
              'category': 'HARM_CATEGORY_HARASSMENT',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_HATE_SPEECH',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
              'threshold': 'BLOCK_NONE'
            }
          ]
        }),
      ).timeout(timeoutDuration);

      final duration = DateTime.now().difference(startTime);
      print('⏱️  [GeminiService] HTTP 请求完成，耗时: ${duration.inSeconds} 秒');
      print('📊 [GeminiService] 响应状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        print('✅ [GeminiService] 开始解析响应');
        final data = jsonDecode(response.body);
        print('📝 [GeminiService] JSON 解析成功');
        
        // 检查响应是否包含内容
        if (data['candidates'] == null || data['candidates'].isEmpty) {
          print('❌ [GeminiService] 响应中没有 candidates');
          print('📄 [GeminiService] 完整响应: ${response.body}');
          throw Exception('API 未返回有效内容');
        }
        
        print('✅ [GeminiService] 找到 ${data['candidates'].length} 个候选响应');
        
        final candidate = data['candidates'][0];
        if (candidate['content'] == null || 
            candidate['content']['parts'] == null || 
            candidate['content']['parts'].isEmpty) {
          print('❌ [GeminiService] 响应结构不完整');
          print('📄 [GeminiService] 候选内容: $candidate');
          throw Exception('API 响应结构不完整');
        }
        
        final text = candidate['content']['parts'][0]['text'];
        final trimmedText = text.trim();
        print('✅ [GeminiService] 成功提取文本，长度: ${trimmedText.length}');
        
        // 保存到缓存（仅在首次成功请求时保存）
        if (retryCount == 0) {
          await _cacheService.save(prompt, useModel, trimmedText);
        }
        
        return trimmedText;
        
      } else if (response.statusCode == 429 && retryCount < _maxRetries) {
        // API 限流，等待后重试
        print('⚠️  [GeminiService] API 限流 (429)，等待重试...');
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        return queryText(prompt, model: useModel, retryCount: retryCount + 1);
      } else {
        print('❌ [GeminiService] API 请求失败');
        print('📄 [GeminiService] 响应体: ${response.body}');
        throw Exception('API 请求失败: ${response.statusCode} - ${response.body}');
      }
    } on SocketException catch (e) {
      print('❌ [GeminiService] 网络连接失败: $e');
      throw Exception('网络连接失败，请检查网络设置');
    } on TimeoutException catch (e) {
      print('⏱️  [GeminiService] 请求超时: $e');
      if (retryCount < _maxRetries) {
        print('🔄 [GeminiService] 超时后重试 (${retryCount + 1}/$_maxRetries)');
        return queryText(prompt, model: useModel, retryCount: retryCount + 1);
      }
      print('❌ [GeminiService] 超时且重试次数已用完');
      throw Exception('请求超时，请稍后重试');
    } on FormatException catch (e) {
      print('❌ [GeminiService] 响应格式错误: $e');
      throw Exception('响应格式错误: $e');
    } catch (e) {
      print('❌ [GeminiService] 未知错误: $e');
      throw Exception('查询失败: $e');
    }
  }

  /// 查询单词定义
  Future<GeminiWordDefinition> queryWord(String word, {int retryCount = 0}) async {
    final apiKey = await _getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('Gemini API Key 未配置，请在设置中配置 API Key');
    }

    // 获取当前选择的模型
    final model = await getModel();

    final url = Uri.parse(
      '$_baseUrl/$model:generateContent?key=$apiKey'
    );

    final prompt = _buildPrompt(word);

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.4,
            'topK': 32,
            'topP': 1,
            'maxOutputTokens': 2048,
          },
          'safetySettings': [
            {
              'category': 'HARM_CATEGORY_HARASSMENT',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_HATE_SPEECH',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
              'threshold': 'BLOCK_NONE'
            },
            {
              'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
              'threshold': 'BLOCK_NONE'
            }
          ]
        }),
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // 检查响应是否包含内容
        if (data['candidates'] == null || data['candidates'].isEmpty) {
          throw Exception('API 未返回有效内容');
        }
        
        final text = data['candidates'][0]['content']['parts'][0]['text'];
        
        // 清理响应（移除可能的 markdown 代码块标记）
        String cleanedResponse = text.trim();
        cleanedResponse = cleanedResponse.replaceAll('```json', '');
        cleanedResponse = cleanedResponse.replaceAll('```', '');
        cleanedResponse = cleanedResponse.trim();
        
        // 解析 JSON
        final jsonData = jsonDecode(cleanedResponse);
        return GeminiWordDefinition.fromJson(jsonData);
        
      } else if (response.statusCode == 429 && retryCount < _maxRetries) {
        // 速率限制，等待后重试
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        return queryWord(word, retryCount: retryCount + 1);
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception('API 错误: ${response.statusCode} - ${errorData['error']['message'] ?? response.body}');
      }
    } on SocketException {
      if (retryCount < _maxRetries) {
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        return queryWord(word, retryCount: retryCount + 1);
      }
      throw Exception('网络错误：请检查网络连接');
    } on http.ClientException {
      if (retryCount < _maxRetries) {
        return queryWord(word, retryCount: retryCount + 1);
      }
      throw Exception('请求超时：请重试');
    } catch (e) {
      if (retryCount < _maxRetries && e is! FormatException) {
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        return queryWord(word, retryCount: retryCount + 1);
      }
      rethrow;
    }
  }

  /// 构建查询提示词
  String _buildPrompt(String word) {
    return '''
请为英文单词 "$word" 提供详细的解释，请严格按照以下 JSON 格式返回，不要包含任何其他文本或格式：

{
  "word": "$word",
  "pronunciation": "使用 IPA 音标标注发音",
  "definitions": [
    {
      "partOfSpeech": "词性（如 noun/verb/adjective/adverb 等）",
      "meaning": "清晰的英文释义",
      "chineseTranslation": "准确的中文翻译"
    }
  ],
  "examples": [
    "实用的例句 1",
    "实用的例句 2",
    "实用的例句 3"
  ],
  "etymology": "简短的词源和历史（1-2句话）"
}

要求：
1. 使用准确的 IPA 音标符号
2. 如果单词有多个含义，请包含所有主要定义
3. 提供 2-3 个实用、自然的例句
4. 包含简洁的词源信息
5. 确保所有中文翻译准确自然
6. 只返回 JSON 对象，不要包含任何其他文本或格式
''';
  }

  /// 清除 API Key
  Future<void> clearApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_apiKeyKey);
  }
}
