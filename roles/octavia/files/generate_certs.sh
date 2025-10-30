#!/bin/bash
# Generate certificates for Octavia Amphora communication

set -e

CERT_DIR="/etc/octavia/certs"
PRIVATE_DIR="$CERT_DIR/private"

echo "Generating Octavia certificates..."

# Create directories
mkdir -p $CERT_DIR
mkdir -p $PRIVATE_DIR

cd $CERT_DIR

# Generate CA private key
if [ ! -f "$PRIVATE_DIR/cakey.pem" ]; then
    echo "Generating CA private key..."
    openssl genrsa -aes256 -passout pass:insecure-key-do-not-use-this-key -out $PRIVATE_DIR/cakey.pem 2048
fi

# Generate CA certificate
if [ ! -f "ca_01.pem" ]; then
    echo "Generating CA certificate..."
    openssl req -x509 -passin pass:insecure-key-do-not-use-this-key -new -nodes -key $PRIVATE_DIR/cakey.pem \
        -sha256 -days 3650 -out ca_01.pem -subj "/C=US/ST=State/L=City/O=OpenStack/CN=Octavia CA"
fi

# Generate client certificate
if [ ! -f "client.cert-and-key.pem" ]; then
    echo "Generating client certificate..."
    openssl req -newkey rsa:2048 -nodes -keyout client.key \
        -out client.csr -subj "/C=US/ST=State/L=City/O=OpenStack/CN=Octavia Client"
    
    openssl x509 -req -in client.csr -CA ca_01.pem -CAkey $PRIVATE_DIR/cakey.pem \
        -passin pass:insecure-key-do-not-use-this-key -CAcreateserial \
        -out client.pem -days 3650 -sha256
    
    # Combine key and cert for client authentication
    cat client.key client.pem > client.cert-and-key.pem
    rm -f client.csr
fi

# Generate server certificate (for Amphora agent)
if [ ! -f "server.cert-and-key.pem" ]; then
    echo "Generating server certificate..."
    openssl req -newkey rsa:2048 -nodes -keyout server.key \
        -out server.csr -subj "/C=US/ST=State/L=City/O=OpenStack/CN=*.amphora"
    
    openssl x509 -req -in server.csr -CA ca_01.pem -CAkey $PRIVATE_DIR/cakey.pem \
        -passin pass:insecure-key-do-not-use-this-key -CAcreateserial \
        -out server.pem -days 3650 -sha256
    
    # Combine key and cert for server
    cat server.key server.pem > server.cert-and-key.pem
    rm -f server.csr
fi

# Copy CA cert as client_ca.pem (for Amphora to verify client)
if [ ! -f "client_ca.pem" ]; then
    echo "Creating client CA certificate..."
    cp ca_01.pem client_ca.pem
fi

# Set proper permissions
chmod 640 $PRIVATE_DIR/cakey.pem
chmod 644 ca_01.pem
chmod 640 client.pem client.key
chmod 640 client.cert-and-key.pem
chmod 640 server.pem server.key
chmod 640 server.cert-and-key.pem
chmod 644 client_ca.pem
chown -R octavia:octavia $CERT_DIR

echo "Certificates generated successfully in $CERT_DIR"
echo ""
echo "Certificate files:"
ls -lh $CERT_DIR/*.pem
echo ""
echo "Verifying certificates..."
openssl x509 -in ca_01.pem -noout -subject && echo "✅ CA cert OK"
openssl x509 -in client.cert-and-key.pem -noout -subject && echo "✅ Client cert OK"
openssl rsa -in client.cert-and-key.pem -check -noout 2>/dev/null && echo "✅ Client key OK"
openssl x509 -in server.cert-and-key.pem -noout -subject && echo "✅ Server cert OK"
openssl rsa -in server.cert-and-key.pem -check -noout 2>/dev/null && echo "✅ Server key OK"
