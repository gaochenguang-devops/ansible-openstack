# OpenStack 清理剧本

## ⚠️ 重要警告

**清理剧本将会删除：**
- ❌ 所有 OpenStack 服务和软件包
- ❌ 所有配置文件和日志  
- ❌ 所有数据库和数据
- ❌ 所有虚拟机、卷、网络资源
- ❌ 高可用组件（HAProxy、Keepalived、VIP）

**数据删除后无法恢复！请务必先备份重要数据！**

---

## 📋 清理剧本列表

本目录包含两个清理剧本，分别对应不同的部署模式：

| 文件 | 说明 | 适用场景 |
|------|------|---------|
| `cleanup-simple.yml` | 简单模式清理 | All-in-One 单节点部署 |
| `cleanup-ha.yml` | 高可用模式清理 | HA 集群多节点部署 |

---

## 🚀 使用方法

### 1. 简单模式清理

清理使用 `inventory/hosts.simple` 部署的 All-in-One 环境：

```bash
# 完整清理
ansible-playbook -i inventory/hosts.simple playbooks/cleanup/cleanup-simple.yml

# 说明：
# - 20 秒确认时间，按 Ctrl+C 然后 'A' 可中止
# - 自动清理所有服务和基础设施
```

**清理顺序：**
1. OpenStack 服务：Horizon → Heat → Cinder → Neutron → Nova → Glance → Keystone
2. 基础设施：Memcached → RabbitMQ → MariaDB

---

### 2. 高可用模式清理

清理使用 `inventory/hosts.ha` 部署的高可用集群环境：

```bash
# 完整清理
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml

# 说明：
# - 20 秒确认时间，按 Ctrl+C 然后 'A' 可中止
# - 自动清理所有服务、基础设施和高可用组件
```

**清理顺序：**
1. OpenStack 服务：Horizon → Heat → Cinder → Neutron → Nova → Glance → Keystone
2. 基础设施：Memcached → RabbitMQ Cluster → MariaDB Galera Cluster
3. 高可用组件：Keepalived → HAProxy

---

## 🎯 使用 Tags 部分清理

如果只想清理特定服务，可以使用 tags：

### 只清理 OpenStack 服务（保留基础设施）

```bash
# 简单模式
ansible-playbook -i inventory/hosts.simple playbooks/cleanup/cleanup-simple.yml \
  --tags "horizon,heat,cinder,neutron,nova,glance,keystone"

# 高可用模式
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml \
  --tags "horizon,heat,cinder,neutron,nova,glance,keystone"
```

### 只清理单个服务

```bash
# 只清理 Nova
ansible-playbook -i inventory/hosts.simple playbooks/cleanup/cleanup-simple.yml --tags "nova"

# 只清理 Neutron
ansible-playbook -i inventory/hosts.simple playbooks/cleanup/cleanup-simple.yml --tags "neutron"
```

### 只清理基础设施

```bash
ansible-playbook -i inventory/hosts.simple playbooks/cleanup/cleanup-simple.yml \
  --tags "memcached,rabbitmq,mariadb"
```

### 只清理高可用组件（仅HA模式）

```bash
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml \
  --tags "haproxy,keepalived"
```

---

## 📊 可用的 Tags

### OpenStack 服务
- `horizon`, `dashboard` - Horizon 仪表板
- `heat`, `orchestration` - Heat 编排服务
- `cinder`, `storage` - Cinder 块存储
- `neutron`, `network` - Neutron 网络服务
- `nova`, `compute` - Nova 计算服务
- `glance`, `image` - Glance 镜像服务
- `keystone`, `identity` - Keystone 认证服务

### 基础设施服务
- `memcached`, `cache` - Memcached 缓存
- `rabbitmq`, `messaging` - RabbitMQ 消息队列
- `mariadb`, `database` - MariaDB 数据库

### 高可用组件（仅HA模式）
- `haproxy`, `loadbalancer` - HAProxy 负载均衡
- `keepalived`, `ha` - Keepalived 高可用

---

## ✅ 验证清理结果

清理完成后，可以手动验证：

```bash
# 检查 OpenStack 进程
ps aux | grep -E "openstack|nova|neutron|cinder|glance|keystone|heat|horizon"

# 检查服务状态
systemctl list-units --state=running | grep -E "openstack|nova|neutron|cinder|glance|keystone|heat"

# 检查配置文件
ls -la /etc/ | grep -E "nova|neutron|cinder|glance|keystone|heat|horizon"

# 检查数据库
mysql -u root -p -e "SHOW DATABASES;"

# 检查 VIP（仅HA模式）
ip addr show | grep <your_vip>
```

---

## 🔄 重新部署

清理完成后，如需重新部署：

```bash
# 简单模式重新部署
ansible-playbook -i inventory/hosts.simple playbooks/deployment/site.yml

# 高可用模式重新部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml
```

---

## 💡 注意事项

1. **备份重要数据** - 清理前务必备份重要数据和配置
2. **确认环境** - 确保使用正确的 inventory 文件
3. **停机时间** - 清理过程中服务会完全停止
4. **不可逆操作** - 清理后数据无法恢复
5. **网络配置** - Neutron 清理会删除所有网桥和命名空间
6. **存储数据** - Cinder 清理会删除所有卷组和存储数据

---

## 📚 相关文档

- [部署文档](../deployment/README.md)
- [项目主 README](../../README.md)
- [故障排查指南](../../docs/)

---

**最后更新**: 2024-10-28
