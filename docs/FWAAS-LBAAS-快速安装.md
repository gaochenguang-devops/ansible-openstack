# FWaaS 和 LBaaS 快速安装指南

## 📋 准备工作

### 系统要求
- OpenStack 已安装并运行正常
- Neutron 服务工作正常
- 对于 LBaaS：仅支持 Queens/Rocky/Stein 版本

### 检查当前环境

```bash
# 检查 Neutron 状态
source /root/admin-openrc
openstack network agent list

# 检查 OpenStack 版本
grep openstack_release /root/ansible-openstack/playbooks/deployment/group_vars/all.yml
```

---

## 🚀 方法 1：使用快速安装脚本（推荐）

### 运行安装脚本

```bash
cd /root/ansible-openstack
chmod +x scripts/install-neutron-advanced.sh
./scripts/install-neutron-advanced.sh
```

### 菜单选项

```
1) 安装 FWaaS (防火墙服务)
2) 安装 LBaaS (负载均衡服务) - 仅 Queens/Rocky/Stein
3) 同时安装 FWaaas 和 LBaaS
4) 查看安装状态
5) 退出
```

---

## 🚀 方法 2：使用 Ansible Playbook

### 安装 FWaaS

```bash
cd /root/ansible-openstack

# 安装 FWaaS
ansible-playbook -i inventory/hosts playbooks/services/install-fwaas.yml

# 启用 Horizon 面板
ansible-playbook -i inventory/hosts playbooks/deployment/07-optional.yml --tags horizon \
  -e "neutron_enable_fwaas=true"
```

### 安装 LBaaS (仅 Queens/Rocky/Stein)

```bash
cd /root/ansible-openstack

# 检查版本
grep openstack_release playbooks/deployment/group_vars/all.yml

# 如果版本兼容，安装 LBaaS
ansible-playbook -i inventory/hosts playbooks/services/install-lbaas.yml

# 启用 Horizon 面板
ansible-playbook -i inventory/hosts playbooks/deployment/07-optional.yml --tags horizon \
  -e "neutron_enable_lbaas=true"
```

### 同时安装两者

```bash
cd /root/ansible-openstack

# 安装 FWaaS 和 LBaaS
ansible-playbook -i inventory/hosts playbooks/services/install-fwaas.yml
ansible-playbook -i inventory/hosts playbooks/services/install-lbaas.yml

# 启用 Horizon 面板
ansible-playbook -i inventory/hosts playbooks/deployment/07-optional.yml --tags horizon \
  -e "neutron_enable_fwaas=true" \
  -e "neutron_enable_lbaas=true"
```

---

## ✅ 验证安装

### 命令行验证

```bash
source /root/admin-openrc

# 检查 FWaaS 扩展
openstack extension list --network | grep -i firewall

# 检查 LBaaS 扩展
openstack extension list --network | grep -i lbaas

# 检查 LBaaS agent
openstack network agent list | grep -i lbaas

# 检查所有 Neutron agents
openstack network agent list
```

### Horizon Web 界面验证

1. 登录 Horizon: `http://VIP_ADDRESS/dashboard`
2. 导航到 **项目 → 网络**
3. 如果安装成功，应该看到：
   - **防火墙** 菜单（FWaaS）
   - **负载均衡器** 菜单（LBaaS）

---

## 🔧 故障排查

### FWaaS 问题

#### 扩展未加载

```bash
# 检查配置
grep service_plugins /etc/neutron/neutron.conf

# 应该包含: firewall_v2

# 重启服务
systemctl restart neutron-server
systemctl restart neutron-l3-agent  # 在网络节点
```

#### Horizon 面板不显示

```bash
# 检查 Horizon 配置
grep enable_firewall /etc/openstack-dashboard/local_settings

# 应该是: 'enable_firewall': True

# 如果不是，重新部署 Horizon
cd /root/ansible-openstack
ansible-playbook -i inventory/hosts playbooks/deployment/07-optional.yml --tags horizon \
  -e "neutron_enable_fwaas=true"
```

### LBaaS 问题

#### Agent 未启动

```bash
# 检查服务状态
systemctl status neutron-lbaasv2-agent

# 查看日志
tail -100 /var/log/neutron/lbaasv2-agent.log

# 重启服务
systemctl restart neutron-lbaasv2-agent
```

#### 版本不兼容

```bash
# 检查版本
source /root/admin-openrc
openstack versions show

# Train 及更新版本需要使用 Octavia
# 如需安装 Octavia，请参考官方文档
```

---

## 📖 使用示例

安装完成后，参考以下文档学习如何使用：

- **完整指南**: `docs/Neutron高级服务安装指南.md`
- **FWaaS 使用示例**: 文档中有详细的防火墙创建和管理示例
- **LBaaS 使用示例**: 文档中有详细的负载均衡器配置示例

### 快速示例

#### FWaaS: 创建 Web 服务器防火墙

```bash
source /root/admin-openrc

# 创建规则
openstack firewall group rule create --protocol tcp --destination-port 80 --action allow allow-http
openstack firewall group rule create --protocol tcp --destination-port 443 --action allow allow-https
openstack firewall group rule create --protocol tcp --destination-port 22 --action allow allow-ssh

# 创建策略
openstack firewall group policy create \
  --firewall-rule allow-ssh \
  --firewall-rule allow-http \
  --firewall-rule allow-https \
  --name web-policy

# 创建防火墙组
openstack firewall group create \
  --name web-firewall \
  --ingress-firewall-policy web-policy
```

#### LBaaS: 创建 Web 负载均衡器

```bash
source /root/admin-openrc

# 获取子网 ID
SUBNET_ID=$(openstack subnet list -f value -c ID --name private-subnet)

# 创建负载均衡器
openstack loadbalancer create --name web-lb --vip-subnet-id $SUBNET_ID

# 等待激活
openstack loadbalancer show web-lb

# 创建监听器
openstack loadbalancer listener create \
  --name http-listener \
  --protocol HTTP \
  --protocol-port 80 \
  web-lb

# 创建后端池
openstack loadbalancer pool create \
  --name web-pool \
  --lb-algorithm ROUND_ROBIN \
  --listener http-listener \
  --protocol HTTP
```

---

## 🔄 卸载

### 卸载 FWaaS

```bash
# 删除所有防火墙组
openstack firewall group list -f value -c ID | xargs -I {} openstack firewall group delete {}

# 停止服务
systemctl stop neutron-server
systemctl stop neutron-l3-agent

# 修改配置
vi /etc/neutron/neutron.conf
# 从 service_plugins 中移除 firewall_v2

# 卸载软件包
yum remove -y openstack-neutron-fwaas python-neutron-fwaas

# 重启服务
systemctl start neutron-server
systemctl start neutron-l3-agent
```

### 卸载 LBaaS

```bash
# 删除所有负载均衡器
openstack loadbalancer list -f value -c id | xargs -I {} openstack loadbalancer delete {}

# 停止服务
systemctl stop neutron-lbaasv2-agent
systemctl stop neutron-server

# 修改配置
vi /etc/neutron/neutron.conf
# 从 service_plugins 中移除 LBaaS 相关配置

# 卸载软件包
yum remove -y openstack-neutron-lbaas python-neutron-lbaas openstack-neutron-lbaas-agent

# 重启服务
systemctl start neutron-server
```

---

## 📚 相关资源

- **详细文档**: `docs/Neutron高级服务安装指南.md`
- **Ansible 任务**: 
  - `roles/neutron/tasks/fwaas.yml`
  - `roles/neutron/tasks/lbaas.yml`
- **Playbooks**:
  - `playbooks/services/install-fwaas.yml`
  - `playbooks/services/install-lbaas.yml`
- **安装脚本**: `scripts/install-neutron-advanced.sh`

---

## ⚠️ 重要提示

1. **版本兼容性**
   - FWaaS v2: 所有版本
   - LBaaS v2: 仅 Queens/Rocky/Stein
   - Train+: 使用 Octavia 替代 LBaaS

2. **生产环境建议**
   - 在测试环境验证后再部署到生产环境
   - 定期备份防火墙规则和负载均衡器配置
   - 监控服务性能和日志

3. **迁移计划**
   - 如使用 LBaaS，计划迁移到 Octavia
   - Octavia 提供更好的性能和可扩展性

---

**文档版本**: v1.0  
**更新日期**: 2025-10-30  
**支持版本**: OpenStack Queens ~ Ussuri
