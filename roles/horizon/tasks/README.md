# Horizon Tasks 文件结构说明

## 文件组织

为了提高代码的可维护性和可读性，Horizon role 的任务已经按功能模块拆分为多个文件：

```
tasks/
├── main.yml          # 主任务文件（入口）- 104 行
├── apache.yml        # Apache 配置
├── policy.yml        # Policy 文件管理
├── heat.yml          # Heat Dashboard 插件
├── fwaas.yml         # FWaaS Dashboard 插件
├── lbaas.yml         # LBaaS Dashboard 插件
├── cleanup.yml       # 清理任务
└── README.md         # 本说明文档
```

## 文件说明

### main.yml
**主任务文件（入口点）**，简洁的 8 步工作流程：

1. **Detect deployed services** - 检测已部署的服务
2. **Install Horizon core** - 安装 Horizon 核心包
3. **Install plugins** - 引入插件安装任务
4. **Configure Horizon** - 配置 Horizon 设置
5. **Configure Apache** - 引入 Apache 配置
6. **Setup Policy files** - 引入 Policy 文件管理
7. **Restart Apache** - 根据变更重启服务
8. **Display information** - 显示部署信息

**设计理念**：
- 清晰的步骤注释
- 每个步骤职责单一
- 复杂逻辑委托给子文件
- 易于理解和维护

### apache.yml
**Apache Web 服务器配置**

**功能**:
- 配置 ServerName
- 配置监听地址（避免与 HAProxy 冲突）
- 部署 Horizon 虚拟主机配置
- 启动并启用 Apache 服务
- 创建必要的目录和权限

**包含任务**:
1. 配置 Apache ServerName
2. 配置 Apache 监听地址
3. 配置 Horizon 虚拟主机
4. 启动 Apache 服务
5. 创建 Horizon 会话目录
6. 设置 /tmp 目录权限

### policy.yml
**OpenStack 服务 Policy 文件管理**

**功能**:
- 创建 Policy 文件目录
- 检测已部署的服务
- 复制服务的 Policy 文件到 Horizon
- 创建默认的空 Policy 文件

**包含任务**:
1. 创建 Policy 文件目录
2. 构建已部署服务列表
3. 检查服务 Policy 文件
4. 复制 Policy 文件
5. 创建默认 Policy 文件

**支持的服务**:
- Keystone (Identity)
- Glance (Image)
- Nova (Compute)
- Neutron (Network)
- Cinder (Volume)
- Heat (Orchestration)
- Swift (Object Store)

### heat.yml
**Heat Dashboard 插件安装任务**

**功能**:
- 安装 `openstack-heat-ui` 包
- 显示安装状态

**触发条件**:
```yaml
when: service_deployed.heat | default(false)
```

**包含任务**:
1. 安装 Heat Dashboard 插件（YUM）
2. 显示安装结果

### fwaas.yml
**FWaaS Dashboard 插件安装任务**

**功能**:
- 安装 FWaaS Dashboard（YUM 或 PIP3）
- 配置版本映射
- 收集静态文件

**触发条件**:
```yaml
when: neutron_enable_fwaas | default(false)
```

**包含任务**:
1. 检查面板文件是否存在
2. 尝试 YUM 安装
3. 安装 pip3（如果需要）
4. 设置版本映射
5. PIP3 安装（如果 YUM 失败）
6. 收集静态文件
7. 显示配置结果

**版本映射**:
- Queens: 1.0.0
- Rocky: 1.0.0
- Stein: 2.0.0
- Train: 3.0.0

### lbaas.yml
**LBaaS Dashboard - 已废弃**

⚠️ **重要变更**: LBaaS v2 在 Stein 版本中已完全废弃，本文件已不再安装 LBaaS Dashboard。

**功能**:
- 显示 LBaaS 废弃通知
- 提供 Octavia 迁移指引

**触发条件**:
```yaml
when: neutron_enable_lbaas | default(false)
```

**替代方案 - Octavia Dashboard**:

如需在 Horizon 中使用负载均衡功能，请：

1. **部署 Octavia 服务**
   ```bash
   # 部署 Octavia 控制平面
   ansible-playbook -i inventory octavia.yml
   ```

2. **安装 Octavia Dashboard**
   ```bash
   yum install openstack-octavia-ui
   systemctl restart httpd
   ```

3. **访问 Horizon**
   - 登录 Horizon Dashboard
   - 在 Project → Network → Load Balancers 中使用

**版本说明**:
- **Queens/Rocky**: LBaaS 可用但已标记废弃
- **Stein**: LBaaS 已完全迁移到 Octavia
- **Train+**: 仅支持 Octavia

**参考文档**:
- [Octavia 官方文档](https://docs.openstack.org/octavia/stein/)
- [Octavia Dashboard](https://docs.openstack.org/octavia-dashboard/stein/)

## 任务执行流程

```
main.yml (入口)
    │
    ├─> Step 1: Detect deployed services
    │   └─> 检测 inventory 中的服务
    │
    ├─> Step 2: Install Horizon core
    │   └─> yum install openstack-dashboard
    │
    ├─> Step 3: Install plugins
    │   ├─> include_tasks: heat.yml (条件: Heat 已部署)
    │   ├─> include_tasks: fwaas.yml (条件: FWaaS 启用)
    │   └─> include_tasks: lbaas.yml (条件: LBaaS 启用)
    │
    ├─> Step 4: Configure Horizon
    │   └─> 部署 local_settings.j2
    │
    ├─> Step 5: Configure Apache
    │   └─> include_tasks: apache.yml
    │       ├─> ServerName 配置
    │       ├─> Listen 地址配置
    │       ├─> VirtualHost 配置
    │       ├─> 启动 Apache
    │       └─> 创建目录
    │
    ├─> Step 6: Setup Policy files
    │   └─> include_tasks: policy.yml
    │       ├─> 创建目录
    │       ├─> 检测服务
    │       ├─> 复制 Policy 文件
    │       └─> 创建默认文件
    │
    ├─> Step 7: Restart Apache
    │   └─> (如果插件有变更)
    │
    └─> Step 8: Display information
        └─> 显示访问 URL 和已启用服务
```

## 变量作用域

使用 `include_tasks` 引入的任务文件与主任务文件**共享变量作用域**，这意味着：

✅ **可以访问的变量**:
- `service_deployed.*`
- `neutron_enable_fwaas`
- `neutron_enable_lbaas`
- `openstack_release`
- 所有在 main.yml 中定义的变量

✅ **可以注册的变量**:
- `heat_ui_install`
- `fwaas_ui_install_yum`
- `fwaas_ui_install_pip`
- `lbaas_ui_install_yum`
- `lbaas_ui_install_pip`

这些注册的变量在 main.yml 的后续任务中仍然可用（例如用于 Apache 重启条件判断）。

## 修改指南

### 添加新的 Dashboard 插件

1. **创建新的任务文件**
   ```bash
   touch roles/horizon/tasks/new_plugin.yml
   ```

2. **编写插件安装任务**
   ```yaml
   ---
   # New Plugin Dashboard Installation
   
   - name: Install New Plugin Dashboard
     yum:
       name:
         - openstack-new-plugin-ui
       state: present
     when: enable_new_plugin | default(false)
     register: new_plugin_install
   ```

3. **在 main.yml 中引入**
   ```yaml
   # New Plugin Dashboard
   - name: Install New Plugin Dashboard
     include_tasks: new_plugin.yml
     when: enable_new_plugin | default(false)
   ```

4. **更新 Apache 重启条件**（如果需要）
   ```yaml
   - name: 重启 Apache 以加载服务面板
     systemd:
       name: httpd
       state: restarted
     when: >
       ... existing conditions ...
       or
       (enable_new_plugin | bool and new_plugin_install is defined and new_plugin_install.changed)
   ```

### 修改现有插件

直接编辑对应的任务文件：
- Heat → `heat.yml`
- FWaaS → `fwaas.yml`
- LBaaS → `lbaas.yml`

不需要修改 main.yml，除非：
- 更改触发条件
- 添加/删除变量依赖
- 修改重启逻辑

## 简化对比

### 代码行数对比

| 文件 | 简化前 | 简化后 | 减少 |
|------|--------|--------|------|
| **main.yml** | 345 行 | 104 行 | **-70%** |
| **总计** | 345 行 | 104 + 7 个子文件 | 模块化 |

### 文件结构对比

**简化前**:
```
tasks/
└── main.yml (345 行) - 所有逻辑都在一个文件
```

**简化后**:
```
tasks/
├── main.yml (104 行) - 清晰的 8 步流程
├── apache.yml - Apache 配置
├── policy.yml - Policy 管理
├── heat.yml - Heat 插件
├── fwaas.yml - FWaaS 插件
└── lbaas.yml - LBaaS 插件
```

## 优势

### 1. **可读性大幅提升**
- ✅ main.yml 从 345 行简化到 104 行
- ✅ 清晰的 8 步工作流程
- ✅ 每个步骤都有注释说明
- ✅ 易于理解整体逻辑

### 2. **职责分离**
- ✅ 每个文件职责单一
- ✅ Apache 配置独立管理
- ✅ Policy 文件独立管理
- ✅ 插件安装独立管理

### 3. **更易维护**
- ✅ 修改某个功能不影响其他部分
- ✅ 减少合并冲突
- ✅ 方便代码审查
- ✅ 易于定位问题

### 4. **更好的复用性**
- ✅ 可以单独测试某个模块
- ✅ 可以在其他 role 中复用
- ✅ 便于创建模板
- ✅ 支持按需引入

### 5. **更灵活的控制**
- ✅ 可以通过标签单独运行
- ✅ 可以根据条件跳过整个模块
- ✅ 更精确的错误处理
- ✅ 易于扩展新功能

## 测试建议

### 测试单个插件

```bash
# 仅安装 Heat Dashboard
ansible-playbook -i inventory site.yml \
  --tags horizon \
  -e "service_deployed={'heat': true}"

# 仅安装 FWaaS Dashboard
ansible-playbook -i inventory site.yml \
  --tags horizon \
  -e "neutron_enable_fwaas=true"

# 仅安装 LBaaS Dashboard
ansible-playbook -i inventory site.yml \
  --tags horizon \
  -e "neutron_enable_lbaas=true"
```

### 测试所有插件

```bash
ansible-playbook -i inventory site.yml --tags horizon
```

## 常见问题

### Q: 为什么不使用 import_tasks？

**A**: `include_tasks` 是动态的，在运行时评估 `when` 条件；而 `import_tasks` 是静态的，在解析时就确定。使用 `include_tasks` 可以：
- 根据运行时条件决定是否执行
- 避免不必要的任务加载
- 更好的性能

### Q: 插件任务文件中的变量会冲突吗？

**A**: 不会。每个文件中注册的变量名都是唯一的：
- Heat: `heat_ui_install`
- FWaaS: `fwaas_ui_install_yum`, `fwaas_ui_install_pip`
- LBaaS: `lbaas_ui_install_yum`, `lbaas_ui_install_pip`

### Q: 如何调试某个插件的安装？

**A**: 使用 Ansible 的 verbose 模式：
```bash
ansible-playbook -i inventory site.yml --tags horizon -vvv
```

查看特定任务的输出：
```bash
# 查看 FWaaS 安装日志
ansible-playbook -i inventory site.yml --tags horizon -vvv | grep -A 20 "FWaaS"
```

## 参考资料

- [Ansible include_tasks 文档](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/include_tasks_module.html)
- [Ansible 最佳实践 - Role 组织](https://docs.ansible.com/ansible/latest/user_guide/playbooks_best_practices.html)
- [OpenStack Horizon 插件开发指南](https://docs.openstack.org/horizon/latest/contributor/topics/plugin.html)

## 版本历史

| 版本 | 日期 | 说明 |
|------|------|------|
| 2.0 | 2025-10-30 | 拆分为模块化文件结构 |
| 1.0 | - | 原始单文件版本 |
