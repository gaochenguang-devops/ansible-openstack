#!/bin/bash
# Quick Octavia SSL Diagnosis Script
# Run this on the Octavia controller node to quickly identify SSL issues

echo "=========================================="
echo "Octavia SSL Quick Diagnosis"
echo "=========================================="
echo ""

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check 1: Certificate files
echo "1. Certificate Files Check"
echo "-------------------------------------------"
CERT_DIR="/etc/octavia/certs"
MISSING=0

check_file() {
    if [ -f "$1" ]; then
        echo -e "${GREEN}✅${NC} $1 exists"
        return 0
    else
        echo -e "${RED}❌${NC} $1 MISSING"
        MISSING=1
        return 1
    fi
}

check_file "$CERT_DIR/ca_01.pem"
check_file "$CERT_DIR/client.cert-and-key.pem"
check_file "$CERT_DIR/server.cert-and-key.pem"
check_file "$CERT_DIR/client_ca.pem"

if [ $MISSING -eq 1 ]; then
    echo -e "${RED}Problem detected: Missing certificate files${NC}"
    echo "Solution: Regenerate certificates"
fi
echo ""

# Check 2: Certificate validity
echo "2. Certificate Validity Check"
echo "-------------------------------------------"
if [ -f "$CERT_DIR/client.cert-and-key.pem" ]; then
    if openssl x509 -in "$CERT_DIR/client.cert-and-key.pem" -noout -subject > /dev/null 2>&1; then
        echo -e "${GREEN}✅${NC} Client certificate is valid"
        openssl x509 -in "$CERT_DIR/client.cert-and-key.pem" -noout -subject -enddate | sed 's/^/  /'
    else
        echo -e "${RED}❌${NC} Client certificate is INVALID"
    fi
    
    if openssl rsa -in "$CERT_DIR/client.cert-and-key.pem" -check -noout > /dev/null 2>&1; then
        echo -e "${GREEN}✅${NC} Client private key is valid"
    else
        echo -e "${RED}❌${NC} Client private key MISSING or INVALID"
        echo -e "${YELLOW}⚠️  This is the likely cause of SSL error 336265225${NC}"
    fi
else
    echo -e "${RED}❌${NC} Cannot check certificate - file missing"
fi
echo ""

# Check 3: Configuration
echo "3. Octavia Configuration Check"
echo "-------------------------------------------"
if [ -f "/etc/octavia/octavia.conf" ]; then
    CLIENT_CERT=$(grep "^client_cert" /etc/octavia/octavia.conf | head -1 | awk '{print $3}')
    SERVER_CERT=$(grep "^server_cert" /etc/octavia/octavia.conf | head -1 | awk '{print $3}')
    
    echo "haproxy_amphora.client_cert = $CLIENT_CERT"
    if [[ "$CLIENT_CERT" == *"client.cert-and-key.pem" ]]; then
        echo -e "${GREEN}✅${NC} Correct - using client.cert-and-key.pem"
    elif [[ "$CLIENT_CERT" == *"client.pem" ]]; then
        echo -e "${RED}❌${NC} WRONG - using client.pem (missing private key)"
        echo -e "${YELLOW}⚠️  This is the cause of your SSL error!${NC}"
        echo "Solution: Update to /etc/octavia/certs/client.cert-and-key.pem"
    fi
    echo ""
    
    echo "amphora_agent.agent_server_cert = $SERVER_CERT"
    if [[ "$SERVER_CERT" == *"server.cert-and-key.pem" ]]; then
        echo -e "${GREEN}✅${NC} Correct - using server.cert-and-key.pem"
    elif [[ "$SERVER_CERT" == *"server.pem" ]]; then
        echo -e "${YELLOW}⚠️${NC} Using server.pem (may need private key)"
    fi
else
    echo -e "${RED}❌${NC} /etc/octavia/octavia.conf not found"
fi
echo ""

# Check 4: Service status
echo "4. Octavia Services Status"
echo "-------------------------------------------"
for service in octavia-api octavia-worker octavia-health-manager octavia-housekeeping; do
    if systemctl is-active --quiet $service; then
        echo -e "${GREEN}✅${NC} $service is running"
    else
        echo -e "${RED}❌${NC} $service is NOT running"
    fi
done
echo ""

# Check 5: Recent errors in logs
echo "5. Recent SSL Errors in Logs"
echo "-------------------------------------------"
if [ -f "/var/log/octavia/octavia-worker.log" ]; then
    ERROR_COUNT=$(grep -c "SSLError.*336265225" /var/log/octavia/octavia-worker.log 2>/dev/null || echo 0)
    if [ "$ERROR_COUNT" -gt 0 ]; then
        echo -e "${RED}Found $ERROR_COUNT SSL errors (code 336265225)${NC}"
        echo "Last occurrence:"
        grep "SSLError.*336265225" /var/log/octavia/octavia-worker.log | tail -1 | sed 's/^/  /'
    else
        echo -e "${GREEN}No SSL errors found in recent logs${NC}"
    fi
else
    echo "Log file not found"
fi
echo ""

# Check 6: Amphora connectivity
echo "6. Amphora Connectivity Test"
echo "-------------------------------------------"
if command -v openstack &> /dev/null && [ -f /root/admin-openrc ]; then
    source /root/admin-openrc 2>/dev/null
    AMPHORA_IP=$(openstack loadbalancer amphora list -f value -c lb_network_ip 2>/dev/null | head -1)
    
    if [ -n "$AMPHORA_IP" ]; then
        echo "Testing connection to Amphora: $AMPHORA_IP:9443"
        
        # Port test
        if timeout 2 bash -c "cat < /dev/null > /dev/tcp/$AMPHORA_IP/9443" 2>/dev/null; then
            echo -e "${GREEN}✅${NC} Port 9443 is reachable"
        else
            echo -e "${RED}❌${NC} Port 9443 is NOT reachable"
        fi
        
        # SSL test
        if [ -f "$CERT_DIR/client.cert-and-key.pem" ]; then
            echo "Testing SSL handshake..."
            SSL_RESULT=$(openssl s_client -connect $AMPHORA_IP:9443 \
                -cert "$CERT_DIR/client.cert-and-key.pem" \
                -CAfile "$CERT_DIR/ca_01.pem" \
                -showcerts < /dev/null 2>&1 | grep "Verify return code")
            
            if echo "$SSL_RESULT" | grep -q "return code: 0"; then
                echo -e "${GREEN}✅${NC} SSL handshake successful"
                echo "  $SSL_RESULT"
            else
                echo -e "${RED}❌${NC} SSL handshake failed"
                echo "  $SSL_RESULT"
            fi
        fi
    else
        echo "No Amphora instances found"
    fi
else
    echo "OpenStack CLI not available or admin-openrc not found"
fi
echo ""

# Summary and recommendations
echo "=========================================="
echo "Summary and Recommendations"
echo "=========================================="

# Determine the issue
ISSUE_FOUND=false

if [ ! -f "$CERT_DIR/client.cert-and-key.pem" ]; then
    echo -e "${RED}Issue: client.cert-and-key.pem is missing${NC}"
    echo "Fix: Regenerate certificates using generate_certs.sh"
    ISSUE_FOUND=true
fi

if [ -f "/etc/octavia/octavia.conf" ]; then
    CLIENT_CERT=$(grep "^client_cert" /etc/octavia/octavia.conf | head -1 | awk '{print $3}')
    if [[ "$CLIENT_CERT" == *"client.pem"* ]] && [[ "$CLIENT_CERT" != *"client.cert-and-key.pem"* ]]; then
        echo -e "${RED}Issue: Configuration uses client.pem instead of client.cert-and-key.pem${NC}"
        echo "Fix: Update configuration:"
        echo "  crudini --set /etc/octavia/octavia.conf haproxy_amphora client_cert /etc/octavia/certs/client.cert-and-key.pem"
        echo "  systemctl restart octavia-worker octavia-health-manager"
        ISSUE_FOUND=true
    fi
fi

if [ "$ISSUE_FOUND" = false ]; then
    echo -e "${GREEN}No obvious configuration issues found${NC}"
    echo ""
    echo "If you still have SSL errors, consider:"
    echo "  1. Rebuild Amphora instances (they may have old certificates)"
    echo "  2. Check Amphora instance logs"
    echo "  3. Verify network connectivity"
fi

echo ""
echo "Quick Fix Commands:"
echo "-------------------------------------------"
echo "# Run the automated fix playbook:"
echo "ansible-playbook -i inventory/hosts playbooks/fix_octavia_ssl.yml"
echo ""
echo "# Or manual fix:"
echo "cd /path/to/ansible-openstack"
echo "bash roles/octavia/files/generate_certs.sh"
echo "crudini --set /etc/octavia/octavia.conf haproxy_amphora client_cert /etc/octavia/certs/client.cert-and-key.pem"
echo "systemctl restart octavia-worker octavia-health-manager"
echo ""
echo "=========================================="
