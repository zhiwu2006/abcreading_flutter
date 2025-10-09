import 'package:flutter/material.dart';
import '../../../../models/lesson.dart';
import 'services/data_management/lesson_manager_service.dart';
import '../../widgets/common/common_widgets.dart';
import '../../themes/app_colors.dart';
import '../../../../core/utils/form_validators.dart';

class LessonDetailEditorPage extends StatefulWidget {
  final Lesson lesson;

  const LessonDetailEditorPage({
    super.key,
    required this.lesson,
  });

  @override
  State<LessonDetailEditorPage> createState() => _LessonDetailEditorPageState();
}

class _LessonDetailEditorPageState extends State<LessonDetailEditorPage> {
  late TextEditingController _lessonNumberController;
  late TextEditingController _titleController;
  late TextEditingController _contentController;
  
  final List<Map<String, TextEditingController>> _vocabularyControllers = [];
  final List<Map<String, TextEditingController>> _sentenceControllers = [];
  final List<Map<String, dynamic>> _questionControllers = [];
  
  bool _isLoading = false;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
  }

  void _initializeControllers() {
    _lessonNumberController = TextEditingController(text: widget.lesson.lesson.toString());
    _titleController = TextEditingController(text: widget.lesson.title);
    _contentController = TextEditingController(text: widget.lesson.content);
    
    // 监听变化
    _lessonNumberController.addListener(_onDataChanged);
    _titleController.addListener(_onDataChanged);
    _contentController.addListener(_onDataChanged);

    // 初始化词汇控制器
    for (var vocab in widget.lesson.vocabulary) {
      final controllers = {
        'word': TextEditingController(text: vocab.word),
        'meaning': TextEditingController(text: vocab.meaning),
      };
      controllers['word']!.addListener(_onDataChanged);
      controllers['meaning']!.addListener(_onDataChanged);
      _vocabularyControllers.add(controllers);
    }

    // 初始化句子控制器
    for (var sentence in widget.lesson.sentences) {
      final controllers = {
        'text': TextEditingController(text: sentence.text),
        'note': TextEditingController(text: sentence.note),
      };
      controllers['text']!.addListener(_onDataChanged);
      controllers['note']!.addListener(_onDataChanged);
      _sentenceControllers.add(controllers);
    }

    // 初始化问题控制器
    for (var question in widget.lesson.questions) {
      final controllers = {
        'question': TextEditingController(text: question.question),
        'optionA': TextEditingController(text: question.options.a),
        'optionB': TextEditingController(text: question.options.b),
        'optionC': TextEditingController(text: question.options.c),
        'optionD': TextEditingController(text: question.options.d),
        'answer': question.answer,
      };
      (controllers['question'] as TextEditingController).addListener(_onDataChanged);
      (controllers['optionA'] as TextEditingController).addListener(_onDataChanged);
      (controllers['optionB'] as TextEditingController).addListener(_onDataChanged);
      (controllers['optionC'] as TextEditingController).addListener(_onDataChanged);
      (controllers['optionD'] as TextEditingController).addListener(_onDataChanged);
      _questionControllers.add(controllers);
    }
  }

  void _onDataChanged() {
    if (!_hasChanges) {
      setState(() {
        _hasChanges = true;
      });
      return;
    }
    // 已经有更改，仅触发一次轻量刷新（避免双 setState）
    setState(() {});
  }

  @override
  void dispose() {
    _lessonNumberController.dispose();
    _titleController.dispose();
    _contentController.dispose();
    
    // 释放词汇控制器
    for (var controllers in _vocabularyControllers) {
      controllers['word']?.dispose();
      controllers['meaning']?.dispose();
    }
    
    // 释放句子控制器
    for (var controllers in _sentenceControllers) {
      controllers['text']?.dispose();
      controllers['note']?.dispose();
    }
    
    // 释放问题控制器
    for (var controllers in _questionControllers) {
      controllers['question']?.dispose();
      controllers['optionA']?.dispose();
      controllers['optionB']?.dispose();
      controllers['optionC']?.dispose();
      controllers['optionD']?.dispose();
    }
    
    super.dispose();
  }

  Future<void> _saveLessonChanges() async {
    if (!_hasChanges) return;

    // 验证数据
    final validationResult = _validateLessonData();
    if (!validationResult.isValid) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          '❌ 验证失败: ${validationResult.errorMessage}',
          duration: const Duration(seconds: 3),
        );
      }
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // 构建更新后的课程对象
      final updatedLesson = Lesson(
        lesson: int.parse(_lessonNumberController.text),
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        vocabulary: _vocabularyControllers
            .where((controllers) => 
                controllers['word']!.text.trim().isNotEmpty && 
                controllers['meaning']!.text.trim().isNotEmpty)
            .map((controllers) => Vocabulary(
                  word: controllers['word']!.text.trim(),
                  meaning: controllers['meaning']!.text.trim(),
                ))
            .toList(),
        sentences: _sentenceControllers
            .where((controllers) => 
                controllers['text']!.text.trim().isNotEmpty)
            .map((controllers) => Sentence(
                  text: controllers['text']!.text.trim(),
                  note: controllers['note']!.text.trim(),
                ))
            .toList(),
        questions: _questionControllers
            .where((controllers) => 
                controllers['question']!.text.trim().isNotEmpty &&
                controllers['optionA']!.text.trim().isNotEmpty &&
                controllers['optionB']!.text.trim().isNotEmpty &&
                controllers['optionC']!.text.trim().isNotEmpty &&
                controllers['optionD']!.text.trim().isNotEmpty)
            .map((controllers) => Question(
                  question: controllers['question']!.text.trim(),
                  options: QuestionOptions(
                    a: controllers['optionA']!.text.trim(),
                    b: controllers['optionB']!.text.trim(),
                    c: controllers['optionC']!.text.trim(),
                    d: controllers['optionD']!.text.trim(),
                  ),
                  answer: controllers['answer'] as String,
                ))
            .toList(),
      );

      // 先删除原课程，再添加更新后的课程（本地）
      final oldLessonNumber = widget.lesson.lesson;
      await LessonManagerService.instance.deleteLesson(oldLessonNumber);
      await LessonManagerService.instance.addLessons([updatedLesson]);

      // 实时同步到远程数据库
      try {
        if (oldLessonNumber != updatedLesson.lesson) {
          // 课号变更：删除旧记录，插入新记录
          await LessonManagerService.instance.deleteRemoteLesson(oldLessonNumber);
          await LessonManagerService.instance.uploadLessonsToRemote([updatedLesson]);
        } else {
          // 课号未变：更新远程记录
          await LessonManagerService.instance.updateRemoteLesson(updatedLesson);
        }
      } catch (e) {
        // 远程失败不阻塞本地保存，仅提示
        if (mounted) {
          AppSnackBar.showWarning(
            context,
            '⚠️ 本地已保存，但远程同步失败: $e',
            duration: const Duration(seconds: 3),
          );
        }
      }

      setState(() {
        _hasChanges = false;
      });

      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '✅ 课程已保存并已同步到数据库',
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          '❌ 保存失败: $e',
          duration: const Duration(seconds: 3),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 验证课程数据（使用 FormValidators 工具）
  ({bool isValid, String errorMessage}) _validateLessonData() {
    // 验证课程编号
    final lessonNumberResult = FormValidators.validateLessonNumber(
      _lessonNumberController.text,
    );
    if (!lessonNumberResult.isValid) {
      return (isValid: false, errorMessage: lessonNumberResult.errorMessage);
    }

    // 验证标题
    final titleResult = FormValidators.validateLessonTitle(
      _titleController.text,
    );
    if (!titleResult.isValid) {
      return (isValid: false, errorMessage: titleResult.errorMessage);
    }

    // 验证内容
    final contentResult = FormValidators.validateLessonContent(
      _contentController.text,
    );
    if (!contentResult.isValid) {
      return (isValid: false, errorMessage: contentResult.errorMessage);
    }

    // 验证问题
    for (int i = 0; i < _questionControllers.length; i++) {
      final controllers = _questionControllers[i];
      final question = controllers['question']!.text.trim();
      final optionA = controllers['optionA']!.text.trim();
      final optionB = controllers['optionB']!.text.trim();
      final optionC = controllers['optionC']!.text.trim();
      final optionD = controllers['optionD']!.text.trim();
      final answer = controllers['answer'] as String;

      // 如果有任何内容，则需要全部验证
      if (question.isNotEmpty || optionA.isNotEmpty || optionB.isNotEmpty || 
          optionC.isNotEmpty || optionD.isNotEmpty) {
        
        // 验证问题内容
        final questionResult = FormValidators.validateQuestionText(
          question,
          index: i + 1,
        );
        if (!questionResult.isValid) {
          return (isValid: false, errorMessage: questionResult.errorMessage);
        }
        
        // 验证选项
        final optionsResult = FormValidators.validateQuestionOptions(
          {
            'A': optionA,
            'B': optionB,
            'C': optionC,
            'D': optionD,
          },
          index: i + 1,
        );
        if (!optionsResult.isValid) {
          return (isValid: false, errorMessage: optionsResult.errorMessage);
        }
        
        // 验证答案
        final answerResult = FormValidators.validateQuestionAnswer(
          answer,
          index: i + 1,
        );
        if (!answerResult.isValid) {
          return (isValid: false, errorMessage: answerResult.errorMessage);
        }
      }
    }

    return (isValid: true, errorMessage: '');
  }

  Future<bool> _onWillPop() async {
    if (!_hasChanges) return true;

    final shouldPop = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('未保存的更改'),
        content: const Text('您有未保存的更改，确定要离开吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('离开'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context, false);
              await _saveLessonChanges();
              if (mounted) Navigator.pop(context, true);
            },
            child: const Text('保存并离开'),
          ),
        ],
      ),
    );

    return shouldPop ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasChanges,
      onPopInvoked: (didPop) async {
        if (!didPop && _hasChanges) {
          final shouldPop = await _onWillPop();
          if (shouldPop && mounted) {
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Row(
            children: [
              Text(
                '编辑第${widget.lesson.lesson}课',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              if (_hasChanges) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '未保存',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            if (_hasChanges)
              Container(
                margin: const EdgeInsets.only(right: 8),
                child: IconButton(
                  onPressed: _isLoading ? null : _saveLessonChanges,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save),
                  tooltip: '保存更改',
                ),
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // 基本信息
              _buildBasicInfoCard(),
              const SizedBox(height: 16),
              
              // 词汇列表
              _buildVocabularyCard(),
              const SizedBox(height: 16),
              
              // 句子列表
              _buildSentencesCard(),
              const SizedBox(height: 16),
              
              // 问题列表
              _buildQuestionsCard(),
              const SizedBox(height: 80), // 为浮动按钮留空间
            ],
          ),
        ),
        floatingActionButton: _hasChanges
            ? FloatingActionButton.extended(
                onPressed: _isLoading ? null : _saveLessonChanges,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(_isLoading ? '保存中...' : '保存更改'),
                backgroundColor: Colors.green,
              )
            : null,
      ),
    );
  }

  Widget _buildBasicInfoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '基本信息',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Text(
                    '词汇: ${_vocabularyControllers.length} | 句子: ${_sentenceControllers.length} | 问题: ${_questionControllers.length}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.blue[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            TextField(
              controller: _lessonNumberController,
              decoration: const InputDecoration(
                labelText: '课程编号',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: '课程标题',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            
            TextField(
              controller: _contentController,
              decoration: InputDecoration(
                labelText: '课程内容',
                border: const OutlineInputBorder(),
                counterText: '${_contentController.text.length} 字符',
                helperText: '建议100-500字符',
              ),
              maxLines: 3,
              maxLength: 1000,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVocabularyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '词汇 (${_vocabularyControllers.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() {
                      final controllers = {
                        'word': TextEditingController(),
                        'meaning': TextEditingController(),
                      };
                      controllers['word']!.addListener(_onDataChanged);
                      controllers['meaning']!.addListener(_onDataChanged);
                      _vocabularyControllers.add(controllers);
                      _onDataChanged();
                    });
                  },
                  icon: const Icon(Icons.add),
                  tooltip: '添加词汇',
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            ..._vocabularyControllers.asMap().entries.map((entry) {
              final index = entry.key;
              final controllers = entry.value;
              
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controllers['word'],
                        decoration: const InputDecoration(
                          labelText: '单词',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: controllers['meaning'],
                        decoration: const InputDecoration(
                          labelText: '含义',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          controllers['word']?.dispose();
                          controllers['meaning']?.dispose();
                          _vocabularyControllers.removeAt(index);
                          _onDataChanged();
                        });
                      },
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      tooltip: '删除',
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildSentencesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '句子 (${_sentenceControllers.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() {
                      final controllers = {
                        'text': TextEditingController(),
                        'note': TextEditingController(),
                      };
                      controllers['text']!.addListener(_onDataChanged);
                      controllers['note']!.addListener(_onDataChanged);
                      _sentenceControllers.add(controllers);
                      _onDataChanged();
                    });
                  },
                  icon: const Icon(Icons.add),
                  tooltip: '添加句子',
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            ..._sentenceControllers.asMap().entries.map((entry) {
              final index = entry.key;
              final controllers = entry.value;
              
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: controllers['text'],
                      decoration: const InputDecoration(
                        labelText: '句子内容',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controllers['note'],
                            decoration: const InputDecoration(
                              labelText: '注释',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              controllers['text']?.dispose();
                              controllers['note']?.dispose();
                              _sentenceControllers.removeAt(index);
                              _onDataChanged();
                            });
                          },
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          tooltip: '删除',
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '问题 (${_questionControllers.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() {
                      final controllers = {
                        'question': TextEditingController(),
                        'optionA': TextEditingController(),
                        'optionB': TextEditingController(),
                        'optionC': TextEditingController(),
                        'optionD': TextEditingController(),
                        'answer': 'A',
                      };
                      (controllers['question'] as TextEditingController).addListener(_onDataChanged);
                      (controllers['optionA'] as TextEditingController).addListener(_onDataChanged);
                      (controllers['optionB'] as TextEditingController).addListener(_onDataChanged);
                      (controllers['optionC'] as TextEditingController).addListener(_onDataChanged);
                      (controllers['optionD'] as TextEditingController).addListener(_onDataChanged);
                      _questionControllers.add(controllers);
                      _onDataChanged();
                    });
                  },
                  icon: const Icon(Icons.add),
                  tooltip: '添加问题',
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            ..._questionControllers.asMap().entries.map((entry) {
              final index = entry.key;
              final controllers = entry.value;
              
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controllers['question'] as TextEditingController,
                            decoration: const InputDecoration(
                              labelText: '问题',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            maxLines: 2,
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              controllers['question']?.dispose();
                              controllers['optionA']?.dispose();
                              controllers['optionB']?.dispose();
                              controllers['optionC']?.dispose();
                              controllers['optionD']?.dispose();
                              _questionControllers.removeAt(index);
                              _onDataChanged();
                            });
                          },
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          tooltip: '删除',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    
                    // 选项A和B
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controllers['optionA'] as TextEditingController,
                            decoration: const InputDecoration(
                              labelText: '选项 A',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: controllers['optionB'] as TextEditingController,
                            decoration: const InputDecoration(
                              labelText: '选项 B',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    
                    // 选项C和D
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controllers['optionC'] as TextEditingController,
                            decoration: const InputDecoration(
                              labelText: '选项 C',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: controllers['optionD'] as TextEditingController,
                            decoration: const InputDecoration(
                              labelText: '选项 D',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    
                    // 正确答案
                    DropdownButtonFormField<String>(
                      initialValue: controllers['answer'] as String,
                      decoration: const InputDecoration(
                        labelText: '正确答案',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: ['A', 'B', 'C', 'D']
                          .map((answer) => DropdownMenuItem(
                                value: answer,
                                child: Text('选项 $answer'),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            controllers['answer'] = value;
                            _onDataChanged();
                          });
                        }
                      },
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }
}

