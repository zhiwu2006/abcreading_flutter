import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_english_learning/core/utils/form_validators.dart';

void main() {
  group('FormValidators - 基础验证', () {
    group('validateNotEmpty', () {
      test('应该拒绝 null 值', () {
        final result = FormValidators.validateNotEmpty(null);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('不能为空'));
      });

      test('应该拒绝空字符串', () {
        final result = FormValidators.validateNotEmpty('');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('不能为空'));
      });

      test('应该拒绝只有空格的字符串', () {
        final result = FormValidators.validateNotEmpty('   ');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('不能为空'));
      });

      test('应该接受有效的字符串', () {
        final result = FormValidators.validateNotEmpty('hello');
        expect(result.isValid, true);
        expect(result.errorMessage, isEmpty);
      });

      test('应该支持自定义字段名', () {
        final result = FormValidators.validateNotEmpty('', fieldName: '用户名');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('用户名'));
      });
    });

    group('validatePositiveInteger', () {
      test('应该拒绝 null 值', () {
        final result = FormValidators.validatePositiveInteger(null);
        expect(result.isValid, false);
      });

      test('应该拒绝空字符串', () {
        final result = FormValidators.validatePositiveInteger('');
        expect(result.isValid, false);
      });

      test('应该拒绝非数字字符串', () {
        final result = FormValidators.validatePositiveInteger('abc');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('有效的整数'));
      });

      test('应该拒绝零', () {
        final result = FormValidators.validatePositiveInteger('0');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('正整数'));
      });

      test('应该拒绝负数', () {
        final result = FormValidators.validatePositiveInteger('-1');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('正整数'));
      });

      test('应该接受正整数', () {
        final result = FormValidators.validatePositiveInteger('5');
        expect(result.isValid, true);
      });

      test('应该接受大数字', () {
        final result = FormValidators.validatePositiveInteger('999999');
        expect(result.isValid, true);
      });

      test('应该验证最小值', () {
        final result = FormValidators.validatePositiveInteger('5', min: 10);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('不能小于10'));
      });

      test('应该验证最大值', () {
        final result = FormValidators.validatePositiveInteger('100', max: 50);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('不能大于50'));
      });

      test('应该接受在范围内的值', () {
        final result = FormValidators.validatePositiveInteger('25', min: 10, max: 50);
        expect(result.isValid, true);
      });
    });

    group('validateOption', () {
      test('应该拒绝 null 值', () {
        final result = FormValidators.validateOption(null, ['A', 'B', 'C']);
        expect(result.isValid, false);
      });

      test('应该拒绝不在列表中的值', () {
        final result = FormValidators.validateOption('D', ['A', 'B', 'C']);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('A、B、C'));
      });

      test('应该接受在列表中的值', () {
        final result = FormValidators.validateOption('B', ['A', 'B', 'C']);
        expect(result.isValid, true);
      });

      test('应该区分大小写', () {
        final result = FormValidators.validateOption('a', ['A', 'B', 'C']);
        expect(result.isValid, false);
      });
    });

    group('validateMinLength', () {
      test('应该拒绝 null 值', () {
        final result = FormValidators.validateMinLength(null, 5);
        expect(result.isValid, false);
      });

      test('应该拒绝空字符串', () {
        final result = FormValidators.validateMinLength('', 5);
        expect(result.isValid, false);
      });

      test('应该拒绝长度不足的字符串', () {
        final result = FormValidators.validateMinLength('abc', 5);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('不能少于5个字符'));
      });

      test('应该接受长度足够的字符串', () {
        final result = FormValidators.validateMinLength('abcdef', 5);
        expect(result.isValid, true);
      });

      test('应该接受长度恰好等于最小值的字符串', () {
        final result = FormValidators.validateMinLength('abcde', 5);
        expect(result.isValid, true);
      });
    });

    group('validateMaxLength', () {
      test('应该接受 null 值', () {
        final result = FormValidators.validateMaxLength(null, 5);
        expect(result.isValid, true);
      });

      test('应该拒绝长度超出的字符串', () {
        final result = FormValidators.validateMaxLength('abcdefgh', 5);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('不能超过5个字符'));
      });

      test('应该接受长度合适的字符串', () {
        final result = FormValidators.validateMaxLength('abc', 5);
        expect(result.isValid, true);
      });

      test('应该接受长度恰好等于最大值的字符串', () {
        final result = FormValidators.validateMaxLength('abcde', 5);
        expect(result.isValid, true);
      });
    });
  });

  group('FormValidators - 课程相关验证', () {
    group('validateLessonNumber', () {
      test('应该拒绝空值', () {
        final result = FormValidators.validateLessonNumber('');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('课程编号'));
      });

      test('应该拒绝负数', () {
        final result = FormValidators.validateLessonNumber('-1');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('正整数'));
      });

      test('应该拒绝零', () {
        final result = FormValidators.validateLessonNumber('0');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('正整数'));
      });

      test('应该接受有效的课程编号', () {
        final result = FormValidators.validateLessonNumber('5');
        expect(result.isValid, true);
      });

      test('应该拒绝非数字', () {
        final result = FormValidators.validateLessonNumber('abc');
        expect(result.isValid, false);
      });
    });

    group('validateLessonTitle', () {
      test('应该拒绝空标题', () {
        final result = FormValidators.validateLessonTitle('');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('课程标题'));
      });

      test('应该拒绝只有空格的标题', () {
        final result = FormValidators.validateLessonTitle('   ');
        expect(result.isValid, false);
      });

      test('应该接受有效的标题', () {
        final result = FormValidators.validateLessonTitle('Lesson 1: Introduction');
        expect(result.isValid, true);
      });
    });

    group('validateLessonContent', () {
      test('应该拒绝空内容', () {
        final result = FormValidators.validateLessonContent('');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('课程内容'));
      });

      test('应该接受有效的内容', () {
        final result = FormValidators.validateLessonContent('This is lesson content.');
        expect(result.isValid, true);
      });
    });
  });

  group('FormValidators - 词汇相关验证', () {
    group('validateVocabularyWord', () {
      test('应该拒绝空单词', () {
        final result = FormValidators.validateVocabularyWord('');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('词汇单词'));
      });

      test('应该接受有效的单词', () {
        final result = FormValidators.validateVocabularyWord('hello');
        expect(result.isValid, true);
      });

      test('应该支持索引参数', () {
        final result = FormValidators.validateVocabularyWord('', index: 3);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('第3个'));
      });
    });

    group('validateVocabularyMeaning', () {
      test('应该拒绝空含义', () {
        final result = FormValidators.validateVocabularyMeaning('');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('词汇含义'));
      });

      test('应该接受有效的含义', () {
        final result = FormValidators.validateVocabularyMeaning('你好');
        expect(result.isValid, true);
      });

      test('应该支持索引参数', () {
        final result = FormValidators.validateVocabularyMeaning('', index: 2);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('第2个'));
      });
    });
  });

  group('FormValidators - 问题相关验证', () {
    group('validateQuestionText', () {
      test('应该拒绝空问题', () {
        final result = FormValidators.validateQuestionText('');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('问题内容'));
      });

      test('应该接受有效的问题', () {
        final result = FormValidators.validateQuestionText('What is your name?');
        expect(result.isValid, true);
      });

      test('应该支持索引参数', () {
        final result = FormValidators.validateQuestionText('', index: 5);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('第5个'));
      });
    });

    group('validateQuestionOptions', () {
      test('应该拒绝空选项', () {
        final result = FormValidators.validateQuestionOptions({
          'A': 'Option A',
          'B': '',
          'C': 'Option C',
          'D': 'Option D',
        });
        expect(result.isValid, false);
        expect(result.errorMessage, contains('选项B'));
      });

      test('应该拒绝 null 选项', () {
        final result = FormValidators.validateQuestionOptions({
          'A': 'Option A',
          'B': null,
          'C': 'Option C',
          'D': 'Option D',
        });
        expect(result.isValid, false);
        expect(result.errorMessage, contains('选项B'));
      });

      test('应该接受所有有效的选项', () {
        final result = FormValidators.validateQuestionOptions({
          'A': 'Option A',
          'B': 'Option B',
          'C': 'Option C',
          'D': 'Option D',
        });
        expect(result.isValid, true);
      });

      test('应该支持索引参数', () {
        final result = FormValidators.validateQuestionOptions({
          'A': 'Option A',
          'B': '',
        }, index: 3);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('第3个问题'));
      });
    });

    group('validateQuestionAnswer', () {
      test('应该拒绝 null 答案', () {
        final result = FormValidators.validateQuestionAnswer(null);
        expect(result.isValid, false);
      });

      test('应该拒绝无效的答案', () {
        final result = FormValidators.validateQuestionAnswer('E');
        expect(result.isValid, false);
        expect(result.errorMessage, contains('A、B、C、D'));
      });

      test('应该接受 A', () {
        final result = FormValidators.validateQuestionAnswer('A');
        expect(result.isValid, true);
      });

      test('应该接受 B', () {
        final result = FormValidators.validateQuestionAnswer('B');
        expect(result.isValid, true);
      });

      test('应该接受 C', () {
        final result = FormValidators.validateQuestionAnswer('C');
        expect(result.isValid, true);
      });

      test('应该接受 D', () {
        final result = FormValidators.validateQuestionAnswer('D');
        expect(result.isValid, true);
      });

      test('应该拒绝小写字母', () {
        final result = FormValidators.validateQuestionAnswer('a');
        expect(result.isValid, false);
      });

      test('应该支持索引参数', () {
        final result = FormValidators.validateQuestionAnswer('E', index: 4);
        expect(result.isValid, false);
        expect(result.errorMessage, contains('第4个问题'));
      });
    });
  });

  group('FormValidators - 组合验证', () {
    test('combine 应该返回第一个失败的结果', () {
      final results = [
        FormValidators.validateNotEmpty('hello'),
        FormValidators.validateNotEmpty(''),
        FormValidators.validateNotEmpty('world'),
      ];
      final combined = FormValidators.combine(results);
      expect(combined.isValid, false);
      expect(combined.errorMessage, contains('不能为空'));
    });

    test('combine 应该在所有验证通过时返回成功', () {
      final results = [
        FormValidators.validateNotEmpty('hello'),
        FormValidators.validatePositiveInteger('5'),
        FormValidators.validateOption('A', ['A', 'B', 'C']),
      ];
      final combined = FormValidators.combine(results);
      expect(combined.isValid, true);
    });

    test('combine 应该处理空列表', () {
      final combined = FormValidators.combine([]);
      expect(combined.isValid, true);
    });
  });

  group('ValidationResult', () {
    test('toString 应该正确显示有效结果', () {
      const result = ValidationResult(isValid: true, errorMessage: '');
      expect(result.toString(), 'Valid');
    });

    test('toString 应该正确显示无效结果', () {
      const result = ValidationResult(isValid: false, errorMessage: 'Error message');
      expect(result.toString(), 'Invalid: Error message');
    });
  });
}

