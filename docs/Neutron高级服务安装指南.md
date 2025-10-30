# Neutron 高级服务安装指南

本文档介绍如何在 OpenStack 环境中安装和配置 Neutron 的高级网络服务：FWaaS 和 LBaaS。

---

## 📋 目录

- [FWaaS (Firewall as a Service)](#fwaas-firewall-as-a-service)
- [LBaaS (Load Balancer as a Service)](#lbaas-load-balancer-as-a-service)
- [版本兼容性](#版本兼容性)
- [安装步骤](#安装步骤)
- [使用示例](#使用示例)

---

## 🔥 FWaaS (Firewall as a Service)

### 功能说明

FWaaS 为租户网络提供防火墙功能，可以：
- 创建防火墙策略和规则
- 在路由器上应用防火墙
- 控制南北向流量（进出租户网络）
- 支持 IPv4 和 IPv6

### 版本说明

- **FWaaS v1**: 已废弃，不推荐使用
- **FWaaS v2**: 当前推荐版本，支持：
  - 更灵活的防火墙组
  - 每个端口独立的防火墙策略
  - 更好的多租户支持

---

## ⚖️ LBaaS (Load Balancer as a Service)

### 功能说明

LBaaS 提供负载均衡功能，可以：
- 创建负载均衡器
- 配置监听器和池
- 健康检查
- 多种负载均衡算法

### 版本说明

| OpenStack 版本 | 推荐方案 | 说明 |
|---------------|---------|------|
| Queens/Rocky/Stein | LBaaS v2 | 使用 Neutron LBaaS |
| Train+ | **Octavia** | LBaaS v2 已弃用 |

⚠️ **重要提示**: 
- LBaaS v2 在 Train 及更新版本中已弃用
- 新部署强烈建议使用 Octavia
- Octavia 提供更好的性能、扩展性和功能

---

## 📊 版本兼容性

| 服务 | Queens | Rocky | Stein | Train | Ussuri+ |
|------|--------|-------|-------|-------|---------|
| FWaaS v2 | ✅ | ✅ | ✅ | ✅ | ✅ |
| LBaaS v2 | ✅ | ✅ | ⚠️ | ❌ | ❌ |
| Octavia | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## 🚀 安装步骤

### 方法 1: 使用 Ansible Playbook（推荐）

#### 1. 安装 FWaaS

```bash
cd /root/ansible-openstack

# 安装 FWaaS
ansible-playbook -i inventory/hosts playbooks/services/install-fwaas.yml

# 验证
ansible neutron_controller -i inventory/hosts -m shell -a "source /root/admin-openrc && openstack extension list --network | grep firewall"
```

#### 2. 安装 LBaaS

```bash
cd /root/ansible-openstack

# 仅适用于 Queens/Rocky/Stein
ansible-playbook -i inventory/hosts playbooks/services/install-lbaas.yml

# 验证
ansible neutron_controller -i inventory/hosts -m shell -a "source /root/admin-openrc && openstack extension list --network | grep lbaas"
```

### 方法 2: 手动安装

#### 安装 FWaaS

**在控制节点执行：**

```bash
# 1. 安装软件包
yum install -y openstack-neutron-fwaas python-neutron-fwaas

# 2. 修改 Neutron 配置
vi /etc/neutron/neutron.conf
# 修改 service_plugins 行：
[DEFAULT]
service_plugins = router,firewall_v2

# 3. 配置 FWaaS
cat > /etc/neutron/neutron_fwaas.ini << EOF
[fwaas]
driver = iptables_v2
enabled = True
EOF

# 4. 更新 ML2 扩展
vi /etc/neutron/plugins/ml2/ml2_conf.ini
[ml2]
extension_drivers = port_security,fwaas_v2

# 5. 同步数据库
neutron-db-manage --subproject neutron-fwaas upgrade head

# 6. 重启服务
systemctl restart neutron-server
```

**在网络节点执行：**

```bash
# 重启 L3 agent
systemctl restart neutron-l3-agent
```

#### 安装 LBaaS (仅 Queens/Rocky/Stein)

**在控制节点执行：**

```bash
# 1. 安装软件包
yum install -y openstack-neutron-lbaas python-neutron-lbaas haproxy

# 2. 修改 Neutron 配置
vi /etc/neutron/neutron.conf
[DEFAULT]
service_plugins = router,firewall_v2,neutron_lbaas.services.loadbalancer.plugin.LoadBalancerPluginv2

# 3. 配置 LBaaS
cat > /etc/neutron/neutron_lbaas.conf << EOF
[DEFAULT]

[service_providers]
service_provider = LOADBALANCERV2:Haproxy:neutron_lbaas.drivers.haproxy.plugin_driver.HaproxyOnHostPluginDriver:default

[service_auth]
auth_url = http://VIP:5000/v3
admin_user = neutron
admin_password = NEUTRON_PASSWORD
admin_tenant_name = service
admin_user_domain = Default
admin_project_domain = Default
region = RegionOne
auth_version = 3
EOF

# 4. 同步数据库
neutron-db-manage --subproject neutron-lbaas upgrade head

# 5. 重启服务
systemctl restart neutron-server
```

**在网络节点执行：**

```bash
# 1. 安装 LBaaS agent
yum install -y openstack-neutron-lbaas-agent

# 2. 配置 LBaaS agent
cat > /etc/neutron/lbaas_agent.ini << EOF
[DEFAULT]
debug = False
interface_driver = linuxbridge
device_driver = neutron_lbaas.drivers.haproxy.namespace_driver.HaproxyNSDriver

[haproxy]
loadbalancer_state_path = /var/lib/neutron/lbaas
user_group = haproxy
send_gratuitous_arp = 3
EOF

# 3. 启动服务
systemctl start neutron-lbaasv2-agent
systemctl enable neutron-lbaasv2-agent
```

---

## 📖 使用示例

### FWaaS 使用示例

#### 1. 创建防火墙规则

```bash
source /root/admin-openrc

# 允许 SSH
openstack firewall group rule create \
  --protocol tcp \
  --destination-port 22 \
  --action allow \
  --name allow-ssh \
  allow-ssh-rule

# 允许 HTTP
openstack firewall group rule create \
  --protocol tcp \
  --destination-port 80 \
  --action allow \
  --name allow-http \
  allow-http-rule

# 允许 HTTPS
openstack firewall group rule create \
  --protocol tcp \
  --destination-port 443 \
  --action allow \
  --name allow-https \
  allow-https-rule

# 允许 ICMP (ping)
openstack firewall group rule create \
  --protocol icmp \
  --action allow \
  --name allow-icmp \
  allow-icmp-rule
```

#### 2. 创建防火墙策略

```bash
# 创建入站策略
openstack firewall group policy create \
  --firewall-rule allow-ssh-rule \
  --firewall-rule allow-http-rule \
  --firewall-rule allow-https-rule \
  --firewall-rule allow-icmp-rule \
  --name ingress-policy \
  ingress-policy

# 创建出站策略（允许所有）
openstack firewall group policy create \
  --name egress-policy \
  egress-policy
```

#### 3. 创建防火墙组并应用到端口

```bash
# 获取虚拟机的端口 ID
PORT_ID=$(openstack port list --server test-vm -f value -c ID)

# 创建防火墙组
openstack firewall group create \
  --name web-firewall \
  --ingress-firewall-policy ingress-policy \
  --egress-firewall-policy egress-policy \
  --port $PORT_ID \
  web-firewall

# 查看防火墙组
openstack firewall group list
openstack firewall group show web-firewall
```

#### 4. 更新防火墙规则

```bash
# 禁用规则
openstack firewall group rule set --disable allow-ssh-rule

# 启用规则
openstack firewall group rule set --enable allow-ssh-rule

# 修改规则
openstack firewall group rule set \
  --destination-port 8080 \
  allow-http-rule
```

#### 5. 删除防火墙

```bash
# 删除防火墙组
openstack firewall group delete web-firewall

# 删除策略
openstack firewall group policy delete ingress-policy
openstack firewall group policy delete egress-policy

# 删除规则
openstack firewall group rule delete allow-ssh-rule
openstack firewall group rule delete allow-http-rule
```

### LBaaS 使用示例

#### 1. 创建负载均衡器

```bash
source /root/admin-openrc

# 获取内部子网 ID
SUBNET_ID=$(openstack subnet list -f value -c ID --name private-subnet)

# 创建负载均衡器
openstack loadbalancer create \
  --name web-lb \
  --vip-subnet-id $SUBNET_ID \
  web-lb

# 等待负载均衡器激活
openstack loadbalancer show web-lb
```

#### 2. 创建监听器

```bash
# 创建 HTTP 监听器
openstack loadbalancer listener create \
  --name web-listener \
  --protocol HTTP \
  --protocol-port 80 \
  web-lb

# 创建 HTTPS 监听器
openstack loadbalancer listener create \
  --name web-https-listener \
  --protocol HTTPS \
  --protocol-port 443 \
  web-lb
```

#### 3. 创建后端池

```bash
# 创建后端池
openstack loadbalancer pool create \
  --name web-pool \
  --lb-algorithm ROUND_ROBIN \
  --listener web-listener \
  --protocol HTTP \
  web-pool
```

#### 4. 添加后端成员

```bash
# 添加虚拟机到后端池
# 假设虚拟机 IP 为 192.168.100.10, 192.168.100.11

openstack loadbalancer member create \
  --subnet-id $SUBNET_ID \
  --address 192.168.100.10 \
  --protocol-port 80 \
  --name web-server-1 \
  web-pool

openstack loadbalancer member create \
  --subnet-id $SUBNET_ID \
  --address 192.168.100.11 \
  --protocol-port 80 \
  --name web-server-2 \
  web-pool
```

#### 5. 配置健康检查

```bash
openstack loadbalancer healthmonitor create \
  --name web-healthcheck \
  --delay 5 \
  --timeout 3 \
  --max-retries 3 \
  --type HTTP \
  --url-path / \
  web-pool
```

#### 6. 绑定浮动 IP

```bash
# 获取负载均衡器的 VIP 端口
LB_VIP_PORT=$(openstack loadbalancer show web-lb -f value -c vip_port_id)

# 创建浮动 IP
FLOATING_IP=$(openstack floating ip create external -f value -c floating_ip_address)

# 绑定到负载均衡器
openstack floating ip set --port $LB_VIP_PORT $FLOATING_IP

echo "负载均衡器访问地址: http://$FLOATING_IP"
```

#### 7. 查看负载均衡器状态

```bash
# 查看所有负载均衡器
openstack loadbalancer list

# 查看详细信息
openstack loadbalancer show web-lb

# 查看监听器
openstack loadbalancer listener list

# 查看后端池
openstack loadbalancer pool list

# 查看池成员
openstack loadbalancer member list web-pool

# 查看健康检查
openstack loadbalancer healthmonitor list
```

---

## 🔧 故障排查

### FWaaS 问题

#### 1. 防火墙不生效

```bash
# 检查 L3 agent 日志
tail -100 /var/log/neutron/l3-agent.log | grep -i firewall

# 检查 iptables 规则
ip netns
ip netns exec qrouter-XXXXX iptables -L -n -v

# 重启 L3 agent
systemctl restart neutron-l3-agent
```

#### 2. 无法创建防火墙规则

```bash
# 检查 Neutron server 日志
tail -100 /var/log/neutron/server.log | grep -i firewall

# 验证扩展是否加载
openstack extension list --network | grep firewall

# 检查数据库
mysql -u root -p
use neutron;
show tables like '%firewall%';
```

### LBaaS 问题

#### 1. 负载均衡器状态异常

```bash
# 检查 LBaaS agent 状态
openstack network agent list | grep lbaas

# 查看 agent 日志
tail -100 /var/log/neutron/lbaasv2-agent.log

# 检查 HAProxy 进程
ps aux | grep haproxy
ip netns | grep lb
```

#### 2. 健康检查失败

```bash
# 进入负载均衡器命名空间
ip netns exec qlbaas-XXXXX bash

# 测试后端服务器连通性
curl http://192.168.100.10

# 检查 HAProxy 配置
cat /var/lib/neutron/lbaas/*/haproxy.conf

# 查看 HAProxy 日志
tail -f /var/log/neutron/lbaasv2-agent.log
```

---

## 📚 更多资源

### 官方文档

- **FWaaS**: https://docs.openstack.org/neutron-fwaas/latest/
- **LBaaS**: https://docs.openstack.org/neutron-lbaas/latest/
- **Octavia**: https://docs.openstack.org/octavia/latest/

### 推荐阅读

- [Neutron 高级功能指南](https://docs.openstack.org/neutron/latest/)
- [Octavia 安装指南](https://docs.openstack.org/octavia/latest/install/)
- [网络安全最佳实践](https://docs.openstack.org/security-guide/networking.html)

---

## ⚠️ 重要注意事项

1. **版本选择**
   - Queens/Rocky/Stein: 可以使用 LBaaS v2
   - Train+: 必须使用 Octavia

2. **性能考虑**
   - FWaaS 会增加路由器的 CPU 负载
   - LBaaS HAProxy 在网络节点上运行，注意资源分配
   - Octavia 提供独立的负载均衡器 VM，性能更好

3. **安全建议**
   - 防火墙规则遵循最小权限原则
   - 定期审计防火墙策略
   - 负载均衡器使用 HTTPS 加密

4. **迁移计划**
   - 如果使用 LBaaS v2，计划迁移到 Octavia
   - Octavia 提供迁移工具和文档

---

**文档版本**: v1.0  
**更新日期**: 2025-10-30  
**适用版本**: OpenStack Queens ~ Ussuri
