#!/bin/bash
# Quick fix script for other cluster nodes
# Run this on controller02 and controller03 to fix authentication

set -e

# Check if password is provided
if [ -z "$1" ]; then
    echo "Usage: $0 <mysql_root_password>"
    echo "Example: $0 openstack_db_pass"
    exit 1
fi

MYSQL_PASSWORD="$1"

echo "Creating /root/.my.cnf for automatic authentication..."
cat > /root/.my.cnf <<EOF
[client]
user=root
password=${MYSQL_PASSWORD}
socket=/var/lib/mysql/mysql.sock
EOF

chmod 600 /root/.my.cnf
chown root:root /root/.my.cnf

echo "Testing connection..."
if mysql -e "SELECT 1" &>/dev/null; then
    echo "✅ SUCCESS: MySQL connection working!"
    
    echo "Checking cluster status..."
    mysql -e "SHOW STATUS LIKE 'wsrep_cluster_size';"
    mysql -e "SHOW STATUS LIKE 'wsrep_local_state_comment';"
else
    echo "❌ FAILED: Cannot connect to MySQL"
    exit 1
fi

echo ""
echo "Fix completed successfully!"
