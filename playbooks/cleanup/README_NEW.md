# OpenStack Cleanup Playbooks

## 清理剧本说明

已将清理剧本统一为**单个自适应文件**，自动检测并支持单节点和 HA 模式。

```
playbooks/cleanup/
├── cleanup.yml           # 统一清理剧本（推荐使用）
├── CLEANUP_GUIDE.md      # 详细清理指南
├── cleanup-simple.yml    # 旧版：单节点清理（已弃用）
└── cleanup-ha.yml        # 旧版：HA 清理（已弃用）
```

---

## ⚠️ 重要警告

**此操作将完全删除所有 OpenStack 相关内容！**

包括但不限于：
- 所有虚拟机、卷、网络、镜像
- 所有服务配置文件和数据库
- 所有服务软件包
- HA 组件（如果是 HA 模式）

**此操作不可逆！请务必先备份重要数据！**

---

## 快速使用

### 完整清理

```bash
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml
```

执行流程：
1. 显示警告信息
2. 等待 20 秒确认（可按 Ctrl+C 然后 A 中止）
3. 清理 OpenStack 服务
4. 清理基础设施服务
5. 清理 HA 组件（如果启用）
6. 显示完成信息

### 部分清理

```bash
# 只清理特定服务
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml \
  --tags mariadb,rabbitmq

# 跳过某些服务
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml \
  --skip-tags swift,heat
```

---

## 清理顺序

### 阶段 1: OpenStack 服务
```
Swift → Horizon → Heat → Cinder → Neutron → Nova → Glance → Keystone
```

### 阶段 2: 基础设施服务
```
Memcached → RabbitMQ → MariaDB
```

### 阶段 3: HA 组件（仅 HA 模式）
```
Keepalived → HAProxy
```

---

## 主要特性

✅ **自动适应** - 自动检测 HA 或单节点模式  
✅ **安全确认** - 20 秒等待时间，防止误操作  
✅ **灵活清理** - 支持完整或部分清理  
✅ **详细报告** - 显示清理进度和结果  
✅ **错误容忍** - 即使部分任务失败也能继续  

---

## 清理前检查

```bash
# 1. 备份数据库
mysqldump -u root -p --all-databases > openstack_backup.sql

# 2. 备份配置
tar czf openstack_configs.tar.gz /etc/{keystone,glance,nova,neutron,cinder}

# 3. 导出资源列表
source /root/admin-openrc
openstack server list -f json > servers.json
openstack volume list -f json > volumes.json
openstack network list -f json > networks.json
```

---

## 清理后验证

```bash
# 检查残留进程
ps aux | grep -E "nova|neutron|glance|cinder|keystone"

# 检查服务状态
systemctl list-units --all | grep openstack

# 检查软件包
rpm -qa | grep -E "openstack|nova|neutron"

# 检查配置文件
ls /etc/{keystone,glance,nova,neutron,cinder} 2>/dev/null

# 检查 VIP（HA 模式）
ip addr show | grep <vip_address>
```

---

## 可用标签

| 标签 | 作用 |
|------|------|
| `swift` | Swift 对象存储 |
| `horizon` | Horizon 仪表板 |
| `heat` | Heat 编排服务 |
| `cinder` | Cinder 块存储 |
| `neutron` | Neutron 网络服务 |
| `nova` | Nova 计算服务 |
| `glance` | Glance 镜像服务 |
| `keystone` | Keystone 认证服务 |
| `memcached` | Memcached 缓存 |
| `rabbitmq` | RabbitMQ 消息队列 |
| `mariadb` | MariaDB 数据库 |
| `keepalived` | Keepalived 高可用 |
| `haproxy` | HAProxy 负载均衡 |

---

## 使用示例

### 示例 1：只清理 OpenStack 服务（保留基础设施）

```bash
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml \
  --tags keystone,glance,nova,neutron,cinder,heat,horizon
```

### 示例 2：只清理基础设施

```bash
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml \
  --tags mariadb,rabbitmq,memcached
```

### 示例 3：清理单个服务

```bash
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml \
  --tags nova
```

### 示例 4：详细输出

```bash
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml -vvv
```

---

## 故障排查

### 清理失败

```bash
# 查看详细错误
ansible-playbook -i inventory/hosts playbooks/cleanup/cleanup.yml -vvv

# 手动停止服务
ansible all -i inventory/hosts -m shell -a "systemctl stop <service>" -b

# 强制删除进程
ansible all -i inventory/hosts -m shell -a "pkill -9 <process>" -b
```

### 手动清理（紧急情况）

```bash
# 停止所有服务
systemctl stop openstack-* httpd rabbitmq-server mariadb

# 删除软件包
yum remove -y openstack-* python-* rabbitmq-server mariadb-*

# 删除数据和配置
rm -rf /etc/{keystone,glance,nova,neutron,cinder}
rm -rf /var/lib/{keystone,glance,nova,neutron,cinder,mysql,rabbitmq}
```

---

## 清理后重新部署

```bash
# 确认环境已清理
ansible all -i inventory/hosts -m ping

# 重新部署
ansible-playbook -i inventory/hosts playbooks/deployment/site.yml
```

---

## 文档

- 📖 **[CLEANUP_GUIDE.md](CLEANUP_GUIDE.md)** - 详细清理指南（必读）
- 📖 **[../deployment/site.yml](../deployment/site.yml)** - 重新部署
- 📖 **[../deployment/DEPLOYMENT_GUIDE.md](../deployment/DEPLOYMENT_GUIDE.md)** - 部署指南

---

## 旧文件处理

以下旧文件已被 `cleanup.yml` 替代，建议归档：

```bash
mkdir deprecated
mv cleanup-simple.yml cleanup-ha.yml deprecated/
```

---

## 版本信息

- **当前版本**: 2.0
- **更新日期**: 2025-10-29
- **重大变更**: 统一为单个清理剧本
- **状态**: ✅ 生产就绪

---

## 获取帮助

- 📖 阅读 [CLEANUP_GUIDE.md](CLEANUP_GUIDE.md)
- 💬 提交 Issue 反馈问题
- 🔧 提交 Pull Request 贡献代码
