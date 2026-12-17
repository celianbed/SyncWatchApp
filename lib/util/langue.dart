// Langue de l'app : le français, et lui seul pour l'instant.
//
// Sans cette déclaration, Flutter retombe sur l'anglais pour ses propres
// textes (« Copy / Paste » à l'appui long, bulle « Back » du bouton retour,
// sélecteurs), au milieu d'une app entièrement en français.
//
// Le projet iOS déclare la même langue (CFBundleLocalizations dans
// Info.plist, developmentRegion dans project.pbxproj) : c'est ce qu'affiche la
// fiche App Store dans « Langues ».
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const localeApp = Locale('fr');
const localesPrisesEnCharge = [localeApp];
const deleguesLocalisation = GlobalMaterialLocalizations.delegates;
