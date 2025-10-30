#!/bin/bash
# Debug Amphora Agent Issues
# Run this INSIDE the Amphora instance

echo "=========================================="
echo "Amphora Agent Debug Script"
echo "=========================================="
echo ""

# Check 1: Certificate files in Amphora
echo "1. Checking certificate files in Amphora VM"
echo "-------------------------------------------"
CERT_DIR="/etc/octavia/certs"

if [ -d "$CERT_DIR" ]; then
    echo "Certificate directory exists: $CERT_DIR"
    ls -lh $CERT_DIR/
else
    echo "❌ ERROR: Certificate directory does not exist: $CERT_DIR"
    echo "This is likely why the agent fails to start"
fi
echo ""

# Check required certificates
echo "Required certificates:"
for cert in server.cert-and-key.pem client_ca.pem; do
    if [ -f "$CERT_DIR/$cert" ]; then
        echo "✅ $cert exists"
        openssl x509 -in "$CERT_DIR/$cert" -noout -subject 2>/dev/null || echo "   (Cannot read certificate)"
    else
        echo "❌ $cert MISSING - Agent will fail to start!"
    fi
done
echo ""

# Check 2: Amphora agent process
echo "2. Checking amphora-agent process"
echo "-------------------------------------------"
ps aux | grep -E "(amphora-agent|gunicorn)" | grep -v grep
echo ""

# Check 3: Amphora agent service status
echo "3. Checking amphora-agent service"
echo "-------------------------------------------"
if command -v systemctl &> /dev/null; then
    systemctl status amphora-agent --no-pager || true
else
    service amphora-agent status || true
fi
echo ""

# Check 4: Amphora agent logs
echo "4. Recent amphora-agent logs"
echo "-------------------------------------------"
if [ -f /var/log/amphora-agent.log ]; then
    echo "Last 30 lines of /var/log/amphora-agent.log:"
    tail -30 /var/log/amphora-agent.log
else
    echo "Log file not found: /var/log/amphora-agent.log"
fi
echo ""

# Check 5: Port binding
echo "5. Checking port 9443 binding"
echo "-------------------------------------------"
netstat -tlnp | grep 9443 || echo "Port 9443 is not listening"
echo ""

# Check 6: Check for SSL errors
echo "6. Checking for SSL/Certificate errors"
echo "-------------------------------------------"
if [ -f /var/log/amphora-agent.log ]; then
    grep -i "ssl\|certificate\|error" /var/log/amphora-agent.log | tail -10
fi
echo ""

# Check 7: Disk space
echo "7. Checking disk space"
echo "-------------------------------------------"
df -h / /tmp
echo ""

# Check 8: Memory
echo "8. Checking memory"
echo "-------------------------------------------"
free -h
echo ""

echo "=========================================="
echo "Debug Complete"
echo "=========================================="
