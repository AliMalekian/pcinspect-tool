<div align="center">
  <img src="assets/logo.png" alt="PCInspect Logo" width="128" height="128" />
  <h1>PCInspect</h1>
  <p><strong>Used PC Hardware Health Checker, Battery Inspector &amp; Quick Benchmark Tool (Windows &amp; Linux)</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Platform-Windows%2010%2F11%20%7C%20Linux-0EA5E9?style=flat-square" alt="Windows and Linux" />
    <img src="https://img.shields.io/badge/Shell-Batch%20%2B%20PowerShell%20%7C%20Bash-5391FE?style=flat-square" alt="Batch + PowerShell | Bash" />
    <img src="https://img.shields.io/badge/Zero%20Dependencies-Single%20File-22C55E?style=flat-square" alt="Zero Dependencies" />
    <img src="https://github.com/AliMalekian/pcinspect-tool/actions/workflows/validate.yml/badge.svg" alt="CI Status" />

    <img src="https://img.shields.io/badge/License-MIT-F59E0B?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## Why PCInspect?

Buying a used laptop or desktop? Don't rely on guesswork.

**PCInspect** is a portable, **single-file** inspection utility for **Windows** and **Linux** that checks every key component in seconds:

- Automatically detects **Laptop vs. Desktop** (if no battery is present, reports Desktop cleanly)
- Checks **Battery Health %**, design vs. full charge capacity, and cycle count (plus official HTML battery report on Windows)
- Inspects **BIOS/system age**, CPU, GPU, RAM sticks/speeds, and **Storage SMART / health**
- Runs quick, real **CPU, RAM, and Disk read/write benchmarks** (using a safe temp file that is immediately deleted)
- Exports a clean `.txt` **Audit Report** to your Desktop

---

## Features

| Option | Feature | Description |
| :---: | :--- | :--- |
| **`1`** | **Full Hardware Overview** | Device type, vendor/model, BIOS version & date, OS install date, uptime, CPU, RAM, storage, and GPU. |
| **`2`** | **Battery Health Check** | Detects Desktop vs. Laptop, reports wear/health %, cycle count, and optionally generates Windows `powercfg /batteryreport`. |
| **`3`** | **Disk Health & SMART** | Physical disk health, SSD/HDD type, temperature, wear %, power-on hours (uses `smartctl` when available on Linux). |
| **`4`** | **Quick Benchmark** | Measures CPU compute score, RAM copy speed (MB/s), and Disk sequential write/read speed (MB/s). |
| **`5`** | **Memory (RAM) Details** | Total/free RAM plus per-slot size, speed (MHz), and manufacturer. |
| **`6`** | **Export Health Report** | Saves a timestamped `.txt` hardware summary to your Desktop. |
| **`7`** | **Create Desktop Shortcut** | Creates a launcher using the custom **PCInspect** icon. |

---

## Getting Started

```bash
git clone https://github.com/AliMalekian/pcinspect-tool.git
cd pcinspect-tool
```

### Windows
Double-click **`PCInspect.bat`** (auto-requests Administrator privileges for full SMART/BIOS info).

### Linux
```bash
chmod +x pcinspect.sh
sudo ./pcinspect.sh
```

---

## License

Released under the [MIT License](LICENSE).

---

## More Zero-Dependency Tools

| Tool | Description |
| :--- | :--- |
| **[NetFix](https://github.com/AliMalekian/netfix-tool)** | Network repair, proxy/DNS reset, captive portal helper & live speed monitor |
| **[PortGuard](https://github.com/AliMalekian/portguard-tool)** | Port inspector, conflict detector, dev-port dashboard & process manager |
| **[DiskRescue](https://github.com/AliMalekian/diskrescue-tool)** | Storage analyzer, large-file finder & safe temp/dev cache cleaner |
| **[PCInspect](https://github.com/AliMalekian/pcinspect-tool)** | Used PC hardware health checker, battery report & CPU/RAM/Disk benchmark |
| **[SpeedTune](https://github.com/AliMalekian/speedtune-tool)** | Low-resource performance tuner, Hibernate/Sleep & startup app manager |
