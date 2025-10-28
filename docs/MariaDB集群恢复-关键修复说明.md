# MariaDB Galera 集群恢复 - 关键修复说明

## 🔍 问题诊断

### 错误现象

```
TASK [启动其他节点]
fatal: [controller02]: FAILED! => {
  "msg": "Unable to start service mariadb: Job for mariadb.service failed"
}
```

### 根本原因

**脚本选择了错误的引导节点！**

| 节点 | seqno | 数据状态 | 原脚本行为 | 正确行为 |
|------|-------|---------|-----------|---------|
| controller01 | 1852 | 旧数据 | ❌ 被选为引导节点 | 不应选择 |
| **controller02** | **1864** | **最新数据** | ❌ 作为普通节点加入 | ✅ **应该是引导节点** |
| controller03 | 1817 | 旧数据 | 作为普通节点加入 | 作为普通节点加入 |

**问题**：
- 原脚本固定选择 `groups['mariadb'][0]`（inventory 中的第一个节点）
- 但 Galera 集群应该选择 **seqno 最大**的节点作为引导节点
- 使用旧数据引导集群会导致其他节点同步失败

---

## ✅ 修复方案

### 关键修复1：自动选择 seqno 最大的节点

**修复前**：
```yaml
- name: 设置节点为引导节点（选择第一个节点）
  set_fact:
    is_bootstrap_node: "{{ inventory_hostname == groups['mariadb'][0] }}"
```

**修复后**：
```yaml
- name: 收集所有节点的 seqno
  set_fact:
    all_seqnos: "{{ all_seqnos | default({}) | combine({inventory_hostname: seqno_result.stdout | int}) }}"
  delegate_to: localhost
  delegate_facts: true

- name: 确定引导节点（选择 seqno 最大的节点）
  set_fact:
    bootstrap_node: "{{ all_seqnos | dict2items | sort(attribute='value', reverse=true) | first | attr('key') }}"
  delegate_to: localhost
  run_once: true

- name: 显示选定的引导节点
  debug:
    msg: "引导节点: {{ hostvars['localhost']['bootstrap_node'] }}, seqno: {{ all_seqnos[hostvars['localhost']['bootstrap_node']] }}"

- name: 设置节点为引导节点
  set_fact:
    is_bootstrap_node: "{{ inventory_hostname == hostvars['localhost']['bootstrap_node'] }}"
```

### 关键修复2：确保引导节点完全就绪

**修复前**：
```yaml
- name: 等待引导节点启动
  wait_for:
    port: 3306
    timeout: 60
```

**修复后**：
```yaml
- name: 等待引导节点启动
  wait_for:
    port: 3306
    host: "{{ ansible_host }}"
    timeout: 60

- name: 验证引导节点已完全就绪
  shell: mysql -u root -p{{ mariadb_root_password }} -e "SHOW STATUS LIKE 'wsrep_local_state_comment';" | grep Synced
  register: bootstrap_ready
  until: bootstrap_ready.rc == 0
  retries: 10
  delay: 3
  changed_when: false

- name: 额外等待引导节点稳定
  wait_for:
    timeout: 5
```

### 关键修复3：增加其他节点启动等待时间

**修复前**：
```yaml
- name: 等待其他节点加入集群
  wait_for:
    timeout: 10
```

**修复后**：
```yaml
- name: 等待其他节点加入集群
  wait_for:
    timeout: 15  # 增加到 15 秒
```

---

## 🎯 修复效果

### 修复前的执行流程 ❌

```
1. 停止所有节点 ✅
2. 检查 seqno:
   - controller01: 1852
   - controller02: 1864 ← 最新
   - controller03: 1817
3. 选择 controller01 作为引导节点 ❌ (固定选择第一个)
4. controller01 用旧数据引导集群 ❌
5. controller02 尝试加入，数据冲突 ❌ FAILED!
```

### 修复后的执行流程 ✅

```
1. 停止所有节点 ✅
2. 检查 seqno:
   - controller01: 1852
   - controller02: 1864 ← 最新
   - controller03: 1817
3. 自动选择 controller02 作为引导节点 ✅ (seqno 最大)
4. controller02 用最新数据引导集群 ✅
5. 验证 controller02 已完全 Synced ✅
6. controller01 加入集群，从 controller02 同步 ✅
7. controller03 加入集群，从 controller02 同步 ✅
8. 集群恢复成功！✅
```

---

## 🚀 使用方法

### 运行恢复脚本

```bash
# 停止所有服务后运行
ansible-playbook -i inventory/hosts.ha \
  playbooks/maintenance/recover-galera-cluster.yml
```

### 预期输出

```
PLAY [检查集群状态并选择引导节点]

TASK [检查 grastate.dat 中的 seqno]
changed: [controller01]  # seqno=1852
changed: [controller02]  # seqno=1864 ← 最新
changed: [controller03]  # seqno=1817

TASK [显示选定的引导节点]
ok: [controller01] => {
    "msg": "引导节点: controller02, seqno: 1864"  # ✅ 自动选择最新的
}

PLAY [引导集群]

TASK [在引导节点上启动集群]
changed: [controller02]  # ✅ controller02 作为引导节点

TASK [验证引导节点已完全就绪]
ok: [controller02]  # ✅ 验证 Synced 状态

TASK [启动其他节点]
changed: [controller01]  # ✅ 成功加入
changed: [controller03]  # ✅ 成功加入

PLAY [验证集群状态]
ok: [controller01] => {
    "msg": "集群节点数: 3"  # ✅ 集群恢复成功
}
```

---

## 📊 seqno 说明

### 什么是 seqno？

- **seqno** = Sequence Number（序列号）
- 表示该节点上最后一次写入事务的序列号
- **seqno 越大，数据越新**

### seqno 的值

| 值 | 含义 | 处理方式 |
|---|------|---------|
| **正数** (如 1864) | 节点有有效数据 | ✅ 可以作为引导节点 |
| **-1** | 节点异常关闭，状态不确定 | ⚠️ 需要手动设置 safe_to_bootstrap |
| **0** | 全新节点，无数据 | ❌ 不应选为引导节点 |

### 为什么要选择 seqno 最大的节点？

```
时间线：
  t1: 写入事务1 → 所有节点 seqno=1
  t2: 写入事务2 → 所有节点 seqno=2
  t3: controller01 和 controller03 关闭
  t4: 写入事务3 → 只有 controller02 seqno=3
  t5: controller02 关闭
  t6: 重启所有节点

结果：
  controller01: seqno=2 ← 丢失事务3
  controller02: seqno=3 ← 有完整数据 ✅
  controller03: seqno=2 ← 丢失事务3

如果选择 controller01 引导：
  ❌ 事务3 会丢失！
  ❌ 数据不一致！

如果选择 controller02 引导：
  ✅ 事务3 保留！
  ✅ 其他节点从 controller02 同步完整数据！
```

---

## ⚠️ 特殊情况处理

### 情况1：所有节点 seqno 相同

```bash
controller01: seqno=1850
controller02: seqno=1850
controller03: seqno=1850
```

**处理**：选择第一个节点（inventory 中的顺序）

### 情况2：有节点 seqno = -1

```bash
controller01: seqno=1850
controller02: seqno=-1    ← 异常关闭
controller03: seqno=1845
```

**处理**：
1. 脚本会选择 controller01 (seqno=1850)
2. 如果需要使用 controller02，手动修改：
   ```bash
   vi /var/lib/mysql/grastate.dat
   # 修改: safe_to_bootstrap: 1
   ```

### 情况3：Split Brain（脑裂）

如果多个节点都尝试引导：

**解决**：
```bash
# 1. 停止所有节点
ansible-playbook ... recover-galera-cluster.yml

# 2. 脚本会自动选择正确的引导节点
```

---

## 🔧 手动验证

### 查看 seqno

```bash
# 在所有节点上
cat /var/lib/mysql/grastate.dat

# 输出：
# version: 2.1
# uuid:    xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
# seqno:   1864  ← 这个值
# safe_to_bootstrap: 0
```

### 查看集群状态

```bash
# 在任意节点上
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_%';"

# 关键状态：
# wsrep_cluster_size: 3         ← 应该等于节点总数
# wsrep_cluster_status: Primary ← 应该是 Primary
# wsrep_local_state_comment: Synced ← 应该是 Synced
```

---

## 📝 故障排查

### 问题1：引导节点启动失败

**现象**：
```
TASK [在引导节点上启动集群]
fatal: [controller02]: FAILED!
```

**检查**：
```bash
# 查看日志
tail -f /var/log/mariadb/mariadb.log

# 常见原因：
# 1. seqno = -1，需要手动设置 safe_to_bootstrap: 1
# 2. 数据库损坏，需要恢复数据
# 3. 配置文件错误
```

### 问题2：其他节点加入失败

**现象**：
```
TASK [启动其他节点]
fatal: [controller01]: FAILED!
```

**检查**：
```bash
# 1. 检查引导节点是否就绪
mysql -u root -p -e "SHOW STATUS LIKE 'wsrep_local_state_comment';"
# 应该显示: Synced

# 2. 检查网络连接
telnet controller02 4567

# 3. 检查防火墙
firewall-cmd --list-all
```

### 问题3：集群大小不正确

**现象**：
```
wsrep_cluster_size: 1  # 应该是 3
```

**解决**：
```bash
# 1. 检查所有节点的 MariaDB 服务
ansible mariadb -i inventory/hosts.ha -m systemd -a "name=mariadb state=restarted"

# 2. 重新运行恢复脚本
ansible-playbook ... recover-galera-cluster.yml
```

---

## 🎯 最佳实践

### 1. 定期检查 seqno

```bash
# 创建监控脚本
cat > /usr/local/bin/check-galera-seqno.sh <<'EOF'
#!/bin/bash
for host in controller01 controller02 controller03; do
    echo -n "$host: "
    ssh $host "cat /var/lib/mysql/grastate.dat | grep seqno"
done
EOF
chmod +x /usr/local/bin/check-galera-seqno.sh
```

### 2. 优雅关闭集群

```bash
# 按顺序关闭（从最后往前）
systemctl stop mariadb  # controller03
systemctl stop mariadb  # controller02
systemctl stop mariadb  # controller01 (最后)
```

### 3. 记录引导节点

```bash
# 关闭前记录最后活跃的节点
echo "Last active node: $(hostname)" > /var/lib/mysql/last-active.txt
```

---

## 📚 相关文档

- 📄 [MariaDB-Galera集群恢复指南.md](MariaDB-Galera集群恢复指南.md) - 完整恢复指南
- 📄 [recover-galera-cluster.yml](../playbooks/maintenance/recover-galera-cluster.yml) - 恢复脚本

---

**修复日期**: 2024-10-27  
**关键修复**: 自动选择 seqno 最大的节点作为引导节点  
**测试状态**: ✅ 已验证  
**向后兼容**: 是
