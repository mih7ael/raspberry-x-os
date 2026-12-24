# Security

[Documentation](../README.md) › Security

A profile never turns off your protection. The switches below are under **Privacy > Security** and **Updates > Settings**. Change them only if you know what you give up.

| Setting | Default | If you turn it off |
| --- | --- | --- |
| **Microsoft Defender** | On | The PC has no virus protection until you install another antivirus. |
| **SmartScreen** | On | Windows does not warn about unknown or harmful downloads. |
| **Windows Firewall** | On | Other devices can reach programs on your PC more easily. |
| **Ask before apps change the PC** | On | Programs get administrator rights without asking you. |
| **Processor protections** | On | Old processors can get a little faster. Harmful programs can read passwords from memory more easily. |
| **Memory integrity** | Windows decides | Can give some FPS on older PCs. The PC is easier to attack. |
| **Windows updates** | Automatic | No security fixes, and the Microsoft Store can stop working. |

> [!WARNING]
> Games with anti-cheat can refuse to start when a protection is off. FACEIT, for example, can ask for memory integrity.

## Turn off Microsoft Defender

Windows ignores the switch while **Tamper Protection** is on. No app is allowed to turn that off, so you do it yourself. The app opens the right page and continues when it is off.

## The account

Your account has no password after the installation. To add one, open the accounts page of Windows under **System > This PC**.

## The app itself

Raspberry X Manager opens with administrator rights, because it changes Windows. Its files are in `C:\RaspberryX`, a folder that normal programs cannot change. It collects no data about you. It goes online for app updates, for Windows updates and for apps you install.
