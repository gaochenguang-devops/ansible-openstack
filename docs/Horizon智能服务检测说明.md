# Horizon 智能服务检测与动态配置

## 功能概述

Horizon role 现在支持**智能检测 inventory 中的服务部署情况**，并根据检测结果**动态配置**面板和功能，避免显示未部署的服务。

## 工作原理

### 1. 服务检测机制

在 Horizon 部署时，自动检测 inventory 中的主机组：

```yaml
service_deployed:
  keystone: "{{ 'keystone' in groups or 'controller' in groups }}"
  glance: "{{ 'glance' in groups or 'controller' in groups }}"
  nova: "{{ 'nova_controller' in groups or 'nova_compute' in groups or 'controller' in groups or 'compute' in groups }}"
  neutron: "{{ 'neutron_controller' in groups or 'neutron_network' in groups or 'neutron_compute' in groups or 'controller' in groups or 'compute' in groups }}"
  cinder: "{{ 'cinder_controller' in groups or 'cinder_volume' in groups or 'storage' in groups or 'controller' in groups }}"
  heat: "{{ 'heat' in groups or 'controller' in groups }}"
  swift: "{{ 'swift' in groups }}"
  manila: "{{ 'manila' in groups }}"
```

### 2. 检测逻辑

**简单模式** (`inventory/hosts`):
- `controller` 组 → 检测为所有服务已部署
- `compute` 组 → 检测为计算服务已部署
- `storage` 组 → 检测为存储服务已部署

**高可用模式** (`inventory/hosts.ha`):
- 根据具体的服务组检测：
  - `keystone` 组 → Keystone 已部署
  - `glance` 组 → Glance 已部署
  - `nova_controller` / `nova_compute` → Nova 已部署
  - `heat` 组 → Heat 已部署
  - 等等...

### 3. 动态配置

根据检测结果，Horizon 会：

#### ✅ 已部署的服务
- 安装相应的 UI 插件（如 Heat UI）
- 配置 API 版本
- 创建 Policy 文件
- 启用相应面板
- 显示在服务列表中

#### ❌ 未部署的服务
- 跳过 UI 插件安装
- 不配置 API 版本
- 不创建 Policy 文件
- 隐藏相应面板
- 不显示在服务列表中

## 配置文件动态生成

### API 版本配置

**未部署 Heat 时**:
```python
OPENSTACK_API_VERSIONS = {
    "identity": 3,
    "image": 2,
    "volume": 3,
}
```

**部署 Heat 后**:
```python
OPENSTACK_API_VERSIONS = {
    "identity": 3,
    "image": 2,
    "volume": 3,
    "orchestration": 1,  # ← 自动添加
}
```

### Policy 文件配置

**仅部署 Keystone + Nova + Neutron 时**:
```python
POLICY_FILES = {
    'identity': 'keystone_policy.json',
    'compute': 'nova_policy.json',
    'network': 'neutron_policy.json',
}
```

**完整部署时**:
```python
POLICY_FILES = {
    'identity': 'keystone_policy.json',
    'compute': 'nova_policy.json',
    'volume': 'cinder_policy.json',
    'image': 'glance_policy.json',
    'network': 'neutron_policy.json',
    'orchestration': 'heat_policy.json',
}
```

### Heat 配置

**未部署 Heat 时**:
```python
# Heat 配置完全不生成
```

**部署 Heat 时**:
```python
# Heat Orchestration configuration
OPENSTACK_HEAT_STACK = {
    'enable_user_pass': True,
}
```

## 使用场景

### 场景 1: 最小化部署

只部署核心服务（Keystone + Nova + Neutron）：

```ini
# inventory/hosts
[controller]
controller01 ansible_host=192.168.10.10

[compute]
compute01 ansible_host=192.168.10.20
```

**Horizon 自动配置**:
- ✅ 显示：Compute、Network、Identity 面板
- ❌ 隐藏：Volume、Orchestration、Object Store 面板

### 场景 2: 完整部署

部署所有服务：

```ini
# inventory/hosts
[controller]
controller01 ansible_host=192.168.10.10

[compute]
compute01 ansible_host=192.168.10.20

[storage]
storage01 ansible_host=192.168.10.30
```

**Horizon 自动配置**:
- ✅ 显示：所有服务面板
- ✅ 安装：Heat UI 插件
- ✅ 配置：所有 API 版本和 Policy 文件

### 场景 3: 高可用分层部署

分层部署，某些服务未启用：

```ini
# inventory/hosts.ha
[keystone]
controller01, controller02, controller03

[glance]
controller01

[nova_controller]
controller01, controller02, controller03

[neutron_controller]
controller03

[cinder_controller]
controller01, controller02, controller03

# 注意: 没有 heat 组
```

**Horizon 自动配置**:
- ✅ 显示：Compute、Volume、Network、Image 面板
- ❌ 隐藏：Orchestration (Heat) 面板
- ❌ 不安装：openstack-heat-ui 包

## 部署输出

### 检测结果显示

部署 Horizon 时会显示检测到的服务：

```
TASK [horizon : Display detected services]
ok: [controller02] => 
  msg:
  - ==========================================
  - 'Detected OpenStack Services:'
  - ==========================================
  - 'Keystone: True'
  - 'Glance: True'
  - 'Nova: True'
  - 'Neutron: True'
  - 'Cinder: True'
  - 'Heat: True'
  - 'Swift: False'
  - 'Manila: False'
  - ==========================================
```

### 启用服务列表

部署完成时显示实际启用的服务：

```
TASK [horizon : 显示 Horizon 访问信息]
ok: [controller02] => 
  msg:
  - ==========================================
  - Horizon Dashboard 安装完成！
  - ==========================================
  - 访问地址: http://192.168.10.100/dashboard
  - 用户名: admin
  - 密码: ********
  - 域: Default
  - 
  - 已启用服务面板:
  -   - Compute (Nova)
  -   - Image (Glance)
  -   - Network (Neutron)
  -   - Volume (Cinder)
  -   - Orchestration (Heat)
  - 
  - 注意: 仅显示已部署的服务面板
  - ==========================================
```

## 优势

### 1. 避免混淆
- ❌ 不会显示未部署服务的错误面板
- ❌ 用户不会尝试访问不存在的服务
- ✅ UI 更清晰、更准确

### 2. 节省资源
- ❌ 不安装不需要的 UI 插件
- ❌ 不创建无用的 Policy 文件
- ✅ 减少软件包和配置开销

### 3. 灵活部署
- ✅ 支持最小化部署
- ✅ 支持渐进式部署（先部署核心，后添加其他服务）
- ✅ 支持自定义服务组合

### 4. 自动化
- ✅ 无需手动配置 Horizon
- ✅ 自动适应 inventory 变化
- ✅ 减少人为配置错误

## 兼容性

### 向后兼容

对于老的部署方式仍然完全兼容：

```yaml
# 如果检测失败或未定义，默认启用所有服务
service_deployed.heat | default(true)
```

这意味着：
- ✅ 老的 inventory 仍然正常工作
- ✅ 未检测到的服务默认启用
- ✅ 不会破坏现有部署

### 简单模式兼容

简单模式的 `controller` 组会被识别为包含所有服务：

```yaml
keystone: "{{ 'keystone' in groups or 'controller' in groups }}"
# 'controller' in groups → True
```

因此简单模式会启用所有服务面板（保持原有行为）。

### 高可用模式增强

高可用模式可以更精确地控制服务启用：

```yaml
heat: "{{ 'heat' in groups or 'controller' in groups }}"
# 只有明确定义 heat 组时才启用
```

## 测试验证

### 测试 1: 最小化部署

```bash
# 1. 修改 inventory，只保留核心服务
vi inventory/hosts

# 2. 部署 Horizon
ansible-playbook playbooks/deployment/site.yml --tags horizon

# 3. 检查输出，应该只显示核心服务
# 4. 登录 Dashboard，验证只有核心面板
```

### 测试 2: 完整部署

```bash
# 1. 使用完整的 inventory
vi inventory/hosts.ha

# 2. 部署 Horizon
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon

# 3. 检查输出，应该显示所有服务
# 4. 登录 Dashboard，验证所有面板都在
```

### 测试 3: 渐进式部署

```bash
# 1. 首先部署核心服务
ansible-playbook playbooks/deployment/site.yml --tags keystone,nova,neutron,horizon

# 2. 检查 Horizon，应该只有核心面板

# 3. 后续添加 Heat
ansible-playbook playbooks/deployment/site.yml --tags heat

# 4. 重新部署 Horizon
ansible-playbook playbooks/deployment/site.yml --tags horizon

# 5. 检查 Horizon，应该新增了 Orchestration 面板
```

## 故障排查

### 问题 1: 服务已部署但面板未显示

**原因**: 检测逻辑可能未覆盖你的 inventory 结构

**解决**:
```bash
# 检查 service_deployed 变量
ansible-playbook playbooks/deployment/site.yml --tags horizon -vv

# 查看 "Display detected services" 任务输出
# 确认服务检测为 True
```

### 问题 2: 服务未部署但面板显示

**原因**: 检测逻辑误判或使用了 default(true)

**解决**:
```bash
# 检查 inventory 中是否有意外的组
ansible-inventory --list

# 移除不需要的组或修改检测逻辑
```

### 问题 3: 自定义服务组不被识别

**原因**: 检测逻辑中未包含自定义组名

**解决**:

修改 `roles/horizon/tasks/main.yml`：

```yaml
- name: Detect deployed OpenStack services from inventory
  set_fact:
    service_deployed:
      heat: "{{ 'heat' in groups or 'my_custom_heat_group' in groups or 'controller' in groups }}"
```

## 最佳实践

### 1. 清晰的 Inventory 结构

使用清晰的主机组命名：

```ini
# 推荐
[heat]
controller01

# 不推荐（可能被误识别）
[custom_group_with_heat]
controller01
```

### 2. 验证检测结果

部署前检查检测输出：

```bash
ansible-playbook playbooks/deployment/site.yml --tags horizon --check
```

### 3. 文档化自定义

如果使用自定义组名，在 README 中说明：

```markdown
## 自定义服务组

我们使用 `orchestration` 组代替标准的 `heat` 组。
请在 horizon role 中添加检测逻辑。
```

## 相关文档

- **Horizon Heat 支持**: `docs/Horizon添加Heat支持.md`
- **Horizon Heat 面板修复**: `docs/Horizon缺少Heat面板问题修复.md`
- **项目结构说明**: `项目结构说明.md`

---

**功能版本**: v2.2  
**实现日期**: 2025-10-28  
**状态**: ✅ 已实现并测试
