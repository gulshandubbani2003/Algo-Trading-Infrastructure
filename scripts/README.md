# EC2 Instance Setup Scripts

This directory contains shell scripts that will automatically run when each EC2 instance is first booted up. These scripts are configured using the `user_data` parameter in the Terraform configuration.

## How It Works

1. **Automatic Execution**: When you run `terraform apply`, each EC2 instance will have its corresponding script automatically executed during the first boot.

2. **Script Location**: The scripts are stored in the `scripts/` directory and referenced in `ec2.tf` using the `file()` function.

3. **Logging**: Each script logs its execution to `/var/log/user-data.log` on the EC2 instance for debugging purposes.

## Available Scripts

| Instance | Script File | Purpose |
|----------|-------------|---------|
| Tusta WebSocket | `tusta_websocket.sh` | WebSocket service setup |
| Debezium | `debezium.sh` | Debezium connector setup |
| Tusta Backend Node | `tusta_backend_node.sh` | Node.js backend setup |
| Indicator Systems | `indicator_systems.sh` | Trading indicators setup |
| System Monitoring | `system_monitering.sh` | System monitoring setup |
| Tusta LTP 2 | `tusta_ltp_2.sh` | LTP service setup (instance 2) |
| Order Execution 1 | `order_execution_1.sh` | Order execution setup (instance 1) |
| Order Execution 2 | `order_execution_2.sh` | Order execution setup (instance 2) |
| Position Manager | `position_manager.sh` | Position management setup |

## Customizing Scripts

To add your own commands to any script:

1. **Edit the script file**: Open the `.sh` file for the instance you want to modify
2. **Add your commands**: Place your custom commands in the section marked "Add your custom commands here"
3. **Test**: Run `terraform plan` to verify your changes
4. **Deploy**: Run `terraform apply` to deploy the updated configuration

## Example Custom Commands

```bash
# Install specific software
yum install -y docker

# Download and install applications
wget https://example.com/app.tar.gz
tar -xzf app.tar.gz

# Configure services
systemctl enable docker
systemctl start docker

# Set up environment variables
echo "export API_KEY=your_key" >> /etc/environment

# Clone repositories
git clone https://github.com/your-repo/app.git /opt/app

# Start applications
cd /opt/app && npm install && npm start
```

## Important Notes

- **First Boot Only**: These scripts only run on the first boot of the instance
- **Root User**: Scripts run as root user with full privileges
- **Timeout**: Scripts have a timeout limit (typically 5 minutes)
- **Logs**: Check `/var/log/user-data.log` on the instance for execution logs
- **Recreation**: If you destroy and recreate an instance, the script will run again

## Troubleshooting

If a script fails to run:

1. **Check CloudWatch Logs**: Look for user-data execution logs
2. **SSH into Instance**: Check `/var/log/user-data.log`
3. **Verify Script Syntax**: Ensure the script has proper bash syntax
4. **Check Permissions**: Scripts should be executable (`chmod +x`)

## Security Considerations

- **Sensitive Data**: Avoid hardcoding passwords or API keys in scripts
- **IAM Roles**: Use IAM roles for AWS service access instead of hardcoded credentials
- **Network Security**: Ensure security groups allow necessary outbound connections for package installation 