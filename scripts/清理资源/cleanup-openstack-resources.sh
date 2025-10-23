#!/bin/bash
#
# OpenStack 资源清理脚本
# 清理所有测试资源：云主机、卷、镜像、网络、路由器、安全组等
#
# 使用方法:
#   bash cleanup-openstack-resources.sh [--all|--test-only]
#
# 选项:
#   --all        清理所有资源（包括非测试资源）
#   --test-only  只清理测试资源（默认）
#
# 作者: Ansible OpenStack Deployment
# 版本: 1.0
#

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 清理模式
CLEANUP_MODE="test-only"
if [ "$1" == "--all" ]; then
    CLEANUP_MODE="all"
fi

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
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

# 检查环境
log_section "检查环境"

if [ ! -f /root/admin-openrc ]; then
    log_error "找不到 /root/admin-openrc 文件"
    exit 1
fi

log_info "加载 OpenStack 认证信息..."
source /root/admin-openrc

if [ "$CLEANUP_MODE" == "all" ]; then
    log_warning "清理模式: 所有资源"
    log_warning "这将删除所有 OpenStack 资源！"
    echo -n "确认继续？(yes/no): "
    read CONFIRM
    if [ "$CONFIRM" != "yes" ]; then
        log_info "取消清理"
        exit 0
    fi
else
    log_info "清理模式: 仅测试资源"
fi

# 统计
TOTAL_DELETED=0

# ============================================
# 1. 清理云主机
# ============================================
log_section "1. 清理云主机"

if [ "$CLEANUP_MODE" == "all" ]; then
    # 清理所有云主机
    VM_LIST=$(openstack server list -f value -c ID 2>/dev/null)
else
    # 只清理测试云主机（名称包含 test）
    VM_LIST=$(openstack server list -f value -c ID -c Name 2>/dev/null | grep -i test | awk '{print $1}')
fi

if [ -n "$VM_LIST" ]; then
    VM_COUNT=$(echo "$VM_LIST" | wc -l)
    log_info "找到 $VM_COUNT 个云主机需要删除"
    
    for VM_ID in $VM_LIST; do
        VM_NAME=$(openstack server show $VM_ID -f value -c name 2>/dev/null)
        log_info "删除云主机: $VM_NAME ($VM_ID)"
        openstack server delete $VM_ID --wait 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $VM_NAME"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $VM_NAME"
        fi
    done
else
    log_info "没有云主机需要删除"
fi

# 等待云主机完全删除
sleep 5

# ============================================
# 2. 清理浮动 IP
# ============================================
log_section "2. 清理浮动 IP"

FLOATING_IP_LIST=$(openstack floating ip list -f value -c ID 2>/dev/null)

if [ -n "$FLOATING_IP_LIST" ]; then
    FIP_COUNT=$(echo "$FLOATING_IP_LIST" | wc -l)
    log_info "找到 $FIP_COUNT 个浮动 IP 需要删除"
    
    for FIP_ID in $FLOATING_IP_LIST; do
        FIP_ADDR=$(openstack floating ip show $FIP_ID -f value -c floating_ip_address 2>/dev/null)
        log_info "删除浮动 IP: $FIP_ADDR ($FIP_ID)"
        openstack floating ip delete $FIP_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $FIP_ADDR"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $FIP_ADDR"
        fi
    done
else
    log_info "没有浮动 IP 需要删除"
fi

# ============================================
# 3. 清理卷
# ============================================
log_section "3. 清理卷"

if [ "$CLEANUP_MODE" == "all" ]; then
    # 清理所有卷
    VOLUME_LIST=$(openstack volume list -f value -c ID 2>/dev/null)
else
    # 只清理测试卷（名称包含 test）
    VOLUME_LIST=$(openstack volume list -f value -c ID -c Name 2>/dev/null | grep -i test | awk '{print $1}')
fi

if [ -n "$VOLUME_LIST" ]; then
    VOL_COUNT=$(echo "$VOLUME_LIST" | wc -l)
    log_info "找到 $VOL_COUNT 个卷需要删除"
    
    for VOL_ID in $VOLUME_LIST; do
        VOL_NAME=$(openstack volume show $VOL_ID -f value -c name 2>/dev/null)
        VOL_STATUS=$(openstack volume show $VOL_ID -f value -c status 2>/dev/null)
        
        # 如果卷正在使用，先尝试卸载
        if [ "$VOL_STATUS" == "in-use" ]; then
            log_warning "卷 $VOL_NAME 正在使用中，尝试强制删除"
            openstack volume set --state available $VOL_ID 2>/dev/null
            sleep 2
        fi
        
        log_info "删除卷: $VOL_NAME ($VOL_ID)"
        openstack volume delete $VOL_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $VOL_NAME"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $VOL_NAME"
        fi
    done
    
    # 等待卷删除完成
    sleep 5
else
    log_info "没有卷需要删除"
fi

# ============================================
# 4. 清理路由器
# ============================================
log_section "4. 清理路由器"

if [ "$CLEANUP_MODE" == "all" ]; then
    # 清理所有路由器
    ROUTER_LIST=$(openstack router list -f value -c ID 2>/dev/null)
else
    # 只清理测试路由器（名称包含 test）
    ROUTER_LIST=$(openstack router list -f value -c ID -c Name 2>/dev/null | grep -i test | awk '{print $1}')
fi

if [ -n "$ROUTER_LIST" ]; then
    ROUTER_COUNT=$(echo "$ROUTER_LIST" | wc -l)
    log_info "找到 $ROUTER_COUNT 个路由器需要删除"
    
    for ROUTER_ID in $ROUTER_LIST; do
        ROUTER_NAME=$(openstack router show $ROUTER_ID -f value -c name 2>/dev/null)
        log_info "处理路由器: $ROUTER_NAME ($ROUTER_ID)"
        
        # 移除所有子网接口
        # 使用 neutron CLI 获取路由器的所有端口（最可靠的方法）
        PORT_LIST=$(openstack port list --router $ROUTER_ID -f value -c ID -c device_owner 2>/dev/null | grep "network:router_interface" | awk '{print $1}')
        
        if [ -n "$PORT_LIST" ]; then
            for PORT_ID in $PORT_LIST; do
                # 从端口获取子网 ID
                SUBNET_ID=$(openstack port show $PORT_ID -f json 2>/dev/null | grep -oP '"subnet_id":\s*"\K[^"]+' | head -1)
                
                if [ -n "$SUBNET_ID" ]; then
                    log_info "  移除子网接口: $SUBNET_ID (端口: $PORT_ID)"
                    openstack router remove subnet $ROUTER_ID $SUBNET_ID 2>/dev/null
                    if [ $? -eq 0 ]; then
                        log_success "  已移除子网接口: $SUBNET_ID"
                    else
                        # 如果移除失败，尝试直接删除端口
                        log_warning "  移除子网接口失败，尝试直接删除端口"
                        openstack port delete $PORT_ID 2>/dev/null || true
                    fi
                fi
            done
        fi
        
        # 移除外部网关
        log_info "  移除外部网关"
        openstack router unset --external-gateway $ROUTER_ID 2>/dev/null || true
        
        # 删除路由器
        log_info "  删除路由器: $ROUTER_NAME"
        openstack router delete $ROUTER_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $ROUTER_NAME"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $ROUTER_NAME"
        fi
    done
else
    log_info "没有路由器需要删除"
fi

# ============================================
# 5. 清理端口
# ============================================
log_section "5. 清理孤立端口"

# 清理没有设备的端口
ORPHAN_PORTS=$(openstack port list --device-owner="" -f value -c ID 2>/dev/null)

if [ -n "$ORPHAN_PORTS" ]; then
    PORT_COUNT=$(echo "$ORPHAN_PORTS" | wc -l)
    log_info "找到 $PORT_COUNT 个孤立端口需要删除"
    
    for PORT_ID in $ORPHAN_PORTS; do
        log_info "删除端口: $PORT_ID"
        openstack port delete $PORT_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除端口: $PORT_ID"
            ((TOTAL_DELETED++))
        fi
    done
else
    log_info "没有孤立端口需要删除"
fi

# ============================================
# 6. 清理网络和子网
# ============================================
log_section "6. 清理网络和子网"

if [ "$CLEANUP_MODE" == "all" ]; then
    # 清理所有非外部网络
    NETWORK_LIST=$(openstack network list --internal -f value -c ID 2>/dev/null)
else
    # 只清理测试网络（名称包含 test）
    NETWORK_LIST=$(openstack network list -f value -c ID -c Name 2>/dev/null | grep -i test | awk '{print $1}')
fi

if [ -n "$NETWORK_LIST" ]; then
    NET_COUNT=$(echo "$NETWORK_LIST" | wc -l)
    log_info "找到 $NET_COUNT 个网络需要删除"
    
    for NET_ID in $NETWORK_LIST; do
        NET_NAME=$(openstack network show $NET_ID -f value -c name 2>/dev/null)
        log_info "处理网络: $NET_NAME ($NET_ID)"
        
        # 删除该网络的所有子网
        SUBNET_LIST=$(openstack subnet list --network $NET_ID -f value -c ID 2>/dev/null)
        for SUBNET_ID in $SUBNET_LIST; do
            SUBNET_NAME=$(openstack subnet show $SUBNET_ID -f value -c name 2>/dev/null)
            log_info "  删除子网: $SUBNET_NAME ($SUBNET_ID)"
            openstack subnet delete $SUBNET_ID 2>/dev/null
            if [ $? -eq 0 ]; then
                log_success "  已删除子网: $SUBNET_NAME"
                ((TOTAL_DELETED++))
            fi
        done
        
        # 删除网络
        log_info "  删除网络: $NET_NAME"
        openstack network delete $NET_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $NET_NAME"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $NET_NAME"
        fi
    done
else
    log_info "没有网络需要删除"
fi

# ============================================
# 7. 清理安全组
# ============================================
log_section "7. 清理安全组"

if [ "$CLEANUP_MODE" == "all" ]; then
    # 清理所有非默认安全组
    SECGROUP_LIST=$(openstack security group list -f value -c ID -c Name 2>/dev/null | grep -v "default" | awk '{print $1}')
else
    # 只清理测试安全组（名称包含 test）
    SECGROUP_LIST=$(openstack security group list -f value -c ID -c Name 2>/dev/null | grep -i test | awk '{print $1}')
fi

if [ -n "$SECGROUP_LIST" ]; then
    SG_COUNT=$(echo "$SECGROUP_LIST" | wc -l)
    log_info "找到 $SG_COUNT 个安全组需要删除"
    
    for SG_ID in $SECGROUP_LIST; do
        SG_NAME=$(openstack security group show $SG_ID -f value -c name 2>/dev/null)
        log_info "删除安全组: $SG_NAME ($SG_ID)"
        openstack security group delete $SG_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $SG_NAME"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $SG_NAME"
        fi
    done
else
    log_info "没有安全组需要删除"
fi

# ============================================
# 8. 清理镜像
# ============================================
log_section "8. 清理镜像"

if [ "$CLEANUP_MODE" == "all" ]; then
    # 清理所有镜像
    IMAGE_LIST=$(openstack image list -f value -c ID 2>/dev/null)
else
    # 只清理测试镜像（cirros 或名称包含 test）
    IMAGE_LIST=$(openstack image list -f value -c ID -c Name 2>/dev/null | grep -iE "test|cirros" | awk '{print $1}')
fi

if [ -n "$IMAGE_LIST" ]; then
    IMG_COUNT=$(echo "$IMAGE_LIST" | wc -l)
    log_info "找到 $IMG_COUNT 个镜像需要删除"
    
    for IMG_ID in $IMAGE_LIST; do
        IMG_NAME=$(openstack image show $IMG_ID -f value -c name 2>/dev/null)
        log_info "删除镜像: $IMG_NAME ($IMG_ID)"
        openstack image delete $IMG_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $IMG_NAME"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $IMG_NAME"
        fi
    done
else
    log_info "没有镜像需要删除"
fi

# ============================================
# 9. 清理 Flavor（可选）
# ============================================
if [ "$CLEANUP_MODE" == "all" ]; then
    log_section "9. 清理 Flavor"
    
    # 只清理测试 Flavor（名称包含 test 或 m1.tiny）
    FLAVOR_LIST=$(openstack flavor list -f value -c ID -c Name 2>/dev/null | grep -iE "test|m1.tiny" | awk '{print $1}')
    
    if [ -n "$FLAVOR_LIST" ]; then
        FLAVOR_COUNT=$(echo "$FLAVOR_LIST" | wc -l)
        log_info "找到 $FLAVOR_COUNT 个 Flavor 需要删除"
        
        for FLAVOR_ID in $FLAVOR_LIST; do
            FLAVOR_NAME=$(openstack flavor show $FLAVOR_ID -f value -c name 2>/dev/null)
            log_info "删除 Flavor: $FLAVOR_NAME ($FLAVOR_ID)"
            openstack flavor delete $FLAVOR_ID 2>/dev/null
            if [ $? -eq 0 ]; then
                log_success "已删除: $FLAVOR_NAME"
                ((TOTAL_DELETED++))
            else
                log_error "删除失败: $FLAVOR_NAME"
            fi
        done
    else
        log_info "没有 Flavor 需要删除"
    fi
fi

# ============================================
# 10. 清理快照
# ============================================
log_section "10. 清理快照"

SNAPSHOT_LIST=$(openstack volume snapshot list -f value -c ID 2>/dev/null)

if [ -n "$SNAPSHOT_LIST" ]; then
    SNAP_COUNT=$(echo "$SNAPSHOT_LIST" | wc -l)
    log_info "找到 $SNAP_COUNT 个快照需要删除"
    
    for SNAP_ID in $SNAPSHOT_LIST; do
        SNAP_NAME=$(openstack volume snapshot show $SNAP_ID -f value -c name 2>/dev/null)
        log_info "删除快照: $SNAP_NAME ($SNAP_ID)"
        openstack volume snapshot delete $SNAP_ID 2>/dev/null
        if [ $? -eq 0 ]; then
            log_success "已删除: $SNAP_NAME"
            ((TOTAL_DELETED++))
        else
            log_error "删除失败: $SNAP_NAME"
        fi
    done
else
    log_info "没有快照需要删除"
fi

# ============================================
# 清理结果汇总
# ============================================
log_section "清理结果汇总"

echo ""
echo -e "${BLUE}清理模式:${NC} $CLEANUP_MODE"
echo -e "${GREEN}总共删除资源数:${NC} $TOTAL_DELETED"
echo ""

# 显示剩余资源统计
log_info "剩余资源统计:"
echo "  云主机: $(openstack server list -f value | wc -l)"
echo "  卷: $(openstack volume list -f value | wc -l)"
echo "  镜像: $(openstack image list -f value | wc -l)"
echo "  网络: $(openstack network list -f value | wc -l)"
echo "  路由器: $(openstack router list -f value | wc -l)"
echo "  安全组: $(openstack security group list -f value | wc -l)"
echo "  浮动 IP: $(openstack floating ip list -f value | wc -l)"

echo ""
log_success "清理完成！"
