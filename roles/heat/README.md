# Heat 编排服务 Role

## 概述

Heat 是 OpenStack 的编排服务，提供基础设施即代码（IaC）功能，允许通过模板自动化部署和管理云资源。

## 功能特性

- ✅ 支持 HOT (Heat Orchestration Template) 格式
- ✅ 兼容 AWS CloudFormation 模板
- ✅ 自动化资源编排
- ✅ 栈生命周期管理（创建、更新、删除）
- ✅ 资源依赖关系自动处理
- ✅ 支持所有 OpenStack 版本（Queens - Wallaby）

## 服务组件

| 组件 | 说明 | 端口 |
|------|------|------|
| **heat-api** | REST API 服务 | 8004 |
| **heat-api-cfn** | CloudFormation 兼容 API | 8000 |
| **heat-engine** | 编排引擎 | - |

## 部署要求

### 前置条件

- Keystone 认证服务
- MariaDB 数据库
- RabbitMQ 消息队列
- Memcached 缓存服务

### 硬件要求

- CPU: 2 核+
- 内存: 4GB+
- 磁盘: 20GB+

## 部署模式支持

Heat role 同时支持**简单模式**和**高可用模式**，通过 `enable_ha` 变量自动切换：

| 模式 | enable_ha | 部署节点 | API 端点 | 说明 |
|------|-----------|---------|---------|------|
| **简单模式** | `false` | controller | controller_ip | 测试/开发环境 |
| **高可用模式** | `true` | heat 组 (3节点) | VIP | 生产环境 |

**自动适配机制**:
- `api_endpoint` 自动切换为 `controller_ip` 或 `vip_address`
- 所有配置（数据库、RabbitMQ、端点）自动使用正确的地址
- 无需修改 role 代码，只需配置 `enable_ha` 变量

## 使用方法

### 1. 简单模式部署

**在 Playbook 中使用**:
```yaml
- name: 部署 Heat 编排服务
  hosts: controller
  roles:
    - heat
```

**配置**:
```yaml
# group_vars/all.yml
enable_ha: false
heat_password: "heat_pass"
heat_db_password: "heat_db_pass"
```

**部署命令**:
```bash
ansible-playbook playbooks/deployment/site.yml --tags heat
```

### 2. 高可用模式部署

**在 Playbook 中使用**:
```yaml
- name: 部署 Heat 编排服务
  hosts: heat
  roles:
    - heat
```

**配置**:
```yaml
# group_vars/all.yml
enable_ha: true
vip_address: 192.168.10.100
heat_password: "heat_pass"
heat_db_password: "heat_db_pass"
```

**部署命令**:
```bash
ansible-playbook -i inventory/hosts.ha playbooks/deployment/deploy-control.yml --tags heat
```

### 3. 配置变量

在 `group_vars/all.yml` 中添加：

```yaml
# Heat 配置
heat_password: "heat_pass"
heat_db_password: "heat_db_pass"
heat_domain_admin_password: "heat_domain_pass"
```

### 4. 执行部署

```bash
# 完整部署
ansible-playbook site.yml

# 仅部署 Heat
ansible-playbook site.yml --tags heat
```

## 验证部署

### 检查服务状态

```bash
# 加载环境变量
source /root/admin-openrc

# 查看编排服务列表
openstack orchestration service list

# 预期输出:
# +----------+-------------+--------------------------------------+----------+--------+----------------------------+--------+
# | Hostname | Binary      | Engine ID                            | Host     | Topic  | Updated At                 | Status |
# +----------+-------------+--------------------------------------+----------+--------+----------------------------+--------+
# | controller01 | heat-engine | 8d5e1c4a-... | controller01 | engine | 2024-10-27T... | up     |
# +----------+-------------+--------------------------------------+----------+--------+----------------------------+--------+
```

### 测试编排功能

```bash
# 创建简单的测试模板
cat > /tmp/test-stack.yaml << EOF
heat_template_version: 2015-10-15

description: Simple test stack

resources:
  test_network:
    type: OS::Neutron::Net
    properties:
      name: heat-test-net

  test_subnet:
    type: OS::Neutron::Subnet
    properties:
      network: { get_resource: test_network }
      cidr: 10.10.10.0/24
      name: heat-test-subnet

outputs:
  network_id:
    description: Network ID
    value: { get_resource: test_network }
EOF

# 创建栈
openstack stack create -t /tmp/test-stack.yaml test-stack

# 查看栈状态
openstack stack list
openstack stack show test-stack

# 查看栈资源
openstack stack resource list test-stack

# 删除测试栈
openstack stack delete test-stack
```

## 常用命令

### 栈管理

```bash
# 列出所有栈
openstack stack list

# 创建栈
openstack stack create -t template.yaml stack-name

# 更新栈
openstack stack update -t template-new.yaml stack-name

# 删除栈
openstack stack delete stack-name

# 查看栈详情
openstack stack show stack-name

# 查看栈输出
openstack stack output list stack-name
openstack stack output show stack-name output-name
```

### 模板管理

```bash
# 验证模板
openstack orchestration template validate -t template.yaml

# 查看模板
openstack stack template show stack-name
```

### 资源管理

```bash
# 列出栈资源
openstack stack resource list stack-name

# 查看资源详情
openstack stack resource show stack-name resource-name

# 查看资源类型
openstack orchestration resource type list
```

### 事件管理

```bash
# 查看栈事件
openstack stack event list stack-name

# 查看资源事件
openstack stack event list stack-name --resource resource-name
```

## 模板示例

### 1. 创建网络和虚拟机

```yaml
heat_template_version: 2015-10-15

description: Create network and instance

parameters:
  image:
    type: string
    description: Image name
    default: cirros
  
  flavor:
    type: string
    description: Flavor name
    default: m1.tiny

resources:
  network:
    type: OS::Neutron::Net
    properties:
      name: app-network

  subnet:
    type: OS::Neutron::Subnet
    properties:
      network: { get_resource: network }
      cidr: 192.168.100.0/24
      gateway_ip: 192.168.100.1

  instance:
    type: OS::Nova::Server
    properties:
      name: app-server
      image: { get_param: image }
      flavor: { get_param: flavor }
      networks:
        - network: { get_resource: network }

outputs:
  instance_ip:
    description: Instance IP address
    value: { get_attr: [instance, first_address] }
```

### 2. 创建负载均衡

```yaml
heat_template_version: 2015-10-15

description: Create load balancer

resources:
  lb_pool:
    type: OS::Neutron::Pool
    properties:
      name: app-pool
      protocol: HTTP
      subnet: { get_param: subnet_id }
      lb_method: ROUND_ROBIN

  lb_vip:
    type: OS::Neutron::LoadBalancer
    properties:
      pool_id: { get_resource: lb_pool }
      protocol_port: 80

outputs:
  vip_address:
    description: Load balancer VIP
    value: { get_attr: [lb_vip, address] }
```

## 故障排查

### 服务无法启动

```bash
# 检查服务状态
systemctl status openstack-heat-api
systemctl status openstack-heat-api-cfn
systemctl status openstack-heat-engine

# 查看日志
tail -f /var/log/heat/heat-api.log
tail -f /var/log/heat/heat-engine.log

# 检查配置
heat-manage config
```

### 数据库连接失败

```bash
# 检查数据库连接
mysql -h <api_endpoint> -u heat -p heat

# 检查配置
grep connection /etc/heat/heat.conf

# 重新同步数据库
su -s /bin/sh -c "heat-manage db_sync" heat
```

### 栈创建失败

```bash
# 查看详细事件
openstack stack event list stack-name --nested-depth 2

# 查看失败资源
openstack stack resource list stack-name --filter status=FAILED

# 查看资源失败原因
openstack stack resource show stack-name resource-name
```

## 性能优化

### 1. 增加 Worker 进程

编辑 `/etc/heat/heat.conf`：

```ini
[DEFAULT]
num_engine_workers = 4
```

### 2. 优化数据库连接池

```ini
[database]
max_pool_size = 30
max_overflow = 60
```

### 3. 调整超时时间

```ini
[DEFAULT]
rpc_response_timeout = 120
```

## 安全加固

### 1. 限制 Domain Admin 权限

```bash
# 定期轮换密码
openstack user set --password <new-pass> heat_domain_admin --domain heat
```

### 2. 启用 SSL/TLS

```ini
[DEFAULT]
use_ssl = true
ssl_cert_file = /etc/heat/ssl/cert.pem
ssl_key_file = /etc/heat/ssl/key.pem
```

## 版本支持

| OpenStack 版本 | 支持状态 |
|---------------|---------|
| Queens | ✅ 支持 |
| Rocky | ✅ 支持 |
| Stein | ✅ 支持 |
| Train | ✅ 支持 |
| Ussuri | ✅ 支持 |
| Victoria | ✅ 支持 |
| Wallaby | ✅ 支持 |

## 相关文档

- [Heat 官方文档](https://docs.openstack.org/heat/latest/)
- [HOT 模板规范](https://docs.openstack.org/heat/latest/template_guide/hot_spec.html)
- [Heat 资源类型](https://docs.openstack.org/heat/latest/template_guide/openstack.html)

## 更新日志

### v2.1 (2024-10-27)
- ✅ 创建 Heat Role
- ✅ 支持所有 OpenStack 版本（Queens - Wallaby）
- ✅ 完整的模板示例和文档

---

**Role 版本**: 2.1  
**维护者**: OpenStack Ansible Team  
**更新日期**: 2024-10-27

