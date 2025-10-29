# SSH 免密登录配置说明

## 🔐 为什么需要密码？

### 问题说明

很多用户会疑惑：**配置 SSH 免密登录的剧本，为什么还要输入密码？**

### 原理解释

SSH 免密登录的配置过程是这样的：

```
第一步：控制节点生成密钥对
  ├─ 公钥 (id_rsa.pub)
  └─ 私钥 (id_rsa)

第二步：需要把公钥复制到远程节点
  ├─ 这一步需要先能连接到远程节点
  ├─ 如果还没有免密，就需要用密码登录
  └─ 把公钥追加到 ~/.ssh/authorized_keys

第三步：配置完成后，下次就可以免密登录了
  └─ SSH 会用私钥验证，不再需要密码
```

**关键点**：
- ✅ **首次配置时必须用密码登录**才能把公钥复制过去
- ✅ 配置完成后，以后就可以免密登录了
- ✅ 这是一个"先有鸡还是先有蛋"的问题

---

## 📋 完整配置流程

### 方法 1: 使用 Ansible Playbook（推荐）

#### 步骤 1: 准备工作

```bash
# 1. 确保所有节点 SSH 服务运行
ssh controller01  # 应该提示输入密码

# 2. 确保所有节点使用相同的 root 密码
# 或者在 inventory 中为每个节点单独配置密码
```

#### 步骤 2: 运行配置剧本

**选项 A - 交互式输入密码（最推荐）**:
```bash
ansible-playbook -i inventory/hosts.simple auth.yml --ask-pass
# 会提示: SSH password: 
# 输入密码后回车
```

**选项 B - 命令行传递密码**:
```bash
ansible-playbook -i inventory/hosts.simple auth.yml -e "ansible_password=YourPassword123"
```

**选项 C - 在 inventory 中配置密码**:

编辑 `inventory/hosts.simple`:
```ini
[all:vars]
ansible_password=YourPassword123
ansible_user=root
```

然后运行:
```bash
ansible-playbook -i inventory/hosts.simple auth.yml
```

#### 步骤 3: 验证配置

```bash
# 测试免密登录
ssh controller01
# 应该不需要密码直接登录成功

# 测试 Ansible 连接
ansible -i inventory/hosts.simple all_nodes -m ping
# 所有节点应该返回 pong
```

---

### 方法 2: 手动配置（传统方法）

如果不想用 Ansible 剧本，也可以手动配置：

#### 步骤 1: 在控制节点生成密钥

```bash
# 在你的控制机器上执行
ssh-keygen -t rsa -b 4096 -N '' -f ~/.ssh/id_rsa
```

#### 步骤 2: 复制公钥到远程节点

```bash
# 方法 A - 使用 ssh-copy-id（最简单）
ssh-copy-id root@controller01
ssh-copy-id root@controller02
ssh-copy-id root@controller03

# 方法 B - 手动复制
cat ~/.ssh/id_rsa.pub | ssh root@controller01 "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys"
```

#### 步骤 3: 验证

```bash
ssh controller01
# 应该不需要密码
```

---

## 🔄 工作原理详解

### 1. Ansible 如何连接远程节点？

```mermaid
graph TD
    A[Ansible 控制节点] -->|1. 尝试连接| B[远程节点]
    B -->|2. 检查是否有公钥| C{authorized_keys}
    C -->|有公钥| D[验证私钥，免密登录]
    C -->|无公钥| E[要求密码登录]
    E -->|提供密码| F[登录成功]
    E -->|密码错误| G[登录失败]
```

### 2. auth.yml 剧本的执行流程

```yaml
阶段 1: 本地操作（localhost）
  └─ 生成 SSH 密钥对
     └─ 不需要连接远程节点

阶段 2: 远程操作（all_nodes）  ⚠️ 这里需要密码
  ├─ 连接到远程节点（需要密码或已有免密）
  ├─ 创建 .ssh 目录
  ├─ 创建 authorized_keys 文件
  └─ 把公钥写入 authorized_keys

阶段 3: 验证（all_nodes）
  └─ 测试免密登录是否成功

阶段 4: 配置节点间互信（可选）
  ├─ 在每个节点生成密钥
  └─ 节点间交换公钥
```

### 3. 为什么需要 --ask-pass？

```bash
# 不加 --ask-pass
ansible-playbook -i inventory/hosts.simple auth.yml
# ❌ 如果没有免密，会报错: Permission denied (publickey,password)

# 加上 --ask-pass
ansible-playbook -i inventory/hosts.simple auth.yml --ask-pass
# ✅ Ansible 会提示输入密码，然后用密码连接
```

`--ask-pass` 的作用：
- 告诉 Ansible："这些节点可能需要密码，请提示用户输入"
- Ansible 会使用 `sshpass` 工具来自动输入密码

---

## 🎯 常见场景

### 场景 1: 全新环境，所有节点都没配置免密

```bash
# 1. 使用 --ask-pass
ansible-playbook -i inventory/hosts.simple auth.yml --ask-pass

# 2. 输入密码
SSH password: ********

# 3. 完成后验证
ansible -i inventory/hosts.simple all_nodes -m ping
```

### 场景 2: 部分节点已配置免密

```bash
# 方法 1: 直接运行，失败的节点会跳过
ansible-playbook -i inventory/hosts.simple auth.yml

# 方法 2: 也可以加 --ask-pass，已免密的会自动跳过密码验证
ansible-playbook -i inventory/hosts.simple auth.yml --ask-pass
```

### 场景 3: 节点密码不一样

在 inventory 中为每个节点设置密码：

```ini
# inventory/hosts.simple
[all_nodes]
controller01 ansible_host=192.168.10.10 ansible_password=password1
controller02 ansible_host=192.168.10.20 ansible_password=password2
compute01 ansible_host=192.168.10.40 ansible_password=password3
```

然后运行：
```bash
ansible-playbook -i inventory/hosts.simple auth.yml
```

### 场景 4: 使用非 root 用户

```ini
# inventory/hosts.simple
[all:vars]
ansible_user=ubuntu
ansible_password=YourPassword
ansible_become=yes
ansible_become_password=YourPassword
```

---

## ⚠️ 安全注意事项

### 1. 密码存储安全

**不推荐**: 明文存储在 inventory
```ini
# ❌ 不安全
[all:vars]
ansible_password=MyPassword123
```

**推荐**: 使用 Ansible Vault 加密
```bash
# 1. 创建加密的密码文件
ansible-vault create group_vars/all/vault.yml

# 内容：
---
vault_ansible_password: MyPassword123

# 2. 在 group_vars/all/vars.yml 中引用
---
ansible_password: "{{ vault_ansible_password }}"

# 3. 运行时指定 vault 密码
ansible-playbook -i inventory/hosts.simple auth.yml --ask-vault-pass
```

### 2. SSH 密钥安全

```bash
# 1. 设置正确的权限
chmod 600 ~/.ssh/id_rsa      # 私钥只有所有者可读写
chmod 644 ~/.ssh/id_rsa.pub  # 公钥可以公开

# 2. 使用密码保护私钥（可选，更安全但需要每次输入密码）
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa
# 会提示输入密码保护私钥

# 3. 定期轮换密钥
# 每 3-6 个月重新生成密钥
```

### 3. 生产环境建议

```yaml
# 生产环境的 SSH 配置建议保留严格检查
# 编辑 auth.yml，注释掉这些行：

# StrictHostKeyChecking no      # ❌ 生产环境不推荐
# UserKnownHostsFile=/dev/null  # ❌ 生产环境不推荐

# 改为：
StrictHostKeyChecking ask       # ✅ 首次连接时确认
```

---

## 🐛 故障排查

### 问题 1: Permission denied (publickey,password)

**原因**: 没有提供密码或密码错误

**解决**:
```bash
# 确保使用 --ask-pass
ansible-playbook -i inventory/hosts.simple auth.yml --ask-pass

# 或者检查 inventory 中的密码配置
```

### 问题 2: to use the 'ssh' connection type with passwords, you must install the sshpass program

**原因**: 没有安装 sshpass

**解决**:
```bash
# CentOS/RHEL
sudo yum install sshpass -y

# Ubuntu/Debian
sudo apt-get install sshpass -y

# macOS
brew install hudochenkov/sshpass/sshpass
```

### 问题 3: Failed to connect to the host via ssh: Host key verification failed

**原因**: SSH 主机密钥验证失败

**解决**:
```bash
# 方法 1: 清除旧的主机密钥
ssh-keygen -R controller01
ssh-keygen -R 192.168.10.10

# 方法 2: 在 ansible.cfg 中禁用检查（仅测试环境）
[defaults]
host_key_checking = False
```

### 问题 4: 配置完成后还是要求密码

**原因**: 可能是文件权限问题

**检查**:
```bash
# 在远程节点检查
ls -la ~/.ssh/
# 应该看到：
# drwx------  .ssh/
# -rw-------  authorized_keys

# 修复权限
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys
```

### 问题 5: 节点间互信失败

**检查**:
```bash
# 在 controller01 上测试连接 controller02
ssh controller01
ssh controller02  # 应该不需要密码

# 如果失败，检查公钥是否正确添加
cat ~/.ssh/authorized_keys
```

---

## 📚 深入理解

### SSH 密钥认证流程

```
1. 客户端发起连接
   └─ ssh user@server

2. 服务器发送挑战
   └─ 随机数据

3. 客户端用私钥加密挑战
   └─ 使用 ~/.ssh/id_rsa

4. 服务器用公钥解密验证
   └─ 使用 ~/.ssh/authorized_keys

5. 验证成功，建立连接
   └─ 无需密码
```

### authorized_keys 文件格式

```bash
# 每行一个公钥，格式：
# <key-type> <key-data> <comment>

ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQ... ansible@control-node
ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQ... controller01@cluster
ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTI... user@laptop
```

### Ansible 连接参数优先级

```
1. 命令行参数（最高）
   ansible-playbook -e "ansible_password=xxx"

2. Play 变量
   vars:
     ansible_password: xxx

3. Host 变量
   controller01 ansible_password=xxx

4. Group 变量
   [all:vars]
   ansible_password=xxx

5. 默认值（最低）
```

---

## ✅ 完成后的验证清单

配置完成后，按照以下清单验证：

- [ ] 能够无密码 SSH 到所有节点
  ```bash
  ssh controller01
  ssh controller02
  ssh compute01
  ```

- [ ] Ansible ping 测试成功
  ```bash
  ansible -i inventory/hosts.simple all_nodes -m ping
  ```

- [ ] 节点间互信成功（如果配置了）
  ```bash
  ssh controller01 'ssh controller02 hostname'
  ```

- [ ] 可以运行 Ansible playbook
  ```bash
  ansible-playbook -i inventory/hosts.simple playbooks/deployment/site.yml --syntax-check
  ```

- [ ] 文件权限正确
  ```bash
  # 本地
  ls -la ~/.ssh/
  
  # 远程
  ansible -i inventory/hosts.simple all_nodes -m shell -a "ls -la ~/.ssh/"
  ```

---

## 📖 参考资源

- [Ansible 官方文档 - Connecting to hosts](https://docs.ansible.com/ansible/latest/user_guide/connection_details.html)
- [SSH 密钥认证原理](https://www.ssh.com/academy/ssh/public-key-authentication)
- [OpenSSH 配置指南](https://www.openssh.com/manual.html)

---

**文档维护者**: OpenStack 运维团队  
**创建日期**: 2024-10-28  
**版本**: 1.0
