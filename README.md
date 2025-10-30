# OpenStack Ansible 自动化部署

<div align="center">

**基于 Ansible 的企业级 OpenStack 自动化部署方案**

[![OpenStack](https://img.shields.io/badge/OpenStack-Queens--Wallaby-red?style=flat-square)](https://www.openstack.org)
[![Ansible](https://img.shields.io/badge/Ansible-2.6.19+-blue?style=flat-square)](https://www.ansible.com)
[![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)](LICENSE)
[![Version](https://img.shields.io/badge/Version-3.0-orange?style=flat-square)](README.md)

*7 阶段模块化部署 | 单节点/HA 自动适配 | 完整生命周期管理 | 生产环境验证*

[快速开始](#-快速开始) • [部署指南](#-部署指南) • [文档中心](#-文档中心) • [故障排查](#-故障排查)

</div>

---

## 📑 目录

- [核心特性](#-核心特性)
- [快速开始](#-快速开始)  
- [环境要求](#-环境要求)
- [项目架构](#-项目架构)
- [部署指南](#-部署指南)
  - [7阶段部署](#7-阶段部署流程)
  - [部署模式](#部署模式)
  - [常用场景](#常用部署场景)
- [运维管理](#-运维管理)
- [故障排查](#-故障排查)
- [文档中心](#-文档中心)
- [版本说明](#-版本说明)

---

## ⭐ 核心特性

### 🚀 部署架构

```
┌─────────────────────────────────────────────────────────┐
│                   统一部署入口                           │
│              playbooks/deployment/site.yml              │
└────────────────────┬────────────────────────────────────┘
                     │
        ┌────────────┴────────────┐
        │  自动模式检测           │
        │  enable_ha: true/false  │
        └────────────┬────────────┘
                     │
     ┌───────────────┴───────────────┐
     │                               │
  HA 集群模式                    单节点模式
  (3+ 控制节点)                  (All-in-One)
     │                               │
     └───────────────┬───────────────┘
                     │
            7 阶段模块化部署
```

| 特性 | 说明 |
|------|------|
| **多版本支持** | Queens、Rocky、Stein、Train、Ussuri、Victoria、Wallaby |
| **自动适配** | 根据配置自动选择单节点或 HA 集群部署模式 |
| **7 阶段部署** | 系统准备 → 基础设施 → 认证 → 核心服务 → 计算 → 存储 → 可选服务 |
| **高可用集群** | HAProxy + Keepalived + MariaDB Galera + RabbitMQ Cluster |
| **15 个 Roles** | 完全模块化，每个组件独立可维护 |

### 🎯 v3.0 核心优势

- ✅ **智能部署** - 一个命令，自动适配单节点/HA 模式
- ✅ **阶段可控** - 每个阶段独立可执行、可重试、可验证
- ✅ **灵活选择** - 支持完整部署、分阶段部署、标签过滤
- ✅ **故障恢复** - 失败阶段单独重试，不影响已完成部分
- ✅ **统一清理** - 一键清理所有组件，支持部分清理

### 🤖 运维工具

| 工具 | 功能 | 位置 |
|------|------|------|
| **环境初始化** | 自动创建 Flavor、镜像、网络、安全组、密钥对 | `scripts/初始化环境资源/` |
| **全面测试** | 自动测试所有服务功能 | `scripts/测试环境/` |
| **资源清理** | 清理 OpenStack 资源 | `scripts/清理资源/` |
| **统一清理** | 一键卸载所有组件 | `playbooks/cleanup/` |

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

### 📦 支持的 OpenStack 版本

| 版本 | 状态 | Python | 推荐场景 |
|------|------|--------|----------|
| **Stein** | ⭐ 默认 | 2.7 | **生产环境首选**，稳定可靠 |
| **Train** | ✅ 支持 | 2.7/3.6 | 新特性体验 |
| **Ussuri** | ✅ 支持 | 3.6+ | Python 3 迁移 |
| **Victoria** | ✅ 支持 | 3.6+ | 最新功能 |
| **Wallaby** | ✅ 支持 | 3.6+ | 前沿版本 |
| **Rocky** | ✅ 支持 | 2.7 | LTS 长期支持 |
| **Queens** | ✅ 支持 | 2.7 | 长期维护 |

---

## 📁 项目架构

```
ansible-openstack/
├── 📄 README.md                          # 项目总览
├── 📄 ansible.cfg                        # Ansible 配置
│
├── 📁 playbooks/                         # 部署剧本
│   ├── deployment/ ⭐                    # 7阶段部署
│   │   ├── site.yml                     # 🎯 主部署入口（统一编排）
│   │   ├── 01-prepare.yml               # 阶段1：系统准备
│   │   ├── 02-infrastructure.yml        # 阶段2：基础设施
│   │   ├── 03-identity.yml              # 阶段3：认证服务 (Keystone)
│   │   ├── 04-core-services.yml         # 阶段4：核心服务 (Glance/Nova/Neutron)
│   │   ├── 05-compute.yml               # 阶段5：计算节点
│   │   ├── 06-storage.yml               # 阶段6：块存储 (Cinder)
│   │   ├── 07-optional.yml              # 阶段7：可选服务 (Heat/Horizon/Swift)
│   │   ├── 部署说明.md                  # 📖 详细部署指南
│   │              # 全局配置变量
│   │
│   ├── cleanup/ ⭐                       # 统一清理
│   │   ├── cleanup.yml                  # 🗑️ 清理剧本（自动适配模式）
│   │   └── CLEANUP_GUIDE.md             # 📖 清理指南
│   │
│   └── maintenance/                     # 运维脚本
│
├── 📁 inventory/                         # 主机清单
│   ├── hosts                            # 🎯 主机配置（必配）
│   └└── group_vars/all.yml
│
├── 📁 roles/ ⭐                          # 15个 Ansible Roles
│   ├── 基础设施层 (6个)
│   │   ├── common/                      # 基础系统配置
│   │   ├── haproxy/                     # 负载均衡 (HA)
│   │   ├── keepalived/                  # VIP 管理 (HA)
│   │   ├── mariadb/                     # 数据库 (单节点/Galera集群)
│   │   ├── rabbitmq/                    # 消息队列
│   │   └── memcached/                   # 缓存服务
│   │
│   └── OpenStack 服务层 (10个)
│       ├── keystone/                    # 认证服务
│       ├── placement/                   # 资源放置 (Stein+)
│       ├── glance/                      # 镜像服务
│       ├── nova/                        # 计算服务
│       ├── neutron/                     # 网络服务
│       ├── cinder/                      # 块存储服务
│       ├── swift/                       # 对象存储
│       ├── heat/                        # 编排服务
│       ├── horizon/                     # Web 管理界面
│       └── octavia/                     # 负载均衡服务 (可选)
│
├── 📁 scripts/ ⭐                        # 运维工具
│   ├── 初始化环境资源/                   # 创建 Flavor、网络、镜像
│   ├── 测试环境/                        # 自动化功能测试
│   └── 清理资源/                        # 资源清理
│
└── 📁 docs/                              # 文档中心
    ├── 高可用部署完整手册.md
    ├── Heat使用指南.md
    └── SSH免密配置说明.md
```

### 🔑 关键文件

| 文件/目录 | 功能 | 重要性 |
|-----------|------|--------|
| **playbooks/deployment/site.yml** | 统一部署入口，自动编排7个阶段 | ⭐⭐⭐⭐⭐ |
| **inventory/hosts** | 主机清单配置，定义部署拓扑 | ⭐⭐⭐⭐⭐ |
| **inventory/group_vars/all.yml** | 全局配置变量（密码、版本等） | ⭐⭐⭐⭐⭐ |
| **roles/** | 15个模块化角色，完全独立 | ⭐⭐⭐⭐ |
| **playbooks/cleanup/cleanup.yml** | 一键清理所有组件 | ⭐⭐⭐⭐ |

---

## 🚀 快速开始

### 3 步完成部署

```bash
# 第 1 步：配置主机清单（定义部署拓扑）
vim inventory/hosts

# 第 2 步：配置全局变量（密码、版本、网络等）
vim inventory/group_vars/all.yml

# 第 3 步：一键部署（自动适配单节点/HA 模式）
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml
```

### ⏱️ 部署时间

| 环境 | 节点数 | 预估时间 |
|------|--------|----------|
| **单节点** | 1 | 45-60 分钟 |
| **HA 集群** | 3+ | 65-120 分钟 |

> 💡 **提示**：时间取决于网络速度、服务器性能和选择的服务

### ✅ 部署后验证

```bash
# 1. 登录控制节点
ssh controller01

# 2. 加载管理员凭证
source /root/admin-openrc

# 3. 验证服务状态
openstack service list
openstack compute service list
openstack network agent list

# 4. 访问 Horizon（Web界面）
# http://<API_ENDPOINT>/dashboard
# Username: admin
# Password: <keystone_admin_password>
```

---

## 📘 部署指南

### 方式 1：完整部署（推荐）

一次性完成所有阶段：

```bash
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml
```

**预期时间**：65-120 分钟

### 方式 2：分阶段部署

逐个阶段执行，便于调试和故障排查：

```bash
# 阶段 1: 系统准备 (5-10分钟)
ansible-playbook -i inventory/hosts playbooks/deployment/01-prepare.yml

# 阶段 2: 基础设施 (10-20分钟)
# MariaDB, RabbitMQ, Memcached, HAProxy, Keepalived
ansible-playbook -i inventory/hosts playbooks/deployment/02-infrastructure.yml

# 阶段 3: 认证服务 (5-10分钟)
# Keystone
ansible-playbook -i inventory/hosts playbooks/deployment/03-identity.yml

# 阶段 4: 核心服务 (15-25分钟)
# Glance, Placement, Nova Controller, Neutron Controller/Network
ansible-playbook -i inventory/hosts playbooks/deployment/04-core-services.yml

# 阶段 5: 计算节点 (10-20分钟/节点)
# Nova Compute, Neutron Compute Agent
ansible-playbook -i inventory/hosts playbooks/deployment/05-compute.yml

# 阶段 6: 块存储 (10-15分钟)
# Cinder Controller, Cinder Volume
ansible-playbook -i inventory/hosts playbooks/deployment/06-storage.yml

# 阶段 7: 可选服务 (15-30分钟)
# Heat, Horizon, Swift, Octavia (根据需要选择)
ansible-playbook -i inventory/hosts playbooks/deployment/07-optional.yml
```

### 方式 3：部署 Octavia 负载均衡服务

Octavia 作为可选服务，可以单独部署：

```bash
# 部署 Octavia（自动更新 Neutron 配置并重启相关服务）
ansible-playbook -i inventory/hosts playbooks/octavia.yml
```

**Octavia 特性：**
- ✅ 自动更新 Neutron 配置（添加 octavia-mgmt 物理网络）
- ✅ 自动重启 neutron-server 和 neutron-linuxbridge-agent
- ✅ 支持 Flat Provider Network（使用管理网 192.168.10.0/24）
- ✅ Health Manager 直接使用主机网络（无需网络命名空间）
- ✅ 完整的 Amphora 镜像和资源管理

**配置要求：**

```yaml
# inventory/group_vars/all.yml
octavia_enabled: true                     # 启用 Octavia
octavia_mgmt_network_type: flat           # 使用 Flat Provider Network
octavia_mgmt_subnet_cidr: 192.168.10.0/24 # 管理网网段
octavia_mgmt_subnet_pool_start: 192.168.10.100  # Amphora IP 池
octavia_mgmt_subnet_pool_end: 192.168.10.200
```

📖 **详细文档**：
- [Octavia Flat Network 配置](OCTAVIA_FLAT_NETWORK.md)
- [Octavia Neutron 配置说明](OCTAVIA_NEUTRON_CONFIG.md)

### 方式 4：标签部署

灵活选择部署内容：

```bash
# 只部署基础设施和认证
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml \
  --tags stage2,stage3

# 跳过可选服务
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml \
  --skip-tags stage7

# 只部署特定服务
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml \
  --tags mariadb,keystone

# 从某个阶段开始
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml \
  --tags stage4,stage5,stage6,stage7
```

---

### 7 阶段部署流程

```
┌─────────────────────────────────────────────────────────┐
│ 阶段 7: 可选服务                                         │
│ Heat + Horizon + Swift + Octavia (负载均衡)             │
│ 预估时间: 15-30分钟                                      │
├─────────────────────────────────────────────────────────┤
│ 阶段 6: 块存储服务                                       │
│ Cinder Controller + Cinder Volume                      │
│ 预估时间: 10-15分钟                                      │
├─────────────────────────────────────────────────────────┤
│ 阶段 5: 计算节点                                         │
│ Nova Compute + Neutron Compute Agent                   │
│ 预估时间: 10-20分钟/节点                                 │
├─────────────────────────────────────────────────────────┤
│ 阶段 4: 核心服务                                         │
│ Glance + Placement + Nova Controller + Neutron         │
│ 预估时间: 15-25分钟                                      │
├─────────────────────────────────────────────────────────┤
│ 阶段 3: 认证服务                                         │
│ Keystone (身份认证和服务目录)                            │
│ 预估时间: 5-10分钟                                       │
├─────────────────────────────────────────────────────────┤
│ 阶段 2: 基础设施                                         │
│ MariaDB + RabbitMQ + Memcached + HAProxy + Keepalived │
│ 预估时间: 10-20分钟                                      │
├─────────────────────────────────────────────────────────┤
│ 阶段 1: 系统准备                                         │
│ 时区、NTP、防火墙、SELinux、YUM源、基础软件包            │
│ 预估时间: 5-10分钟                                       │
└─────────────────────────────────────────────────────────┘
```

---

### 部署模式

项目**自动检测**部署模式，统一入口：

| 模式 | 检测方式 | 适用场景 | 节点要求 |
|------|---------|---------|---------|
| **单节点** | `enable_ha: false` | 测试/开发/演示 | 1个节点 |
| **HA 集群** | `enable_ha: true` | 生产环境 | 3+个控制节点 |

**配置位置**：`inventory/group_vars/all.yml`

```yaml
# 启用 HA 模式
enable_ha: true

# HA 模式时的 VIP 配置
vip_address: 192.168.10.100
```

### 常用部署场景

#### 场景 1：首次完整部署
```bash
# 一次性部署所有组件
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml
```

#### 场景 2：故障恢复
```bash
# 某个阶段失败，单独重试该阶段
ansible-playbook -i inventory/hosts playbooks/deployment/04-core-services.yml

# 使用 verbose 模式查看详细错误
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml -vvv
```

#### 场景 3：增量部署
```bash
# 只部署新增的计算节点
ansible-playbook -i inventory/hosts playbooks/deployment/05-compute.yml \
  --limit compute03

# 只更新某个服务
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml \
  --tags horizon
```

#### 场景 4：测试环境快速部署
```bash
# 跳过可选服务，加快部署速度
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml \
  --skip-tags stage7
```

---

## 🛠️ 运维管理

### 环境初始化

部署完成后，使用初始化脚本创建基础资源：

```bash
cd scripts/初始化环境资源
bash init-openstack-env.sh
```

**自动创建**：
- ✅ Flavor (tiny/small/medium/large)
- ✅ CentOS 7 镜像
- ✅ 外部网络和子网
- ✅ 租户网络和子网
- ✅ 路由器连接
- ✅ 安全组规则 (SSH/ICMP/HTTP等)
- ✅ SSH 密钥对

### 环境测试

全面测试所有 OpenStack 服务：

```bash
cd scripts/测试环境
bash test-openstack-all.sh
```

**测试内容**：
- ✅ Keystone 认证
- ✅ Glance 镜像服务
- ✅ Nova 计算服务
- ✅ Neutron 网络服务
- ✅ Cinder 块存储
- ✅ 实例创建和连接

### 清理管理

#### 完整清理

```bash
# 一键卸载所有 OpenStack 组件
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml
```

**特点**：
- ✅ 自动检测单节点/HA 模式
- ✅ 20秒确认时间，防止误操作
- ✅ 按正确顺序清理所有组件
- ✅ 详细的清理报告和日志

#### 部分清理

```bash
# 只清理特定服务
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml \
  --tags nova,neutron

# 跳过某些服务
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml \
  --skip-tags swift,heat
```

#### 资源清理

```bash
# 清理 OpenStack 资源（实例、卷、网络等）
cd scripts/清理资源
bash cleanup-openstack-resources.sh
```

📖 **详细说明**：[清理指南](playbooks/cleanup/CLEANUP_GUIDE.md)

### 服务检查

```bash
# 检查所有服务状态
source /root/admin-openrc
openstack service list
openstack compute service list
openstack network agent list
openstack volume service list

# 检查节点服务
ansible all -i inventory/hosts -m shell \
  -a "systemctl status openstack-nova-compute"

# 查看服务日志
journalctl -u openstack-nova-compute -n 100 --no-pager
```

---

## 🔧 故障排查

### 快速诊断

```bash
# 检查 Ansible 连接
ansible all -i inventory/hosts -m ping

# 检查配置语法
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml --syntax-check

# 模拟运行（不实际执行）
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml --check

# 列出所有任务
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml --list-tasks

# 列出所有标签
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml --list-tags
```

### 常见问题

#### 问题 1：某个阶段失败

**解决方案**：
```bash
# 1. 查看详细错误信息
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml -vvv

# 2. 检查相关节点的日志
ssh controller01 "journalctl -u <service_name> -n 100"

# 3. 单独重新运行失败的阶段
ansible-playbook -i inventory/hosts playbooks/deployment/0X-xxx.yml
```

#### 问题 2：MariaDB 集群问题

📖 **详细排查**：[MariaDB 故障排查指南](roles/mariadb/TROUBLESHOOTING.md)

**常见问题**：
- 密码设置失败
- 集群初始化失败
- 节点连接超时
- 认证问题
- 集群脑裂

#### 问题 3：Horizon 无法访问

**检查项**：
```bash
# 检查 Apache 状态
systemctl status httpd

# 检查配置
httpd -t

# 查看错误日志
tail -100 /var/log/httpd/error_log
```

#### 问题 4：服务端点无法访问

**检查项**：
```bash
# 检查端点配置
openstack endpoint list

# 检查防火墙
firewall-cmd --list-all

# 检查端口监听
netstat -tunlp | grep <port>
```


---

## 📚 文档中心

### 核心文档

| 文档 | 说明 | 重要性 |
|------|------|--------|
| **[部署说明.md](playbooks/deployment/部署说明.md)** | 7阶段部署详细指南 | ⭐⭐⭐⭐⭐ |
| **[CLEANUP_GUIDE.md](playbooks/cleanup/CLEANUP_GUIDE.md)** | 清理指南和最佳实践 | ⭐⭐⭐⭐ |
| **[高可用部署完整手册.md](docs/高可用部署完整手册.md)** | HA 集群部署说明 | ⭐⭐⭐⭐ |

### 角色文档

| 角色 | 文档 | 说明 |
|------|------|------|
| **mariadb** | [TROUBLESHOOTING.md](roles/mariadb/TROUBLESHOOTING.md) | MariaDB 故障排查 ⭐ |
| **octavia** | [OCTAVIA_FLAT_NETWORK.md](OCTAVIA_FLAT_NETWORK.md) | Octavia Flat 网络配置 ⭐ |
| **octavia** | [OCTAVIA_NEUTRON_CONFIG.md](OCTAVIA_NEUTRON_CONFIG.md) | Octavia Neutron 配置说明 |
| **horizon** | [各配置说明.md](roles/horizon/) | Horizon 配置和故障修复 |
| **其他服务** | 各 role/README.md | 服务配置说明 |

### 工具文档

| 工具 | 文档 | 功能 |
|------|------|------|
| **初始化脚本** | [使用指南](scripts/初始化环境资源/) | 创建基础资源 |
| **测试脚本** | [使用指南](scripts/测试环境/) | 全面功能测试 |
| **Heat 模板** | [Heat使用指南.md](docs/Heat使用指南.md) | 编排服务使用 |

### 配置文档

| 文档 | 说明 |
|------|------|
| **[SSH免密配置说明.md](docs/SSH免密配置说明.md)** | SSH 配置指南 |
| **inventory/hosts** | 主机清单配置示例 |
| **group_vars/all.yml** | 全局变量配置示例 |

---

## 📝 版本说明

### v3.0 (2025-10-29) - 重大架构升级 🎉

#### 🚀 部署架构重构
- ✅ **7阶段模块化部署** - 清晰的职责划分，独立可执行
- ✅ **统一入口** - `site.yml` 自动编排所有阶段
- ✅ **智能适配** - 自动检测单节点/HA 模式
- ✅ **灵活控制** - 支持完整/分阶段/标签部署
- ✅ **故障恢复** - 失败阶段可单独重试

#### 🗑️ 清理架构优化
- ✅ **统一清理** - 单个 `cleanup.yml` 支持所有模式
- ✅ **代码简化** - 减少 50% 代码量
- ✅ **自动适配** - 根据部署模式自动选择清理策略

#### 💾 MariaDB Role 重构
- ✅ **任务重组** - 模块化任务结构
- ✅ **认证简化** - 统一认证逻辑
- ✅ **集群优化** - 改进集群初始化流程
- ✅ **文档完善** - 详细的故障排查指南

#### 📖 文档体系完善
- ✅ **部署说明.md** - 7阶段详细指南
- ✅ **CLEANUP_GUIDE.md** - 完整清理说明
- ✅ **TROUBLESHOOTING.md** - 故障排查手册
- ✅ **README.md** - 全新的项目文档

#### 🌟 用户体验提升
- ✅ 清晰的阶段划分和进度可视化
- ✅ 详细的时间估算和验证步骤
- ✅ 完整的示例和常用场景
- ✅ 丰富的故障排查指导

### v2.x
- 原有分散式部署结构
- 独立的 HA 和单节点清理文件
- 基础的文档支持

---

## 🤝 贡献与支持

### 贡献方式
欢迎通过以下方式贡献：
- 🐛 提交 Bug 报告
- 💡 提出新功能建议
- 📖 改进文档
- 🔧 提交代码改进

### 贡献流程
1. Fork 本项目
2. 创建特性分支 (`git checkout -b feature/AmazingFeature`)
3. 提交更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 开启 Pull Request

### 代码规范
- ✅ 遵循 Ansible 最佳实践
- ✅ 保持代码简洁易读
- ✅ 添加必要的注释
- ✅ 更新相关文档
- ✅ 测试后再提交

---

## 💬 获取帮助

### 文档资源
- 📖 [7阶段部署说明](playbooks/deployment/部署说明.md)
- 📖 [清理指南](playbooks/cleanup/CLEANUP_GUIDE.md)
- 📖 [MariaDB 故障排查](roles/mariadb/TROUBLESHOOTING.md)
- 📖 [高可用部署手册](docs/高可用部署完整手册.md)

### 问题反馈
- 💬 提交 [Issue](../../issues)
- 🔧 发起 [Pull Request](../../pulls)
- 📧 联系维护者

---

## 📄 许可证

本项目采用 **MIT License** 开源协议

---

## 🎉 致谢

感谢所有贡献者和使用者的支持！

---

<div align="center">

### 项目信息

**状态**：✅ 生产环境验证  
**版本**：v3.0  
**更新**：2025-10-29  
**维护**：活跃维护中

---

**如果这个项目对你有帮助，请给一个 ⭐ Star！**

</div>
