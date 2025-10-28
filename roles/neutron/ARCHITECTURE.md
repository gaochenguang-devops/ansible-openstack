# Neutron 服务架构说明

## 📋 部署架构

基于 inventory 主机组的 Neutron 服务部署架构：

### neutron_controller（控制节点）

**节点**: controller03  
**职责**: Neutron API 服务

```yaml
软件包:
  - openstack-neutron
  - openstack-neutron-ml2

服务:
  - neutron-server         # API 服务

配置文件:
  - /etc/neutron/neutron.conf
  - /etc/neutron/plugins/ml2/ml2_conf.ini
```

### neutron_network（网络节点）

**节点**: controller02  
**职责**: L3 路由、DHCP、Metadata 代理

```yaml
软件包:
  - openstack-neutron-linuxbridge
  - openstack-neutron-l3
  - openstack-neutron-dhcp
  - openstack-neutron-metering
  - ebtables
  - ipset

服务:
  - neutron-linuxbridge-agent   # Linux Bridge 代理
  - neutron-l3-agent             # L3 路由代理
  - neutron-dhcp-agent           # DHCP 服务
  - neutron-metadata-agent       # Metadata 代理

配置文件:
  - /etc/neutron/neutron.conf
  - /etc/neutron/plugins/ml2/linuxbridge_agent.ini
  - /etc/neutron/l3_agent.ini
  - /etc/neutron/dhcp_agent.ini
  - /etc/neutron/metadata_agent.ini
```

### neutron_compute（计算节点）

**节点**: controller03  
**职责**: 虚拟机网络连接

```yaml
软件包:
  - openstack-neutron-linuxbridge
  - ebtables
  - ipset

服务:
  - neutron-linuxbridge-agent   # Linux Bridge 代理

配置文件:
  - /etc/neutron/neutron.conf
  - /etc/neutron/plugins/ml2/linuxbridge_agent.ini
```

## 🎯 当前 HA 架构（inventory/hosts.ha）

```
controller01 (192.168.10.10)
  └── 无 Neutron 服务

controller02 (192.168.10.20)
  └── neutron_network
      ├── neutron-linuxbridge-agent
      ├── neutron-l3-agent
      ├── neutron-dhcp-agent
      └── neutron-metadata-agent

controller03 (192.168.10.30)
  ├── neutron_controller
  │   └── neutron-server (API)
  └── neutron_compute
      └── neutron-linuxbridge-agent
```

## 📊 服务分布表

| 服务 | controller01 | controller02 | controller03 |
|------|-------------|--------------|--------------|
| **neutron-server** | ❌ | ❌ | ✅ |
| **neutron-linuxbridge-agent** | ❌ | ✅ | ✅ |
| **neutron-l3-agent** | ❌ | ✅ | ❌ |
| **neutron-dhcp-agent** | ❌ | ✅ | ❌ |
| **neutron-metadata-agent** | ❌ | ✅ | ❌ |

## 🔄 部署逻辑

### 控制节点部署（controller.yml）

```yaml
条件: neutron_is_controller | bool
触发主机组: neutron_controller

操作:
  1. 创建 Neutron 用户和服务
  2. 创建 API 端点
  3. 安装 neutron_controller_packages
     - openstack-neutron
     - openstack-neutron-ml2
  4. 配置 neutron.conf 和 ml2_conf.ini
  5. 同步数据库
  6. 停止不需要的服务:
     - neutron-linuxbridge-agent
     - neutron-l3-agent
     - neutron-dhcp-agent
     - neutron-metadata-agent
  7. 启动 neutron-server ⭐
```

### 网络节点部署（network.yml）

```yaml
条件: neutron_is_network | bool
触发主机组: neutron_network

操作:
  1. 安装 neutron_network_packages
     - openstack-neutron-linuxbridge
     - openstack-neutron-l3
     - openstack-neutron-dhcp
     - openstack-neutron-metering
     - ebtables, ipset
  2. 配置网络代理配置文件
  3. 启用 IP 转发和禁用 rp_filter
  4. 停止 neutron-server ⚠️
  5. 启动网络代理服务 ⭐:
     - neutron-linuxbridge-agent
     - neutron-l3-agent
     - neutron-dhcp-agent
     - neutron-metadata-agent
```

### 计算节点部署（compute.yml）

```yaml
条件: neutron_is_compute | bool
触发主机组: neutron_compute

操作:
  1. 安装 neutron_compute_packages
     - openstack-neutron-linuxbridge
     - ebtables, ipset
  2. 配置 linuxbridge_agent.ini
  3. 停止不需要的服务 ⚠️:
     - neutron-server
     - neutron-l3-agent
     - neutron-dhcp-agent
     - neutron-metadata-agent
  4. 启动 neutron-linuxbridge-agent ⭐
  5. 重启 Nova 计算服务
```

## ⚙️ 角色检测逻辑

```yaml
# roles/neutron/tasks/main.yml

neutron_is_controller: 
  # 在 neutron_controller 组中
  "{{ 'neutron_controller' in group_names }}"

neutron_is_network:
  # 在 neutron_network 组中
  "{{ 'neutron_network' in group_names }}"

neutron_is_compute:
  # 在 neutron_compute 组中
  "{{ 'neutron_compute' in group_names }}"
```

## 🔍 验证部署结果

### 1. 检查服务状态

```bash
# controller03 - 应该运行 neutron-server
ssh controller03 "systemctl status neutron-server"
ssh controller03 "systemctl status neutron-linuxbridge-agent"

# controller02 - 应该运行网络代理
ssh controller02 "systemctl status neutron-linuxbridge-agent"
ssh controller02 "systemctl status neutron-l3-agent"
ssh controller02 "systemctl status neutron-dhcp-agent"
ssh controller02 "systemctl status neutron-metadata-agent"

# controller02 - 不应该运行 neutron-server
ssh controller02 "systemctl status neutron-server"  # 应该失败或 inactive
```

### 2. 检查 Neutron Agent

```bash
source /root/admin-openrc
openstack network agent list

# 应该显示:
# +------+--------------------+--------------+-------+-------+
# | ID   | Agent Type         | Host         | Alive | State |
# +------+--------------------+--------------+-------+-------+
# | xxx  | Linux bridge agent | controller02 | :-)   | UP    |
# | xxx  | Linux bridge agent | controller03 | :-)   | UP    |
# | xxx  | DHCP agent         | controller02 | :-)   | UP    |
# | xxx  | Metadata agent     | controller02 | :-)   | UP    |
# | xxx  | L3 agent           | controller02 | :-)   | UP    |
# +------+--------------------+--------------+-------+-------+
```

### 3. 检查安装的软件包

```bash
# controller03 - 应该有 neutron-server
ssh controller03 "rpm -qa | grep neutron"

# controller02 - 不应该有 openstack-neutron（只有 agent 包）
ssh controller02 "rpm -qa | grep neutron | grep -v linuxbridge | grep -v dhcp | grep -v l3 | grep -v metadata"
```

## 🐛 常见问题

### 问题 1: controller02 运行了 neutron-server

**原因**: 旧版本的 neutron_network_packages 包含了 openstack-neutron

**解决**:
```bash
# 停止并禁用 neutron-server
ssh controller02 "systemctl stop neutron-server"
ssh controller02 "systemctl disable neutron-server"

# 重新部署（使用新的软件包定义）
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags neutron
```

### 问题 2: 多个 neutron-server 导致数据库冲突

**现象**: 数据库操作失败或数据不一致

**解决**:
```bash
# 1. 确保只有 controller03 运行 neutron-server
ansible controller -i inventory/hosts.ha -m shell -a "systemctl is-active neutron-server || echo 'not active'"

# 2. 停止其他节点的 neutron-server
ansible controller02 -i inventory/hosts.ha -m systemd -a "name=neutron-server state=stopped enabled=no"

# 3. 验证只有一个 neutron-server
ansible controller -i inventory/hosts.ha -m shell -a "ps aux | grep '[n]eutron-server' || echo 'no process'"
```

### 问题 3: 网络代理无法启动

**原因**: 缺少必要的软件包

**解决**:
```bash
# 检查是否所有必要的包都已安装
ssh controller02 "rpm -qa | grep neutron"

# 应该包含:
# - openstack-neutron-linuxbridge
# - openstack-neutron-l3
# - openstack-neutron-dhcp
# - openstack-neutron-metering (可选)
```

## 📚 参考

- [OpenStack Neutron 官方文档](https://docs.openstack.org/neutron/latest/)
- [Neutron 网络架构](https://docs.openstack.org/neutron/latest/admin/intro-os-networking.html)

---

**版本**: 2.0  
**更新日期**: 2025-10-28  
**状态**: ✅ 已优化
