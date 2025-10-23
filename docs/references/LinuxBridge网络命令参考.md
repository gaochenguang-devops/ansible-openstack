# Linux Bridge 网络命令参考

## OVS vs Linux Bridge 命令对照表

| 功能 | OVS 命令 | Linux Bridge 命令 |
|------|---------|------------------|
| 查看网桥列表 | `ovs-vsctl show` | `brctl show` 或 `ip link show type bridge` |
| 查看网桥详情 | `ovs-vsctl list-br` | `bridge link show` |
| 查看端口列表 | `ovs-vsctl list-ports <bridge>` | `brctl show <bridge>` |
| 查看接口信息 | `ovs-vsctl list interface` | `ip link show` |
| 查看 MAC 地址表 | `ovs-appctl fdb/show <bridge>` | `bridge fdb show` |
| 查看流表 | `ovs-ofctl dump-flows <bridge>` | iptables/ebtables 规则 |
| 查看 VXLAN | `ovs-vsctl show` | `ip -d link show type vxlan` |

## 常用 Linux Bridge 命令

### 1. 网桥管理

```bash
# 查看所有网桥
brctl show

# 查看网桥详细信息
bridge link show

# 查看网桥 STP 状态
brctl showstp <bridge_name>

# 查看网桥 MAC 地址表
bridge fdb show br <bridge_name>
```

### 2. 接口管理

```bash
# 查看所有网络接口
ip link show

# 查看特定接口详情（包括驱动信息）
ip -d link show <interface>

# 查看接口统计信息
ip -s link show <interface>

# 查看接口 MTU
ip link show <interface> | grep mtu
```

### 3. VXLAN 隧道

```bash
# 查看所有 VXLAN 接口
ip -d link show type vxlan

# 查看 VXLAN 详细配置
ip -d link show vxlan-<VNI>

# 查看 VXLAN FDB
bridge fdb show dev vxlan-<VNI>

# 查看 VXLAN 统计
ip -s link show type vxlan
```

### 4. 网络命名空间

```bash
# 列出所有命名空间
ip netns list

# 在命名空间中执行命令
ip netns exec <namespace> <command>

# 查看命名空间中的接口
ip netns exec <namespace> ip addr show

# 查看命名空间中的路由
ip netns exec <namespace> ip route show

# 查看命名空间中的进程
ip netns pids <namespace>
```

### 5. 安全组规则（iptables）

```bash
# 查看所有 iptables 规则
iptables -L -n -v

# 查看 NAT 规则
iptables -t nat -L -n -v

# 查看 Neutron 相关链
iptables -L neutron-linuxbri-FORWARD -n -v
iptables -L neutron-linuxbri-INPUT -n -v
iptables -L neutron-linuxbri-OUTPUT -n -v

# 查看特定虚拟机的规则
iptables -L -n -v | grep <vm_port_id>

# 统计规则数量
iptables -L | wc -l
```

### 6. 二层过滤（ebtables）

```bash
# 查看所有 ebtables 规则
ebtables -L

# 查看 NAT 表
ebtables -t nat -L

# 查看 Filter 表
ebtables -t filter -L

# 查看 Broute 表
ebtables -t broute -L
```

### 7. Neutron 服务检查

```bash
# 加载管理员凭证
source /root/admin-openrc

# 查看网络代理列表
openstack network agent list

# 查看特定代理详情
openstack network agent show <agent-id>

# 查看网络列表
openstack network list

# 查看子网列表
openstack subnet list

# 查看端口列表
openstack port list

# 查看路由器列表
openstack router list
```

### 8. 日志查看

```bash
# Neutron Server 日志
tail -f /var/log/neutron/server.log

# Linux Bridge Agent 日志
tail -f /var/log/neutron/linuxbridge-agent.log

# DHCP Agent 日志
tail -f /var/log/neutron/dhcp-agent.log

# L3 Agent 日志
tail -f /var/log/neutron/l3-agent.log

# Metadata Agent 日志
tail -f /var/log/neutron/metadata-agent.log
```

### 9. 内核参数检查

```bash
# IP 转发
cat /proc/sys/net/ipv4/ip_forward
sysctl net.ipv4.ip_forward

# RP 过滤
sysctl net.ipv4.conf.all.rp_filter
sysctl net.ipv4.conf.default.rp_filter

# Bridge netfilter
sysctl net.bridge.bridge-nf-call-iptables
sysctl net.bridge.bridge-nf-call-ip6tables

# 查看所有网络相关参数
sysctl -a | grep net.ipv4
sysctl -a | grep net.bridge
```

## 常见诊断场景

### 场景 1: 虚拟机无法获取 IP

```bash
# 1. 检查 DHCP 命名空间
ip netns list | grep qdhcp

# 2. 检查 DHCP 进程
ip netns exec qdhcp-<network-id> ps aux | grep dnsmasq

# 3. 查看 DHCP 日志
tail -f /var/log/neutron/dhcp-agent.log

# 4. 测试 DHCP 服务
ip netns exec qdhcp-<network-id> netstat -tulnp | grep 67
```

### 场景 2: 虚拟机网络不通

```bash
# 1. 检查网桥状态
brctl show

# 2. 检查虚拟机端口
openstack port list --server <vm-id>

# 3. 检查安全组规则
openstack security group rule list <security-group-id>

# 4. 检查 iptables 规则
iptables -L -n -v | grep <port-id>

# 5. 检查接口状态
ip link show | grep tap
```

### 场景 3: VXLAN 隧道问题

```bash
# 1. 检查 VXLAN 接口
ip -d link show type vxlan

# 2. 检查 VXLAN FDB
bridge fdb show | grep vxlan

# 3. 检查 UDP 端口 4789
netstat -ulnp | grep 4789

# 4. 测试节点间连通性
ping <remote_node_ip>

# 5. 检查防火墙规则
iptables -L -n | grep 4789
```

### 场景 4: 浮动 IP 不工作

```bash
# 1. 检查路由器命名空间
ip netns list | grep qrouter

# 2. 检查 NAT 规则
ip netns exec qrouter-<router-id> iptables -t nat -L -n -v

# 3. 检查路由表
ip netns exec qrouter-<router-id> ip route show

# 4. 检查浮动 IP 绑定
openstack floating ip list

# 5. 测试外网连通性
ip netns exec qrouter-<router-id> ping 8.8.8.8
```

## 性能监控

### 实时流量监控

```bash
# 使用 iftop 监控接口流量
iftop -i <interface>

# 使用 nload 监控流量
nload <interface>

# 使用 ip 命令查看统计
watch -n 1 'ip -s link show <interface>'

# 使用 tc 查看队列统计
tc -s qdisc show dev <interface>
```

### 连接跟踪

```bash
# 查看连接跟踪表
conntrack -L

# 统计连接数
conntrack -C

# 查看连接跟踪统计
cat /proc/net/nf_conntrack | wc -l

# 查看最大连接数
sysctl net.netfilter.nf_conntrack_max
```

## 故障排查工具

### 必备工具包

```bash
# 安装网络诊断工具
yum install -y bridge-utils net-tools tcpdump iptables-services \
               ebtables ipset conntrack-tools iftop nload
```

### tcpdump 抓包

```bash
# 在物理接口抓包
tcpdump -i ens33 -nn

# 在网桥抓包
tcpdump -i brq<network-id> -nn

# 在 VXLAN 接口抓包
tcpdump -i vxlan-<VNI> -nn

# 在命名空间中抓包
ip netns exec qdhcp-<network-id> tcpdump -i any -nn

# 抓取特定端口流量
tcpdump -i any port 67 or port 68 -nn  # DHCP
tcpdump -i any port 4789 -nn            # VXLAN
```

## 快速诊断脚本

项目提供了两个诊断脚本：

1. **check-network.sh** - 全面的网络状态检查
   ```bash
   bash check-network.sh
   ```

2. **check-network-namespace.sh** - 网络命名空间详细检查
   ```bash
   bash check-network-namespace.sh
   ```

## 参考资料

- [Linux Bridge 官方文档](https://wiki.linuxfoundation.org/networking/bridge)
- [Neutron Linux Bridge Agent](https://docs.openstack.org/neutron/latest/admin/deploy-lb-provider.html)
- [Linux 网络命名空间](https://man7.org/linux/man-pages/man8/ip-netns.8.html)
- [iptables 手册](https://www.netfilter.org/documentation/)

---

**更新日期**: 2024-10-22  
**适用版本**: 所有使用 Linux Bridge 的 OpenStack 部署
