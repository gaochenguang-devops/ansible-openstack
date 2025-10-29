# MariaDB Galera 集群故障排除

## 常见问题

### 1. galera_new_cluster 命令失败

**错误信息：**
```
/usr/bin/galera_new_cluster: line 31: return: can only `return' from a function or sourced script
```

**原因：**
- 不同版本的 CentOS/RHEL 中 `galera_new_cluster` 脚本实现不同
- 直接使用 `command` 模块执行可能失败

**解决方案：**
已在 `cluster.yml` 中实现两种启动方式：
1. 主方法：使用 `systemd` 启动 `mariadb@bootstrap`
2. 备用方法：使用 `mysqld_safe --wsrep-new-cluster`

### 2. 其他节点密码认证失败

**错误信息：**
```
ERROR 1045 (28000): Access denied for user 'root'@'localhost' (using password: YES)
```

**原因：**
- 第一个节点设置了 root 密码
- 其他节点需要等待数据同步才能使用密码

**解决方案：**
已在验证步骤中实现：
1. 先尝试使用密码连接
2. 失败时回退到无密码连接
3. 增加重试机制和等待时间

## 手动清理集群状态

如果需要重新初始化集群，请在所有节点上执行：

```bash
# 停止 MariaDB
systemctl stop mariadb

# 清理集群状态文件
rm -f /var/lib/mysql/grastate.dat
rm -f /var/lib/mysql/gvwstate.dat
rm -f /var/lib/mysql/galera.cache

# 重新部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags mariadb
```

或使用 Ansible playbook：

```bash
# 清理集群状态
ansible mariadb -i inventory/hosts.ha -m include_role -a "name=mariadb tasks_from=cleanup_cluster_state"

# 重新部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags mariadb
```

## 验证集群状态

在任意节点上执行：

```bash
# 检查集群大小
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_cluster_size';"

# 检查集群状态
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep%';" | grep -E "wsrep_cluster_size|wsrep_cluster_status|wsrep_local_state_comment"

# 检查集群成员
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_incoming_addresses';"
```

**正常输出示例：**
```
wsrep_cluster_size             3
wsrep_cluster_status           Primary
wsrep_local_state_comment      Synced
```

## 日志位置

```bash
# MariaDB 错误日志
/var/log/mariadb/mariadb.log

# 引导日志（备用方法）
/var/log/mariadb/bootstrap.log

# 系统日志
journalctl -u mariadb -n 100 --no-pager
```

## 常见解决步骤

### 完全重置集群

```bash
# 1. 停止所有节点
ansible mariadb -i inventory/hosts.ha -m systemd -a "name=mariadb state=stopped"

# 2. 清理数据目录（⚠️ 会删除所有数据）
ansible mariadb -i inventory/hosts.ha -m shell -a "rm -rf /var/lib/mysql/*"

# 3. 重新初始化
ansible mariadb -i inventory/hosts.ha -m command -a "mysql_install_db --user=mysql --datadir=/var/lib/mysql"

# 4. 重新部署
ansible-playbook -i inventory/hosts.ha playbooks/deployment/site-ha.yml --tags mariadb
```

### 单节点恢复

如果只有一个节点有问题：

```bash
# 在问题节点上
systemctl stop mariadb
rm -f /var/lib/mysql/grastate.dat

# 重新加入集群
systemctl start mariadb

# 验证
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_cluster_size';"
```
