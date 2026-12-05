# Twin Realms

**Два туннеля WireGuard в одном Android-приложении.**  
**Two WireGuard tunnels in one Android app.**

`Android 10+` · `ARM64` · `Early Access`

[**Скачать APK / Download APK**](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4) · [Все версии / All releases](https://github.com/ardorian666/twin-realms-release/releases) · [Русский](#ru) · [English](#en)

---

<a name="ru"></a>

## 🇷🇺 Русский

**Twin Realms** — VPN-клиент для Android. Он позволяет одновременно подключиться к двум WireGuard-серверам и выбрать маршрут для каждого приложения, домена или IP-подсети. Например, браузер может идти через один туннель, а Jellyfin и другие сервисы домашней сети — через другой.

- **Два независимых подключения.** У каждого портала свой профиль WireGuard.
- **Раздельная маршрутизация.** Правила по приложениям, доменам и IP-подсетям.
- **Свои серверы.** Приложение не предоставляет VPN-сервис: нужен хотя бы один рабочий профиль `.conf`.

### Быстрый старт

1. Открой [релиз Android](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4) и скачай файл **.apk** из раздела **Assets**. Архив **Source code** не нужен для установки.
2. Установи APK, импортируй профиль `.conf` и назначь его первому порталу.
3. Направь через портал одно приложение и проверь подключение. Для второго портала добавь отдельный профиль и назначь другое приложение.

Подробная установка, переход с debug-сборки и разбор ошибок описаны [на странице релиза](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4). Это ранняя сборка: для проверки используй отдельные тестовые профили. Версия для Windows в разработке.

---

<a name="en"></a>

## 🇬🇧 English

**Twin Realms** is a VPN client for Android. It connects to two WireGuard servers at once and lets you choose routes by app, domain, or IP subnet. For example, your browser can use one tunnel while Jellyfin and other home-network services use the other.

- **Two independent connections.** Each portal has its own WireGuard profile.
- **Split routing.** Set rules for apps, domains, and IP subnets.
- **Bring your own server.** Twin Realms is not a VPN provider. You need at least one working `.conf` profile.

### Quick start

1. Open the [Android release](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4) and download the **.apk** under **Assets**. You don't need the **Source code** archive to install the app.
2. Install the APK, import a `.conf` profile, and assign it to the first portal.
3. Route one app through that portal and test the connection. For the second portal, add a separate profile and assign a different app.

See the [release notes](https://github.com/ardorian666/twin-realms-release/releases/tag/v0.1.4) for detailed installation steps, switching from a debug build, and troubleshooting. This is an early build: use separate test profiles. The Windows version is in development.

---

[Сообщить об ошибке / Report an issue](https://github.com/ardorian666/twin-realms-release/issues) · [Лицензия / License: GPL-3.0](LICENSE)
