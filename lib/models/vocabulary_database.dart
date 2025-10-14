import 'dart:convert';

/// 难度等级（Gemini评估）
enum DifficultyLevel {
  elementary, // 初级（小学）
  intermediate, // 中级（初中）
  advanced, // 高级（高中）
  proficient, // 精通（大学）
  expert, // 专家（专业）
}

/// 词性（Part of Speech）
enum PartOfSpeech {
  noun, // 名词
  verb, // 动词
  adjective, // 形容词
  adverb, // 副词
  pronoun, // 代词
  preposition, // 介词
  conjunction, // 连词
  interjection, // 感叹词
  article, // 冠词
  phrase, // 短语
  other, // 其他
}

/// 词汇主题分类
enum WordTheme {
  daily, // 日常生活
  food, // 食物饮品
  travel, // 旅行交通
  education, // 教育学习
  work, // 工作职业
  technology, // 科技电子
  health, // 健康医疗
  sports, // 运动健身
  entertainment, // 娱乐休闲
  nature, // 自然环境
  business, // 商业金融
  science, // 科学研究
  art, // 艺术文化
  emotion, // 情感心理
  social, // 社交关系
  time, // 时间日期
  number, // 数字数量
  color, // 颜色
  clothing, // 服装配饰
  family, // 家庭关系
  animal, // 动物
  plant, // 植物
  weather, // 天气气候
  geography, // 地理位置
  other, // 其他
}

/// 记忆辅助类型
enum MemoryAidType {
  similar, // 形近词
  synonym, // 同义词
  antonym, // 反义词
  rootWord, // 词根词源
  wordFamily, // 词族
  collocation, // 搭配
  idiom, // 习语俚语
  mnemonic, // 记忆法
}

/// 难度等级扩展方法
extension DifficultyLevelExtension on DifficultyLevel {
  String get displayName {
    switch (this) {
      case DifficultyLevel.elementary:
        return '初级';
      case DifficultyLevel.intermediate:
        return '中级';
      case DifficultyLevel.advanced:
        return '高级';
      case DifficultyLevel.proficient:
        return '精通';
      case DifficultyLevel.expert:
        return '专家';
    }
  }

  String get description {
    switch (this) {
      case DifficultyLevel.elementary:
        return '小学水平，日常基础词汇';
      case DifficultyLevel.intermediate:
        return '初中水平，常用词汇';
      case DifficultyLevel.advanced:
        return '高中水平，较复杂词汇';
      case DifficultyLevel.proficient:
        return '大学水平，学术词汇';
      case DifficultyLevel.expert:
        return '专业领域，高级术语';
    }
  }

  static DifficultyLevel fromString(String value) {
    return DifficultyLevel.values.firstWhere(
      (e) => e.toString().split('.').last == value,
      orElse: () => DifficultyLevel.intermediate,
    );
  }
}

/// 词性扩展方法
extension PartOfSpeechExtension on PartOfSpeech {
  String get displayName {
    switch (this) {
      case PartOfSpeech.noun:
        return '名词';
      case PartOfSpeech.verb:
        return '动词';
      case PartOfSpeech.adjective:
        return '形容词';
      case PartOfSpeech.adverb:
        return '副词';
      case PartOfSpeech.pronoun:
        return '代词';
      case PartOfSpeech.preposition:
        return '介词';
      case PartOfSpeech.conjunction:
        return '连词';
      case PartOfSpeech.interjection:
        return '感叹词';
      case PartOfSpeech.article:
        return '冠词';
      case PartOfSpeech.phrase:
        return '短语';
      case PartOfSpeech.other:
        return '其他';
    }
  }

  String get shortName {
    switch (this) {
      case PartOfSpeech.noun:
        return 'n.';
      case PartOfSpeech.verb:
        return 'v.';
      case PartOfSpeech.adjective:
        return 'adj.';
      case PartOfSpeech.adverb:
        return 'adv.';
      case PartOfSpeech.pronoun:
        return 'pron.';
      case PartOfSpeech.preposition:
        return 'prep.';
      case PartOfSpeech.conjunction:
        return 'conj.';
      case PartOfSpeech.interjection:
        return 'interj.';
      case PartOfSpeech.article:
        return 'art.';
      case PartOfSpeech.phrase:
        return 'phrase';
      case PartOfSpeech.other:
        return 'other';
    }
  }

  static PartOfSpeech fromString(String value) {
    return PartOfSpeech.values.firstWhere(
      (e) => e.toString().split('.').last.toLowerCase() == value.toLowerCase(),
      orElse: () => PartOfSpeech.other,
    );
  }
}

/// 词汇主题扩展方法
extension WordThemeExtension on WordTheme {
  String get displayName {
    switch (this) {
      case WordTheme.daily:
        return '日常生活';
      case WordTheme.food:
        return '食物饮品';
      case WordTheme.travel:
        return '旅行交通';
      case WordTheme.education:
        return '教育学习';
      case WordTheme.work:
        return '工作职业';
      case WordTheme.technology:
        return '科技电子';
      case WordTheme.health:
        return '健康医疗';
      case WordTheme.sports:
        return '运动健身';
      case WordTheme.entertainment:
        return '娱乐休闲';
      case WordTheme.nature:
        return '自然环境';
      case WordTheme.business:
        return '商业金融';
      case WordTheme.science:
        return '科学研究';
      case WordTheme.art:
        return '艺术文化';
      case WordTheme.emotion:
        return '情感心理';
      case WordTheme.social:
        return '社交关系';
      case WordTheme.time:
        return '时间日期';
      case WordTheme.number:
        return '数字数量';
      case WordTheme.color:
        return '颜色';
      case WordTheme.clothing:
        return '服装配饰';
      case WordTheme.family:
        return '家庭关系';
      case WordTheme.animal:
        return '动物';
      case WordTheme.plant:
        return '植物';
      case WordTheme.weather:
        return '天气气候';
      case WordTheme.geography:
        return '地理位置';
      case WordTheme.other:
        return '其他';
    }
  }

  String get icon {
    switch (this) {
      case WordTheme.daily:
        return '🏠';
      case WordTheme.food:
        return '🍔';
      case WordTheme.travel:
        return '✈️';
      case WordTheme.education:
        return '📚';
      case WordTheme.work:
        return '💼';
      case WordTheme.technology:
        return '💻';
      case WordTheme.health:
        return '🏥';
      case WordTheme.sports:
        return '⚽';
      case WordTheme.entertainment:
        return '🎬';
      case WordTheme.nature:
        return '🌳';
      case WordTheme.business:
        return '💰';
      case WordTheme.science:
        return '🔬';
      case WordTheme.art:
        return '🎨';
      case WordTheme.emotion:
        return '❤️';
      case WordTheme.social:
        return '👥';
      case WordTheme.time:
        return '⏰';
      case WordTheme.number:
        return '🔢';
      case WordTheme.color:
        return '🎨';
      case WordTheme.clothing:
        return '👔';
      case WordTheme.family:
        return '👨‍👩‍👧‍👦';
      case WordTheme.animal:
        return '🐕';
      case WordTheme.plant:
        return '🌿';
      case WordTheme.weather:
        return '☀️';
      case WordTheme.geography:
        return '🗺️';
      case WordTheme.other:
        return '📝';
    }
  }

  static WordTheme fromString(String value) {
    return WordTheme.values.firstWhere(
      (e) => e.toString().split('.').last.toLowerCase() == value.toLowerCase(),
      orElse: () => WordTheme.other,
    );
  }
}

/// 记忆辅助类型扩展方法
extension MemoryAidTypeExtension on MemoryAidType {
  String get displayName {
    switch (this) {
      case MemoryAidType.similar:
        return '形近词';
      case MemoryAidType.synonym:
        return '同义词';
      case MemoryAidType.antonym:
        return '反义词';
      case MemoryAidType.rootWord:
        return '词根词源';
      case MemoryAidType.wordFamily:
        return '词族';
      case MemoryAidType.collocation:
        return '搭配';
      case MemoryAidType.idiom:
        return '习语俚语';
      case MemoryAidType.mnemonic:
        return '记忆法';
    }
  }

  String get icon {
    switch (this) {
      case MemoryAidType.similar:
        return '👀';
      case MemoryAidType.synonym:
        return '🔄';
      case MemoryAidType.antonym:
        return '⚖️';
      case MemoryAidType.rootWord:
        return '🌱';
      case MemoryAidType.wordFamily:
        return '👪';
      case MemoryAidType.collocation:
        return '🔗';
      case MemoryAidType.idiom:
        return '💬';
      case MemoryAidType.mnemonic:
        return '💡';
    }
  }

  static MemoryAidType fromString(String value) {
    return MemoryAidType.values.firstWhere(
      (e) => e.toString().split('.').last.toLowerCase() == value.toLowerCase(),
      orElse: () => MemoryAidType.mnemonic,
    );
  }
}

/// 记忆辅助信息
class MemoryAid {
  final MemoryAidType type; // 类型
  final List<String> words; // 相关单词列表
  final String? explanation; // 说明

  const MemoryAid({
    required this.type,
    required this.words,
    this.explanation,
  });

  Map<String, dynamic> toJson() {
    return {
      'type': type.toString().split('.').last,
      'words': words,
      'explanation': explanation,
    };
  }

  factory MemoryAid.fromJson(Map<String, dynamic> json) {
    return MemoryAid(
      type: MemoryAidTypeExtension.fromString(json['type'] as String),
      words: (json['words'] as List<dynamic>).cast<String>(),
      explanation: json['explanation'] as String?,
    );
  }
}

/// 单个词汇条目
class WordEntry {
  final String word; // 单词
  final String meaning; // 释义
  final List<int> lessonNumbers; // 出现的课程号
  final String? exampleSentence; // 例句
  final String? pronunciation; // 发音

  // 🔥 新增：多维度分类信息
  final PartOfSpeech? partOfSpeech; // 词性
  final List<WordTheme> themes; // 主题分类（一个词可能属于多个主题）
  final Map<MemoryAidType, MemoryAid>? memoryAids; // 记忆辅助（形近词、同义词等）

  // Gemini AI 分析结果
  final DifficultyLevel difficulty; // 难度等级
  final String? frequencyLevel; // 词频等级（high/medium/low）
  final List<String>? tags; // 标签（academic/daily/technical等）
  final String? rootAnalysis; // 词根分析
  final int syllableCount; // 音节数

  // 测试反馈数据
  final double? userAccuracy; // 用户正确率 (0-100)
  final int testCount; // 测试次数
  final DateTime? lastTestedAt; // 最后测试时间
  final bool needsReview; // 是否需要复习

  WordEntry({
    required this.word,
    required this.meaning,
    required this.lessonNumbers,
    this.exampleSentence,
    this.pronunciation,
    this.partOfSpeech,
    this.themes = const [],
    this.memoryAids,
    this.difficulty = DifficultyLevel.intermediate,
    this.frequencyLevel,
    this.tags,
    this.rootAnalysis,
    this.syllableCount = 1,
    this.userAccuracy,
    this.testCount = 0,
    this.lastTestedAt,
    this.needsReview = false,
  });

  /// 从JSON创建
  factory WordEntry.fromJson(Map<String, dynamic> json) {
    // 解析记忆辅助信息
    Map<MemoryAidType, MemoryAid>? memoryAids;
    if (json['memoryAids'] != null) {
      memoryAids = {};
      final aidsMap = json['memoryAids'] as Map<String, dynamic>;
      aidsMap.forEach((key, value) {
        final type = MemoryAidTypeExtension.fromString(key);
        memoryAids![type] = MemoryAid.fromJson(value as Map<String, dynamic>);
      });
    }

    return WordEntry(
      word: json['word'] as String,
      meaning: json['meaning'] as String,
      lessonNumbers: (json['lessonNumbers'] as List<dynamic>)
          .map((e) => e as int)
          .toList(),
      exampleSentence: json['exampleSentence'] as String?,
      pronunciation: json['pronunciation'] as String?,
      partOfSpeech: json['partOfSpeech'] != null
          ? PartOfSpeechExtension.fromString(json['partOfSpeech'] as String)
          : null,
      themes: (json['themes'] as List<dynamic>?)
              ?.map((e) => WordThemeExtension.fromString(e as String))
              .toList() ??
          const [],
      memoryAids: memoryAids,
      difficulty: DifficultyLevelExtension.fromString(
        json['difficulty'] as String? ?? 'intermediate',
      ),
      frequencyLevel: json['frequencyLevel'] as String?,
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList(),
      rootAnalysis: json['rootAnalysis'] as String?,
      syllableCount: json['syllableCount'] as int? ?? 1,
      userAccuracy: json['userAccuracy'] as double?,
      testCount: json['testCount'] as int? ?? 0,
      lastTestedAt: json['lastTestedAt'] != null
          ? DateTime.parse(json['lastTestedAt'] as String)
          : null,
      needsReview: json['needsReview'] as bool? ?? false,
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    // 序列化记忆辅助信息
    Map<String, dynamic>? memoryAidsJson;
    if (memoryAids != null) {
      memoryAidsJson = {};
      memoryAids!.forEach((type, aid) {
        memoryAidsJson![type.toString().split('.').last] = aid.toJson();
      });
    }

    return {
      'word': word,
      'meaning': meaning,
      'lessonNumbers': lessonNumbers,
      'exampleSentence': exampleSentence,
      'pronunciation': pronunciation,
      'partOfSpeech': partOfSpeech?.toString().split('.').last,
      'themes': themes.map((t) => t.toString().split('.').last).toList(),
      'memoryAids': memoryAidsJson,
      'difficulty': difficulty.toString().split('.').last,
      'frequencyLevel': frequencyLevel,
      'tags': tags,
      'rootAnalysis': rootAnalysis,
      'syllableCount': syllableCount,
      'userAccuracy': userAccuracy,
      'testCount': testCount,
      'lastTestedAt': lastTestedAt?.toIso8601String(),
      'needsReview': needsReview,
    };
  }

  /// 复制并更新
  WordEntry copyWith({
    String? word,
    String? meaning,
    List<int>? lessonNumbers,
    String? exampleSentence,
    String? pronunciation,
    PartOfSpeech? partOfSpeech,
    List<WordTheme>? themes,
    Map<MemoryAidType, MemoryAid>? memoryAids,
    DifficultyLevel? difficulty,
    String? frequencyLevel,
    List<String>? tags,
    String? rootAnalysis,
    int? syllableCount,
    double? userAccuracy,
    int? testCount,
    DateTime? lastTestedAt,
    bool? needsReview,
  }) {
    return WordEntry(
      word: word ?? this.word,
      meaning: meaning ?? this.meaning,
      lessonNumbers: lessonNumbers ?? this.lessonNumbers,
      exampleSentence: exampleSentence ?? this.exampleSentence,
      pronunciation: pronunciation ?? this.pronunciation,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      themes: themes ?? this.themes,
      memoryAids: memoryAids ?? this.memoryAids,
      difficulty: difficulty ?? this.difficulty,
      frequencyLevel: frequencyLevel ?? this.frequencyLevel,
      tags: tags ?? this.tags,
      rootAnalysis: rootAnalysis ?? this.rootAnalysis,
      syllableCount: syllableCount ?? this.syllableCount,
      userAccuracy: userAccuracy ?? this.userAccuracy,
      testCount: testCount ?? this.testCount,
      lastTestedAt: lastTestedAt ?? this.lastTestedAt,
      needsReview: needsReview ?? this.needsReview,
    );
  }

  /// 更新测试结果
  WordEntry updateTestResult({
    required bool isCorrect,
  }) {
    final newTestCount = testCount + 1;
    final currentAccuracy = userAccuracy ?? 0.0;
    
    // 计算新的正确率（移动平均）
    final newAccuracy = ((currentAccuracy * testCount) + 
        (isCorrect ? 100.0 : 0.0)) / newTestCount;

    return copyWith(
      testCount: newTestCount,
      userAccuracy: newAccuracy,
      lastTestedAt: DateTime.now(),
      needsReview: newAccuracy < 60.0, // 正确率低于60%需要复习
    );
  }
}

/// 难度分布统计
class DifficultyDistribution {
  final int elementary;
  final int intermediate;
  final int advanced;
  final int proficient;
  final int expert;

  DifficultyDistribution({
    this.elementary = 0,
    this.intermediate = 0,
    this.advanced = 0,
    this.proficient = 0,
    this.expert = 0,
  });

  int get total => elementary + intermediate + advanced + proficient + expert;

  factory DifficultyDistribution.fromJson(Map<String, dynamic> json) {
    return DifficultyDistribution(
      elementary: json['elementary'] as int? ?? 0,
      intermediate: json['intermediate'] as int? ?? 0,
      advanced: json['advanced'] as int? ?? 0,
      proficient: json['proficient'] as int? ?? 0,
      expert: json['expert'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'elementary': elementary,
      'intermediate': intermediate,
      'advanced': advanced,
      'proficient': proficient,
      'expert': expert,
      'total': total,
    };
  }

  /// 获取难度等级的数量
  int getCount(DifficultyLevel level) {
    switch (level) {
      case DifficultyLevel.elementary:
        return elementary;
      case DifficultyLevel.intermediate:
        return intermediate;
      case DifficultyLevel.advanced:
        return advanced;
      case DifficultyLevel.proficient:
        return proficient;
      case DifficultyLevel.expert:
        return expert;
    }
  }
}

/// 测试统计
class TestStatistics {
  final int totalTests; // 总测试次数
  final int totalCorrect; // 总正确次数
  final int totalWrong; // 总错误次数
  final double averageAccuracy; // 平均正确率
  final DateTime? lastTestDate; // 最后测试日期
  final Map<DifficultyLevel, double> accuracyByDifficulty; // 各难度正确率

  TestStatistics({
    this.totalTests = 0,
    this.totalCorrect = 0,
    this.totalWrong = 0,
    this.averageAccuracy = 0.0,
    this.lastTestDate,
    this.accuracyByDifficulty = const {},
  });

  factory TestStatistics.fromJson(Map<String, dynamic> json) {
    final accuracyMap = <DifficultyLevel, double>{};
    if (json['accuracyByDifficulty'] != null) {
      (json['accuracyByDifficulty'] as Map<String, dynamic>).forEach((k, v) {
        accuracyMap[DifficultyLevelExtension.fromString(k)] = v as double;
      });
    }

    return TestStatistics(
      totalTests: json['totalTests'] as int? ?? 0,
      totalCorrect: json['totalCorrect'] as int? ?? 0,
      totalWrong: json['totalWrong'] as int? ?? 0,
      averageAccuracy: json['averageAccuracy'] as double? ?? 0.0,
      lastTestDate: json['lastTestDate'] != null
          ? DateTime.parse(json['lastTestDate'] as String)
          : null,
      accuracyByDifficulty: accuracyMap,
    );
  }

  Map<String, dynamic> toJson() {
    final accuracyMap = <String, double>{};
    accuracyByDifficulty.forEach((k, v) {
      accuracyMap[k.toString().split('.').last] = v;
    });

    return {
      'totalTests': totalTests,
      'totalCorrect': totalCorrect,
      'totalWrong': totalWrong,
      'averageAccuracy': averageAccuracy,
      'lastTestDate': lastTestDate?.toIso8601String(),
      'accuracyByDifficulty': accuracyMap,
    };
  }
}

/// 词库数据库模型
class VocabularyDatabase {
  final String version; // 词库版本号（基于时间戳）
  final DateTime generatedAt; // 生成时间
  final int totalWords; // 总词汇数
  final int totalLessons; // 总课程数
  final Set<int> processedLessons; // 已处理的课程号集合
  final Map<String, WordEntry> words; // 词汇条目（单词 → 详情）
  final DifficultyDistribution distribution; // 难度分布
  final TestStatistics? testStats; // 测试统计（可选）

  VocabularyDatabase({
    required this.version,
    required this.generatedAt,
    required this.totalWords,
    required this.totalLessons,
    required this.processedLessons,
    required this.words,
    required this.distribution,
    this.testStats,
  });

  /// 创建新的词库
  factory VocabularyDatabase.create({
    required Map<String, WordEntry> words,
    required Set<int> processedLessons,
  }) {
    final distribution = _calculateDistribution(words.values.toList());
    final version = DateTime.now().millisecondsSinceEpoch.toString();

    return VocabularyDatabase(
      version: version,
      generatedAt: DateTime.now(),
      totalWords: words.length,
      totalLessons: processedLessons.length,
      processedLessons: processedLessons,
      words: words,
      distribution: distribution,
      testStats: TestStatistics(),
    );
  }

  /// 从JSON创建
  factory VocabularyDatabase.fromJson(Map<String, dynamic> json) {
    final wordsMap = <String, WordEntry>{};
    if (json['words'] != null) {
      (json['words'] as Map<String, dynamic>).forEach((k, v) {
        wordsMap[k] = WordEntry.fromJson(v as Map<String, dynamic>);
      });
    }

    final processedLessonsSet = <int>{};
    if (json['processedLessons'] != null) {
      processedLessonsSet.addAll(
        (json['processedLessons'] as List<dynamic>).map((e) => e as int),
      );
    }

    return VocabularyDatabase(
      version: json['version'] as String,
      generatedAt: DateTime.parse(json['generatedAt'] as String),
      totalWords: json['totalWords'] as int,
      totalLessons: json['totalLessons'] as int,
      processedLessons: processedLessonsSet,
      words: wordsMap,
      distribution: DifficultyDistribution.fromJson(
        json['distribution'] as Map<String, dynamic>,
      ),
      testStats: json['testStats'] != null
          ? TestStatistics.fromJson(json['testStats'] as Map<String, dynamic>)
          : null,
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    final wordsMap = <String, dynamic>{};
    words.forEach((k, v) {
      wordsMap[k] = v.toJson();
    });

    return {
      'version': version,
      'generatedAt': generatedAt.toIso8601String(),
      'totalWords': totalWords,
      'totalLessons': totalLessons,
      'processedLessons': processedLessons.toList(),
      'words': wordsMap,
      'distribution': distribution.toJson(),
      'testStats': testStats?.toJson(),
    };
  }

  /// 转换为JSON字符串
  String toJsonString() {
    return jsonEncode(toJson());
  }

  /// 从JSON字符串创建
  factory VocabularyDatabase.fromJsonString(String jsonString) {
    return VocabularyDatabase.fromJson(
      jsonDecode(jsonString) as Map<String, dynamic>,
    );
  }

  /// 计算难度分布
  static DifficultyDistribution _calculateDistribution(
    List<WordEntry> entries,
  ) {
    final counts = <DifficultyLevel, int>{
      DifficultyLevel.elementary: 0,
      DifficultyLevel.intermediate: 0,
      DifficultyLevel.advanced: 0,
      DifficultyLevel.proficient: 0,
      DifficultyLevel.expert: 0,
    };

    for (final entry in entries) {
      counts[entry.difficulty] = (counts[entry.difficulty] ?? 0) + 1;
    }

    return DifficultyDistribution(
      elementary: counts[DifficultyLevel.elementary] ?? 0,
      intermediate: counts[DifficultyLevel.intermediate] ?? 0,
      advanced: counts[DifficultyLevel.advanced] ?? 0,
      proficient: counts[DifficultyLevel.proficient] ?? 0,
      expert: counts[DifficultyLevel.expert] ?? 0,
    );
  }

  /// 复制并更新
  VocabularyDatabase copyWith({
    String? version,
    DateTime? generatedAt,
    int? totalWords,
    int? totalLessons,
    Set<int>? processedLessons,
    Map<String, WordEntry>? words,
    DifficultyDistribution? distribution,
    TestStatistics? testStats,
  }) {
    return VocabularyDatabase(
      version: version ?? this.version,
      generatedAt: generatedAt ?? this.generatedAt,
      totalWords: totalWords ?? this.totalWords,
      totalLessons: totalLessons ?? this.totalLessons,
      processedLessons: processedLessons ?? this.processedLessons,
      words: words ?? this.words,
      distribution: distribution ?? this.distribution,
      testStats: testStats ?? this.testStats,
    );
  }

  /// 获取需要复习的单词
  List<WordEntry> getWordsNeedingReview() {
    return words.values.where((entry) => entry.needsReview).toList();
  }

  /// 按难度获取单词
  List<WordEntry> getWordsByDifficulty(DifficultyLevel difficulty) {
    return words.values.where((entry) => entry.difficulty == difficulty)
        .toList();
  }

  /// 获取从未测试过的单词
  List<WordEntry> getUntestedWords() {
    return words.values.where((entry) => entry.testCount == 0).toList();
  }

  /// 获取薄弱单词（正确率 < 50%）
  List<WordEntry> getWeakWords() {
    return words.values.where((entry) {
      return entry.userAccuracy != null && entry.userAccuracy! < 50.0;
    }).toList();
  }

  /// 获取已掌握单词（正确率 > 80%）
  List<WordEntry> getMasteredWords() {
    return words.values.where((entry) {
      return entry.userAccuracy != null && entry.userAccuracy! > 80.0;
    }).toList();
  }
}


