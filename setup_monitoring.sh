#!/bin/bash

# Prometheus & Grafana Monitoring Setup Script for Amazon Linux 2023
# This script automates the installation and configuration

set -e

echo "=========================================="
echo "Prometheus & Grafana Setup for Amazon Linux 2023"
echo "=========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Versions (update these as needed)
PROMETHEUS_VERSION="2.48.0"
NODE_EXPORTER_VERSION="1.7.0"

# Function to print colored output
print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_info() {
    echo -e "${YELLOW}[INFO]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if running as root
if [[ $EUID -ne 0 ]]; then
   print_error "This script must be run as root (use sudo)"
   exit 1
fi

print_info "Starting installation process..."
echo ""

# ============================================
# PART 1: INSTALL PROMETHEUS
# ============================================

print_info "Installing Prometheus ${PROMETHEUS_VERSION}..."

# Create prometheus user
if ! id -u prometheus > /dev/null 2>&1; then
    useradd --no-create-home --shell /bin/false prometheus
    print_success "Created prometheus user"
else
    print_info "Prometheus user already exists"
fi

# Create directories
mkdir -p /etc/prometheus
mkdir -p /var/lib/prometheus
chown prometheus:prometheus /etc/prometheus
chown prometheus:prometheus /var/lib/prometheus
print_success "Created Prometheus directories"

# Download and install Prometheus
cd /tmp
if [ ! -f "prometheus-${PROMETHEUS_VERSION}.linux-amd64.tar.gz" ]; then
    print_info "Downloading Prometheus..."
    wget -q https://github.com/prometheus/prometheus/releases/download/v${PROMETHEUS_VERSION}/prometheus-${PROMETHEUS_VERSION}.linux-amd64.tar.gz
    print_success "Downloaded Prometheus"
else
    print_info "Prometheus archive already exists"
fi

tar -xzf prometheus-${PROMETHEUS_VERSION}.linux-amd64.tar.gz
cd prometheus-${PROMETHEUS_VERSION}.linux-amd64

cp prometheus /usr/local/bin/
cp promtool /usr/local/bin/
chown prometheus:prometheus /usr/local/bin/prometheus
chown prometheus:prometheus /usr/local/bin/promtool

cp -r consoles /etc/prometheus
cp -r console_libraries /etc/prometheus
chown -R prometheus:prometheus /etc/prometheus/consoles
chown -R prometheus:prometheus /etc/prometheus/console_libraries

print_success "Installed Prometheus binaries"

# Create Prometheus configuration
cat > /etc/prometheus/prometheus.yml <<EOF
global:
  scrape_interval: 15s
  evaluation_interval: 15s

alerting:
  alertmanagers:
    - static_configs:
        - targets: []

rule_files:
  # - "first_rules.yml"
  # - "second_rules.yml"

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'node_exporter'
    static_configs:
      - targets: ['localhost:9100']
EOF

chown prometheus:prometheus /etc/prometheus/prometheus.yml
print_success "Created Prometheus configuration"

# Create systemd service
cat > /etc/systemd/system/prometheus.service <<EOF
[Unit]
Description=Prometheus
Wants=network-online.target
After=network-online.target

[Service]
User=prometheus
Group=prometheus
Type=simple
ExecStart=/usr/local/bin/prometheus \\
  --config.file /etc/prometheus/prometheus.yml \\
  --storage.tsdb.path /var/lib/prometheus/ \\
  --web.console.templates=/etc/prometheus/consoles \\
  --web.console.libraries=/etc/prometheus/console_libraries

[Install]
WantedBy=multi-user.target
EOF

print_success "Created Prometheus systemd service"

# Clean up
cd ~
rm -rf /tmp/prometheus-${PROMETHEUS_VERSION}.linux-amd64*

# ============================================
# PART 2: INSTALL NODE EXPORTER
# ============================================

print_info "Installing Node Exporter ${NODE_EXPORTER_VERSION}..."

# Create node_exporter user
if ! id -u node_exporter > /dev/null 2>&1; then
    useradd --no-create-home --shell /bin/false node_exporter
    print_success "Created node_exporter user"
else
    print_info "Node Exporter user already exists"
fi

# Download and install Node Exporter
cd /tmp
if [ ! -f "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz" ]; then
    print_info "Downloading Node Exporter..."
    wget -q https://github.com/prometheus/node_exporter/releases/download/v${NODE_EXPORTER_VERSION}/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz
    print_success "Downloaded Node Exporter"
else
    print_info "Node Exporter archive already exists"
fi

tar -xzf node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz
cd node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64

cp node_exporter /usr/local/bin/
chown node_exporter:node_exporter /usr/local/bin/node_exporter

print_success "Installed Node Exporter binary"

# Create systemd service
cat > /etc/systemd/system/node_exporter.service <<EOF
[Unit]
Description=Node Exporter
Wants=network-online.target
After=network-online.target

[Service]
User=node_exporter
Group=node_exporter
Type=simple
ExecStart=/usr/local/bin/node_exporter

[Install]
WantedBy=multi-user.target
EOF

print_success "Created Node Exporter systemd service"

# Clean up
cd ~
rm -rf /tmp/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64*

# ============================================
# PART 3: INSTALL GRAFANA
# ============================================

print_info "Installing Grafana..."

# Create Grafana repository
cat > /etc/yum.repos.d/grafana.repo <<EOF
[grafana]
name=grafana
baseurl=https://rpm.grafana.com
repo_gpgcheck=1
enabled=1
gpgcheck=1
gpgkey=https://rpm.grafana.com/gpg.key
sslverify=1
sslcacert=/etc/pki/tls/certs/ca-bundle.crt
EOF

print_success "Added Grafana repository"

# Install Grafana
print_info "Installing Grafana package (this may take a moment)..."
dnf install grafana -y -q
print_success "Installed Grafana"

# ============================================
# PART 4: START SERVICES
# ============================================

print_info "Starting services..."

systemctl daemon-reload

# Start and enable Prometheus
systemctl start prometheus
systemctl enable prometheus > /dev/null 2>&1
print_success "Started Prometheus service"

# Start and enable Node Exporter
systemctl start node_exporter
systemctl enable node_exporter > /dev/null 2>&1
print_success "Started Node Exporter service"

# Start and enable Grafana
systemctl start grafana-server
systemctl enable grafana-server > /dev/null 2>&1
print_success "Started Grafana service"

# Wait a moment for services to start
sleep 3

# ============================================
# PART 5: VERIFICATION
# ============================================

echo ""
print_info "Verifying installation..."
echo ""

# Check Prometheus
if systemctl is-active --quiet prometheus; then
    print_success "Prometheus is running on port 9090"
else
    print_error "Prometheus is not running"
fi

# Check Node Exporter
if systemctl is-active --quiet node_exporter; then
    print_success "Node Exporter is running on port 9100"
else
    print_error "Node Exporter is not running"
fi

# Check Grafana
if systemctl is-active --quiet grafana-server; then
    print_success "Grafana is running on port 3000"
else
    print_error "Grafana is not running"
fi

# ============================================
# PART 6: FIREWALL CONFIGURATION (OPTIONAL)
# ============================================

if systemctl is-active --quiet firewalld; then
    print_info "Firewalld is active. Configuring firewall rules..."
    firewall-cmd --permanent --add-port=9090/tcp > /dev/null 2>&1
    firewall-cmd --permanent --add-port=9100/tcp > /dev/null 2>&1
    firewall-cmd --permanent --add-port=3000/tcp > /dev/null 2>&1
    firewall-cmd --reload > /dev/null 2>&1
    print_success "Configured firewall rules"
else
    print_info "Firewalld is not active, skipping firewall configuration"
fi

# ============================================
# FINAL OUTPUT
# ============================================

echo ""
echo "=========================================="
print_success "Installation Complete!"
echo "=========================================="
echo ""
echo "Access your monitoring stack:"
echo ""
echo "  Prometheus:    http://$(hostname -I | awk '{print $1}'):9090"
echo "  Node Exporter: http://$(hostname -I | awk '{print $1}'):9100/metrics"
echo "  Grafana:       http://$(hostname -I | awk '{print $1}'):3000"
echo ""
echo "Grafana default credentials:"
echo "  Username: admin"
echo "  Password: admin"
echo "  (You will be prompted to change this on first login)"
echo ""
echo "Next steps:"
echo "  1. Login to Grafana and change the default password"
echo "  2. Add Prometheus as a data source: http://localhost:9090"
echo "  3. Import Node Exporter dashboard (ID: 1860)"
echo ""
echo "View service status:"
echo "  sudo systemctl status prometheus"
echo "  sudo systemctl status node_exporter"
echo "  sudo systemctl status grafana-server"
echo ""
echo "View logs:"
echo "  sudo journalctl -u prometheus -f"
echo "  sudo journalctl -u node_exporter -f"
echo "  sudo journalctl -u grafana-server -f"
echo ""
echo "=========================================="
