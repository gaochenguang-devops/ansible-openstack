#!/bin/bash
#
# OpenStack 完整功能测试脚本
# 测试所有核心服务：Keystone, Glance, Nova, Neutron, Cinder
#
# 使用方法:
#   bash test-openstack-all.sh [options]
#
# 选项:
#   --all              运行所有测试（默认）
#   --keystone         只测试 Keystone
#   --glance           只测试 Glance
#   --nova             只测试 Nova
#   --neutron          只测试 Neutron
#   --cinder           只测试 Cinder
#   --vm               只测试虚拟机创建
#   --horizon          只测试 Horizon
#   --steps 1,2,3      指定测试步骤（1-7）
#   --help             显示帮助信息
#
# 测试步骤编号:
#   1 - Keystone (认证服务)
#   2 - Glance (镜像服务)
#   3 - Nova (计算服务)
#   4 - Neutron (网络服务)
#   5 - Cinder (块存储服务)
#   6 - 虚拟机创建（集成测试）
#   7 - Horizon (Dashboard)
#
# 示例:
#   bash test-openstack-all.sh --steps 1,2,3
#   bash test-openstack-all.sh --keystone --glance
#   bash test-openstack-all.sh --vm
#
# 作者: Ansible OpenStack Deployment
# 版本: 2.0
#

# 注意：不使用 set -e，因为我们需要手动处理错误并继续测试
# set -e

# 解析命令行参数
RUN_ALL=true
RUN_KEYSTONE=false
RUN_GLANCE=false
RUN_NOVA=false
RUN_NEUTRON=false
RUN_CINDER=false
RUN_VM=false
RUN_HORIZON=false

# 显示帮助信息
show_help() {
    head -35 "$0" | grep "^#" | sed 's/^# \?//'
    exit 0
}

# 解析参数
while [[ $# -gt 0 ]]; do
    case $1 in
        --all)
            RUN_ALL=true
            shift
            ;;
        --keystone)
            RUN_ALL=false
            RUN_KEYSTONE=true
            shift
            ;;
        --glance)
            RUN_ALL=false
            RUN_GLANCE=true
            shift
            ;;
        --nova)
            RUN_ALL=false
            RUN_NOVA=true
            shift
            ;;
        --neutron)
            RUN_ALL=false
            RUN_NEUTRON=true
            shift
            ;;
        --cinder)
            RUN_ALL=false
            RUN_CINDER=true
            shift
            ;;
        --vm)
            RUN_ALL=false
            RUN_VM=true
            shift
            ;;
        --horizon)
            RUN_ALL=false
            RUN_HORIZON=true
            shift
            ;;
        --steps)
            RUN_ALL=false
            IFS=',' read -ra STEPS <<< "$2"
            for step in "${STEPS[@]}"; do
                case $step in
                    1) RUN_KEYSTONE=true ;;
                    2) RUN_GLANCE=true ;;
                    3) RUN_NOVA=true ;;
                    4) RUN_NEUTRON=true ;;
                    5) RUN_CINDER=true ;;
                    6) RUN_VM=true ;;
                    7) RUN_HORIZON=true ;;
                    *) echo "错误: 无效的步骤编号 $step"; exit 1 ;;
                esac
            done
            shift 2
            ;;
        --help|-h)
            show_help
            ;;
        *)
            echo "错误: 未知选项 $1"
            echo "使用 --help 查看帮助信息"
            exit 1
            ;;
    esac
done

# 如果没有指定任何测试，运行所有测试
if [ "$RUN_ALL" = true ]; then
    RUN_KEYSTONE=true
    RUN_GLANCE=true
    RUN_NOVA=true
    RUN_NEUTRON=true
    RUN_CINDER=true
    RUN_VM=true
    RUN_HORIZON=true
fi

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 测试结果统计
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
    ((PASSED_TESTS++))
    ((TOTAL_TESTS++))
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    ((FAILED_TESTS++))
    ((TOTAL_TESTS++))
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_section() {
    echo ""
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}"
}

# 检查命令是否成功
check_result() {
    local exit_code=$?
    if [ $exit_code -eq 0 ]; then
        log_success "$1"
        return 0
    else
        log_error "$1"
        return 0  # 返回 0 以避免脚本退出，继续测试
    fi
}

# 清理函数
cleanup() {
    # 检查是否有资源需要清理
    local has_resources=false
    
    # 检查是否有测试资源（使用 UUID 变量）
    if [ -n "$TEST_VM_ID" ] || [ -n "$TEST_ROUTER_ID" ] || [ -n "$TEST_NETWORK_ID" ] || [ -n "$TEST_SECGROUP_ID" ]; then
        has_resources=true
    fi
    
    # 也检查通用资源
    if openstack volume show test-volume  || \
       openstack image show cirros  || \
       openstack flavor show m1.tiny ; then
        has_resources=true
    fi
    
    # 只有在有资源时才显示清理信息
    if [ "$has_resources" = true ]; then
        log_section "清理测试资源"
        
        # 删除测试虚拟机（使用 UUID）
        if [ -n "$TEST_VM_ID" ]; then
            log_info "删除测试虚拟机（ID: ${TEST_VM_ID}）..."
            openstack server delete ${TEST_VM_ID} --wait || true
        fi
        
        # 删除测试卷
        if openstack volume show test-volume ; then
            log_info "删除测试卷..."
            openstack volume delete test-volume || true
            sleep 5
        fi
        
        # 删除 CirrOS 镜像
        if openstack image show cirros ; then
            log_info "删除 CirrOS 镜像..."
            openstack image delete cirros || true
        fi
        
        # 删除 Flavor
        if openstack flavor show m1.tiny ; then
            log_info "删除 m1.tiny Flavor..."
            openstack flavor delete m1.tiny || true
        fi
        
        # 删除测试网络资源（使用 UUID）
        if [ -n "$TEST_ROUTER_ID" ]; then
            log_info "删除测试路由器（ID: ${TEST_ROUTER_ID}）..."
            if [ -n "$TEST_SUBNET_ID" ]; then
                openstack router remove subnet ${TEST_ROUTER_ID} ${TEST_SUBNET_ID} || true
            fi
            openstack router unset --external-gateway ${TEST_ROUTER_ID} || true
            openstack router delete ${TEST_ROUTER_ID} || true
        fi
        
        if [ -n "$TEST_NETWORK_ID" ]; then
            log_info "删除测试网络（ID: ${TEST_NETWORK_ID}）..."
            if [ -n "$TEST_SUBNET_ID" ]; then
                openstack subnet delete ${TEST_SUBNET_ID} || true
            fi
            openstack network delete ${TEST_NETWORK_ID} || true
        fi
        
        # 删除测试安全组（使用名称）
        if [ -n "$TEST_SECGROUP_ID" ]; then
            log_info "删除测试安全组（${TEST_SECGROUP_ID}）..."
            openstack security group delete ${TEST_SECGROUP_ID} || true
        fi
        
        log_success "清理完成"
    fi
}

# 捕获退出信号，执行清理
trap cleanup EXIT

# 检查环境
log_section "检查测试环境"

if [ ! -f /root/admin-openrc ]; then
    log_error "找不到 /root/admin-openrc 文件"
    exit 1
fi

log_info "加载 OpenStack 认证信息..."
source /root/admin-openrc
check_result "加载认证信息"

log_info "检查 OpenStack CLI 是否可用..."
openstack --version 
check_result "OpenStack CLI 可用"

# ============================================
# 1. Keystone 认证服务测试
# ============================================
if [ "$RUN_KEYSTONE" = true ]; then
log_section "1. 测试 Keystone (认证服务)"

log_info "获取认证 Token..."
TOKEN=$(openstack token issue -f value -c id 2>/dev/null)
if [ -n "$TOKEN" ]; then
    log_success "获取 Token 成功"
else
    log_error "获取 Token 失败"
fi

log_info "列出用户..."
openstack user list 
check_result "列出用户"

log_info "列出项目..."
openstack project list 
check_result "列出项目"

log_info "列出服务..."
openstack service list 
check_result "列出服务"

log_info "列出端点..."
openstack endpoint list 
check_result "列出端点"
fi  # End of Keystone test

# ============================================
# 2. Glance 镜像服务测试
# ============================================
if [ "$RUN_GLANCE" = true ]; then
log_section "2. 测试 Glance (镜像服务)"

log_info "列出镜像..."
openstack image list 
check_result "列出镜像"

# 上传 CirrOS 镜像（如果不存在）
log_info "检查并上传 CirrOS 镜像..."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CIRROS_IMAGE="$SCRIPT_DIR/cirros-0.5.2-x86_64-disk.img"

if ! openstack image show cirros ; then
    if [ -f "$CIRROS_IMAGE" ]; then
        log_info "上传 CirrOS 镜像..."
        openstack image create \
            --file "$CIRROS_IMAGE" \
            --disk-format qcow2 \
            --container-format bare \
            --public \
            cirros 
        check_result "上传 CirrOS 镜像"
        
        # 等待镜像变为 active
        log_info "等待镜像变为 active..."
        for i in {1..30}; do
            IMAGE_STATUS=$(openstack image show cirros -f value -c status 2>/dev/null)
            if [ "$IMAGE_STATUS" == "active" ]; then
                log_success "镜像已激活"
                break
            fi
            if [ $i -eq 30 ]; then
                log_error "镜像激活超时"
            fi
            sleep 2
        done
    else
        log_error "找不到 CirrOS 镜像文件: $CIRROS_IMAGE"
    fi
else
    log_success "CirrOS 镜像已存在"
fi

log_info "查看镜像详情..."
openstack image show cirros 
check_result "查看镜像详情"

log_info "列出镜像（验证创建）..."
IMAGE_COUNT=$(openstack image list -f value | wc -l)
if [ $IMAGE_COUNT -gt 0 ]; then
    log_success "镜像列表非空（共 $IMAGE_COUNT 个镜像）"
else
    log_error "镜像列表为空"
fi
fi  # End of Glance test

# ============================================
# 3. Nova 计算服务测试
# ============================================
if [ "$RUN_NOVA" = true ]; then
log_section "3. 测试 Nova (计算服务)"

log_info "列出计算服务..."
openstack compute service list 
check_result "列出计算服务"

log_info "检查计算节点状态..."
COMPUTE_UP=$(openstack compute service list -f value | grep nova-compute | grep up | wc -l)
if [ $COMPUTE_UP -gt 0 ]; then
    log_success "计算节点正常（$COMPUTE_UP 个节点 UP）"
else
    log_error "没有可用的计算节点"
fi

log_info "列出可用域..."
openstack availability zone list 
check_result "列出可用域"

log_info "列出 Flavor..."
openstack flavor list 
check_result "列出 Flavor"

log_info "列出虚拟机..."
openstack server list 
check_result "列出虚拟机"
fi  # End of Nova test

# ============================================
# 4. Neutron 网络服务测试
# ============================================
if [ "$RUN_NEUTRON" = true ]; then
log_section "4. 测试 Neutron (网络服务)"

log_info "列出网络代理..."
openstack network agent list 
check_result "列出网络代理"

log_info "检查网络代理状态..."
# 使用表格格式，统计 State 列为 UP 的行数（排除表头）
AGENT_UP=$(openstack network agent list | grep -c "| UP ")
AGENT_TOTAL=$(openstack network agent list -f value | wc -l)
if [ $AGENT_UP -eq $AGENT_TOTAL ]; then
    log_success "所有网络代理正常（$AGENT_UP/$AGENT_TOTAL UP）"
else
    log_warning "部分网络代理异常（$AGENT_UP/$AGENT_TOTAL UP）"
fi

log_info "列出网络..."
openstack network list 
check_result "列出网络"

# 生成唯一的测试资源名称（使用时间戳）
TEST_SUFFIX=$(date +%s)
TEST_NETWORK="test-network-${TEST_SUFFIX}"
TEST_SUBNET="test-subnet-${TEST_SUFFIX}"
TEST_ROUTER="test-router-${TEST_SUFFIX}"
TEST_SECGROUP="test-secgroup-${TEST_SUFFIX}"

log_info "创建测试网络（${TEST_NETWORK}）..."
NETWORK_OUTPUT=$(openstack network create ${TEST_NETWORK} -f json 2>/dev/null)
if [ $? -eq 0 ]; then
    TEST_NETWORK_ID=$(echo "$NETWORK_OUTPUT" | grep -o '"id": "[^"]*"' | head -1 | cut -d'"' -f4)
    log_success "创建测试网络（ID: ${TEST_NETWORK_ID}）"
else
    log_error "创建测试网络失败"
    TEST_NETWORK_ID=""
fi

if [ -n "$TEST_NETWORK_ID" ]; then
    log_info "创建测试子网（${TEST_SUBNET}）..."
    SUBNET_OUTPUT=$(openstack subnet create \
        --network ${TEST_NETWORK_ID} \
        --subnet-range 192.168.100.0/24 \
        --gateway 192.168.100.1 \
        --dns-nameserver 8.8.8.8 \
        ${TEST_SUBNET} -f json 2>/dev/null)
    if [ $? -eq 0 ]; then
        TEST_SUBNET_ID=$(echo "$SUBNET_OUTPUT" | grep -o '"id": "[^"]*"' | head -1 | cut -d'"' -f4)
        log_success "创建测试子网（ID: ${TEST_SUBNET_ID}）"
    else
        log_error "创建测试子网失败"
        TEST_SUBNET_ID=""
    fi
fi

log_info "列出子网..."
openstack subnet list 
check_result "列出子网"

log_info "创建测试路由器（${TEST_ROUTER}）..."
ROUTER_OUTPUT=$(openstack router create ${TEST_ROUTER} -f json 2>/dev/null)
if [ $? -eq 0 ]; then
    TEST_ROUTER_ID=$(echo "$ROUTER_OUTPUT" | grep -o '"id": "[^"]*"' | head -1 | cut -d'"' -f4)
    log_success "创建测试路由器（ID: ${TEST_ROUTER_ID}）"
else
    log_error "创建测试路由器失败"
    TEST_ROUTER_ID=""
fi

if [ -n "$TEST_ROUTER_ID" ] && [ -n "$TEST_SUBNET_ID" ]; then
    log_info "连接路由器到子网..."
    openstack router add subnet ${TEST_ROUTER_ID} ${TEST_SUBNET_ID} 
    check_result "连接路由器到子网"
fi

log_info "列出路由器..."
openstack router list 
check_result "列出路由器"

log_info "创建测试安全组（${TEST_SECGROUP}）..."
if openstack security group create ${TEST_SECGROUP} --description "Test Security Group" &>/dev/null; then
    log_success "创建测试安全组（${TEST_SECGROUP}）"
    TEST_SECGROUP_ID="${TEST_SECGROUP}"  # 使用名称而不是 ID
    
    # 添加安全组规则（入站）
    log_info "添加安全组规则（允许 ICMP）..."
    openstack security group rule create \
        --ingress \
        --protocol icmp \
        --remote-ip 0.0.0.0/0 \
        ${TEST_SECGROUP} &>/dev/null
    check_result "添加 ICMP 规则"

    log_info "添加安全组规则（允许 SSH）..."
    openstack security group rule create \
        --ingress \
        --protocol tcp \
        --dst-port 22:22 \
        --remote-ip 0.0.0.0/0 \
        ${TEST_SECGROUP} &>/dev/null
    check_result "添加 SSH 规则"
    
    # 注意：不需要添加出站规则，OpenStack 创建安全组时会自动添加默认的出站规则（允许所有）
else
    log_error "创建测试安全组失败"
    TEST_SECGROUP_ID=""
fi

log_info "列出安全组..."
openstack security group list 
check_result "列出安全组"
fi  # End of Neutron test

# ============================================
# 5. Cinder 块存储服务测试
# ============================================
if [ "$RUN_CINDER" = true ]; then
log_section "5. 测试 Cinder (块存储服务)"

log_info "列出存储服务..."
openstack volume service list 
check_result "列出存储服务"

log_info "检查存储服务状态..."
VOLUME_UP=$(openstack volume service list -f value | grep up | wc -l)
if [ $VOLUME_UP -gt 0 ]; then
    log_success "存储服务正常（$VOLUME_UP 个服务 UP）"
else
    log_error "没有可用的存储服务"
fi

log_info "列出卷..."
openstack volume list 
check_result "列出卷"

log_info "创建测试卷（1GB）..."
openstack volume create \
    --size 1 \
    test-volume 
check_result "创建测试卷"

log_info "等待卷创建完成..."
for i in {1..30}; do
    STATUS=$(openstack volume show test-volume -f value -c status 2>/dev/null)
    if [ "$STATUS" == "available" ]; then
        log_success "卷创建完成（状态: available）"
        break
    fi
    if [ $i -eq 30 ]; then
        log_error "卷创建超时（状态: $STATUS）"
    fi
    sleep 2
done

log_info "查看卷详情..."
openstack volume show test-volume 
check_result "查看卷详情"
fi  # End of Cinder test

# ============================================
# 6. 虚拟机创建测试（集成测试）
# ============================================
if [ "$RUN_VM" = true ]; then
log_section "6. 测试虚拟机创建（集成测试）"

# 6.1 创建 Flavor（如果不存在）
log_info "检查并创建 Flavor..."
if ! openstack flavor show m1.tiny ; then
    log_info "创建 m1.tiny Flavor..."
    openstack flavor create \
        --ram 512 \
        --disk 1 \
        --vcpus 1 \
        m1.tiny 
    check_result "创建 m1.tiny Flavor"
else
    log_success "m1.tiny Flavor 已存在"
fi

# 6.2 检查并上传 CirrOS 镜像
log_info "检查并上传 CirrOS 镜像..."
if ! openstack image show cirros ; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    CIRROS_IMAGE="$SCRIPT_DIR/cirros-0.5.2-x86_64-disk.img"
    
    if [ -f "$CIRROS_IMAGE" ]; then
        log_info "上传 CirrOS 镜像..."
        openstack image create \
            --file "$CIRROS_IMAGE" \
            --disk-format qcow2 \
            --container-format bare \
            --public \
            cirros 
        check_result "上传 CirrOS 镜像"
        
        # 等待镜像变为 active
        log_info "等待镜像变为 active..."
        for i in {1..30}; do
            IMAGE_STATUS=$(openstack image show cirros -f value -c status 2>/dev/null)
            if [ "$IMAGE_STATUS" == "active" ]; then
                log_success "镜像已激活"
                break
            fi
            if [ $i -eq 30 ]; then
                log_error "镜像激活超时"
                SKIP_VM_TEST=true
            fi
            sleep 2
        done
    else
        log_error "找不到 CirrOS 镜像文件: $CIRROS_IMAGE"
        SKIP_VM_TEST=true
    fi
else
    log_success "CirrOS 镜像已存在"
fi

# 6.3 创建测试网络（如果不存在）
if [ -z "$TEST_NETWORK_ID" ]; then
    log_info "创建测试网络资源..."
    
    # 生成唯一的测试资源名称
    TEST_SUFFIX=$(date +%s)
    TEST_NETWORK="test-network-${TEST_SUFFIX}"
    TEST_SUBNET="test-subnet-${TEST_SUFFIX}"
    TEST_ROUTER="test-router-${TEST_SUFFIX}"
    TEST_SECGROUP="test-secgroup-${TEST_SUFFIX}"
    
    # 创建网络
    log_info "创建测试网络（${TEST_NETWORK}）..."
    NETWORK_OUTPUT=$(openstack network create ${TEST_NETWORK} -f json 2>/dev/null)
    if [ $? -eq 0 ] && [ -n "$NETWORK_OUTPUT" ]; then
        # 使用 Python 解析 JSON
        TEST_NETWORK_ID=$(echo "$NETWORK_OUTPUT" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data.get('id', ''))" 2>/dev/null)
        
        # 备用方法
        if [ -z "$TEST_NETWORK_ID" ]; then
            TEST_NETWORK_ID=$(echo "$NETWORK_OUTPUT" | grep -oP '"id":\s*"\K[^"]+' | head -1)
        fi
        
        if [ -n "$TEST_NETWORK_ID" ]; then
            log_success "创建测试网络（ID: ${TEST_NETWORK_ID}）"
        else
            log_error "无法获取网络 ID"
            SKIP_VM_TEST=true
        fi
    else
        log_error "创建测试网络失败"
        SKIP_VM_TEST=true
    fi
    
    # 创建子网
    if [ -n "$TEST_NETWORK_ID" ]; then
        log_info "创建测试子网（${TEST_SUBNET}）..."
        SUBNET_OUTPUT=$(openstack subnet create \
            --network ${TEST_NETWORK_ID} \
            --subnet-range 192.168.100.0/24 \
            --gateway 192.168.100.1 \
            --dns-nameserver 8.8.8.8 \
            ${TEST_SUBNET} -f json 2>/dev/null)
        if [ $? -eq 0 ] && [ -n "$SUBNET_OUTPUT" ]; then
            # 使用 Python 解析 JSON
            TEST_SUBNET_ID=$(echo "$SUBNET_OUTPUT" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data.get('id', ''))" 2>/dev/null)
            
            # 备用方法
            if [ -z "$TEST_SUBNET_ID" ]; then
                TEST_SUBNET_ID=$(echo "$SUBNET_OUTPUT" | grep -oP '"id":\s*"\K[^"]+' | head -1)
            fi
            
            if [ -n "$TEST_SUBNET_ID" ]; then
                log_success "创建测试子网（ID: ${TEST_SUBNET_ID}）"
            else
                log_error "无法获取子网 ID"
                SKIP_VM_TEST=true
            fi
        else
            log_error "创建测试子网失败"
            SKIP_VM_TEST=true
        fi
    fi
    
    # 创建路由器
    log_info "创建测试路由器（${TEST_ROUTER}）..."
    ROUTER_OUTPUT=$(openstack router create ${TEST_ROUTER} -f json 2>/dev/null)
    if [ $? -eq 0 ] && [ -n "$ROUTER_OUTPUT" ]; then
        # 使用 Python 解析 JSON
        TEST_ROUTER_ID=$(echo "$ROUTER_OUTPUT" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data.get('id', ''))" 2>/dev/null)
        
        # 备用方法
        if [ -z "$TEST_ROUTER_ID" ]; then
            TEST_ROUTER_ID=$(echo "$ROUTER_OUTPUT" | grep -oP '"id":\s*"\K[^"]+' | head -1)
        fi
        
        if [ -n "$TEST_ROUTER_ID" ]; then
            log_success "创建测试路由器（ID: ${TEST_ROUTER_ID}）"
            
            # 连接路由器到子网
            if [ -n "$TEST_SUBNET_ID" ]; then
                log_info "连接路由器到子网..."
                openstack router add subnet ${TEST_ROUTER_ID} ${TEST_SUBNET_ID} 
                check_result "连接路由器到子网"
            fi
        else
            log_error "无法获取路由器 ID"
        fi
    else
        log_error "创建测试路由器失败"
    fi
fi

# 6.4 创建测试安全组（如果不存在）
if [ -z "$TEST_SECGROUP_ID" ]; then
    log_info "创建测试安全组（${TEST_SECGROUP}）..."
    if openstack security group create ${TEST_SECGROUP} --description "Test Security Group" ; then
        log_success "创建测试安全组（${TEST_SECGROUP}）"
        TEST_SECGROUP_ID="${TEST_SECGROUP}"  # 使用名称而不是 ID
        
        # 添加安全组规则（入站）
        log_info "添加安全组规则（允许 ICMP）..."
        openstack security group rule create \
            --ingress \
            --protocol icmp \
            --remote-ip 0.0.0.0/0 \
            ${TEST_SECGROUP} &>/dev/null
        check_result "添加 ICMP 规则"

        log_info "添加安全组规则（允许 SSH）..."
        openstack security group rule create \
            --ingress \
            --protocol tcp \
            --dst-port 22:22 \
            --remote-ip 0.0.0.0/0 \
            ${TEST_SECGROUP} &>/dev/null
        check_result "添加 SSH 规则"
        
        # 注意：不需要添加出站规则，OpenStack 创建安全组时会自动添加默认的出站规则（允许所有）
    else
        log_error "创建测试安全组失败"
        SKIP_VM_TEST=true
    fi
fi

# 6.5 创建虚拟机（使用 UUID）
if [ "$SKIP_VM_TEST" != "true" ] && [ -n "$TEST_NETWORK_ID" ] && [ -n "$TEST_SECGROUP_ID" ]; then
    # 生成唯一的虚拟机名称
    if [ -z "$TEST_SUFFIX" ]; then
        TEST_SUFFIX=$(date +%s)
    fi
    TEST_VM="test-vm-${TEST_SUFFIX}"
    
    log_info "创建测试虚拟机（${TEST_VM}）..."
    log_info "  Flavor: m1.tiny"
    log_info "  镜像: cirros"
    log_info "  网络: ${TEST_NETWORK_ID}"
    log_info "  安全组: ${TEST_SECGROUP_ID}"
    
    # 先检查资源是否可用
    if ! openstack flavor show m1.tiny ; then
        log_error "Flavor m1.tiny 不存在"
        SKIP_VM_TEST=true
    elif ! openstack image show cirros ; then
        log_error "镜像 cirros 不存在"
        SKIP_VM_TEST=true
    elif ! openstack network show ${TEST_NETWORK_ID} ; then
        log_error "网络 ${TEST_NETWORK_ID} 不存在"
        SKIP_VM_TEST=true
    elif ! openstack security group show ${TEST_SECGROUP_ID} ; then
        log_error "安全组 ${TEST_SECGROUP_ID} 不存在"
        SKIP_VM_TEST=true
    fi
    
    if [ "$SKIP_VM_TEST" != "true" ]; then
        # 捕获错误输出
        VM_OUTPUT=$(openstack server create \
            --flavor m1.tiny \
            --image cirros \
            --network ${TEST_NETWORK_ID} \
            --security-group ${TEST_SECGROUP_ID} \
            ${TEST_VM} -f json 2>&1)
        
        if [ $? -eq 0 ] && echo "$VM_OUTPUT" | grep -q '"id"'; then
            TEST_VM_ID=$(echo "$VM_OUTPUT" | grep -o '"id": "[^"]*"' | head -1 | cut -d'"' -f4)
            log_success "创建测试虚拟机（ID: ${TEST_VM_ID}）"
        else
            log_error "创建测试虚拟机失败"
            log_info "错误信息:"
            echo "$VM_OUTPUT" | head -10
            TEST_VM_ID=""
        fi
    fi
    
    if [ -n "$TEST_VM_ID" ]; then
        log_info "等待虚拟机启动..."
        for i in {1..60}; do
            STATUS=$(openstack server show ${TEST_VM_ID} -f value -c status 2>/dev/null)
            if [ "$STATUS" == "ACTIVE" ]; then
                log_success "虚拟机启动成功（状态: ACTIVE）"
                break
            elif [ "$STATUS" == "ERROR" ]; then
                log_error "虚拟机启动失败（状态: ERROR）"
                log_info "虚拟机详情:"
                openstack server show ${TEST_VM_ID}
                break
            fi
            if [ $i -eq 60 ]; then
                log_error "虚拟机启动超时（状态: $STATUS）"
            fi
            sleep 2
        done
        
        log_info "查看虚拟机详情..."
        openstack server show ${TEST_VM_ID} 
        check_result "查看虚拟机详情"
        
        log_info "列出虚拟机（验证创建）..."
        SERVER_COUNT=$(openstack server list -f value | wc -l)
        if [ $SERVER_COUNT -gt 0 ]; then
            log_success "虚拟机列表非空（共 $SERVER_COUNT 个虚拟机）"
        else
            log_error "虚拟机列表为空"
        fi
    fi
elif [ "$SKIP_VM_TEST" != "true" ]; then
    log_warning "网络或安全组未创建成功，跳过虚拟机创建测试"
fi
fi  # End of VM test

# ============================================
# 7. Horizon Dashboard 测试
# ============================================
if [ "$RUN_HORIZON" = true ]; then
log_section "7. 测试 Horizon (Dashboard)"

# 获取 Horizon 地址
if [ -n "$OS_AUTH_URL" ]; then
    HORIZON_URL=$(echo $OS_AUTH_URL | sed 's|:5000/v3|/dashboard|')
    log_info "Horizon 地址: $HORIZON_URL"
    
    log_info "测试 Horizon 可访问性..."
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" $HORIZON_URL)
    if [ "$HTTP_CODE" == "200" ] || [ "$HTTP_CODE" == "302" ]; then
        log_success "Horizon 可访问（HTTP $HTTP_CODE）"
    else
        log_error "Horizon 不可访问（HTTP $HTTP_CODE）"
    fi
else
    log_warning "无法确定 Horizon 地址，跳过测试"
fi
fi  # End of Horizon test


# ============================================
# 测试结果汇总
# ============================================
log_section "测试结果汇总"

echo ""
echo -e "${BLUE}总测试数:${NC} $TOTAL_TESTS"
echo -e "${GREEN}通过:${NC} $PASSED_TESTS"
echo -e "${RED}失败:${NC} $FAILED_TESTS"
echo ""

if [ $FAILED_TESTS -eq 0 ]; then
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}所有测试通过！OpenStack 部署成功！${NC}"
    echo -e "${GREEN}========================================${NC}"
    exit 0
else
    echo -e "${RED}========================================${NC}"
    echo -e "${RED}部分测试失败，请检查日志${NC}"
    echo -e "${RED}========================================${NC}"
    exit 1
fi
