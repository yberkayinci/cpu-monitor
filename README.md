# Windows CPU Monitor & Optimizer Dashboard

![CPU Monitor Dashboard](https://img.shields.io/badge/Platform-Windows-blue?style=for-the-badge&logo=windows)
![PowerShell](https://img.shields.io/badge/Language-PowerShell-5391FE?style=for-the-badge&logo=powershell)
![JavaScript](https://img.shields.io/badge/Frontend-Vanilla_JS-F7DF1E?style=for-the-badge&logo=javascript)

A modern, real-time CPU and system monitoring dashboard designed specifically for high-performance Windows workstations and gaming laptops. It identifies bloatware and background services (like MSI Center, NVIDIA, Razer, and Nahimic) that cause unnecessary CPU polling and prevents the CPU from idling effectively.

## 🚀 Features

- **Real-Time Monitoring**: Live CPU load, clock speeds (MHz), memory usage, and per-process resource consumption.
- **Modern Dashboard**: A premium dark-themed, glassmorphic UI built with Vanilla JavaScript and HTML5 Canvas.
- **Suspect Analysis**: Automatically identifies background tasks known to cause high CPU polling rates (e.g., RGB controllers, audio effects, telemetry).
- **System Optimizer**: Includes a safe PowerShell script to temporarily disable identified bloatware services to reduce idle CPU temperatures and frequencies.
- **Safe Restoration**: Includes a restore script to re-enable any disabled services with one click.
- **Zero Dependencies**: Does not require Node.js, Python, or external databases. Runs entirely on native Windows PowerShell and modern web browsers.

## 📂 File Structure

| File | Description |
|------|-------------|
| `collector.ps1` | The core PowerShell script. Runs a lightweight HTTP server (Port 8765) that serves the dashboard UI and provides system snapshot APIs. |
| `optimizer.ps1` | Administrator script to safely disable known bloatware and unnecessary background services. Creates a backup before applying changes. |
| `restore.ps1` | Reverts the changes made by `optimizer.ps1` using the automatically generated backup. |
| `diagnose.ps1` | Generates a quick text-based snapshot of the current CPU state and top resource-hogging processes. |
| `index.html` | The main HTML structure for the dashboard. |
| `app.js` | Frontend JavaScript handling API polling, chart rendering, and table updates. |
| `style.css` | Premium styling, layouts, and animations. |

## ⚙️ Installation & Usage

### 1. Starting the Dashboard
No installation is required. Simply start the data collector server:

1. Open **PowerShell**.
2. Navigate to the project directory.
3. Run the collector script:
   ```powershell
   .\collector.ps1
   ```
   *(Note: You may need to bypass the execution policy if prompted: `powershell -ExecutionPolicy Bypass -File collector.ps1`)*
4. Open your web browser and navigate to: **http://localhost:8765**

### 2. Optimizing the System
If your CPU is constantly boosting to 3.5GHz - 4.0GHz while at 2-5% load, you have bloatware constantly polling the CPU (preventing deeper C-states).

1. Open a new **PowerShell** window **as Administrator**.
2. Navigate to the project directory.
3. Run the optimizer:
   ```powershell
   .\optimizer.ps1
   ```
4. *Check your dashboard again. Your idle clock speeds should drop significantly.*

### 3. Restoring Services
To undo any optimization and restore services to their original state:
1. Open **PowerShell as Administrator**.
2. Run the restore script:
   ```powershell
   .\restore.ps1
   ```

## 🧠 Why this exists?
Many gaming laptops (e.g., MSI, Razer, Asus) come bundled with control centers that constantly poll hardware sensors (RGB keyboards, fan speeds, audio enhancements) over USB or I2C interfaces. This constant polling interrupts the CPU hundreds of times per second, preventing it from resting and causing unnecessarily high idle clock speeds, temperatures, and fan noise. This project helps visualize, identify, and safely disable these culprits.

## 📝 License
MIT License
