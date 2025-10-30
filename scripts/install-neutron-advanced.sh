#!/bin/bash
# Quick installation script for Neutron advanced services

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

show_banner() {
    cat << 'EOF'
╔═══════════════════════════════════════════════════════════╗
║     Neutron 高级服务安装工具                              ║
║     FWaaS (Firewall as a Service)                         ║
║     LBaaS (Load Balancer as a Service)                    ║
╚═══════════════════════════════════════════════════════════╝
EOF
}

show_menu() {
    echo ""
    echo "请选择要安装的服务:"
    echo "  1) 安装 FWaaS (防火墙服务)"
    echo "  2) 安装 LBaaS (负载均衡服务) - 仅 Queens/Rocky/Stein"
    echo "  3) 同时安装 FWaaS 和 LBaaS"
    echo "  4) 查看安装状态"
    echo "  5) 退出"
    echo ""
    read -p "请输入选项 [1-5]: " choice
}

check_openstack_version() {
    log_info "检查 OpenStack 版本..."
    
    if [ ! -f "$PROJECT_ROOT/playbooks/deployment/group_vars/all.yml" ]; then
        log_error "找不到配置文件: $PROJECT_ROOT/playbooks/deployment/group_vars/all.yml"
        exit 1
    fi
    
    OPENSTACK_RELEASE=$(grep '^openstack_release:' "$PROJECT_ROOT/playbooks/deployment/group_vars/all.yml" | awk '{print $2}' | tr -d '"' | tr -d "'")
    
    if [ -z "$OPENSTACK_RELEASE" ]; then
        log_error "无法确定 OpenStack 版本"
        exit 1
    fi
    
    log_info "检测到 OpenStack 版本: $OPENSTACK_RELEASE"
}

check_lbaas_compatibility() {
    case "$OPENSTACK_RELEASE" in
        queens|rocky|stein)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

install_fwaas() {
    log_info "开始安装 FWaaS..."
    
    cd "$PROJECT_ROOT"
    
    if ! ansible-playbook -i inventory/hosts playbooks/services/install-fwaas.yml; then
        log_error "FWaaS 安装失败"
        return 1
    fi
    
    log_info "FWaaS 安装完成！"
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "FWaaS 快速使用指南:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "1. 创建防火墙规则:"
    echo "   openstack firewall group rule create \\"
    echo "     --protocol tcp \\"
    echo "     --destination-port 22 \\"
    echo "     --action allow \\"
    echo "     --name allow-ssh \\"
    echo "     allow-ssh-rule"
    echo ""
    echo "2. 创建防火墙策略:"
    echo "   openstack firewall group policy create \\"
    echo "     --firewall-rule allow-ssh-rule \\"
    echo "     --name my-policy \\"
    echo "     my-policy"
    echo ""
    echo "3. 创建防火墙组:"
    echo "   openstack firewall group create \\"
    echo "     --name my-firewall \\"
    echo "     --ingress-firewall-policy my-policy"
    echo ""
    echo "详细文档: docs/Neutron高级服务安装指南.md"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

install_lbaas() {
    log_info "检查 LBaaS 兼容性..."
    
    if ! check_lbaas_compatibility; then
        log_error "LBaaS v2 不支持 $OPENSTACK_RELEASE 版本"
        log_warn "对于 Train 及更新版本，请使用 Octavia"
        return 1
    fi
    
    log_info "开始安装 LBaaS..."
    
    cd "$PROJECT_ROOT"
    
    if ! ansible-playbook -i inventory/hosts playbooks/services/install-lbaas.yml; then
        log_error "LBaaS 安装失败"
        return 1
    fi
    
    log_info "LBaaS 安装完成！"
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "LBaaS 快速使用指南:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "1. 创建负载均衡器:"
    echo "   openstack loadbalancer create \\"
    echo "     --name web-lb \\"
    echo "     --vip-subnet-id SUBNET_ID"
    echo ""
    echo "2. 创建监听器:"
    echo "   openstack loadbalancer listener create \\"
    echo "     --name http-listener \\"
    echo "     --protocol HTTP \\"
    echo "     --protocol-port 80 \\"
    echo "     web-lb"
    echo ""
    echo "3. 创建后端池:"
    echo "   openstack loadbalancer pool create \\"
    echo "     --name web-pool \\"
    echo "     --lb-algorithm ROUND_ROBIN \\"
    echo "     --listener http-listener \\"
    echo "     --protocol HTTP"
    echo ""
    echo "详细文档: docs/Neutron高级服务安装指南.md"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

check_status() {
    log_info "检查服务状态..."
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "FWaaS 状态:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    source /root/admin-openrc 2>/dev/null || true
    if openstack extension list --network 2>/dev/null | grep -i firewall; then
        log_info "FWaaS 已安装"
    else
        log_warn "FWaaS 未安装"
    fi
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "LBaaS 状态:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if openstack extension list --network 2>/dev/null | grep -i lbaas; then
        log_info "LBaaS 已安装"
        echo ""
        log_info "LBaaS Agent:"
        openstack network agent list 2>/dev/null | grep -i lbaas || log_warn "未找到 LBaaS agent"
    else
        log_warn "LBaaS 未安装"
    fi
    
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Neutron Agents:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    openstack network agent list 2>/dev/null || log_error "无法获取 agent 列表"
}

main() {
    show_banner
    
    # Check if running as root
    if [ "$EUID" -ne 0 ]; then
        log_error "请使用 root 用户运行此脚本"
        exit 1
    fi
    
    # Check OpenStack version
    check_openstack_version
    
    while true; do
        show_menu
        
        case $choice in
            1)
                install_fwaas
                read -p "按 Enter 键继续..."
                ;;
            2)
                install_lbaas
                read -p "按 Enter 键继续..."
                ;;
            3)
                install_fwaas
                echo ""
                install_lbaas
                read -p "按 Enter 键继续..."
                ;;
            4)
                check_status
                read -p "按 Enter 键继续..."
                ;;
            5)
                log_info "退出"
                exit 0
                ;;
            *)
                log_error "无效的选项"
                ;;
        esac
    done
}

main "$@"
