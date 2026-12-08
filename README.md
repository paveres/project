# Project

Рабочее название. Соцсеть «Twitter + Telegram»: лента постов и истории + чаты, группы и каналы.

Нативное iOS-приложение на SwiftUI, iOS 26+. Liquid Glass системный: навбар (`TabView`), кнопки в шапке (`toolbar`) и шиты стеклянные сами по себе, своих эффектов нет.

## Структура

```
project/
├── project.yml                 # описание проекта для XcodeGen
├── .github/workflows/build.yml # сборка на GitHub (macOS runner)
├── Design/
│   ├── Logo/logo-source.png    # исходник логотипа
│   └── References/             # референсы экранов (в приложение не входят)
├── Resources/
│   └── Assets.xcassets/
│       ├── AppIcon.appiconset  # иконка приложения 1024×1024, вырезана из Design/Logo
│       ├── AccentColor.colorset
│       ├── Avatars/            # аватарки пользователей
│       ├── Stories/            # обложки историй
│       └── Media/              # фото в постах
└── Sources/
    ├── App/                    # точка входа, навбар
    ├── Core/                   # модели и временные данные
    ├── DesignSystem/           # цвета, размеры, аватар
    └── Features/
        ├── Feed/               # главная: шапка, истории, посты
        ├── Explore/            # обзор и поиск
        ├── Create/             # новый пост («+»)
        ├── Chats/              # Telegram-часть
        └── Activity/           # лайки и уведомления
```

Иконки — SF Symbols (те же, что на референсе): `house.fill`, `safari`, `plus`, `person.3`, `heart`, `bell`, `line.3.horizontal`, `ellipsis.bubble`, `arrowshape.turn.up.right`.

## Сборка

Каждый пуш в `main` собирает приложение в GitHub Actions. Готовый `Project-unsigned.ipa` лежит в артефактах запуска (Actions → запуск → Artifacts). Его можно поставить на iPhone через Sideloadly или AltStore.

