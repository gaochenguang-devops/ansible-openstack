# Horizon 镜像上传功能配置修复

## 问题描述
Horizon Dashboard 提示：
```
当前的 Horizon 设置指示没有有效的镜像创建方法。
需要允许提供上传一个镜像的位置和（或）从本地文件系统上传来支持镜像创建。
```

## 已修复的配置

### 1. local_settings.j2 配置
```python
# Image upload configuration - Enable all upload methods
HORIZON_IMAGES_UPLOAD_MODE = 'direct'
HORIZON_IMAGES_ALLOW_UPLOAD = True

# File upload size limits (5GB)
FILE_UPLOAD_MAX_MEMORY_SIZE = 5368709120
DATA_UPLOAD_MAX_MEMORY_SIZE = 5368709120

# Allow temporary file upload
FILE_UPLOAD_TEMP_DIR = '/tmp'
FILE_UPLOAD_HANDLERS = [
    'django.core.files.uploadhandler.TemporaryFileUploadHandler',
]

# Image format configuration
OPENSTACK_IMAGE_BACKEND = {
    'image_formats': [
        ('qcow2', _('QCOW2 - QEMU Emulator')),
        ('raw', _('Raw')),
        ('iso', _('ISO - Optical Disk Image')),
        ('vmdk', _('VMDK - Virtual Machine Disk')),
        # ... more formats
    ]
}
```

### 2. Apache 配置 (openstack-dashboard.conf.j2)
```apache
# Allow large file uploads (5GB for image upload)
LimitRequestBody 5368709120
```

## 部署步骤

### 方法1：使用 Ansible 自动部署（推荐）

```bash
# 重新部署 Horizon
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml \
  --tags horizon

# 验证配置文件
ansible horizon -i inventory/hosts.ha -m shell \
  -a "grep -A 5 'HORIZON_IMAGES' /etc/openstack-dashboard/local_settings"
```

### 方法2：手动配置

#### 步骤 1: 更新配置文件

在所有 Horizon 节点上执行：

```bash
# 备份原配置
cp /etc/openstack-dashboard/local_settings /etc/openstack-dashboard/local_settings.backup

# 编辑配置
vi /etc/openstack-dashboard/local_settings
```

在 `OPENSTACK_HYPERVISOR_FEATURES` 之后添加：

```python
# Image upload configuration - Enable all upload methods
HORIZON_IMAGES_UPLOAD_MODE = 'direct'
HORIZON_IMAGES_ALLOW_UPLOAD = True

# Image format configuration
OPENSTACK_IMAGE_BACKEND = {
    'image_formats': [
        ('', 'Select format'),
        ('qcow2', 'QCOW2 - QEMU Emulator'),
        ('raw', 'Raw'),
        ('iso', 'ISO - Optical Disk Image'),
        ('vmdk', 'VMDK - Virtual Machine Disk'),
        ('vhd', 'VHD - Virtual Hard Disk'),
        ('vhdx', 'VHDX - Large Virtual Hard Disk'),
        ('vdi', 'VDI - Virtual Disk Image'),
        ('ova', 'OVA - Open Virtual Appliance'),
        ('docker', 'Docker'),
        ('aki', 'AKI - Amazon Kernel Image'),
        ('ami', 'AMI - Amazon Machine Image'),
        ('ari', 'ARI - Amazon Ramdisk Image'),
    ]
}

# Image custom properties
IMAGE_CUSTOM_PROPERTY_TITLES = {
    "architecture": "Architecture",
    "kernel_id": "Kernel ID",
    "ramdisk_id": "Ramdisk ID",
    "image_state": "Euca2ools state",
    "project_id": "Project ID",
    "image_type": "Image Type",
}

# File upload size limits (5GB)
FILE_UPLOAD_MAX_MEMORY_SIZE = 5368709120
DATA_UPLOAD_MAX_MEMORY_SIZE = 5368709120

# Allow temporary file upload
FILE_UPLOAD_TEMP_DIR = '/tmp'
FILE_UPLOAD_HANDLERS = [
    'django.core.files.uploadhandler.TemporaryFileUploadHandler',
]
```

#### 步骤 2: 更新 Apache 配置

```bash
vi /etc/httpd/conf.d/openstack-dashboard.conf
```

在 `WSGIApplicationGroup dashboard` 之后添加：

```apache
# Allow large file uploads (5GB for image upload)
LimitRequestBody 5368709120
```

#### 步骤 3: 确保临时目录权限

```bash
# 确保 /tmp 目录 apache 用户可写
chmod 1777 /tmp

# 或创建专用临时目录
mkdir -p /var/tmp/horizon-uploads
chown apache:apache /var/tmp/horizon-uploads
chmod 755 /var/tmp/horizon-uploads

# 然后修改 local_settings 中的：
# FILE_UPLOAD_TEMP_DIR = '/var/tmp/horizon-uploads'
```

#### 步骤 4: 重启服务

```bash
# 重启 Apache
systemctl restart httpd

# 验证状态
systemctl status httpd

# 检查错误日志
tail -f /var/log/httpd/error_log
```

## 验证步骤

### 1. 清除浏览器缓存
- Chrome/Edge: Ctrl + Shift + Delete
- 或使用无痕模式

### 2. 登录 Horizon
```
URL: http://192.168.10.100/dashboard
用户名: admin
域: Default
密码: <your_keystone_admin_password>
```

### 3. 测试镜像创建

导航到: **项目 → 计算 → 镜像 → 创建镜像**

应该看到以下选项：
- ✅ **镜像源: 文件** - 从本地上传
- ✅ **镜像源: 镜像位置** - 从 URL 下载

### 4. 上传测试镜像

```
镜像名称: cirros-test
镜像源: 文件
文件: [选择本地 cirros-0.5.2-x86_64-disk.img]
格式: QCOW2 - QEMU Emulator
最小磁盘(GB): 1
最小内存(MB): 64
可见性: 公开
受保护: 否
```

点击"创建镜像"，应该能看到上传进度。

## 故障排查

### 问题 1: 仍然提示无有效上传方法

**解决方案**:
```bash
# 检查配置是否生效
python3 << EOF
import sys
sys.path.insert(0, '/usr/share/openstack-dashboard')
from openstack_dashboard import settings
print("HORIZON_IMAGES_UPLOAD_MODE:", getattr(settings, 'HORIZON_IMAGES_UPLOAD_MODE', 'NOT SET'))
print("HORIZON_IMAGES_ALLOW_UPLOAD:", getattr(settings, 'HORIZON_IMAGES_ALLOW_UPLOAD', 'NOT SET'))
EOF

# 强制重启并清除缓存
systemctl stop httpd
rm -rf /var/cache/httpd/*
systemctl start httpd
```

### 问题 2: 上传文件过大被拒绝

**解决方案**:
```bash
# 检查 Apache 限制
grep -r "LimitRequestBody" /etc/httpd/

# 检查 Django 限制
grep "FILE_UPLOAD_MAX_MEMORY_SIZE" /etc/openstack-dashboard/local_settings

# 检查 SELinux
getenforce
# 如果是 Enforcing，临时禁用测试
setenforce 0
# 或添加 SELinux 规则
setsebool -P httpd_tmp_exec on
```

### 问题 3: 权限错误

**解决方案**:
```bash
# 检查文件权限
ls -la /etc/openstack-dashboard/local_settings
# 应该是: -rw-r----- root apache

# 检查临时目录
ls -ld /tmp
# 应该是: drwxrwxrwt

# 检查 Apache 进程用户
ps aux | grep httpd | head -2
```

### 问题 4: 查看详细错误

```bash
# Horizon 日志
tail -f /var/log/horizon/horizon.log

# Apache 错误日志
tail -f /var/log/httpd/error_log

# Django 调试
# 临时启用 DEBUG 模式
sed -i 's/DEBUG = False/DEBUG = True/' /etc/openstack-dashboard/local_settings
systemctl restart httpd
# 测试后记得改回来
```

## 配置参数说明

| 参数 | 值 | 说明 |
|------|-----|------|
| `HORIZON_IMAGES_UPLOAD_MODE` | `'direct'` | 启用直接上传模式 |
| `HORIZON_IMAGES_ALLOW_UPLOAD` | `True` | 允许从本地上传 |
| `FILE_UPLOAD_MAX_MEMORY_SIZE` | `5368709120` | Django 内存限制 (5GB) |
| `DATA_UPLOAD_MAX_MEMORY_SIZE` | `5368709120` | Django 数据限制 (5GB) |
| `LimitRequestBody` | `5368709120` | Apache 请求限制 (5GB) |
| `FILE_UPLOAD_TEMP_DIR` | `'/tmp'` | 临时文件目录 |

## 推荐的镜像上传方式

### 小镜像 (< 500MB)
使用 Horizon Web 界面上传

### 大镜像 (> 500MB)
使用命令行上传：

```bash
# 在控制节点
source /root/admin-openrc

# 上传镜像
openstack image create "ubuntu-20.04" \
  --file /path/to/ubuntu-20.04-server-cloudimg-amd64.img \
  --disk-format qcow2 \
  --container-format bare \
  --public

# 查看上传进度
openstack image list
openstack image show ubuntu-20.04
```

## 常用镜像下载地址

```bash
# Cirros (测试用)
wget http://download.cirros-cloud.net/0.5.2/cirros-0.5.2-x86_64-disk.img

# Ubuntu 20.04
wget https://cloud-images.ubuntu.com/focal/current/focal-server-cloudimg-amd64.img

# CentOS 7
wget https://cloud.centos.org/centos/7/images/CentOS-7-x86_64-GenericCloud.qcow2

# Rocky Linux 8
wget https://download.rockylinux.org/pub/rocky/8/images/x86_64/Rocky-8-GenericCloud-Base.latest.x86_64.qcow2
```

## 完成后验证清单

- [ ] Horizon 界面显示"文件"和"镜像位置"两个选项
- [ ] 能够选择本地文件进行上传
- [ ] 上传小文件（如 Cirros）成功
- [ ] 镜像格式下拉框显示多种格式
- [ ] 无权限或大小限制错误
- [ ] Apache 错误日志无相关错误

## 相关文件

- `/etc/openstack-dashboard/local_settings` - Horizon 主配置
- `/etc/httpd/conf.d/openstack-dashboard.conf` - Apache 配置
- `/var/log/httpd/error_log` - Apache 错误日志
- `/var/log/horizon/horizon.log` - Horizon 应用日志

## 参考文档

- OpenStack Horizon 官方文档: https://docs.openstack.org/horizon/latest/
- Django File Uploads: https://docs.djangoproject.com/en/dev/topics/http/file-uploads/
