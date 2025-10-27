# OpenStack 部署 Playbooks

本目录包含 OpenStack 的各种部署 playbook，支持简单模式和高可用模式部署。

## 📋 Playbook 列表

### 主部署 Playbooks

| Playbook | 说明 | 适用场景 | 使用方法 |
|----------|------|---------|---------|
| `site.yml` | 简单模式完整部署 | 测试/开发环境 | `ansible-playbook playbooks/deployment/site.yml` |
| `site-ha.yml` | 高可用模式完整部署 | 生产环境 | `ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml` |

### 分层部署 Playbooks

| Playbook | 说明 | 包含服务 | 使用方法 |
|----------|------|---------|---------|
| `deploy-infrastructure.yml` | 基础设施层 | HAProxy, Keepalived, MariaDB, RabbitMQ, Memcached | `ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml` |
| `deploy-control.yml` | 控制层 | Keystone, Glance, Nova Controller, Neutron Controller, Cinder Controller, Heat, Horizon | `ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml` |
| `deploy-compute.yml` | 计算层 | Nova Compute, Neutron Compute | `ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml` |
| `deploy-network.yml` | 网络层 | Neutron Network (专用网络节点) | `ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-network.yml` |
| `deploy-storage.yml` | 存储层 | Cinder Volume | `ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-storage.yml` |
| `deploy-orchestration.yml` | 编排服务 | Heat | `ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-orchestration.yml` |

## 🚀 快速开始

### 简单模式（测试/开发环境）

```bash
# 1. 配置主机清单
vim inventory/hosts

# 2. 配置变量
vim playbooks/deployment/group_vars/all.yml
# 设置 enable_ha: false

# 3. 完整部署
ansible-playbook playbooks/deployment/site.yml

# 或仅部署特定服务
ansible-playbook playbooks/deployment/site.yml --tags keystone
ansible-playbook playbooks/deployment/site.yml --tags heat
```

### 高可用模式（生产环境）

#### 方式 1: 完整部署

```bash
# 一次性部署所有服务
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
```

#### 方式 2: 分层部署（推荐）⭐

```bash
# 步骤 1: 基础设施层
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml

# 步骤 2: 控制层（包含 Heat）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml

# 步骤 3: 计算层
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml

# 步骤 4: 网络层（可选）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-network.yml

# 步骤 5: 存储层
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-storage.yml
```

#### 方式 3: 单独部署服务

```bash
# 仅部署 Keystone
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml --tags keystone

# 仅部署 Heat
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml --tags heat

# 或使用独立的 Heat playbook
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-orchestration.yml
```

## 📝 部署顺序

### 必须遵循的顺序

1. **基础设施层** (`deploy-infrastructure.yml`) ← **必须最先部署**
   - HAProxy, Keepalived
   - MariaDB, RabbitMQ, Memcached

2. **控制层** (`deploy-control.yml`)
   - Keystone ← **必须最先**
   - Glance
   - Nova Controller
   - Neutron Controller
   - Cinder Controller
   - Heat
   - Horizon

3. **计算/网络/存储层** (可并行)
   - Compute (`deploy-compute.yml`)
   - Network (`deploy-network.yml`)
   - Storage (`deploy-storage.yml`)

### 服务依赖关系

```
MariaDB/RabbitMQ/Memcached
    ↓
Keystone (认证服务)
    ↓
┌─────────┬──────────┬──────────┬──────────┬──────────┐
│ Glance  │ Nova     │ Neutron  │ Cinder   │ Heat     │
└─────────┴──────────┴──────────┴──────────┴──────────┘
                ↓
            Horizon
```

## 🎯 使用场景

### 场景 1: 全新部署

```bash
# 高可用环境，推荐分层部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-storage.yml
```

### 场景 2: 添加新服务

```bash
# 添加 Heat 编排服务到已有环境
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-orchestration.yml
```

### 场景 3: 扩展计算节点

```bash
# 只部署新的计算节点
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml --limit compute03
```

### 场景 4: 更新特定服务

```bash
# 更新 Nova 服务
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml --tags nova_controller
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml
```

### 场景 5: 故障恢复

```bash
# 重新部署失败的服务
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml --tags heat
```

## 🔧 Tags 使用

每个 playbook 都支持使用 tags 来部署特定组件：

### deploy-infrastructure.yml
```bash
--tags haproxy         # 仅部署 HAProxy
--tags keepalived      # 仅部署 Keepalived
--tags mariadb         # 仅部署 MariaDB
--tags rabbitmq        # 仅部署 RabbitMQ
--tags memcached       # 仅部署 Memcached
```

### deploy-control.yml
```bash
--tags keystone        # 仅部署 Keystone
--tags glance          # 仅部署 Glance
--tags nova_controller # 仅部署 Nova Controller
--tags neutron_controller # 仅部署 Neutron Controller
--tags cinder_controller # 仅部署 Cinder Controller
--tags heat            # 仅部署 Heat
--tags horizon         # 仅部署 Horizon
```

### deploy-compute.yml
```bash
--tags nova_compute    # 仅部署 Nova Compute
--tags neutron_compute # 仅部署 Neutron Compute
```

## ⏱️ 部署时间参考

| 阶段 | 时间 | 说明 |
|------|------|------|
| 基础设施层 | 15-20 分钟 | HAProxy, Keepalived, MariaDB, RabbitMQ, Memcached |
| 控制层 | 25-35 分钟 | Keystone, Glance, Nova, Neutron, Cinder, Heat, Horizon |
| 计算层 | 10-15 分钟/节点 | Nova Compute, Neutron Compute |
| 网络层 | 10-15 分钟 | Neutron Network (专用节点) |
| 存储层 | 10-15 分钟/节点 | Cinder Volume |
| Heat 单独 | 5-10 分钟 | Heat 编排服务 |

**总计**: 约 1-2 小时（取决于节点数量和网络速度）

## 🐛 故障排查

### 部署失败

```bash
# 1. 查看详细错误
ansible-playbook ... -vvv

# 2. 检查主机连通性
ansible all -i inventory/hosts.ha -m ping

# 3. 查看日志
tail -f /var/log/ansible.log

# 4. 重新运行失败的任务
ansible-playbook ... --start-at-task="失败的任务名"
```

### 服务验证

```bash
# 验证所有服务
source /root/admin-openrc
openstack service list
openstack endpoint list

# 验证计算服务
openstack compute service list
openstack hypervisor list

# 验证网络服务
openstack network agent list

# 验证存储服务
openstack volume service list

# 验证编排服务
openstack orchestration service list
```

## 📚 相关文档

- [简单模式部署快速参考](../../简单模式部署快速参考.md)
- [高可用模式快速开始](../../高可用模式快速开始.md)
- [高可用部署完整手册](../../docs/高可用部署完整手册.md)
- [Heat 使用指南](../../docs/Heat使用指南.md)
- [项目结构说明](../../项目结构说明.md)

## ⚠️ 注意事项

1. **顺序很重要**: 必须先部署基础设施层，再部署控制层
2. **配置检查**: 部署前检查 `group_vars/all.yml` 配置
3. **网络要求**: 确保所有节点网络互通
4. **密码安全**: 生产环境使用 `ansible-vault` 加密密码
5. **备份重要**: 部署前备份现有配置
6. **测试验证**: 每个阶段部署后验证服务状态

## 🎓 最佳实践

1. **分层部署**: 生产环境推荐使用分层部署方式
2. **逐步验证**: 每个阶段部署后验证服务正常
3. **使用 Tags**: 使用 tags 加快部署特定服务
4. **限制主机**: 使用 `--limit` 仅操作特定节点
5. **检查模式**: 使用 `--check` 预览变更
6. **详细日志**: 出错时使用 `-vvv` 查看详细信息

---

**文档版本**: 2.1  
**更新日期**: 2024-10-27  
**维护者**: OpenStack Ansible Team

