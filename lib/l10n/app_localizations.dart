import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_si.dart';
import 'app_localizations_ta.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('si'),
    Locale('ta'),
  ];

  /// Bottom navigation tab
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom navigation tab
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// Bottom navigation tab
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get navSell;

  /// Bottom navigation tab
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get navChats;

  /// Bottom navigation tab and Account screen title
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get navAccount;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Easy Idama'**
  String get signInTitle;

  /// No description provided for @signInPitch.
  ///
  /// In en, this message translates to:
  /// **'Save listings, chat with sellers and list your own property.'**
  String get signInPitch;

  /// No description provided for @signInOrCreate.
  ///
  /// In en, this message translates to:
  /// **'Sign in or create account'**
  String get signInOrCreate;

  /// No description provided for @continueWithPhone.
  ///
  /// In en, this message translates to:
  /// **'Continue with phone number'**
  String get continueWithPhone;

  /// No description provided for @myListings.
  ///
  /// In en, this message translates to:
  /// **'My listings'**
  String get myListings;

  /// No description provided for @savedListings.
  ///
  /// In en, this message translates to:
  /// **'Saved listings'**
  String get savedListings;

  /// No description provided for @savedSearches.
  ///
  /// In en, this message translates to:
  /// **'Saved searches and alerts'**
  String get savedSearches;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @publicProfile.
  ///
  /// In en, this message translates to:
  /// **'Your public profile'**
  String get publicProfile;

  /// No description provided for @compareListings.
  ///
  /// In en, this message translates to:
  /// **'Compare listings'**
  String get compareListings;

  /// No description provided for @lawyersSurveyors.
  ///
  /// In en, this message translates to:
  /// **'Lawyers and surveyors'**
  String get lawyersSurveyors;

  /// No description provided for @adminDashboard.
  ///
  /// In en, this message translates to:
  /// **'Admin dashboard'**
  String get adminDashboard;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @helpGuide.
  ///
  /// In en, this message translates to:
  /// **'Help and buying guide'**
  String get helpGuide;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Menus and main screens. Listings stay in the language they were written in.'**
  String get languageSubtitle;

  /// Follow the device language
  ///
  /// In en, this message translates to:
  /// **'Phone language'**
  String get languageSystem;

  /// No description provided for @translationNote.
  ///
  /// In en, this message translates to:
  /// **'Sinhala and Tamil translations are new. Tell us if something reads wrong.'**
  String get translationNote;

  /// No description provided for @sectionNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get sectionNotifications;

  /// No description provided for @pushNotifications.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get pushNotifications;

  /// No description provided for @pushNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New messages, alerts and updates on your listings'**
  String get pushNotificationsSubtitle;

  /// No description provided for @sectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get sectionSecurity;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @sectionPersonalisation.
  ///
  /// In en, this message translates to:
  /// **'Personalisation'**
  String get sectionPersonalisation;

  /// No description provided for @yourInterests.
  ///
  /// In en, this message translates to:
  /// **'Your interests'**
  String get yourInterests;

  /// No description provided for @yourInterestsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Property types and districts for your home screen'**
  String get yourInterestsSubtitle;

  /// No description provided for @sectionApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get sectionApp;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdates;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @sectionLegal.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get sectionLegal;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @termsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get termsOfService;

  /// No description provided for @openSourceLicences.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get openSourceLicences;

  /// No description provided for @sectionDanger.
  ///
  /// In en, this message translates to:
  /// **'Danger zone'**
  String get sectionDanger;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently removes your profile, listings and messages'**
  String get deleteAccountSubtitle;

  /// No description provided for @toolAreaPrice.
  ///
  /// In en, this message translates to:
  /// **'Price compared with the area'**
  String get toolAreaPrice;

  /// No description provided for @toolLoan.
  ///
  /// In en, this message translates to:
  /// **'Loan repayment estimate'**
  String get toolLoan;

  /// No description provided for @toolNearby.
  ///
  /// In en, this message translates to:
  /// **'What\'s nearby'**
  String get toolNearby;

  /// No description provided for @toolChecklist.
  ///
  /// In en, this message translates to:
  /// **'Before you buy'**
  String get toolChecklist;

  /// No description provided for @findProfessional.
  ///
  /// In en, this message translates to:
  /// **'Find a lawyer or surveyor'**
  String get findProfessional;

  /// No description provided for @addToCompare.
  ///
  /// In en, this message translates to:
  /// **'Add to compare'**
  String get addToCompare;

  /// No description provided for @removeFromCompare.
  ///
  /// In en, this message translates to:
  /// **'Remove from compare'**
  String get removeFromCompare;

  /// No description provided for @reportListing.
  ///
  /// In en, this message translates to:
  /// **'Report listing'**
  String get reportListing;

  /// No description provided for @getSearchAlerts.
  ///
  /// In en, this message translates to:
  /// **'Get alerts for this search'**
  String get getSearchAlerts;

  /// Pay to feature a listing
  ///
  /// In en, this message translates to:
  /// **'Boost'**
  String get boost;

  /// No description provided for @toolTransferCosts.
  ///
  /// In en, this message translates to:
  /// **'Stamp duty and transfer costs'**
  String get toolTransferCosts;

  /// No description provided for @wantedTitle.
  ///
  /// In en, this message translates to:
  /// **'Buyers are looking for'**
  String get wantedTitle;

  /// No description provided for @wantedPost.
  ///
  /// In en, this message translates to:
  /// **'Post what you want'**
  String get wantedPost;

  /// No description provided for @wantedMine.
  ///
  /// In en, this message translates to:
  /// **'Your wanted requests'**
  String get wantedMine;

  /// No description provided for @wantedRespond.
  ///
  /// In en, this message translates to:
  /// **'I have a match'**
  String get wantedRespond;

  /// No description provided for @makeOffer.
  ///
  /// In en, this message translates to:
  /// **'Make an offer'**
  String get makeOffer;

  /// No description provided for @offerAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get offerAccept;

  /// No description provided for @offerDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get offerDecline;

  /// No description provided for @offerCounter.
  ///
  /// In en, this message translates to:
  /// **'Counter'**
  String get offerCounter;

  /// No description provided for @purposeSale.
  ///
  /// In en, this message translates to:
  /// **'For sale'**
  String get purposeSale;

  /// No description provided for @purposeRent.
  ///
  /// In en, this message translates to:
  /// **'For rent'**
  String get purposeRent;

  /// No description provided for @purposeLease.
  ///
  /// In en, this message translates to:
  /// **'For lease'**
  String get purposeLease;

  /// No description provided for @purposeAny.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get purposeAny;

  /// No description provided for @plotsTitle.
  ///
  /// In en, this message translates to:
  /// **'Plots in this block'**
  String get plotsTitle;

  /// No description provided for @marketTrends.
  ///
  /// In en, this message translates to:
  /// **'Market trends'**
  String get marketTrends;

  /// No description provided for @deedCheck.
  ///
  /// In en, this message translates to:
  /// **'Get the documents checked'**
  String get deedCheck;

  /// No description provided for @deedChecks.
  ///
  /// In en, this message translates to:
  /// **'Document checks'**
  String get deedChecks;

  /// No description provided for @agencyTeam.
  ///
  /// In en, this message translates to:
  /// **'Agency team'**
  String get agencyTeam;

  /// No description provided for @boostCredits.
  ///
  /// In en, this message translates to:
  /// **'Boost credits'**
  String get boostCredits;

  /// No description provided for @bulkUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload listings from a spreadsheet'**
  String get bulkUpload;

  /// No description provided for @scamWarning.
  ///
  /// In en, this message translates to:
  /// **'Never pay an advance before you see the property and the deed. Easy Idama will never ask you to pay a seller.'**
  String get scamWarning;

  /// No description provided for @phoneVerified.
  ///
  /// In en, this message translates to:
  /// **'Phone verified'**
  String get phoneVerified;

  /// No description provided for @mapLayers.
  ///
  /// In en, this message translates to:
  /// **'Map layers'**
  String get mapLayers;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'si', 'ta'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'si':
      return AppLocalizationsSi();
    case 'ta':
      return AppLocalizationsTa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
