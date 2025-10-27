#!/bin/bash
#
# OpenStack 环境初始化脚本
# 功能: 一键创建 Flavor、镜像、网络、路由器、安全组等基础资源
# 版本: 1.0
# 作者: OpenStack Team
#

set -e

# ============================================
# 颜色定义
# ============================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ============================================
# 日志函数
# ============================================
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_section() {
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}$1${NC}"
    echo -e "${GREEN}========================================${NC}"
}

# ============================================
# 配置参数
# ============================================

# 外部网络配置
EXTERNAL_NETWORK_NAME="public"
EXTERNAL_SUBNET_NAME="public-subnet"
EXTERNAL_SUBNET_CIDR="192.168.200.0/24"
EXTERNAL_GATEWAY="192.168.200.2"
EXTERNAL_ALLOCATION_START="192.168.200.100"
EXTERNAL_ALLOCATION_END="192.168.200.200"
EXTERNAL_PHYSICAL_NETWORK="provider"

# 内部网络配置
INTERNAL_NETWORK_NAME="private"
INTERNAL_SUBNET_NAME="private-subnet"
INTERNAL_SUBNET_CIDR="10.0.0.0/24"
INTERNAL_GATEWAY="10.0.0.1"
INTERNAL_DNS="8.8.8.8,8.8.4.4"

# 路由器配置
ROUTER_NAME="router01"

# 镜像下载地址（仅在本地文件不存在时使用）
CIRROS_URL="http://download.cirros-cloud.net/0.5.2/cirros-0.5.2-x86_64-disk.img"
CENTOS7_URL="https://cloud.centos.org/centos/7/images/CentOS-7-x86_64-GenericCloud.qcow2"
UBUNTU2004_URL="https://cloud-images.ubuntu.com/focal/current/focal-server-cloudimg-amd64.img"

# 镜像存储目录
IMAGE_DIR="/tmp/openstack-images"

# 脚本当前目录（优先使用本地镜像）
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ============================================
# 检查环境
# ============================================
check_environment() {
    log_section "检查环境"
    source /root/admin-openrc
    # 检查是否加载了认证信息
    if [ -z "$OS_AUTH_URL" ]; then
        log_error "未加载 OpenStack 认证信息"
        log_info "请先执行: source /root/admin-openrc"
        exit 1
    fi
    
    log_success "认证信息已加载"
    
    # 检查 OpenStack 连接
    if ! openstack token issue &>/dev/null; then
        log_error "无法连接到 OpenStack"
        exit 1
    fi
    
    log_success "OpenStack 连接正常"
    
    # 创建镜像目录
    mkdir -p $IMAGE_DIR
}

# ============================================
# 创建 Flavor
# ============================================
create_flavors() {
    log_section "创建 Flavor"
    
    # Flavor 定义: 名称 vCPU 内存(MB) 磁盘(GB)
    flavors=(
        "m1.tiny:1:512:1"
        "m1.small:1:2048:20"
        "m1.medium:2:4096:40"
        "m1.large:4:8192:80"
        "m1.xlarge:8:16384:160"
    )
    
    for flavor_def in "${flavors[@]}"; do
        IFS=':' read -r name vcpus ram disk <<< "$flavor_def"
        
        if openstack flavor show $name &>/dev/null; then
            log_warning "Flavor $name 已存在，跳过"
        else
            log_info "创建 Flavor: $name (vCPU:$vcpus RAM:${ram}MB Disk:${disk}GB)"
            openstack flavor create $name \
                --vcpus $vcpus \
                --ram $ram \
                --disk $disk \
                --public
            log_success "Flavor $name 创建成功"
        fi
    done
    
    log_info "Flavor 列表:"
    openstack flavor list
}

# ============================================
# 查找并准备镜像文件
# ============================================
find_image_file() {
    local filename=$1
    local url=$2
    
    # 1. 优先检查脚本当前目录
    if [ -f "$SCRIPT_DIR/$filename" ]; then
        log_success "使用本地镜像: $SCRIPT_DIR/$filename" >&2
        echo "$SCRIPT_DIR/$filename"
        return 0
    fi
    
    # 2. 检查 IMAGE_DIR 目录
    if [ -f "$IMAGE_DIR/$filename" ]; then
        log_info "使用缓存镜像: $IMAGE_DIR/$filename" >&2
        echo "$IMAGE_DIR/$filename"
        return 0
    fi
    
    # 3. 从网上下载
    log_warning "本地未找到镜像文件: $filename" >&2
    log_info "开始下载镜像..." >&2
    log_info "URL: $url" >&2
    
    local filepath="$IMAGE_DIR/$filename"
    if wget -q --show-progress -O "$filepath" "$url"; then
        log_success "下载完成: $filename" >&2
        echo "$filepath"
        return 0
    else
        log_error "下载失败: $filename" >&2
        return 1
    fi
}

create_images() {
    log_section "创建镜像"
    
    log_info "镜像文件搜索顺序:"
    log_info "  1. 脚本当前目录: $SCRIPT_DIR"
    log_info "  2. 缓存目录: $IMAGE_DIR"
    log_info "  3. 网络下载"
    echo ""
    
    # CirrOS 测试镜像
    log_info "处理 CirrOS 镜像..."
    if openstack image show cirros &>/dev/null; then
        log_warning "镜像 cirros 已存在，跳过"
    else
        local image_file
        if image_file=$(find_image_file "cirros-0.5.2-x86_64-disk.img" "$CIRROS_URL"); then
            log_info "上传 CirrOS 镜像到 OpenStack..."
            openstack image create "cirros" \
                --file "$image_file" \
                --disk-format qcow2 \
                --container-format bare \
                --public \
                --property os_type=linux \
                --property os_distro=cirros
            log_success "CirrOS 镜像创建成功"
        else
            log_error "无法获取 CirrOS 镜像文件"
        fi
    fi
    
    log_info "镜像列表:"
    openstack image list
}

# ============================================
# 创建外部网络
# ============================================
create_external_network() {
    log_section "创建外部网络"
    
    # 创建外部网络
    if openstack network show $EXTERNAL_NETWORK_NAME &>/dev/null; then
        log_warning "外部网络 $EXTERNAL_NETWORK_NAME 已存在，跳过"
    else
        log_info "创建外部网络: $EXTERNAL_NETWORK_NAME"
        openstack network create $EXTERNAL_NETWORK_NAME \
            --external \
            --provider-network-type flat \
            --provider-physical-network $EXTERNAL_PHYSICAL_NETWORK \
            --share
        log_success "外部网络创建成功"
    fi
    
    # 创建外部子网
    if openstack subnet show $EXTERNAL_SUBNET_NAME &>/dev/null; then
        log_warning "外部子网 $EXTERNAL_SUBNET_NAME 已存在，跳过"
    else
        log_info "创建外部子网: $EXTERNAL_SUBNET_NAME"
        openstack subnet create $EXTERNAL_SUBNET_NAME \
            --network $EXTERNAL_NETWORK_NAME \
            --subnet-range $EXTERNAL_SUBNET_CIDR \
            --gateway $EXTERNAL_GATEWAY \
            --allocation-pool start=$EXTERNAL_ALLOCATION_START,end=$EXTERNAL_ALLOCATION_END \
            --no-dhcp
        log_success "外部子网创建成功"
    fi
    
    log_info "外部网络信息:"
    openstack network show $EXTERNAL_NETWORK_NAME
}

# ============================================
# 创建内部网络
# ============================================
create_internal_network() {
    log_section "创建内部网络"
    
    # 创建内部网络
    if openstack network show $INTERNAL_NETWORK_NAME &>/dev/null; then
        log_warning "内部网络 $INTERNAL_NETWORK_NAME 已存在，跳过"
    else
        log_info "创建内部网络: $INTERNAL_NETWORK_NAME"
        openstack network create $INTERNAL_NETWORK_NAME
        log_success "内部网络创建成功"
    fi
    
    # 创建内部子网
    if openstack subnet show $INTERNAL_SUBNET_NAME &>/dev/null; then
        log_warning "内部子网 $INTERNAL_SUBNET_NAME 已存在，跳过"
    else
        log_info "创建内部子网: $INTERNAL_SUBNET_NAME"
        openstack subnet create $INTERNAL_SUBNET_NAME \
            --network $INTERNAL_NETWORK_NAME \
            --subnet-range $INTERNAL_SUBNET_CIDR \
            --gateway $INTERNAL_GATEWAY \
            --dns-nameserver $(echo $INTERNAL_DNS | cut -d',' -f1) \
            --dns-nameserver $(echo $INTERNAL_DNS | cut -d',' -f2)
        log_success "内部子网创建成功"
    fi
    
    log_info "内部网络信息:"
    openstack network show $INTERNAL_NETWORK_NAME
}

# ============================================
# 创建路由器
# ============================================
create_router() {
    log_section "创建路由器"
    
    # 创建路由器
    if openstack router show $ROUTER_NAME &>/dev/null; then
        log_warning "路由器 $ROUTER_NAME 已存在，跳过"
    else
        log_info "创建路由器: $ROUTER_NAME"
        openstack router create $ROUTER_NAME
        log_success "路由器创建成功"
    fi
    
    # 设置外部网关
    log_info "设置路由器外部网关..."
    openstack router set $ROUTER_NAME --external-gateway $EXTERNAL_NETWORK_NAME
    log_success "外部网关设置成功"
    
    # 连接内部子网
    log_info "连接路由器到内部子网..."
    if openstack router show $ROUTER_NAME -f json | grep -q "$INTERNAL_SUBNET_NAME"; then
        log_warning "路由器已连接到内部子网，跳过"
    else
        openstack router add subnet $ROUTER_NAME $INTERNAL_SUBNET_NAME
        log_success "内部子网连接成功"
    fi
    
    log_info "路由器信息:"
    openstack router show $ROUTER_NAME
}

# ============================================
# 创建安全组
# ============================================
create_security_groups() {
    log_section "创建安全组"
    
    # 创建 Web 服务器安全组
    if openstack security group show web-server &>/dev/null; then
        log_warning "安全组 web-server 已存在，跳过"
    else
        log_info "创建安全组: web-server"
        openstack security group create web-server --description "Web Server Security Group"
        
        # 允许 SSH
        openstack security group rule create web-server \
            --ingress --protocol tcp --dst-port 22:22 --remote-ip 0.0.0.0/0
        
        # 允许 HTTP
        openstack security group rule create web-server \
            --ingress --protocol tcp --dst-port 80:80 --remote-ip 0.0.0.0/0
        
        # 允许 HTTPS
        openstack security group rule create web-server \
            --ingress --protocol tcp --dst-port 443:443 --remote-ip 0.0.0.0/0
        
        # 允许 ICMP
        openstack security group rule create web-server \
            --ingress --protocol icmp --remote-ip 0.0.0.0/0
        
        log_success "安全组 web-server 创建成功"
    fi
    
    # 创建数据库服务器安全组
    if openstack security group show db-server &>/dev/null; then
        log_warning "安全组 db-server 已存在，跳过"
    else
        log_info "创建安全组: db-server"
        openstack security group create db-server --description "Database Server Security Group"
        
        # 允许 SSH
        openstack security group rule create db-server \
            --ingress --protocol tcp --dst-port 22:22 --remote-ip 0.0.0.0/0
        
        # 允许 MySQL (只允许内部网络)
        openstack security group rule create db-server \
            --ingress --protocol tcp --dst-port 3306:3306 --remote-ip $INTERNAL_SUBNET_CIDR
        
        # 允许 PostgreSQL (只允许内部网络)
        openstack security group rule create db-server \
            --ingress --protocol tcp --dst-port 5432:5432 --remote-ip $INTERNAL_SUBNET_CIDR
        
        # 允许 ICMP
        openstack security group rule create db-server \
            --ingress --protocol icmp --remote-ip 0.0.0.0/0
        
        log_success "安全组 db-server 创建成功"
    fi
    
    # 创建通用安全组
    if openstack security group show allow-all &>/dev/null; then
        log_warning "安全组 allow-all 已存在，跳过"
    else
        log_info "创建安全组: allow-all"
        openstack security group create allow-all --description "Allow All Traffic (Testing Only)"
        
        # 允许所有 TCP
        openstack security group rule create allow-all \
            --ingress --protocol tcp --dst-port 1:65535 --remote-ip 0.0.0.0/0
        
        # 允许所有 UDP
        openstack security group rule create allow-all \
            --ingress --protocol udp --dst-port 1:65535 --remote-ip 0.0.0.0/0
        
        # 允许 ICMP
        openstack security group rule create allow-all \
            --ingress --protocol icmp --remote-ip 0.0.0.0/0
        
        log_success "安全组 allow-all 创建成功"
    fi
    
    log_info "安全组列表:"
    openstack security group list
}

# ============================================
# 创建密钥对
# ============================================
create_keypairs() {
    log_section "创建密钥对"
    
    # 创建默认密钥对
    if openstack keypair show default-key &>/dev/null; then
        log_warning "密钥对 default-key 已存在，跳过"
    else
        log_info "创建密钥对: default-key"
        openstack keypair create default-key > /root/default-key.pem
        chmod 600 /root/default-key.pem
        log_success "密钥对创建成功，私钥保存在: /root/default-key.pem"
    fi
    
    log_info "密钥对列表:"
    openstack keypair list
}

# ============================================
# 创建示例项目和用户
# ============================================
create_demo_project() {
    log_section "创建示例项目和用户"
    
    # 创建 demo 项目
    if openstack project show demo &>/dev/null; then
        log_warning "项目 demo 已存在，跳过"
    else
        log_info "创建项目: demo"
        openstack project create demo --description "Demo Project"
        log_success "项目 demo 创建成功"
    fi
    
    # 创建 demo 用户
    if openstack user show demo &>/dev/null; then
        log_warning "用户 demo 已存在，跳过"
    else
        log_info "创建用户: demo"
        openstack user create demo \
            --password demo123 \
            --email demo@example.com \
            --description "Demo User"
        log_success "用户 demo 创建成功 (密码: demo123)"
    fi
    
    # 分配角色
    log_info "分配角色..."
    openstack role add --user demo --project demo member || true
    log_success "角色分配成功"
    
    # 创建 demo-openrc 文件
    cat > /root/demo-openrc << EOF
export OS_PROJECT_DOMAIN_NAME=Default
export OS_USER_DOMAIN_NAME=Default
export OS_PROJECT_NAME=demo
export OS_USERNAME=demo
export OS_PASSWORD=demo123
export OS_AUTH_URL=http://$(hostname -I | awk '{print $1}'):5000/v3
export OS_IDENTITY_API_VERSION=3
export OS_IMAGE_API_VERSION=2
EOF
    
    log_success "demo-openrc 文件创建成功: /root/demo-openrc"
}

# ============================================
# 设置配额（已禁用）
# ============================================
# 注意：配额设置已禁用，使用默认配额
# 如需自定义配额，请手动执行：
# openstack quota set demo --instances 20 --cores 40 --ram 102400

# ============================================
# 创建测试虚拟机
# ============================================
create_test_vm() {
    log_section "创建测试虚拟机"
    
    read -p "是否创建测试虚拟机? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "跳过测试虚拟机创建"
        return
    fi
    
    VM_NAME="test-vm-$(date +%s)"
    
    log_info "创建测试虚拟机: $VM_NAME"
    openstack server create \
        --flavor m1.small \
        --image cirros \
        --network $INTERNAL_NETWORK_NAME \
        --security-group web-server \
        --key-name default-key \
        $VM_NAME
    
    log_info "等待虚拟机启动..."
    sleep 10
    
    # 分配浮动 IP
    log_info "创建并分配浮动 IP..."
    FLOATING_IP=$(openstack floating ip create $EXTERNAL_NETWORK_NAME -f value -c floating_ip_address)
    openstack server add floating ip $VM_NAME $FLOATING_IP
    
    log_success "测试虚拟机创建成功"
    log_success "虚拟机名称: $VM_NAME"
    log_success "浮动 IP: $FLOATING_IP"
    log_success "SSH 连接: ssh -i /root/default-key.pem cirros@$FLOATING_IP"
    
    log_info "虚拟机详情:"
    openstack server show $VM_NAME
}

# ============================================
# 显示总结信息
# ============================================
show_summary() {
    log_section "初始化完成"
    
    echo ""
    echo "=========================================="
    echo "OpenStack 环境初始化完成！"
    echo "=========================================="
    echo ""
    echo "📦 创建的资源:"
    echo "  - Flavor: m1.tiny, m1.small, m1.medium, m1.large, m1.xlarge"
    echo "  - 镜像: cirros"
    echo "  - 外部网络: $EXTERNAL_NETWORK_NAME ($EXTERNAL_SUBNET_CIDR)"
    echo "  - 内部网络: $INTERNAL_NETWORK_NAME ($INTERNAL_SUBNET_CIDR)"
    echo "  - 路由器: $ROUTER_NAME"
    echo "  - 安全组: web-server, db-server, allow-all"
    echo "  - 密钥对: default-key"
    echo "  - 项目: demo"
    echo "  - 用户: demo (密码: demo123)"
    echo "  - 配额: 使用默认配额（如需自定义请手动设置）"
    echo ""
    echo "🔑 认证文件:"
    echo "  - 管理员: /root/admin-openrc"
    echo "  - Demo 用户: /root/demo-openrc"
    echo "  - SSH 密钥: /root/default-key.pem"
    echo ""
    echo "🌐 访问地址:"
    echo "  - Horizon: http://$(hostname -I | awk '{print $1}')"
    echo "  - 用户名: admin 或 demo"
    echo "  - 密码: (配置文件中设置的密码)"
    echo ""
    echo "📚 快速开始:"
    echo "  # 使用 admin 用户"
    echo "  source /root/admin-openrc"
    echo "  openstack server list"
    echo ""
    echo "  # 使用 demo 用户"
    echo "  source /root/demo-openrc"
    echo "  openstack server create --flavor m1.small --image cirros --network private my-vm"
    echo ""
    echo "  # 创建虚拟机并分配浮动 IP"
    echo "  openstack server create --flavor m1.small --image cirros --network private --security-group web-server --key-name default-key my-vm"
    echo '  FLOATING_IP=$(openstack floating ip create public -f value -c floating_ip_address)'
    echo '  openstack server add floating ip my-vm $FLOATING_IP'
    echo '  ssh -i /root/default-key.pem cirros@$FLOATING_IP'
    echo ""
    echo "=========================================="
}

# ============================================
# 主函数
# ============================================
main() {
    echo ""
    echo "=========================================="
    echo "OpenStack 环境初始化脚本"
    echo "版本: 1.0"
    echo "=========================================="
    echo ""
    
    # 检查环境
    check_environment
    
    # 创建资源
    create_flavors
    create_images
    create_external_network
    create_internal_network
    create_router
    create_security_groups
    create_keypairs
    create_demo_project
    
    # 可选：创建测试虚拟机
    create_test_vm
    
    # 显示总结
    show_summary
}

# 执行主函数
main "$@"
