import 'dart:collection';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 缓存条目
class CacheEntry {
  static const int _cacheValidDays = 7;  // 缓存有效期（天）
  
  final String content;
  final DateTime timestamp;
  final int size;
  
  CacheEntry({
    required this.content,
    required this.timestamp,
    required this.size,
  });
  
  Map<String, dynamic> toJson() => {
    'content': content,
    'timestamp': timestamp.toIso8601String(),
    'size': size,
  };
  
  factory CacheEntry.fromJson(Map<String, dynamic> json) => CacheEntry(
    content: json['content'] as String,
    timestamp: DateTime.parse(json['timestamp'] as String),
    size: json['size'] as int,
  );
  
  bool isExpired() {
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    return diff.inDays > _cacheValidDays;
  }
}

/// 缓存统计信息
class CacheStats {
  final int memoryCacheSize;
  final int persistentCacheSize;
  final int totalHits;
  final int totalMisses;
  final double hitRate;
  
  CacheStats({
    required this.memoryCacheSize,
    required this.persistentCacheSize,
    required this.totalHits,
    required this.totalMisses,
  }) : hitRate = totalHits + totalMisses > 0
          ? totalHits / (totalHits + totalMisses)
          : 0.0;
}

/// Gemini 请求缓存服务
/// 实现两级缓存：LRU 内存缓存 + SharedPreferences 持久化
class GeminiCacheService {
  static const int _maxMemoryCacheSize = 50;  // 最大内存缓存条目数
  static const String _cachePrefix = 'gemini_cache_';
  static const String _cacheMetaKey = 'gemini_cache_meta';
  
  // LRU 内存缓存（使用 LinkedHashMap 实现）
  final LinkedHashMap<String, CacheEntry> _memoryCache = LinkedHashMap();
  
  // 单例模式
  static final GeminiCacheService _instance = GeminiCacheService._internal();
  factory GeminiCacheService() => _instance;
  GeminiCacheService._internal();
  
  int _totalHits = 0;
  int _totalMisses = 0;
  
  /// 生成缓存键（使用 MD5 哈希）
  String _generateCacheKey(String prompt, String model) {
    final combined = '$model:$prompt';
    final bytes = utf8.encode(combined);
    final digest = md5.convert(bytes);
    return digest.toString();
  }
  
  /// 从缓存获取内容
  Future<String?> get(String prompt, String model) async {
    final key = _generateCacheKey(prompt, model);
    
    // 1. 先查内存缓存
    if (_memoryCache.containsKey(key)) {
      final entry = _memoryCache[key]!;
      if (!entry.isExpired()) {
        // LRU：将访问的项移到末尾
        _memoryCache.remove(key);
        _memoryCache[key] = entry;
        _totalHits++;
        print('✅ [缓存] 内存缓存命中，key: ${key.substring(0, 8)}...');
        return entry.content;
      } else {
        // 过期则删除
        _memoryCache.remove(key);
        await _removePersistentCache(key);
      }
    }
    
    // 2. 再查持久化缓存
    final prefs = await SharedPreferences.getInstance();
    final cachedJson = prefs.getString('$_cachePrefix$key');
    
    if (cachedJson != null) {
      try {
        final entry = CacheEntry.fromJson(json.decode(cachedJson));
        if (!entry.isExpired()) {
          // 加载到内存缓存
          _addToMemoryCache(key, entry);
          _totalHits++;
          print('✅ [缓存] 持久化缓存命中，key: ${key.substring(0, 8)}...');
          return entry.content;
        } else {
          // 过期则删除
          await _removePersistentCache(key);
        }
      } catch (e) {
        print('⚠️ [缓存] 解析缓存失败: $e');
        await _removePersistentCache(key);
      }
    }
    
    _totalMisses++;
    print('❌ [缓存] 缓存未命中，key: ${key.substring(0, 8)}...');
    return null;
  }
  
  /// 保存到缓存
  Future<void> save(String prompt, String model, String result) async {
    final key = _generateCacheKey(prompt, model);
    final entry = CacheEntry(
      content: result,
      timestamp: DateTime.now(),
      size: result.length,
    );
    
    // 1. 保存到内存缓存
    _addToMemoryCache(key, entry);
    
    // 2. 保存到持久化缓存
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_cachePrefix$key', json.encode(entry.toJson()));
    
    // 3. 更新元数据
    await _updateCacheMeta(key);
    
    print('💾 [缓存] 已保存，key: ${key.substring(0, 8)}..., size: ${result.length} 字符');
  }
  
  /// 添加到内存缓存（LRU策略）
  void _addToMemoryCache(String key, CacheEntry entry) {
    // 如果已存在，先删除（会重新添加到末尾）
    if (_memoryCache.containsKey(key)) {
      _memoryCache.remove(key);
    }
    
    // 添加到末尾
    _memoryCache[key] = entry;
    
    // 如果超过容量限制，删除最老的（第一个）
    if (_memoryCache.length > _maxMemoryCacheSize) {
      final firstKey = _memoryCache.keys.first;
      _memoryCache.remove(firstKey);
      print('🗑️ [缓存] LRU淘汰，key: ${firstKey.substring(0, 8)}...');
    }
  }
  
  /// 更新缓存元数据
  Future<void> _updateCacheMeta(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final metaJson = prefs.getString(_cacheMetaKey);
    
    Set<String> keys = {};
    if (metaJson != null) {
      try {
        keys = (json.decode(metaJson) as List).cast<String>().toSet();
      } catch (e) {
        print('⚠️ [缓存] 解析元数据失败: $e');
      }
    }
    
    keys.add(key);
    await prefs.setString(_cacheMetaKey, json.encode(keys.toList()));
  }
  
  /// 删除持久化缓存
  Future<void> _removePersistentCache(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_cachePrefix$key');
    
    // 更新元数据
    final metaJson = prefs.getString(_cacheMetaKey);
    if (metaJson != null) {
      try {
        final keys = (json.decode(metaJson) as List).cast<String>().toSet();
        keys.remove(key);
        await prefs.setString(_cacheMetaKey, json.encode(keys.toList()));
      } catch (e) {
        print('⚠️ [缓存] 更新元数据失败: $e');
      }
    }
  }
  
  /// 清理过期缓存
  Future<void> cleanExpired() async {
    print('🧹 [缓存] 开始清理过期缓存...');
    
    final prefs = await SharedPreferences.getInstance();
    final metaJson = prefs.getString(_cacheMetaKey);
    
    if (metaJson == null) {
      print('✅ [缓存] 没有缓存需要清理');
      return;
    }
    
    try {
      final keys = (json.decode(metaJson) as List).cast<String>();
      int expiredCount = 0;
      
      for (final key in keys) {
        final cachedJson = prefs.getString('$_cachePrefix$key');
        if (cachedJson != null) {
          try {
            final entry = CacheEntry.fromJson(json.decode(cachedJson));
            if (entry.isExpired()) {
              await _removePersistentCache(key);
              _memoryCache.remove(key);
              expiredCount++;
            }
          } catch (e) {
            // 无效的缓存条目，直接删除
            await _removePersistentCache(key);
            _memoryCache.remove(key);
            expiredCount++;
          }
        }
      }
      
      print('✅ [缓存] 清理完成，删除了 $expiredCount 个过期缓存');
    } catch (e) {
      print('❌ [缓存] 清理失败: $e');
    }
  }
  
  /// 清空所有缓存
  Future<void> clearAll() async {
    print('🗑️ [缓存] 开始清空所有缓存...');
    
    // 清空内存缓存
    _memoryCache.clear();
    
    // 清空持久化缓存
    final prefs = await SharedPreferences.getInstance();
    final metaJson = prefs.getString(_cacheMetaKey);
    
    if (metaJson != null) {
      try {
        final keys = (json.decode(metaJson) as List).cast<String>();
        for (final key in keys) {
          await prefs.remove('$_cachePrefix$key');
        }
      } catch (e) {
        print('⚠️ [缓存] 清空持久化缓存失败: $e');
      }
    }
    
    // 清空元数据
    await prefs.remove(_cacheMetaKey);
    
    // 重置统计
    _totalHits = 0;
    _totalMisses = 0;
    
    print('✅ [缓存] 所有缓存已清空');
  }
  
  /// 获取缓存统计信息
  Future<CacheStats> getStats() async {
    final prefs = await SharedPreferences.getInstance();
    final metaJson = prefs.getString(_cacheMetaKey);
    
    int persistentSize = 0;
    if (metaJson != null) {
      try {
        persistentSize = (json.decode(metaJson) as List).length;
      } catch (e) {
        print('⚠️ [缓存] 获取统计信息失败: $e');
      }
    }
    
    return CacheStats(
      memoryCacheSize: _memoryCache.length,
      persistentCacheSize: persistentSize,
      totalHits: _totalHits,
      totalMisses: _totalMisses,
    );
  }
}

