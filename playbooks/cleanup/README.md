# OpenStack 清理剧本使用指南

本目录包含完整的 OpenStack 清理工具集，提供安全、灵活的环境清理方案。

## ⚠️ 重要警告

**清理剧本将会删除：**
- ❌ 所有 OpenStack 服务和软件包
- ❌ 所有配置文件和日志
- ❌ 所有数据库和数据
- ❌ 所有虚拟机、卷、网络资源
- ❌ 所有网络配置（网桥、命名空间）

**⚠️  数据删除后无法恢复！请务必先备份！**

---

## 📋 清理工具集

```
playbooks/cleanup/
├── README.md                      # 本文件 - 概述
├── CLEANUP_GUIDE.md               # 📖 完整使用指南（推荐阅读）
├── QUICK_REFERENCE.md             # ⚡ 快速参考卡片
├── 使用示例.md                     # 中文使用示例
├── 快速参考.md                     # 中文快速参考
│
├── pre-cleanup-check.yml          # 🔍 清理前安全检查
├── backup-before-cleanup.yml      # 💾 数据备份
├── cleanup-data-only.yml          # 🗑️  仅清理数据（保留服务）
├── cleanup-simple.yml             # 🧹 简单模式完整清理
├── cleanup-ha.yml                 # 🧹 高可用模式完整清理
└── verify-cleanup.yml             # ✅ 验证清理结果
```

---

## 🚀 快速开始

### 推荐清理流程（4 步）

```bash
# 步骤 1: 安全检查
ansible-playbook -i inventory/hosts playbooks/cleanup/pre-cleanup-check.yml

# 步骤 2: 备份数据
ansible-playbook -i inventory/hosts playbooks/cleanup/backup-before-cleanup.yml

# 步骤 3: 执行清理
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml

# 步骤 4: 验证结果
ansible-playbook -i inventory/hosts playbooks/cleanup/verify-cleanup.yml
```

### 仅清理数据（保留服务）

```bash
# 适用于快速重置环境
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-data-only.yml
```

---

## 📚 详细文档

- **[完整使用指南](CLEANUP_GUIDE.md)** - 详细的清理指南和故障排查 📖
- **[快速参考卡片](QUICK_REFERENCE.md)** - 常用命令速查 ⚡
- **[使用示例](使用示例.md)** - 中文使用示例
- **[快速参考](快速参考.md)** - 中文快速参考

---

## 🚀 使用方法

### 1. 简单模式清理

适用于使用 `site.yml` 部署的简单模式环境。

#### 安全完整清理（推荐）

```bash
# 1. 检查环境安全性
ansible-playbook -i inventory/hosts playbooks/cleanup/pre-cleanup-check.yml

# 2. 备份重要数据
ansible-playbook -i inventory/hosts playbooks/cleanup/backup-before-cleanup.yml

# 3. 执行清理
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml

# 4. 验证清理结果
ansible-playbook -i inventory/hosts playbooks/cleanup/verify-cleanup.yml
```

#### 快速清理（跳过备份）

```bash
# 清理所有 OpenStack 服务和基础设施
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml
```

#### 部分清理（使用 tags）

```bash
# 只清理 OpenStack 应用服务（保留基础设施）
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml \
  --tags "horizon,heat,cinder,neutron,nova,glance,keystone"

# 只清理某个特定服务
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml \
  --tags "nova"

# 只清理基础设施服务
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml \
  --tags "memcached,rabbitmq,mariadb"
```

---

### 2. 高可用模式清理

适用于使用 `site-ha.yml` 部署的高可用模式环境。

#### 完整清理

```bash
# 清理所有 OpenStack HA 服务、基础设施和负载均衡
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml
```

#### 部分清理（使用 tags）

```bash
# 只清理 OpenStack 应用服务（保留基础设施和负载均衡）
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml \
  --tags "horizon,heat,cinder,neutron,nova,glance,keystone"

# 只清理负载均衡和高可用服务
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml \
  --tags "haproxy,keepalived"

# 只清理集群服务
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml \
  --tags "rabbitmq,mariadb"
```

---

## 📊 清理顺序

### 简单模式清理顺序

1. **OpenStack 应用层**（按依赖关系逆序）
   - Horizon Dashboard
   - Heat 编排服务
   - Cinder 块存储
   - Neutron 网络服务
   - Nova 计算服务
   - Glance 镜像服务
   - Keystone 认证服务

2. **基础设施层**
   - Memcached 缓存
   - RabbitMQ 消息队列
   - MariaDB 数据库

### 高可用模式清理顺序

1. **OpenStack 应用层**（按依赖关系逆序）
   - Horizon Dashboard
   - Heat 编排服务
   - Cinder 块存储（先 Volume 节点，后 Controller）
   - Neutron 网络服务（先 Compute，再 Network，最后 Controller）
   - Nova 计算服务（先 Compute 节点，后 Controller）
   - Glance 镜像服务
   - Keystone 认证服务

2. **基础设施层**
   - Memcached 缓存
   - RabbitMQ 集群
   - MariaDB Galera 集群

3. **负载均衡和高可用层**
   - Keepalived 高可用
   - HAProxy 负载均衡

---

## 🎯 可用的 Tags

### OpenStack 服务 Tags

| Tag | 服务 | 说明 |
|-----|------|------|
| `horizon` | Horizon | Dashboard Web 界面 |
| `dashboard` | Horizon | 同上 |
| `heat` | Heat | 编排服务 |
| `orchestration` | Heat | 同上 |
| `cinder` | Cinder | 块存储服务 |
| `storage` | Cinder | 同上 |
| `neutron` | Neutron | 网络服务 |
| `network` | Neutron | 同上 |
| `nova` | Nova | 计算服务 |
| `compute` | Nova | 同上 |
| `glance` | Glance | 镜像服务 |
| `image` | Glance | 同上 |
| `keystone` | Keystone | 认证服务 |
| `identity` | Keystone | 同上 |

### 基础设施 Tags

| Tag | 服务 | 说明 |
|-----|------|------|
| `memcached` | Memcached | 缓存服务 |
| `cache` | Memcached | 同上 |
| `rabbitmq` | RabbitMQ | 消息队列 |
| `messaging` | RabbitMQ | 同上 |
| `mariadb` | MariaDB | 数据库 |
| `database` | MariaDB | 同上 |

### 高可用 Tags

| Tag | 服务 | 说明 |
|-----|------|------|
| `haproxy` | HAProxy | 负载均衡 |
| `loadbalancer` | HAProxy | 同上 |
| `keepalived` | Keepalived | 高可用 |
| `ha` | Keepalived | 同上 |

---

## 📝 清理步骤详解

### 各服务清理内容

#### 1. Horizon 清理
- 停止 httpd 服务
- 卸载 openstack-dashboard 软件包
- 删除 `/etc/openstack-dashboard` 配置目录
- 删除 `/var/log/horizon` 日志目录

#### 2. Heat 清理
- 停止 Heat API、CFN、Engine 服务
- 卸载 openstack-heat-* 软件包
- 删除 Heat 数据库和用户
- 删除 `/etc/heat` 配置目录

#### 3. Cinder 清理
- 停止 Cinder API、Scheduler、Volume、Backup 服务
- 卸载 openstack-cinder 软件包
- 删除 LVM 卷组 `cinder-volumes`
- 删除 Cinder 数据库和用户
- 删除 `/etc/cinder` 配置目录

#### 4. Neutron 清理
- 停止所有 Neutron 服务
- 清理 Linux Bridge 网桥
- 清理网络命名空间
- 删除 Neutron 数据库和用户
- 删除 `/etc/neutron` 配置目录

#### 5. Nova 清理
- 停止 Nova API、Scheduler、Conductor、Compute 等服务
- 卸载 openstack-nova-* 软件包
- 删除 Nova 相关数据库（nova_api、nova、nova_cell0）
- 删除 `/etc/nova` 配置目录

#### 6. Glance 清理
- 停止 Glance API、Registry 服务
- 卸载 openstack-glance 软件包
- 删除 Glance 数据库和用户
- 删除 `/etc/glance` 和 `/var/lib/glance` 目录

#### 7. Keystone 清理
- 停止 httpd 服务
- 卸载 openstack-keystone 软件包
- 删除 Keystone 数据库和用户
- 删除 `/etc/keystone` 配置目录
- 删除环境变量文件 `/root/admin-openrc`

#### 8. 基础设施服务清理
- **Memcached**: 停止服务并卸载软件包
- **RabbitMQ**: 停止服务、重置节点、删除数据
- **MariaDB**: 停止服务、删除数据库文件

#### 9. 高可用服务清理（仅 HA 模式）
- **Keepalived**: 停止服务、释放 VIP
- **HAProxy**: 停止服务、删除配置

---

## ⚙️ 高级选项

### 跳过确认提示

默认情况下，清理剧本会显示警告信息并等待 10 秒。如果需要自动化执行，可以修改 playbook 中的 `pause` 任务。

### 限制清理范围

```bash
# 只清理控制节点
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml \
  --limit controller

# 只清理计算节点
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml \
  --limit compute
```

### 查看将要执行的操作（检查模式）

```bash
# 不实际执行，只显示将要执行的操作
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml \
  --check
```

---

## 🔍 验证清理结果

清理完成后，可以执行以下命令验证：

### 检查服务状态

```bash
# 检查 OpenStack 服务
systemctl status openstack-*

# 检查基础设施服务
systemctl status mariadb rabbitmq-server memcached

# 检查 HA 服务
systemctl status haproxy keepalived
```

### 检查进程

```bash
# 查找残留进程
ps aux | grep -E "nova|neutron|cinder|glance|keystone|heat|horizon"
```

### 检查配置文件

```bash
# 查找残留配置文件
ls -la /etc/ | grep -E "nova|neutron|cinder|glance|keystone|heat|horizon"
```

### 检查网络配置

```bash
# 检查网桥
ip link show type bridge

# 检查命名空间
ip netns list
```

### 检查 VIP（仅 HA 模式）

```bash
# 检查 VIP 是否已释放
ip addr show | grep 192.168.10.100
```

---

## 🛠️ 故障排查

### 清理失败

如果某些任务失败，可以：

1. **查看详细输出**
```bash
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml -vvv
```

2. **手动清理失败的服务**
```bash
# 强制停止服务
systemctl stop <service_name>
systemctl disable <service_name>

# 强制卸载软件包
yum remove -y <package_name>

# 手动删除文件
rm -rf /etc/<service_name>
```

3. **重新运行清理剧本**
```bash
# 所有清理任务都使用 ignore_errors: yes
# 可以安全地重复执行
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup-simple.yml
```

### 数据库清理失败

如果数据库删除失败：

```bash
# 手动连接 MariaDB
mysql -u root -p

# 查看数据库
SHOW DATABASES;

# 手动删除数据库
DROP DATABASE keystone;
DROP DATABASE glance;
DROP DATABASE nova_api;
DROP DATABASE nova;
DROP DATABASE nova_cell0;
DROP DATABASE neutron;
DROP DATABASE cinder;
DROP DATABASE heat;

# 删除用户
DROP USER 'keystone'@'%';
DROP USER 'glance'@'%';
DROP USER 'nova'@'%';
DROP USER 'neutron'@'%';
DROP USER 'cinder'@'%';
DROP USER 'heat'@'%';
```

### 网络清理失败

如果网络清理失败：

```bash
# 手动删除所有网桥
for bridge in $(ip link show type bridge | grep -oP '^\d+: \K[^:]+'); do
    ip link set $bridge down
    ip link delete $bridge
done

# 手动删除所有命名空间
for ns in $(ip netns list | awk '{print $1}'); do
    ip netns delete $ns
done
```

---

## 📚 相关文档

- [项目结构说明](../../项目结构说明.md)
- [简单模式部署快速参考](../../简单模式部署快速参考.md)
- [高可用模式快速开始](../../高可用模式快速开始.md)
- [OpenStack命令速查表](../../docs/references/OpenStack命令速查表.md)

---

## ⚠️ 最佳实践

1. **备份重要数据**
   - 清理前备份数据库
   - 保存重要的配置文件
   - 导出虚拟机镜像

2. **按顺序清理**
   - 先清理应用层
   - 再清理基础设施层
   - 最后清理负载均衡和 HA 层

3. **使用 tags 进行部分清理**
   - 避免一次性清理所有服务
   - 逐个验证清理结果

4. **清理验证**
   - 清理后检查服务状态
   - 验证配置文件已删除
   - 确认数据库已清空

5. **环境重置**
   - 清理后可以重新部署
   - 确保所有残留已清除
   - 重新配置主机清单

---

## 📞 技术支持

如有问题，请：
1. 查看 Ansible 执行日志
2. 检查各服务的日志文件
3. 提交 Issue 到项目仓库

---

## 🆕 新功能特性（v2.0）

### ✅ 新增清理剧本

1. **pre-cleanup-check.yml** - 清理前安全检查
   - 检测运行中的服务和资源
   - 识别生产环境标记
   - 验证备份状态
   - 评估清理影响

2. **backup-before-cleanup.yml** - 自动备份
   - 备份所有数据库
   - 备份所有配置文件
   - 导出资源清单
   - 生成恢复文档

3. **cleanup-data-only.yml** - 数据清理
   - 仅删除资源和数据
   - 保留服务和配置
   - 支持快速重新初始化

4. **verify-cleanup.yml** - 清理验证
   - 自动验证清理结果
   - 检测残留文件和进程
   - 生成验证报告

### ✅ 功能增强

- ✅ 智能服务检测
- ✅ 进度显示和阶段划分
- ✅ 增强的错误处理
- ✅ 详细的日志输出
- ✅ 完善的文档系统

---

## 📊 清理剧本对比

| 特性 | cleanup-simple | cleanup-ha | cleanup-data-only |
|------|---------------|------------|-------------------|
| **删除服务** | ✅ | ✅ | ❌ |
| **删除配置** | ✅ | ✅ | ❌ |
| **删除数据** | ✅ | ✅ | ✅ |
| **删除资源** | ✅ | ✅ | ✅ |
| **清理基础设施** | ✅ | ✅ | ❌ |
| **清理 HA 组件** | ❌ | ✅ | ❌ |
| **重新部署** | 需要完整部署 | 需要完整部署 | 直接运行 site.yml |

---

**版本**: 2.0  
**更新日期**: 2025-10-28  
**维护者**: OpenStack Ansible Team  
**状态**: ✅ Production Ready
