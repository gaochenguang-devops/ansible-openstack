# Octavia 负载均衡器手动创建完整指南

## 前置准备

```bash
source /root/admin-openrc

# 1. 确认必要资源已就绪
openstack --os-project-name service keypair show octavia_ssh_key
openstack flavor show amphora
openstack image list | grep amphora
openstack network show lb-mgmt-net

# 2. 准备业务网络（示例）
# 假设你有一个现有的子网用于放置 VIP
openstack network list
openstack subnet list
```

```
# 创建 service 项目的认证文件
cat > /root/service-openrc << EOF
export OS_PROJECT_DOMAIN_NAME=Default
export OS_USER_DOMAIN_NAME=Default
export OS_PROJECT_NAME=service
export OS_USERNAME=octavia
export OS_PASSWORD=octavia_pass
export OS_AUTH_URL=http://192.168.10.100:5000/v3
export OS_IDENTITY_API_VERSION=3
export OS_IMAGE_API_VERSION=2
EOF

# 使用 service 项目认证
source /root/service-openrc

# 创建安全组
openstack security group create lb-mgmt-sec-grp

# 添加规则
openstack security group rule create --protocol icmp lb-mgmt-sec-grp
openstack security group rule create --protocol tcp --dst-port 22:22 lb-mgmt-sec-grp
openstack security group rule create --protocol tcp --dst-port 9443:9443 lb-mgmt-sec-grp

# 创建 keypair
openstack keypair create --public-key /etc/octavia/.ssh/octavia_ssh_key.pub octavia_ssh_key

# 查看创建的资源
openstack security group list
openstack keypair list

# 切回 admin
source /root/admin-openrc

source /root/admin-openrc



# 方案 B: Flat Provider Network
openstack network create \
  --provider-network-type flat \
  --provider-physical-network provider \
  --share \
  lb-mgmt-net

# 创建子网（不需要网关，除非有路由需求）
openstack subnet create \
  --network lb-mgmt-net \
  --subnet-range 192.168.200.0/24 \
  --allocation-pool start=192.168.200.10,end=192.168.200.200 \
  --no-dhcp \
  lb-mgmt-subnet

# 如果需要网关（用于 Amphora 访问外部）
openstack subnet create \
  --network lb-mgmt-net \
  --subnet-range 192.168.200.0/24 \
  --gateway 192.168.200.1 \
  --allocation-pool start=192.168.200.10,end=192.168.200.200 \
  --dns-nameserver 8.8.8.8 \
  --dhcp \
  lb-mgmt-subnet

# 验证网络创建
openstack network show lb-mgmt-net
openstack subnet show lb-mgmt-subnet
```







## 完整创建流程

### 步骤 1: 创建负载均衡器

```bash
# 基本语法
openstack loadbalancer create \
  --name <lb-name> \
  --vip-subnet-id <subnet-id> \
  [--vip-address <ip-address>] \
  [--project <project-id>]

# 示例 1: 自动分配 VIP
openstack loadbalancer create \
  --name web-lb \
  --vip-subnet-id private-subnet

openstack loadbalancer create \
  --name web-lb-2 \
  --vip-subnet-id 0cda9b82-cce6-4b56-b7d6-c5beb41b3e38


# 示例 2: 指定 VIP 地址
openstack loadbalancer create \
  --name web-lb \
  --vip-subnet-id private-subnet \
  --vip-address 10.0.0.100

# 查看创建状态
watch -n 2 "openstack loadbalancer show web-lb -c provisioning_status -c operating_status"

# 等待状态变为 ACTIVE (需要 3-5 分钟，等待 Amphora 虚拟机创建)
openstack loadbalancer show web-lb
```

### 步骤 2: 创建监听器 (Listener)

```bash
# 基本语法
openstack loadbalancer listener create \
  --name <listener-name> \
  --protocol <HTTP|HTTPS|TCP|UDP> \
  --protocol-port <port> \
  [--connection-limit <limit>] \
  [--timeout-client-data <seconds>] \
  <loadbalancer-name-or-id>

# 示例 1: HTTP 监听器
openstack loadbalancer listener create \
  --name http-listener \
  --protocol HTTP \
  --protocol-port 80 \
  web-lb

# 示例 2: HTTPS 监听器（带 TLS）
openstack loadbalancer listener create \
  --name https-listener \
  --protocol HTTPS \
  --protocol-port 443 \
  --default-tls-container-ref <barbican-secret-ref> \
  web-lb



# 示例 3: TCP 监听器
openstack loadbalancer listener create \
  --name mysql-listener \
  --protocol TCP \
  --protocol-port 222 \
  web-lb-3

# 查看状态
openstack loadbalancer show web-lb
```

### 步骤 3: 创建后端池 (Pool)

```bash
# 基本语法
openstack loadbalancer pool create \
  --name <pool-name> \
  --lb-algorithm <ROUND_ROBIN|LEAST_CONNECTIONS|SOURCE_IP> \
  --listener <listener-name-or-id> \
  --protocol <HTTP|HTTPS|TCP|UDP> \
  [--session-persistence type=<SOURCE_IP|HTTP_COOKIE|APP_COOKIE>]

# 示例 1: 轮询算法
openstack loadbalancer pool create \
  --name web-pool \
  --lb-algorithm ROUND_ROBIN \
  --listener http-listener \
  --protocol HTTP

# 示例 2: 最少连接算法
openstack loadbalancer pool create \
  --name web-pool \
  --lb-algorithm LEAST_CONNECTIONS \
  --listener http-listener \
  --protocol HTTP

# 示例 3: 源 IP 哈希（会话保持）
openstack loadbalancer pool create \
  --name web-pool \
  --lb-algorithm SOURCE_IP \
  --listener http-listener \
  --protocol HTTP \
  --session-persistence type=SOURCE_IP

# 示例 4: Cookie 会话保持
openstack loadbalancer pool create \
  --name web-pool \
  --lb-algorithm ROUND_ROBIN \
  --listener http-listener \
  --protocol HTTP \
  --session-persistence type=HTTP_COOKIE,cookie_name=lb_cookie

# 查看状态
openstack loadbalancer pool show web-pool
```

### 步骤 4: 添加后端成员 (Members)

```bash
# 基本语法
openstack loadbalancer member create \
  --name <member-name> \
  --address <backend-ip> \
  --protocol-port <port> \
  --subnet-id <subnet-id> \
  [--weight <1-256>] \
  [--monitor-port <port>] \
  [--monitor-address <ip>] \
  <pool-name-or-id>

# 示例 1: 添加单个成员
openstack loadbalancer member create \
  --name web-server-1 \
  --address 192.168.1.10 \
  --protocol-port 80 \
  --subnet-id private-subnet \
  web-pool

# 示例 2: 添加多个成员（不同权重）
openstack loadbalancer member create \
  --name web-server-1 \
  --address 192.168.1.10 \
  --protocol-port 80 \
  --subnet-id private-subnet \
  --weight 100 \
  web-pool

openstack loadbalancer member create \
  --name web-server-2 \
  --address 192.168.1.11 \
  --protocol-port 80 \
  --subnet-id private-subnet \
  --weight 50 \
  web-pool

# 示例 3: 指定不同的监控端口
openstack loadbalancer member create \
  --name web-server-3 \
  --address 192.168.1.12 \
  --protocol-port 8080 \
  --subnet-id private-subnet \
  --monitor-port 8080 \
  web-pool

# 查看成员列表
openstack loadbalancer member list web-pool
```

### 步骤 5: 创建健康检查 (Health Monitor) - 可选

```bash
# 基本语法
openstack loadbalancer healthmonitor create \
  --name <monitor-name> \
  --type <HTTP|HTTPS|TCP|PING|TLS-HELLO> \
  --delay <seconds> \
  --timeout <seconds> \
  --max-retries <count> \
  [--url-path <path>] \
  [--http-method <GET|POST|...>] \
  [--expected-codes <200|200-299|...>] \
  <pool-name-or-id>

# 示例 1: HTTP 健康检查
openstack loadbalancer healthmonitor create \
  --name web-health-check \
  --type HTTP \
  --delay 5 \
  --timeout 3 \
  --max-retries 3 \
  --url-path /health \
  --expected-codes 200 \
  web-pool

# 示例 2: TCP 健康检查
openstack loadbalancer healthmonitor create \
  --name tcp-health-check \
  --type TCP \
  --delay 10 \
  --timeout 5 \
  --max-retries 2 \
  web-pool

# 示例 3: PING 健康检查
openstack loadbalancer healthmonitor create \
  --name ping-health-check \
  --type PING \
  --delay 5 \
  --timeout 3 \
  --max-retries 3 \
  web-pool

# 查看健康检查状态
openstack loadbalancer healthmonitor show web-health-check
```

## 完整示例：创建 Web 应用负载均衡器

```bash
#!/bin/bash
source /root/admin-openrc

# 变量定义
LB_NAME="my-web-lb"
SUBNET_ID="private-subnet"  # 替换为你的子网 ID
BACKEND_SUBNET="private-subnet"  # 后端服务器所在子网

# 1. 创建负载均衡器
echo "Creating load balancer..."
openstack loadbalancer create \
  --name $LB_NAME \
  --vip-subnet-id $SUBNET_ID

# 等待 LB 创建完成
echo "Waiting for load balancer to be ACTIVE..."
while [ "$(openstack loadbalancer show $LB_NAME -f value -c provisioning_status)" != "ACTIVE" ]; do
  sleep 10
  echo "Still creating..."
done

# 获取 VIP
VIP=$(openstack loadbalancer show $LB_NAME -f value -c vip_address)
echo "Load Balancer VIP: $VIP"

# 2. 创建监听器
echo "Creating HTTP listener..."
openstack loadbalancer listener create \
  --name ${LB_NAME}-http-listener \
  --protocol HTTP \
  --protocol-port 80 \
  $LB_NAME

# 等待监听器创建完成
while [ "$(openstack loadbalancer show $LB_NAME -f value -c provisioning_status)" != "ACTIVE" ]; do
  sleep 5
done

# 3. 创建后端池
echo "Creating backend pool..."
openstack loadbalancer pool create \
  --name ${LB_NAME}-pool \
  --lb-algorithm ROUND_ROBIN \
  --listener ${LB_NAME}-http-listener \
  --protocol HTTP

# 等待池创建完成
while [ "$(openstack loadbalancer show $LB_NAME -f value -c provisioning_status)" != "ACTIVE" ]; do
  sleep 5
done

# 4. 添加后端成员
echo "Adding backend members..."
openstack loadbalancer member create \
  --name web-server-1 \
  --address 192.168.1.10 \
  --protocol-port 80 \
  --subnet-id $BACKEND_SUBNET \
  ${LB_NAME}-pool

while [ "$(openstack loadbalancer show $LB_NAME -f value -c provisioning_status)" != "ACTIVE" ]; do
  sleep 5
done

openstack loadbalancer member create \
  --name web-server-2 \
  --address 192.168.1.11 \
  --protocol-port 80 \
  --subnet-id $BACKEND_SUBNET \
  ${LB_NAME}-pool

while [ "$(openstack loadbalancer show $LB_NAME -f value -c provisioning_status)" != "ACTIVE" ]; do
  sleep 5
done

# 5. 添加健康检查
echo "Adding health monitor..."
openstack loadbalancer healthmonitor create \
  --name ${LB_NAME}-health \
  --type HTTP \
  --delay 5 \
  --timeout 3 \
  --max-retries 3 \
  --url-path / \
  --expected-codes 200 \
  ${LB_NAME}-pool

echo "Load balancer created successfully!"
echo "VIP Address: $VIP"
echo "Access your application at: http://$VIP"

# 显示完整配置
openstack loadbalancer show $LB_NAME
openstack loadbalancer listener list
openstack loadbalancer pool list
openstack loadbalancer member list ${LB_NAME}-pool
```

## 查看和管理命令

```bash
# 查看所有负载均衡器
openstack loadbalancer list

# 查看详细信息
openstack loadbalancer show <lb-name>

# 查看统计信息
openstack loadbalancer stats show <lb-name>

# 查看 Amphora 实例
openstack loadbalancer amphora list

# 更新成员权重
openstack loadbalancer member set \
  --weight 200 \
  <pool-id> <member-id>

# 禁用/启用成员
openstack loadbalancer member set \
  --disable \
  <pool-id> <member-id>

openstack loadbalancer member set \
  --enable \
  <pool-id> <member-id>

# 删除资源（按顺序）
openstack loadbalancer healthmonitor delete <monitor-id>
openstack loadbalancer member delete <pool-id> <member-id>
openstack loadbalancer pool delete <pool-id>
openstack loadbalancer listener delete <listener-id>
openstack loadbalancer delete <lb-id>

# 或者级联删除（一次性删除所有）
openstack loadbalancer delete --cascade <lb-id>
```

## 故障排查

```bash
# 查看负载均衡器状态
openstack loadbalancer show <lb-name>

# 查看成员健康状态
openstack loadbalancer member list <pool-id>

# 查看 Octavia 日志
tail -f /var/log/octavia/octavia-worker.log
tail -f /var/log/octavia/octavia-api.log

# 查看 Amphora 实例
openstack --os-project-name service server list | grep amphora

# 测试连接
curl http://<vip-address>
```

按照这些步骤，你就可以完整地创建和管理 Octavia 负载均衡器了！