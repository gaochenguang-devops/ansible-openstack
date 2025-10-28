# Neutron 服务控制说明

## 📋 服务启动策略

根据节点角色，严格控制每个节点上运行的 Neutron 服务。

## 🎯 各节点服务状态

### neutron_controller（控制节点）

```bash
# ✅ 启动的服务
neutron-server                  # API 服务

# ❌ 停止的服务
neutron-linuxbridge-agent       # 不在控制节点运行
neutron-l3-agent                # 不在控制节点运行  
neutron-dhcp-agent              # 不在控制节点运行
neutron-metadata-agent          # 不在控制节点运行
```

### neutron_network（网络节点）

```bash
# ✅ 启动的服务
neutron-linuxbridge-agent       # Linux Bridge 代理
neutron-l3-agent                # L3 路由代理
neutron-dhcp-agent              # DHCP 服务
neutron-metadata-agent          # Metadata 代理

# ❌ 停止的服务
neutron-server                  # 不在网络节点运行
```

### neutron_compute（计算节点）

```bash
# ✅ 启动的服务
neutron-linuxbridge-agent       # Linux Bridge 代理

# ❌ 停止的服务
neutron-server                  # 不在计算节点运行
neutron-l3-agent                # 不在计算节点运行
neutron-dhcp-agent              # 不在计算节点运行
neutron-metadata-agent          # 不在计算节点运行
```

## 🔧 实现逻辑

### controller.yml

```yaml
# 1. 停止不需要的服务
- name: 确保其他 Neutron 服务不在控制节点启动
  systemd:
    name: "{{ item }}"
    state: stopped
    enabled: no
  loop:
    - neutron-linuxbridge-agent
    - neutron-l3-agent
    - neutron-dhcp-agent
    - neutron-metadata-agent
  ignore_errors: yes

# 2. 启动 neutron-server
- name: 启动并启用 Neutron Server（仅控制节点）
  systemd:
    name: neutron-server
    state: started
    enabled: yes
```

### network.yml

```yaml
# 1. 停止 neutron-server
- name: 确保 neutron-server 不在网络节点上运行
  systemd:
    name: neutron-server
    state: stopped
    enabled: no
  ignore_errors: yes

# 2. 启动网络代理服务
- name: 启动并启用 Neutron 网络节点服务（仅网络节点）
  systemd:
    name: "{{ item }}"
    state: started
    enabled: yes
  loop:
    - neutron-linuxbridge-agent
    - neutron-l3-agent
    - neutron-dhcp-agent
    - neutron-metadata-agent
```

### compute.yml

```yaml
# 1. 停止不需要的服务
- name: 确保其他 Neutron 服务不在计算节点启动
  systemd:
    name: "{{ item }}"
    state: stopped
    enabled: no
  loop:
    - neutron-server
    - neutron-l3-agent
    - neutron-dhcp-agent
    - neutron-metadata-agent
  ignore_errors: yes

# 2. 启动 linuxbridge-agent
- name: 启动并启用 Neutron Linux Bridge 代理（仅计算节点）
  systemd:
    name: neutron-linuxbridge-agent
    state: started
    enabled: yes
```

## ✅ 验证服务状态

### 快速验证脚本

```bash
#!/bin/bash
# 验证各节点的服务状态

echo "=== Controller03 (neutron_controller) ==="
ssh controller03 "systemctl is-active neutron-server" && echo "✓ neutron-server: RUNNING" || echo "✗ neutron-server: STOPPED"
ssh controller03 "systemctl is-active neutron-linuxbridge-agent" || echo "✓ neutron-linuxbridge-agent: STOPPED (正确)"

echo ""
echo "=== Controller02 (neutron_network) ==="
ssh controller02 "systemctl is-active neutron-server" || echo "✓ neutron-server: STOPPED (正确)"
ssh controller02 "systemctl is-active neutron-linuxbridge-agent" && echo "✓ neutron-linuxbridge-agent: RUNNING"
ssh controller02 "systemctl is-active neutron-l3-agent" && echo "✓ neutron-l3-agent: RUNNING"
ssh controller02 "systemctl is-active neutron-dhcp-agent" && echo "✓ neutron-dhcp-agent: RUNNING"
ssh controller02 "systemctl is-active neutron-metadata-agent" && echo "✓ neutron-metadata-agent: RUNNING"

echo ""
echo "=== Controller03 (neutron_compute) ==="
ssh controller03 "systemctl is-active neutron-linuxbridge-agent" && echo "✓ neutron-linuxbridge-agent: RUNNING"
ssh controller03 "systemctl is-active neutron-l3-agent" || echo "✓ neutron-l3-agent: STOPPED (正确)"
```

### 使用 Ansible 验证

```bash
# 检查所有节点的 neutron-server 状态
ansible controller -i inventory/hosts.ha -m shell \
  -a "systemctl is-active neutron-server && echo 'RUNNING on '$(hostname) || echo 'STOPPED on '$(hostname)"

# 应该只有 controller03 显示 RUNNING

# 检查网络代理服务
ansible controller02 -i inventory/hosts.ha -m shell \
  -a "systemctl status neutron-l3-agent neutron-dhcp-agent neutron-metadata-agent | grep Active"
```

### 使用 OpenStack CLI 验证

```bash
source /root/admin-openrc
openstack network agent list

# 预期输出:
# +------+--------------------+--------------+-------+-------+
# | ID   | Agent Type         | Host         | Alive | State |
# +------+--------------------+--------------+-------+-------+
# | xxx  | Linux bridge agent | controller02 | :-)   | UP    |
# | xxx  | Linux bridge agent | controller03 | :-)   | UP    |
# | xxx  | DHCP agent         | controller02 | :-)   | UP    |
# | xxx  | Metadata agent     | controller02 | :-)   | UP    |
# | xxx  | L3 agent           | controller02 | :-)   | UP    |
# +------+--------------------+--------------+-------+-------+

# 应该有 5 个 agent:
# - 2 个 Linux bridge agent (controller02 + controller03)
# - 3 个网络服务 agent (controller02)
```

## 🐛 故障排查

### 问题 1: controller02 运行了 neutron-server

**检查**:
```bash
ssh controller02 "systemctl is-active neutron-server"
# 如果输出 "active"，说明服务在运行（错误）
```

**解决**:
```bash
# 方法一：手动停止
ssh controller02 "systemctl stop neutron-server"
ssh controller02 "systemctl disable neutron-server"

# 方法二：重新部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml \
  --tags neutron --limit neutron_network
```

### 问题 2: 控制节点运行了网络代理

**检查**:
```bash
ssh controller03 "systemctl is-active neutron-l3-agent neutron-dhcp-agent"
```

**解决**:
```bash
# 停止不需要的服务
for svc in neutron-l3-agent neutron-dhcp-agent neutron-metadata-agent; do
    ssh controller03 "systemctl stop $svc && systemctl disable $svc"
done

# 或重新部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml \
  --tags neutron --limit neutron_controller
```

### 问题 3: 计算节点运行了多余的服务

**检查**:
```bash
ssh controller03 "ps aux | grep neutron | grep -v grep"
```

**解决**:
```bash
# 确保只有 linuxbridge-agent 运行
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml \
  --tags neutron --limit neutron_compute
```

## 📊 服务依赖关系

```
neutron-server (API)
    ├── 依赖: MariaDB, RabbitMQ, Keystone
    └── 被依赖: 所有 neutron-*-agent

neutron-l3-agent (路由)
    ├── 依赖: neutron-server, RabbitMQ
    └── 提供: 虚拟路由器功能

neutron-dhcp-agent (DHCP)
    ├── 依赖: neutron-server, RabbitMQ
    └── 提供: DHCP 服务

neutron-metadata-agent (Metadata)
    ├── 依赖: neutron-server, nova-api
    └── 提供: 元数据服务

neutron-linuxbridge-agent (网络连接)
    ├── 依赖: neutron-server, RabbitMQ
    └── 提供: 虚拟机网络连接
```

## 🔄 服务重启顺序

### 正确的重启顺序

```bash
# 1. 重启控制节点（API）
systemctl restart neutron-server

# 2. 等待 API 可用
sleep 5

# 3. 重启网络节点服务
systemctl restart neutron-l3-agent
systemctl restart neutron-dhcp-agent
systemctl restart neutron-metadata-agent
systemctl restart neutron-linuxbridge-agent

# 4. 重启计算节点服务
systemctl restart neutron-linuxbridge-agent
```

### 使用 Ansible 批量重启

```bash
# 重启控制节点 API
ansible neutron_controller -i inventory/hosts.ha -m systemd \
  -a "name=neutron-server state=restarted"

# 重启网络节点服务
ansible neutron_network -i inventory/hosts.ha -m shell \
  -a "for svc in neutron-{l3,dhcp,metadata,linuxbridge}-agent; do systemctl restart \$svc; done"

# 重启计算节点服务
ansible neutron_compute -i inventory/hosts.ha -m systemd \
  -a "name=neutron-linuxbridge-agent state=restarted"
```

## 📚 相关文档

- [Neutron 架构说明](ARCHITECTURE.md)
- [部署验证脚本](verify-deployment.sh)

---

**版本**: 2.0  
**更新日期**: 2025-10-28  
**状态**: ✅ 已优化
