# Prometheus & Grafana Monitoring Setup for Amazon Linux 2023

This guide walks you through setting up Prometheus and Grafana to monitor an Amazon Linux 2023 server.

## Prerequisites

- Amazon Linux 2023 server with sudo privileges
- Internet connectivity
- DNF package manager (pre-installed)

## Architecture Overview

- **Prometheus**: Collects and stores metrics
- **Node Exporter**: Exposes system metrics (CPU, memory, disk, network)
- **Grafana**: Visualizes metrics with dashboards

---

## Part 1: Install and Configure Prometheus

### Step 1: Create Prometheus User

```bash
sudo useradd --no-create-home --shell /bin/false prometheus
```

### Step 2: Create Required Directories

```bash
sudo mkdir /etc/prometheus
sudo mkdir /var/lib/prometheus
sudo chown prometheus:prometheus /etc/prometheus
sudo chown prometheus:prometheus /var/lib/prometheus
```

### Step 3: Download and Install Prometheus

```bash
# Get the latest version (check https://prometheus.io/download/ for updates)
cd /tmp
wget https://github.com/prometheus/prometheus/releases/download/v2.48.0/prometheus-2.48.0.linux-amd64.tar.gz

# Extract the archive
tar -xvf prometheus-2.48.0.linux-amd64.tar.gz
cd prometheus-2.48.0.linux-amd64

# Copy binaries
sudo cp prometheus /usr/local/bin/
sudo cp promtool /usr/local/bin/
sudo chown prometheus:prometheus /usr/local/bin/prometheus
sudo chown prometheus:prometheus /usr/local/bin/promtool

# Copy configuration files
sudo cp -r consoles /etc/prometheus
sudo cp -r console_libraries /etc/prometheus
sudo chown -R prometheus:prometheus /etc/prometheus/consoles
sudo chown -R prometheus:prometheus /etc/prometheus/console_libraries

# Clean up
cd ~
rm -rf /tmp/prometheus-2.48.0.linux-amd64*
```

### Step 4: Create Prometheus Configuration

```bash
sudo tee /etc/prometheus/prometheus.yml > /dev/null <<EOF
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

sudo chown prometheus:prometheus /etc/prometheus/prometheus.yml
```

### Step 5: Create Prometheus Systemd Service

```bash
sudo tee /etc/systemd/system/prometheus.service > /dev/null <<EOF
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
```

### Step 6: Start Prometheus

```bash
sudo systemctl daemon-reload
sudo systemctl start prometheus
sudo systemctl enable prometheus
sudo systemctl status prometheus
```

### Step 7: Verify Prometheus

```bash
# Check if Prometheus is listening on port 9090
sudo ss -tulpn | grep 9090

# Access Prometheus UI (if you have a browser or use curl)
curl http://localhost:9090
```

---

## Part 2: Install and Configure Node Exporter

### Step 1: Create Node Exporter User

```bash
sudo useradd --no-create-home --shell /bin/false node_exporter
```

### Step 2: Download and Install Node Exporter

```bash
cd /tmp
wget https://github.com/prometheus/node_exporter/releases/download/v1.7.0/node_exporter-1.7.0.linux-amd64.tar.gz

# Extract
tar -xvf node_exporter-1.7.0.linux-amd64.tar.gz
cd node_exporter-1.7.0.linux-amd64

# Copy binary
sudo cp node_exporter /usr/local/bin/
sudo chown node_exporter:node_exporter /usr/local/bin/node_exporter

# Clean up
cd ~
rm -rf /tmp/node_exporter-1.7.0.linux-amd64*
```

### Step 3: Create Node Exporter Systemd Service

```bash
sudo tee /etc/systemd/system/node_exporter.service > /dev/null <<EOF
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
```

### Step 4: Start Node Exporter

```bash
sudo systemctl daemon-reload
sudo systemctl start node_exporter
sudo systemctl enable node_exporter
sudo systemctl status node_exporter
```

### Step 5: Verify Node Exporter

```bash
# Check if Node Exporter is listening on port 9100
sudo ss -tulpn | grep 9100

# Test metrics endpoint
curl http://localhost:9100/metrics
```

---

## Part 3: Install and Configure Grafana

### Step 1: Add Grafana Repository

```bash
# Create Grafana repo file
sudo tee /etc/yum.repos.d/grafana.repo > /dev/null <<EOF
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
```

### Step 2: Install Grafana

```bash
sudo dnf install grafana -y
```

### Step 3: Start Grafana

```bash
sudo systemctl daemon-reload
sudo systemctl start grafana-server
sudo systemctl enable grafana-server
sudo systemctl status grafana-server
```

### Step 4: Verify Grafana

```bash
# Check if Grafana is listening on port 3000
sudo ss -tulpn | grep 3000
```

---

## Part 4: Configure Grafana

### Step 1: Access Grafana Web UI

Open your browser and navigate to:
```
http://<your-server-ip>:3000
```

Default credentials:
- **Username**: admin
- **Password**: admin

You'll be prompted to change the password on first login.

### Step 2: Add Prometheus as Data Source

1. Click on the **gear icon** (⚙️) in the left sidebar → **Data Sources**
2. Click **Add data source**
3. Select **Prometheus**
4. Configure:
   - **Name**: Prometheus
   - **URL**: `http://localhost:9090`
   - Leave other settings as default
5. Click **Save & Test**

### Step 3: Import Node Exporter Dashboard

1. Click on the **+** icon in the left sidebar → **Import**
2. Enter dashboard ID: **1860** (Node Exporter Full)
3. Click **Load**
4. Select **Prometheus** as the data source
5. Click **Import**

---

## Part 5: Firewall Configuration (if firewall is enabled)

If you're using firewalld:

```bash
# Check if firewall is running
sudo systemctl status firewalld

# Allow Prometheus
sudo firewall-cmd --permanent --add-port=9090/tcp

# Allow Node Exporter
sudo firewall-cmd --permanent --add-port=9100/tcp

# Allow Grafana
sudo firewall-cmd --permanent --add-port=3000/tcp

# Reload firewall
sudo firewall-cmd --reload
```

---

## Part 6: Verification and Testing

### Check All Services

```bash
# Check Prometheus
sudo systemctl status prometheus

# Check Node Exporter
sudo systemctl status node_exporter

# Check Grafana
sudo systemctl status grafana-server
```

### Test Prometheus Targets

```bash
# Check if Prometheus can scrape targets
curl http://localhost:9090/api/v1/targets | jq
```

Or visit: `http://<your-server-ip>:9090/targets`

### View Metrics

```bash
# Node Exporter metrics
curl http://localhost:9100/metrics | head -20

# Prometheus metrics
curl http://localhost:9090/metrics | head -20
```

---

## Quick Command Reference

### Service Management

```bash
# Start services
sudo systemctl start prometheus node_exporter grafana-server

# Stop services
sudo systemctl stop prometheus node_exporter grafana-server

# Restart services
sudo systemctl restart prometheus node_exporter grafana-server

# Check status
sudo systemctl status prometheus node_exporter grafana-server

# View logs
sudo journalctl -u prometheus -f
sudo journalctl -u node_exporter -f
sudo journalctl -u grafana-server -f
```

### Useful URLs

- **Prometheus UI**: http://localhost:9090
- **Prometheus Targets**: http://localhost:9090/targets
- **Node Exporter Metrics**: http://localhost:9100/metrics
- **Grafana UI**: http://localhost:3000

---

## Popular Grafana Dashboards for Node Exporter

Here are some popular pre-built dashboards you can import:

- **1860** - Node Exporter Full (recommended)
- **11074** - Node Exporter for Prometheus Dashboard
- **405** - Node Exporter Server Metrics

To import: Grafana UI → + → Import → Enter ID → Load

---

## Troubleshooting

### Prometheus not starting

```bash
# Check configuration syntax
/usr/local/bin/promtool check config /etc/prometheus/prometheus.yml

# Check logs
sudo journalctl -u prometheus -n 50 --no-pager
```

### Node Exporter not accessible

```bash
# Verify process is running
ps aux | grep node_exporter

# Check port binding
sudo ss -tulpn | grep 9100
```

### Grafana not connecting to Prometheus

```bash
# Test from Grafana server
curl http://localhost:9090/api/v1/targets

# Check Grafana logs
sudo journalctl -u grafana-server -n 50 --no-pager
```

### Port conflicts

```bash
# Check what's using the ports
sudo ss -tulpn | grep -E '9090|9100|3000'
```

---

## Security Recommendations

1. **Change default Grafana password** immediately after first login
2. **Configure authentication** for Prometheus and Grafana
3. **Use reverse proxy** (nginx/Apache) with SSL/TLS for production
4. **Restrict access** using firewall rules to specific IP addresses
5. **Enable HTTPS** for Grafana:
   ```bash
   sudo vi /etc/grafana/grafana.ini
   # Set protocol = https and configure cert paths
   ```

---

## Next Steps

1. **Explore Prometheus queries** (PromQL) in the Prometheus UI
2. **Create custom dashboards** in Grafana
3. **Set up alerting** in Prometheus/Grafana
4. **Add more exporters**:
   - Process Exporter (for application monitoring)
   - Blackbox Exporter (for endpoint monitoring)
   - MySQL/PostgreSQL Exporter (for database monitoring)

---

## Additional Resources

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [Node Exporter GitHub](https://github.com/prometheus/node_exporter)
- [Grafana Dashboard Library](https://grafana.com/grafana/dashboards/)

---

**Setup Complete!** You now have a fully functional monitoring stack with Prometheus and Grafana on Amazon Linux 2023.
