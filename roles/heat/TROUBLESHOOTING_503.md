# Heat 503 Service Unavailable 问题解决

## 📋 问题描述

部署 Heat 服务时，在验证阶段出现 503 错误：

```
TASK [heat : 验证 Heat 服务]
fatal: [controller01]: FAILED! => {
  "stderr": "ERROR: <html><body><h1>503 Service Unavailable</h1>\nNo server is available to handle this request.\n</body></html>"
}
```

## 🔍 问题分析

### 现象

1. ✅ Heat API 端口（8004, 8000）已监听
2. ✅ Heat 服务已启动
3. ❌ 通过 HAProxy 访问返回 503
4. ⏰ 稍后重试成功

### 根本原因

```
时间线：
  T0: Heat API 服务启动
  T1: 端口开始监听 ✅
  T2: wait_for 检查通过 ✅
  T3: 验证命令执行 ❌ (503 错误)
  T4: HAProxy 健康检查通过 ⏰
  T5: 重试验证成功 ✅
```

**问题**：
- HAProxy 的健康检查需要时间（默认每 2 秒检查一次）
- 端口监听 ≠ 服务就绪
- 服务需要初始化（连接数据库、RabbitMQ 等）

## ⚙️ HAProxy 健康检查机制

### HAProxy 配置

```haproxy
backend heat-api
    balance roundrobin
    option httpchk
    http-check expect status 300
    server controller01 192.168.10.10:8004 check inter 2s rise 2 fall 3
```

**参数说明**：
- `check inter 2s`: 每 2 秒检查一次
- `rise 2`: 连续成功 2 次才标记为 UP
- `fall 3`: 连续失败 3 次才标记为 DOWN

**时间计算**：
```
最快标记为 UP: 2 检查 × 2秒 = 4秒
实际可能更长（服务初始化时间）
```

## ✅ 解决方案

### 方案一：增加等待时间 + 重试机制（已实施）⭐

```yaml
# 1. 等待端口监听
- name: 等待 Heat API 端口监听
  wait_for:
    port: 8004
    timeout: 30

# 2. 额外等待 HAProxy 健康检查
- name: 等待 Heat 服务完全就绪
  pause:
    seconds: 15

# 3. 验证with 重试
- name: 验证 Heat 服务（带重试机制）
  shell: openstack orchestration service list
  until: heat_service_list.rc == 0
  retries: 6      # 最多重试 6 次
  delay: 10       # 每次间隔 10 秒
  ignore_errors: yes

# 4. 本地验证（fallback）
- name: 本地直接验证 Heat API
  uri:
    url: "http://localhost:8004/"
    status_code: 300
  when: heat_service_list.rc != 0
```

**优点**：
- ✅ 自动重试，无需人工干预
- ✅ 最多等待 60 秒（6 × 10）
- ✅ 提供本地验证作为备选
- ✅ 不影响成功情况的部署速度

### 方案二：直接验证本地端口

```yaml
- name: 直接验证本地 Heat API
  uri:
    url: "http://localhost:8004/"
    status_code: 300
```

**优点**：
- ✅ 不依赖 HAProxy
- ✅ 响应更快

**缺点**：
- ❌ 无法验证 HAProxy 配置
- ❌ 无法验证负载均衡

### 方案三：延长 HAProxy 检查间隔

```haproxy
# 不推荐：会影响故障检测速度
server controller01 192.168.10.10:8004 check inter 1s rise 1
```

## 📊 优化后的验证流程

```
┌──────────────────────────────────────────┐
│ 1. 启动 Heat 服务                         │
│    - heat-api                             │
│    - heat-api-cfn                         │
│    - heat-engine                          │
└────────────┬─────────────────────────────┘
             │
             v
┌──────────────────────────────────────────┐
│ 2. 等待端口监听 (30秒超时)                │
│    - 8004 (Heat API)                      │
│    - 8000 (Heat CFN)                      │
└────────────┬─────────────────────────────┘
             │
             v
┌──────────────────────────────────────────┐
│ 3. 额外等待 15 秒                         │
│    让 HAProxy 健康检查通过                │
└────────────┬─────────────────────────────┘
             │
             v
┌──────────────────────────────────────────┐
│ 4. 验证服务（最多 6 次，间隔 10 秒）      │
│    openstack orchestration service list   │
└────────────┬─────────────────────────────┘
             │
         成功 │ 失败
    ┌────────┴────────┐
    v                 v
  完成          ┌──────────────────┐
                │ 5. 本地 API 验证  │
                │    http://localhost:8004/
                └──────────────────┘
```

## 🔧 部署效果

### 优化前

```
TASK [heat : 等待 Heat 服务启动]
ok: [controller01] => (item=8004)

TASK [heat : 验证 Heat 服务]
fatal: [controller01]: FAILED! => 503 Service Unavailable
```

### 优化后

```
TASK [heat : 等待 Heat API 端口监听]
ok: [controller01] => (item=8004)
ok: [controller01] => (item=8000)

TASK [heat : 等待 Heat 服务完全就绪]
Pausing for 15 seconds...
ok: [controller01]

TASK [heat : 验证 Heat 服务（带重试机制）]
FAILED - RETRYING: [controller01]: (1 of 6 retries left)
ok: [controller01]

TASK [heat : 显示验证结果]
ok: [controller01] => 
  msg:
  - "=========================================="
  - "Heat 服务验证结果:"
  - "=========================================="
  - "通过 HAProxy 验证: Success"
  - "本地 API 验证: Skipped"
  - "=========================================="
```

## 🎯 最佳实践

### 1. 服务启动后的等待时间

```yaml
# 不同服务需要不同的等待时间
服务           等待时间    原因
Keystone       10-15s     Apache 启动 + 数据库连接
Nova           15-20s     RabbitMQ 连接 + 服务注册
Neutron        15-20s     网络初始化
Heat           15-20s     多个服务 + HAProxy 健康检查
```

### 2. 重试策略

```yaml
# 推荐的重试配置
retries: 6       # 重试次数
delay: 10        # 重试间隔（秒）
total: 60s       # 总等待时间

# 计算公式
total_wait = retries × delay = 6 × 10 = 60s
```

### 3. 健康检查验证

```bash
# 手动验证 HAProxy 状态
echo "show stat" | socat stdio /var/lib/haproxy/stats | grep heat

# 应该显示：
# heat-api,controller01,0,0,0,2,,0,0,0,,0,,0,0,0,0,UP,...
#                                              ^^
```

## 🐛 故障排查

### 问题 1: 仍然出现 503

**检查 HAProxy 状态**：
```bash
systemctl status haproxy
echo "show stat" | socat stdio /var/lib/haproxy/stats | grep heat
```

**检查 Heat API**：
```bash
# 本地直接访问
curl http://localhost:8004/
# 应该返回 300

# 检查进程
ps aux | grep heat-api
```

### 问题 2: 重试全部失败

**检查日志**：
```bash
tail -f /var/log/heat/heat-api.log
tail -f /var/log/haproxy.log
```

**常见原因**：
- Heat API 服务未启动
- 数据库连接失败
- RabbitMQ 连接失败
- Keystone 认证失败

### 问题 3: 本地验证也失败

**直接测试**：
```bash
# 检查端口
netstat -tlnp | grep :8004

# 检查服务
systemctl status openstack-heat-api

# 查看错误
journalctl -u openstack-heat-api -n 50
```

## 📝 相关配置

### HAProxy 配置优化

```haproxy
# /etc/haproxy/haproxy.cfg

backend heat-api
    balance roundrobin
    option httpchk GET /
    http-check expect status 300
    
    # 优化健康检查参数
    default-server inter 2s rise 2 fall 3
    
    server controller01 192.168.10.10:8004 check
    server controller02 192.168.10.20:8004 check
    server controller03 192.168.10.30:8004 check
```

### Heat API 配置

```ini
# /etc/heat/heat.conf

[DEFAULT]
# 增加连接超时
rpc_response_timeout = 120

# 增加 worker 数量
num_engine_workers = 4
```

## 📚 参考

- [HAProxy 健康检查文档](http://www.haproxy.org/download/1.8/doc/configuration.txt)
- [OpenStack Heat 文档](https://docs.openstack.org/heat/latest/)
- [Ansible until 重试机制](https://docs.ansible.com/ansible/latest/user_guide/playbooks_loops.html#retrying-a-task-until-a-condition-is-met)

---

**问题**: Heat 验证时 503 Service Unavailable  
**根本原因**: HAProxy 健康检查未通过  
**解决方案**: 增加等待时间 + 重试机制  
**状态**: ✅ 已修复
