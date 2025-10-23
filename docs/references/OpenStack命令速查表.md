# OpenStack 命令速查表

## 快速索引

| 服务 | 说明 | 详细文档 |
|------|------|----------|
| [Keystone](#keystone-认证服务) | 认证服务 | 用户、项目、角色管理 |
| [Glance](#glance-镜像服务) | 镜像服务 | 镜像上传、管理 |
| [Nova](#nova-计算服务) | 计算服务 | 虚拟机管理 |
| [Neutron](#neutron-网络服务) | 网络服务 | 网络、路由器、安全组 |
| [Cinder](#cinder-块存储服务) | 块存储服务 | 卷管理 |

---

## 环境准备

```bash
# 加载认证信息
source /root/admin-openrc

# 查看版本
openstack --version

# 获取帮助
openstack help
openstack <command> --help
```

---

## Keystone - 认证服务

### 常用命令

```bash
# Token
openstack token issue                    # 获取 Token

# 用户
openstack user list                      # 列出用户
openstack user create <name> --password <pwd>  # 创建用户
openstack user show <name>               # 查看用户
openstack user delete <name>             # 删除用户

# 项目
openstack project list                   # 列出项目
openstack project create <name>          # 创建项目
openstack project show <name>            # 查看项目

# 角色
openstack role list                      # 列出角色
openstack role add --user <user> --project <project> <role>  # 分配角色

# 服务和端点
openstack service list                   # 列出服务
openstack endpoint list                  # 列出端点
```

---

## Glance - 镜像服务

### 常用命令

```bash
# 列出镜像
openstack image list

# 上传镜像
openstack image create <name> \
    --file <file> \
    --disk-format qcow2 \
    --container-format bare \
    --public

# 查看镜像
openstack image show <name>

# 删除镜像
openstack image delete <name>

# 下载镜像
openstack image save --file <output> <name>
```

### 常用镜像示例

```bash
# CentOS 7
openstack image create "CentOS-7" \
    --file CentOS-7-x86_64-GenericCloud.qcow2 \
    --disk-format qcow2 --container-format bare --public

# Ubuntu 20.04
openstack image create "Ubuntu-20.04" \
    --file ubuntu-20.04-server-cloudimg-amd64.img \
    --disk-format qcow2 --container-format bare --public

# CirrOS (测试用)
openstack image create "cirros" \
    --file cirros-0.5.2-x86_64-disk.img \
    --disk-format qcow2 --container-format bare --public
```

---

## Nova - 计算服务

### 服务管理

```bash
# 列出计算服务
openstack compute service list

# 列出 Hypervisor
openstack hypervisor list

# 查看统计信息
openstack hypervisor stats show
```

### Flavor 管理

```bash
# 列出 Flavor
openstack flavor list

# 创建 Flavor
openstack flavor create <name> --ram <MB> --disk <GB> --vcpus <count>

# 常用 Flavor
openstack flavor create m1.tiny --ram 512 --disk 1 --vcpus 1
openstack flavor create m1.small --ram 2048 --disk 20 --vcpus 1
openstack flavor create m1.medium --ram 4096 --disk 40 --vcpus 2
```

### 虚拟机管理

```bash
# 列出虚拟机
openstack server list

# 创建虚拟机
openstack server create \
    --flavor <flavor> \
    --image <image> \
    --network <network> \
    --security-group <secgroup> \
    <vm-name>

# 查看虚拟机
openstack server show <vm-name>

# 虚拟机操作
openstack server start <vm-name>         # 启动
openstack server stop <vm-name>          # 停止
openstack server reboot <vm-name>        # 重启
openstack server delete <vm-name>        # 删除

# 获取控制台
openstack console url show <vm-name>     # VNC URL
openstack console log show <vm-name>     # 控制台日志

# 快照
openstack server image create --name <snapshot> <vm-name>
```

---

## Neutron - 网络服务

### 网络管理

```bash
# 列出网络
openstack network list

# 创建网络
openstack network create <name>

# 创建外部网络
openstack network create <name> --external

# 删除网络
openstack network delete <name>
```

### 子网管理

```bash
# 列出子网
openstack subnet list

# 创建子网
openstack subnet create <name> \
    --network <network> \
    --subnet-range <CIDR> \
    --gateway <gateway-ip> \
    --dns-nameserver 8.8.8.8

# 示例
openstack subnet create private-subnet \
    --network private-network \
    --subnet-range 192.168.1.0/24 \
    --gateway 192.168.1.1 \
    --dns-nameserver 8.8.8.8
```

### 路由器管理

```bash
# 列出路由器
openstack router list

# 创建路由器
openstack router create <name>

# 设置外部网关
openstack router set <router> --external-gateway <external-network>

# 添加子网接口
openstack router add subnet <router> <subnet>

# 移除子网接口
openstack router remove subnet <router> <subnet>

# 删除路由器
openstack router delete <name>
```

### 浮动 IP 管理

```bash
# 列出浮动 IP
openstack floating ip list

# 创建浮动 IP
openstack floating ip create <external-network>

# 分配浮动 IP
openstack server add floating ip <vm> <floating-ip>

# 移除浮动 IP
openstack server remove floating ip <vm> <floating-ip>

# 删除浮动 IP
openstack floating ip delete <floating-ip>
```

### 安全组管理

```bash
# 列出安全组
openstack security group list

# 创建安全组
openstack security group create <name>

# 添加规则 - SSH
openstack security group rule create <secgroup> \
    --ingress --protocol tcp --dst-port 22:22 --remote-ip 0.0.0.0/0

# 添加规则 - HTTP
openstack security group rule create <secgroup> \
    --ingress --protocol tcp --dst-port 80:80 --remote-ip 0.0.0.0/0

# 添加规则 - ICMP
openstack security group rule create <secgroup> \
    --ingress --protocol icmp --remote-ip 0.0.0.0/0

# 删除安全组
openstack security group delete <name>
```

---

## Cinder - 块存储服务

### 卷管理

```bash
# 列出卷
openstack volume list

# 创建卷
openstack volume create --size <GB> <name>

# 从镜像创建卷
openstack volume create --size 10 --image <image> <name>

# 查看卷
openstack volume show <name>

# 扩展卷
openstack volume set --size 20 <name>

# 删除卷
openstack volume delete <name>
```

### 卷挂载

```bash
# 挂载卷
openstack server add volume <vm> <volume>

# 卸载卷
openstack server remove volume <vm> <volume>

# 查看虚拟机的卷
openstack server volume list <vm>
```

### 快照管理

```bash
# 列出快照
openstack volume snapshot list

# 创建快照
openstack volume snapshot create --volume <volume> <snapshot-name>

# 从快照创建卷
openstack volume create --size 10 --snapshot <snapshot> <name>

# 删除快照
openstack volume snapshot delete <snapshot>
```

---

## 常用组合操作

### 创建完整的测试环境

```bash
#!/bin/bash
# 创建测试环境

# 1. 创建网络
openstack network create test-network
openstack subnet create test-subnet \
    --network test-network \
    --subnet-range 192.168.100.0/24 \
    --gateway 192.168.100.1 \
    --dns-nameserver 8.8.8.8

# 2. 创建路由器
openstack router create test-router
openstack router set test-router --external-gateway public
openstack router add subnet test-router test-subnet

# 3. 创建安全组
openstack security group create test-secgroup
openstack security group rule create test-secgroup \
    --ingress --protocol icmp --remote-ip 0.0.0.0/0
openstack security group rule create test-secgroup \
    --ingress --protocol tcp --dst-port 22:22 --remote-ip 0.0.0.0/0

# 4. 创建虚拟机
openstack server create \
    --flavor m1.small \
    --image Ubuntu-20.04 \
    --network test-network \
    --security-group test-secgroup \
    --key-name mykey \
    test-vm

# 5. 分配浮动 IP
FLOATING_IP=$(openstack floating ip create public -f value -c floating_ip_address)
openstack server add floating ip test-vm $FLOATING_IP

echo "虚拟机创建完成，浮动 IP: $FLOATING_IP"
```

### 清理测试环境

```bash
#!/bin/bash
# 清理测试环境

# 1. 删除虚拟机
openstack server delete test-vm --wait

# 2. 删除浮动 IP
openstack floating ip delete $FLOATING_IP

# 3. 删除路由器
openstack router remove subnet test-router test-subnet
openstack router delete test-router

# 4. 删除网络
openstack subnet delete test-subnet
openstack network delete test-network

# 5. 删除安全组
openstack security group delete test-secgroup

echo "清理完成"
```

### 批量创建虚拟机

```bash
#!/bin/bash
# 批量创建虚拟机

for i in {1..5}; do
    openstack server create \
        --flavor m1.small \
        --image CentOS-7 \
        --network private-network \
        --security-group default \
        web-server-$i
done
```

### 查看资源使用情况

```bash
#!/bin/bash
# 查看资源使用情况

echo "=== Hypervisor 统计 ==="
openstack hypervisor stats show

echo "=== 虚拟机列表 ==="
openstack server list --all-projects

echo "=== 卷列表 ==="
openstack volume list --all-projects

echo "=== 镜像列表 ==="
openstack image list

echo "=== 网络列表 ==="
openstack network list
```

---

## 输出格式

所有命令都支持以下输出格式：

```bash
# 表格格式（默认）
openstack server list

# JSON 格式
openstack server list -f json

# YAML 格式
openstack server list -f yaml

# CSV 格式
openstack server list -f csv

# 只显示值（无表头）
openstack server list -f value

# 只显示特定列
openstack server list -c ID -c Name -c Status
```

---

## 常用过滤和查询

```bash
# 按状态过滤
openstack server list --status ACTIVE
openstack server list --status ERROR

# 按主机过滤
openstack server list --host compute01

# 按项目过滤
openstack server list --project demo

# 按名称过滤
openstack server list --name web

# 组合使用
openstack server list -f value -c ID -c Name --status ACTIVE
```

---

## 调试和故障排查

```bash
# 显示详细输出
openstack --debug server list

# 显示 API 请求
openstack --verbose server create ...

# 查看服务日志
tail -f /var/log/nova/nova-api.log
tail -f /var/log/neutron/server.log
tail -f /var/log/cinder/cinder-api.log

# 检查服务状态
systemctl status openstack-nova-api
systemctl status neutron-server
systemctl status openstack-cinder-api
```

---

## 相关文档

- [Keystone 命令详解](Keystone命令详解.md)
- [Nova 命令详解](Nova命令详解.md)
- [Neutron 命令详解](Neutron命令详解.md)
- [Cinder 命令详解](Cinder命令详解.md)
- [Glance 命令详解](Glance命令详解.md)
