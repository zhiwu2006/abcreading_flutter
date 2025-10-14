import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/gemini_service.dart';
import 'common/common_widgets.dart';
import '../themes/app_colors.dart';

/// Gemini API 设置组件
class GeminiSettingsWidget extends StatefulWidget {
  const GeminiSettingsWidget({super.key});

  @override
  State<GeminiSettingsWidget> createState() => _GeminiSettingsWidgetState();
}

class _GeminiSettingsWidgetState extends State<GeminiSettingsWidget> {
  final GeminiService _geminiService = GeminiService();
  final TextEditingController _apiKeyController = TextEditingController();
  bool _isLoading = false;
  bool _hasApiKey = false;
  bool _obscureText = true;
  String _selectedModel = 'gemini-2.5-flash';
  bool _isExpanded = false; // 默认收起

  @override
  void initState() {
    super.initState();
    _loadApiKeyStatus();
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  /// 加载 API Key 状态和模型选择
  Future<void> _loadApiKeyStatus() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final hasKey = await _geminiService.hasApiKey();
      final model = await _geminiService.getModel();
      if (!mounted) return;
      setState(() {
        _hasApiKey = hasKey;
        _selectedModel = model;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  /// 保存 API Key
  Future<void> _saveApiKey() async {
    final apiKey = _apiKeyController.text.trim();
    if (apiKey.isEmpty) {
      _showSnackBar('请输入 API Key', isError: true);
      return;
    }

    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      await _geminiService.setApiKey(apiKey);
      if (!mounted) return;
      setState(() {
        _hasApiKey = true;
        _isLoading = false;
      });
      _showSnackBar('API Key 保存成功');
      _apiKeyController.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('保存失败: $e', isError: true);
    }
  }

  /// 清除 API Key
  Future<void> _clearApiKey() async {
    final confirmed = await AppDialog.showConfirm(
      context,
      title: '确认清除',
      message: '确定要清除已保存的 API Key 吗？',
      confirmText: '确定',
      cancelText: '取消',
      isDangerous: true,
    );

    if (confirmed == true) {
      if (!mounted) return;
      setState(() => _isLoading = true);
      try {
        await _geminiService.clearApiKey();
        if (!mounted) return;
        setState(() {
          _hasApiKey = false;
          _isLoading = false;
        });
        _showSnackBar('API Key 已清除');
      } catch (e) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showSnackBar('清除失败: $e', isError: true);
      }
    }
  }

  /// 测试 API Key
  Future<void> _testApiKey() async {
    if (!_hasApiKey) {
      _showSnackBar('请先配置 API Key', isError: true);
      return;
    }

    if (!mounted) return;
    setState(() => _isLoading = true);
    
    try {
      // 使用简单的文本查询测试，设置10秒超时
      final testFuture = _geminiService.queryText('Say "Hello"');
      final result = await testFuture.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw TimeoutException('测试超时，请检查网络连接');
        },
      );
      
      if (!mounted) return;
      setState(() => _isLoading = false);
      
      if (result.isNotEmpty) {
        _showSnackBar('✅ API Key 测试成功！');
      } else {
        _showSnackBar('⚠️ API 有响应但返回空内容', isError: true);
      }
    } on TimeoutException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('❌ 测试超时: ${e.message}', isError: true);
    } on SocketException catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('❌ 网络连接失败，请检查网络设置', isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      
      // 更详细的错误信息
      String errorMsg = e.toString();
      if (errorMsg.contains('403') || errorMsg.contains('API_KEY_INVALID')) {
        _showSnackBar('❌ API Key 无效，请检查是否正确', isError: true);
      } else if (errorMsg.contains('429')) {
        _showSnackBar('❌ API 调用频率过高，请稍后再试', isError: true);
      } else if (errorMsg.contains('未配置')) {
        _showSnackBar('❌ API Key 未配置', isError: true);
      } else {
        _showSnackBar('❌ 测试失败: $errorMsg', isError: true);
      }
    }
  }

  /// 显示提示消息
  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      if (isError) {
        AppSnackBar.showError(context, message, duration: const Duration(seconds: 3));
      } else {
        AppSnackBar.showSuccess(context, message, duration: const Duration(seconds: 3));
      }
    }
  }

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
          // 标题栏
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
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
                      Icons.psychology,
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
                          'Gemini AI 设置',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '配置 Google AI Studio API',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isLoading)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _hasApiKey ? Icons.check_circle : Icons.error_outline,
                          color: _hasApiKey ? Colors.green : Colors.orange,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          _isExpanded ? Icons.expand_less : Icons.expand_more,
                          color: Colors.grey[600],
                          size: 20,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          
          // 设置内容（可折叠）
          if (_isExpanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // API Key 输入
                TextField(
                  controller: _apiKeyController,
                  obscureText: _obscureText,
                  decoration: InputDecoration(
                    labelText: 'Gemini API Key',
                    hintText: '请输入您的 Google AI Studio API Key',
                    prefixIcon: const Icon(Icons.key),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(_obscureText ? Icons.visibility : Icons.visibility_off),
                          onPressed: () => setState(() => _obscureText = !_obscureText),
                        ),
                        IconButton(
                          icon: const Icon(Icons.paste),
                          onPressed: () async {
                            final clipboardData = await Clipboard.getData('text/plain');
                            if (clipboardData?.text != null) {
                              _apiKeyController.text = clipboardData!.text!;
                            }
                          },
                        ),
                      ],
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // 模型选择
                DropdownButtonFormField<String>(
                  initialValue: _selectedModel,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: '选择模型',
                    prefixIcon: const Icon(Icons.model_training),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                  ),
                  items: GeminiService.availableModels.map((model) {
                    return DropdownMenuItem<String>(
                      value: model,
                      child: Text(
                        GeminiService.getModelDisplayName(model),
                        style: const TextStyle(fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) async {
                    if (value != null) {
                      setState(() => _selectedModel = value);
                      await _geminiService.setModel(value);
                      _showSnackBar('模型已切换');
                    }
                  },
                ),
                
                const SizedBox(height: 12),
                
                // 说明文本
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue[700], size: 16),
                          const SizedBox(width: 8),
                          Text(
                            '如何获取 API Key：',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[700],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '1. 访问 https://ai.google.dev/gemini-api/docs\n'
                        '2. 点击 "Get API key" 按钮\n'
                        '3. 登录您的 Google 账户\n'
                        '4. 创建新的 API Key\n'
                        '5. 复制并粘贴到上方输入框',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue[700],
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // 操作按钮
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _saveApiKey,
                        icon: const Icon(Icons.save, size: 16),
                        label: const Text('保存'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLoading ? null : _testApiKey,
                        icon: const Icon(Icons.play_arrow, size: 16),
                        label: const Text('测试'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_hasApiKey)
                      IconButton(
                        onPressed: _isLoading ? null : _clearApiKey,
                        icon: const Icon(Icons.delete, color: Colors.red),
                        tooltip: '清除 API Key',
                      ),
                  ],
                ),
                
                // 状态显示
                if (_hasApiKey) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green[700], size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'API Key 已配置',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green[700],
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
        ],
      ),
    );
  }
}
