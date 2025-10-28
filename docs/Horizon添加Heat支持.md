# Horizon 添加 Heat 支持说明

## 📋 问题描述

**现象**: 使用当前剧本部署的 Horizon 没有 Heat (Orchestration) 面板

**原因分析**:
1. ❌ 缺少 `openstack-heat-ui` 软件包（Train+ 版本需要）
   - Queens/Rocky/Stein: Heat UI 已内置在 openstack-dashboard 中
   - Train/Ussuri/Victoria/Wallaby: 需要单独安装 openstack-heat-ui
2. ❌ 配置文件中未明确启用 Heat dashboard
3. ❌ 缺少 Heat Orchestration API 版本配置
4. ❌ 部署后未重启 Apache 加载 Heat 插件
5. ❌ 未检测 Heat 服务是否实际部署

## 📋 修改内容

为 Horizon Dashboard 添加了完整的 Heat (编排服务) 支持，使用户可以通过 Web 界面管理 Heat Stack。

---

## ✅ 已修改的文件

### 1. Horizon 配置文件

**文件**: `roles/horizon/templates/local_settings.j2`

#### 1. 启用 Heat Dashboard

```python
# Enable Heat dashboard
HORIZON_CONFIG['dashboards'] = ('project', 'admin', 'settings',)
HORIZON_CONFIG['default_dashboard'] = 'project'
```

**说明**: 明确启用所有 dashboard，包括 Heat 编排面板

#### 2. 添加 Heat API 版本

```python
OPENSTACK_API_VERSIONS = {
    "identity": 3,
    "image": 2,
    "volume": 3,
    "orchestration": 1,  # ← 新增 Heat API 版本
}
```

**说明**: 指定 Heat Orchestration API 版本为 1

#### 3. 添加 Heat 配置参数

```python
# Heat Orchestration configuration
OPENSTACK_HEAT_STACK = {
    'enable_user_pass': True,
}
```

**说明**:
- `enable_user_pass`: 允许在创建 Stack 时使用用户名密码认证

#### 4. 添加 Heat Policy 文件

```python
POLICY_FILES = {
    'identity': 'keystone_policy.json',
    'compute': 'nova_policy.json',
    'volume': 'cinder_policy.json',
    'image': 'glance_policy.json',
    'network': 'neutron_policy.json',
    'orchestration': 'heat_policy.json',  # ← 新增
}
```

---

### 2. Horizon 任务文件

**文件**: `roles/horizon/tasks/main.yml`

#### 安装 Heat Dashboard 插件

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

**说明**: 
- **自动检测**: 基于 inventory 中的 Heat 服务检测结果
- **版本兼容**: 
  - Queens/Rocky/Stein: Heat UI 已内置，安装可能失败（正常）
  - Train+: 必须单独安装 openstack-heat-ui
- **错误忽略**: 使用 `ignore_errors: yes` 避免内置版本失败

#### 检查 Heat Policy 文件

```yaml
- name: 检查服务 Policy 文件是否存在
  stat:
    path: "/etc/{{ item }}/policy.json"
  register: service_policy_files
  loop:
    - keystone
    - nova
    - cinder
    - glance
    - neutron
    - heat  # ← 新增
```

#### 创建 Heat Policy 文件

```yaml
- name: 创建默认空 Policy 文件
  copy:
    content: "{}"
    dest: "/etc/openstack-dashboard/{{ item }}_policy.json"
    owner: root
    group: apache
    mode: '0644'
    force: no
  loop:
    - keystone
    - nova
    - cinder
    - glance
    - neutron
    - heat  # ← 新增
```

#### 重启 Apache 加载 Heat Dashboard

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

**说明**: 
- **智能重启**: 只在实际安装了 Heat UI 时重启
- **避免不必要重启**: 内置版本或安装失败时不重启
- **条件判断**: 基于 `heat_ui_install.changed` 状态

---

## 🎯 功能说明

### Horizon 中的 Heat 功能

启用 Heat 后，Horizon Dashboard 将显示 **"Orchestration（编排）"** 面板，包括：

#### 1. Stack 管理
- **创建 Stack**: 上传 HOT 模板创建资源栈
- **查看 Stack**: 查看所有 Stack 的状态
- **更新 Stack**: 更新现有 Stack
- **删除 Stack**: 删除不需要的 Stack

#### 2. Stack 详情
- **拓扑图**: 可视化显示资源关系
- **资源列表**: 查看 Stack 中的所有资源
- **事件日志**: 查看 Stack 的创建/更新事件
- **输出**: 查看 Stack 的输出参数

#### 3. 模板管理
- **上传模板**: 上传 HOT 或 CFN 模板
- **验证模板**: 检查模板语法
- **模板预览**: 查看模板内容

---

## 🚀 应用修复

### 方案一：重新部署 Horizon（推荐）

适用于新部署或完整重建：

```bash
# 简单模式
ansible-playbook playbooks/deployment/site.yml --tags horizon

# 高可用模式
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon
```

这将：
1. ✅ 安装 `openstack-heat-ui` 软件包
2. ✅ 更新 Horizon 配置文件（启用 Heat）
3. ✅ 创建 Heat policy 文件
4. ✅ 自动重启 Apache

### 方案二：手动修复（已部署环境）

适用于已经部署但缺少 Heat 面板的环境：

#### 1. 安装 Heat UI 插件

```bash
# 在 controller 节点上执行
yum install -y openstack-heat-ui
```

#### 2. 更新 Horizon 配置

编辑 `/etc/openstack-dashboard/local_settings`：

```python
# 在文件开头添加（SECRET_KEY 之后）
HORIZON_CONFIG['dashboards'] = ('project', 'admin', 'settings',)
HORIZON_CONFIG['default_dashboard'] = 'project'

# 在 OPENSTACK_API_VERSIONS 中添加
OPENSTACK_API_VERSIONS = {
    "identity": 3,
    "image": 2,
    "volume": 3,
    "orchestration": 1,  # 添加这一行
}
```

#### 3. 创建 Heat Policy 文件

```bash
echo '{}' > /etc/openstack-dashboard/heat_policy.json
chown root:apache /etc/openstack-dashboard/heat_policy.json
chmod 644 /etc/openstack-dashboard/heat_policy.json
```

#### 4. 重启 Apache

```bash
systemctl restart httpd
```

### 方案三：批量部署（多控制节点）

使用 Ansible 批量修复所有控制节点：

```bash
# 高可用模式
ansible controller -i inventory/hosts.ha -m systemd -a "name=httpd state=restarted"
```

---

## 🔍 验证 Heat 支持

### 1. 登录 Horizon

```
URL: http://<api_endpoint>/dashboard
用户名: admin
密码: <keystone_admin_password>
域: Default
```

### 2. 检查 Orchestration 面板

登录后，在左侧菜单中应该可以看到：

```
Project (项目)
├── Compute (计算)
├── Volumes (卷)
├── Network (网络)
├── Orchestration (编排) ← 新增的 Heat 面板
│   ├── Stacks (栈)
│   ├── Resource Types (资源类型)
│   └── Template Versions (模板版本)
└── Object Store (对象存储)
```

### 3. 创建测试 Stack

**通过 Horizon**:
1. 进入 `Project > Orchestration > Stacks`
2. 点击 `Launch Stack`
3. 选择模板来源（File、URL、Direct Input）
4. 上传或粘贴 HOT 模板
5. 填写 Stack 名称和参数
6. 点击 `Launch` 创建

**示例模板**:
```yaml
heat_template_version: 2018-08-31

description: Simple test stack

resources:
  test_server:
    type: OS::Nova::Server
    properties:
      flavor: m1.tiny
      image: cirros
      networks:
        - network: private

outputs:
  server_ip:
    description: IP address of the server
    value: { get_attr: [test_server, first_address] }
```

---

## 📊 Horizon Heat 配置选项

### 完整的配置示例

```python
# Heat Orchestration configuration
OPENSTACK_HEAT_STACK = {
    # 启用用户名密码认证
    'enable_user_pass': True,
    
    # 可选配置（默认值）
    # 'enable_insecure': False,
    # 'enable_ipv6': True,
}
```

### 配置说明

| 配置项 | 默认值 | 说明 |
|--------|--------|------|
| `enable_user_pass` | `True` | 允许使用用户名密码创建 Stack |
| `enable_insecure` | `False` | 是否允许不安全的 SSL 连接 |
| `enable_ipv6` | `True` | 是否支持 IPv6 |

---

## 🎨 Horizon 界面功能

### Stack 列表页面

显示所有 Stack 的信息：
- Stack 名称
- 状态（CREATE_COMPLETE, UPDATE_IN_PROGRESS 等）
- 创建时间
- 更新时间
- 操作按钮（查看、更新、删除）

### Stack 详情页面

#### 概览标签
- Stack 基本信息
- Stack 状态
- 创建/更新时间
- 模板描述

#### 拓扑图标签
- 可视化资源关系图
- 显示资源依赖
- 可交互的资源节点

#### 资源标签
- 资源列表
- 资源类型
- 资源状态
- 物理资源 ID

#### 事件标签
- Stack 事件历史
- 时间戳
- 资源状态变化
- 事件原因

#### 输出标签
- Stack 输出参数
- 参数描述
- 参数值

#### 模板标签
- 完整的 HOT 模板内容
- 语法高亮显示

---

## 🔧 Policy 文件说明

### Heat Policy 文件位置

```
/etc/openstack-dashboard/heat_policy.json
```

### 默认 Policy

部署时会创建一个空的 policy 文件 `{}`，表示使用 Heat 的默认策略。

### 自定义 Policy

如果需要自定义权限，可以修改 Heat policy 文件：

```json
{
    "stacks:create": "rule:admin_or_owner",
    "stacks:delete": "rule:admin_or_owner",
    "stacks:detail": "rule:admin_or_owner",
    "stacks:index": "rule:deny_stack_user",
    "stacks:list": "rule:deny_stack_user",
    "stacks:update": "rule:admin_or_owner"
}
```

**重启 Apache 生效**:
```bash
systemctl restart httpd
```

---

## 🌐 访问 Heat Dashboard

### 登录步骤

1. **访问 URL**
   ```
   http://<api_endpoint>/dashboard
   ```

2. **输入凭证**
   - 用户名: `admin`
   - 密码: 在 `inventory/group_vars/all.yml` 中配置
   - 域: `Default`

3. **导航到 Orchestration**
   ```
   Project → Orchestration → Stacks
   ```

4. **创建第一个 Stack**
   - 点击 `Launch Stack`
   - 选择模板
   - 配置参数
   - 启动

---

## ⚠️ 注意事项

### 1. Heat 服务必须已部署

确保 Heat 服务已经部署并运行：

```bash
# 检查 Heat 服务
openstack orchestration service list

# 应该显示:
# +----------+-------------+--------------------------------------+----------+
# | hostname | binary      | engine_id                            | status   |
# +----------+-------------+--------------------------------------+----------+
# | ...      | heat-engine | ...                                  | up       |
# +----------+-------------+--------------------------------------+----------+
```

### 2. 清除浏览器缓存

修改配置后，建议清除浏览器缓存或使用无痕模式访问。

### 3. 检查 Apache 日志

如果 Heat 面板没有显示，检查 Apache 日志：

```bash
tail -f /var/log/httpd/error_log
tail -f /var/log/httpd/horizon_error.log
```

### 4. SELinux 问题

如果启用了 SELinux，可能需要设置正确的上下文：

```bash
restorecon -Rv /etc/openstack-dashboard/
```

---

## 🐛 故障排查

### 问题1: Heat 面板不显示

**原因**: 
- Heat 服务未部署
- Apache 未重启
- 浏览器缓存

**解决**:
```bash
# 1. 检查 Heat 服务
openstack orchestration service list

# 2. 重启 Apache
systemctl restart httpd

# 3. 清除浏览器缓存
```

### 问题2: 创建 Stack 失败

**原因**:
- Heat policy 文件权限问题
- Heat 服务异常

**解决**:
```bash
# 检查 policy 文件
ls -l /etc/openstack-dashboard/heat_policy.json

# 检查 Heat 日志
tail -f /var/log/heat/heat-engine.log
```

### 问题3: 拓扑图不显示

**原因**:
- JavaScript 错误
- 浏览器不兼容

**解决**:
- 使用现代浏览器（Chrome, Firefox）
- 检查浏览器控制台错误
- 确保 JavaScript 已启用

---

## 📝 总结

通过以下修改，Horizon 现在完全支持 Heat：

| 修改项 | 文件 | 内容 |
|--------|------|------|
| **Heat 配置** | `local_settings.j2` | 添加 `OPENSTACK_HEAT_STACK` |
| **Policy 配置** | `local_settings.j2` | 添加 `orchestration: heat_policy.json` |
| **Policy 检查** | `main.yml` | 添加 `heat` 到检查列表 |
| **Policy 创建** | `main.yml` | 添加 `heat` 到创建列表 |

**部署后即可在 Horizon 中管理 Heat Stack！** 🎉

---

**修改日期**: 2024-10-27  
**影响组件**: Horizon  
**功能**: 添加 Heat (编排服务) 支持  
**状态**: ✅ 已完成
