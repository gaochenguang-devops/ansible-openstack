# Cinder 存储配置说明

## 智能存储设备选择

Cinder role 现在支持智能检测并选择最合适的存储后端。

### 存储方案优先级

```
1. 真实块设备 /dev/sdb（优先）
   ↓ 如果不存在或已被使用
2. 回环设备文件（fallback）
```

## 方案一：使用真实块设备 /dev/sdb（推荐）

### 检测逻辑

```yaml
1. 检查 /dev/sdb 是否存在
2. 检查 /dev/sdb 是否已被其他 PV 使用
3. 如果存在且未使用 → 使用 /dev/sdb
```

### 配置步骤

```bash
# 部署时会自动检测并使用 /dev/sdb
ansible-playbook playbooks/deployment/site.yml --tags cinder
```

### 输出示例

```
========================================
Cinder 存储设备检测结果:
========================================
/dev/sdb 存在: True
/dev/sdb 可用: True
选择的存储方案: 使用真实块设备 /dev/sdb
========================================

✅ 成功使用 /dev/sdb 创建 cinder-volumes 卷组
```

### 优点

- ✅ 高性能（直接访问物理磁盘）
- ✅ 适合生产环境
- ✅ 无需额外配置开机自启

### 准备 /dev/sdb

```bash
# 方法一：添加新硬盘
# 在虚拟机中添加第二块硬盘，系统会自动识别为 /dev/sdb

# 方法二：创建分区
fdisk /dev/sdb
# 创建新分区
```

## 方案二：使用回环设备（测试环境）

### 自动 Fallback

当 `/dev/sdb` 不存在或已被使用时，自动使用回环设备：

```yaml
1. 创建 20GB 镜像文件: /var/lib/cinder/cinder-volumes.img
2. 挂载为回环设备
3. 创建 LVM PV 和 VG
4. 配置 systemd 服务确保开机自启
```

### 输出示例

```
========================================
⚠️  使用回环设备创建 cinder-volumes 卷组
========================================
回环设备文件: /var/lib/cinder/cinder-volumes.img
Systemd 服务: cinder-loopback.service
开机自启: 已启用

⚠️  性能较低，仅适用于测试环境
⚠️  生产环境请使用真实块设备 /dev/sdb

验证命令:
  systemctl status cinder-loopback
  losetup -a
  vgdisplay cinder-volumes
========================================
```

### 开机自启配置

**Systemd 服务文件**: `/etc/systemd/system/cinder-loopback.service`

```ini
[Unit]
Description=Setup loopback device for Cinder volumes
After=local-fs.target
Before=lvm2-activation.service openstack-cinder-volume.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStartPre=/usr/bin/test -f /var/lib/cinder/cinder-volumes.img
ExecStart=/usr/sbin/losetup -f /var/lib/cinder/cinder-volumes.img
ExecStop=/usr/sbin/losetup -d $(losetup -j /var/lib/cinder/cinder-volumes.img | awk -F: '{print $1}')

[Install]
WantedBy=multi-user.target
```

### 服务管理

```bash
# 查看服务状态
systemctl status cinder-loopback

# 手动启动
systemctl start cinder-loopback

# 重启服务
systemctl restart cinder-loopback

# 查看日志
journalctl -u cinder-loopback

# 验证回环设备
losetup -a
```

### 优点

- ✅ 无需额外硬盘
- ✅ 适合测试和开发
- ✅ systemd 保证开机自启
- ✅ 自动化配置

### 缺点

- ❌ 性能较低（多一层文件系统）
- ❌ 不适合生产环境
- ❌ 占用根分区空间

## 验证存储配置

### 检查 VG 状态

```bash
# 查看卷组
vgdisplay cinder-volumes

# 查看物理卷
pvdisplay

# 查看逻辑卷
lvdisplay
```

### 检查回环设备（如果使用）

```bash
# 查看所有回环设备
losetup -a

# 应该显示类似：
# /dev/loop0: [64769]:12345678 (/var/lib/cinder/cinder-volumes.img)

# 查看服务状态
systemctl status cinder-loopback

# 检查是否开机自启
systemctl is-enabled cinder-loopback
```

### 创建测试卷

```bash
source /root/admin-openrc

# 创建测试卷
openstack volume create --size 1 test-volume

# 查看卷状态
openstack volume list

# 查看 LVM 逻辑卷
lvdisplay cinder-volumes
```

## 重启测试（回环设备）

验证开机自启是否正常：

```bash
# 1. 重启服务器
reboot

# 2. 重启后检查
systemctl status cinder-loopback
losetup -a
vgdisplay cinder-volumes
systemctl status openstack-cinder-volume

# 3. 验证 Cinder 服务
openstack volume service list
```

## 切换存储方案

### 从回环设备切换到真实设备

```bash
# 1. 停止 Cinder 服务
systemctl stop openstack-cinder-volume

# 2. 停止回环设备服务
systemctl stop cinder-loopback
systemctl disable cinder-loopback

# 3. 卸载回环设备
losetup -d /dev/loop0

# 4. 删除旧的 VG
vgremove cinder-volumes

# 5. 准备新磁盘（/dev/sdb）
# 添加物理磁盘到虚拟机

# 6. 重新运行部署（自动检测并使用 /dev/sdb）
ansible-playbook playbooks/deployment/site.yml --tags cinder

# 7. 启动服务
systemctl start openstack-cinder-volume
```

## 故障排查

### 问题 1: 回环设备未挂载

**症状**: 重启后 `losetup -a` 没有输出

**解决**:
```bash
# 检查服务状态
systemctl status cinder-loopback

# 查看日志
journalctl -u cinder-loopback -n 50

# 手动挂载
losetup -f /var/lib/cinder/cinder-volumes.img

# 重启服务
systemctl restart cinder-loopback
```

### 问题 2: VG 不可用

**症状**: `vgdisplay cinder-volumes` 报错

**解决**:
```bash
# 扫描物理卷
pvscan

# 激活卷组
vgchange -ay cinder-volumes

# 如果还是不行，检查回环设备
losetup -a
```

### 问题 3: Cinder Volume 服务启动失败

**症状**: `systemctl status openstack-cinder-volume` 显示失败

**解决**:
```bash
# 1. 检查回环设备
systemctl status cinder-loopback
losetup -a

# 2. 检查 VG
vgdisplay cinder-volumes

# 3. 查看 Cinder 日志
tail -f /var/log/cinder/volume.log

# 4. 重启服务链
systemctl restart cinder-loopback
systemctl restart lvm2-lvmetad
systemctl restart openstack-cinder-volume
```

## 清理

使用清理剧本时会自动清理：

```bash
# 清理剧本会自动处理：
# - 停止 cinder-loopback 服务
# - 卸载回环设备
# - 删除回环设备镜像文件
# - 删除 systemd 服务文件
# - 删除 VG 和 PV

ansible-playbook playbooks/cleanup/cleanup-simple.yml --tags cinder
```

## 最佳实践

### 生产环境 ✅

- 使用真实块设备 `/dev/sdb`
- 独立存储节点
- 使用 SSD 或高性能 HDD
- 配置 RAID

### 测试环境 ⚠️

- 可以使用回环设备
- 单节点部署
- 资源有限场景

### 开发环境 ⚠️

- 回环设备足够
- All-in-One 部署
- 快速原型验证

---

**版本**: 2.0  
**更新日期**: 2025-10-28  
**特性**: 智能存储检测 + 回环设备开机自启
