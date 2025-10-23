# RabbitMQ Role

## 功能

部署 RabbitMQ 消息队列，支持两种模式：

1. **单节点模式** - 简单部署，适合测试/开发环境
2. **集群模式** - 高可用部署，适合生产环境

## 使用方法

### 单节点模式

```yaml
# group_vars/all.yml
enable_ha: false
```

```yaml
- hosts: rabbitmq
  roles:
    - rabbitmq
```

### 集群模式

```yaml
# group_vars/all.yml
enable_ha: true
rabbitmq_cluster_name: "openstack_rabbit"
rabbitmq_erlang_cookie: "CHANGEME_ERLANG_COOKIE_12345678"
```

```yaml
- hosts: rabbitmq
  roles:
    - rabbitmq
```

## 变量

| 变量名 | 必需 | 默认值 | 说明 |
|--------|------|--------|------|
| enable_ha | 是 | false | 是否启用集群模式 |
| rabbitmq_user | 是 | openstack | OpenStack 用户名 |
| rabbitmq_password | 是 | - | OpenStack 用户密码 |
| rabbitmq_cluster_name | 集群 | openstack_rabbit | 集群名称 |
| rabbitmq_erlang_cookie | 集群 | - | Erlang Cookie（所有节点必须相同） |
| rabbitmq_cluster_partition_handling | 集群 | autoheal | 网络分区处理策略 |

## 任务文件

- `main.yml` - 入口，根据 enable_ha 选择模式
- `standalone.yml` - 单节点部署
- `cluster.yml` - 集群部署
- `users.yml` - 创建用户和权限

## 集群特性

### RabbitMQ 集群

- **镜像队列** - 队列在所有节点镜像
- **自动同步** - 新节点自动同步数据
- **故障转移** - 节点故障自动切换
- **负载均衡** - 客户端连接负载均衡

### 集群配置

- **Erlang Cookie** - 所有节点必须相同
- **HA 策略** - 所有队列自动镜像
- **同步模式** - 自动同步
- **网络分区处理** - autoheal（自动修复）

## 验证

### 单节点模式

```bash
rabbitmqctl status
```

### 集群模式

```bash
# 检查集群状态
rabbitmqctl cluster_status

# 检查节点列表
rabbitmqctl list_nodes

# 检查队列
rabbitmqctl list_queues

# 检查 HA 策略
rabbitmqctl list_policies
```

## 管理界面

启用管理插件后，可以通过 Web 界面管理：

```
URL: http://节点IP:15672
用户名: openstack
密码: （配置的密码）
```

## 故障排查

### 集群节点无法加入

```bash
# 检查 Erlang Cookie
cat /var/lib/rabbitmq/.erlang.cookie

# 确保所有节点 Cookie 相同
echo "CHANGEME_ERLANG_COOKIE_12345678" > /var/lib/rabbitmq/.erlang.cookie
chown rabbitmq:rabbitmq /var/lib/rabbitmq/.erlang.cookie
chmod 400 /var/lib/rabbitmq/.erlang.cookie

# 重启 RabbitMQ
systemctl restart rabbitmq-server
```

### 网络分区

```bash
# 检查分区
rabbitmqctl cluster_status | grep partitions

# 手动修复
rabbitmqctl forget_cluster_node rabbit@node2
```

### 队列未镜像

```bash
# 检查策略
rabbitmqctl list_policies

# 手动设置策略
rabbitmqctl set_policy ha-all "^(?!amq\.).*" '{"ha-mode":"all","ha-sync-mode":"automatic"}'
```

## 性能优化

### 集群配置

```bash
# 增加文件描述符限制
echo "rabbitmq soft nofile 65536" >> /etc/security/limits.conf
echo "rabbitmq hard nofile 65536" >> /etc/security/limits.conf

# 配置内存限制
rabbitmqctl set_vm_memory_high_watermark 0.6
```

### 队列配置

- 使用持久化队列
- 启用消息确认
- 合理设置 TTL
- 使用死信队列

## 相关文档

- [配置说明](../../docs/guides/配置说明.md)
- [高可用部署指南](../../docs/guides/高可用部署指南.md)

---

**版本**: 1.0  
**更新日期**: 2024-10-22
