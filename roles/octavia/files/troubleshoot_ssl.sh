#!/bin/bash
# Octavia SSL Connection Troubleshooting Script
# Usage: Run this on the Octavia controller node

set -e

CERT_DIR="/etc/octavia/certs"
echo "=========================================="
echo "Octavia SSL Troubleshooting"
echo "=========================================="

# Check 1: Certificate files existence
echo ""
echo "1. Checking certificate files..."
for cert in ca_01.pem client.pem client.cert-and-key.pem; do
    if [ -f "$CERT_DIR/$cert" ]; then
        echo "✅ $cert exists"
        ls -lh "$CERT_DIR/$cert"
    else
        echo "❌ $cert NOT FOUND"
    fi
done

# Check 2: Verify certificate contents
echo ""
echo "2. Verifying certificate formats..."

if [ -f "$CERT_DIR/ca_01.pem" ]; then
    echo "CA Certificate:"
    openssl x509 -in "$CERT_DIR/ca_01.pem" -noout -subject -issuer -dates 2>/dev/null && echo "✅ CA cert valid" || echo "❌ CA cert invalid"
fi

if [ -f "$CERT_DIR/client.pem" ]; then
    echo "Client Certificate:"
    openssl x509 -in "$CERT_DIR/client.pem" -noout -subject -issuer -dates 2>/dev/null && echo "✅ Client cert valid" || echo "❌ Client cert invalid"
fi

if [ -f "$CERT_DIR/client.cert-and-key.pem" ]; then
    echo "Client Certificate with Key:"
    openssl x509 -in "$CERT_DIR/client.cert-and-key.pem" -noout -subject 2>/dev/null && echo "✅ Contains certificate" || echo "❌ No certificate"
    openssl rsa -in "$CERT_DIR/client.cert-and-key.pem" -check -noout 2>/dev/null && echo "✅ Contains private key" || echo "❌ No private key"
fi

# Check 3: Octavia configuration
echo ""
echo "3. Checking Octavia configuration..."
if [ -f "/etc/octavia/octavia.conf" ]; then
    echo "haproxy_amphora.client_cert setting:"
    grep "^client_cert" /etc/octavia/octavia.conf | head -1
    
    echo "haproxy_amphora.server_ca setting:"
    grep "^server_ca" /etc/octavia/octavia.conf | head -1
else
    echo "❌ /etc/octavia/octavia.conf not found"
fi

# Check 4: Test connection to Amphora
echo ""
echo "4. Testing connection to Amphora instance..."
AMPHORA_IP="192.168.10.172"
AMPHORA_PORT="9443"

echo "Testing port connectivity..."
timeout 5 bash -c "cat < /dev/null > /dev/tcp/$AMPHORA_IP/$AMPHORA_PORT" 2>/dev/null && echo "✅ Port $AMPHORA_PORT is reachable" || echo "❌ Port $AMPHORA_PORT unreachable"

echo "Testing SSL handshake..."
if [ -f "$CERT_DIR/client.cert-and-key.pem" ]; then
    openssl s_client -connect $AMPHORA_IP:$AMPHORA_PORT \
        -cert "$CERT_DIR/client.cert-and-key.pem" \
        -CAfile "$CERT_DIR/ca_01.pem" \
        -showcerts < /dev/null 2>&1 | grep -E "(Verify return code|subject=|issuer=)" || echo "❌ SSL handshake failed"
fi

# Check 5: Amphora instance status
echo ""
echo "5. Checking Amphora instances..."
if command -v openstack &> /dev/null; then
    source /root/admin-openrc 2>/dev/null || true
    openstack loadbalancer amphora list 2>/dev/null || echo "Run as root with admin-openrc sourced"
fi

echo ""
echo "=========================================="
echo "Troubleshooting complete"
echo "=========================================="
