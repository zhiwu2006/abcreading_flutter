# 环境配置指南

## 📋 概述

从 v0.5.2 版本开始，项目使用环境变量来管理敏感配置信息（如 API 密钥），提高安全性。

---

## 🔑 配置步骤

### 1. 复制环境变量模板

项目根目录下有一个 `.env.example` 模板文件，复制它并重命名为 `.env`：

```bash
cp .env.example .env
```

### 2. 填写配置信息

编辑 `.env` 文件，填入您的实际配置：

```bash
# Supabase Configuration
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your_anon_key_here

# Gemini API Key (可选)
GEMINI_API_KEY=your_gemini_api_key_here
```

#### 获取 Supabase 配置

1. 登录 [Supabase Dashboard](https://app.supabase.com)
2. 选择您的项目
3. 进入 **Settings** → **API**
4. 复制以下信息：
   - **Project URL** → `SUPABASE_URL`
   - **anon/public key** → `SUPABASE_ANON_KEY`

#### 获取 Gemini API Key（可选）

1. 访问 [Google AI Studio](https://ai.google.dev/aistudio)
2. 点击 **Get API Key**
3. 创建或选择项目
4. 复制生成的 API Key → `GEMINI_API_KEY`

### 3. 验证配置

运行应用验证配置是否正确：

```bash
flutter run
```

如果配置正确，应用会正常启动并能连接到 Supabase。

---

## ⚠️ 重要安全提示

### 不要提交 .env 文件

`.env` 文件包含敏感信息，**绝对不要提交到版本控制系统**。

项目的 `.gitignore` 已经包含了 `.env` 规则，但请务必确认：

```bash
# 检查 .env 是否在 .gitignore 中
grep ".env" .gitignore

# 输出应该包含：
# .env
```

### 检查 Git 状态

提交代码前，确保 `.env` 文件不在待提交列表中：

```bash
git status

# .env 文件应该不会出现在输出中
# 如果出现了，说明配置有问题
```

### 如果不小心提交了敏感信息

如果已经提交了包含敏感信息的文件：

1. **立即更换所有泄露的密钥**
2. 从 Git 历史中移除敏感文件：

```bash
# 使用 git-filter-repo 或 BFG Repo-Cleaner
# 详见: https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository
```

---

## 🔧 故障排除

### 问题 1: "dotenv.env['SUPABASE_URL'] returned null"

**原因**: `.env` 文件不存在或格式错误

**解决方案**:
1. 确认 `.env` 文件存在于项目根目录
2. 检查文件内容格式是否正确（无多余空格）
3. 运行 `flutter clean && flutter pub get`

### 问题 2: 应用启动后无法连接 Supabase

**原因**: 配置信息不正确

**解决方案**:
1. 检查 `SUPABASE_URL` 和 `SUPABASE_ANON_KEY` 是否正确
2. 确认密钥没有多余的空格或换行符
3. 在 Supabase Dashboard 中验证项目状态

### 问题 3: 开发环境和生产环境使用不同配置

**解决方案**: 使用不同的环境文件

```bash
# 开发环境
.env.development

# 生产环境  
.env.production

# 在 main.dart 中根据环境加载
await dotenv.load(
  fileName: kReleaseMode ? ".env.production" : ".env.development"
);
```

---

## 📚 相关文档

- [Flutter DotEnv 文档](https://pub.dev/packages/flutter_dotenv)
- [Supabase 文档](https://supabase.com/docs)
- [Google AI Studio](https://ai.google.dev/aistudio)

---

## 🔄 迁移指南

### 从旧版本（硬编码配置）迁移

如果您是从 v0.5.1 或更早版本升级：

1. **备份当前配置**
   
   从 `lib/core/constants/app_constants.dart` 中复制您的 Supabase URL 和 Key

2. **创建 .env 文件**
   
   ```bash
   cp .env.example .env
   ```

3. **粘贴配置**
   
   将备份的配置粘贴到 `.env` 文件中

4. **测试应用**
   
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

5. **确认功能正常**
   
   - 课程列表能正常加载
   - Supabase 同步正常
   - Gemini 词典功能正常（如果配置了）

---

## 📝 最佳实践

### 1. 团队协作

- 在团队文档中共享 `.env.example` 的说明
- 使用密码管理器安全地共享密钥
- 每个开发者使用自己的开发环境配置

### 2. CI/CD 环境

在持续集成环境中，使用环境变量或密钥管理服务：

```yaml
# GitHub Actions 示例
- name: Create .env file
  run: |
    echo "SUPABASE_URL=${{ secrets.SUPABASE_URL }}" >> .env
    echo "SUPABASE_ANON_KEY=${{ secrets.SUPABASE_ANON_KEY }}" >> .env
```

### 3. 定期轮换密钥

- 定期更换 API 密钥
- 使用不同的密钥用于不同环境
- 记录密钥更换历史

---

**最后更新**: 2025年10月9日  
**适用版本**: v0.5.2+

