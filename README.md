# Home Quest — Flutter MVP

Приложение для Android и iOS с синхронизацией через Firebase.

## Что уже реализовано
- регистрация и вход по email/паролю;
- создание семейной комнаты родителем;
- подключение второго устройства по шестизначному коду;
- общие задания в Cloud Firestore;
- ребёнок отмечает задание выполненным;
- родитель подтверждает задание и начисляет баллы;
- список наград, который виден на обоих устройствах.

## Важно
Это исходный MVP, а не готовая публикация в магазинах. Для релиза нужно настроить Firebase-проект, добавить фирменные значки и скриншоты, проверить тексты политики конфиденциальности, возрастные требования, разрешения, тестирование и подпись сборок. Не публикуйте приложение до проверки правил безопасности и сценариев семьи.

## Настройка
1. Установите Flutter SDK, Android Studio и Xcode (для сборки iOS нужен Mac).
2. Создайте проект Firebase: https://console.firebase.google.com/
3. В Firebase включите Authentication → Email/Password и создайте Cloud Firestore.
4. Установите FlutterFire CLI и выполните:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Команда создаст `lib/firebase_options.dart`. Если хотите использовать сгенерированный файл, замените `Firebase.initializeApp()` в `main.dart` на:
   ```dart
   await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
   ```
   и добавьте импорт `firebase_options.dart`.
5. Установите Firebase CLI, войдите и выберите проект:
   ```bash
   npm install -g firebase-tools
   firebase login
   firebase use --add
   ```
6. Разверните функции и правила:
   ```bash
   cd functions
   npm install
   cd ..
   firebase deploy --only functions,firestore:rules
   ```
7. Получите пакеты и запустите:
   ```bash
   flutter pub get
   flutter run
   ```

## Сборки
Android:
```bash
flutter build appbundle --release
```
Файл для Google Play: `build/app/outputs/bundle/release/app-release.aab`.

iOS (на Mac с Xcode):
```bash
flutter build ipa --release
```
Затем загрузите сборку через Xcode Organizer / Transporter в App Store Connect.

## Что необходимо усилить перед публичным релизом
- подтверждение родительского согласия и возрастной/детской privacy-проверки;
- ограничение частоты попыток ввода кода семьи и срок действия/ротация кода;
- безопасная процедура восстановления доступа и выхода ребёнка из семьи;
- отдельные профили нескольких детей и родительские приглашения;
- полноценный поток обмена наградами и подтверждение их выдачи;
- тесты Firestore Rules и Cloud Functions, мониторинг и резервное копирование.
