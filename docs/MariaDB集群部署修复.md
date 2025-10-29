# MariaDB Galera 集群部署问题修复

## 问题描述

部署 MariaDB Galera 集群时，第一个节点（引导节点）启动失败：

```
TASK [mariadb : 等待集群初始化完成]
fatal: [controller01]: FAILED! => {
  "changed": false, 
  "elapsed": 60, 
  "msg": "Timeout when waiting for 192.168.10.10:3306"
}
```

## 根本原因

**引导节点没有实际启动**，因为原始代码中的条件判断有问题：

```yaml
- name: 使用 mysqld_safe 启动引导节点
  shell: |
    nohup mysqld_safe --wsrep-new-cluster > /var/log/mariadb/bootstrap.log 2>&1 &
    sleep 10
  when: cluster_init.failed | default(false)  # ❌ 问题：cluster_init 变量不存在
```

由于 `cluster_init` 变量在这一步之前根本没有定义，`default(false)` 导致条件永远为 `false`，引导节点永远不会启动。

## 修复方案

### 1. 修改引导节点启动逻辑

采用**多重尝试机制**，按优先级依次尝试三种启动方法：

```yaml
# 方法1: galera_new_cluster（推荐）
- name: 尝试使用 galera_new_cluster 启动引导节点
  shell: galera_new_cluster
  register: cluster_init
  failed_when: false
  changed_when: cluster_init.rc == 0

# 方法2: systemd（备用）
- name: 使用 systemd 启动引导节点（如果 galera_new_cluster 失败）
  systemd:
    name: mariadb
    state: started
  when: cluster_init.rc != 0
  register: systemd_start
  failed_when: false

# 方法3: mysqld_safe（最后尝试）
- name: 使用 mysqld_safe 启动引导节点（最后的尝试）
  shell: |
    nohup mysqld_safe --wsrep-new-cluster > /var/log/mariadb/bootstrap.log 2>&1 &
    sleep 10
  when: 
    - cluster_init.rc != 0
    - systemd_start.failed | default(false)
```

### 2. 增加验证步骤

```yaml
- name: 验证集群已启动
  shell: mysql -e "SHOW STATUS LIKE 'wsrep_ready';" | grep ON
  retries: 5
  delay: 3
  until: wsrep_ready.rc == 0
  register: wsrep_ready
  changed_when: false
```

### 3. 延长超时时间

```yaml
- name: 等待集群初始化完成
  wait_for:
    host: "{{ ansible_host }}"
    port: 3306
    delay: 5
    timeout: 120  # 从 60 秒增加到 120 秒
    state: started
```

## 部署流程

### 完整部署步骤

```bash
# 1. 清理旧的部署（如果存在）
ansible-playbook -i inventory/hosts.ha playbooks/cleanup/cleanup-ha.yml \
  --tags mariadb

# 2. 重新部署 MariaDB 集群
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml \
  --tags mariadb

# 3. 验证集群状态
ansible mariadb -i inventory/hosts.ha -m shell \
  -a "mysql -u root -p<password> -e 'SHOW STATUS LIKE \"wsrep_cluster_size\";'"
```

### 手动启动集群（故障排查）

如果自动部署仍然失败，可以手动启动：

#### 在第一个节点 (controller01)

```bash
# 1. 停止 MariaDB
systemctl stop mariadb

# 2. 清理旧状态（可选）
rm -f /var/lib/mysql/grastate.dat

# 3. 启动引导节点
galera_new_cluster

# 或使用
systemctl start mariadb --wsrep-new-cluster

# 4. 验证启动
mysql -e "SHOW STATUS LIKE 'wsrep_cluster_size';"
# 应该显示: wsrep_cluster_size | 1

# 5. 验证集群就绪
mysql -e "SHOW STATUS LIKE 'wsrep_ready';"
# 应该显示: wsrep_ready | ON
```

#### 在其他节点 (controller02, controller03)

```bash
# 在 controller02 和 controller03 上执行

# 1. 启动 MariaDB
systemctl start mariadb

# 2. 等待加入集群（约10-30秒）
systemctl status mariadb

# 3. 验证集群大小
mysql -e "SHOW STATUS LIKE 'wsrep_cluster_size';"
# 应该显示递增: 1 -> 2 -> 3
```

## 验证集群

### 1. 检查集群大小

```bash
# 在任一节点执行
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_cluster_size';"

# 期望输出
+--------------------+-------+
| Variable_name      | Value |
+--------------------+-------+
| wsrep_cluster_size | 3     |
+--------------------+-------+
```

### 2. 检查集群状态

```bash
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_%';" | grep -E "wsrep_cluster_status|wsrep_local_state_comment|wsrep_ready"

# 期望输出
wsrep_cluster_status         | Primary
wsrep_local_state_comment    | Synced
wsrep_ready                  | ON
```

### 3. 检查所有节点

```bash
# 在所有节点上执行
for node in controller01 controller02 controller03; do
  echo "=== $node ==="
  ssh $node "mysql -e \"SHOW STATUS LIKE 'wsrep_local_state_comment';\" 2>/dev/null"
done

# 所有节点应该显示: Synced
```

### 4. 测试数据同步

```bash
# 在 controller01 创建测试数据库
mysql -u root -p << EOF
CREATE DATABASE IF NOT EXISTS test_cluster;
USE test_cluster;
CREATE TABLE test (id INT, name VARCHAR(50));
INSERT INTO test VALUES (1, 'controller01');
EOF

# 在 controller02 验证
ssh controller02 "mysql -e 'SELECT * FROM test_cluster.test;'"

# 在 controller03 验证
ssh controller03 "mysql -e 'SELECT * FROM test_cluster.test;'"

# 清理测试数据
mysql -u root -p -e "DROP DATABASE test_cluster;"
```

## 常见问题排查

### 问题 1: galera_new_cluster 命令不存在

**原因**: CentOS 7 的 MariaDB 包可能没有包含此脚本

**解决方案**:
```bash
# 创建 galera_new_cluster 脚本
cat > /usr/bin/galera_new_cluster << 'EOF'
#!/bin/bash
systemctl set-environment _WSREP_NEW_CLUSTER='--wsrep-new-cluster'
systemctl start mariadb
systemctl set-environment _WSREP_NEW_CLUSTER=''
EOF

chmod +x /usr/bin/galera_new_cluster
```

### 问题 2: 引导节点启动后立即停止

**排查步骤**:
```bash
# 查看 MariaDB 日志
tail -100 /var/log/mariadb/mariadb.log

# 查看系统日志
journalctl -u mariadb -n 100

# 常见错误原因
# 1. 端口 3306、4567、4568 被占用
netstat -tlnp | grep -E '3306|4567|4568'

# 2. 防火墙阻止
firewall-cmd --list-all

# 3. SELinux 问题
getenforce
ausearch -m avc -ts recent | grep mysql
```

### 问题 3: 节点无法加入集群

**可能原因**:
1. **防火墙未开放端口**
2. **第一个节点未完全启动**
3. **集群地址配置错误**

**解决方案**:
```bash
# 1. 检查防火墙
firewall-cmd --list-ports
# 应该包含: 3306/tcp 4567/tcp 4568/tcp 4444/tcp

# 2. 检查集群配置
cat /etc/my.cnf.d/galera.cnf | grep wsrep_cluster_address
# 应该是: gcomm://192.168.10.10,192.168.10.20,192.168.10.30

# 3. 检查第一个节点状态
ssh controller01 "mysql -e \"SHOW STATUS LIKE 'wsrep_ready';\""

# 4. 查看节点日志
tail -f /var/log/mariadb/mariadb.log
```

### 问题 4: 集群处于 Non-Primary 状态

```bash
# 检查状态
mysql -e "SHOW STATUS LIKE 'wsrep_cluster_status';"
# 显示: Non-Primary

# 解决方案：重新引导集群
# 1. 停止所有节点
ansible mariadb -i inventory/hosts.ha -m systemd -a "name=mariadb state=stopped"

# 2. 在第一个节点引导
ssh controller01 "galera_new_cluster"

# 3. 启动其他节点
ssh controller02 "systemctl start mariadb"
ssh controller03 "systemctl start mariadb"
```

## 配置检查清单

- [ ] **网络连通性**: 所有节点之间可以互相访问
- [ ] **主机名解析**: `/etc/hosts` 配置正确
- [ ] **防火墙规则**: 开放 3306, 4567, 4568, 4444 端口
- [ ] **SELinux**: 已关闭或配置正确
- [ ] **集群地址**: `wsrep_cluster_address` 包含所有节点
- [ ] **节点地址**: `wsrep_node_address` 为本机管理网IP
- [ ] **Galera 库**: `/usr/lib64/galera/libgalera_smm.so` 存在
- [ ] **日志目录**: `/var/log/mariadb` 存在且可写
- [ ] **数据目录**: `/var/lib/mysql` 权限为 mysql:mysql

## 配置文件示例

### /etc/my.cnf.d/openstack.cnf
```ini
[mysqld]
bind-address = 192.168.10.10
default-storage-engine = innodb
innodb_file_per_table = on
max_connections = 4096
collation-server = utf8_general_ci
character-set-server = utf8
```

### /etc/my.cnf.d/galera.cnf
```ini
[galera]
wsrep_on=ON
wsrep_provider=/usr/lib64/galera/libgalera_smm.so
wsrep_cluster_name="openstack_cluster"
wsrep_cluster_address="gcomm://192.168.10.10,192.168.10.20,192.168.10.30"
wsrep_node_address="192.168.10.10"
wsrep_node_name="controller01"
wsrep_sst_method=rsync
wsrep_slave_threads=4

innodb_autoinc_lock_mode=2
binlog_format=ROW
default_storage_engine=InnoDB
```

## 监控集群健康

### 创建监控脚本

```bash
cat > /usr/local/bin/check-galera.sh << 'EOF'
#!/bin/bash
echo "=== Galera Cluster Status ==="
mysql -e "SHOW STATUS LIKE 'wsrep_%';" | grep -E "wsrep_cluster_size|wsrep_cluster_status|wsrep_local_state_comment|wsrep_ready|wsrep_connected"
EOF

chmod +x /usr/local/bin/check-galera.sh

# 运行监控
/usr/local/bin/check-galera.sh
```

### 期望输出
```
wsrep_cluster_size           | 3
wsrep_cluster_status         | Primary
wsrep_local_state_comment    | Synced
wsrep_ready                  | ON
wsrep_connected              | ON
```

## 性能优化建议

1. **调整缓存大小** (根据实际内存)
```ini
wsrep_provider_options="gcache.size=1G; gcache.page_size=1G"
```

2. **增加复制线程**
```ini
wsrep_slave_threads=8  # 根据 CPU 核心数调整
```

3. **优化 InnoDB**
```ini
innodb_buffer_pool_size=4G  # 根据内存大小调整
innodb_log_file_size=512M
innodb_flush_method=O_DIRECT
```

## 相关文档

- MariaDB Galera 官方文档: https://mariadb.com/kb/en/galera-cluster/
- OpenStack MariaDB 配置: https://docs.openstack.org/ha-guide/shared-database.html
