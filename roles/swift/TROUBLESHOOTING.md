# Swift 对象存储故障排查指南

## 常见问题

### 问题 1：上传文件后无法找到（404错误）

#### 症状
```
PUT /v1/AUTH_.../container/object HTTP/1.0 201 - (创建成功)
HEAD /v1/AUTH_.../container/object HTTP/1.0 404 - (文件不存在)
```

#### 原因分析
1. **副本复制延迟** - Swift 异步复制数据到多个节点
2. **Ring 配置问题** - 对象分区映射错误
3. **存储节点故障** - 部分存储节点不可用
4. **磁盘挂载问题** - 存储设备未正确挂载

#### 解决方案

##### 方案 1：检查 Ring 状态

```bash
# 在 Swift Proxy 节点执行
cd /etc/swift

# 检查 Ring 文件是否存在
ls -lh *.ring.gz
# 应该看到：
# account.ring.gz
# container.ring.gz
# object.ring.gz

# 查看 Ring 详细信息
swift-ring-builder account.builder
swift-ring-builder container.builder
swift-ring-builder object.builder

# 检查 Ring 是否平衡
swift-ring-builder object.builder | grep -E "balance|dispersion"
```

**预期结果**：
- Ring 文件存在且非空
- 所有存储设备状态为 active
- Balance 值接近 100.00
- 至少有 3 个副本（replicas: 3）

##### 方案 2：检查存储节点状态

```bash
# 在 Proxy 节点检查所有存储节点
for node in storage01 storage02 storage03; do
    echo "=== Checking $node ==="
    ssh $node "systemctl status openstack-swift-account \
                                   openstack-swift-container \
                                   openstack-swift-object"
done

# 检查存储节点服务
swift-recon --all

# 检查磁盘挂载
swift-recon --diskusage
swift-recon --unmounted
```

##### 方案 3：检查复制服务

```bash
# 在存储节点执行
systemctl status openstack-swift-account-replicator
systemctl status openstack-swift-container-replicator
systemctl status openstack-swift-object-replicator

# 查看复制日志
tail -100 /var/log/swift/account-replicator.log
tail -100 /var/log/swift/object-replicator.log

# 手动触发复制
swift-recon --replication
```

##### 方案 4：验证磁盘挂载

```bash
# 在存储节点检查
df -h | grep srv
mount | grep srv

# 检查设备配置
cat /etc/fstab | grep srv

# 检查 Swift 存储目录
ls -lh /srv/node/
ls -lh /srv/node/*/
```

##### 方案 5：等待副本同步后重试

```bash
# Swift 异步复制需要时间，等待 30-60 秒
sleep 60

# 重新检查对象
openstack object list CONTAINER_NAME
openstack object show CONTAINER_NAME OBJECT_NAME

# 或使用 swift 客户端
swift stat CONTAINER_NAME OBJECT_NAME
```

---

### 问题 2：Ring 构建失败

#### 检查 Ring 构建状态

```bash
# 查看 Ring Builder 文件
cd /etc/swift
ls -lh *.builder

# 重新构建 Ring
swift-ring-builder account.builder create 10 3 1
swift-ring-builder container.builder create 10 3 1
swift-ring-builder object.builder create 10 3 1

# 添加设备（示例）
swift-ring-builder account.builder add \
  --region 1 --zone 1 \
  --ip STORAGE_IP --port 6202 \
  --device sdb --weight 100

swift-ring-builder container.builder add \
  --region 1 --zone 1 \
  --ip STORAGE_IP --port 6201 \
  --device sdb --weight 100

swift-ring-builder object.builder add \
  --region 1 --zone 1 \
  --ip STORAGE_IP --port 6200 \
  --device sdb --weight 100

# 平衡 Ring
swift-ring-builder account.builder rebalance
swift-ring-builder container.builder rebalance
swift-ring-builder object.builder rebalance

# 分发 Ring 文件到所有节点
for node in proxy01 storage01 storage02 storage03; do
    scp *.ring.gz $node:/etc/swift/
done

# 重启服务
for node in proxy01 storage01 storage02 storage03; do
    ssh $node "systemctl restart openstack-swift-*"
done
```

---

### 问题 3：服务无法启动

#### 检查服务状态

```bash
# Proxy 节点
systemctl status openstack-swift-proxy

# 存储节点
systemctl status openstack-swift-account
systemctl status openstack-swift-account-auditor
systemctl status openstack-swift-account-reaper
systemctl status openstack-swift-account-replicator
systemctl status openstack-swift-container
systemctl status openstack-swift-container-auditor
systemctl status openstack-swift-container-replicator
systemctl status openstack-swift-container-updater
systemctl status openstack-swift-object
systemctl status openstack-swift-object-auditor
systemctl status openstack-swift-object-replicator
systemctl status openstack-swift-object-updater
```

#### 查看日志

```bash
# Proxy 日志
tail -100 /var/log/swift/proxy.log

# 存储服务日志
tail -100 /var/log/swift/account.log
tail -100 /var/log/swift/container.log
tail -100 /var/log/swift/object.log

# 系统日志
journalctl -u openstack-swift-proxy -n 100
```

#### 常见错误

##### 错误 1：权限问题
```bash
# 确保目录权限正确
chown -R swift:swift /etc/swift
chown -R swift:swift /var/cache/swift
chown -R swift:swift /var/log/swift
chown -R swift:swift /srv/node

chmod -R 755 /srv/node
```

##### 错误 2：配置文件错误
```bash
# 验证配置文件
swift-init all start

# 检查语法错误
python -c "import ConfigParser; c=ConfigParser.ConfigParser(); c.read('/etc/swift/proxy-server.conf')"
```

---

### 问题 4：性能问题

#### 诊断步骤

```bash
# 1. 检查磁盘 IO
iostat -x 1 5

# 2. 检查网络
iftop
netstat -s | grep -i error

# 3. 检查复制队列
swift-recon --async

# 4. 检查审计状态
swift-recon --auditor

# 5. 检查负载
swift-recon --load
```

#### 性能调优

```bash
# 编辑 proxy-server.conf
vim /etc/swift/proxy-server.conf

# 调整 worker 数量
[DEFAULT]
workers = 8  # 根据 CPU 核心数调整

# 调整超时
[app:proxy-server]
node_timeout = 10
conn_timeout = 3.5
```

---

## 完整诊断脚本

### Swift 健康检查

```bash
#!/bin/bash
# Swift 完整健康检查脚本

echo "=========================================="
echo "Swift 健康检查"
echo "=========================================="

# 1. 检查服务状态
echo -e "\n=== 1. 服务状态 ==="
if systemctl is-active openstack-swift-proxy &>/dev/null; then
    echo "Proxy: ✓ Running"
else
    echo "Proxy: ✗ Stopped"
fi

# 2. 检查 Ring 文件
echo -e "\n=== 2. Ring 文件 ==="
for ring in account container object; do
    if [ -f /etc/swift/${ring}.ring.gz ]; then
        echo "${ring}.ring.gz: ✓ Exists"
    else
        echo "${ring}.ring.gz: ✗ Missing"
    fi
done

# 3. 检查存储设备
echo -e "\n=== 3. 存储设备 ==="
df -h | grep srv || echo "No storage mounted"

# 4. 检查网络连接
echo -e "\n=== 4. 网络连接 ==="
netstat -tunlp | grep -E "6200|6201|6202|8080"

# 5. Swift 状态
echo -e "\n=== 5. Swift 状态 ==="
swift-recon --all 2>/dev/null | head -50

# 6. 测试上传
echo -e "\n=== 6. 功能测试 ==="
source /root/admin-openrc

# 创建测试容器
if openstack container create test-container 2>/dev/null; then
    echo "Container creation: ✓ Success"
    
    # 上传测试文件
    echo "test data" > /tmp/test.txt
    if openstack object create test-container /tmp/test.txt 2>/dev/null; then
        echo "Object upload: ✓ Success"
        
        # 等待复制
        sleep 5
        
        # 下载测试
        if openstack object save test-container test.txt --file /tmp/test-downloaded.txt 2>/dev/null; then
            echo "Object download: ✓ Success"
        else
            echo "Object download: ✗ Failed"
        fi
        
        # 清理
        openstack object delete test-container test.txt 2>/dev/null
        rm -f /tmp/test.txt /tmp/test-downloaded.txt
    else
        echo "Object upload: ✗ Failed"
    fi
    
    openstack container delete test-container 2>/dev/null
else
    echo "Container creation: ✗ Failed"
fi

echo -e "\n=========================================="
echo "检查完成"
echo "=========================================="
```

---

## 常用诊断命令

### Ring 管理

```bash
# 查看 Ring 信息
swift-ring-builder /etc/swift/account.builder
swift-ring-builder /etc/swift/container.builder
swift-ring-builder /etc/swift/object.builder

# 搜索设备
swift-ring-builder /etc/swift/object.builder search --ip 192.168.1.10

# 移除设备
swift-ring-builder /etc/swift/object.builder remove d1

# 重新平衡
swift-ring-builder /etc/swift/object.builder rebalance
```

### 系统监控

```bash
# 全面监控
swift-recon --all

# 磁盘使用
swift-recon --diskusage

# 复制状态
swift-recon --replication

# 审计状态
swift-recon --auditor

# 异步任务
swift-recon --async

# 卸载检测
swift-recon --unmounted

# MD5 一致性
swift-recon --md5
```

### 对象操作

```bash
# 列出容器
openstack container list
swift list

# 创建容器
openstack container create CONTAINER_NAME

# 上传对象
openstack object create CONTAINER FILE_PATH
swift upload CONTAINER FILE_PATH

# 下载对象
openstack object save CONTAINER OBJECT --file OUTPUT
swift download CONTAINER OBJECT

# 删除对象
openstack object delete CONTAINER OBJECT

# 查看对象信息
openstack object show CONTAINER OBJECT
swift stat CONTAINER OBJECT
```

---

## 针对你的问题

根据你提供的日志，建议按以下顺序排查：

### 步骤 1：检查 Ring 配置

```bash
# 在 Proxy 节点
cd /etc/swift
swift-ring-builder object.builder
swift-ring-builder account.builder
swift-ring-builder container.builder

# 确认所有设备都是 active 状态
```

### 步骤 2：检查存储节点服务

```bash
# 检查所有存储节点的服务状态
ansible swift_storage -i inventory/hosts -m shell \
  -a "systemctl status openstack-swift-object"

# 查看复制服务
ansible swift_storage -i inventory/hosts -m shell \
  -a "systemctl status openstack-swift-object-replicator"
```

### 步骤 3：验证磁盘挂载

```bash
# 检查存储设备
ansible swift_storage -i inventory/hosts -m shell \
  -a "df -h | grep srv"

# 检查目录权限
ansible swift_storage -i inventory/hosts -m shell \
  -a "ls -ld /srv/node/*"
```

### 步骤 4：等待并重试

```bash
# Swift 需要时间复制数据，等待 60 秒
sleep 60

# 重新尝试访问
source /root/admin-openrc
openstack object list hello
openstack object show hello mysql.md

# 查看详细状态
swift stat hello mysql.md -v
```

### 步骤 5：检查日志获取具体错误

```bash
# Proxy 日志
tail -50 /var/log/swift/proxy.log | grep ERROR

# 存储节点日志
for node in storage01 storage02 storage03; do
    echo "=== $node ==="
    ssh $node "tail -30 /var/log/swift/object.log | grep ERROR"
done
```

---

## 紧急修复

如果 Swift 完全无法工作：

```bash
# 1. 停止所有 Swift 服务
ansible swift_proxy,swift_storage -i inventory/hosts -m shell \
  -a "systemctl stop openstack-swift-*"

# 2. 重新构建 Ring（如果需要）
cd /etc/swift
swift-ring-builder object.builder rebalance
swift-ring-builder container.builder rebalance
swift-ring-builder account.builder rebalance

# 3. 分发 Ring 到所有节点
for node in proxy01 storage01 storage02 storage03; do
    scp /etc/swift/*.ring.gz $node:/etc/swift/
done

# 4. 重启所有服务
ansible swift_proxy,swift_storage -i inventory/hosts -m shell \
  -a "systemctl restart openstack-swift-*"

# 5. 等待 30 秒
sleep 30

# 6. 验证
swift-recon --all
openstack object list
```

---

## 配置文件检查

### proxy-server.conf 关键配置

```ini
[DEFAULT]
bind_port = 8080
user = swift
workers = 8

[pipeline:main]
pipeline = catch_errors gatekeeper healthcheck proxy-logging cache container_sync bulk ratelimit authtoken keystoneauth container-quotas account-quotas slo dlo versioned_writes proxy-logging proxy-server

[app:proxy-server]
use = egg:swift#proxy
account_autocreate = True
```

### object-server.conf 关键配置

```ini
[DEFAULT]
bind_ip = 0.0.0.0
bind_port = 6200
user = swift
devices = /srv/node
mount_check = false

[pipeline:main]
pipeline = healthcheck recon object-server

[app:object-server]
use = egg:swift#object
```

---

**文档版本**: v1.0  
**更新日期**: 2025-10-29  
**适用版本**: OpenStack Stein+
