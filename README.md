# anixart-ios

Неофициальный клиент Anixart для iPhone и iPad. Исходная лицензия MIT и сведения об авторстве сохранены в LICENSE.

## Сборка

Откройте anixart-ios.xcodeproj в Xcode и выберите схему iOSAnixart.
Для локальной сборки без подписи выполните `bash build-beta.command` на Mac с Xcode.
Для GitHub Actions запустите Build iOS App вручную. Артефакт содержит Anixart.ipa без подписи.

## Проверки

`python3 scripts/check_ios.py` проверяет ресурсы, локализации, схему Xcode и библиотеки.
