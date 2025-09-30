/// 课程编辑器模块导出文件
/// 提供课程编辑器相关的所有服务和页面

// 数据管理服务
export 'services/data_management/lesson_manager_service.dart';
export 'services/data_management/enhanced_sync_service.dart';
export 'services/data_management/auto_sync_service.dart';
export 'services/data_management/sync_progress_service.dart';

// 数据库服务
export 'services/database/supabase_service.dart';

// 进度服务
export 'services/progress/progress_service.dart';

// 页面
export 'lesson_editor_page.dart';
export 'lesson_detail_editor_page.dart';

// 模型和枚举
export 'services/data_management/lesson_manager_service.dart' show LessonSource;
export 'services/data_management/enhanced_sync_service.dart' show ConflictResolutionStrategy, SyncHistoryItem;
export 'services/progress/progress_service.dart' show ProgressData;


