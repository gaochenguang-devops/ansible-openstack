# OpenStack Ansible 自动化部署

基于 Ansible 的 OpenStack 自动化部署项目，支持简单模式和高可用模式两种部署方式，提供完整的生命周期管理工具。

## ⭐ 核心特性

### 部署能力
- ✅ **多版本支持**: Queens、Rocky、Stein、Train、Ussuri、Victoria、Wallaby（7个版本）
- ✅ **双模式部署**: 简单模式（测试/开发）+ 高可用模式（生产环境）
- ✅ **分层架构**: 支持基础设施层、控制层、计算层、网络层、存储层独立部署
- ✅ **高可用支持**: HAProxy + Keepalived + MariaDB Galera + RabbitMQ 集群

### 自动化工具
- ✅ **一键初始化**: 自动创建 Flavor、镜像、网络、安全组、密钥对等基础资源 ⭐
- ✅ **全面测试**: 自动测试所有 OpenStack 服务功能 ⭐
- ✅ **资源清理**: 一键清理所有 OpenStack 资源

### 文档与工具
- ✅ **完整文档**: 部署手册、命令速查表、故障排查指南
- ✅ **12个 Roles**: 模块化设计，符合 Ansible 最佳实践
- ✅ **生产就绪**: 经过测试验证，可用于生产环境

## 环境要求

- **操作系统**: CentOS 7.9
- **Ansible 版本**: 2.6.19
- **Python 版本**: 2.7+
- **网络要求**: 每个节点需要 2 块网卡
  - **ens36**: 管理网络 (192.168.10.0/24)
  - **ens33**: 业务网络 (192.168.200.0/24)
- **最小硬件要求**:
  - 控制节点: 4 vCPU, 8GB RAM, 100GB 磁盘, **2块网卡**
  - 计算节点: 4 vCPU, 8GB RAM, 100GB 磁盘, **2块网卡**
  - 网络节点: 2 vCPU, 4GB RAM, 50GB 磁盘

## 支持的 OpenStack 版本

- Queens
- Rocky
- Stein
- Train (默认)
- Ussuri
- Victoria
- Wallaby

## 部署架构

项目支持两种部署架构：

### 1. 简单部署（单节点/小型环境）
- 使用 `site.yml` + `inventory/hosts`
- 所有服务部署在少量节点上
- 适合测试、开发、学习环境

### 2. 高可用部署（生产环境）
- 使用 `site-ha.yml` + `inventory/hosts.ha`
- 服务分层部署在不同节点
- 支持负载均衡、故障转移
- 适合生产环境

详细说明请参考：
- [部署架构说明](docs/guides/部署架构说明.md)
- [高可用部署指南](docs/guides/高可用部署指南.md)
- [配置说明](docs/guides/配置说明.md)
- [项目结构说明](PROJECT_STRUCTURE.md) 📁

## 📁 项目结构

```
ansible-openstack/
├── 📄 README.md                     # 本文件 - 项目概况
├── 📄 项目结构说明.md                # 详细的项目结构说明
├── 📄 简单模式部署快速参考.md         # 简单模式快速参考
├── 📄 高可用模式快速开始.md           # 高可用模式快速开始
│
├── 📁 playbooks/deployment/         # 部署剧本
│   ├── site.yml                    # 简单部署主剧本
│   ├── site-ha.yml                 # 高可用部署主剧本
│   └── deploy-*.yml                # 分层部署剧本
│
├── 📁 scripts/                      # 自动化脚本
│   ├── 初始化环境资源/              # 一键初始化脚本 ⭐
│   ├── 测试环境/                    # 全面测试脚本 ⭐
│   └── 清理资源/                    # 资源清理脚本
│
├── 📁 inventory/                    # 主机清单
│   ├── hosts                       # 简单模式主机清单
│   ├── hosts.ha                    # 高可用模式主机清单
│   └── group_vars/                 # 主机组变量
│
├── 📁 roles/                        # 12个 Ansible Roles
│   ├── haproxy/                    # HAProxy 负载均衡
│   ├── keepalived/                 # Keepalived 高可用
│   ├── mariadb/                    # MariaDB Galera 集群
│   ├── rabbitmq/                   # RabbitMQ 集群
│   ├── keystone/glance/nova/       # OpenStack 核心服务
│   ├── neutron/cinder/horizon/     # OpenStack 扩展服务
│   └── ...
│
└── 📁 docs/                         # 文档
    ├── 高可用部署完整手册.md        # 高可用部署手册 ⭐
    ├── 服务支持列表.md              # 服务支持列表
    └── references/                 # 参考文档
        ├── OpenStack命令速查表.md   # 命令速查 ⭐
        └── Keystone命令详解.md      # Keystone详解 ⭐
```

**详细说明**: 查看 [项目结构说明.md](项目结构说明.md) 📁

## 🚀 快速开始

### 简单模式（推荐新手）

适合测试、开发、学习环境：

```bash
# 1. 配置主机清单
vim inventory/hosts

# 2. 配置全局变量（可选）
vim inventory/group_vars/all.yml

# 3. 执行部署
ansible-playbook playbooks/deployment/site.yml

# 4. 初始化环境（创建基础资源）⭐
bash scripts/初始化环境资源/init-openstack-env.sh

# 5. 测试环境 ⭐
bash scripts/测试环境/test-openstack-all.sh
```

**详细指南**: [简单模式部署快速参考.md](简单模式部署快速参考.md)

### 高可用模式（生产环境）

适合生产环境，支持负载均衡和故障转移：

```bash
# 1. 配置高可用主机清单
vim inventory/hosts.ha

# 2. 启用高可用模式
vim inventory/group_vars/all.yml
# 设置: enable_ha: true

# 3. 执行高可用部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml

# 或分层部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml
```

**详细指南**: [高可用模式快速开始.md](高可用模式快速开始.md) | [高可用部署完整手册.md](docs/高可用部署完整手册.md) ⭐

## 📋 配置说明

### 1. 主机清单配置

编辑 `inventory/hosts` 文件，配置您的主机信息：

```ini
[controller]
controller01 ansible_host=192.168.10.10 ansible_user=root

[compute]
compute01 ansible_host=192.168.10.20 ansible_user=root
compute02 ansible_host=192.168.10.21 ansible_user=root

[storage]
storage01 ansible_host=192.168.10.40 ansible_user=root

[openstack:children]
controller
compute
storage
```

**注意**: 
- 使用管理网络 IP (192.168.10.x)
- Neutron 网络服务自动部署在 controller 和 compute 节点上

### 2. 配置变量

编辑 `group_vars/all.yml` 文件，根据您的环境修改配置：

- **OpenStack 版本**: 修改 `openstack_release` 变量
- **网络配置**: 修改 IP 地址和网络段
- **密码配置**: 修改各服务的密码（生产环境请使用强密码）

### 3. 执行部署

```bash
# 测试连接
ansible all -m ping

# 简单部署（单节点/小型环境）
ansible-playbook playbooks/deployment/site.yml

# 高可用部署（生产环境）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml

# 分层部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-compute.yml

# 仅部署特定服务
ansible-playbook playbooks/deployment/site.yml --tags keystone
ansible-playbook playbooks/deployment/site.yml --tags glance
ansible-playbook playbooks/deployment/site.yml --tags nova
```

### 4. 验证部署

登录控制节点，执行以下命令验证：

```bash
# 加载环境变量
source /root/admin-openrc

# 查看服务状态
openstack service list
openstack endpoint list
openstack compute service list
openstack network agent list
openstack volume service list
```

## 配置说明

### OpenStack 版本切换

在 `group_vars/all.yml` 中修改 `openstack_release` 变量：

```yaml
openstack_release: train  # 修改为所需版本
```

### 网络配置

- **management_network**: 管理网络，用于 OpenStack 服务间通信
- **provider_network**: 外部网络，用于虚拟机访问外部网络
- **overlay_network**: 租户网络，用于虚拟机间通信

### 密码配置

**重要**: 生产环境请修改所有默认密码！建议使用 Ansible Vault 加密敏感信息：

```bash
ansible-vault encrypt group_vars/all.yml
ansible-playbook site.yml --ask-vault-pass
```

## 角色说明

### common
- 配置 YUM 源
- 安装基础软件包
- 配置 NTP 时间同步
- 配置主机名和 hosts 文件
- 禁用 SELinux 和防火墙

### mariadb
- 安装 MariaDB/Galera 集群
- 配置数据库
- 创建 OpenStack 数据库和用户

### rabbitmq
- 安装 RabbitMQ 消息队列
- 配置用户和权限

### memcached
- 安装 Memcached 缓存服务
- 配置监听地址

### keystone
- 安装 Keystone 认证服务
- 配置数据库和端点
- 创建域、项目、用户和角色

### glance
- 安装 Glance 镜像服务
- 配置存储后端
- 注册服务和端点

### nova
- 安装 Nova 计算服务
- 配置控制节点和计算节点
- 配置 Placement API

### neutron
- 安装 Neutron 网络服务
- 配置网络代理
- 配置 OVS/Linux Bridge

### cinder
- 安装 Cinder 块存储服务
- 配置控制节点和存储节点
- 支持 LVM、NFS、Ceph 后端
- 配置卷备份服务（可选）

### heat
- 安装 Heat 编排服务
- 支持 HOT 和 CloudFormation 模板
- 提供基础设施即代码（IaC）功能
- 自动化资源编排和管理

### horizon
- 安装 Horizon Dashboard Web 界面
- 配置 Apache WSGI
- 集成所有 OpenStack 服务
- 提供图形化管理界面

## 故障排查

### 查看日志

```bash
# Ansible 日志
tail -f /var/log/ansible.log

# OpenStack 服务日志
tail -f /var/log/keystone/keystone.log
tail -f /var/log/nova/nova-api.log
tail -f /var/log/neutron/server.log
tail -f /var/log/cinder/cinder-api.log
```

### 常见问题

1. **数据库连接失败**: 检查 MariaDB 服务状态和防火墙配置
2. **服务无法启动**: 检查配置文件语法和日志文件
3. **网络不通**: 检查网络配置和 OVS/Bridge 状态

## 维护操作

### 备份

```bash
# 备份数据库
mysqldump --all-databases > openstack_backup.sql

# 备份配置文件
tar -czf openstack_config_backup.tar.gz /etc/keystone /etc/nova /etc/neutron /etc/glance /etc/cinder
```

### 更新

```bash
# 更新特定服务
ansible-playbook site.yml --tags keystone

# 滚动更新计算节点
ansible-playbook site.yml --tags nova --limit compute01
```

## 📚 完整文档

### 快速开始
- 📄 [简单模式部署快速参考.md](简单模式部署快速参考.md) - 简单模式完整指南
- 📄 [高可用模式快速开始.md](高可用模式快速开始.md) - 高可用模式快速开始
- 📄 [docs/高可用部署完整手册.md](docs/高可用部署完整手册.md) ⭐ - 高可用完整手册

### 项目信息
- 📄 [项目结构说明.md](项目结构说明.md) 📁 - 详细的项目结构说明
- 📄 [docs/服务支持列表.md](docs/服务支持列表.md) - OpenStack 服务支持列表
- 📄 [docs/Ceph版本映射表.md](docs/Ceph版本映射表.md) - Ceph 版本对照表

### 命令参考
- 📄 [docs/references/OpenStack命令速查表.md](docs/references/OpenStack命令速查表.md) ⭐ - 常用命令速查
- 📄 [docs/references/Keystone命令详解.md](docs/references/Keystone命令详解.md) ⭐ - Keystone 完整命令
- 📄 [docs/references/LinuxBridge网络命令参考.md](docs/references/LinuxBridge网络命令参考.md) - 网络命令参考

### 脚本使用
- 📄 [scripts/初始化环境资源/环境初始化脚本使用指南.md](scripts/初始化环境资源/环境初始化脚本使用指南.md) ⭐
- 📄 [scripts/测试环境/测试脚本使用指南.md](scripts/测试环境/测试脚本使用指南.md) ⭐

## 🌐 网络架构

### 简单模式
- **管理网络** (ens36): 192.168.10.0/24 - OpenStack 服务通信
- **业务网络** (ens33): 192.168.200.0/24 - 虚拟机外网访问
- **租户网络** (VXLAN): 10.0.0.0/24 - 虚拟机间通信

### 高可用模式
- **VIP**: 192.168.10.100 - 虚拟 IP（HAProxy + Keepalived）
- **HAProxy**: 负载均衡所有 OpenStack API
- **Keepalived**: VIP 自动漂移和故障转移
- **MariaDB Galera**: 3节点数据库集群
- **RabbitMQ**: 3节点消息队列集群

详细说明: [docs/高可用部署完整手册.md](docs/高可用部署完整手册.md)

## 🎯 版本选择

| 场景 | 推荐版本 | 说明 |
|------|---------|------|
| 生产环境 | **Train** | 稳定可靠，功能完善，推荐 |
| 测试环境 | Train / Ussuri | 平衡稳定性和新功能 |
| 学习环境 | Train | 文档丰富，易上手 |
| 最新功能 | Victoria / Wallaby | 最新特性，适合探索 |

**支持版本**: Queens、Rocky、Stein、Train、Ussuri、Victoria、Wallaby

详细对比: [docs/服务支持列表.md](docs/服务支持列表.md)

## 🛠️ 自动化工具

### 环境初始化 ⭐

一键创建 OpenStack 基础资源：

```bash
bash scripts/初始化环境资源/init-openstack-env.sh
```

自动创建：
- ✅ Flavor (tiny/small/medium/large)
- ✅ 镜像 (CirrOS/Ubuntu/CentOS)
- ✅ 网络 (外部网络/内部网络)
- ✅ 安全组规则 (SSH/ICMP/HTTP/HTTPS)
- ✅ 密钥对

### 全面测试 ⭐

自动测试所有 OpenStack 服务：

```bash
bash scripts/测试环境/test-openstack-all.sh
```

测试内容：
- ✅ Keystone 认证
- ✅ Glance 镜像服务
- ✅ Neutron 网络服务
- ✅ Nova 计算服务
- ✅ Cinder 存储服务
- ✅ 虚拟机创建和连接

### 资源清理

清理所有 OpenStack 资源：

```bash
bash scripts/清理资源/cleanup-openstack-resources.sh
```

## 🔧 命令速查

```bash
# 查看服务状态
openstack service list
openstack compute service list
openstack network agent list
openstack volume service list

# 查看资源
openstack server list
openstack network list
openstack volume list
openstack image list
```

**完整命令**: [docs/references/OpenStack命令速查表.md](docs/references/OpenStack命令速查表.md) ⭐

## 🧹 环境清理

### 资源清理（推荐）

只清理 OpenStack 资源，保留服务：

```bash
bash scripts/清理资源/cleanup-openstack-resources.sh
```

清理内容：虚拟机、卷、网络、镜像、安全组、密钥对等

### 服务完全清理（谨慎使用）

删除所有 OpenStack 服务、数据库和配置：

#### 简单模式清理

```bash
# 完整清理所有服务
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml

# 只清理 OpenStack 服务，保留基础设施
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml \
  --tags "horizon,heat,cinder,neutron,nova,glance,keystone"
```

#### 高可用模式清理

```bash
# 完整清理所有 HA 服务
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml

# 只清理 OpenStack 服务，保留基础设施和负载均衡
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml \
  --tags "horizon,heat,cinder,neutron,nova,glance,keystone"
```

⚠️ **警告**: 此操作会删除所有数据，不可恢复！

**详细说明**: [清理剧本使用指南](playbooks/cleanup/README.md) 📖

## 许可证

MIT License

## 贡献

欢迎提交 Issue 和 Pull Request！

## 联系方式

如有问题，请提交 Issue 或联系维护者。

---

**项目版本**: 2.1  
**文档版本**: 2.1  
**更新日期**: 2024-10-23  
**维护者**: OpenStack Ansible Team

**快速链接**:
- 📁 [项目结构说明](项目结构说明.md)
- 📖 [简单模式部署](简单模式部署快速参考.md)
- 📖 [高可用模式部署](高可用模式快速开始.md)
- ⭐ [高可用完整手册](docs/高可用部署完整手册.md)
- ⭐ [命令速查表](docs/references/OpenStack命令速查表.md)
