# Heat 编排服务使用指南

## 概述

Heat 是 OpenStack 的编排服务，提供基础设施即代码（Infrastructure as Code, IaC）功能，通过模板自动化部署和管理云资源。

## 目录

- [快速开始](#快速开始)
- [模板格式](#模板格式)
- [常用资源类型](#常用资源类型)
- [模板示例](#模板示例)
- [命令参考](#命令参考)
- [最佳实践](#最佳实践)
- [故障排查](#故障排查)

## 快速开始

### 1. 验证 Heat 服务

```bash
source /root/admin-openrc
openstack orchestration service list
```

### 2. 创建第一个栈

```bash
# 使用示例模板创建栈
openstack stack create -t /path/to/template.yaml my-first-stack

# 查看栈状态
openstack stack list
openstack stack show my-first-stack
```

### 3. 查看栈资源

```bash
# 列出栈的所有资源
openstack stack resource list my-first-stack

# 查看特定资源
openstack stack resource show my-first-stack resource-name
```

### 4. 删除栈

```bash
openstack stack delete my-first-stack
```

## 模板格式

Heat 支持两种模板格式：

### 1. HOT (Heat Orchestration Template) - 推荐

```yaml
heat_template_version: 2015-10-15

description: Template description

parameters:
  # 输入参数
  key_name:
    type: string
    description: SSH key name

resources:
  # 资源定义
  my_instance:
    type: OS::Nova::Server
    properties:
      name: my-server
      image: cirros
      flavor: m1.tiny

outputs:
  # 输出值
  instance_ip:
    description: Instance IP address
    value: { get_attr: [my_instance, first_address] }
```

### 2. CFN (CloudFormation) - 兼容性

Heat 也支持 AWS CloudFormation 模板格式，方便迁移。

## 常用资源类型

### 计算资源

| 资源类型 | 说明 | 示例 |
|---------|------|------|
| `OS::Nova::Server` | 虚拟机实例 | [示例](#创建虚拟机) |
| `OS::Nova::KeyPair` | SSH 密钥对 | [示例](#创建密钥对) |
| `OS::Nova::ServerGroup` | 服务器组 | - |

### 网络资源

| 资源类型 | 说明 | 示例 |
|---------|------|------|
| `OS::Neutron::Net` | 网络 | [示例](#创建网络) |
| `OS::Neutron::Subnet` | 子网 | [示例](#创建网络) |
| `OS::Neutron::Router` | 路由器 | [示例](#创建网络) |
| `OS::Neutron::FloatingIP` | 浮动 IP | [示例](#分配浮动IP) |
| `OS::Neutron::Port` | 网络端口 | - |
| `OS::Neutron::SecurityGroup` | 安全组 | [示例](#配置安全组) |

### 存储资源

| 资源类型 | 说明 | 示例 |
|---------|------|------|
| `OS::Cinder::Volume` | 块存储卷 | [示例](#创建存储卷) |
| `OS::Cinder::VolumeAttachment` | 卷挂载 | [示例](#挂载存储卷) |

## 模板示例

### 1. 创建虚拟机

```yaml
heat_template_version: 2015-10-15

description: Create a simple instance

parameters:
  image:
    type: string
    description: Image name or ID
    default: cirros
  
  flavor:
    type: string
    description: Flavor name or ID
    default: m1.tiny
  
  network:
    type: string
    description: Network name or ID
    default: private-net

resources:
  instance:
    type: OS::Nova::Server
    properties:
      name: test-instance
      image: { get_param: image }
      flavor: { get_param: flavor }
      networks:
        - network: { get_param: network }

outputs:
  instance_name:
    description: Instance name
    value: { get_attr: [instance, name] }
  
  instance_ip:
    description: Instance IP address
    value: { get_attr: [instance, first_address] }
```

### 2. 创建网络

```yaml
heat_template_version: 2015-10-15

description: Create network infrastructure

parameters:
  public_net:
    type: string
    description: Public network name
    default: public

resources:
  # 创建私有网络
  private_net:
    type: OS::Neutron::Net
    properties:
      name: app-network

  # 创建子网
  private_subnet:
    type: OS::Neutron::Subnet
    properties:
      network: { get_resource: private_net }
      cidr: 10.10.10.0/24
      gateway_ip: 10.10.10.1
      dns_nameservers:
        - 8.8.8.8
        - 8.8.4.4

  # 创建路由器
  router:
    type: OS::Neutron::Router
    properties:
      name: app-router
      external_gateway_info:
        network: { get_param: public_net }

  # 连接路由器和子网
  router_interface:
    type: OS::Neutron::RouterInterface
    properties:
      router: { get_resource: router }
      subnet: { get_resource: private_subnet }

outputs:
  network_id:
    description: Network ID
    value: { get_resource: private_net }
  
  subnet_id:
    description: Subnet ID
    value: { get_resource: private_subnet }
```

### 3. 完整的 Web 应用栈

```yaml
heat_template_version: 2015-10-15

description: Deploy a web application stack

parameters:
  key_name:
    type: string
    description: SSH key name
  
  image:
    type: string
    description: Image name
    default: centos7
  
  flavor:
    type: string
    description: Flavor name
    default: m1.small
  
  public_net:
    type: string
    description: Public network name
    default: public

resources:
  # 网络
  app_net:
    type: OS::Neutron::Net
    properties:
      name: web-app-net

  app_subnet:
    type: OS::Neutron::Subnet
    properties:
      network: { get_resource: app_net }
      cidr: 192.168.100.0/24
      gateway_ip: 192.168.100.1

  router:
    type: OS::Neutron::Router
    properties:
      external_gateway_info:
        network: { get_param: public_net }

  router_interface:
    type: OS::Neutron::RouterInterface
    properties:
      router: { get_resource: router }
      subnet: { get_resource: app_subnet }

  # 安全组
  web_security_group:
    type: OS::Neutron::SecurityGroup
    properties:
      name: web-sg
      rules:
        - protocol: icmp
        - protocol: tcp
          port_range_min: 22
          port_range_max: 22
        - protocol: tcp
          port_range_min: 80
          port_range_max: 80
        - protocol: tcp
          port_range_min: 443
          port_range_max: 443

  # Web 服务器
  web_server:
    type: OS::Nova::Server
    properties:
      name: web-server
      image: { get_param: image }
      flavor: { get_param: flavor }
      key_name: { get_param: key_name }
      networks:
        - network: { get_resource: app_net }
      security_groups:
        - { get_resource: web_security_group }
      user_data: |
        #!/bin/bash
        yum install -y httpd
        systemctl start httpd
        systemctl enable httpd
        echo "Hello from Heat!" > /var/www/html/index.html

  # 浮动 IP
  web_floating_ip:
    type: OS::Neutron::FloatingIP
    properties:
      floating_network: { get_param: public_net }

  # 关联浮动 IP
  web_floating_association:
    type: OS::Neutron::FloatingIPAssociation
    properties:
      floatingip_id: { get_resource: web_floating_ip }
      port_id: { get_attr: [web_server, addresses, { get_resource: app_net }, 0, port] }

outputs:
  web_server_url:
    description: Web server URL
    value:
      str_replace:
        template: http://host/
        params:
          host: { get_attr: [web_floating_ip, floating_ip_address] }
  
  web_server_ip:
    description: Floating IP address
    value: { get_attr: [web_floating_ip, floating_ip_address] }
```

### 4. 创建存储卷

```yaml
heat_template_version: 2015-10-15

description: Create and attach volume

parameters:
  instance_name:
    type: string
    description: Instance name
    default: my-instance
  
  volume_size:
    type: number
    description: Volume size in GB
    default: 10

resources:
  # 创建存储卷
  data_volume:
    type: OS::Cinder::Volume
    properties:
      name: data-volume
      size: { get_param: volume_size }

  # 创建虚拟机
  instance:
    type: OS::Nova::Server
    properties:
      name: { get_param: instance_name }
      image: cirros
      flavor: m1.tiny
      networks:
        - network: private-net

  # 挂载存储卷
  volume_attachment:
    type: OS::Cinder::VolumeAttachment
    properties:
      volume_id: { get_resource: data_volume }
      instance_uuid: { get_resource: instance }
      mountpoint: /dev/vdb

outputs:
  volume_id:
    description: Volume ID
    value: { get_resource: data_volume }
```

## 命令参考

### 栈管理

```bash
# 创建栈
openstack stack create -t template.yaml stack-name
openstack stack create -t template.yaml -e env.yaml stack-name  # 使用环境文件

# 查看栈
openstack stack list
openstack stack show stack-name
openstack stack show stack-name -f json  # JSON 格式

# 更新栈
openstack stack update -t template-new.yaml stack-name
openstack stack update --existing stack-name  # 使用现有参数

# 删除栈
openstack stack delete stack-name
openstack stack delete stack-name --yes  # 不确认

# 挂起/恢复栈
openstack stack suspend stack-name
openstack stack resume stack-name

# 检查栈
openstack stack check stack-name
```

### 资源管理

```bash
# 列出资源
openstack stack resource list stack-name

# 查看资源详情
openstack stack resource show stack-name resource-name

# 查看资源元数据
openstack stack resource metadata stack-name resource-name

# 标记资源为不健康（触发自动修复）
openstack stack resource mark-unhealthy stack-name resource-name
```

### 事件管理

```bash
# 查看栈事件
openstack stack event list stack-name

# 查看特定资源的事件
openstack stack event list stack-name --resource resource-name

# 实时跟踪栈事件
openstack stack event list stack-name --follow
```

### 模板管理

```bash
# 验证模板
openstack orchestration template validate -t template.yaml

# 查看栈的模板
openstack stack template show stack-name

# 查看资源类型
openstack orchestration resource type list
openstack orchestration resource type show OS::Nova::Server
```

### 输出管理

```bash
# 列出栈输出
openstack stack output list stack-name

# 查看特定输出
openstack stack output show stack-name output-name
```

## 最佳实践

### 1. 使用参数和环境文件

**模板文件** (`template.yaml`):
```yaml
parameters:
  image:
    type: string
  flavor:
    type: string
```

**环境文件** (`prod-env.yaml`):
```yaml
parameters:
  image: ubuntu-20.04
  flavor: m1.large
```

**部署**:
```bash
openstack stack create -t template.yaml -e prod-env.yaml prod-stack
```

### 2. 使用约束验证参数

```yaml
parameters:
  flavor:
    type: string
    constraints:
      - allowed_values: [m1.tiny, m1.small, m1.medium]
        description: Must be a valid flavor
  
  volume_size:
    type: number
    constraints:
      - range: { min: 1, max: 100 }
        description: Volume size must be 1-100 GB
```

### 3. 使用条件创建资源

```yaml
parameters:
  create_volume:
    type: boolean
    default: false

conditions:
  volume_enabled: { equals: [{ get_param: create_volume }, true] }

resources:
  volume:
    type: OS::Cinder::Volume
    condition: volume_enabled
    properties:
      size: 10
```

### 4. 使用依赖关系

```yaml
resources:
  network:
    type: OS::Neutron::Net

  subnet:
    type: OS::Neutron::Subnet
    depends_on: network  # 显式依赖
    properties:
      network: { get_resource: network }
```

### 5. 使用嵌套栈

```yaml
resources:
  nested_stack:
    type: OS::Heat::Stack
    properties:
      template: { get_file: nested-template.yaml }
      parameters:
        key1: value1
```

## 故障排查

### 1. 查看栈失败原因

```bash
# 查看栈事件
openstack stack event list stack-name --nested-depth 2

# 查看失败的资源
openstack stack resource list stack-name --filter status=FAILED

# 查看资源详情
openstack stack resource show stack-name failed-resource
```

### 2. 常见错误

#### 错误：资源创建超时

```bash
# 增加超时时间
openstack stack create -t template.yaml --timeout 60 stack-name
```

#### 错误：资源依赖循环

检查模板中的 `depends_on` 和 `get_resource`，确保没有循环依赖。

#### 错误：配额不足

```bash
# 检查配额
openstack quota show
```

### 3. 调试技巧

```bash
# 1. 使用 --debug 选项
openstack --debug stack create -t template.yaml stack-name

# 2. 查看 Heat 日志
tail -f /var/log/heat/heat-engine.log

# 3. 验证模板语法
openstack orchestration template validate -t template.yaml
```

## 高级特性

### 1. 自动扩展

```yaml
resources:
  asg:
    type: OS::Heat::AutoScalingGroup
    properties:
      min_size: 2
      max_size: 10
      resource:
        type: OS::Nova::Server
        properties:
          flavor: m1.small
          image: cirros
```

### 2. 软件配置

```yaml
resources:
  config:
    type: OS::Heat::SoftwareConfig
    properties:
      group: script
      config: |
        #!/bin/bash
        yum install -y httpd
        systemctl start httpd
```

### 3. 等待条件

```yaml
resources:
  wait_condition:
    type: OS::Heat::WaitCondition
    properties:
      handle: { get_resource: wait_handle }
      timeout: 600

  wait_handle:
    type: OS::Heat::WaitConditionHandle
```

## 相关资源

- [Heat 官方文档](https://docs.openstack.org/heat/latest/)
- [HOT 规范](https://docs.openstack.org/heat/latest/template_guide/hot_spec.html)
- [资源类型参考](https://docs.openstack.org/heat/latest/template_guide/openstack.html)
- [Heat 模板示例](https://github.com/openstack/heat-templates)

---

**文档版本**: 1.0  
**更新日期**: 2024-10-27  
**维护者**: OpenStack Ansible Team

