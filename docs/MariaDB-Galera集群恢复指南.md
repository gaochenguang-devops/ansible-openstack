# MariaDB Galera 集群恢复指南

## 🔍 问题描述

重启后 MariaDB Galera 集群无法启动，报错：

```
[ERROR] WSREP: failed to open gcomm backend connection: 110: failed to reach primary view: 110 (Connection timed out)
[ERROR] WSREP: gcs connect failed: Connection timed out
[ERROR] WSREP: wsrep::connect(gcomm://192.168.10.10,192.168.10.20,192.168.10.30) failed: 7
```

---

## 📋 问题原因

### Galera 集群启动机制

Galera 集群有两种启动方式：

1. **正常启动**：加入已存在的集群
2. **引导启动**：创建新集群（第一个节点）

### 为什么会失败？

当所有节点都关闭后：
- ❌ 每个节点都尝试加入集群
- ❌ 但集群不存在（所有节点都关闭了）
- ❌ 无法达到 Primary View（法定人数）
- ❌ 启动失败

**需要手动指定一个节点作为引导节点来重建集群。**

---

## ✅ 解决方案

### 方案1：使用 Ansible Playbook（推荐）

**最简单的方法**：

```bash
ansible-playbook -i inventory/hosts.ha \
  playbooks/maintenance/recover-galera-cluster.yml
```

**Playbook 会自动**：
1. 停止所有节点
2. 检查每个节点的数据状态
3. 选择引导节点
4. 引导集群启动
5. 依次启动其他节点
6. 验证集群状态

---

### 方案2：手动恢复（分步执行）

#### 步骤1：停止所有节点

```bash
# 在所有 MariaDB 节点上
systemctl stop mariadb

# 或使用 ansible
ansible mariadb -i inventory/hosts.ha -m systemd -a "name=mariadb state=stopped"
```

#### 步骤2：检查数据状态

```bash
# 在所有节点上检查
cat /var/lib/mysql/grastate.dat

# 输出示例：
# GALERA saved state
# version: 2.1
# uuid:    xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
# seqno:   1234  ← 查看这个值
# safe_to_bootstrap: 0
```

**选择引导节点**：
- 选择 `seqno` **最大**的节点
- 或 `safe_to_bootstrap: 1` 的节点
- 通常选择 **最后关闭**的节点

#### 步骤3：引导集群

在选定的引导节点上（假设是 controller01）：

```bash
# 方法1: 使用 galera_new_cluster 命令（推荐）
galera_new_cluster

# 方法2: 使用 bootstrap 服务
systemctl start mariadb@bootstrap

# 方法3: 如果上述都不可用，临时修改配置
vi /etc/my.cnf.d/galera.cnf
# 修改: wsrep_cluster_address="gcomm://"
systemctl start mariadb
# 启动后改回: wsrep_cluster_address="gcomm://192.168.10.10,192.168.10.20,192.168.10.30"
systemctl restart mariadb
```

#### 步骤4：验证引导节点

```bash
# 检查服务状态
systemctl status mariadb

# 检查集群状态
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_%';"

# 关键状态：
# wsrep_cluster_size: 1  ← 目前只有一个节点
# wsrep_cluster_status: Primary  ← 集群是主集群
# wsrep_local_state_comment: Synced  ← 节点已同步
```

#### 步骤5：启动其他节点

```bash
# 在 controller02 上
systemctl start mariadb

# 在 controller03 上
systemctl start mariadb

# 或使用 ansible
ansible mariadb -i inventory/hosts.ha -m systemd -a "name=mariadb state=started" \
  --limit controller02,controller03
```

#### 步骤6：验证集群

```bash
# 在任意节点检查
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_cluster_size';"

# 应该显示：
# +--------------------+-------+
# | Variable_name      | Value |
# +--------------------+-------+
# | wsrep_cluster_size | 3     |  ← 3个节点
# +--------------------+-------+
```

---

## 🔍 关键状态检查

### 重要的 WSREP 状态变量

```sql
-- 检查所有 wsrep 状态
SHOW STATUS LIKE 'wsrep_%';

-- 关键状态解释
```

| 变量 | 正常值 | 说明 |
|------|--------|------|
| `wsrep_cluster_size` | `3` | 集群节点数 |
| `wsrep_cluster_status` | `Primary` | 集群状态（主集群）|
| `wsrep_local_state_comment` | `Synced` | 本地节点状态 |
| `wsrep_connected` | `ON` | 是否连接到集群 |
| `wsrep_ready` | `ON` | 是否准备好接受请求 |
| `wsrep_incoming_addresses` | 3个IP | 集群成员地址 |

### 检查脚本

```bash
#!/bin/bash
# check-galera-status.sh

mysql -u root -p${MYSQL_ROOT_PASSWORD} -e "
SELECT 
    VARIABLE_NAME, 
    VARIABLE_VALUE 
FROM information_schema.GLOBAL_STATUS 
WHERE VARIABLE_NAME IN (
    'wsrep_cluster_size',
    'wsrep_cluster_status',
    'wsrep_local_state_comment',
    'wsrep_connected',
    'wsrep_ready',
    'wsrep_incoming_addresses'
);"
```

---

## 🚨 常见错误和解决

### 错误1: seqno = -1

```bash
# grastate.dat 显示
seqno: -1
safe_to_bootstrap: 0
```

**原因**：节点异常关闭，状态不一致。

**解决**：
```bash
# 手动设置为可引导
vi /var/lib/mysql/grastate.dat
# 修改: safe_to_bootstrap: 1

# 然后引导集群
galera_new_cluster
```

### 错误2: 无法达到法定人数

```
[ERROR] WSREP: failed to reach primary view
```

**原因**：集群配置问题或网络问题。

**解决**：
```bash
# 1. 检查网络连通性
ping 192.168.10.10
ping 192.168.10.20
ping 192.168.10.30

# 2. 检查防火墙
firewall-cmd --list-all
# 确保 4567, 4568, 4444 端口开放

# 3. 检查配置文件
cat /etc/my.cnf.d/galera.cnf
# 确保 wsrep_cluster_address 正确
```

### 错误3: Split Brain（脑裂）

```
[ERROR] WSREP: gcs/src/gcs_core.cpp:gcs_core_open():208: Failed to open backend connection
```

**原因**：多个节点都尝试引导集群。

**解决**：
```bash
# 1. 停止所有节点
systemctl stop mariadb

# 2. 只在一个节点上引导
galera_new_cluster

# 3. 依次启动其他节点
systemctl start mariadb
```

---

## 🛡️ 预防措施

### 1. 优雅关闭集群

```bash
# 按顺序关闭（从最后一个开始）
# controller03
systemctl stop mariadb

# controller02
systemctl stop mariadb

# controller01（最后）
systemctl stop mariadb
```

### 2. 设置 safe_to_bootstrap

在计划维护前，标记引导节点：

```bash
# 在预定的引导节点（controller01）上
vi /var/lib/mysql/grastate.dat
# 修改: safe_to_bootstrap: 1
```

### 3. 自动恢复脚本

创建 systemd 服务自动检测并恢复：

```ini
# /etc/systemd/system/galera-recovery.service
[Unit]
Description=Galera Cluster Recovery
After=network.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/galera-recovery.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
```

```bash
#!/bin/bash
# /usr/local/bin/galera-recovery.sh

# 检查是否是第一个节点
if [[ "$(hostname)" == "controller01" ]]; then
    # 检查集群是否需要引导
    if ! systemctl is-active mariadb >/dev/null 2>&1; then
        sleep 10  # 等待其他节点
        # 尝试正常启动
        systemctl start mariadb || {
            # 如果失败，尝试引导
            galera_new_cluster
        }
    fi
fi
```

---

## 📊 集群状态监控

### 监控脚本

```bash
#!/bin/bash
# monitor-galera.sh

while true; do
    clear
    echo "=========================================="
    echo "MariaDB Galera 集群状态"
    echo "=========================================="
    
    mysql -u root -p${MYSQL_ROOT_PASSWORD} -e "
    SELECT 
        VARIABLE_NAME as '状态项', 
        VARIABLE_VALUE as '值'
    FROM information_schema.GLOBAL_STATUS 
    WHERE VARIABLE_NAME IN (
        'wsrep_cluster_size',
        'wsrep_cluster_status',
        'wsrep_local_state_comment'
    );"
    
    echo ""
    echo "集群成员："
    mysql -u root -p${MYSQL_ROOT_PASSWORD} -e "
    SELECT VARIABLE_VALUE 
    FROM information_schema.GLOBAL_STATUS 
    WHERE VARIABLE_NAME = 'wsrep_incoming_addresses';" | grep -v VARIABLE_VALUE
    
    sleep 5
done
```

### Ansible 监控任务

```yaml
- name: 监控 Galera 集群状态
  hosts: mariadb
  tasks:
    - name: 检查集群状态
      shell: |
        mysql -u root -p{{ mariadb_root_password }} -e "
        SELECT VARIABLE_NAME, VARIABLE_VALUE 
        FROM information_schema.GLOBAL_STATUS 
        WHERE VARIABLE_NAME IN (
          'wsrep_cluster_size',
          'wsrep_cluster_status',
          'wsrep_local_state_comment'
        );"
      register: cluster_status
      changed_when: false
      
    - name: 显示状态
      debug:
        var: cluster_status.stdout_lines
```

---

## 🔧 故障排查清单

### 启动前检查

- [ ] 所有节点的 MariaDB 已停止
- [ ] 检查 `/var/lib/mysql/grastate.dat` 中的 seqno
- [ ] 选择 seqno 最大的节点作为引导节点
- [ ] 检查网络连通性（ping 所有节点）
- [ ] 检查防火墙规则（端口 4567, 4568, 4444）

### 引导过程检查

- [ ] 引导节点成功启动
- [ ] `wsrep_cluster_status = Primary`
- [ ] `wsrep_local_state_comment = Synced`
- [ ] 其他节点成功加入
- [ ] `wsrep_cluster_size = 3`

### 如果失败

1. **检查日志**
   ```bash
   tail -f /var/log/mariadb/mariadb.log
   journalctl -u mariadb -f
   ```

2. **检查配置**
   ```bash
   cat /etc/my.cnf.d/galera.cnf
   ```

3. **检查进程**
   ```bash
   ps aux | grep mysql
   ```

4. **检查端口**
   ```bash
   ss -tlnp | grep -E '3306|4567|4568|4444'
   ```

---

## 📝 快速参考

### 一键恢复命令

```bash
# 使用 Ansible Playbook
ansible-playbook -i inventory/hosts.ha \
  playbooks/maintenance/recover-galera-cluster.yml
```

### 手动恢复步骤

```bash
# 1. 停止所有节点
ansible mariadb -i inventory/hosts.ha -m systemd -a "name=mariadb state=stopped"

# 2. 在 controller01 上引导
ssh controller01 'galera_new_cluster'

# 3. 启动其他节点
ansible mariadb -i inventory/hosts.ha -m systemd -a "name=mariadb state=started" \
  --limit controller02,controller03

# 4. 验证
ansible mariadb[0] -i inventory/hosts.ha -m shell \
  -a "mysql -u root -p${MYSQL_ROOT_PASSWORD} -e \"SHOW STATUS LIKE 'wsrep_cluster_size';\""
```

---

## 🎯 最佳实践

1. **计划维护时优雅关闭**
   - 从后往前关闭节点
   - 标记 safe_to_bootstrap

2. **定期备份**
   ```bash
   mysqldump --all-databases --single-transaction > backup.sql
   ```

3. **监控集群状态**
   - 使用监控脚本
   - 设置告警

4. **文档化恢复流程**
   - 记录引导节点选择规则
   - 保存恢复脚本

5. **测试恢复流程**
   - 定期演练恢复过程
   - 验证恢复时间

---

**创建日期**: 2024-10-27  
**适用版本**: MariaDB 10.x + Galera  
**集群配置**: 3 节点高可用
