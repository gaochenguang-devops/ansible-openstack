# OpenStack Ansible 自动化部署

<div align="center">

**基于 Ansible 的企业级 OpenStack 自动化部署方案**

[![OpenStack](https://img.shields.io/badge/OpenStack-Queens--Wallaby-red?style=flat-square)](https://www.openstack.org)
[![Ansible](https://img.shields.io/badge/Ansible-2.6.19+-blue?style=flat-square)](https://www.ansible.com)
[![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)](LICENSE)
[![Version](https://img.shields.io/badge/Version-2.2-orange?style=flat-square)](README.md)

*支持简单模式与高可用模式 | 完整生命周期管理 | 生产环境就绪*

</div>

---

## 📑 目录

- [核心特性](#-核心特性)
- [快速开始](#-快速开始)
- [环境要求](#-环境要求)
- [支持的 OpenStack 版本](#-支持的-openstack-版本)
- [部署架构](#-部署架构)
- [项目结构](#-项目结构)
- [配置说明](#-配置说明)
- [角色说明](#-角色说明)
- [自动化工具](#️-自动化工具)
- [文档中心](#-文档中心)
- [维护与故障排查](#-维护与故障排查)

---

## ⭐ 核心特性

### 🚀 部署能力
| 特性 | 说明 |
|------|------|
| **多版本支持** | Queens、Rocky、Stein、Train、Ussuri、Victoria、Wallaby（7个版本）|
| **双模式部署** | 简单模式（测试/开发）+ 高可用模式（生产环境）|
| **分层架构** | 支持基础设施层、控制层、计算层、网络层、存储层独立部署 |
| **高可用支持** | HAProxy + Keepalived + MariaDB Galera + RabbitMQ 集群 |

### 🤖 自动化工具
- ✅ **一键初始化** - 自动创建 Flavor、镜像、网络、安全组、密钥对等基础资源
- ✅ **全面测试** - 自动测试所有 OpenStack 服务功能
- ✅ **资源清理** - 一键清理所有 OpenStack 资源

### 📚 文档与质量
- ✅ **完整文档** - 部署手册、命令速查表、故障排查指南
- ✅ **14个 Roles** - 模块化设计，符合 Ansible 最佳实践
- ✅ **生产就绪** - 经过测试验证，可用于生产环境

---

## 💻 环境要求

### 软件要求
| 组件 | 版本要求 |
|------|---------|
| **操作系统** | CentOS 7.9 |
| **Ansible** | 2.6.19+ |
| **Python** | 2.7+ |

### 网络要求
每个节点需要配置 **2 块网卡**：

| 网卡 | 用途 | 网络段 |
|------|------|--------|
| **ens36** | 管理网络 | 192.168.10.0/24 |
| **ens33** | 业务网络 | 192.168.200.0/24 |

### 硬件要求

| 节点类型 | CPU | 内存 | 磁盘 | 网卡 |
|---------|-----|------|------|------|
| **控制节点** | 4 vCPU | 8GB | 100GB | 2块 |
| **计算节点** | 4 vCPU | 8GB | 100GB | 2块 |
| **网络节点** | 2 vCPU | 4GB | 50GB | 2块 |
| **存储节点** | 2 vCPU | 4GB | 50GB + 数据盘 | 1块 |

---

## 🔢 支持的 OpenStack 版本

| 版本 | 状态 | 推荐场景 |
|------|------|---------|
| **Train** | ⭐ 默认 | 生产环境首选 |
| **Ussuri** | ✅ 支持 | 新特性探索 |
| **Victoria** | ✅ 支持 | 测试环境 |
| **Wallaby** | ✅ 支持 | 最新功能体验 |
| **Stein** | ✅ 支持 | 稳定版本 |
| **Rocky** | ✅ 支持 | LTS 支持 |
| **Queens** | ✅ 支持 | 长期维护 |

> 💡 **推荐**: 生产环境使用 **Train** 版本，稳定可靠且文档完善

---

## 🏗️ 部署架构

项目支持两种部署架构，满足不同场景需求：

### 📦 简单模式（开发/测试）

```
特点：单节点或少量节点部署
用途：开发、测试、学习环境
配置：site.yml + inventory/hosts.simple
```

| 特性 | 说明 |
|------|------|
| **节点数量** | 1-3 节点 |
| **高可用** | ❌ 不支持 |
| **部署时间** | 30-60 分钟 |
| **适用场景** | 功能验证、开发测试 |

### 🏢 高可用模式（生产环境）

```
特点：多节点分层部署，完整高可用支持
用途：生产环境、关键业务
配置：site-ha.yml + inventory/hosts.ha
```

| 特性 | 说明 |
|------|------|
| **节点数量** | 3+ 节点 |
| **高可用** | ✅ 完整支持 |
| **部署时间** | 1-2 小时 |
| **故障转移** | VIP 漂移 < 3秒 |
| **适用场景** | 生产环境、关键业务 |

**高可用组件**：
- HAProxy + Keepalived（负载均衡 + VIP）
- MariaDB Galera Cluster（3节点数据库集群）
- RabbitMQ Cluster（3节点消息队列集群）

📖 **详细文档**：
- [高可用部署完整手册](docs/高可用部署完整手册.md) ⭐
- [主机组设计说明](inventory/主机组设计说明.md)

---

## 📁 项目结构

```
ansible-openstack/
├── 📄 README.md                          # 项目总览
├── 📄 ansible.cfg                        # Ansible 配置
├── 📄 requirements.txt                   # Python 依赖
│
├── 📁 playbooks/                         # Ansible 剧本
│   ├── deployment/                       # 部署剧本
│   │   ├── site.yml                     # 简单模式主剧本
│   │   ├── site-ha.yml                  # 高可用模式主剧本
│   │   ├── deploy-infrastructure.yml    # 基础设施层
│   │   ├── deploy-control.yml           # 控制层
│   │   ├── deploy-compute.yml           # 计算层
│   │   ├── deploy-network.yml           # 网络层
│   │   ├── deploy-storage.yml           # 存储层
│   │   └── deploy-orchestration.yml     # 编排服务
│   ├── cleanup/                         # 清理剧本
│   └── maintenance/                     # 维护剧本
│
├── 📁 inventory/                         # 主机清单
│   ├── hosts.simple                     # 简单模式配置
│   ├── hosts.ha                         # 高可用模式配置
│   ├── 主机组设计说明.md                 # 主机组设计文档
│   └── group_vars/                      # 变量配置
│
├── 📁 roles/                             # 14个 Ansible Roles
│   ├── common/                          # 基础配置
│   ├── haproxy/                         # HAProxy 负载均衡
│   ├── keepalived/                      # Keepalived VIP
│   ├── mariadb/                         # MariaDB 数据库
│   ├── rabbitmq/                        # RabbitMQ 消息队列
│   ├── memcached/                       # Memcached 缓存
│   ├── keystone/                        # 认证服务
│   ├── glance/                          # 镜像服务
│   ├── nova/                            # 计算服务
│   ├── neutron/                         # 网络服务
│   ├── cinder/                          # 块存储服务
│   ├── swift/                           # 对象存储服务
│   ├── heat/                            # 编排服务
│   └── horizon/                         # Web 仪表板
│
├── 📁 scripts/                           # 自动化脚本
│   ├── 初始化环境资源/                   # 环境初始化 ⭐
│   │   ├── init-openstack-env.sh       # 一键初始化脚本
│   │   └── 环境初始化脚本使用指南.md     # 使用指南
│   ├── 测试环境/                        # 全面测试 ⭐
│   │   ├── test-openstack-all.sh       # 全服务测试
│   │   └── 测试脚本使用指南.md          # 测试指南
│   ├── 清理资源/                        # 资源清理
│   │   └── cleanup-openstack-resources.sh
│   └── heat-examples/                  # Heat 模板示例
│       ├── simple-vm.yaml              # 简单虚拟机模板
│       └── auto-scaling.yaml           # 自动扩展模板
│
└── 📁 docs/                              # 文档中心
    ├── 高可用部署完整手册.md             # 高可用部署 ⭐
    ├── Heat使用指南.md                  # Heat 编排指南
    └── SSH免密配置说明.md                # SSH 配置说明
```

### 📊 目录功能说明

| 目录 | 功能 | 说明 |
|------|------|------|
| **playbooks/** | Ansible 剧本 | 包含部署、清理、维护等所有剧本 |
| **inventory/** | 主机清单 | 定义节点角色和变量配置 |
| **roles/** | Ansible Roles | 14个模块化角色，每个服务独立管理 |
| **scripts/** | 自动化脚本 | 初始化、测试、清理等运维脚本 |
| **docs/** | 文档中心 | 部署手册、使用指南等技术文档 |

### 🎯 部署剧本说明

| 剧本 | 用途 | 适用场景 |
|------|------|---------|
| **site.yml** | 简单模式完整部署 | 单节点或少量节点 |
| **site-ha.yml** | 高可用模式完整部署 | 生产环境多节点集群 |
| **deploy-infrastructure.yml** | 基础设施层 | 部署 HAProxy、数据库、消息队列 |
| **deploy-control.yml** | 控制层 | 部署 OpenStack 控制服务 |
| **deploy-compute.yml** | 计算层 | 部署计算和网络节点 |
| **deploy-storage.yml** | 存储层 | 部署 Cinder 和 Swift |
| **deploy-orchestration.yml** | 编排层 | 部署 Heat 服务 |
```

---

## 🚀 快速开始

### 部署流程图

```mermaid
graph TD
    A[开始] --> B[部署前准备]
    B --> C{选择部署模式}
    C -->|简单模式| D[配置 hosts.simple]
    C -->|高可用模式| E[配置 hosts.ha]
    
    D --> F[配置全局变量]
    E --> F
    
    F --> G{选择部署方式}
    
    G -->|完整部署| H[运行 site.yml / site-ha.yml]
    G -->|分层部署| I[1. 基础设施层]
    
    I --> J[2. 控制层]
    J --> K[3. 计算层]
    K --> L[4. 存储层]
    L --> M[5. 编排层]
    M --> N[6. Web界面]
    
    H --> O[验证部署]
    N --> O
    
    O --> P[初始化环境资源]
    P --> Q[全面测试]
    Q --> R[部署完成]
```

**部署层级关系**：
```
┌─────────────────────────────────────────┐
│  Layer 6: Web 界面 (Horizon)            │
├─────────────────────────────────────────┤
│  Layer 5: 编排服务 (Heat)               │
├─────────────────────────────────────────┤
│  Layer 4: 存储服务 (Cinder, Swift)      │
├─────────────────────────────────────────┤
│  Layer 3: 计算与网络 (Nova, Neutron)    │
├─────────────────────────────────────────┤
│  Layer 2: 核心服务 (Keystone, Glance)   │
├─────────────────────────────────────────┤
│  Layer 1: 基础设施 (HA, DB, MQ, Cache)  │
└─────────────────────────────────────────┘
```

---

### 部署前准备

**环境检查**：
```bash
# 1. 检查系统版本
cat /etc/redhat-release  # CentOS 7.9

# 2. 检查网络配置
ip addr show  # 确认管理网卡和业务网卡

# 3. 检查主机名解析
cat /etc/hosts

# 4. 配置SSH免密登录
ssh-keygen -t rsa -b 2048 -N "" -f ~/.ssh/id_rsa
for host in controller01 controller02 controller03; do
  ssh-copy-id root@$host
done
```

**安装 Ansible**：
```bash
yum install -y epel-release
yum install -y ansible
ansible --version  # 确认版本 >= 2.6.19
```

---

### 方式一：简单模式 (推荐新手)

**适用场景**: 开发、测试、学习环境

<details>
<summary><b>📖 点击查看部署步骤</b></summary>

#### 1️⃣ 配置主机清单

编辑 `inventory/hosts.simple`：

```ini
[mariadb]
controller01 ansible_host=192.168.10.10 ansible_user=root

[keystone]
controller01 ansible_host=192.168.10.10 ansible_user=root

[nova_compute]
controller01 ansible_host=192.168.10.10 ansible_user=root
```

#### 2️⃣ 配置全局变量（可选）

编辑 `playbooks/deployment/group_vars/all.yml`：

```yaml
enable_ha: false
openstack_release: train
management_network: "192.168.10.0/24"
```

#### 3️⃣ 执行部署

```bash
# 测试连接
ansible all -i inventory/hosts.simple -m ping

# 完整部署（包含所有服务）
ansible-playbook -i inventory/hosts.simple playbooks/deployment/site.yml

# 部署时间: 约 30-60 分钟
```

**服务部署顺序**：
```
1. 基础设施：MariaDB → RabbitMQ → Memcached
2. 认证服务：Keystone
3. 核心服务：Glance → Nova → Neutron
4. 存储服务：Cinder → Swift
5. 编排服务：Heat
6. Web界面：Horizon
```

#### 4️⃣ 初始化环境 ⭐

```bash
# 创建 Flavor、镜像、网络、安全组等基础资源
bash scripts/初始化环境资源/init-openstack-env.sh
```

#### 5️⃣ 测试验证 ⭐

```bash
# 自动测试所有服务
bash scripts/测试环境/test-openstack-all.sh
```

</details>

---

### 方式二：高可用模式 (生产环境)

**适用场景**: 生产环境、关键业务系统

<details>
<summary><b>📖 点击查看部署步骤</b></summary>

#### 1️⃣ 配置主机清单

编辑 `inventory/hosts.ha`：

```ini
[haproxy]
haproxy01 ansible_host=192.168.10.10 ansible_user=root priority=100
haproxy02 ansible_host=192.168.10.11 ansible_user=root priority=90

[mariadb]
db01 ansible_host=192.168.10.20 ansible_user=root
db02 ansible_host=192.168.10.21 ansible_user=root
db03 ansible_host=192.168.10.22 ansible_user=root

[keystone]
controller01 ansible_host=192.168.10.30 ansible_user=root
controller02 ansible_host=192.168.10.31 ansible_user=root
controller03 ansible_host=192.168.10.32 ansible_user=root
```

#### 2️⃣ 配置全局变量

编辑 `playbooks/deployment/group_vars/all.yml`：

```yaml
enable_ha: true                    # 启用高可用模式
vip_address: 192.168.10.100        # VIP 地址
openstack_release: train
```

#### 3️⃣ 执行部署

**完整部署**:
```bash
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
```

**分层部署** (推荐):
```bash
# 步骤 1: 基础设施层 (HAProxy、Keepalived、数据库、消息队列、缓存)
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml
# 包含: HAProxy, Keepalived, MariaDB Galera, RabbitMQ Cluster, Memcached

# 步骤 2: 控制层 (认证、镜像、计算控制、网络控制)
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml
# 包含: Keystone, Glance, Nova Controller, Placement, Neutron Controller

# 步骤 3: 计算层 (计算节点、网络代理)
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml
# 包含: Nova Compute, Neutron L3/DHCP Agent, LinuxBridge Agent

# 步骤 4: 存储层 (块存储、对象存储)
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-storage.yml
# 包含: Cinder Volume, Swift Proxy, Swift Storage

# 步骤 5: 编排层 (可选)
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-orchestration.yml
# 包含: Heat Engine, Heat API

# 步骤 6: Web 界面 (可选)
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-dashboard.yml
# 包含: Horizon Dashboard
```

**单独部署 Swift**:
```bash
# 仅部署 Swift 对象存储
ansible-playbook -i inventory/hosts.ha playbooks/deployment/swift.yml

# 或使用标签部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags swift
```

#### 4️⃣ 验证高可用

```bash
# 检查 VIP 状态
ip addr show | grep 192.168.10.100

# 检查 HAProxy 统计页面
curl -u admin:admin http://192.168.10.100:8888/stats

# 检查 MariaDB Galera 集群
mysql -h 192.168.10.100 -uroot -p -e "SHOW STATUS LIKE 'wsrep_cluster_size';"

# 检查 RabbitMQ 集群
rabbitmqctl cluster_status

# 检查 OpenStack 服务
source /root/admin-openrc
openstack service list
openstack compute service list
openstack network agent list
openstack volume service list

# 测试 Swift
swift stat
```

#### 5️⃣ 初始化和测试

```bash
# 初始化环境资源
bash scripts/初始化环境资源/init-openstack-env.sh

# 全面测试
bash scripts/测试环境/test-openstack-all.sh
```

</details>

📚 **详细文档**:
- [高可用模式快速开始](高可用模式快速开始.md)
- [高可用部署完整手册](docs/高可用部署完整手册.md) ⭐

---

## 📋 配置说明

### 主要配置文件

| 文件 | 说明 | 用途 |
|------|------|------|
| `inventory/hosts.simple` | 简单模式主机清单 | 定义部署节点 |
| `inventory/hosts.ha` | 高可用模式主机清单 | 定义高可用集群 |
| `playbooks/deployment/group_vars/all.yml` | 全局变量配置 | 配置版本、网络、密码等 |

### 关键配置项

<details>
<summary><b>🔧 OpenStack 版本配置</b></summary>

编辑 `playbooks/deployment/group_vars/all.yml`：

```yaml
openstack_release: train  # 可选: queens, rocky, stein, train, ussuri, victoria, wallaby
```

</details>

<details>
<summary><b>🌐 网络配置</b></summary>

```yaml
# 管理网络（OpenStack 服务间通信）
management_network: "192.168.10.0/24"
management_interface: "ens36"

# 业务网络（虚拟机外网访问）
provider_network: "192.168.200.0/24"
provider_interface: "ens33"

# 租户网络（虚拟机间通信）
overlay_network_type: vxlan
```

</details>

<details>
<summary><b>🔒 密码配置（重要）</b></summary>

**⚠️ 生产环境必须修改默认密码！**

```yaml
mysql_root_password: "openstack_db_pass"
rabbitmq_password: "openstack_rabbit_pass"
keystone_admin_password: "admin_pass"
glance_db_password: "glance_db_pass"
nova_db_password: "nova_db_pass"
neutron_db_password: "neutron_db_pass"
cinder_db_password: "cinder_db_pass"
swift_password: "swift_pass"
```

**使用 Ansible Vault 加密**：
```bash
# 加密配置文件
ansible-vault encrypt playbooks/deployment/group_vars/all.yml

# 部署时解密
ansible-playbook site.yml --ask-vault-pass
```

</details>

<details>
<summary><b>🏢 高可用配置</b></summary>

```yaml
# 启用高可用模式
enable_ha: true

# VIP 配置
vip_address: 192.168.10.100
vip_interface: ens36
vip_netmask: 24

# HAProxy 统计页面
haproxy_stats_port: 8888
haproxy_stats_user: admin
haproxy_stats_password: admin

# Keepalived 配置
keepalived_router_id: 51
```

</details>

<details>
<summary><b>💾 Swift 对象存储配置</b></summary>

**Swift 配置参数**：

```yaml
# Swift 哈希前缀和后缀（生产环境必须修改为随机字符串）
swift_hash_prefix: "changeme_swift_hash_prefix_32"
swift_hash_suffix: "changeme_swift_hash_suffix_32"

# Swift 存储设备（根据实际磁盘配置修改）
swift_storage_devices:
  - /dev/sdb
  - /dev/sdc
  - /dev/sdd

# Swift 副本数（建议至少为 3）
swift_replicas: 3

# Swift 分区幂（默认 10，生产环境根据存储大小调整）
swift_part_power: 10

# Swift 最小分区小时数（测试环境设为 0，生产环境建议 1+）
swift_min_part_hours: 0
```

**生成随机哈希值**：
```bash
# 生成随机 32 字符串
openssl rand -hex 16
```

**存储设备要求**：
- 每个存储节点至少需要 1 个数据盘
- 建议使用独立磁盘（非系统盘）
- 支持 XFS 文件系统
- 设备数量应满足：总设备数 ≥ 副本数

**inventory 配置示例**：
```ini
[swift_proxy]
controller01 ansible_host=192.168.10.10
controller02 ansible_host=192.168.10.20
controller03 ansible_host=192.168.10.30

[swift_storage]
controller03 ansible_host=192.168.10.30
```

</details>

### 验证部署

部署完成后，登录控制节点验证：

```bash
# 加载管理员凭证
source /root/admin-openrc

# 查看服务状态
openstack service list
openstack endpoint list

# 查看计算服务
openstack compute service list
openstack hypervisor list

# 查看网络服务
openstack network agent list

# 查看存储服务
openstack volume service list

# 测试 Swift 对象存储
swift stat
swift list
```

---

## 🎭 角色说明

项目包含 **14个 Ansible Roles**，覆盖基础设施到应用层的完整部署：

### 基础设施层

| Role | 功能 | 说明 |
|------|------|------|
| **common** | 基础配置 | YUM 源、NTP 同步、主机名、SELinux、防火墙 |
| **haproxy** | 负载均衡 | 多活 API 负载均衡、健康检查、统计页面 |
| **keepalived** | 高可用 | VIP 管理、自动故障转移、< 3秒切换 |
| **mariadb** | 数据库 | MariaDB Galera 集群、数据库初始化 |
| **rabbitmq** | 消息队列 | RabbitMQ 集群、用户权限管理 |
| **memcached** | 缓存服务 | Token 缓存、性能优化 |

### OpenStack 服务层

| Role | 服务 | 功能 |
|------|------|------|
| **keystone** | 认证服务 | 统一认证、用户/项目/角色管理、端点注册 |
| **glance** | 镜像服务 | 镜像管理、多种存储后端（本地/Swift/Ceph）|
| **nova** | 计算服务 | 虚拟机生命周期管理、Placement API、调度器 |
| **neutron** | 网络服务 | 虚拟网络、安全组、L3/DHCP 代理、LinuxBridge |
| **cinder** | 块存储 | 卷管理、快照、备份、LVM/NFS/Ceph 后端 |
| **swift** | 对象存储 | 对象存储、Ring 管理、Proxy + Storage 节点、高可用支持 |
| **heat** | 编排服务 | 基础设施即代码（IaC）、HOT 模板、自动化编排 |
| **horizon** | Web 界面 | 图形化管理、Apache WSGI、多服务集成 |

### 角色特点

- ✅ **模块化设计** - 每个角色职责单一、可独立部署
- ✅ **幂等性保证** - 多次执行结果一致
- ✅ **参数化配置** - 通过变量灵活配置
- ✅ **错误处理** - 完善的错误检测和日志记录

---

## 🛠️ 自动化工具

项目提供完整的自动化脚本，简化日常运维工作：

### 🎯 环境初始化

**一键创建 OpenStack 基础资源**：

```bash
bash scripts/初始化环境资源/init-openstack-env.sh
```

**自动创建内容**：
- ✅ **Flavor** - tiny/small/medium/large（4种规格）
- ✅ **镜像** - CirrOS 测试镜像
- ✅ **网络** - 外部网络 + 内部网络 + 路由器
- ✅ **安全组** - SSH/ICMP/HTTP/HTTPS 规则
- ✅ **密钥对** - SSH 密钥对

📖 [环境初始化脚本使用指南](scripts/初始化环境资源/环境初始化脚本使用指南.md)

---

### 🧪 全面测试

**自动测试所有 OpenStack 服务**：

```bash
bash scripts/测试环境/test-openstack-all.sh
```

**测试覆盖**：
- ✅ Keystone - 认证服务
- ✅ Glance - 镜像服务
- ✅ Neutron - 网络服务（网络/子网/路由器/端口）
- ✅ Nova - 计算服务（虚拟机创建/启动/停止/删除）
- ✅ Cinder - 块存储服务（卷创建/挂载/卸载/删除）
- ✅ Swift - 对象存储服务（容器/对象创建/上传/下载/删除）
- ✅ 集成测试 - 虚拟机连接性测试

📖 [测试脚本使用指南](scripts/测试环境/测试脚本使用指南.md)

---

### 🧹 资源清理

**清理所有 OpenStack 资源**：

```bash
bash scripts/清理资源/cleanup-openstack-resources.sh
```

**清理范围**：虚拟机、卷、网络、镜像、安全组、密钥对等

---

## 🔍 维护与故障排查

### 日志查看

<details>
<summary><b>📋 查看服务日志</b></summary>

```bash
# Ansible 部署日志
tail -f /var/log/ansible.log

# 认证服务
tail -f /var/log/keystone/keystone.log

# 计算服务
tail -f /var/log/nova/nova-api.log
tail -f /var/log/nova/nova-compute.log

# 网络服务
tail -f /var/log/neutron/server.log
tail -f /var/log/neutron/linuxbridge-agent.log

# 块存储服务
tail -f /var/log/cinder/cinder-api.log
tail -f /var/log/cinder/cinder-volume.log

# 对象存储服务
tail -f /var/log/messages | grep swift
journalctl -u openstack-swift-proxy -f
journalctl -u openstack-swift-account -f
```

</details>

### 常见问题

| 问题 | 排查方法 | 解决方案 |
|------|---------|---------|
| **数据库连接失败** | `systemctl status mariadb` | 检查 MariaDB 服务和防火墙 |
| **服务无法启动** | 查看服务日志 | 检查配置文件语法 |
| **网络不通** | `ovs-vsctl show` | 检查网桥和接口配置 |
| **虚拟机无法创建** | `openstack compute service list` | 检查 Nova 计算服务状态 |
| **VIP 无法访问** | `ip addr show` | 检查 Keepalived 状态 |
| **Swift 认证失败** | 检查 `proxy-server.conf` | 验证 authtoken 配置和端点 URL |
| **Swift Ring 重平衡失败** | 检查设备数和副本数 | 确保设备数 ≥ 副本数 |
| **Swift 存储设备挂载失败** | `df -h | grep /srv/node` | 检查 fstab 和设备状态 |

### 备份与恢复

<details>
<summary><b>💾 备份操作</b></summary>

```bash
# 备份数据库
mysqldump --all-databases > /backup/openstack_$(date +%F).sql

# 备份配置文件
tar -czf /backup/openstack_config_$(date +%F).tar.gz \
  /etc/keystone /etc/nova /etc/neutron /etc/glance /etc/cinder /etc/swift /etc/heat

# 备份 Swift Ring 文件（重要）
tar -czf /backup/swift_rings_$(date +%F).tar.gz \
  /etc/swift/*.builder /etc/swift/*.ring.gz
```

</details>

### 服务更新

<details>
<summary><b>🔄 更新操作</b></summary>

```bash
# 更新特定服务
ansible-playbook playbooks/deployment/site.yml --tags keystone

# 滚动更新计算节点（避免全部停机）
ansible-playbook playbooks/deployment/site.yml --tags nova --limit compute01

# 更新多个服务
ansible-playbook playbooks/deployment/site.yml --tags keystone,glance,nova

# 更新 Swift 服务
ansible-playbook playbooks/deployment/site-ha.yml --tags swift

# 仅更新 Swift Proxy 节点
ansible-playbook playbooks/deployment/site-ha.yml --tags swift --limit swift_proxy
```

</details>

---

## 📚 文档中心

### 🚀 快速开始
- [高可用模式快速开始](高可用模式快速开始.md) - 高可用部署快速指南
- [高可用部署完整手册](docs/高可用部署完整手册.md) ⭐ - 详细部署手册

### 📖 配置与架构
- [主机组设计说明](inventory/主机组设计说明.md) - Inventory 设计文档
- [SSH免密配置说明](docs/SSH免密配置说明.md) - SSH 免密登录配置

### 🔧 使用指南
- [Heat使用指南](docs/Heat使用指南.md) - Heat 编排服务使用
- [环境初始化脚本使用指南](scripts/初始化环境资源/环境初始化脚本使用指南.md) ⭐
- [测试脚本使用指南](scripts/测试环境/测试脚本使用指南.md) ⭐

---

## 🌐 访问 OpenStack

### Web 界面

```
URL: http://<控制节点IP>/dashboard
简单模式: http://192.168.10.10/dashboard
高可用模式: http://192.168.10.100/dashboard (VIP)

登录信息:
  域: Default
  用户名: admin
  密码: <keystone_admin_password>
```

### 命令行

```bash
# 登录控制节点
ssh controller01

# 加载管理员凭证
source /root/admin-openrc

# 常用命令
openstack server list          # 查看虚拟机
openstack network list         # 查看网络
openstack volume list          # 查看卷
openstack image list           # 查看镜像
openstack flavor list          # 查看规格

# Swift 对象存储命令
swift stat                     # 查看账户统计信息
swift list                     # 列出所有容器
swift upload mycontainer file.txt    # 上传文件
swift download mycontainer file.txt  # 下载文件
swift delete mycontainer file.txt    # 删除文件
```

### Swift 使用示例

```bash
# 1. 创建容器
swift post test-container

# 2. 上传文件
echo "Hello Swift" > test.txt
swift upload test-container test.txt

# 3. 列出容器中的对象
swift list test-container

# 4. 下载对象
swift download test-container test.txt

# 5. 查看对象元数据
swift stat test-container test.txt

# 6. 删除对象
swift delete test-container test.txt

# 7. 删除容器
swift delete test-container
```

---

## 💡 最佳实践

### 安全建议

- 🔒 **密码管理** - 生产环境使用 Ansible Vault 加密敏感信息
- 🔒 **SSH 密钥** - 使用 SSH 密钥而非密码认证
- 🔒 **防火墙** - 正确配置防火墙规则，仅开放必要端口
- 🔒 **定期更新** - 及时更新系统和 OpenStack 组件
- 🔒 **Swift 哈希** - 生产环境必须修改 swift_hash_prefix 和 swift_hash_suffix 为随机值

### 性能优化

- ⚡ **资源规划** - 根据实际负载合理分配节点资源
- ⚡ **网络优化** - 使用高速网络连接管理网络和数据网络
- ⚡ **存储优化** - 使用 SSD 或高性能存储设备
- ⚡ **数据库优化** - 调整 MariaDB 参数适应高并发场景
- ⚡ **Swift 优化** - 使用独立磁盘、调整副本数和分区幂、合理设置 min_part_hours

### 监控建议

- 📊 **服务监控** - 使用 Prometheus + Grafana 监控服务状态
- 📊 **日志管理** - 使用 ELK Stack 集中管理日志
- 📊 **告警配置** - 配置关键指标告警，及时发现问题

---

## 🎓 学习资源

### 官方文档
- [OpenStack 官方文档](https://docs.openstack.org/)
- [Ansible 官方文档](https://docs.ansible.com/)

### 社区资源
- [OpenStack 中文社区](https://www.openstack.cn/)
- [Ansible 中国用户组](https://ansible.com.cn/)

---

## 📝 变更日志

### Version 2.2 (2024-10-29)
- ✨ 新增 Swift 对象存储服务支持
- ✨ 完善 Swift Ring 智能管理和重平衡
- ✨ 优化 Swift 认证配置和端点管理
- 🐛 修复 Swift 存储设备卸载问题
- 🐛 修复 Keystone 端点 URL 转义问题
- 📚 更新 README 文档结构

### Version 2.1 (2024-10-28)
- ✨ 新增 Heat 编排服务支持
- ✨ 完善高可用部署架构
- 🐛 修复 Neutron 角色检测逻辑
- 📚 重构 README 文档结构
- 📚 新增主机组设计说明文档

### Version 2.0 (2024-10-23)
- ✨ 支持简单模式和高可用模式
- ✨ 新增自动化初始化和测试脚本
- 🔧 优化 Ansible Roles 结构
- 📚 完善部署文档

---

## 📄 许可证

MIT License - 详见 [LICENSE](LICENSE) 文件

---

## 🤝 贡献

欢迎贡献！请遵循以下步骤：

1. Fork 本仓库
2. 创建特性分支 (`git checkout -b feature/AmazingFeature`)
3. 提交更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 开启 Pull Request

---

## 📧 联系方式

- **问题反馈**: 提交 [GitHub Issue](https://github.com/your-repo/ansible-openstack/issues)
- **功能建议**: 提交 [GitHub Issue](https://github.com/your-repo/ansible-openstack/issues) 
- **邮件联系**: openstack-team@example.com

---

## ⭐ Star History

如果这个项目对您有帮助，请给我们一个 Star ⭐

---

<div align="center">

**OpenStack Ansible 自动化部署项目**

Version 2.2 | 最后更新: 2024-10-29

Made with ❤️ by OpenStack Ansible Team

[⬆ 返回顶部](#openstack-ansible-自动化部署)

</div>
