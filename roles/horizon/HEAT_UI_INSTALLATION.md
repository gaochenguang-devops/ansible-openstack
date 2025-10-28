# Horizon Heat UI 安装说明

## 📋 安装策略

Horizon role 会**智能检测** Heat 服务，并自动安装 Heat UI 插件。

## 🔍 安装逻辑

```yaml
条件：service_deployed.heat | bool
动作：安装 openstack-heat-ui 包
结果：
  - 成功：Heat 面板可用
  - 失败/跳过：对于内置版本无影响
  - 完成后重启 Apache
```

## 📦 不同版本的 Heat UI

### Queens / Rocky / Stein（内置）

```yaml
软件包：
  - openstack-dashboard  # 已包含 Heat UI

安装 openstack-heat-ui：
  - 状态：可选（已内置）
  - 结果：可能失败（包不存在）或成功（冗余安装）
  - 影响：无，Heat 面板仍然可用
```

**说明**：这些版本的 `openstack-dashboard` 包已经包含了 Heat UI，不需要单独安装。

### Train / Ussuri / Victoria / Wallaby（需要单独安装）

```yaml
软件包：
  - openstack-dashboard  # 不包含 Heat UI
  - openstack-heat-ui    # ← 必须单独安装

安装 openstack-heat-ui：
  - 状态：必需
  - 结果：成功安装
  - 影响：Heat 面板才会显示
```

**说明**：从 Train 版本开始，Heat UI 被拆分为独立的包，必须单独安装。

## 🎯 当前实现

### 自动安装

```yaml
- name: 安装 Heat Dashboard 插件（当检测到 Heat 服务时）
  yum:
    name:
      - openstack-heat-ui
    state: present
  ignore_errors: yes
  when: service_deployed.heat | bool
  register: heat_ui_install
```

**特点**：
- ✅ 基于 Heat 服务检测，不基于版本
- ✅ 使用 `ignore_errors: yes` 避免旧版本失败
- ✅ 记录安装结果用于后续判断

### 智能重启

```yaml
- name: 重启 Apache 以加载 Heat Dashboard
  systemd:
    name: httpd
    state: restarted
  when: 
    - service_deployed.heat | bool
    - heat_ui_install is defined
    - heat_ui_install.changed | default(false)
```

**特点**：
- ✅ 只在实际安装了 Heat UI 时重启
- ✅ 避免不必要的 Apache 重启
- ✅ 对内置版本无影响

## 📊 各版本对比

| OpenStack 版本 | Heat UI 位置 | 需要单独安装 | 安装命令 |
|---------------|--------------|-------------|----------|
| **Queens** | 内置 | ❌ | - |
| **Rocky** | 内置 | ❌ | - |
| **Stein** | 内置 | ❌ | - |
| **Train** | 独立包 | ✅ | `yum install openstack-heat-ui` |
| **Ussuri** | 独立包 | ✅ | `yum install openstack-heat-ui` |
| **Victoria** | 独立包 | ✅ | `yum install openstack-heat-ui` |
| **Wallaby** | 独立包 | ✅ | `yum install openstack-heat-ui` |

## 🔄 部署流程

### 自动部署（推荐）

```bash
# Horizon role 会自动检测并安装
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon
```

**输出示例**（有 Heat）：
```
TASK [horizon : 安装 Heat Dashboard 插件]
changed: [controller02]

TASK [horizon : 显示 Heat UI 安装结果]
ok: [controller02] => 
  msg:
  - 'Heat 服务检测: True'
  - 'Heat UI 安装状态: Success'
  - '注意: Queens/Rocky/Stein 版本 Heat UI 已内置，Train+ 需要单独安装'

TASK [horizon : 重启 Apache 以加载 Heat Dashboard]
changed: [controller02]
```

**输出示例**（无 Heat）：
```
TASK [horizon : 安装 Heat Dashboard 插件]
skipping: [controller02]

# Heat UI 安装和重启任务都会跳过
```

### 手动安装

```bash
# 1. 检查 Heat 服务
source /root/admin-openrc
openstack orchestration service list

# 2. 安装 Heat UI（Train+ 版本）
yum install -y openstack-heat-ui

# 3. 重启 Apache
systemctl restart httpd

# 4. 清除浏览器缓存后访问
# http://<horizon_url>/dashboard
```

## ✅ 验证安装

### 1. 检查软件包

```bash
# Train+ 版本应该显示
rpm -qa | grep heat-ui
# 输出: openstack-heat-ui-xxx

# Queens/Rocky/Stein 版本可能无输出（正常）
```

### 2. 检查 Horizon 面板

登录 Horizon Dashboard，检查左侧菜单：

```
Project
├── Compute
├── Volumes  
├── Network
├── Orchestration  ← Heat 面板
│   ├── Stacks
│   ├── Resource Types
│   └── Template Versions
└── ...
```

### 3. 检查 Python 包

```bash
# 检查 heat-dashboard 是否安装
pip list | grep heat
# 或
python -c "import heat_dashboard; print(heat_dashboard.__version__)"
```

## 🐛 故障排查

### 问题 1: 没有 Orchestration 面板

**可能原因**：
1. Heat 服务未部署
2. Heat UI 未安装（Train+ 版本）
3. Apache 未重启
4. 浏览器缓存

**解决方法**：
```bash
# 1. 检查 Heat 服务
openstack orchestration service list

# 2. 安装 Heat UI（如果需要）
yum install -y openstack-heat-ui

# 3. 重启 Apache
systemctl restart httpd

# 4. 清除浏览器缓存或使用无痕模式
```

### 问题 2: openstack-heat-ui 安装失败

**Queens/Rocky/Stein 版本**：
```
错误: No package openstack-heat-ui available
原因: 这些版本 Heat UI 已内置，不需要此包
影响: 无，Heat 面板仍然可用
解决: 无需处理，这是正常的
```

**Train+ 版本**：
```
错误: No package openstack-heat-ui available
原因: YUM 仓库配置问题
解决:
  # 检查仓库
  yum repolist | grep openstack
  
  # 重新配置仓库
  yum install centos-release-openstack-train
```

### 问题 3: Heat 面板显示错误

**症状**: 面板存在但无法使用

**检查**：
```bash
# 1. 检查 Heat API
curl http://localhost:8004/
# 应该返回 Heat API 信息

# 2. 检查 Horizon 配置
grep orchestration /etc/openstack-dashboard/local_settings
# 应该包含:
# OPENSTACK_API_VERSIONS = { ..., "orchestration": 1, ... }

# 3. 检查 Apache 日志
tail -f /var/log/httpd/horizon_error.log
```

## 📝 最佳实践

### 1. 部署前检查

```bash
# 检查 inventory 中是否有 heat 组
ansible-inventory -i inventory/hosts.ha --list | grep -A 5 "heat"
```

### 2. 部署后验证

```bash
# 检查 Heat UI 安装状态
ansible horizon -i inventory/hosts.ha -m shell \
  -a "rpm -qa | grep heat-ui || echo 'Not installed (may be built-in)'"

# 检查 Apache 状态
ansible horizon -i inventory/hosts.ha -m systemd \
  -a "name=httpd state=started"
```

### 3. 版本兼容性

```bash
# 查看当前 OpenStack 版本
cat /etc/openstack-release
# 或
rpm -qa | grep openstack-dashboard
```

## 🔗 相关文档

- [Horizon 添加 Heat 支持](../../docs/Horizon添加Heat支持.md)
- [Horizon 智能服务检测](../../docs/Horizon智能服务检测说明.md)
- [Heat 部署完成总结](../../docs/Heat部署完成总结.md)

---

**版本**: 2.1  
**更新日期**: 2025-10-28  
**状态**: ✅ 已优化 - 自动检测并安装
