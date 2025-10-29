# Horizon 显示 Swift 对象存储面板配置指南

## 问题：为什么 Horizon 看不到 Swift？

如果您在 Horizon Dashboard 中看不到 Swift 对象存储面板，可能是以下原因：

### 1. Swift 服务未部署

**检查方法：**
```bash
# 检查 Swift 服务是否注册
source /root/admin-openrc
openstack service list | grep swift

# 检查 Swift 服务状态
systemctl status openstack-swift-proxy
systemctl status openstack-swift-account
systemctl status openstack-swift-container
systemctl status openstack-swift-object
```

**解决方法：**
```bash
# 部署 Swift
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags swift
```

---

### 2. Inventory 中未定义 Swift 组

**检查方法：**
```bash
# 检查 inventory 文件
grep swift inventory/hosts.ha
```

**解决方法：**
添加 Swift 组到 inventory：
```ini
[swift_proxy]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root

[swift_storage]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
```

---

### 3. Horizon 配置未启用 Swift

**检查方法：**
```bash
# 检查 Horizon 配置
grep -i swift /etc/openstack-dashboard/local_settings

# 应该看到：
# OPENSTACK_ENABLE_SWIFT = True
# HORIZON_CONFIG["swift"] = True
```

**解决方法：**
```bash
# 重新部署 Horizon
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon

# 或者手动修改配置
vi /etc/openstack-dashboard/local_settings
# 添加：
# OPENSTACK_ENABLE_SWIFT = True
# HORIZON_CONFIG["swift"] = True

# 重启 Apache
systemctl restart httpd
```

---

### 4. 服务检测未识别 Swift

**检查方法：**
查看 Horizon 部署日志：
```bash
# 在部署 Horizon 时，应该看到：
# TASK [horizon : Display detected services]
# Swift: True  ← 应该是 True
```

**解决方法：**
确保 inventory 中定义了 `swift_proxy` 或 `swift_storage` 组。

---

### 5. Apache 未重启

Horizon 配置修改后需要重启 Apache。

**解决方法：**
```bash
systemctl restart httpd
```

---

## 完整修复步骤

### 步骤 1: 确认 Swift 已部署

```bash
source /root/admin-openrc

# 检查服务
openstack service list | grep swift
# 应该看到：
# | xxx | swift | object-store |

# 检查端点
openstack endpoint list | grep swift
# 应该看到 3 个端点（admin, internal, public）

# 测试 Swift
swift stat
```

---

### 步骤 2: 检查 Inventory

```bash
cat inventory/hosts.ha | grep -A 5 swift
```

确保有 `[swift_proxy]` 和 `[swift_storage]` 组定义。

---

### 步骤 3: 重新部署 Horizon

```bash
# 重新部署 Horizon 以更新配置
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon
```

---

### 步骤 4: 验证配置

```bash
# 检查配置文件
grep -E "swift|SWIFT" /etc/openstack-dashboard/local_settings

# 应该看到：
# HORIZON_CONFIG["swift"] = True
# OPENSTACK_ENABLE_SWIFT = True
# "object-store": 1,
# SWIFT_FILE_TRANSFER_CHUNK_SIZE = 524288
```

---

### 步骤 5: 重启 Apache

```bash
systemctl restart httpd
systemctl status httpd
```

---

### 步骤 6: 清除浏览器缓存

有时需要清除浏览器缓存才能看到新的面板。

1. 在浏览器中按 `Ctrl + Shift + Delete`
2. 清除缓存和 Cookie
3. 重新登录 Horizon

---

## 验证 Swift 面板

### 1. 登录 Horizon

访问：`http://<api_endpoint>/dashboard`

### 2. 查看菜单

登录后，在左侧菜单中应该看到：

```
Project
  ├─ Compute
  ├─ Volumes
  ├─ Network
  ├─ Object Store  ← 这是 Swift 面板
  │   ├─ Containers
  │   └─ Objects
  └─ Orchestration
```

### 3. 测试功能

1. 点击 **Object Store** → **Containers**
2. 创建一个容器：点击 **+ Container**
3. 输入容器名称，例如：`test-container`
4. 点击 **Submit**
5. 上传文件到容器
6. 查看文件列表

---

## 故障排查

### 问题 1: Swift 服务未注册

**症状：**
```bash
openstack service list | grep swift
# 没有输出
```

**解决：**
```bash
# 重新部署 Swift
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags swift

# 或者手动注册服务（在 swift_proxy 节点）
openstack service create --name swift --description "OpenStack Object Storage" object-store
openstack endpoint create --region RegionOne object-store public http://VIP:8080/v1/AUTH_%\(project_id\)s
openstack endpoint create --region RegionOne object-store internal http://VIP:8080/v1/AUTH_%\(project_id\)s
openstack endpoint create --region RegionOne object-store admin http://VIP:8080/v1
```

---

### 问题 2: Horizon 配置中 Swift 为 False

**症状：**
```bash
grep OPENSTACK_ENABLE_SWIFT /etc/openstack-dashboard/local_settings
# OPENSTACK_ENABLE_SWIFT = False
```

**解决：**
```bash
# 方法 1: 重新部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags horizon

# 方法 2: 手动修改
vi /etc/openstack-dashboard/local_settings
# 修改：
# OPENSTACK_ENABLE_SWIFT = True
# HORIZON_CONFIG["swift"] = True

systemctl restart httpd
```

---

### 问题 3: Apache 错误

**症状：**
```bash
systemctl status httpd
# Failed to start httpd
```

**检查：**
```bash
# 查看错误日志
tail -f /var/log/httpd/error_log
tail -f /var/log/messages

# 检查配置语法
apachectl configtest
```

**常见错误：**
- 配置文件语法错误
- 端口冲突
- SELinux 阻止

---

### 问题 4: 权限错误

**症状：**
Horizon 显示 Swift 面板，但无法访问容器。

**解决：**
```bash
# 检查用户权限
source /root/admin-openrc
openstack role assignment list --user admin --project admin

# 确保用户有 swift 相关权限
# 可能需要添加 ResellerAdmin 角色
openstack role add --user admin --project admin ResellerAdmin
```

---

## 配置文件示例

### /etc/openstack-dashboard/local_settings (关键部分)

```python
# Swift 配置
HORIZON_CONFIG["swift"] = True
OPENSTACK_ENABLE_SWIFT = True

OPENSTACK_API_VERSIONS = {
    "identity": 3,
    "image": 2,
    "volume": 3,
    "object-store": 1,  # Swift API 版本
}

SWIFT_FILE_TRANSFER_CHUNK_SIZE = 512 * 1024

OPENSTACK_SWIFT_FEATURES = {
    'can_set_mount_point': False,
    'can_set_password': False,
}
```

---

## 快速诊断脚本

```bash
#!/bin/bash
# Swift Horizon 诊断脚本

echo "=== Swift 服务检查 ==="
source /root/admin-openrc
openstack service list | grep swift
echo ""

echo "=== Swift 端点检查 ==="
openstack endpoint list | grep swift
echo ""

echo "=== Inventory 检查 ==="
grep -A 3 "\[swift" /root/ansible-openstack/inventory/hosts.ha
echo ""

echo "=== Horizon 配置检查 ==="
grep -E "swift|SWIFT" /etc/openstack-dashboard/local_settings | grep -v "^#"
echo ""

echo "=== Apache 状态 ==="
systemctl status httpd --no-pager | head -5
echo ""

echo "=== Swift 连接测试 ==="
swift stat 2>&1 | head -10
```

保存为 `swift-horizon-check.sh` 并执行：
```bash
bash swift-horizon-check.sh
```

---

## 总结

要在 Horizon 中显示 Swift 对象存储面板，需要确保：

1. ✅ Swift 服务已部署并注册
2. ✅ Inventory 中定义了 swift_proxy/swift_storage 组
3. ✅ Horizon 配置中 `OPENSTACK_ENABLE_SWIFT = True`
4. ✅ Horizon 配置中 `HORIZON_CONFIG["swift"] = True`
5. ✅ API 版本配置中包含 `"object-store": 1`
6. ✅ Apache 已重启
7. ✅ 浏览器缓存已清除

如果以上都正确，Swift 面板应该会显示在 Horizon 的左侧菜单中。
