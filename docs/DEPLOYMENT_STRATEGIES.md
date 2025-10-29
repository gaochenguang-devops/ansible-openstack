# OpenStack 部署策略指南

## 部署方式

### 1. 完整部署（推荐）

使用主部署剧本一次性部署所有组件：

```bash
# 简单模式
ansible-playbook -i inventory/hosts.simple playbooks/deployment/site.yml

# 高可用模式
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
```

**优点：**
- ✅ 无重复执行
- ✅ 自动处理依赖关系
- ✅ 部署顺序正确
- ✅ 一次完成

---

### 2. 分步骤部署（高级）

按层级分步骤部署，适用于：
- 大规模部署需要分阶段进行
- 需要在不同时间部署不同组件
- 故障恢复或扩容场景

#### ⚠️ 重要注意事项

**必须按以下顺序执行，且不能跳过：**

```bash
# 步骤 1: 部署基础设施（必须第一个）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml

# 步骤 2: 部署控制层（依赖步骤1）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml --skip-tags common

# 步骤 3: 部署计算层（依赖步骤2）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml --skip-tags common

# 步骤 4: 部署网络层（可选，依赖步骤2）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-network.yml --skip-tags common

# 步骤 5: 部署存储层（可选，依赖步骤2）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-storage.yml --skip-tags common

# 步骤 6: 部署对象存储层（可选，依赖步骤2）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-object-storage.yml --skip-tags common

# 步骤 7: 部署编排服务（可选，依赖步骤2）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-orchestration.yml --skip-tags common
```

**关键参数说明：**
- `--skip-tags common`：跳过 common role，避免重复执行
- 只有第一个剧本（deploy-infrastructure.yml）需要执行 common

---

### 3. 选择性部署

只部署特定组件（用于扩容或重新部署）：

```bash
# 只部署 Keystone
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags keystone

# 只部署 Nova
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags nova

# 只部署网络相关
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags network

# 只部署存储相关
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags storage
```

---

## 已知问题和冲突

### 问题 1: common role 重复执行

**现象：**
```
TASK [common : xxx] ****************************
changed: [controller01]
TASK [common : xxx] ****************************  # ← 重复执行
changed: [controller01]
```

**原因：**
- 每个分步骤剧本都包含 common role
- 节点分组可能重叠（简单模式下尤其明显）

**解决方法：**
```bash
# 只有第一个剧本需要 common
ansible-playbook ... deploy-infrastructure.yml

# 后续剧本都跳过 common
ansible-playbook ... deploy-control.yml --skip-tags common
ansible-playbook ... deploy-compute.yml --skip-tags common
```

---

### 问题 2: 依赖关系未检查

**依赖关系图：**

```
┌─────────────────────┐
│ Infrastructure      │  (MariaDB, RabbitMQ, Memcached)
└──────────┬──────────┘
           │ 必须先执行
           ↓
┌─────────────────────┐
│ Control Layer       │  (Keystone, Glance, Nova API, etc.)
└──────────┬──────────┘
           │ 必须先执行
      ┌──────────┼──────────┬──────────┬──────────┐
      ↓          ↓          ↓          ↓          ↓
┌──────────┐┌─────────┐┌─────────┐┌─────────┐┌─────────┐
│ Compute  ││ Network ││ Storage ││  Swift  ││  Heat   │
└──────────┘└─────────┘└─────────┘└─────────┘└─────────┘
   3a          3b         3c         3d         3e
```

**错误示例：**
```bash
# ❌ 错误：直接部署控制层（没有数据库）
ansible-playbook ... deploy-control.yml

# 结果：
# fatal: [controller01]: FAILED! => Unable to connect to MySQL
```

**正确示例：**
```bash
# ✅ 正确：先部署基础设施
ansible-playbook ... deploy-infrastructure.yml
# ✅ 然后部署控制层
ansible-playbook ... deploy-control.yml --skip-tags common
```

---

### 问题 3: 节点分组重叠

**简单模式示例：**

```ini
[mariadb]
controller02

[keystone]
controller02

[nova_compute]
controller02

[all_nodes:children]
control_nodes    # 包含 controller02
compute_nodes    # 包含 controller02
```

**问题：**
- controller02 属于多个分组
- 分步骤部署会在 controller02 上重复执行 common role

**解决方法：**
- 使用 `--skip-tags common` 跳过后续的 common 执行
- 或者使用完整部署（推荐）

---

## 部署模式选择指南

| 场景 | 推荐方式 | 命令 |
|------|---------|------|
| 首次部署 | 完整部署 | `site.yml` 或 `site-ha.yml` |
| 测试环境 | 完整部署 | `site.yml` |
| 生产环境 | 分步骤部署 | `deploy-*.yml` + `--skip-tags` |
| 扩容计算节点 | 选择性部署 | `--tags nova_compute` |
| 扩容存储节点 | 选择性部署 | `--tags cinder_volume` |
| 单组件重部署 | 选择性部署 | `--tags <component>` |
| 故障恢复 | 选择性部署 | `--tags <failed_component>` |

---

## 最佳实践

### 1. 首次部署

```bash
# 推荐：使用完整部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
```

### 2. 分阶段部署（生产环境）

```bash
# Day 1: 基础设施
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml

# Day 2: 控制层（注意添加 --skip-tags common）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml --skip-tags common

# Day 3: 计算层
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml --skip-tags common
```

### 3. 扩容节点

```bash
# 扩容计算节点
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml \
  --tags nova_compute,neutron_compute \
  --limit new_compute_node
```

### 4. 重新部署单个服务

```bash
# 重新部署 Keystone
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags keystone
```

---

## 验证部署

### 检查服务状态

```bash
# 在控制节点执行
source /root/admin-openrc
openstack service list
openstack compute service list
openstack network agent list
openstack volume service list
```

### 检查各层状态

```bash
# 基础设施层
systemctl status mariadb
systemctl status rabbitmq-server
systemctl status memcached

# 控制层
systemctl status openstack-keystone
systemctl status openstack-glance-api
systemctl status openstack-nova-api

# 计算层
systemctl status openstack-nova-compute
systemctl status neutron-openvswitch-agent
```

---

## 故障排查

### 问题：common role 重复执行

**检查：**
```bash
grep "TASK \[common" /var/log/ansible.log
```

**修复：**
使用 `--skip-tags common` 或使用完整部署

### 问题：依赖服务未启动

**检查：**
```bash
systemctl status mariadb rabbitmq-server memcached
```

**修复：**
按正确顺序执行部署剧本

### 问题：节点配置不一致

**原因：**
部分节点执行了某些步骤，部分没有执行

**修复：**
```bash
# 清理并重新部署
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
```
