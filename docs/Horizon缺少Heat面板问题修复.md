# Horizon 缺少 Heat 面板问题修复

## 问题现象

使用当前剧本部署的 Horizon 没有 Heat (Orchestration) 编排面板。

## 根本原因

### ❌ 缺失的配置

1. **缺少 Heat UI 软件包**
   - Train 及以上版本需要单独安装 `openstack-heat-ui`
   - 原 role 中未包含此软件包

2. **未启用 Heat Dashboard**
   - `local_settings.j2` 中缺少 `HORIZON_CONFIG['dashboards']` 配置
   - 导致 Horizon 不加载 Heat 面板

3. **缺少 API 版本配置**
   - `OPENSTACK_API_VERSIONS` 中缺少 `orchestration: 1`
   - Horizon 无法正确调用 Heat API

4. **未重启服务**
   - 安装 Heat UI 后需要重启 Apache
   - 原 role 缺少此步骤

## 快速修复指南

### 方法一：使用新 Role 重新部署（推荐）⭐

已修复的 `roles/horizon` 包含所有必要配置：

```bash
# 简单模式
ansible-playbook playbooks/deployment/site.yml --tags horizon

# 高可用模式
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon
```

**自动完成**：
- ✅ 安装 openstack-heat-ui
- ✅ 更新配置启用 Heat
- ✅ 创建 policy 文件
- ✅ 重启 Apache

### 方法二：手动修复现有环境

#### 步骤 1: 安装 Heat UI

```bash
# SSH 到 controller 节点
ssh root@controller01

# 安装 Heat Dashboard 插件
yum install -y openstack-heat-ui
```

#### 步骤 2: 修改配置文件

编辑 `/etc/openstack-dashboard/local_settings`：

```bash
vi /etc/openstack-dashboard/local_settings
```

在 `SECRET_KEY` 行后添加：

```python
# Enable Heat dashboard
HORIZON_CONFIG['dashboards'] = ('project', 'admin', 'settings',)
HORIZON_CONFIG['default_dashboard'] = 'project'
```

找到 `OPENSTACK_API_VERSIONS` 部分，添加：

```python
OPENSTACK_API_VERSIONS = {
    "identity": 3,
    "image": 2,
    "volume": 3,
    "orchestration": 1,  # 添加这一行
}
```

#### 步骤 3: 创建 Policy 文件

```bash
echo '{}' > /etc/openstack-dashboard/heat_policy.json
chown root:apache /etc/openstack-dashboard/heat_policy.json
chmod 644 /etc/openstack-dashboard/heat_policy.json
```

#### 步骤 4: 重启 Apache

```bash
systemctl restart httpd
systemctl status httpd
```

### 方法三：Ansible 批量修复

适用于高可用模式多个控制节点：

```bash
# 1. 安装 Heat UI
ansible controller -i inventory/hosts.ha -m yum -a "name=openstack-heat-ui state=present"

# 2. 重新部署 Horizon role
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon

# 3. 重启 Apache
ansible controller -i inventory/hosts.ha -m systemd -a "name=httpd state=restarted"
```

## 验证修复

### 1. 清除浏览器缓存

修复后必须清除浏览器缓存或使用无痕模式。

### 2. 登录 Horizon

```
URL: http://<api_endpoint>/dashboard
用户: admin
密码: <keystone_admin_password>
域: Default
```

### 3. 检查 Heat 面板

在左侧导航栏中应该看到：

```
Project
├── Compute
├── Volumes
├── Network
├── Orchestration  ← 新增的 Heat 面板
│   ├── Stacks
│   ├── Resource Types
│   └── Template Versions
└── ...
```

### 4. 测试创建 Stack

进入 `Project > Orchestration > Stacks`，点击 `Launch Stack`，应该能够：
- 选择模板来源
- 上传 HOT 模板
- 填写参数
- 创建 Stack

## 故障排查

### 问题 1: 安装后仍无 Heat 面板

**检查项**：

```bash
# 1. 确认 Heat UI 包已安装
rpm -qa | grep heat-ui

# 2. 检查配置文件
grep "orchestration" /etc/openstack-dashboard/local_settings

# 3. 检查 Apache 状态
systemctl status httpd

# 4. 查看错误日志
tail -f /var/log/httpd/horizon_error.log
```

**解决方案**：
- 重新安装 heat-ui 包
- 检查配置文件语法
- 重启 Apache
- 清除浏览器缓存

### 问题 2: Heat 服务未部署

Heat 面板需要 Heat 服务支持：

```bash
# 检查 Heat 服务
source /root/admin-openrc
openstack orchestration service list

# 如果为空，需要先部署 Heat
ansible-playbook playbooks/deployment/site.yml --tags heat
```

### 问题 3: Policy 文件权限错误

```bash
# 检查权限
ls -l /etc/openstack-dashboard/heat_policy.json

# 应该显示: -rw-r--r--. 1 root apache

# 修正权限
chown root:apache /etc/openstack-dashboard/heat_policy.json
chmod 644 /etc/openstack-dashboard/heat_policy.json
restorecon -v /etc/openstack-dashboard/heat_policy.json
```

### 问题 4: SELinux 阻止

```bash
# 检查 SELinux 拒绝
ausearch -m avc -ts recent | grep horizon

# 临时禁用（测试用）
setenforce 0

# 永久禁用（不推荐）
sed -i 's/SELINUX=enforcing/SELINUX=disabled/' /etc/selinux/config
```

## 版本兼容性

### Queens / Rocky / Stein

这些版本中 Heat Dashboard 已内置在 `openstack-dashboard` 包中，只需：
1. 更新配置文件
2. 重启 Apache

```bash
# 无需安装额外包
# 直接修改配置即可
```

### Train / Ussuri / Victoria / Wallaby

需要单独安装 `openstack-heat-ui` 包：

```bash
yum install -y openstack-heat-ui
```

## 预防措施

### 新部署环境

使用修复后的 role 进行部署，自动包含 Heat 支持：

```bash
# 确保使用最新的 roles/horizon
git pull origin main

# 部署时会自动配置 Heat
ansible-playbook playbooks/deployment/site.yml
```

### 已部署环境

定期检查 Horizon 配置：

```bash
# 检查 Heat UI 包
ansible controller -m shell -a "rpm -qa | grep heat-ui"

# 检查配置
ansible controller -m shell -a "grep orchestration /etc/openstack-dashboard/local_settings"
```

## 相关文档

- **详细配置说明**: `docs/Horizon添加Heat支持.md`
- **Heat 部署指南**: `docs/Heat部署完成总结.md`
- **Heat 使用指南**: `docs/Heat使用指南.md`

## 总结

### 修复前 ❌

```
Horizon (无 Heat 面板)
├── 缺少 openstack-heat-ui 包
├── 配置未启用 Heat
├── 缺少 API 版本配置
└── 未重启 Apache
```

### 修复后 ✅

```
Horizon (完整 Heat 支持)
├── ✅ openstack-heat-ui 已安装
├── ✅ HORIZON_CONFIG 已配置
├── ✅ API 版本已添加
├── ✅ Policy 文件已创建
└── ✅ Apache 已重启
```

---

**修复日期**: 2025-10-28  
**适用版本**: ansible-openstack v2.1+  
**状态**: ✅ 已修复
