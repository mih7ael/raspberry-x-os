# Create the ISO

[Documentation](../README.md) › Create the ISO

Do this on the Windows you have now. It changes nothing on this PC, and you can keep using it.

<img src="../images/create-iso.webp" alt="The start page of Raspberry X Manager with the button Create an ISO" width="720">

## Open the app

1. Download `RaspberryX-Manager.exe` from the [latest release](https://github.com/mih7ael/raspberry-x-os/releases/latest).
2. Open it and choose **Yes** when Windows asks for administrator rights. It needs them to work with the ISO and the USB stick.
3. Click **Create an ISO**.

> [!NOTE]
> Windows can show "Windows protected your PC", because the app is not signed yet. Click **More info**, then **Run anyway**. Only do this with the file from our GitHub page.

## The steps

### 1. Windows

Click **Get it from Microsoft**. The app shows with pictures how to download the Windows 11 ISO. When the download is finished, the app finds the file in your Downloads folder by itself. You can also choose an ISO you already have.

It must be an original Windows 11 for x64 with version 25H2 or newer.

### 2. Setup

Choose what you want to make:

- **USB stick** works on every PC and is the best choice.
- **Only the ISO file** is for a virtual machine or your own USB tool.

If you install on this same PC, also add its **network drivers**. Then Wi-Fi works right after the installation. Turn it off when the ISO is for another PC or a virtual machine.

### 3. Your PC

Choose your user name, the name of the PC, the time zone and the keyboard. The app starts with the keyboard of this PC. The new Windows only gets the keyboard you choose here, and you can add more later.

You can add a folder of up to 4 GB. Its files are on the desktop of the new Windows. Everyone who gets the ISO can open them, so leave out private files.

### 4. Settings

Choices about Microsoft Defender, processor protections, memory integrity, Windows updates and drivers. All of them start with the safe value. [Security](../app/security.md) explains what each one means.

### 5. Apps

**Install RX Launcher** is ticked by default. The first setup then downloads the newest version of our [game launcher](https://github.com/mih7ael/raspberry-x-launcher).

Choose the browser that is installed for you, and the apps that are removed. Edge is removed by default, so choose another browser here.

### 6. Create

Check your choices and click **Create ISO**. Keep the app open until it is finished.

### 7. Flash USB

This step is only there when you use a stick. Choose it and click **Flash USB**. You can also click **Finish** and write the stick later, with **Flash a USB stick from an existing ISO** on the start page.

The app only offers USB drives with 16 GB or more that do not have Windows on them.

> [!WARNING]
> Everything on the USB stick is deleted.

Next: [Install Windows](install-windows.md)
