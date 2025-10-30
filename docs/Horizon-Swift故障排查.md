# Horizon Swift 集成故障排查指南

## 问题现象

命令行上传 Swift 对象正常，但通过 Horizon Web 界面上传失败或出现 404 错误。

---

## 🔍 诊断步骤

### 1. 验证 Swift 命令行正常

```bash
# 先确认命令行功能正常
source /root/admin-openrc

# 创建容器
openstack container create test-container

# 上传文件
echo "test content" > /tmp/test.txt
openstack object create test-container /tmp/test.txt

# 列出对象
openstack object list test-container

# 如果以上都正常，问题确实在 Horizon 配置
```

### 2. 检查 Horizon Swift 配置

```bash
# 检查 Swift 是否启用
grep -i "SWIFT" /etc/openstack-dashboard/local_settings | grep -v "^#"

# 应该看到：
# OPENSTACK_ENABLE_SWIFT = True
# SWIFT_FILE_TRANSFER_CHUNK_SIZE = 5242880 (5MB)
```

### 3. 检查临时目录权限

```bash
# 检查上传目录
ls -ld /var/tmp/horizon-uploads
ls -ld /var/tmp/swift-uploads

# 应该是：
# drwxr-xr-x apache apache /var/tmp/horizon-uploads
# drwxr-xr-x apache apache /var/tmp/swift-uploads

# 如果权限不对，修复：
chown -R apache:apache /var/tmp/horizon-uploads
chown -R apache:apache /var/tmp/swift-uploads
chmod -R 755 /var/tmp/horizon-uploads
chmod -R 755 /var/tmp/swift-uploads
```

### 4. 检查 SELinux 状态

```bash
# 查看 SELinux 状态
getenforce

# 如果是 Enforcing，检查上下文
ls -lZ /var/tmp/horizon-uploads
ls -lZ /var/tmp/swift-uploads

# 设置正确的 SELinux 上下文
chcon -R -t httpd_sys_rw_content_t /var/tmp/horizon-uploads
chcon -R -t httpd_sys_rw_content_t /var/tmp/swift-uploads

# 或者临时关闭 SELinux 测试（不推荐生产环境）
setenforce 0
```

### 5. 检查 Apache 日志

```bash
# 实时监控错误日志
tail -f /var/log/httpd/error_log | grep -i swift

# 查看最近的错误
tail -100 /var/log/httpd/error_log | grep -E "ERROR|WARNING|swift|upload"

# 常见错误：
# - Permission denied: 权限问题
# - Connection refused: Swift 服务不可达
# - Timeout: 上传超时
```

### 6. 检查 Horizon 日志

```bash
# Django 日志
tail -100 /var/log/horizon/horizon.log

# 查找 Swift 相关错误
grep -i swift /var/log/horizon/horizon.log | tail -50
```

---

## 🔧 常见问题和解决方案

### 问题 1：文件上传后提示成功但实际不存在

#### 原因
- Horizon 返回成功但 Swift 后端没有真正保存
- 网络或存储节点问题

#### 解决方案

```bash
# 1. 在 Horizon 服务器测试到 Swift 的连接
curl -I http://VIP_ADDRESS:8080/info

# 2. 检查 Swift proxy 日志
ssh swift-proxy01 "tail -50 /var/log/swift/proxy.log"

# 3. 启用 Horizon debug 模式
vim /etc/openstack-dashboard/local_settings
# 修改：DEBUG = True

# 重启 Apache
systemctl restart httpd

# 上传测试后查看详细日志
tail -100 /var/log/horizon/horizon.log
```

### 问题 2：大文件上传失败或超时

#### 原因
- Chunk 大小太小
- 超时时间不够
- Apache 配置限制

#### 解决方案

**修改 Horizon 配置：**
```bash
vim /etc/openstack-dashboard/local_settings

# 增加以下配置：
SWIFT_FILE_TRANSFER_CHUNK_SIZE = 5 * 1024 * 1024  # 5MB
HORIZON_SWIFT_MAX_FILE_SIZE = 5368709120  # 5GB
REQUEST_TIMEOUT = 3600  # 1小时
```

**修改 Apache 配置：**
```bash
vim /etc/httpd/conf.d/openstack-dashboard.conf

# 添加或修改：
<Location "/dashboard">
    Timeout 3600
    ProxyTimeout 3600
    
    # 增加请求体大小限制
    LimitRequestBody 5368709120
</Location>
```

**重启服务：**
```bash
systemctl restart httpd
```

### 问题 3：上传按钮不可用或 Swift 面板不显示

#### 原因
- Horizon 没有检测到 Swift 服务
- Swift 面板被禁用

#### 解决方案

```bash
# 1. 检查 Swift 服务在 Keystone 中注册
source /root/admin-openrc
openstack service list | grep object-store
openstack endpoint list | grep object-store

# 2. 检查 Horizon 配置
grep "OPENSTACK_ENABLE_SWIFT" /etc/openstack-dashboard/local_settings

# 应该是：OPENSTACK_ENABLE_SWIFT = True

# 3. 如果配置错误，重新部署 Horizon
ansible-playbook -i inventory/hosts playbooks/deployment/07-optional.yml --tags horizon

# 4. 清理浏览器缓存后重新登录
```

### 问题 4：上传提示权限错误

#### 原因
- 用户没有 Swift 操作权限
- 容器权限设置问题

#### 解决方案

```bash
# 1. 验证用户权限
source /root/admin-openrc
openstack role assignment list --user admin --project admin

# 2. 确保用户有必要的角色
# Admin 用户应该有 admin 角色

# 3. 测试用户的 Swift 访问
source /root/demo-openrc  # 使用普通用户
openstack container list
```

### 问题 5：上传后显示 404

#### 原因
- Swift 副本复制延迟
- Ring 配置问题
- 存储节点故障

#### 解决方案

参考 `roles/swift/TROUBLESHOOTING.md` 中的详细诊断步骤

**快速检查：**
```bash
# 1. 检查 Swift 存储节点
swift-recon --all

# 2. 检查设备挂载
ansible swift_storage -i inventory/hosts -m shell -a "df -h | grep srv"

# 3. 等待副本同步
sleep 60

# 4. 重新检查
openstack object list CONTAINER_NAME
```

---

## ✅ 完整验证流程

### 通过 Horizon 测试

1. **登录 Horizon**
   - 访问：`http://VIP_ADDRESS/dashboard`
   - 用户名：admin
   - 密码：你的管理员密码

2. **创建容器**
   - 项目 → 对象存储 → 容器
   - 点击 "+ 容器"
   - 输入容器名称，点击创建

3. **上传文件**
   - 进入容器
   - 点击 "上传对象"
   - 选择文件上传
   - 等待上传完成

4. **验证**
   - 查看容器中的对象列表
   - 点击对象名称查看详情
   - 尝试下载

### 命令行验证

```bash
# 1. 验证容器和对象存在
source /root/admin-openrc
openstack container list
openstack object list CONTAINER_NAME

# 2. 检查后端存储
ssh swift-storage01
find /srv/node/ -name "*.data" -mmin -5  # 最近5分钟的文件

# 3. 查看 Swift 日志
tail -50 /var/log/swift/proxy.log
tail -50 /var/log/swift/object.log
```

---

## 🛠️ 手动修复配置

如果自动部署的配置有问题，可以手动修复：

### 1. 优化 Horizon Swift 配置

```bash
vim /etc/openstack-dashboard/local_settings

# 找到 Swift 配置部分，修改为：
OPENSTACK_ENABLE_SWIFT = True

SWIFT_FILE_TRANSFER_CHUNK_SIZE = 5 * 1024 * 1024  # 5MB chunks

OPENSTACK_SWIFT_FEATURES = {
    'can_set_mount_point': False,
    'can_set_password': False,
}

HORIZON_SWIFT_MAX_FILE_SIZE = 5368709120  # 5GB max

SWIFT_ENABLE_TEMPURL = True

FILE_UPLOAD_MAX_MEMORY_SIZE = 10737418240  # 10GB
DATA_UPLOAD_MAX_MEMORY_SIZE = 10737418240
FILE_UPLOAD_TEMP_DIR = '/var/tmp/horizon-uploads'
REQUEST_TIMEOUT = 3600
```

### 2. 创建并设置临时目录

```bash
mkdir -p /var/tmp/horizon-uploads
mkdir -p /var/tmp/swift-uploads
chown -R apache:apache /var/tmp/horizon-uploads
chown -R apache:apache /var/tmp/swift-uploads
chmod -R 755 /var/tmp/horizon-uploads
chmod -R 755 /var/tmp/swift-uploads

# SELinux 设置
chcon -R -t httpd_sys_rw_content_t /var/tmp/horizon-uploads
chcon -R -t httpd_sys_rw_content_t /var/tmp/swift-uploads
```

### 3. 配置 Apache

```bash
vim /etc/httpd/conf.d/openstack-dashboard.conf

# 在 <VirtualHost> 或 <Location> 中添加：
<Location "/dashboard">
    Timeout 3600
    ProxyTimeout 3600
    LimitRequestBody 5368709120
</Location>
```

### 4. 重启服务

```bash
systemctl restart httpd
```

---

## 🔍 Debug 模式

### 启用详细日志

```bash
# 1. 启用 Horizon Debug 模式
vim /etc/openstack-dashboard/local_settings
DEBUG = True

# 2. 修改日志级别
LOGGING = {
    'version': 1,
    'handlers': {
        'file': {
            'level': 'DEBUG',
            'class': 'logging.FileHandler',
            'filename': '/var/log/horizon/horizon.log',
        },
    },
    'loggers': {
        'swiftclient': {
            'handlers': ['file'],
            'level': 'DEBUG',
        },
        'openstack_dashboard': {
            'handlers': ['file'],
            'level': 'DEBUG',
        },
    },
}

# 3. 重启 Apache
systemctl restart httpd

# 4. 实时查看日志
tail -f /var/log/horizon/horizon.log | grep -i swift
```

### 使用浏览器开发者工具

1. **打开开发者工具**（F12）
2. **切换到 Network 标签**
3. **执行上传操作**
4. **查看请求和响应**
   - 检查 HTTP 状态码
   - 查看请求头和响应头
   - 检查 payload 数据

---

## 📊 性能优化建议

### 1. 调整 Chunk 大小

```python
# 根据网络带宽和文件大小调整
# 快速网络: 10MB
SWIFT_FILE_TRANSFER_CHUNK_SIZE = 10 * 1024 * 1024

# 慢速网络: 1MB
SWIFT_FILE_TRANSFER_CHUNK_SIZE = 1 * 1024 * 1024
```

### 2. 启用 Swift TempURL

```python
SWIFT_ENABLE_TEMPURL = True
# 允许生成临时下载链接，避免通过 Horizon 代理
```

### 3. 配置 CORS（如果需要直接上传）

在 Swift Proxy 配置中：
```ini
[filter:tempurl]
use = egg:swift#tempurl

[filter:cors]
use = egg:swift#cors
allowed_origin = http://HORIZON_ADDRESS
```

---

## 🚨 紧急恢复

如果 Horizon Swift 完全无法工作：

```bash
# 1. 检查 Swift 服务本身是否正常
source /root/admin-openrc
openstack object list  # 如果失败，问题在 Swift

# 2. 重新部署 Horizon
ansible-playbook -i inventory/hosts playbooks/deployment/07-optional.yml --tags horizon

# 3. 清理缓存
rm -rf /var/cache/httpd/*
rm -rf /tmp/django_cache*
systemctl restart memcached
systemctl restart httpd

# 4. 测试
# 浏览器隐身模式访问 Horizon
```

---

## 📝 检查清单

部署或修复后，按此清单验证：

- [ ] Swift 命令行功能正常
- [ ] Horizon 配置中 `OPENSTACK_ENABLE_SWIFT = True`
- [ ] 临时目录存在且权限正确（apache:apache）
- [ ] SELinux 上下文正确或已禁用
- [ ] Apache 错误日志没有 Swift 相关错误
- [ ] Horizon 日志没有 swiftclient 错误
- [ ] 可以在 Horizon 中看到"对象存储"菜单
- [ ] 可以创建容器
- [ ] 可以上传小文件（<1MB）
- [ ] 可以上传大文件（>100MB）
- [ ] 上传后可以立即看到对象
- [ ] 可以下载对象
- [ ] 可以删除对象

---

**文档版本**: v1.0  
**更新日期**: 2025-10-29  
**相关文档**: 
- `roles/swift/TROUBLESHOOTING.md` - Swift 后端故障排查
- `docs/OpenStack组件运维命令参考.md` - Swift 运维命令
