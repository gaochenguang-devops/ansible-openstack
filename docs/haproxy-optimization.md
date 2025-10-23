# HAProxy 配置优化说明

## 问题描述

在高可用环境中，MariaDB 和 RabbitMQ 通过 HAProxy 负载均衡时出现连接重连或不通的情况。

## 根本原因

1. **超时设置过短**：默认的 1 分钟超时对于长连接（数据库、消息队列）不够
2. **健康检查间隔不合理**：2 秒检查间隔过于频繁，可能导致误判
3. **缺少 TCP Keep-Alive**：没有启用 TCP 保活机制，导致空闲连接被中断
4. **负载均衡算法不当**：RabbitMQ 使用 roundrobin 可能导致会话不一致

## 优化内容

### 1. 全局配置优化

```haproxy
global
    maxconn     {{ haproxy_maxconn | default(4000) }}
    stats socket /var/lib/haproxy/stats level admin
    # 性能优化
    tune.bufsize 32768          # 增加缓冲区大小
    tune.maxrewrite 1024        # 增加重写缓冲区
    spread-checks 4             # 分散健康检查，避免集中
```

**优势**：
- 提高并发处理能力
- 减少健康检查对后端服务的冲击

### 2. 默认超时优化

```haproxy
defaults
    timeout queue           2m   # 队列超时：1m → 2m
    timeout client          3m   # 客户端超时：1m → 3m
    timeout server          3m   # 服务器超时：1m → 3m
    balance                 roundrobin
```

**优势**：
- 支持更长的请求处理时间
- 减少因超时导致的连接中断

### 3. MariaDB 配置优化 ⭐

```haproxy
listen mariadb
    bind {{ vip_address }}:3306
    mode tcp
    option tcplog
    option tcpka                    # 启用 TCP Keep-Alive
    option mysql-check user haproxy # MySQL 健康检查
    balance leastconn               # 最少连接算法
    
    # 超时设置（关键！）
    timeout client  3h              # 客户端超时：3 小时
    timeout server  3h              # 服务器超时：3 小时
    timeout connect 10s             # 连接超时：10 秒
    timeout queue   1m              # 队列超时：1 分钟
    
    # 服务器配置
    server db01 192.168.10.20:3306 \
        check \                     # 启用健康检查
        inter 5000 \                # 检查间隔：5 秒（原 2 秒）
        rise 2 \                    # 2 次成功标记为 UP
        fall 3 \                    # 3 次失败标记为 DOWN（原 5 次）
        weight 100 \                # 权重
        maxconn 500 \               # 最大连接数
        on-marked-down shutdown-sessions  # 标记为 DOWN 时关闭会话
```

**关键改进**：
- ✅ **超时时间**：1m → 3h（支持长时间数据库操作）
- ✅ **TCP Keep-Alive**：防止空闲连接被中断
- ✅ **健康检查间隔**：2s → 5s（减少误判）
- ✅ **失败阈值**：5 次 → 3 次（更快故障转移）
- ✅ **最大连接数**：限制每个后端 500 连接
- ✅ **会话管理**：节点 DOWN 时主动关闭会话

### 4. RabbitMQ 配置优化 ⭐

```haproxy
listen rabbitmq
    bind {{ vip_address }}:5672
    mode tcp
    option tcplog
    option tcpka                    # 启用 TCP Keep-Alive
    option clitcpka                 # 客户端 TCP Keep-Alive
    balance source                  # 源地址哈希（保持会话亲和性）
    
    # 超时设置（关键！）
    timeout client  3h              # 客户端超时：3 小时
    timeout server  3h              # 服务器超时：3 小时
    timeout connect 10s             # 连接超时：10 秒
    timeout queue   1m              # 队列超时：1 分钟
    
    # 服务器配置
    server rabbitmq01 192.168.10.20:5672 \
        check \
        inter 5000 \                # 检查间隔：5 秒
        rise 2 \
        fall 3 \
        weight 100 \
        maxconn 1000 \              # 最大连接数：1000
        on-marked-down shutdown-sessions
```

**关键改进**：
- ✅ **超时时间**：1m → 3h（支持长时间消息队列连接）
- ✅ **TCP Keep-Alive**：双向保活机制
- ✅ **负载均衡算法**：roundrobin → source（保持会话亲和性）
- ✅ **健康检查间隔**：2s → 5s
- ✅ **最大连接数**：1000（RabbitMQ 需要更多连接）

### 5. 新增 RabbitMQ 管理界面负载均衡

```haproxy
listen rabbitmq_mgmt
    bind {{ vip_address }}:15672
    mode http
    option httplog
    option httpchk GET /api/healthchecks/node  # HTTP 健康检查
    balance roundrobin
    timeout client  1m
    timeout server  1m
    timeout connect 10s
```

**优势**：
- 提供 RabbitMQ 管理界面的高可用访问
- 使用 HTTP 健康检查，更准确

### 6. Memcached 配置优化

```haproxy
listen memcached
    bind {{ vip_address }}:11211
    mode tcp
    option tcplog
    option tcpka                    # 启用 TCP Keep-Alive
    balance roundrobin
    
    # Memcached 超时设置（短超时）
    timeout client  30s             # 30 秒（缓存操作应该很快）
    timeout server  30s
    timeout connect 5s
    
    server memcached01 192.168.10.20:11211 \
        check \
        inter 3000 \                # 检查间隔：3 秒
        rise 2 \
        fall 3 \
        maxconn 500
```

**优势**：
- 适合缓存服务的短超时设置
- 快速故障检测和恢复

## 优化效果对比

| 配置项 | 优化前 | 优化后 | 说明 |
|--------|--------|--------|------|
| **MariaDB 超时** | 1m | 3h | 支持长时间数据库操作 |
| **RabbitMQ 超时** | 1m | 3h | 支持长时间消息队列连接 |
| **健康检查间隔** | 2s | 5s | 减少误判和后端压力 |
| **失败阈值** | 5 次 | 3 次 | 更快故障转移 |
| **TCP Keep-Alive** | ❌ | ✅ | 防止空闲连接中断 |
| **RabbitMQ 算法** | roundrobin | source | 保持会话亲和性 |
| **最大连接数** | 无限制 | 500-1000 | 保护后端服务 |
| **会话管理** | ❌ | ✅ | 节点 DOWN 时主动关闭 |

## 验证方法

### 1. 检查 HAProxy 状态

```bash
# 查看统计页面
curl -u admin:admin http://192.168.10.100:8888/stats

# 查看 HAProxy 日志
tail -f /var/log/haproxy.log

# 检查 HAProxy 进程
systemctl status haproxy
```

### 2. 测试 MariaDB 连接

```bash
# 通过 VIP 连接
mysql -h 192.168.10.100 -uroot -p -e "SELECT @@hostname;"

# 测试长时间连接
mysql -h 192.168.10.100 -uroot -p
# 保持连接 10 分钟，不应断开
```

### 3. 测试 RabbitMQ 连接

```bash
# 检查 RabbitMQ 集群状态
rabbitmqctl cluster_status

# 通过 VIP 访问管理界面
curl http://192.168.10.100:15672/

# 测试消息发送（Python）
python3 << EOF
import pika
connection = pika.BlockingConnection(
    pika.ConnectionParameters('192.168.10.100')
)
channel = connection.channel()
channel.queue_declare(queue='test')
channel.basic_publish(exchange='', routing_key='test', body='Hello')
print("Message sent successfully!")
connection.close()
EOF
```

### 4. 监控连接状态

```bash
# 查看 HAProxy 连接统计
echo "show stat" | socat stdio /var/lib/haproxy/stats

# 查看后端服务器状态
echo "show servers state" | socat stdio /var/lib/haproxy/stats

# 查看当前会话
echo "show sess" | socat stdio /var/lib/haproxy/stats
```

## 故障排查

### 问题 1: 连接仍然超时

**检查**：
```bash
# 检查后端服务是否正常
mysql -h 192.168.10.20 -uroot -p -e "SELECT 1;"
telnet 192.168.10.20 5672

# 检查 HAProxy 日志
grep -i "timeout" /var/log/haproxy.log
```

**解决**：
- 增加超时时间
- 检查后端服务性能
- 检查网络连接

### 问题 2: 健康检查失败

**检查**：
```bash
# 检查 haproxy 用户是否存在
mysql -h 192.168.10.20 -uhaproxy -e "SELECT 1;"

# 检查 RabbitMQ 端口
telnet 192.168.10.20 5672
```

**解决**：
```bash
# 创建 haproxy 用户（MariaDB）
mysql -uroot -p << EOF
CREATE USER 'haproxy'@'%';
FLUSH PRIVILEGES;
EOF
```

### 问题 3: 会话不一致

**原因**：RabbitMQ 使用 roundrobin 算法导致

**解决**：已改为 `balance source`（源地址哈希）

## 最佳实践

1. **超时设置**：
   - 数据库/消息队列：3 小时
   - HTTP API：3 分钟
   - 缓存服务：30 秒

2. **健康检查**：
   - 检查间隔：3-5 秒
   - 上线阈值：2 次成功
   - 下线阈值：3 次失败

3. **负载均衡算法**：
   - 数据库：leastconn（最少连接）
   - 消息队列：source（源地址哈希）
   - HTTP API：source 或 roundrobin

4. **连接管理**：
   - 启用 TCP Keep-Alive
   - 限制最大连接数
   - 节点 DOWN 时主动关闭会话

5. **监控告警**：
   - 监控后端服务器状态
   - 监控连接数和队列长度
   - 设置告警阈值

## 参考文档

- [HAProxy 官方文档](http://www.haproxy.org/download/2.0/doc/configuration.txt)
- [HAProxy TCP 模式最佳实践](https://www.haproxy.com/blog/haproxy-tcp-mode/)
- [MariaDB Galera + HAProxy](https://mariadb.com/kb/en/configuring-mariadb-galera-cluster-with-haproxy/)
- [RabbitMQ + HAProxy](https://www.rabbitmq.com/ha.html)

---

**文档版本**: 1.0  
**更新日期**: 2024-10-23  
**优化重点**: MariaDB 和 RabbitMQ 连接稳定性
