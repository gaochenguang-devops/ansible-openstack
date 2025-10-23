# Keystone 命令详解

Keystone 是 OpenStack 的认证服务，负责用户认证、服务目录和令牌管理。

## 目录

1. [Token 管理](#token-管理)
2. [用户管理](#用户管理)
3. [项目管理](#项目管理)
4. [角色管理](#角色管理)
5. [域管理](#域管理)
6. [服务管理](#服务管理)
7. [端点管理](#端点管理)
8. [配额管理](#配额管理)
9. [实用脚本](#实用脚本)

---

## Token 管理

### 获取 Token

```bash
# 获取当前 Token
openstack token issue

# 输出示例
+------------+----------------------------------+
| Field      | Value                            |
+------------+----------------------------------+
| expires    | 2025-10-23T12:00:00+0000        |
| id         | gAAAAABl...                       |
| project_id | a0838edccd5c4d689e882a55f3ee27d6 |
| user_id    | 5c8f9b2e3d4a4b5c6d7e8f9a0b1c2d3e |
+------------+----------------------------------+

# JSON 格式输出
openstack token issue -f json

# 只获取 Token ID
openstack token issue -f value -c id
```

### Token 验证

```bash
# 验证 Token（通过成功获取即表示有效）
openstack token issue

# 查看 Token 详细信息
openstack token issue -f json | python3 -m json.tool
```

---

## 用户管理

### 列出用户

```bash
# 列出所有用户
openstack user list

# 列出特定域的用户
openstack user list --domain default

# 显示更多信息
openstack user list --long

# 只显示用户名和 ID
openstack user list -c Name -c ID
```

### 创建用户

```bash
# 基本创建
openstack user create <username> \
    --password <password>

# 完整创建
openstack user create <username> \
    --password <password> \
    --email <email> \
    --domain default \
    --description "用户描述"

# 示例：创建普通用户
openstack user create demo \
    --password demo123 \
    --email demo@example.com \
    --domain default \
    --description "Demo User"

# 示例：创建服务用户
openstack user create nova \
    --password nova123 \
    --domain default \
    --description "Nova Service User"
```

### 查看用户

```bash
# 查看用户详情
openstack user show <username>

# 查看用户详情（JSON 格式）
openstack user show <username> -f json

# 查看用户的角色分配
openstack role assignment list --user <username>

# 查看用户所属项目
openstack role assignment list --user <username> --names
```

### 修改用户

```bash
# 修改密码
openstack user set <username> --password <new-password>

# 修改邮箱
openstack user set <username> --email <new-email>

# 修改描述
openstack user set <username> --description "新描述"

# 启用用户
openstack user set <username> --enable

# 禁用用户
openstack user set <username> --disable

# 修改用户名
openstack user set <old-username> --name <new-username>
```

### 删除用户

```bash
# 删除用户
openstack user delete <username>

# 批量删除用户
openstack user list -f value -c Name | grep test | xargs -I {} openstack user delete {}
```

---

## 项目管理

### 列出项目

```bash
# 列出所有项目
openstack project list

# 列出特定域的项目
openstack project list --domain default

# 显示更多信息
openstack project list --long

# 只显示启用的项目
openstack project list --enabled
```

### 创建项目

```bash
# 基本创建
openstack project create <project-name>

# 完整创建
openstack project create <project-name> \
    --domain default \
    --description "项目描述" \
    --enable

# 示例：创建开发项目
openstack project create development \
    --domain default \
    --description "Development Project"

# 示例：创建测试项目
openstack project create testing \
    --domain default \
    --description "Testing Project"

# 示例：创建服务项目
openstack project create service \
    --domain default \
    --description "Service Project"
```

### 查看项目

```bash
# 查看项目详情
openstack project show <project-name>

# 查看项目的用户
openstack role assignment list --project <project-name>

# 查看项目的配额
openstack quota show <project-name>
```

### 修改项目

```bash
# 修改项目名称
openstack project set <project-name> --name <new-name>

# 修改描述
openstack project set <project-name> --description "新描述"

# 启用项目
openstack project set <project-name> --enable

# 禁用项目
openstack project set <project-name> --disable
```

### 删除项目

```bash
# 删除项目（需要先删除项目中的资源）
openstack project delete <project-name>

# 强制删除（谨慎使用）
openstack project delete <project-name> --force
```

---

## 角色管理

### 列出角色

```bash
# 列出所有角色
openstack role list

# 查看角色详情
openstack role show <role-name>
```

### 创建角色

```bash
# 创建角色
openstack role create <role-name>

# 示例：创建自定义角色
openstack role create developer
openstack role create operator
openstack role create viewer
```

### 分配角色

```bash
# 给用户分配角色
openstack role add \
    --user <username> \
    --project <project-name> \
    <role-name>

# 示例：给用户分配 admin 角色
openstack role add --user admin --project admin admin

# 示例：给用户分配 member 角色
openstack role add --user demo --project demo member

# 给组分配角色
openstack role add \
    --group <group-name> \
    --project <project-name> \
    <role-name>
```

### 查看角色分配

```bash
# 查看所有角色分配
openstack role assignment list

# 查看特定用户的角色分配
openstack role assignment list --user <username>

# 查看特定项目的角色分配
openstack role assignment list --project <project-name>

# 查看特定角色的分配
openstack role assignment list --role <role-name>

# 显示名称而不是 ID
openstack role assignment list --names
```

### 移除角色

```bash
# 移除用户角色
openstack role remove \
    --user <username> \
    --project <project-name> \
    <role-name>

# 移除组角色
openstack role remove \
    --group <group-name> \
    --project <project-name> \
    <role-name>
```

### 删除角色

```bash
# 删除角色
openstack role delete <role-name>
```

---

## 域管理

### 列出域

```bash
# 列出所有域
openstack domain list

# 查看域详情
openstack domain show <domain-name>
```

### 创建域

```bash
# 创建域
openstack domain create <domain-name> \
    --description "域描述"

# 示例
openstack domain create company \
    --description "Company Domain"
```

### 修改域

```bash
# 修改域名称
openstack domain set <domain-name> --name <new-name>

# 修改描述
openstack domain set <domain-name> --description "新描述"

# 启用域
openstack domain set <domain-name> --enable

# 禁用域
openstack domain set <domain-name> --disable
```

### 删除域

```bash
# 删除域（需要先禁用）
openstack domain set <domain-name> --disable
openstack domain delete <domain-name>
```

---

## 服务管理

### 列出服务

```bash
# 列出所有服务
openstack service list

# 查看服务详情
openstack service show <service-name>
```

### 创建服务

```bash
# 创建服务
openstack service create \
    --name <service-name> \
    --description "服务描述" \
    <service-type>

# OpenStack 核心服务类型
# - identity: Keystone
# - compute: Nova
# - image: Glance
# - network: Neutron
# - volume: Cinder (v3)
# - volumev2: Cinder (v2)
# - object-store: Swift
# - orchestration: Heat
# - placement: Placement

# 示例：创建 Keystone 服务
openstack service create \
    --name keystone \
    --description "OpenStack Identity" \
    identity

# 示例：创建 Nova 服务
openstack service create \
    --name nova \
    --description "OpenStack Compute" \
    compute

# 示例：创建 Glance 服务
openstack service create \
    --name glance \
    --description "OpenStack Image" \
    image
```

### 删除服务

```bash
# 删除服务（需要先删除相关端点）
openstack service delete <service-name>
```

---

## 端点管理

### 列出端点

```bash
# 列出所有端点
openstack endpoint list

# 列出特定服务的端点
openstack endpoint list --service <service-name>

# 列出特定区域的端点
openstack endpoint list --region RegionOne

# 查看端点详情
openstack endpoint show <endpoint-id>
```

### 创建端点

```bash
# 创建端点
openstack endpoint create \
    --region <region-name> \
    <service-name> \
    <interface> \
    <url>

# 接口类型
# - public: 公共接口（用户访问）
# - internal: 内部接口（服务间通信）
# - admin: 管理接口（管理员访问）

# 示例：创建 Keystone 端点
openstack endpoint create --region RegionOne identity public http://controller:5000/v3
openstack endpoint create --region RegionOne identity internal http://controller:5000/v3
openstack endpoint create --region RegionOne identity admin http://controller:5000/v3

# 示例：创建 Nova 端点
openstack endpoint create --region RegionOne compute public http://controller:8774/v2.1
openstack endpoint create --region RegionOne compute internal http://controller:8774/v2.1
openstack endpoint create --region RegionOne compute admin http://controller:8774/v2.1

# 示例：创建 Glance 端点
openstack endpoint create --region RegionOne image public http://controller:9292
openstack endpoint create --region RegionOne image internal http://controller:9292
openstack endpoint create --region RegionOne image admin http://controller:9292
```

### 修改端点

```bash
# 修改端点 URL
openstack endpoint set <endpoint-id> --url <new-url>

# 修改端点接口类型
openstack endpoint set <endpoint-id> --interface <new-interface>

# 修改端点区域
openstack endpoint set <endpoint-id> --region <new-region>
```

### 删除端点

```bash
# 删除端点
openstack endpoint delete <endpoint-id>

# 批量删除服务的所有端点
openstack endpoint list --service <service-name> -f value -c ID | xargs -I {} openstack endpoint delete {}
```

---

## 配额管理

### 查看配额

```bash
# 查看项目配额
openstack quota show <project-name>

# 查看默认配额
openstack quota show --default

# 查看计算配额
openstack quota show <project-name> --compute

# 查看网络配额
openstack quota show <project-name> --network

# 查看存储配额
openstack quota show <project-name> --volume
```

### 设置配额

```bash
# 设置计算配额
openstack quota set <project-name> \
    --instances 20 \
    --cores 40 \
    --ram 102400 \
    --key-pairs 100 \
    --server-groups 10

# 设置网络配额
openstack quota set <project-name> \
    --networks 10 \
    --subnets 20 \
    --ports 50 \
    --routers 5 \
    --floating-ips 10 \
    --security-groups 20 \
    --security-group-rules 100

# 设置存储配额
openstack quota set <project-name> \
    --volumes 20 \
    --gigabytes 1000 \
    --snapshots 10 \
    --backups 10 \
    --backup-gigabytes 1000

# 设置无限配额
openstack quota set <project-name> --instances -1 --cores -1 --ram -1
```

### 重置配额

```bash
# 重置为默认配额
openstack quota delete <project-name>
```

---

## 实用脚本

### 创建完整的用户和项目

```bash
#!/bin/bash
# 创建用户和项目

PROJECT_NAME="myproject"
USER_NAME="myuser"
USER_PASSWORD="mypassword"
USER_EMAIL="myuser@example.com"

# 创建项目
openstack project create $PROJECT_NAME \
    --domain default \
    --description "My Project"

# 创建用户
openstack user create $USER_NAME \
    --password $USER_PASSWORD \
    --email $USER_EMAIL \
    --domain default

# 分配角色
openstack role add --user $USER_NAME --project $PROJECT_NAME member

echo "项目和用户创建完成"
echo "项目: $PROJECT_NAME"
echo "用户: $USER_NAME"
```

### 批量创建用户

```bash
#!/bin/bash
# 批量创建用户

PROJECT="demo"

for i in {1..10}; do
    USER="user$i"
    PASSWORD="password$i"
    
    openstack user create $USER \
        --password $PASSWORD \
        --domain default
    
    openstack role add --user $USER --project $PROJECT member
    
    echo "创建用户: $USER"
done
```

### 查看所有服务端点

```bash
#!/bin/bash
# 查看所有服务端点

echo "=== OpenStack 服务端点 ==="
echo ""

for service in $(openstack service list -f value -c Name); do
    echo "服务: $service"
    openstack endpoint list --service $service -c Interface -c URL
    echo ""
done
```

### 导出用户列表

```bash
#!/bin/bash
# 导出用户列表到 CSV

openstack user list -f csv > users.csv
echo "用户列表已导出到 users.csv"
```

### 检查服务健康状态

```bash
#!/bin/bash
# 检查 OpenStack 服务健康状态

echo "=== Keystone 服务状态 ==="
openstack token issue > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "✓ Keystone 正常"
else
    echo "✗ Keystone 异常"
fi

echo ""
echo "=== 服务列表 ==="
openstack service list

echo ""
echo "=== 端点列表 ==="
openstack endpoint list
```

---

## 相关文档

- [OpenStack 命令速查表](OpenStack命令速查表.md)
- [Nova 命令详解](Nova命令详解.md)
- [Neutron 命令详解](Neutron命令详解.md)
