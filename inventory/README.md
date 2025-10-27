# Inventory 主机清单

本目录包含 OpenStack 部署的主机清单文件，支持多种部署模式。

## 📁 文件列表

| 文件 | 说明 | 适用场景 |
|------|------|---------|
| `hosts` | 简单模式主机清单 | 测试、开发环境（2-3 节点）|
| `hosts.allinone` | All-in-One 主机清单 | 单节点测试环境 |
| `hosts.ha` | 高可用模式主机清单 | 生产环境（10+ 节点）|
| `group_vars/` | 主机组变量目录 | 所有模式 |

## 🚀 快速选择

### 选择哪个主机清单？

| 场景 | 节点数 | 使用文件 | 特点 |
|------|-------|---------|------|
| 学习测试 | 1 节点 | `hosts.allinone` | 最简单，单机 All-in-One |
| 开发测试 | 2-3 节点 | `hosts` | 简单分离，无高可用 |
| 生产环境 | 10+ 节点 | `hosts.ha` | 完整高可用，负载均衡 |

## 📝 主机清单详解

### 1. hosts - 简单模式

**适用场景**: 测试、开发环境

**架构**:
```
controller01 (192.168.10.10)
  - 所有控制服务 (Keystone, Glance, Nova, Neutron, Cinder, Heat, Horizon)
  - MariaDB, RabbitMQ, Memcached

compute01 (192.168.10.20)
  - Nova Compute
  - Neutron Agent
```

**部署命令**:
```bash
ansible-playbook playbooks/deployment/site.yml
```

**配置示例**:
```ini
[controller]
controller01 ansible_host=192.168.10.10 ansible_user=root

[compute]
compute01 ansible_host=192.168.10.20 ansible_user=root

[storage]
controller01 ansible_host=192.168.10.10 ansible_user=root
```

### 2. hosts.allinone - All-in-One 模式

**适用场景**: 单节点测试环境

**架构**:
```
allinone01 (192.168.10.10)
  - 所有服务部署在同一节点
  - 控制服务 + 计算服务 + 存储服务
```

**部署命令**:
```bash
ansible-playbook -i inventory/hosts.allinone playbooks/deployment/site.yml
```

**配置示例**:
```ini
[controller]
allinone01 ansible_host=192.168.10.10 ansible_user=root

[compute]
allinone01 ansible_host=192.168.10.10 ansible_user=root

[storage]
allinone01 ansible_host=192.168.10.10 ansible_user=root
```

### 3. hosts.ha - 高可用模式

**适用场景**: 生产环境

**架构**:
```
负载均衡层 (2 节点)
  - HAProxy
  - Keepalived (VIP)

数据库层 (3 节点)
  - MariaDB Galera Cluster

消息队列层 (3 节点)
  - RabbitMQ Cluster

控制层 (3 节点)
  - Keystone, Glance (多活)
  - Nova Controller (多活)
  - Neutron Controller
  - Cinder Controller
  - Heat (多活)
  - Horizon

计算层 (按需)
  - Nova Compute
  - Neutron Agent

存储层 (按需)
  - Cinder Volume
```

**部署命令**:
```bash
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
```

**配置示例**:
```ini
[haproxy]
controller01 ansible_host=192.168.10.10 priority=100
controller02 ansible_host=192.168.10.20 priority=90

[mariadb]
controller01 ansible_host=192.168.10.10
controller02 ansible_host=192.168.10.20
controller03 ansible_host=192.168.10.30

[keystone]
controller01 ansible_host=192.168.10.10
controller02 ansible_host=192.168.10.20
controller03 ansible_host=192.168.10.30

[heat]
controller01 ansible_host=192.168.10.10
controller02 ansible_host=192.168.10.20
controller03 ansible_host=192.168.10.30
```

## 🔧 主机组说明

### 基础设施层

| 主机组 | 说明 | 最小节点数 | 推荐节点数 |
|--------|------|-----------|-----------|
| `haproxy` | HAProxy 负载均衡 | 1 | 2 (高可用) |
| `keepalived` | Keepalived VIP | 1 | 2 (高可用) |
| `mariadb` | MariaDB 数据库 | 1 | 3 (Galera) |
| `rabbitmq` | RabbitMQ 消息队列 | 1 | 3 (集群) |
| `memcached` | Memcached 缓存 | 1 | 3 (分布式) |

### OpenStack 控制层

| 主机组 | 说明 | 最小节点数 | 推荐节点数 | 高可用 |
|--------|------|-----------|-----------|--------|
| `keystone` | 认证服务 | 1 | 3 | ✅ 多活 |
| `glance` | 镜像服务 | 1 | 1 | ❌ 单点 |
| `nova_controller` | 计算控制服务 | 1 | 3 | ✅ 多活 |
| `neutron_controller` | 网络控制服务 | 1 | 1 | ❌ 单点 |
| `cinder_controller` | 存储控制服务 | 1 | 3 | ✅ 多活 |
| `heat` | 编排服务 | 1 | 3 | ✅ 多活 |
| `horizon` | Web 界面 | 1 | 2 | ✅ 负载均衡 |

### OpenStack 计算/网络/存储层

| 主机组 | 说明 | 最小节点数 | 按需扩展 |
|--------|------|-----------|---------|
| `nova_compute` | 计算节点 | 1 | ✅ |
| `neutron_compute` | 计算节点网络 | 1 | ✅ |
| `neutron_network` | 专用网络节点 | 0 | ✅ |
| `cinder_volume` | 块存储节点 | 0 | ✅ |

### 组合分组

| 主机组 | 包含组 |
|--------|--------|
| `controller` | keystone, glance, nova_controller, neutron_controller, cinder_controller, heat, horizon |
| `compute` | nova_compute, neutron_compute |
| `network` | neutron_network |
| `storage` | cinder_volume |
| `infrastructure` | haproxy, keepalived, mariadb, rabbitmq, memcached |
| `openstack` | controller, compute, network, storage |
| `all_nodes` | infrastructure, openstack |

## ⚙️ 配置步骤

### 1. 选择主机清单模板

```bash
# 简单模式
cp inventory/hosts inventory/hosts.custom

# 高可用模式
cp inventory/hosts.ha inventory/hosts.custom
```

### 2. 修改主机信息

```ini
[controller]
mycontroller ansible_host=YOUR_IP ansible_user=root
```

### 3. 配置 SSH 免密登录

```bash
# 生成密钥
ssh-keygen -t rsa -b 4096

# 复制到所有节点
ssh-copy-id root@192.168.10.10
ssh-copy-id root@192.168.10.20
```

### 4. 测试连接

```bash
# 简单模式
ansible all -m ping

# 高可用模式
ansible all -i inventory/hosts.ha -m ping
```

### 5. 配置变量

编辑 `group_vars/all.yml`:
```yaml
# 部署模式
enable_ha: false  # 简单模式
enable_ha: true   # 高可用模式

# OpenStack 版本
openstack_release: train

# 网络配置
management_interface: ens36
provider_interface: ens33
```

## 🎯 最佳实践

### 1. 节点规划

**简单模式** (2-3 节点):
```
controller01: 控制服务 + 存储
compute01:    计算服务
```

**高可用模式** (最少 10 节点):
```
controller01-03:  控制服务 (3 节点)
compute01-03:     计算服务 (3 节点)
storage01-02:     存储服务 (2 节点)
haproxy01-02:     负载均衡 (2 节点)
```

### 2. IP 规划

**管理网络** (192.168.10.0/24):
- 控制节点: 192.168.10.10-30
- 计算节点: 192.168.10.40-99
- 存储节点: 192.168.10.100-149
- VIP: 192.168.10.100

**业务网络** (192.168.200.0/24):
- 虚拟机外网访问

### 3. 主机命名规范

```
controller01, controller02, controller03
compute01, compute02, compute03
storage01, storage02
network01, network02
```

### 4. 组织结构

**按功能分组** (推荐):
```ini
[keystone]
controller01
controller02
controller03

[nova_controller]
controller01
controller02
controller03
```

**按节点复用** (简化):
```ini
[controller]
controller01
controller02
controller03

[controller:children]
keystone
glance
nova_controller
heat
```

## 🔍 验证清单

### 检查语法

```bash
ansible-inventory -i inventory/hosts.ha --list
ansible-inventory -i inventory/hosts.ha --graph
```

### 查看主机分组

```bash
# 列出所有主机
ansible all -i inventory/hosts.ha --list-hosts

# 查看特定组
ansible controller -i inventory/hosts.ha --list-hosts
ansible heat -i inventory/hosts.ha --list-hosts
```

### 测试连接

```bash
# 测试所有节点
ansible all -i inventory/hosts.ha -m ping

# 测试特定组
ansible heat -i inventory/hosts.ha -m ping
```

## 📚 相关文档

- [简单模式部署快速参考](../简单模式部署快速参考.md)
- [高可用模式快速开始](../高可用模式快速开始.md)
- [高可用部署完整手册](../docs/高可用部署完整手册.md)
- [配置文件使用说明](../配置文件使用说明.md)

## ❓ 常见问题

### Q1: 可以混合使用不同的主机吗？

**A**: 可以。例如某些服务在 controller01，某些在 controller02：
```ini
[keystone]
controller01
controller02

[glance]
controller01
```

### Q2: Heat 必须单独配置吗？

**A**: 不需要。在简单模式中，Heat 会自动部署在 controller 节点。在高可用模式中，建议明确配置 `[heat]` 组以支持多活。

### Q3: All-in-One 模式性能如何？

**A**: 仅适合测试学习。生产环境建议至少 3 节点（1 controller + 2 compute）。

### Q4: 如何扩展计算节点？

**A**: 在主机清单中添加新节点，然后运行：
```bash
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml --limit compute04
```

### Q5: 可以动态修改主机清单吗？

**A**: 可以。修改后重新运行 playbook，Ansible 会自动处理新节点。

---

**文档版本**: 2.1  
**更新日期**: 2024-10-27  
**维护者**: OpenStack Ansible Team

