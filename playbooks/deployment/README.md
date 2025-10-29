# OpenStack 部署剧本说明

## 部署剧本列表

### 完整部署剧本

| 剧本 | 用途 | 使用场景 |
|------|------|---------|
| `site.yml` | 简单模式完整部署 | 测试环境、All-in-One |
| `site-ha.yml` | 高可用模式完整部署 | 生产环境、集群部署 |

### 分步骤部署剧本

| 剧本 | 部署内容 | 依赖 |
|------|---------|------|
| `deploy-infrastructure.yml` | HAProxy, Keepalived, MariaDB, RabbitMQ, Memcached | 无 |
| `deploy-control.yml` | Keystone, Glance, Nova API, Neutron API, Cinder API, Heat, Horizon | Infrastructure |
| `deploy-compute.yml` | Nova Compute, Neutron Compute Agent | Control |
| `deploy-network.yml` | Neutron Network Node (L3, DHCP, Metadata) | Control |
| `deploy-storage.yml` | Cinder Volume | Control |
| `deploy-object-storage.yml` | Swift Proxy, Swift Storage | Control |
| `deploy-orchestration.yml` | Heat | Control |

---

## ⚠️ 重要警告

### 分步骤部署冲突问题

**问题 1: common role 重复执行**
- 每个分步骤剧本都会执行 common role
- 如果节点属于多个分组，会重复配置

**问题 2: 节点分组重叠**
- 简单模式下，多个服务可能在同一节点
- 会导致 common role 在同一节点执行多次

**问题 3: 依赖关系**
- 必须按顺序执行：Infrastructure → Control → Compute/Network/Storage
- 跳过步骤会导致失败

---

## 使用方法

### 方法 1: 完整部署（推荐）

```bash
# 简单模式
ansible-playbook -i inventory/hosts.simple site.yml

# 高可用模式
ansible-playbook -i inventory/hosts.ha site-ha.yml
```

**优点：**
- 无需担心依赖关系
- 无需担心重复执行
- 一次完成所有部署

---

### 方法 2: 分步骤部署（高级用户）

**⚠️ 必须严格按照以下顺序执行：**

```bash
# 步骤 1: 基础设施（第一个执行，包含 common）
ansible-playbook -i inventory/hosts.ha deploy-infrastructure.yml

# 步骤 2: 控制层（跳过 common 避免重复）
ansible-playbook -i inventory/hosts.ha deploy-control.yml --skip-tags common

# 步骤 3: 计算层（跳过 common 避免重复）
ansible-playbook -i inventory/hosts.ha deploy-compute.yml --skip-tags common

# 步骤 4: 网络层（可选，跳过 common 避免重复）
ansible-playbook -i inventory/hosts.ha deploy-network.yml --skip-tags common

# 步骤 5: 存储层（可选，跳过 common 避免重复）
ansible-playbook -i inventory/hosts.ha deploy-storage.yml --skip-tags common

# 步骤 6: 对象存储层（可选，跳过 common 避免重复）
ansible-playbook -i inventory/hosts.ha deploy-object-storage.yml --skip-tags common
```

**关键点：**
- ✅ 只有第一个剧本（deploy-infrastructure.yml）执行 common
- ✅ 所有后续剧本必须添加 `--skip-tags common`
- ✅ 必须按顺序执行，不能跳过

---

### 方法 3: 选择性部署（扩容或重部署）

```bash
# 只部署某个组件
ansible-playbook -i inventory/hosts.ha site-ha.yml --tags keystone

# 扩容计算节点
ansible-playbook -i inventory/hosts.ha site-ha.yml \
  --tags nova_compute,neutron_compute \
  --limit new_compute01
```

---

## 依赖关系图

```
┌─────────────────────────────────────┐
│ 1. deploy-infrastructure.yml       │
│    - Common (all_nodes)             │
│    - HAProxy, Keepalived            │
│    - MariaDB, RabbitMQ, Memcached   │
└────────────────┬────────────────────┘
                 │
                 │ 必须先执行
                 ↓
┌─────────────────────────────────────┐
│ 2. deploy-control.yml               │
│    - Keystone, Glance               │
│    - Nova API, Neutron API          │
│    - Cinder API, Heat, Horizon      │
└────────────────┬────────────────────┘
                 │
                 │ 必须先执行
      ┌──────────┼──────────┬──────────┬──────────┐
      ↓          ↓          ↓          ↓          ↓
┌──────────┐┌─────────┐┌─────────┐┌─────────┐┌─────────┐
│ Compute  ││ Network ││ Storage ││  Swift  ││  Heat   │
└──────────┘└─────────┘└─────────┘└─────────┘└─────────┘
   3a          3b         3c         3d         3e
```

---

## 标签说明

### 通用标签

- `common` - 基础环境配置
- `verify` - 验证部署

### 服务标签

| 标签 | 服务 |
|------|------|
| `haproxy` | HAProxy 负载均衡 |
| `keepalived` | Keepalived 高可用 |
| `mariadb` | MariaDB 数据库 |
| `rabbitmq` | RabbitMQ 消息队列 |
| `memcached` | Memcached 缓存 |
| `keystone` | Keystone 认证服务 |
| `glance` | Glance 镜像服务 |
| `nova` | Nova 计算服务 |
| `nova_controller` | Nova 控制节点 |
| `nova_compute` | Nova 计算节点 |
| `neutron` | Neutron 网络服务 |
| `neutron_controller` | Neutron 控制节点 |
| `neutron_network` | Neutron 网络节点 |
| `neutron_compute` | Neutron 计算节点 |
| `cinder` | Cinder 块存储服务 |
| `cinder_controller` | Cinder 控制节点 |
| `cinder_volume` | Cinder 存储节点 |
| `heat` | Heat 编排服务 |
| `horizon` | Horizon 仪表板 |
| `swift` | Swift 对象存储 |
| `swift_proxy` | Swift 代理节点 |
| `swift_storage` | Swift 存储节点 |

---

## 常见问题

### Q1: 为什么需要 `--skip-tags common`？

**A:** 因为每个分步骤剧本都包含 common role。如果不跳过，在简单模式下可能会在同一节点上执行多次，导致：
- 配置被覆盖
- 浪费时间
- 可能产生不一致

### Q2: 可以跳过某个步骤吗？

**A:** 不可以。必须按顺序执行，因为存在依赖关系：
- Control 依赖 Infrastructure
- Compute/Network/Storage 依赖 Control

### Q3: 如何只重新部署某个服务？

**A:** 使用标签：
```bash
ansible-playbook -i inventory/hosts.ha site-ha.yml --tags keystone
```

### Q4: 分步骤部署和完整部署有什么区别？

**A:**
- **完整部署**: 一次性部署所有组件，自动处理依赖关系
- **分步骤部署**: 分阶段部署，需要手动管理依赖关系和 common role

---

## 推荐实践

### 测试环境

```bash
# 使用完整部署
ansible-playbook -i inventory/hosts.simple site.yml
```

### 生产环境首次部署

```bash
# 使用完整部署
ansible-playbook -i inventory/hosts.ha site-ha.yml
```

### 生产环境分阶段部署

```bash
# 按顺序执行，注意 --skip-tags common
ansible-playbook -i inventory/hosts.ha deploy-infrastructure.yml
ansible-playbook -i inventory/hosts.ha deploy-control.yml --skip-tags common
ansible-playbook -i inventory/hosts.ha deploy-compute.yml --skip-tags common
```

### 扩容场景

```bash
# 扩容计算节点
ansible-playbook -i inventory/hosts.ha site-ha.yml \
  --tags nova_compute,neutron_compute \
  --limit new_node
```

---

## 更多文档

- [部署策略指南](../../docs/DEPLOYMENT_STRATEGIES.md)
- [故障排除](../../docs/TROUBLESHOOTING.md)
- [Ansible 语法规范](../../docs/ANSIBLE_SYNTAX_RULES.md)
