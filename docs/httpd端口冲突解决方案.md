# httpd 与 HAProxy 端口冲突解决方案

## 问题描述

在高可用模式部署中，httpd（Apache）和 HAProxy 都需要监听 80 端口和 5000 端口，导致端口冲突：

- **httpd**: Keystone (5000), Horizon (80) 使用 Apache WSGI
- **HAProxy**: 在 VIP 上监听所有服务端口，包括 80 和 5000

## 解决方案

### 架构设计

**httpd 监听**: 每个节点的管理网络 IP（如 192.168.10.10:80, 192.168.10.10:5000）
**HAProxy 监听**: VIP 地址（如 192.168.10.100:80, 192.168.10.100:5000）

这样：
1. 用户访问 VIP (192.168.10.100:5000) 
2. HAProxy 将请求转发到后端节点 (192.168.10.10:5000, 192.168.10.20:5000, ...)
3. 后端节点的 httpd 处理请求

## 已修改的文件

### 1. roles/keystone/tasks/main.yml

**修改内容**:
- 第 61-66 行: 修复 Apache 监听地址配置任务
- 去掉 `backrefs: yes` 参数，优化正则表达式

**修改前**:
```yaml
- name: 配置 Apache 监听地址（避免与 HAProxy 冲突）
  lineinfile:
    path: /etc/httpd/conf/httpd.conf
    regexp: '^Listen\s+80'
    line: "Listen {{ ansible_host }}:80"
    backrefs: yes
  notify: restart httpd
```

**修改后**:
```yaml
- name: 配置 Apache 监听地址（避免与 HAProxy 冲突）
  lineinfile:
    path: /etc/httpd/conf/httpd.conf
    regexp: '^Listen\s+80\s*$'
    line: "Listen {{ ansible_host }}:80"
  notify: restart httpd
```

### 2. roles/horizon/tasks/main.yml

**修改内容**:
- 第 17-29 行: 新增 Apache ServerName 和监听地址配置

**新增任务**:
```yaml
- name: 配置 Apache ServerName
  lineinfile:
    path: /etc/httpd/conf/httpd.conf
    regexp: '^#?ServerName'
    line: "ServerName {{ ansible_hostname }}"
  notify: restart httpd

- name: 配置 Apache 监听地址（避免与 HAProxy 冲突）
  lineinfile:
    path: /etc/httpd/conf/httpd.conf
    regexp: '^Listen\s+80\s*$'
    line: "Listen {{ ansible_host }}:80"
  notify: restart httpd
```

### 3. 其他服务状态

**Nova (Placement API)**: ✅ 已正确配置
- 模板文件已使用 `Listen {{ ansible_host }}:8778`
- 无需修改

**Keystone WSGI**: ✅ 已正确配置
- 模板文件已使用 `Listen {{ ansible_host }}:5000`
- 无需修改

## 手动修复已部署环境

如果你已经部署了 OpenStack 环境，可以手动修复端口冲突：

### 方法 1: 在每个控制节点上手动修改

```bash
# 1. 备份配置文件
cp /etc/httpd/conf/httpd.conf /etc/httpd/conf/httpd.conf.bak

# 2. 修改监听地址（替换为实际的管理网络 IP）
sed -i 's/^Listen 80$/Listen 192.168.10.10:80/' /etc/httpd/conf/httpd.conf

# 3. 验证配置
grep "Listen" /etc/httpd/conf/httpd.conf

# 4. 重启 httpd
systemctl restart httpd

# 5. 验证端口监听
netstat -tlnp | grep httpd
```

**预期输出**:
```
tcp        0      0 192.168.10.10:80        0.0.0.0:*               LISTEN      1234/httpd
tcp        0      0 192.168.10.10:5000      0.0.0.0:*               LISTEN      1234/httpd
tcp        0      0 192.168.10.10:8778      0.0.0.0:*               LISTEN      1234/httpd
```

### 方法 2: 使用 Ansible 批量修复

创建临时 playbook `fix-httpd-listen.yml`:

```yaml
---
- name: 修复 httpd 监听地址冲突
  hosts: controller:horizon
  gather_facts: yes
  tasks:
    - name: 备份 httpd 配置
      copy:
        src: /etc/httpd/conf/httpd.conf
        dest: /etc/httpd/conf/httpd.conf.bak
        remote_src: yes
        backup: yes

    - name: 修改 Listen 80 为管理网络 IP
      lineinfile:
        path: /etc/httpd/conf/httpd.conf
        regexp: '^Listen\s+80\s*$'
        line: "Listen {{ ansible_host }}:80"
      notify: restart httpd

    - name: 验证配置
      command: grep "^Listen" /etc/httpd/conf/httpd.conf
      register: listen_config
      changed_when: false

    - name: 显示监听配置
      debug:
        var: listen_config.stdout_lines

  handlers:
    - name: restart httpd
      systemd:
        name: httpd
        state: restarted
```

执行修复:
```bash
ansible-playbook fix-httpd-listen.yml
```

### 方法 3: 重新运行 Ansible 部署

如果已经修复了 roles 文件，可以重新运行相关 role：

```bash
# 只重新配置 Keystone
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags keystone

# 只重新配置 Horizon
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon
```

## 验证修复结果

### 1. 检查 httpd 监听端口

在每个控制节点上执行：

```bash
# 方法 1: 使用 netstat
netstat -tlnp | grep httpd

# 方法 2: 使用 ss
ss -tlnp | grep httpd

# 方法 3: 查看配置文件
grep "^Listen" /etc/httpd/conf/httpd.conf
grep "^Listen" /etc/httpd/conf.d/*.conf
```

**正确的输出示例**:
```
# /etc/httpd/conf/httpd.conf
Listen 192.168.10.10:80

# /etc/httpd/conf.d/wsgi-keystone.conf
Listen 192.168.10.10:5000

# /etc/httpd/conf.d/00-placement-api.conf
Listen 192.168.10.10:8778
```

### 2. 检查 HAProxy 监听端口

在 HAProxy 节点上执行：

```bash
netstat -tlnp | grep haproxy
```

**正确的输出示例**:
```
tcp        0      0 192.168.10.100:80       0.0.0.0:*               LISTEN      5678/haproxy
tcp        0      0 192.168.10.100:5000     0.0.0.0:*               LISTEN      5678/haproxy
tcp        0      0 192.168.10.100:8778     0.0.0.0:*               LISTEN      5678/haproxy
tcp        0      0 192.168.10.100:9292     0.0.0.0:*               LISTEN      5678/haproxy
...
```

### 3. 测试 OpenStack 服务

```bash
# 加载管理员环境变量
source /root/admin-openrc

# 测试 Keystone（通过 VIP）
openstack token issue
openstack user list

# 测试 Horizon（通过 VIP）
curl -I http://192.168.10.100/dashboard

# 查看端点配置
openstack endpoint list
```

## 配置说明

### ansible_host 变量

在 inventory 文件中，`ansible_host` 应该配置为管理网络 IP：

```ini
[controller]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root
```

### VIP 配置

在 `inventory/group_vars/all.yml` 中：

```yaml
# VIP 地址（HAProxy + Keepalived）
vip_address: "192.168.10.100"

# API 端点（自动使用 VIP）
api_endpoint: "{{ vip_address if enable_ha else ansible_host }}"
```

## 端口分配总结

| 服务 | httpd 监听 | HAProxy 监听 | 说明 |
|------|-----------|-------------|------|
| Horizon | 节点IP:80 | VIP:80 | Web 界面 |
| Keystone | 节点IP:5000 | VIP:5000 | 认证服务 |
| Placement | 节点IP:8778 | VIP:8778 | 资源调度 |

**其他服务**（不使用 httpd）:
- Glance: 节点IP:9292 → VIP:9292
- Nova: 节点IP:8774 → VIP:8774
- Neutron: 节点IP:9696 → VIP:9696
- Cinder: 节点IP:8776 → VIP:8776

## 常见问题

### Q1: 为什么 httpd 不直接监听 0.0.0.0:80？

**A**: 在高可用模式下，如果 httpd 监听 0.0.0.0:80（所有地址），会与 HAProxy 监听 VIP:80 冲突。HAProxy 需要绑定 VIP 的特定端口。

### Q2: 简单模式需要修改吗？

**A**: 简单模式下没有 HAProxy，httpd 可以监听在节点 IP 上，不会冲突。但统一配置为监听节点 IP 也是推荐做法。

### Q3: 修改后用户如何访问？

**A**: 用户始终访问 VIP 地址（如 http://192.168.10.100/dashboard），HAProxy 会自动转发到后端节点。

### Q4: 已部署环境必须重新部署吗？

**A**: 不需要。使用"手动修复已部署环境"部分的方法即可，无需重新部署。

## 更新记录

- **2024-10-27**: 修复 Keystone 和 Horizon 的 httpd 监听地址配置
- **问题**: httpd 监听 0.0.0.0:80 与 HAProxy VIP:80 冲突
- **解决**: httpd 改为监听节点管理网络 IP（ansible_host:80）

---

**文档版本**: 1.0  
**更新日期**: 2024-10-27  
**适用版本**: ansible-openstack v2.1+
