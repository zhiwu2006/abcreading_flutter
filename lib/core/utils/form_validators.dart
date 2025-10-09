/// 表单验证工具类
/// 
/// 提供统一的表单验证方法，避免重复代码
class FormValidators {
  /// 验证结果
  static const validResult = ValidationResult(isValid: true, errorMessage: '');
  
  /// 验证非空字符串
  static ValidationResult validateNotEmpty(
    String? value, {
    String fieldName = '此字段',
  }) {
    if (value == null || value.trim().isEmpty) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName不能为空',
      );
    }
    return validResult;
  }
  
  /// 验证正整数
  static ValidationResult validatePositiveInteger(
    String? value, {
    String fieldName = '此字段',
    int? min,
    int? max,
  }) {
    final emptyCheck = validateNotEmpty(value, fieldName: fieldName);
    if (!emptyCheck.isValid) return emptyCheck;
    
    final number = int.tryParse(value!.trim());
    if (number == null) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName必须是有效的整数',
      );
    }
    
    if (number <= 0) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName必须是正整数',
      );
    }
    
    if (min != null && number < min) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName不能小于$min',
      );
    }
    
    if (max != null && number > max) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName不能大于$max',
      );
    }
    
    return validResult;
  }
  
  /// 验证选项（从给定列表中选择）
  static ValidationResult validateOption(
    String? value,
    List<String> options, {
    String fieldName = '此字段',
  }) {
    if (value == null || !options.contains(value)) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName必须是${options.join('、')}之一',
      );
    }
    return validResult;
  }
  
  /// 验证最小长度
  static ValidationResult validateMinLength(
    String? value,
    int minLength, {
    String fieldName = '此字段',
  }) {
    final emptyCheck = validateNotEmpty(value, fieldName: fieldName);
    if (!emptyCheck.isValid) return emptyCheck;
    
    if (value!.trim().length < minLength) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName长度不能少于$minLength个字符',
      );
    }
    return validResult;
  }
  
  /// 验证最大长度
  static ValidationResult validateMaxLength(
    String? value,
    int maxLength, {
    String fieldName = '此字段',
  }) {
    if (value == null) return validResult;
    
    if (value.trim().length > maxLength) {
      return ValidationResult(
        isValid: false,
        errorMessage: '$fieldName长度不能超过$maxLength个字符',
      );
    }
    return validResult;
  }
  
  /// 验证课程编号
  static ValidationResult validateLessonNumber(String? value) {
    return validatePositiveInteger(
      value,
      fieldName: '课程编号',
    );
  }
  
  /// 验证课程标题
  static ValidationResult validateLessonTitle(String? value) {
    return validateNotEmpty(value, fieldName: '课程标题');
  }
  
  /// 验证课程内容
  static ValidationResult validateLessonContent(String? value) {
    return validateNotEmpty(value, fieldName: '课程内容');
  }
  
  /// 验证词汇单词
  static ValidationResult validateVocabularyWord(String? value, {int index = 0}) {
    return validateNotEmpty(
      value,
      fieldName: index > 0 ? '第$index个词汇的单词' : '词汇单词',
    );
  }
  
  /// 验证词汇含义
  static ValidationResult validateVocabularyMeaning(String? value, {int index = 0}) {
    return validateNotEmpty(
      value,
      fieldName: index > 0 ? '第$index个词汇的含义' : '词汇含义',
    );
  }
  
  /// 验证问题内容
  static ValidationResult validateQuestionText(String? value, {int index = 0}) {
    return validateNotEmpty(
      value,
      fieldName: index > 0 ? '第$index个问题的问题内容' : '问题内容',
    );
  }
  
  /// 验证问题选项
  static ValidationResult validateQuestionOptions(
    Map<String, String?> options, {
    int index = 0,
  }) {
    final prefix = index > 0 ? '第$index个问题的' : '';
    
    for (final entry in options.entries) {
      final optionKey = entry.key.toUpperCase();
      final optionValue = entry.value;
      
      if (optionValue == null || optionValue.trim().isEmpty) {
        return ValidationResult(
          isValid: false,
          errorMessage: '$prefix选项$optionKey不能为空',
        );
      }
    }
    
    return validResult;
  }
  
  /// 验证问题答案
  static ValidationResult validateQuestionAnswer(String? value, {int index = 0}) {
    return validateOption(
      value,
      ['A', 'B', 'C', 'D'],
      fieldName: index > 0 ? '第$index个问题的正确答案' : '正确答案',
    );
  }
  
  /// 组合多个验证结果
  static ValidationResult combine(List<ValidationResult> results) {
    for (final result in results) {
      if (!result.isValid) {
        return result;
      }
    }
    return validResult;
  }
}

/// 验证结果记录
class ValidationResult {
  final bool isValid;
  final String errorMessage;
  
  const ValidationResult({
    required this.isValid,
    required this.errorMessage,
  });
  
  @override
  String toString() => isValid ? 'Valid' : 'Invalid: $errorMessage';
}

