# OpenStack 高可用部署主机清单
# 支持灵活的节点分配和高可用架构

# ==================== 负载均衡层 ====================
[haproxy]
controller01 ansible_host=192.168.10.10 ansible_user=root priority=100
controller02 ansible_host=192.168.10.20 ansible_user=root priority=90

[keepalived]
controller01 ansible_host=192.168.10.10 ansible_user=root priority=100
controller02 ansible_host=192.168.10.20 ansible_user=root priority=90

# ==================== 数据库层 ====================
[mariadb]
controller01 ansible_host=192.168.10.10  ansible_user=root
controller02 ansible_host=192.168.10.20  ansible_user=root
controller03 ansible_host=192.168.10.30  ansible_user=root

[mariadb_master]
controller01 ansible_host=192.168.10.10  ansible_user=root

[mariadb_slave]
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

# ==================== 消息队列层 ====================
[rabbitmq]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

# ==================== 缓存层 ====================
[memcached]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

# ==================== OpenStack 控制层 ====================
[keystone]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

[glance]
controller01 ansible_host=192.168.10.10 ansible_user=root


[nova_controller]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

[neutron_controller]
controller03 ansible_host=192.168.10.30 ansible_user=root

[cinder_controller]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

[heat]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

[horizon]
controller02 ansible_host=192.168.10.20 ansible_user=root

# ==================== OpenStack 对象存储层 ====================
[swift_proxy]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

[swift_storage]
controller01 ansible_host=192.168.10.10 ansible_user=root
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

# ==================== OpenStack 计算层 ====================
[nova_compute]
controller02 ansible_host=192.168.10.20 ansible_user=root
controller03 ansible_host=192.168.10.30 ansible_user=root

[neutron_compute]
controller03 ansible_host=192.168.10.30 ansible_user=root

# ==================== OpenStack 网络层 ====================
[neutron_network]
controller02 ansible_host=192.168.10.20 ansible_user=root

# ==================== OpenStack 存储层 ====================
[cinder_volume]
controller01 ansible_host=192.168.10.10 ansible_user=root


# ==================== 组合分组 ====================
[controller:children]
keystone
glance
nova_controller
neutron_controller
cinder_controller
heat
horizon

[compute:children]
nova_compute
neutron_compute

[network:children]
neutron_network

[storage:children]
cinder_volume
swift_storage

[infrastructure:children]
haproxy
keepalived
mariadb
rabbitmq
memcached

[openstack:children]
controller
compute
network
storage

[all_nodes:children]
infrastructure
openstack

