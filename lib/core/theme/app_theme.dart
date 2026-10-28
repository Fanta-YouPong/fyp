import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';

/// Scala tipografica dei NUMERI: punteggi, prezzi, posizioni, voti, delta.
///
/// Sta qui e non in `app_tokens.dart` per due motivi. Il primo: `app_tokens` è
/// Dart puro, senza import di material, e quella purezza — testabile senza
/// Flutter — è una proprietà da conservare. Il secondo: la tipografia vive già
/// in questo file, e un secondo luogo significherebbe raccoglierla da due punti
/// al futuro refactor tipografico, cioè peggiorare il debito che quel refactor
/// deve chiudere (docs/design-export-inventory.md §3.5).
///
/// Sono `static const` di una classe, non variabili locali di [buildAppTheme]:
/// dentro la funzione sarebbero irraggiungibili dai widget.
///
/// `TextTheme` di Material non può ospitarli: non ha un asse "numerico", e non
/// sa esprimere «stesso slot, famiglia diversa a seconda del contenuto».
///
/// La famiglia è **Archivo**, bundlata in `pubspec.yaml` con i pesi 700 e 800.
/// Prima della Fase 3b questi stili erano senza `fontFamily` di proposito:
/// dichiararla puntando a un font assente avrebbe fatto ripiegare Flutter in
/// silenzio sul font di sistema, dando l'illusione che la tipografia fosse a
/// posto.
abstract final class AppNumeric {
  /// REGOLA per ogni stile di questa classe: cifre tabulari, sempre.
  ///
  /// Senza, in una colonna di punteggi le cifre hanno larghezze diverse (un `1`
  /// è più stretto di un `8`) e i numeri ballano fra le righe. È lo stesso
  /// problema del `minWidth` sulla casella dell'indice, spostato DENTRO il
  /// numero invece che accanto: là si stabilizza la scatola, qui la cifra.
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  /// I numeri hanno una famiglia propria: non e' una variante del testo.
  static const String _archivo = 'Archivo';

  /// Totale di giornata: il numero più grande dell'app.
  static const TextStyle score = TextStyle(
    fontSize: 46,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.38, // -.03em a 46px
    height: 1,
    fontFamily: _archivo,
    fontFeatures: _tabular,
  );

  /// Prezzo in crediti, budget residuo.
  static const TextStyle price = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1,
    fontFamily: _archivo,
    fontFeatures: _tabular,
  );

  /// Posizione in classifica.
  static const TextStyle rank = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    height: 1,
    fontFamily: _archivo,
    fontFeatures: _tabular,
  );

  /// Cifra della pastiglia del voto, misura di riferimento (`md`).
  ///
  /// Le taglie `sm` e `lg` della pastiglia derivano da qui con `copyWith`:
  /// l'export dichiara un solo gradino numerico per il voto, le altre due
  /// misure sono varianti del componente, non slot della scala.
  static const TextStyle vote = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    height: 1,
    fontFamily: _archivo,
    fontFeatures: _tabular,
  );

  /// Variazione di posizione (`+3`, `−1`).
  static const TextStyle delta = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    height: 1,
    fontFamily: _archivo,
    fontFeatures: _tabular,
  );
}

/// Etichetta TECNICA: micro-testo di sistema.
///
/// Timestamp, unita' di un conto alla rovescia, abbreviazioni di intestazione
/// (`GIORN.`), marcatori di stato (`UFF.`), codici. Non e' un'etichetta
/// qualunque piccola: e' un dato di SISTEMA, e il tracking largo fa il lavoro
/// che nel vecchio export faceva il monospazio — separa i caratteri e segnala
/// «questo non e' prosa».
///
/// Sta qui e non nel `textTheme` perche' Material non ha questo ruolo: i
/// dodici slot sono gia' assegnati e nessuno di essi significa «micro-dato di
/// sistema». Aggiungerne uno vorrebbe dire piegare `labelSmall`, che e'
/// l'etichetta normale.
///
/// **Niente terza famiglia.** L'export usava IBM Plex Mono in 22 punti; il
/// sistema ha due famiglie e questa e' Manrope 700, non un monospazio.
///
/// Il maiuscoletto NON e' applicato dallo stile: si scrive nella stringa dove
/// e' semanticamente corretto. Uno stile che alza le lettere da solo rende
/// impossibile scrivere un dato che maiuscolo non va.
///
/// Se l'elemento e' principalmente un NUMERO si usa [AppNumeric], non questo.
abstract final class AppTypography {
  /// `--fyp-technical-*`: 10.5 / 700 / tracking .08em / interlinea 1.2.
  static const TextStyle technical = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.84, // .08em a 10.5px
    height: 1.2,
  );
}

/// Tema chiaro dell'app: UNICA fonte di verità per colori, tipografia e stile
/// dei componenti Material. I widget leggono da qui (Theme.of/context) e non
/// definiscono valori propri.
///
/// La dark mode futura si otterrà con un secondo ThemeData che ridefinisce
/// ColorScheme e superfici, senza toccare le schermate.
ThemeData buildAppTheme() {
  const colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.brandBlue,
    onPrimary: Colors.white,
    primaryContainer: AppColors.brandBlueSoft,
    onPrimaryContainer: AppColors.brandDark,
    secondary: AppColors.brandDark,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.brandBlueSoft,
    onSecondaryContainer: AppColors.brandDark,
    tertiary: AppColors.successInk,
    onTertiary: Colors.white,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorSoft,
    onErrorContainer: AppColors.error,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,
    surfaceContainerHighest: AppColors.surfaceDim,
    surfaceContainerLow: AppColors.background,
    outline: AppColors.border,
    outlineVariant: AppColors.divider,
    shadow: Colors.black,
    scrim: AppColors.scrim,
    inverseSurface: AppColors.brandDark,
    onInverseSurface: Colors.white,
    inversePrimary: AppColors.brandBlueSoft,
  );

  // La scala del DS ha SEI slot di testo, il textTheme di Material ne ha
  // dodici: la mappa non e' 1:1 e non la si inventa. I sei allineamenti qui
  // sotto sono quelli deterministici gia' fissati in
  // docs/design-export-inventory.md §3.4; i sei slot Material senza
  // corrispettivo nell'export (headlineSmall, titleLarge, titleSmall,
  // bodyMedium, labelLarge, labelMedium) restano ai loro valori, perche'
  // decidere cosa diventano e' una scelta di design, non una conversione.
  const textTheme = TextTheme(
    // DS `display` 40/800/-.03em/1.05.
    // Le cifre tabulari NON vengono dall'export: sono gia' qui perche' questo
    // slot porta punteggi e budget, e toglierle farebbe ballare le colonne.
    displaySmall: TextStyle(
      fontSize: 40,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary,
      letterSpacing: -1.2, // -.03em a 40px
      fontFeatures: [FontFeature.tabularFigures()],
      height: 1.05,
    ),
    // DS `headline` 22/800/-.015em/1.15. Titolo di pagina fuori AppBar.
    headlineMedium: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary,
      letterSpacing: -0.33, // -.015em a 22px
      height: 1.15,
    ),
    headlineSmall: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
      height: 1.25,
    ),
    // Titolo AppBar / sezioni maggiori.
    titleLarge: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: AppColors.brandDark,
      height: 1.3,
    ),
    // DS `title` 16/800/1.25. Titoli di card e sezione.
    titleMedium: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary,
      height: 1.25,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
      height: 1.3,
    ),
    // DS `body` 15/500/1.5. Corpo del testo.
    bodyLarge: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: AppColors.textPrimary,
      height: 1.5,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: AppColors.textPrimary,
      height: 1.45,
    ),
    // DS `body-sm` 13/500/1.45. Supporto: SEMPRE secondario.
    bodySmall: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: AppColors.textSecondary,
      height: 1.45,
    ),
    // Testo dei bottoni.
    labelLarge: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
    labelMedium: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AppColors.textSecondary,
      height: 1.2,
    ),
    // DS `label` 11/700/.1em/1.2.
    labelSmall: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: AppColors.textSecondary,
      height: 1.2,
      letterSpacing: 1.1, // .1em a 11px
    ),
  );

  final roundedMd = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
  );

  return ThemeData(
    useMaterial3: true,
    // Manrope e' il font dell'INTERFACCIA (`--fyp-font-ui`). Impostarlo qui lo
    // applica a tutto il textTheme in un colpo solo; i numeri lo scavalcano
    // slot per slot con Archivo, via AppNumeric.
    fontFamily: 'Manrope',
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    textTheme: textTheme,
    dividerColor: AppColors.divider,
    splashFactory: InkSparkle.splashFactory,

    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: AppColors.border)),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.brandDark,
      ),
      iconTheme: IconThemeData(color: AppColors.textPrimary),
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.brandBlueSoft,
      height: 68,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? AppColors.brandDark : AppColors.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? AppColors.brandDark : AppColors.textSecondary,
        );
      }),
    ),

    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.brandBlueSoft,
      selectedIconTheme: IconThemeData(color: AppColors.brandDark),
      unselectedIconTheme: IconThemeData(color: AppColors.textSecondary),
      selectedLabelTextStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.brandDark,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      ),
    ),

    // BOTTONE PRIMARIO = INCHIOSTRO DI BRAND, non il blu d'azione.
    //
    // I due blu hanno due mestieri: `brandDark` #042E65 e' l'inchiostro
    // (titoli, numeri, superfici di enfasi, **bottone primario**), `brandBlue`
    // #0F64A6 e' l'azione TESTUALE (link, «Fine», «Password dimenticata?»,
    // focus). Il primario riempito col blu d'azione lasciava il sistema senza
    // il gradino piu' scuro proprio dove serve piu' peso, e rendeva
    // indistinguibile un bottone pieno da un link.
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.brandDark,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.surfaceDim,
        disabledForegroundColor: AppColors.textDisabled,
        minimumSize: const Size(64, AppLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        shape: roundedMd,
        elevation: 0,
        textStyle: textTheme.labelLarge,
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.brandDark,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.surfaceDim,
        disabledForegroundColor: AppColors.textDisabled,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        minimumSize: const Size(64, AppLayout.minTouchTarget),
        shape: roundedMd,
        textStyle: textTheme.labelLarge,
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.brandBlue,
        side: const BorderSide(color: AppColors.brandBlue, width: 1.5),
        minimumSize: const Size(64, AppLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        shape: roundedMd,
        textStyle: textTheme.labelLarge,
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.brandBlue,
        minimumSize: const Size(48, AppLayout.minTouchTarget),
        shape: roundedMd,
        textStyle: textTheme.labelLarge,
      ),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      hintStyle: const TextStyle(color: AppColors.textDisabled),
      labelStyle: const TextStyle(color: AppColors.textSecondary),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.brandBlue, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.error, width: 2),
      ),
    ),

    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.border),
      ),
    ),

    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceDim,
      selectedColor: AppColors.brandBlueSoft,
      side: const BorderSide(color: Colors.transparent),
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.brandDark,
      contentTextStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      shape: roundedMd,
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      titleTextStyle: textTheme.headlineSmall,
      contentTextStyle: textTheme.bodyMedium,
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      dragHandleColor: AppColors.border,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
    ),

    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.brandDark,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.brandBlue,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: AppColors.divider,
      labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      unselectedLabelStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    ),

    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.textSecondary,
      titleTextStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      subtitleTextStyle: TextStyle(
        fontSize: 13,
        color: AppColors.textSecondary,
      ),
    ),

    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.brandBlue,
      foregroundColor: Colors.white,
      elevation: 2,
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.brandBlue,
      linearTrackColor: AppColors.surfaceDim,
      circularTrackColor: AppColors.surfaceDim,
    ),

    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
      space: 1,
    ),
  );
}
