# WanGP one-click install (Windows)

Turns a Windows PC with an **NVIDIA graphics card** into a free, local
AI video studio using [WanGP](https://github.com/deepbeepmeep/Wan2GP)
(runs Wan 2.2 and other video models on cards with as little as 6–8 GB).

## What you need

- Windows 10 or 11
- NVIDIA graphics card (RTX 30/40/50 series is best) with **driver 580 or newer**
  (the installer checks this and tells you how to update)
- At least **50 GB** of free disk space
- Internet connection

## How to use

1. Download [`install_wangp.bat`](https://raw.githubusercontent.com/alajeel965-source/agentic-vps-setup/main/windows/install_wangp.bat)
   (right-click → *Save link as…*).
2. Double-click it. If Windows shows "Windows protected your PC",
   click **More info → Run anyway**.
3. Wait 15–40 minutes. Keep the laptop plugged in.
4. Double-click the new **WanGP** shortcut on your Desktop.
   A page opens in your browser: that is your video studio.

It installs Git and Python 3.11 for you if they are missing, downloads WanGP to
`%USERPROFILE%\Wan2GP`, and runs WanGP's own automatic installer.
To install somewhere else, run `install_wangp.bat D:\Wan2GP`.

Running it again is safe: it updates WanGP and reinstalls its environment.
The first video you make downloads the AI model files, so it is slow.
