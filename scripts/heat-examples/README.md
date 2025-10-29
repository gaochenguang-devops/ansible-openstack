# Heat 模板示例

本目录包含多个 Heat 模板示例，用于快速部署常见的 OpenStack 资源。

## 📁 模板列表

### 1. simple-instance.yaml
创建一个简单的虚拟机实例。

**资源**:
- 1 个虚拟机实例

**使用方法**:
```bash
openstack stack create -t simple-instance.yaml \
  --parameter image=cirros \
  --parameter flavor=m1.tiny \
  --parameter network=private-net \
  simple-stack
```

### 2. web-app-stack.yaml
完整的 Web 应用栈，包含网络、安全组、浮动 IP。

**资源**:
- 1 个网络和子网
- 1 个路由器
- 1 个安全组
- 1 个 Web 服务器
- 1 个浮动 IP

**使用方法**:
```bash
openstack stack create -t web-app-stack.yaml \
  --parameter key_name=mykey \
  --parameter image=centos7 \
  --parameter flavor=m1.small \
  --parameter public_net=public \
  web-app
```

**访问**:
```bash
# 获取访问 URL
openstack stack output show web-app web_server_url -f value

# 在浏览器中访问
curl $(openstack stack output show web-app web_server_url -f value)
```

## 🚀 快速开始

### 1. 准备工作

```bash
# 加载环境变量
source /root/admin-openrc

# 验证 Heat 服务
openstack orchestration service list

# 创建 SSH 密钥对（如果没有）
openstack keypair create --public-key ~/.ssh/id_rsa.pub mykey
```

### 2. 创建栈

```bash
# 使用简单模板
openstack stack create -t simple-instance.yaml my-first-stack

# 查看栈状态
openstack stack list
openstack stack show my-first-stack

# 查看栈资源
openstack stack resource list my-first-stack

# 查看栈输出
openstack stack output list my-first-stack
openstack stack output show my-first-stack instance_ip
```

### 3. 更新栈

```bash
# 修改参数后更新
openstack stack update -t simple-instance.yaml \
  --parameter flavor=m1.small \
  my-first-stack
```

### 4. 删除栈

```bash
openstack stack delete my-first-stack
```

## 📝 自定义模板

### 修改参数

大多数模板支持通过参数自定义，您可以：

1. **命令行传参**:
```bash
openstack stack create -t template.yaml \
  --parameter key1=value1 \
  --parameter key2=value2 \
  stack-name
```

2. **使用环境文件**:

创建环境文件 `env.yaml`:
```yaml
parameters:
  image: ubuntu-20.04
  flavor: m1.large
  key_name: mykey
```

使用环境文件:
```bash
openstack stack create -t template.yaml -e env.yaml stack-name
```

### 查看可用参数

```bash
# 查看模板支持的参数
grep -A 5 "^parameters:" template.yaml
```

## 🔧 常见问题

### Q1: 栈创建失败？

**排查步骤**:
```bash
# 查看栈事件
openstack stack event list stack-name

# 查看失败的资源
openstack stack resource list stack-name --filter status=FAILED

# 查看详细错误信息
openstack stack resource show stack-name failed-resource
```

### Q2: 镜像或规格不存在？

```bash
# 列出可用镜像
openstack image list

# 列出可用规格
openstack flavor list

# 修改模板中的默认值
```

### Q3: 网络不存在？

```bash
# 列出可用网络
openstack network list

# 使用正确的网络名称
openstack stack create -t template.yaml --parameter network=correct-net-name stack-name
```

### Q4: 配额不足？

```bash
# 查看配额
openstack quota show

# 联系管理员增加配额
```

## 📚 更多示例

### 创建带存储卷的实例

```yaml
resources:
  volume:
    type: OS::Cinder::Volume
    properties:
      size: 10

  instance:
    type: OS::Nova::Server
    properties:
      image: cirros
      flavor: m1.tiny

  attachment:
    type: OS::Cinder::VolumeAttachment
    properties:
      instance_uuid: { get_resource: instance }
      volume_id: { get_resource: volume }
```

### 使用用户数据初始化实例

```yaml
resources:
  instance:
    type: OS::Nova::Server
    properties:
      user_data: |
        #!/bin/bash
        yum install -y nginx
        systemctl start nginx
```

### 创建多个实例

```yaml
resources:
  server_group:
    type: OS::Heat::ResourceGroup
    properties:
      count: 3
      resource_def:
        type: OS::Nova::Server
        properties:
          image: cirros
          flavor: m1.tiny
```

## 🔗 相关链接

- [Heat 使用指南](../../docs/Heat使用指南.md)
- [Heat 官方文档](https://docs.openstack.org/heat/latest/)
- [HOT 模板规范](https://docs.openstack.org/heat/latest/template_guide/hot_spec.html)
- [资源类型参考](https://docs.openstack.org/heat/latest/template_guide/openstack.html)

## ✅ 测试清单

使用以下清单测试模板:

- [ ] 验证模板语法: `openstack orchestration template validate -t template.yaml`
- [ ] 创建栈成功
- [ ] 所有资源创建成功
- [ ] 输出值正确显示
- [ ] 资源可以正常访问
- [ ] 栈可以正常删除
- [ ] 所有资源清理干净

---

**文档版本**: 1.0  
**更新日期**: 2024-10-27  
**维护者**: OpenStack Ansible Team

