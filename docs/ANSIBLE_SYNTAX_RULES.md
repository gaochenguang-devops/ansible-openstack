# Ansible 语法规范和常见错误

## 重要规则

### 1. when 条件的使用位置

#### ❌ 错误：when 在 Play 级别
```yaml
- name: 部署 HAProxy
  hosts: haproxy
  gather_facts: yes
  roles:
    - haproxy
  when: "'haproxy' in groups"  # ❌ 错误！Play 级别不能使用 when
```

#### ✅ 正确：when 在 Task 级别
```yaml
- name: 部署 HAProxy
  hosts: haproxy
  gather_facts: yes
  roles:
    - haproxy
  # 注意：如果 inventory 中没有 haproxy group，Ansible 会自动跳过这个 play
```

或者在 tasks 中使用：
```yaml
- name: 部署服务
  hosts: all
  tasks:
    - name: 执行某个操作
      include_role:
        name: haproxy
      when: "'haproxy' in groups"  # ✅ 正确！Task 级别可以使用 when
```

### 2. 条件判断的位置层级

**Ansible 中 when 可以使用的位置：**
- ✅ Task 级别
- ✅ Block 级别
- ✅ Role include 级别（作为 task）
- ❌ Play 级别（不支持）

### 3. 高可用组件的正确部署方式

#### 方案一：依赖 Ansible 自动跳过（推荐）

```yaml
# 如果 inventory 中没有定义 haproxy group，Ansible 会自动跳过
- name: 部署 HAProxy
  hosts: haproxy
  gather_facts: yes
  roles:
    - haproxy
```

#### 方案二：使用条件 Task

```yaml
- name: 高可用组件部署
  hosts: localhost
  tasks:
    - name: 部署 HAProxy
      include_role:
        name: haproxy
      delegate_to: "{{ item }}"
      loop: "{{ groups['haproxy'] }}"
      when: "'haproxy' in groups"
```

#### 方案三：在 Task 中设置 fact

```yaml
- name: 验证部署
  hosts: all
  tasks:
    - name: 检查是否为高可用模式
      set_fact:
        is_ha_mode: "{{ 'haproxy' in groups and groups['haproxy'] | length > 0 }}"
    
    - name: 验证 VIP
      shell: ip addr show | grep {{ vip_address }}
      when: is_ha_mode
```

## 常见错误和修复

### 错误 1: 'when' is not a valid attribute for a Play

**错误代码：**
```yaml
- name: 部署服务
  hosts: servers
  when: some_condition  # ❌ 错误
  roles:
    - some_role
```

**修复方法：**
```yaml
# 方法 1: 删除 when（依赖 Ansible 自动跳过）
- name: 部署服务
  hosts: servers
  roles:
    - some_role

# 方法 2: 在 tasks 中使用 when
- name: 部署服务
  hosts: servers
  tasks:
    - name: 执行角色
      include_role:
        name: some_role
      when: some_condition  # ✅ 正确
```

### 错误 2: 密码认证失败

**场景：** Galera 集群中其他节点认证失败

**解决方法：**
```yaml
# 使用容错命令
- name: 验证集群
  shell: |
    mysql -u root -p{{ mysql_root_password }} -e "SHOW STATUS;" 2>/dev/null || \
    mysql -u root -e "SHOW STATUS;" 2>/dev/null
  register: result
  retries: 5
  delay: 5
  until: result.rc == 0
```

## 最佳实践

### 1. Inventory 组检查

```yaml
# 在 tasks 中检查组是否存在
- name: 设置部署模式
  set_fact:
    enable_ha: "{{ 'haproxy' in groups and groups['haproxy'] | length > 0 }}"
    
- name: 显示部署模式
  debug:
    msg: "部署模式: {{ '高可用' if enable_ha else '简单' }}"
```

### 2. 条件重试

```yaml
- name: 等待服务启动
  wait_for:
    host: "{{ ansible_host }}"
    port: 3306
    delay: 5
    timeout: 60
  retries: 3
  delay: 10
  register: result
  until: result is succeeded
```

### 3. 容错命令执行

```yaml
- name: 检查状态
  shell: "{{ item }}"
  register: status
  failed_when: false
  changed_when: false
  loop:
    - "systemctl status service1"
    - "systemctl status service2"
```

## 检查清单

部署前请确认：

- [ ] 所有 Play 级别没有使用 `when` 条件
- [ ] 条件判断都在 Task/Block 级别
- [ ] 使用了适当的重试机制
- [ ] 容错处理正确（failed_when, ignore_errors）
- [ ] Inventory 组定义正确
- [ ] 变量定义在正确的位置（group_vars, host_vars）

## 调试技巧

### 查看实际执行的 Play

```bash
ansible-playbook playbook.yml --list-tasks
```

### 查看主机匹配情况

```bash
ansible-playbook playbook.yml --list-hosts
```

### 语法检查

```bash
ansible-playbook playbook.yml --syntax-check
```

### 干跑模式

```bash
ansible-playbook playbook.yml --check
```
