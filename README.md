# Twin Realms

**Два туннеля WireGuard в одном клиенте.**  
**Two WireGuard tunnels in one VPN client.**

`Android 10+ · ARM64 · Early Access` · `Windows x64`

[Русский](#ru) · [English](#en) · [Все версии / All releases](https://github.com/ardorian666/twin-realms-release/releases)

| Платформа / Platform | Доступность / Availability |
| --- | --- |
| **Android 10+ · ARM64** | [v0.1.4 · Скачать APK / Download APK](https://github.com/ardorian666/twin-realms-release/releases/download/v0.1.4/Twin-Realms-0.1.4-Android-arm64.apk) |
| **Windows x64** | [v0.1.0](https://github.com/ardorian666/twin-realms-release/releases/tag/windows-v0.1.0) · [Установщик / Installer](https://github.com/ardorian666/twin-realms-release/releases/download/windows-v0.1.0/TwinRealms-Windows-x64-Setup.exe) · [Переносной ZIP / Portable ZIP](https://github.com/ardorian666/twin-realms-release/releases/download/windows-v0.1.0/TwinRealms-Windows-x64-Portable.zip) |

---

<a name="ru"></a>

## 🇷🇺 Русский

### Android

**Twin Realms** — VPN-клиент для Android. Он позволяет одновременно подключиться к двум WireGuard-серверам и выбрать маршрут для каждого приложения, домена или IP-подсети. Например, браузер может идти через один туннель, а Jellyfin и другие сервисы домашней сети — через другой.

- **Два независимых подключения.** У каждого портала свой профиль WireGuard.
- **Раздельная маршрутизация.** Правила по приложениям, доменам и IP-подсетям.
- **Свои серверы.** Приложение не предоставляет VPN-сервис: нужен хотя бы один рабочий профиль `.conf`.

#### Быстрый старт

1. Открой [релиз Android](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4) и скачай файл **.apk** из раздела **Assets**. Архив **Source code** не нужен для установки.
2. Установи APK, импортируй профиль `.conf` и назначь его первому порталу.
3. Направь через портал одно приложение и проверь подключение. Для второго портала добавь отдельный профиль и назначь другое приложение.

Подробная установка, переход с debug-сборки и разбор ошибок описаны [на странице релиза](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4). Это ранняя сборка: для проверки используй отдельные тестовые профили.

<a name="windows-ru"></a>

### Windows x64

Два подключения WireGuard в одном клиенте. Можно направить весь трафик через один VPN, а отдельные приложения, сайты или подсети через второй. Профили импортируются из `.conf` один раз и хранятся зашифрованными в вашей учётной записи Windows.

**Скачать v0.1.0:** [Установщик EXE](https://github.com/ardorian666/twin-realms-release/releases/download/windows-v0.1.0/TwinRealms-Windows-x64-Setup.exe) · [Переносной ZIP](https://github.com/ardorian666/twin-realms-release/releases/download/windows-v0.1.0/TwinRealms-Windows-x64-Portable.zip) · [Описание выпуска](https://github.com/ardorian666/twin-realms-release/releases/tag/windows-v0.1.0)

Выберите **установщик**, если нужен запуск при входе в Windows или автоматическое подключение с последними настройками. Если установка не нужна, распакуйте весь **ZIP** и запустите `TwinRealms.exe`: значок в области уведомлений работает, автозапуск недоступен. Клиент не включает VPN-подписку или ключи; понадобятся ваши файлы WireGuard `.conf`.

---

<a name="en"></a>

## 🇬🇧 English

### Android

**Twin Realms** is a VPN client for Android. It connects to two WireGuard servers at once and lets you choose routes by app, domain, or IP subnet. For example, your browser can use one tunnel while Jellyfin and other home-network services use the other.

- **Two independent connections.** Each portal has its own WireGuard profile.
- **Split routing.** Set rules for apps, domains, and IP subnets.
- **Bring your own server.** Twin Realms is not a VPN provider. You need at least one working `.conf` profile.

#### Quick start

1. Open the [Android release](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4) and download the **.apk** under **Assets**. You don't need the **Source code** archive to install the app.
2. Install the APK, import a `.conf` profile, and assign it to the first portal.
3. Route one app through that portal and test the connection. For the second portal, add a separate profile and assign a different app.

See the [release notes](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4) for detailed installation steps, switching from a debug build, and troubleshooting. This is an early build: use separate test profiles.

<a name="windows-en"></a>

### Windows x64

Two WireGuard connections in a single client. Route all traffic through one VPN and reserve the second for specific apps, websites, or subnets. Import your `.conf` profiles once; they’re stored encrypted for your Windows account.

**Download v0.1.0:** [EXE installer](https://github.com/ardorian666/twin-realms-release/releases/download/windows-v0.1.0/TwinRealms-Windows-x64-Setup.exe) · [Portable ZIP](https://github.com/ardorian666/twin-realms-release/releases/download/windows-v0.1.0/TwinRealms-Windows-x64-Portable.zip) · [Release notes](https://github.com/ardorian666/twin-realms-release/releases/tag/windows-v0.1.0)

Choose the **installer** if you want to launch at Windows sign-in or connect automatically using the last saved settings. To run without installing, extract the full **ZIP** and open `TwinRealms.exe`. The tray icon works, but sign-in launch is unavailable in the portable copy. A VPN subscription and keys are not included; use your own WireGuard `.conf` files.

---

[Сообщить об ошибке / Report an issue](https://github.com/ardorian666/twin-realms-release/issues) · [Лицензия / License: GPL-3.0](LICENSE)
