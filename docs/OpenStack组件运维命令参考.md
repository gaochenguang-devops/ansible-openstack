# OpenStack 组件运维命令参考

本文档提供各 OpenStack 组件和基础设施服务的常用命令和测试方法。

## 目录

- [环境准备](#环境准备)
- [Keystone 认证服务](#keystone-认证服务)
- [Glance 镜像服务](#glance-镜像服务)
- [Nova 计算服务](#nova-计算服务)
- [Neutron 网络服务](#neutron-网络服务)
- [Cinder 块存储](#cinder-块存储)
- [Swift 对象存储](#swift-对象存储)
- [Heat 编排服务](#heat-编排服务)
- [Horizon Web界面](#horizon-web界面)
- [基础设施](#基础设施)

---

## 环境准备

```bash
# 加载管理员凭证
source /root/admin-openrc

# 验证认证
openstack token issue

# 查看所有服务
openstack service list
openstack endpoint list
```

---

## Keystone 认证服务

### 服务管理
```bash
systemctl status httpd
systemctl restart httpd
tail -f /var/log/httpd/keystone_wsgi_*_error.log
```

### 用户管理
```bash
openstack user list
openstack user create --domain default --password PASS username
openstack user show username
openstack user set --password NEW_PASS username
openstack user delete username
```

### 项目管理
```bash
openstack project list
openstack project create --domain default --description "Desc" project_name
openstack project show project_name
```

### 角色管理
```bash
openstack role list
openstack role create role_name
openstack role add --project PROJECT --user USER ROLE
openstack role assignment list --user USER
```

### 测试
```bash
openstack token issue
openstack catalog list
curl http://controller:5000/v3
```

---

## Glance 镜像服务

### 服务管理
```bash
systemctl status openstack-glance-api
systemctl restart openstack-glance-api
tail -f /var/log/glance/api.log
```

### 镜像管理
```bash
openstack image list
openstack image show IMAGE_ID
openstack image create "CentOS-7" --file centos.qcow2 \
  --disk-format qcow2 --container-format bare --public
openstack image save --file OUTPUT.qcow2 IMAGE_ID
openstack image set --property hw_disk_bus=scsi IMAGE_ID
openstack image delete IMAGE_ID
```

### 测试
```bash
dd if=/dev/zero of=test.img bs=1M count=10
openstack image create "test" --file test.img \
  --disk-format raw --container-format bare
openstack image delete test
ls -lh /var/lib/glance/images/
```

---

## Nova 计算服务

### 服务管理
```bash
# 控制节点
systemctl status openstack-nova-api
systemctl status openstack-nova-scheduler
systemctl restart openstack-nova-api
tail -f /var/log/nova/nova-api.log

# 计算节点
systemctl status openstack-nova-compute
systemctl restart openstack-nova-compute
tail -f /var/log/nova/nova-compute.log
```

### 实例管理
```bash
openstack server list --all-projects
openstack server show SERVER_ID
openstack server create --flavor m1.small --image IMAGE \
  --network NET --key-name KEY INSTANCE_NAME
openstack server start/stop/reboot SERVER_ID
openstack server delete SERVER_ID
openstack console url show SERVER_ID
```

### Flavor 管理
```bash
openstack flavor list
openstack flavor create --ram 2048 --disk 20 --vcpus 2 m1.small
```

### 服务状态
```bash
openstack compute service list
openstack hypervisor list
openstack hypervisor show HYPERVISOR_ID
openstack hypervisor stats show
```

### 测试
```bash
openstack server create --flavor m1.tiny --image cirros \
  --network private test-vm
openstack server list
openstack server delete test-vm
```

---

## Neutron 网络服务

### 服务管理
```bash
systemctl status neutron-server
systemctl status neutron-l3-agent
systemctl restart neutron-server
tail -f /var/log/neutron/server.log
```

### 网络管理
```bash
openstack network list
openstack network create NETWORK_NAME
openstack network create --external --provider-network-type flat \
  --provider-physical-network provider external
openstack network show/delete NETWORK_ID
```

### 子网管理
```bash
openstack subnet list
openstack subnet create --network NET --subnet-range 192.168.1.0/24 \
  --gateway 192.168.1.1 --dns-nameserver 8.8.8.8 SUBNET_NAME
```

### 路由器管理
```bash
openstack router list
openstack router create ROUTER_NAME
openstack router set --external-gateway EXT_NET ROUTER
openstack router add subnet ROUTER SUBNET
```

### 浮动IP
```bash
openstack floating ip list
openstack floating ip create EXTERNAL_NET
openstack server add floating ip SERVER_ID FLOATING_IP
```

### 安全组
```bash
openstack security group list
openstack security group create --description "Desc" SG_NAME
openstack security group rule create --proto tcp --dst-port 22 SG
openstack security group rule create --proto icmp SG
```

### 测试
```bash
openstack network agent list
ip netns list
ip netns exec qrouter-ID ping 8.8.8.8
```

---

## Cinder 块存储

### 服务管理
```bash
# 控制节点
systemctl status openstack-cinder-api
systemctl restart openstack-cinder-api

# 存储节点
systemctl status openstack-cinder-volume
tail -f /var/log/cinder/volume.log
```

### 卷管理
```bash
openstack volume list --all-projects
openstack volume create --size 10 VOLUME_NAME
openstack volume create --size 10 --image IMAGE_ID VOL
openstack volume show VOLUME_ID
openstack volume set --size 20 VOLUME_ID
openstack volume delete VOLUME_ID
```

### 卷挂载
```bash
openstack server add volume SERVER_ID VOLUME_ID
openstack server remove volume SERVER_ID VOLUME_ID
```

### 快照
```bash
openstack volume snapshot list
openstack volume snapshot create --volume VOL_ID SNAP_NAME
openstack volume create --snapshot SNAP_ID --size 10 NEW_VOL
```

### 测试
```bash
openstack volume create --size 1 test-vol
openstack volume snapshot create --volume test-vol test-snap
openstack volume service list
vgs; pvs; lvs
```

---

## Swift 对象存储

### 服务管理
```bash
systemctl status openstack-swift-proxy
systemctl restart openstack-swift-proxy
tail -f /var/log/swift/proxy.log
```

### 容器管理
```bash
openstack container list
openstack container create CONTAINER_NAME
openstack container show/delete CONTAINER_NAME
```

### 对象管理
```bash
openstack object list CONTAINER
openstack object create CONTAINER FILE_PATH
openstack object save CONTAINER OBJECT_NAME
openstack object delete CONTAINER OBJECT_NAME
```

### 测试
```bash
echo "test" > test.txt
openstack container create test-container
openstack object create test-container test.txt
openstack object list test-container
openstack object save test-container test.txt --file downloaded.txt
```

---

## Heat 编排服务

### 服务管理
```bash
systemctl status openstack-heat-api
systemctl status openstack-heat-engine
systemctl restart openstack-heat-api
tail -f /var/log/heat/heat-api.log
```

### 堆栈管理
```bash
openstack stack list
openstack stack create -t TEMPLATE_FILE STACK_NAME
openstack stack show STACK_NAME
openstack stack resource list STACK_NAME
openstack stack event list STACK_NAME
openstack stack delete STACK_NAME
```

### 测试
```bash
cat > test.yaml << 'EOF'
heat_template_version: 2015-10-15
resources:
  test_vol:
    type: OS::Cinder::Volume
    properties:
      size: 1
EOF

openstack stack create -t test.yaml test-stack
openstack stack list
openstack stack delete test-stack
```

---

## Horizon Web界面

### 服务管理
```bash
systemctl status httpd
systemctl restart httpd
tail -f /var/log/httpd/error_log
tail -f /var/log/horizon/horizon.log
```

### 配置检查
```bash
httpd -t
python /usr/share/openstack-dashboard/manage.py check
```

### 测试
```bash
curl -I http://controller/dashboard/
curl http://controller/dashboard/ | grep -i "openstack"
```

---

## 基础设施

### MariaDB

```bash
# 服务管理
systemctl status mariadb
systemctl restart mariadb

# 数据库操作
mysql -u root -p
mysql -u root -p -e "SHOW DATABASES;"
mysql -u root -p -e "SHOW PROCESSLIST;"

# Galera 集群
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_cluster_size';"
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_cluster_status';"

# 备份
mysqldump -u root -p --all-databases > backup.sql
```

### RabbitMQ

```bash
# 服务管理
systemctl status rabbitmq-server
systemctl restart rabbitmq-server

# 集群状态
rabbitmqctl cluster_status
rabbitmqctl status
rabbitmqctl list_queues
rabbitmqctl list_connections
rabbitmqctl node_health_check
```

### Memcached

```bash
# 服务管理
systemctl status memcached
systemctl restart memcached

# 统计信息
echo "stats" | nc localhost 11211
echo "stats" | nc localhost 11211 | grep curr_connections

# 清空缓存
echo "flush_all" | nc localhost 11211
```

### HAProxy

```bash
# 服务管理
systemctl status haproxy
systemctl restart haproxy

# 配置检查
haproxy -c -f /etc/haproxy/haproxy.cfg

# 统计信息
curl http://localhost:8888/stats
echo "show stat" | socat stdio /var/lib/haproxy/stats
```

### Keepalived

```bash
# 服务管理
systemctl status keepalived
systemctl restart keepalived

# 查看VIP
ip addr show | grep -A 2 VRRP

# 检查日志
tail -f /var/log/messages | grep keepalived

# 测试故障转移
systemctl stop keepalived  # 在主节点
ip addr  # 在备节点查看VIP是否切换
```

---

## 综合测试脚本

### 完整功能测试

```bash
#!/bin/bash
# OpenStack 完整功能测试

source /root/admin-openrc

echo "=== 测试 Keystone ==="
openstack token issue

echo "=== 测试 Glance ==="
openstack image list

echo "=== 测试 Nova ==="
openstack hypervisor list
openstack compute service list

echo "=== 测试 Neutron ==="
openstack network agent list

echo "=== 测试 Cinder ==="
openstack volume service list

echo "=== 创建测试实例 ==="
openstack server create --flavor m1.tiny \
  --image cirros --network private test-instance

sleep 30
openstack server show test-instance

echo "=== 清理测试资源 ==="
openstack server delete test-instance

echo "=== 测试完成 ==="
```

### 服务健康检查

```bash
#!/bin/bash
# 检查所有 OpenStack 服务健康状态

echo "=== 检查服务状态 ==="
for service in httpd mariadb rabbitmq-server memcached \
               openstack-nova-api openstack-nova-scheduler \
               openstack-glance-api neutron-server \
               openstack-cinder-api; do
    systemctl is-active $service && echo "$service: OK" || echo "$service: FAIL"
done

echo "=== 检查 OpenStack 服务 ==="
source /root/admin-openrc
openstack compute service list
openstack network agent list
openstack volume service list
```

---

## 常用排错命令

### 查看所有服务日志

```bash
# 实时监控所有日志
tail -f /var/log/nova/*.log \
         /var/log/neutron/*.log \
         /var/log/cinder/*.log \
         /var/log/glance/*.log

# 查找错误
grep -r "ERROR" /var/log/nova/
grep -r "TRACE" /var/log/neutron/
```

### 网络问题排查

```bash
# 检查网络命名空间
ip netns list
ip netns exec qrouter-ID ip a
ip netns exec qrouter-ID ip route

# 测试连通性
ip netns exec qdhcp-ID ping 8.8.8.8
```

### 数据库问题

```bash
# 检查数据库连接
mysql -u root -p -e "SHOW PROCESSLIST;"

# 检查表
mysql -u nova -p -e "USE nova; SHOW TABLES;"

# 清理僵尸连接
mysql -u root -p -e "SHOW PROCESSLIST;" | grep Sleep | awk '{print $1}' | xargs -I {} mysql -u root -p -e "KILL {};"
```

---

## 性能监控

### 系统资源

```bash
# CPU和内存
top
htop
free -h
vmstat 1

# 磁盘IO
iostat -x 1
iotop

# 网络
iftop
nethogs
ss -s
```

### OpenStack 资源

```bash
# 计算资源
openstack hypervisor stats show
openstack usage list

# 存储使用
df -h /var/lib/nova/instances
df -h /var/lib/cinder

# 数据库大小
mysql -u root -p -e "
SELECT table_schema, 
       SUM(data_length + index_length)/1024/1024 as size_mb 
FROM information_schema.tables 
GROUP BY table_schema;"
```

---

**文档版本**: v1.0  
**更新日期**: 2025-10-29  
**适用版本**: OpenStack Stein+
