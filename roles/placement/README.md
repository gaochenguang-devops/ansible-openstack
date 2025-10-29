# Placement Role

## 功能

部署 OpenStack Placement 服务（独立版本，Train+）。

## 版本说明

- **Queens/Rocky/Stein**: Placement 是 Nova 的一部分，由 Nova role 处理
- **Train/Ussuri/Victoria/Wallaby**: Placement 是独立服务，由此 role 处理

## 主机组

```ini
[placement]
controller01 ansible_host=192.168.10.10 ansible_user=root
```

## 变量

| 变量 | 默认值 | 说明 |
|------|--------|------|
| `placement_password` | - | Placement 服务密码 |
| `mysql_root_password` | - | MariaDB root 密码 |
| `api_endpoint` | - | API 端点地址 |
| `keystone_endpoint` | - | Keystone 端点地址 |

## 使用方法

```bash
ansible-playbook -i inventory/hosts playbooks/deployment/04-core-services.yml
```

## 端口

- **8778**: Placement API

## 验证

```bash
source /root/admin-openrc
openstack --os-placement-api-version 1.0 resource class list
```
