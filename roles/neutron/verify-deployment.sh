#!/bin/bash
# Neutron 部署验证脚本

echo "========================================"
echo "Neutron 服务部署验证"
echo "========================================"
echo ""

# 颜色定义
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 检查 neutron-server
echo "1. 检查 neutron-server 部署..."
echo "   预期: 只在 controller03 运行"
echo ""

for host in controller01 controller02 controller03; do
    if ssh $host "systemctl is-active neutron-server >/dev/null 2>&1"; then
        if [ "$host" == "controller03" ]; then
            echo -e "   ${GREEN}✓${NC} $host: neutron-server 运行中 (正确)"
        else
            echo -e "   ${RED}✗${NC} $host: neutron-server 运行中 (错误! 应该只在 controller03)"
        fi
    else
        if [ "$host" == "controller03" ]; then
            echo -e "   ${RED}✗${NC} $host: neutron-server 未运行 (错误!)"
        else
            echo -e "   ${GREEN}✓${NC} $host: neutron-server 未运行 (正确)"
        fi
    fi
done

echo ""
echo "2. 检查网络代理部署..."
echo "   预期: controller02 运行所有网络代理"
echo ""

# 检查 controller02 的网络代理
agents=("neutron-linuxbridge-agent" "neutron-l3-agent" "neutron-dhcp-agent" "neutron-metadata-agent")
for agent in "${agents[@]}"; do
    if ssh controller02 "systemctl is-active $agent >/dev/null 2>&1"; then
        echo -e "   ${GREEN}✓${NC} controller02: $agent 运行中"
    else
        echo -e "   ${RED}✗${NC} controller02: $agent 未运行"
    fi
done

echo ""
echo "3. 检查计算节点代理..."
echo "   预期: controller03 运行 neutron-linuxbridge-agent"
echo ""

if ssh controller03 "systemctl is-active neutron-linuxbridge-agent >/dev/null 2>&1"; then
    echo -e "   ${GREEN}✓${NC} controller03: neutron-linuxbridge-agent 运行中"
else
    echo -e "   ${RED}✗${NC} controller03: neutron-linuxbridge-agent 未运行"
fi

echo ""
echo "4. 检查 Neutron Agent 列表..."
echo ""

source /root/admin-openrc
openstack network agent list

echo ""
echo "5. 检查安装的软件包..."
echo ""

echo "   controller02 (网络节点) - 不应该有 openstack-neutron:"
ssh controller02 "rpm -qa | grep 'openstack-neutron' | grep -v linuxbridge | grep -v dhcp | grep -v l3 | grep -v metadata" || echo -e "   ${GREEN}✓${NC} 正确: 未安装 openstack-neutron"

echo ""
echo "   controller03 (控制节点) - 应该有 openstack-neutron:"
if ssh controller03 "rpm -qa | grep '^openstack-neutron-[0-9]' >/dev/null 2>&1"; then
    echo -e "   ${GREEN}✓${NC} 正确: 已安装 openstack-neutron"
else
    echo -e "   ${RED}✗${NC} 错误: 未安装 openstack-neutron"
fi

echo ""
echo "========================================"
echo "验证完成"
echo "========================================"
