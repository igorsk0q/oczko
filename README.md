# Oczko Deluxe, aplikacja na iPhone (iOS 26, Liquid Glass)

Projekt SwiftUI generowany przez XcodeGen. Codemagic buduje z niego niepodpisane IPA, a AltStore podpisuje je Twoim Apple ID.

## Co trzeba zmienić przed pierwszym buildem

- W `project.yml` zamień `com.twojanazwa.oczko` na własny, unikalny identyfikator.
- Opcjonalnie dodaj ikonę (Assets.xcassets z AppIcon). Bez niej aplikacja też się zbuduje.

## Krok 1: GitHub

1. Załóż prywatne repozytorium na github.com (New repository, zaznacz Private).
2. Wrzuć zawartość tego folderu do repozytorium (na przeglądarce: Add file → Upload files).
3. Gałąź musi nazywać się `main`.

## Krok 2: Codemagic

1. Wejdź na codemagic.io i zaloguj się kontem GitHub.
2. Add application → wybierz repozytorium → wybierz „Codemagic YAML” (plik `codemagic.yaml` w głównym katalogu).
3. Start new build. Build trwa kilka minut. Gotowy plik `Oczko.ipa` pobierzesz z sekcji Artifacts.

Codemagic wymaga konta, a macOS ma darmowy limit minut miesięcznie. Build nie wymaga płatnego konta Apple Developer.

## Krok 3: AltStore

1. Na komputerze (Windows lub Mac) zainstaluj AltServer z altstore.io i uruchom go.
2. Podłącz iPhone kablem, zaufaj komputerowi na telefonie.
3. Z menu AltServer wybierz „Install AltStore” → swój iPhone → zaloguj się Apple ID (może być darmowe).
4. Na iPhonie otwórz AltStore, przejdź do zakładki My Apps, dotknij „+” i wskaż `Oczko.ipa`.

Uwagi:
- Przy darmowym Apple ID aplikacja wygasa po 7 dniach. AltStore odnawia ją automatycznie, gdy iPhone i komputer są w tej samej sieci Wi-Fi, a AltServer działa.
- Liquid Glass działa tylko na iOS 26 i nowszym.
- Nie instaluj IPA z nieznanego źródła. Ten plik budujesz sam z własnego kodu.

## Pliki

- `project.yml`: konfiguracja projektu dla XcodeGen (cel iOS 26).
- `Sources/OczkoApp.swift`: punkt wejścia aplikacji.
- `Sources/GameModel.swift`: zasady gry, talia, żetony, osiągnięcia, tryb dewelopera (kod 2028).
- `Sources/Views.swift`: ekrany z efektem Liquid Glass (`glassEffect`, `buttonStyle(.glass)`).
- `codemagic.yaml`: build niepodpisanej IPA.
