# Keepalived Role

Keepalived 高可用配置 role，用于实现 VIP（虚拟 IP）自动漂移和故障转移。

## 功能特性

- ✅ VRRP 虚拟路由器冗余协议
- ✅ VIP 自动漂移（故障转移 < 3 秒）
- ✅ HAProxy 健康检查
- ✅ Master/Backup 自动切换
- ✅ 支持多节点部署

## 使用方法

### 1. 配置主机清单

```ini
[keepalived]
controller01 ansible_host=192.168.10.10 priority=100  # MASTER
controller02 ansible_host=192.168.10.20 priority=90   # BACKUP
```

### 2. 配置变量

在 `group_vars/all.yml` 中配置：

```yaml
# VIP 配置
vip_address: 192.168.10.100
vip_interface: ens36
vip_netmask: 24

# Keepalived 配置
keepalived_router_id: 51
keepalived_auth_pass: openstack
```

### 3. 部署

```bash
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-infrastructure.yml --tags keepalived
```

## ⚠️ 重要：vrrp_strict 问题

### 问题说明

在早期版本中，配置文件启用了 `vrrp_strict` 选项，这会导致 Keepalived 自动创建 iptables 规则：

```bash
# 查看问题规则
iptables -L -n -v | grep keepalived

# 输出示例：
DROP all -- 0.0.0.0/0 0.0.0.0/0 match-set keepalived dst
```

**影响**：这条规则会阻止所有访问 VIP 的服务流量（HTTP、MySQL、RabbitMQ 等），导致服务无法访问！

### 解决方案

#### 方案 1: 立即清理现有规则（紧急修复）

如果已经部署并遇到连接问题，立即执行：

```bash
# 1. 停止 Keepalived
systemctl stop keepalived

# 2. 清理 iptables 规则
iptables -D INPUT -m set --match-set keepalived dst -j DROP 2>/dev/null || true
iptables -D INPUT -m set --match-set keepalived src -j DROP 2>/dev/null || true
iptables -D OUTPUT -m set --match-set keepalived dst -j DROP 2>/dev/null || true

# 3. 删除 ipset
ipset destroy keepalived 2>/dev/null || true

# 4. 更新配置（注释 vrrp_strict）
vim /etc/keepalived/keepalived.conf
# 找到 vrrp_strict 并注释掉

# 5. 重启 Keepalived
systemctl start keepalived

# 6. 验证规则已清除
iptables -L -n -v | grep keepalived  # 应该没有输出
ipset list | grep keepalived          # 应该没有输出
```

#### 方案 2: 自动清理脚本

创建清理脚本 `/tmp/fix_keepalived.sh`：

```bash
#!/bin/bash
# Keepalived vrrp_strict 问题修复脚本

echo "停止 Keepalived..."
systemctl stop keepalived

echo "清理 iptables 规则..."
iptables -D INPUT -m set --match-set keepalived dst -j DROP 2>/dev/null || true
iptables -D INPUT -m set --match-set keepalived src -j DROP 2>/dev/null || true
iptables -D OUTPUT -m set --match-set keepalived dst -j DROP 2>/dev/null || true

echo "删除 ipset..."
ipset destroy keepalived 2>/dev/null || true

echo "更新 Keepalived 配置..."
sed -i 's/^[[:space:]]*vrrp_strict/    # vrrp_strict  # Disabled to allow service traffic/' /etc/keepalived/keepalived.conf

echo "重启 Keepalived..."
systemctl start keepalived

echo "验证清理结果..."
if iptables -L -n -v | grep -q keepalived; then
    echo "❌ 警告: 仍然存在 keepalived iptables 规则"
else
    echo "✅ iptables 规则已清除"
fi

if ipset list | grep -q keepalived; then
    echo "❌ 警告: 仍然存在 keepalived ipset"
else
    echo "✅ ipset 已清除"
fi

echo "修复完成！"
```

使用方法：

```bash
# 在所有 Keepalived 节点上执行
chmod +x /tmp/fix_keepalived.sh
bash /tmp/fix_keepalived.sh
```

#### 方案 3: 使用 Ansible 批量修复

```bash
# 创建临时 playbook
cat > /tmp/fix_keepalived.yml << 'EOF'
---
- name: 修复 Keepalived vrrp_strict 问题
  hosts: keepalived
  gather_facts: no
  tasks:
    - name: 停止 Keepalived
      systemd:
        name: keepalived
        state: stopped

    - name: 清理 iptables DROP 规则
      shell: |
        iptables -D INPUT -m set --match-set keepalived dst -j DROP 2>/dev/null || true
        iptables -D INPUT -m set --match-set keepalived src -j DROP 2>/dev/null || true
        iptables -D OUTPUT -m set --match-set keepalived dst -j DROP 2>/dev/null || true
      ignore_errors: yes

    - name: 删除 ipset
      shell: ipset destroy keepalived 2>/dev/null || true
      ignore_errors: yes

    - name: 注释 vrrp_strict
      lineinfile:
        path: /etc/keepalived/keepalived.conf
        regexp: '^\s*vrrp_strict'
        line: '    # vrrp_strict  # Disabled to allow service traffic'
        backup: yes

    - name: 启动 Keepalived
      systemd:
        name: keepalived
        state: started

    - name: 验证清理结果
      shell: |
        echo "=== iptables 规则 ==="
        iptables -L -n -v | grep keepalived || echo "✅ 无 keepalived iptables 规则"
        echo ""
        echo "=== ipset 列表 ==="
        ipset list | grep keepalived || echo "✅ 无 keepalived ipset"
      register: verify_result
      changed_when: false

    - name: 显示验证结果
      debug:
        var: verify_result.stdout_lines
EOF

# 执行修复
ansible-playbook -i inventory/hosts.ha /tmp/fix_keepalived.yml
```

### 新部署的配置

**当前版本已修复**：配置文件已经注释掉 `vrrp_strict`，新部署不会出现此问题。

```conf
global_defs {
    router_id {{ inventory_hostname }}
    vrrp_skip_check_adv_addr
    # vrrp_strict  # 禁用以允许服务流量通过 VIP
    vrrp_garp_interval 0
    vrrp_gna_interval 0
}
```

## 验证部署

### 1. 检查 Keepalived 状态

```bash
# 查看服务状态
systemctl status keepalived

# 查看日志
tail -f /var/log/messages | grep Keepalived

# 查看 VIP
ip addr show | grep {{ vip_address }}
```

### 2. 验证 VIP 漂移

```bash
# 在 MASTER 节点停止 Keepalived
systemctl stop keepalived

# 在 BACKUP 节点检查 VIP（应该在 3 秒内接管）
ip addr show | grep {{ vip_address }}

# 重启 MASTER
systemctl start keepalived
```

### 3. 测试服务可用性

```bash
# 测试 VIP 连通性
ping -c 3 {{ vip_address }}

# 测试服务端口（以 HAProxy 为例）
curl http://{{ vip_address }}:8888/stats

# 测试 API 服务
curl http://{{ vip_address }}:5000/v3  # Keystone
```

## 配置说明

### keepalived.conf 关键参数

| 参数 | 说明 | 默认值 |
|------|------|--------|
| `router_id` | 路由器标识 | 主机名 |
| `virtual_router_id` | VRRP 路由器 ID | 51 |
| `priority` | 优先级（越高越优先） | 100/90 |
| `advert_int` | 通告间隔（秒） | 1 |
| `auth_pass` | 认证密码 | openstack |
| `vip_address` | 虚拟 IP 地址 | 配置变量 |
| `vip_interface` | VIP 绑定的网卡 | 配置变量 |

### 健康检查脚本

Keepalived 使用 `check_haproxy.sh` 检查 HAProxy 状态：

```bash
#!/bin/bash
# 检查 HAProxy 进程是否运行
if systemctl is-active --quiet haproxy; then
    exit 0  # HAProxy 运行正常
else
    exit 1  # HAProxy 故障，触发 VIP 漂移
fi
```

## 故障排查

### 问题 1: VIP 没有绑定

**现象**：
```bash
ip addr show | grep {{ vip_address }}
# 没有输出
```

**排查**：
```bash
# 1. 检查 Keepalived 日志
tail -100 /var/log/messages | grep Keepalived

# 2. 检查配置文件
keepalived -t -f /etc/keepalived/keepalived.conf

# 3. 检查网卡
ip link show {{ vip_interface }}

# 4. 检查防火墙（VRRP 使用 IP 协议 112）
iptables -L -n -v | grep 112
```

### 问题 2: 双主（脑裂）

**现象**：两个节点都有 VIP

**原因**：
- VRRP 通告无法到达（网络问题）
- 防火墙阻止 VRRP 流量

**解决**：
```bash
# 1. 检查防火墙
iptables -L -n -v | grep 112

# 2. 允许 VRRP 流量
iptables -I INPUT -p vrrp -j ACCEPT

# 3. 检查网络连通性
tcpdump -i {{ vip_interface }} vrrp
```

### 问题 3: 频繁切换

**现象**：VIP 在节点间频繁切换

**原因**：
- HAProxy 健康检查脚本频繁失败
- 网络不稳定

**解决**：
```bash
# 1. 检查 HAProxy 状态
systemctl status haproxy

# 2. 调整检查间隔（修改 keepalived.conf）
vrrp_script check_haproxy {
    script "/etc/keepalived/check_haproxy.sh"
    interval 5       # 增加间隔
    fall 3          # 连续失败 3 次才切换
    rise 2          # 连续成功 2 次才恢复
}
```

### 问题 4: iptables 规则阻止流量（本问题）

**现象**：
```bash
# 无法访问 VIP 上的服务
curl http://{{ vip_address }}:8888
# 超时或拒绝连接

# 发现 DROP 规则
iptables -L -n -v | grep keepalived
# DROP all -- 0.0.0.0/0 0.0.0.0/0 match-set keepalived dst
```

**解决**：参见上文 [vrrp_strict 问题解决方案](#解决方案)

## 安全建议

1. **修改默认密码**：
```yaml
keepalived_auth_pass: "your_strong_password"
```

2. **限制 VRRP 流量**（仅在 Keepalived 节点间）：
```bash
# 仅允许特定 IP 的 VRRP 流量
iptables -I INPUT -s 192.168.10.10 -p vrrp -j ACCEPT
iptables -I INPUT -s 192.168.10.20 -p vrrp -j ACCEPT
iptables -A INPUT -p vrrp -j DROP
```

3. **监控 VIP 状态**：
```bash
# 创建监控脚本
cat > /usr/local/bin/check_vip.sh << 'EOF'
#!/bin/bash
VIP="{{ vip_address }}"
if ip addr show | grep -q $VIP; then
    echo "OK: VIP $VIP is UP"
    exit 0
else
    echo "CRITICAL: VIP $VIP is DOWN"
    exit 2
fi
EOF
chmod +x /usr/local/bin/check_vip.sh
```

## 参考文档

- [Keepalived 官方文档](https://www.keepalived.org/doc/)
- [VRRP 协议 RFC 3768](https://tools.ietf.org/html/rfc3768)
- [高可用部署完整手册](../../docs/高可用部署完整手册.md)

---

**Role 版本**: 2.1  
**更新日期**: 2024-10-27  
**维护者**: OpenStack Ansible Team

