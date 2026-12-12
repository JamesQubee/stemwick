import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'strings_en.dart';
import 'strings_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of Strings
/// returned by `Strings.of(context)`.
///
/// Applications need to include `Strings.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/strings.dart';
///
/// return MaterialApp(
///   localizationsDelegates: Strings.localizationsDelegates,
///   supportedLocales: Strings.supportedLocales,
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
/// be consistent with the languages listed in the Strings.supportedLocales
/// property.
abstract class Strings {
  Strings(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static Strings of(BuildContext context) {
    return Localizations.of<Strings>(context, Strings)!;
  }

  static const LocalizationsDelegate<Strings> delegate = _StringsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('ru')];

  /// No description provided for @navBouquet.
  ///
  /// In en, this message translates to:
  /// **'Bouquet'**
  String get navBouquet;

  /// No description provided for @navWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get navWeekly;

  /// No description provided for @navClasses.
  ///
  /// In en, this message translates to:
  /// **'Classes'**
  String get navClasses;

  /// No description provided for @navOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// No description provided for @lab.
  ///
  /// In en, this message translates to:
  /// **'Payment lab'**
  String get lab;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @offlineTitle.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get offlineTitle;

  /// No description provided for @offlineBody.
  ///
  /// In en, this message translates to:
  /// **'The shop does not answer. Check the connection and try again.'**
  String get offlineBody;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @regionEu.
  ///
  /// In en, this message translates to:
  /// **'Europe'**
  String get regionEu;

  /// No description provided for @regionUs.
  ///
  /// In en, this message translates to:
  /// **'USA'**
  String get regionUs;

  /// No description provided for @regionRu.
  ///
  /// In en, this message translates to:
  /// **'Russia'**
  String get regionRu;

  /// No description provided for @regionVn.
  ///
  /// In en, this message translates to:
  /// **'Vietnam'**
  String get regionVn;

  /// No description provided for @regionTitle.
  ///
  /// In en, this message translates to:
  /// **'Where are you paying from?'**
  String get regionTitle;

  /// No description provided for @regionHint.
  ///
  /// In en, this message translates to:
  /// **'Currency and ways to pay depend on the country.'**
  String get regionHint;

  /// No description provided for @stemPeony.
  ///
  /// In en, this message translates to:
  /// **'Peony'**
  String get stemPeony;

  /// No description provided for @stemTulip.
  ///
  /// In en, this message translates to:
  /// **'Tulip'**
  String get stemTulip;

  /// No description provided for @stemAnemone.
  ///
  /// In en, this message translates to:
  /// **'Anemone'**
  String get stemAnemone;

  /// No description provided for @stemChamomile.
  ///
  /// In en, this message translates to:
  /// **'Chamomile'**
  String get stemChamomile;

  /// No description provided for @stemLavender.
  ///
  /// In en, this message translates to:
  /// **'Lavender'**
  String get stemLavender;

  /// No description provided for @stemEucalyptus.
  ///
  /// In en, this message translates to:
  /// **'Eucalyptus'**
  String get stemEucalyptus;

  /// No description provided for @presetGarden.
  ///
  /// In en, this message translates to:
  /// **'Garden'**
  String get presetGarden;

  /// No description provided for @presetNoon.
  ///
  /// In en, this message translates to:
  /// **'Noon'**
  String get presetNoon;

  /// No description provided for @presetDusk.
  ///
  /// In en, this message translates to:
  /// **'Dusk'**
  String get presetDusk;

  /// No description provided for @presetMeadow.
  ///
  /// In en, this message translates to:
  /// **'Meadow'**
  String get presetMeadow;

  /// No description provided for @addStem.
  ///
  /// In en, this message translates to:
  /// **'Add: {name}, {price}'**
  String addStem(String name, String price);

  /// No description provided for @removeStem.
  ///
  /// In en, this message translates to:
  /// **'Remove: {name}'**
  String removeStem(String name);

  /// No description provided for @stemCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{The vase is empty} =1{1 stem} other{{n} stems}}'**
  String stemCount(int n);

  /// No description provided for @builderHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a flower or drag it into the vase'**
  String get builderHint;

  /// No description provided for @builderFull.
  ///
  /// In en, this message translates to:
  /// **'The vase is full'**
  String get builderFull;

  /// No description provided for @withDelivery.
  ///
  /// In en, this message translates to:
  /// **'with wrapping and delivery'**
  String get withDelivery;

  /// No description provided for @toCheckout.
  ///
  /// In en, this message translates to:
  /// **'Checkout'**
  String get toCheckout;

  /// No description provided for @checkoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Your order'**
  String get checkoutTitle;

  /// No description provided for @lineWrap.
  ///
  /// In en, this message translates to:
  /// **'Wrapping'**
  String get lineWrap;

  /// No description provided for @lineDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get lineDelivery;

  /// No description provided for @linePlanS.
  ///
  /// In en, this message translates to:
  /// **'Weekly flowers, small'**
  String get linePlanS;

  /// No description provided for @linePlanM.
  ///
  /// In en, this message translates to:
  /// **'Weekly flowers, medium'**
  String get linePlanM;

  /// No description provided for @linePlanL.
  ///
  /// In en, this message translates to:
  /// **'Weekly flowers, large'**
  String get linePlanL;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @whenTitle.
  ///
  /// In en, this message translates to:
  /// **'When to deliver'**
  String get whenTitle;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @slotHours.
  ///
  /// In en, this message translates to:
  /// **'{from}:00–{to}:00'**
  String slotHours(int from, int to);

  /// No description provided for @noteTitle.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get noteTitle;

  /// No description provided for @noteHint.
  ///
  /// In en, this message translates to:
  /// **'Text for the card, if you like'**
  String get noteHint;

  /// No description provided for @paperTitle.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get paperTitle;

  /// No description provided for @ribbonTitle.
  ///
  /// In en, this message translates to:
  /// **'Ribbon'**
  String get ribbonTitle;

  /// No description provided for @paperKraft.
  ///
  /// In en, this message translates to:
  /// **'Kraft'**
  String get paperKraft;

  /// No description provided for @paperIvory.
  ///
  /// In en, this message translates to:
  /// **'Ivory'**
  String get paperIvory;

  /// No description provided for @paperSage.
  ///
  /// In en, this message translates to:
  /// **'Sage'**
  String get paperSage;

  /// No description provided for @paperNight.
  ///
  /// In en, this message translates to:
  /// **'Night blue'**
  String get paperNight;

  /// No description provided for @ribbonRaspberry.
  ///
  /// In en, this message translates to:
  /// **'Raspberry'**
  String get ribbonRaspberry;

  /// No description provided for @ribbonHoney.
  ///
  /// In en, this message translates to:
  /// **'Honey'**
  String get ribbonHoney;

  /// No description provided for @ribbonIris.
  ///
  /// In en, this message translates to:
  /// **'Iris'**
  String get ribbonIris;

  /// No description provided for @ribbonLinen.
  ///
  /// In en, this message translates to:
  /// **'Linen'**
  String get ribbonLinen;

  /// No description provided for @payTitle.
  ///
  /// In en, this message translates to:
  /// **'How to pay'**
  String get payTitle;

  /// No description provided for @methodCard.
  ///
  /// In en, this message translates to:
  /// **'Bank card'**
  String get methodCard;

  /// No description provided for @methodIdeal.
  ///
  /// In en, this message translates to:
  /// **'iDEAL'**
  String get methodIdeal;

  /// No description provided for @methodBancontact.
  ///
  /// In en, this message translates to:
  /// **'Bancontact'**
  String get methodBancontact;

  /// No description provided for @methodKlarna.
  ///
  /// In en, this message translates to:
  /// **'Klarna, pay later'**
  String get methodKlarna;

  /// No description provided for @methodSbp.
  ///
  /// In en, this message translates to:
  /// **'SBP, bank transfer by QR'**
  String get methodSbp;

  /// No description provided for @methodVietqr.
  ///
  /// In en, this message translates to:
  /// **'VietQR, bank transfer'**
  String get methodVietqr;

  /// No description provided for @tagTest.
  ///
  /// In en, this message translates to:
  /// **'test mode'**
  String get tagTest;

  /// No description provided for @tagSimulator.
  ///
  /// In en, this message translates to:
  /// **'simulator'**
  String get tagSimulator;

  /// No description provided for @payAmount.
  ///
  /// In en, this message translates to:
  /// **'Pay {price}'**
  String payAmount(String price);

  /// No description provided for @holdAmount.
  ///
  /// In en, this message translates to:
  /// **'Hold {price}'**
  String holdAmount(String price);

  /// No description provided for @slotGone.
  ///
  /// In en, this message translates to:
  /// **'That delivery time has passed. We picked the next one, please check it.'**
  String get slotGone;

  /// No description provided for @priceChanged.
  ///
  /// In en, this message translates to:
  /// **'The price has changed to {price}. Please check the order again.'**
  String priceChanged(String price);

  /// No description provided for @orderNumber.
  ///
  /// In en, this message translates to:
  /// **'Order SW-{n}'**
  String orderNumber(int n);

  /// No description provided for @startingTitle.
  ///
  /// In en, this message translates to:
  /// **'Opening the payment'**
  String get startingTitle;

  /// No description provided for @startingRetry.
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Asking again, attempt {n}. You will not be charged twice.'**
  String startingRetry(int n);

  /// No description provided for @waitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the payment'**
  String get waitingTitle;

  /// No description provided for @waitingClosed.
  ///
  /// In en, this message translates to:
  /// **'The payment window is closed. The order is kept, you can go on at any time.'**
  String get waitingClosed;

  /// No description provided for @continuePayment.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continuePayment;

  /// No description provided for @otherMethod.
  ///
  /// In en, this message translates to:
  /// **'Another way to pay'**
  String get otherMethod;

  /// No description provided for @confirmingTitle.
  ///
  /// In en, this message translates to:
  /// **'Checking with the bank'**
  String get confirmingTitle;

  /// No description provided for @confirmingBody.
  ///
  /// In en, this message translates to:
  /// **'This usually takes a few seconds.'**
  String get confirmingBody;

  /// No description provided for @confirmingOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection. The payment is safe, we keep asking.'**
  String get confirmingOffline;

  /// No description provided for @paidTitle.
  ///
  /// In en, this message translates to:
  /// **'Paid. Wrapping your bouquet'**
  String get paidTitle;

  /// No description provided for @paidBody.
  ///
  /// In en, this message translates to:
  /// **'We deliver {when}.'**
  String paidBody(String when);

  /// No description provided for @authorizedTitle.
  ///
  /// In en, this message translates to:
  /// **'The seat is yours'**
  String get authorizedTitle;

  /// No description provided for @authorizedBody.
  ///
  /// In en, this message translates to:
  /// **'{price} is held on your card, not charged. Cancel at least 24 hours before and the bank releases it.'**
  String authorizedBody(String price);

  /// No description provided for @depositPaidBody.
  ///
  /// In en, this message translates to:
  /// **'The deposit of {price} is paid. Cancel at least 24 hours before and it comes back.'**
  String depositPaidBody(String price);

  /// No description provided for @planPaidTitle.
  ///
  /// In en, this message translates to:
  /// **'The first bouquet is paid'**
  String get planPaidTitle;

  /// No description provided for @planPaidBody.
  ///
  /// In en, this message translates to:
  /// **'The next charge is in your subscription.'**
  String get planPaidBody;

  /// No description provided for @failedTitle.
  ///
  /// In en, this message translates to:
  /// **'The payment did not go through'**
  String get failedTitle;

  /// No description provided for @failedBody.
  ///
  /// In en, this message translates to:
  /// **'No money was taken. The bouquet is kept.'**
  String get failedBody;

  /// No description provided for @declineGeneric.
  ///
  /// In en, this message translates to:
  /// **'The bank refused the card without a reason. Another card usually helps.'**
  String get declineGeneric;

  /// No description provided for @declineFunds.
  ///
  /// In en, this message translates to:
  /// **'There is not enough money on the account.'**
  String get declineFunds;

  /// No description provided for @declineExpired.
  ///
  /// In en, this message translates to:
  /// **'The card has expired.'**
  String get declineExpired;

  /// No description provided for @declineCvc.
  ///
  /// In en, this message translates to:
  /// **'The security code is wrong.'**
  String get declineCvc;

  /// No description provided for @declineAuth.
  ///
  /// In en, this message translates to:
  /// **'The bank could not confirm that it is you.'**
  String get declineAuth;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Pay again'**
  String get tryAgain;

  /// No description provided for @expiredTitle.
  ///
  /// In en, this message translates to:
  /// **'The code has expired'**
  String get expiredTitle;

  /// No description provided for @expiredBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing was charged. Get a new code to go on.'**
  String get expiredBody;

  /// No description provided for @canceledTitle.
  ///
  /// In en, this message translates to:
  /// **'This attempt is closed'**
  String get canceledTitle;

  /// No description provided for @canceledBody.
  ///
  /// In en, this message translates to:
  /// **'The order is still open, choose a way to pay.'**
  String get canceledBody;

  /// No description provided for @surplusTitle.
  ///
  /// In en, this message translates to:
  /// **'This payment came too late, so we returned it'**
  String get surplusTitle;

  /// No description provided for @surplusBody.
  ///
  /// In en, this message translates to:
  /// **'{price} went back to where it came from.'**
  String surplusBody(String price);

  /// No description provided for @surplusGoing.
  ///
  /// In en, this message translates to:
  /// **'This payment came too late. We are returning it'**
  String get surplusGoing;

  /// No description provided for @surplusGoingBody.
  ///
  /// In en, this message translates to:
  /// **'{price} is on its way back. You do not have to do anything.'**
  String surplusGoingBody(String price);

  /// No description provided for @brokenTitle.
  ///
  /// In en, this message translates to:
  /// **'We do not know the result yet'**
  String get brokenTitle;

  /// No description provided for @brokenBody.
  ///
  /// In en, this message translates to:
  /// **'The connection is too weak. Do not pay again: continue when it is back, and we will find this payment.'**
  String get brokenBody;

  /// No description provided for @refusedTitle.
  ///
  /// In en, this message translates to:
  /// **'This order cannot be paid'**
  String get refusedTitle;

  /// No description provided for @refusedClosed.
  ///
  /// In en, this message translates to:
  /// **'It is already paid or canceled.'**
  String get refusedClosed;

  /// No description provided for @refusedUnderway.
  ///
  /// In en, this message translates to:
  /// **'The bank is still working on your last payment. Please wait for its answer.'**
  String get refusedUnderway;

  /// No description provided for @refusedOther.
  ///
  /// In en, this message translates to:
  /// **'The payment company refused the request ({code}).'**
  String refusedOther(String code);

  /// No description provided for @returnedTitle.
  ///
  /// In en, this message translates to:
  /// **'The money is on its way back'**
  String get returnedTitle;

  /// No description provided for @returnedPartTitle.
  ///
  /// In en, this message translates to:
  /// **'Part of the money is on its way back'**
  String get returnedPartTitle;

  /// No description provided for @returnedBody.
  ///
  /// In en, this message translates to:
  /// **'{price} of {total} returned.'**
  String returnedBody(String price, String total);

  /// No description provided for @bookingCanceledTitle.
  ///
  /// In en, this message translates to:
  /// **'The booking is canceled'**
  String get bookingCanceledTitle;

  /// No description provided for @bookingCanceledBody.
  ///
  /// In en, this message translates to:
  /// **'The deposit is released.'**
  String get bookingCanceledBody;

  /// No description provided for @qrTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan with your bank app'**
  String get qrTitle;

  /// No description provided for @qrPhone.
  ///
  /// In en, this message translates to:
  /// **'Point a phone camera at the code: a pretend bank opens, and the bouquet here reacts to it.'**
  String get qrPhone;

  /// No description provided for @qrSame.
  ///
  /// In en, this message translates to:
  /// **'Paying from this phone?'**
  String get qrSame;

  /// No description provided for @qrOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the demo bank'**
  String get qrOpen;

  /// No description provided for @qrLeft.
  ///
  /// In en, this message translates to:
  /// **'Valid for {time}'**
  String qrLeft(String time);

  /// No description provided for @qrCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy the code'**
  String get qrCopy;

  /// No description provided for @qrCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get qrCopied;

  /// No description provided for @simTitle.
  ///
  /// In en, this message translates to:
  /// **'Card stand-in'**
  String get simTitle;

  /// No description provided for @simBody.
  ///
  /// In en, this message translates to:
  /// **'No Stripe key is set on this server, so a simulator takes its place. Choose how the bank answers.'**
  String get simBody;

  /// No description provided for @simGood.
  ///
  /// In en, this message translates to:
  /// **'The bank approves'**
  String get simGood;

  /// No description provided for @simDeclined.
  ///
  /// In en, this message translates to:
  /// **'The bank refuses'**
  String get simDeclined;

  /// No description provided for @simChallenge.
  ///
  /// In en, this message translates to:
  /// **'The bank asks to confirm'**
  String get simChallenge;

  /// No description provided for @simCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from the text message: 1 2 3 4'**
  String get simCode;

  /// No description provided for @simConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get simConfirm;

  /// No description provided for @secureTitle.
  ///
  /// In en, this message translates to:
  /// **'3-D Secure'**
  String get secureTitle;

  /// No description provided for @testCards.
  ///
  /// In en, this message translates to:
  /// **'Stripe test cards'**
  String get testCards;

  /// No description provided for @testCardsHint.
  ///
  /// In en, this message translates to:
  /// **'Any date in the future, any code.'**
  String get testCardsHint;

  /// No description provided for @receipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receipt;

  /// No description provided for @refundTitle.
  ///
  /// In en, this message translates to:
  /// **'Is something wrong with the flowers?'**
  String get refundTitle;

  /// No description provided for @refundBody.
  ///
  /// In en, this message translates to:
  /// **'Choose the stem that arrived damaged. The money for it goes back at once.'**
  String get refundBody;

  /// No description provided for @refundOne.
  ///
  /// In en, this message translates to:
  /// **'Return {price}'**
  String refundOne(String price);

  /// No description provided for @refundAll.
  ///
  /// In en, this message translates to:
  /// **'Return the whole order'**
  String get refundAll;

  /// No description provided for @refundAlready.
  ///
  /// In en, this message translates to:
  /// **'The money for this has already been returned.'**
  String get refundAlready;

  /// No description provided for @refundUnderway.
  ///
  /// In en, this message translates to:
  /// **'The refund is already on its way.'**
  String get refundUnderway;

  /// No description provided for @refundDone.
  ///
  /// In en, this message translates to:
  /// **'{price} returned'**
  String refundDone(String price);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'What happened'**
  String get historyTitle;

  /// No description provided for @ordersTitle.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get ordersTitle;

  /// No description provided for @ordersEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No orders yet'**
  String get ordersEmptyTitle;

  /// No description provided for @ordersEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Put a bouquet together, and it will appear here with its whole payment history.'**
  String get ordersEmptyBody;

  /// No description provided for @ordersEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'To the vase'**
  String get ordersEmptyAction;

  /// No description provided for @statusOpen.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get statusOpen;

  /// No description provided for @statusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get statusConfirmed;

  /// No description provided for @statusHeld.
  ///
  /// In en, this message translates to:
  /// **'Deposit held'**
  String get statusHeld;

  /// No description provided for @statusPart.
  ///
  /// In en, this message translates to:
  /// **'Partly returned'**
  String get statusPart;

  /// No description provided for @statusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get statusRefunded;

  /// No description provided for @receiptReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get receiptReturned;

  /// No description provided for @statusCanceled.
  ///
  /// In en, this message translates to:
  /// **'Canceled'**
  String get statusCanceled;

  /// No description provided for @plansTitle.
  ///
  /// In en, this message translates to:
  /// **'Flowers every week'**
  String get plansTitle;

  /// No description provided for @plansBody.
  ///
  /// In en, this message translates to:
  /// **'The florist chooses what is best this week. Skip, pause or stop at any time.'**
  String get plansBody;

  /// No description provided for @planS.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get planS;

  /// No description provided for @planM.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get planM;

  /// No description provided for @planL.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get planL;

  /// No description provided for @planStems.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 stem} other{{n} stems}}'**
  String planStems(int n);

  /// No description provided for @howOften.
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get howOften;

  /// No description provided for @every1.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get every1;

  /// No description provided for @every2.
  ///
  /// In en, this message translates to:
  /// **'Every 2 weeks'**
  String get every2;

  /// No description provided for @every4.
  ///
  /// In en, this message translates to:
  /// **'Every 4 weeks'**
  String get every4;

  /// No description provided for @planPrice.
  ///
  /// In en, this message translates to:
  /// **'{price} per delivery'**
  String planPrice(String price);

  /// No description provided for @subscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe for {price}'**
  String subscribe(String price);

  /// No description provided for @plansNotHere.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions need a card that can be charged again. SBP and VietQR cannot do that, so plans are sold in euros and dollars.'**
  String get plansNotHere;

  /// No description provided for @showInEuro.
  ///
  /// In en, this message translates to:
  /// **'Show prices in euros'**
  String get showInEuro;

  /// No description provided for @planActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get planActive;

  /// No description provided for @planPastDue.
  ///
  /// In en, this message translates to:
  /// **'Payment overdue'**
  String get planPastDue;

  /// No description provided for @planPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get planPaused;

  /// No description provided for @planCanceled.
  ///
  /// In en, this message translates to:
  /// **'Canceled'**
  String get planCanceled;

  /// No description provided for @planIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the first payment'**
  String get planIncomplete;

  /// No description provided for @planNext.
  ///
  /// In en, this message translates to:
  /// **'Next bouquet and charge'**
  String get planNext;

  /// No description provided for @planCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get planCard;

  /// No description provided for @planSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip the next one'**
  String get planSkip;

  /// No description provided for @planSkipped.
  ///
  /// In en, this message translates to:
  /// **'Next one skipped'**
  String get planSkipped;

  /// No description provided for @planPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get planPause;

  /// No description provided for @planResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get planResume;

  /// No description provided for @planCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel the subscription'**
  String get planCancel;

  /// No description provided for @planCancelSure.
  ///
  /// In en, this message translates to:
  /// **'Cancel the subscription? Nothing more will be charged.'**
  String get planCancelSure;

  /// No description provided for @planCancelYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, cancel'**
  String get planCancelYes;

  /// No description provided for @planKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get planKeep;

  /// No description provided for @graceTitle.
  ///
  /// In en, this message translates to:
  /// **'The card did not work, the flowers still come'**
  String get graceTitle;

  /// No description provided for @graceBody.
  ///
  /// In en, this message translates to:
  /// **'We could not charge {price}. Pay with another card, and the subscription goes on as before.'**
  String graceBody(String price);

  /// No description provided for @gracePay.
  ///
  /// In en, this message translates to:
  /// **'Pay {price} with another card'**
  String gracePay(String price);

  /// No description provided for @bills.
  ///
  /// In en, this message translates to:
  /// **'Charges'**
  String get bills;

  /// No description provided for @billPaid.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get billPaid;

  /// No description provided for @billFailed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get billFailed;

  /// No description provided for @planLabTitle.
  ///
  /// In en, this message translates to:
  /// **'Time machine'**
  String get planLabTitle;

  /// No description provided for @planLabBody.
  ///
  /// In en, this message translates to:
  /// **'This subscription runs on a Stripe test clock. Move it to the next charge and see what happens.'**
  String get planLabBody;

  /// No description provided for @planLabSim.
  ///
  /// In en, this message translates to:
  /// **'This subscription runs on the simulator\'s clock. Move it to the next charge and see what happens.'**
  String get planLabSim;

  /// No description provided for @planJump.
  ///
  /// In en, this message translates to:
  /// **'Go to the next charge'**
  String get planJump;

  /// No description provided for @planBreakCard.
  ///
  /// In en, this message translates to:
  /// **'Break the card'**
  String get planBreakCard;

  /// No description provided for @planCardBroken.
  ///
  /// In en, this message translates to:
  /// **'The next charge will fail'**
  String get planCardBroken;

  /// No description provided for @planOpen.
  ///
  /// In en, this message translates to:
  /// **'To my subscription'**
  String get planOpen;

  /// No description provided for @planBusy.
  ///
  /// In en, this message translates to:
  /// **'The clock is moving'**
  String get planBusy;

  /// No description provided for @newPlan.
  ///
  /// In en, this message translates to:
  /// **'New subscription'**
  String get newPlan;

  /// No description provided for @classesTitle.
  ///
  /// In en, this message translates to:
  /// **'Learn at our table'**
  String get classesTitle;

  /// No description provided for @classesBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a seat. It is kept for you for 10 minutes while you pay.'**
  String get classesBody;

  /// No description provided for @classSpring.
  ///
  /// In en, this message translates to:
  /// **'A spring bouquet'**
  String get classSpring;

  /// No description provided for @classTable.
  ///
  /// In en, this message translates to:
  /// **'Flowers for the table'**
  String get classTable;

  /// No description provided for @classWreath.
  ///
  /// In en, this message translates to:
  /// **'A wreath for the door'**
  String get classWreath;

  /// No description provided for @classAboutSpring.
  ///
  /// In en, this message translates to:
  /// **'Two hours, eight guests, a bouquet to take home'**
  String get classAboutSpring;

  /// No description provided for @classAboutTable.
  ///
  /// In en, this message translates to:
  /// **'An hour and a half, six guests, a low arrangement'**
  String get classAboutTable;

  /// No description provided for @classAboutWreath.
  ///
  /// In en, this message translates to:
  /// **'Two and a half hours, eight guests, dried flowers'**
  String get classAboutWreath;

  /// No description provided for @seatsLeft.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{full} =1{1 seat} other{{n} seats}}'**
  String seatsLeft(int n);

  /// No description provided for @seatFree.
  ///
  /// In en, this message translates to:
  /// **'Seat {n}, free'**
  String seatFree(int n);

  /// No description provided for @seatTaken.
  ///
  /// In en, this message translates to:
  /// **'Seat {n}, taken by {name}'**
  String seatTaken(int n, String name);

  /// No description provided for @seatMine.
  ///
  /// In en, this message translates to:
  /// **'Seat {n}, yours'**
  String seatMine(int n);

  /// No description provided for @seatHeld.
  ///
  /// In en, this message translates to:
  /// **'Seat {n}, someone is paying for it'**
  String seatHeld(int n);

  /// No description provided for @seatPick.
  ///
  /// In en, this message translates to:
  /// **'Choose a free seat at the table'**
  String get seatPick;

  /// No description provided for @seatKept.
  ///
  /// In en, this message translates to:
  /// **'Seat {n} is kept for you for {time}'**
  String seatKept(int n, String time);

  /// No description provided for @seatLost.
  ///
  /// In en, this message translates to:
  /// **'The time is over, and the seat is free again'**
  String get seatLost;

  /// No description provided for @seatTakenNow.
  ///
  /// In en, this message translates to:
  /// **'Someone was faster. Choose another seat.'**
  String get seatTakenNow;

  /// No description provided for @deposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get deposit;

  /// No description provided for @fullPrice.
  ///
  /// In en, this message translates to:
  /// **'{price} is paid at the class'**
  String fullPrice(String price);

  /// No description provided for @depositHold.
  ///
  /// In en, this message translates to:
  /// **'Hold the deposit of {price}'**
  String depositHold(String price);

  /// No description provided for @depositPay.
  ///
  /// In en, this message translates to:
  /// **'Pay the deposit of {price}'**
  String depositPay(String price);

  /// No description provided for @bookedSeat.
  ///
  /// In en, this message translates to:
  /// **'Your seat: {n}'**
  String bookedSeat(int n);

  /// No description provided for @cancelBooking.
  ///
  /// In en, this message translates to:
  /// **'Cancel the booking'**
  String get cancelBooking;

  /// No description provided for @depositBack.
  ///
  /// In en, this message translates to:
  /// **'Booking canceled, the deposit is released'**
  String get depositBack;

  /// No description provided for @depositKept.
  ///
  /// In en, this message translates to:
  /// **'Booking canceled less than 24 hours before, the deposit is kept'**
  String get depositKept;

  /// No description provided for @labTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment lab'**
  String get labTitle;

  /// No description provided for @labIntro.
  ///
  /// In en, this message translates to:
  /// **'Break the payment and watch the three numbers. They must always agree.'**
  String get labIntro;

  /// No description provided for @labOrders.
  ///
  /// In en, this message translates to:
  /// **'orders paid'**
  String get labOrders;

  /// No description provided for @labCharges.
  ///
  /// In en, this message translates to:
  /// **'charges'**
  String get labCharges;

  /// No description provided for @labDifference.
  ///
  /// In en, this message translates to:
  /// **'difference'**
  String get labDifference;

  /// No description provided for @labScenarios.
  ///
  /// In en, this message translates to:
  /// **'Accidents'**
  String get labScenarios;

  /// No description provided for @labPlayAll.
  ///
  /// In en, this message translates to:
  /// **'Play all 11'**
  String get labPlayAll;

  /// No description provided for @labPlaying.
  ///
  /// In en, this message translates to:
  /// **'{i} of {n}'**
  String labPlaying(int i, int n);

  /// No description provided for @labPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get labPlay;

  /// No description provided for @labPassed.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get labPassed;

  /// No description provided for @labFailed.
  ///
  /// In en, this message translates to:
  /// **'Not passed'**
  String get labFailed;

  /// No description provided for @labRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get labRunning;

  /// No description provided for @labFeed.
  ///
  /// In en, this message translates to:
  /// **'What the server sees'**
  String get labFeed;

  /// No description provided for @labFeedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Every step of a payment appears here: requests, answers of the bank, webhooks.'**
  String get labFeedEmpty;

  /// No description provided for @labFaults.
  ///
  /// In en, this message translates to:
  /// **'Break your own next payment'**
  String get labFaults;

  /// No description provided for @faultDrop.
  ///
  /// In en, this message translates to:
  /// **'Lose the answer to \"Pay\"'**
  String get faultDrop;

  /// No description provided for @faultDelay.
  ///
  /// In en, this message translates to:
  /// **'Delay the webhook by 8 s'**
  String get faultDelay;

  /// No description provided for @faultRepeat.
  ///
  /// In en, this message translates to:
  /// **'Send the webhook 5 times'**
  String get faultRepeat;

  /// No description provided for @faultLose.
  ///
  /// In en, this message translates to:
  /// **'Lose the webhook'**
  String get faultLose;

  /// No description provided for @faultArmed.
  ///
  /// In en, this message translates to:
  /// **'Armed. Now pay for something.'**
  String get faultArmed;

  /// No description provided for @labBooks.
  ///
  /// In en, this message translates to:
  /// **'Shop {shop} · ledger {ledger} · bank {bank}'**
  String labBooks(String shop, String ledger, String bank);

  /// No description provided for @scLostAnswer.
  ///
  /// In en, this message translates to:
  /// **'The answer got lost'**
  String get scLostAnswer;

  /// No description provided for @scLostAnswerD.
  ///
  /// In en, this message translates to:
  /// **'The server took the request, but the phone never heard back and asks again.'**
  String get scLostAnswerD;

  /// No description provided for @scThreeDs.
  ///
  /// In en, this message translates to:
  /// **'The bank\'s window was closed'**
  String get scThreeDs;

  /// No description provided for @scThreeDsD.
  ///
  /// In en, this message translates to:
  /// **'The customer closes 3-D Secure and pays on the second try.'**
  String get scThreeDsD;

  /// No description provided for @scDeclined.
  ///
  /// In en, this message translates to:
  /// **'Card refused, then paid'**
  String get scDeclined;

  /// No description provided for @scDeclinedD.
  ///
  /// In en, this message translates to:
  /// **'The bouquet survives the refusal, another card pays for it.'**
  String get scDeclinedD;

  /// No description provided for @scKilled.
  ///
  /// In en, this message translates to:
  /// **'The app was killed while paying'**
  String get scKilled;

  /// No description provided for @scKilledD.
  ///
  /// In en, this message translates to:
  /// **'The webhook is lost as well. The app finds the result on its next start.'**
  String get scKilledD;

  /// No description provided for @scLate.
  ///
  /// In en, this message translates to:
  /// **'The webhook is late'**
  String get scLate;

  /// No description provided for @scLateD.
  ///
  /// In en, this message translates to:
  /// **'The server asks the bank itself, the late message changes nothing.'**
  String get scLateD;

  /// No description provided for @scStorm.
  ///
  /// In en, this message translates to:
  /// **'A storm of webhooks'**
  String get scStorm;

  /// No description provided for @scStormD.
  ///
  /// In en, this message translates to:
  /// **'Each one comes five times, then all again in reverse order.'**
  String get scStormD;

  /// No description provided for @scPrice.
  ///
  /// In en, this message translates to:
  /// **'A changed price in the request'**
  String get scPrice;

  /// No description provided for @scPriceD.
  ///
  /// In en, this message translates to:
  /// **'Nine peonies for 1 euro: the server refuses.'**
  String get scPriceD;

  /// No description provided for @scSeat.
  ///
  /// In en, this message translates to:
  /// **'Two people, one seat'**
  String get scSeat;

  /// No description provided for @scSeatD.
  ///
  /// In en, this message translates to:
  /// **'Twenty clicks at the same moment, exactly one gets the seat.'**
  String get scSeatD;

  /// No description provided for @scRenewal.
  ///
  /// In en, this message translates to:
  /// **'The renewal failed'**
  String get scRenewal;

  /// No description provided for @scRenewalD.
  ///
  /// In en, this message translates to:
  /// **'A week passes, the card fails, a new card repairs the subscription.'**
  String get scRenewalD;

  /// No description provided for @scExpired.
  ///
  /// In en, this message translates to:
  /// **'Paid after the code expired'**
  String get scExpired;

  /// No description provided for @scExpiredD.
  ///
  /// In en, this message translates to:
  /// **'The money comes too late and goes back on its own.'**
  String get scExpiredD;

  /// No description provided for @scPartial.
  ///
  /// In en, this message translates to:
  /// **'Part of the order returned'**
  String get scPartial;

  /// No description provided for @scPartialD.
  ///
  /// In en, this message translates to:
  /// **'Two quick taps on \"Return\" give the money back once.'**
  String get scPartialD;

  /// No description provided for @srcApp.
  ///
  /// In en, this message translates to:
  /// **'app'**
  String get srcApp;

  /// No description provided for @srcServer.
  ///
  /// In en, this message translates to:
  /// **'server'**
  String get srcServer;

  /// No description provided for @srcProvider.
  ///
  /// In en, this message translates to:
  /// **'payment company'**
  String get srcProvider;

  /// No description provided for @srcWebhook.
  ///
  /// In en, this message translates to:
  /// **'webhook'**
  String get srcWebhook;

  /// No description provided for @srcLab.
  ///
  /// In en, this message translates to:
  /// **'lab'**
  String get srcLab;

  /// No description provided for @evOrderCreated.
  ///
  /// In en, this message translates to:
  /// **'Order created for {price}'**
  String evOrderCreated(String price);

  /// No description provided for @evPaymentStarted.
  ///
  /// In en, this message translates to:
  /// **'Payment started: {method}'**
  String evPaymentStarted(String method);

  /// No description provided for @evRequestRepeated.
  ///
  /// In en, this message translates to:
  /// **'The same request again, the same payment returned'**
  String get evRequestRepeated;

  /// No description provided for @evPaymentOpened.
  ///
  /// In en, this message translates to:
  /// **'Payment opened at the payment company'**
  String get evPaymentOpened;

  /// No description provided for @evPaymentRefused.
  ///
  /// In en, this message translates to:
  /// **'The payment company refused'**
  String get evPaymentRefused;

  /// No description provided for @evWebhookReceived.
  ///
  /// In en, this message translates to:
  /// **'Message received: {event}'**
  String evWebhookReceived(String event);

  /// No description provided for @evWebhookRepeated.
  ///
  /// In en, this message translates to:
  /// **'The same message, copy {n}. Skipped'**
  String evWebhookRepeated(int n);

  /// No description provided for @evWebhookDelayed.
  ///
  /// In en, this message translates to:
  /// **'The message is held back for {s} s'**
  String evWebhookDelayed(int s);

  /// No description provided for @evWebhookLost.
  ///
  /// In en, this message translates to:
  /// **'The message got lost'**
  String get evWebhookLost;

  /// No description provided for @evWebhookProcessed.
  ///
  /// In en, this message translates to:
  /// **'Message processed'**
  String get evWebhookProcessed;

  /// No description provided for @evNothingNew.
  ///
  /// In en, this message translates to:
  /// **'Message processed, nothing new in it'**
  String get evNothingNew;

  /// No description provided for @evProviderAsked.
  ///
  /// In en, this message translates to:
  /// **'The server asked the bank itself'**
  String get evProviderAsked;

  /// No description provided for @evAnswerLost.
  ///
  /// In en, this message translates to:
  /// **'The answer never reached the phone'**
  String get evAnswerLost;

  /// No description provided for @evAppKilled.
  ///
  /// In en, this message translates to:
  /// **'The app was killed'**
  String get evAppKilled;

  /// No description provided for @evPaymentClosed.
  ///
  /// In en, this message translates to:
  /// **'The attempt is closed'**
  String get evPaymentClosed;

  /// No description provided for @evRefundAsked.
  ///
  /// In en, this message translates to:
  /// **'Refund requested: {price}'**
  String evRefundAsked(String price);

  /// No description provided for @evRefundDone.
  ///
  /// In en, this message translates to:
  /// **'Returned: {price}'**
  String evRefundDone(String price);

  /// No description provided for @evSurplusReturned.
  ///
  /// In en, this message translates to:
  /// **'Extra payment returned on its own'**
  String get evSurplusReturned;

  /// No description provided for @evDepositReleased.
  ///
  /// In en, this message translates to:
  /// **'Deposit released'**
  String get evDepositReleased;

  /// No description provided for @evDepositTaken.
  ///
  /// In en, this message translates to:
  /// **'Deposit charged'**
  String get evDepositTaken;

  /// No description provided for @evPlanChanged.
  ///
  /// In en, this message translates to:
  /// **'Subscription: {from} → {to}'**
  String evPlanChanged(String from, String to);

  /// No description provided for @evPlanRenewed.
  ///
  /// In en, this message translates to:
  /// **'Renewal charged: {price}'**
  String evPlanRenewed(String price);

  /// No description provided for @evPlanFailed.
  ///
  /// In en, this message translates to:
  /// **'Renewal failed: {price}'**
  String evPlanFailed(String price);

  /// No description provided for @evClockMoved.
  ///
  /// In en, this message translates to:
  /// **'The clock was moved a week ahead'**
  String get evClockMoved;

  /// No description provided for @evPlanSkip.
  ///
  /// In en, this message translates to:
  /// **'The customer skipped a delivery'**
  String get evPlanSkip;

  /// No description provided for @evPlanPause.
  ///
  /// In en, this message translates to:
  /// **'The customer paused the subscription'**
  String get evPlanPause;

  /// No description provided for @evPlanResume.
  ///
  /// In en, this message translates to:
  /// **'The customer resumed the subscription'**
  String get evPlanResume;

  /// No description provided for @evPlanCancel.
  ///
  /// In en, this message translates to:
  /// **'The customer canceled the subscription'**
  String get evPlanCancel;

  /// No description provided for @stCreated.
  ///
  /// In en, this message translates to:
  /// **'open'**
  String get stCreated;

  /// No description provided for @stAction.
  ///
  /// In en, this message translates to:
  /// **'waits for the customer'**
  String get stAction;

  /// No description provided for @stProcessing.
  ///
  /// In en, this message translates to:
  /// **'in progress'**
  String get stProcessing;

  /// No description provided for @stAuthorized.
  ///
  /// In en, this message translates to:
  /// **'held'**
  String get stAuthorized;

  /// No description provided for @stPaid.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get stPaid;

  /// No description provided for @stPartRefunded.
  ///
  /// In en, this message translates to:
  /// **'partly returned'**
  String get stPartRefunded;

  /// No description provided for @stRefunded.
  ///
  /// In en, this message translates to:
  /// **'returned'**
  String get stRefunded;

  /// No description provided for @stFailed.
  ///
  /// In en, this message translates to:
  /// **'refused'**
  String get stFailed;

  /// No description provided for @stCanceled.
  ///
  /// In en, this message translates to:
  /// **'closed'**
  String get stCanceled;

  /// No description provided for @stExpired.
  ///
  /// In en, this message translates to:
  /// **'expired'**
  String get stExpired;

  /// No description provided for @aboutDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo. No real money: Stripe in test mode, SBP and VietQR on simulators.'**
  String get aboutDemo;
}

class _StringsDelegate extends LocalizationsDelegate<Strings> {
  const _StringsDelegate();

  @override
  Future<Strings> load(Locale locale) {
    return SynchronousFuture<Strings>(lookupStrings(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_StringsDelegate old) => false;
}

Strings lookupStrings(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return StringsEn();
    case 'ru':
      return StringsRu();
  }

  throw FlutterError(
    'Strings.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
